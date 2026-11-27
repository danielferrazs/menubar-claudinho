//! Estatísticas de uso (porte de Stats.swift), tiradas dos transcripts do Claude Code em
//! `~/.claude/projects/**/*.jsonl` — então contam tudo desde que você começou a usar o Claude Code.
//! Lidas aos poucos: a cada passada, só os bytes novos de cada arquivo.

use chrono::{DateTime, Datelike, Duration, Local, NaiveDate, TimeZone, Timelike};
use serde::Deserialize;
use serde_json::{json, value::RawValue, Value};
use std::collections::{BTreeMap, BTreeSet, HashMap};
use std::io::{Read, Seek, SeekFrom};
use std::path::{Path, PathBuf};
use std::sync::Mutex;

#[derive(Clone, Debug, PartialEq, Default)]
pub struct UsageStats {
    pub prompts: u64,
    pub commands: u64, // chamadas da ferramenta Bash
    pub failures: u64, // resultados de ferramenta marcados como erro
    pub days: BTreeSet<String>,
    pub prompts_by_day: BTreeMap<String, u64>,
    pub early_bird: bool, // um prompt entre 5:00 e 6:59
    pub night_owl: bool,  // um prompt entre 0:00 e 3:59
    pub weekend: bool,    // um prompt num sábado ou domingo
    pub last_prompt: Option<f64>,
    pub work_by_day: BTreeMap<String, f64>, // segundos que o Claude trabalhou nos seus prompts, por dia
    pub prompts_by_hour: [u64; 24],
    pub prompts_by_day_project: BTreeMap<String, BTreeMap<String, u64>>,
}

pub fn day_key(d: NaiveDate) -> String {
    d.format("%Y-%m-%d").to_string()
}

fn local(epoch: f64) -> DateTime<Local> {
    Local.timestamp_opt(epoch.floor() as i64, 0).single().unwrap_or_else(Local::now)
}

pub fn day_key_epoch(epoch: f64) -> String {
    day_key(local(epoch).date_naive())
}

impl UsageStats {
    pub fn prompts_today(&self, today: NaiveDate) -> u64 {
        *self.prompts_by_day.get(&day_key(today)).unwrap_or(&0)
    }
    pub fn work_today(&self, today: NaiveDate) -> f64 {
        *self.work_by_day.get(&day_key(today)).unwrap_or(&0.0)
    }

    /// Dias seguidos com prompts, terminando hoje (ou ontem, se ainda não usou hoje).
    pub fn streak(&self, today: NaiveDate) -> u32 {
        let mut d = today;
        if !self.days.contains(&day_key(d)) {
            d -= Duration::days(1);
        }
        let mut n = 0;
        while self.days.contains(&day_key(d)) {
            n += 1;
            d -= Duration::days(1);
        }
        n
    }

    pub fn longest_streak(&self) -> u32 {
        let (mut best, mut cur) = (0, 0);
        let mut prev: Option<NaiveDate> = None;
        for d in self.days.iter().filter_map(|s| NaiveDate::parse_from_str(s, "%Y-%m-%d").ok()) {
            cur = if prev.is_some_and(|p| (d - p).num_days() == 1) { cur + 1 } else { 1 };
            best = best.max(cur);
            prev = Some(d);
        }
        best
    }

    /// O formato de `get_stats` (seção 3 do contrato).
    pub fn to_json(&self, today: NaiveDate) -> Value {
        json!({
            "prompts": self.prompts,
            "commands": self.commands,
            "failures": self.failures,
            "days": self.days.iter().collect::<Vec<_>>(),
            "promptsByDay": self.prompts_by_day,
            "workByDay": self.work_by_day,
            "promptsByHour": self.prompts_by_hour.to_vec(),
            "promptsByDayProject": self.prompts_by_day_project,
            "lastPrompt": self.last_prompt,
            "streak": self.streak(today),
            "longestStreak": self.longest_streak(),
            "promptsToday": self.prompts_today(today),
            "workToday": self.work_today(today),
        })
    }
}

// Só os campos que interessam de cada linha (o resto o serde pula sem montar nada).
#[derive(Deserialize)]
struct Line<'a> {
    #[serde(rename = "type")]
    kind: Option<&'a str>,
    #[serde(rename = "isSidechain")]
    sidechain: Option<bool>,
    #[serde(rename = "isMeta")]
    meta: Option<bool>,
    timestamp: Option<String>,
    cwd: Option<String>,
    #[serde(borrow)]
    message: Option<&'a RawValue>,
}

#[derive(Deserialize)]
struct Message<'a> {
    #[serde(borrow)]
    content: Option<&'a RawValue>,
}

#[derive(Deserialize)]
struct Item {
    #[serde(rename = "type")]
    kind: Option<String>,
    text: Option<String>,
    is_error: Option<bool>,
    name: Option<String>,
}

fn parse_time(s: &str) -> Option<f64> {
    DateTime::parse_from_rfc3339(s).ok().map(|d| d.timestamp_millis() as f64 / 1000.0)
}

#[derive(Default)]
pub struct StatsStore {
    offsets: HashMap<PathBuf, u64>,
    tails: HashMap<PathBuf, Vec<u8>>,
    working: UsageStats,
    /// Por transcript: o prompt em andamento (início) e a última atividade vista depois dele.
    turns: HashMap<PathBuf, (f64, f64)>,
}

/// Do prompt até a última coisa que o Claude fez por ele (no máximo 3 h, se a sessão ficou aberta).
fn add_turn(t: (f64, f64), s: &mut UsageStats) {
    let secs = (t.1 - t.0).clamp(0.0, 3.0 * 3600.0);
    *s.work_by_day.entry(day_key_epoch(t.0)).or_insert(0.0) += secs;
}

fn jsonl_files(dir: &Path, out: &mut Vec<PathBuf>) {
    for e in std::fs::read_dir(dir).into_iter().flatten().flatten() {
        let Ok(ft) = e.file_type() else { continue };
        let p = e.path();
        if ft.is_dir() {
            jsonl_files(&p, out);
        } else if ft.is_file() && p.extension().is_some_and(|x| x == "jsonl") {
            out.push(p);
        }
    }
}

impl StatsStore {
    /// Lê o que há de novo em `root` (normalmente `~/.claude/projects`).
    pub fn scan(&mut self, root: &Path) {
        let mut files = vec![];
        jsonl_files(root, &mut files);
        for path in files {
            let Ok(mut f) = std::fs::File::open(&path) else { continue };
            let size = f.metadata().map(|m| m.len()).unwrap_or(0);
            let mut off = *self.offsets.get(&path).unwrap_or(&0);
            if size < off {
                // Reescrito: começa de novo (pode contar duas vezes, é raro).
                off = 0;
                self.tails.remove(&path);
            }
            if size <= off {
                continue;
            }
            if f.seek(SeekFrom::Start(off)).is_err() {
                continue;
            }
            let mut chunk = self.tails.remove(&path).unwrap_or_default();
            if f.take(size - off).read_to_end(&mut chunk).is_err() {
                continue;
            }
            self.offsets.insert(path.clone(), size);
            // A última linha pode estar pela metade: guarda para a próxima vez.
            let cut = chunk.iter().rposition(|b| *b == b'\n').map(|i| i + 1).unwrap_or(0);
            let tail = chunk.split_off(cut);
            self.tails.insert(path.clone(), tail);
            for line in chunk.split(|b| *b == b'\n') {
                if !line.is_empty() {
                    self.apply(line, &path);
                }
            }
        }
    }

    /// As estatísticas até agora (com os prompts ainda em andamento).
    pub fn snapshot(&self) -> UsageStats {
        let mut s = self.working.clone();
        for t in self.turns.values() {
            add_turn(*t, &mut s);
        }
        s
    }

    fn apply(&mut self, line: &[u8], path: &Path) {
        if line.len() >= 4_000_000 {
            return;
        }
        let Ok(obj) = serde_json::from_slice::<Line>(line) else { return };
        if obj.sidechain == Some(true) || obj.meta == Some(true) {
            return;
        }
        let Some(msg) = obj.message else { return };
        let Ok(msg) = serde_json::from_str::<Message>(msg.get()) else { return };
        let when = obj.timestamp.as_deref().and_then(parse_time);
        if let (Some(w), Some(t)) = (when, self.turns.get_mut(path)) {
            if w > t.1 {
                t.1 = w;
            }
        }
        let content = msg.content.map(|c| c.get()).unwrap_or("null");
        let items = || serde_json::from_str::<Vec<Item>>(content).unwrap_or_default();
        let s = &mut self.working;
        match obj.kind {
            Some("user") => {
                let mut is_prompt = false;
                if content.starts_with('"') {
                    // Pula os embrulhos de comando de barra / avisos.
                    is_prompt = serde_json::from_str::<String>(content).is_ok_and(|t| !t.starts_with('<'));
                } else if content.starts_with('[') {
                    for it in items() {
                        match it.kind.as_deref() {
                            Some("text") if it.text.is_some_and(|t| !t.starts_with('<')) => is_prompt = true,
                            Some("tool_result") if it.is_error == Some(true) => s.failures += 1,
                            _ => {}
                        }
                    }
                }
                let Some(d) = when.filter(|_| is_prompt) else { return };
                s.prompts += 1;
                let dt = local(d);
                let key = day_key(dt.date_naive());
                s.days.insert(key.clone());
                *s.prompts_by_day.entry(key.clone()).or_insert(0) += 1;
                if let Some(t) = self.turns.get(path).copied() {
                    add_turn(t, s);
                }
                self.turns.insert(path.to_path_buf(), (d, d));
                if s.last_prompt.is_none_or(|l| d > l) {
                    s.last_prompt = Some(d);
                }
                if let Some(cwd) = obj.cwd.filter(|c| !c.is_empty()) {
                    let project = cwd.trim_end_matches(['/', '\\']).rsplit(['/', '\\']).next().unwrap_or("").to_string();
                    *s.prompts_by_day_project.entry(key).or_default().entry(project).or_insert(0) += 1;
                }
                let hour = dt.hour() as usize;
                s.prompts_by_hour[hour] += 1;
                if (5..7).contains(&hour) {
                    s.early_bird = true;
                }
                if hour < 4 {
                    s.night_owl = true;
                }
                let wd = dt.weekday().num_days_from_sunday();
                if wd == 0 || wd == 6 {
                    s.weekend = true;
                }
            }
            Some("assistant") if content.starts_with('[') => {
                s.commands += items().iter().filter(|i| i.kind.as_deref() == Some("tool_use") && i.name.as_deref() == Some("Bash")).count() as u64;
            }
            _ => {}
        }
    }
}

// O que o resto do app vê: a última passada, e se já houve uma.
static CURRENT: Mutex<Option<UsageStats>> = Mutex::new(None);

pub fn current() -> Option<UsageStats> {
    CURRENT.lock().unwrap().clone()
}

/// Guarda a passada nova; devolve `true` se mudou alguma coisa.
pub fn publish(s: UsageStats) -> bool {
    let mut g = CURRENT.lock().unwrap();
    let changed = g.as_ref() != Some(&s);
    *g = Some(s);
    changed
}

#[cfg(test)]
mod tests {
    use super::*;

    fn ts(epoch: i64) -> String {
        chrono::Utc.timestamp_opt(epoch, 0).unwrap().to_rfc3339_opts(chrono::SecondsFormat::Millis, true)
    }

    #[test]
    fn parses_fake_transcripts() {
        let tmp = std::env::temp_dir().join(format!("claudinho-stats-{}", std::process::id()));
        let proj = tmp.join(".claude/projects/-home-ana-meu-projeto");
        std::fs::create_dir_all(&proj).unwrap();
        // Um sábado ao meio-dia UTC (o dia local é o mesmo em quase todo fuso).
        let t0 = chrono::Utc.with_ymd_and_hms(2026, 11, 21, 12, 0, 0).unwrap().timestamp();
        let lines = [
            json!({"type":"user","timestamp":ts(t0),"cwd":"/home/ana/meu-projeto","message":{"role":"user","content":"oi, Claude"}}),
            json!({"type":"assistant","timestamp":ts(t0 + 30),"message":{"content":[{"type":"text","text":"Olá"},{"type":"tool_use","name":"Bash","input":{"command":"ls"}},{"type":"tool_use","name":"Read","input":{}}]}}),
            json!({"type":"user","timestamp":ts(t0 + 40),"message":{"content":[{"type":"tool_result","is_error":true,"content":"boom"}]}}),
            json!({"type":"assistant","timestamp":ts(t0 + 100),"message":{"content":[{"type":"tool_use","name":"Bash","input":{}}]}}),
            // Embrulho de comando de barra: não é prompt.
            json!({"type":"user","timestamp":ts(t0 + 110),"message":{"content":"<command-name>/clear</command-name>"}}),
            // Subagente e meta: ignorados.
            json!({"type":"user","isSidechain":true,"timestamp":ts(t0 + 120),"message":{"content":"subagente"}}),
            json!({"type":"user","isMeta":true,"timestamp":ts(t0 + 130),"message":{"content":"meta"}}),
            json!({"type":"user","timestamp":ts(t0 + 200),"cwd":"/home/ana/meu-projeto","message":{"content":[{"type":"text","text":"de novo"}]}}),
            json!({"type":"assistant","timestamp":ts(t0 + 260),"message":{"content":[{"type":"text","text":"feito"}]}}),
        ];
        let mut text: String = lines.iter().map(|l| l.to_string() + "\n").collect();
        text += "{\"type\":\"user\",\"timestamp\""; // linha pela metade
        let file = proj.join("sessao.jsonl");
        std::fs::write(&file, &text).unwrap();

        let mut store = StatsStore::default();
        store.scan(&tmp.join(".claude/projects"));
        let s = store.snapshot();
        assert_eq!(s.prompts, 2);
        assert_eq!(s.commands, 2);
        assert_eq!(s.failures, 1);
        let day = day_key_epoch(t0 as f64);
        assert_eq!(s.days.iter().cloned().collect::<Vec<_>>(), vec![day.clone()]);
        assert_eq!(s.prompts_by_day[&day], 2);
        assert_eq!(s.prompts_by_day_project[&day]["meu-projeto"], 2);
        assert_eq!(s.last_prompt, Some((t0 + 200) as f64));
        // Primeiro prompt: até o próximo (200 s, como na versão Mac); segundo, ainda aberto: 60 s.
        assert_eq!(s.work_by_day[&day], 200.0 + 60.0);
        let hour = local(t0 as f64).hour() as usize;
        assert_eq!(s.prompts_by_hour[hour], 2);
        assert_eq!(s.prompts_by_hour.iter().sum::<u64>(), 2);
        assert_eq!(s.weekend, matches!(local(t0 as f64).weekday().num_days_from_sunday(), 0 | 6));

        // Completa a linha pela metade e acrescenta: só o novo é lido.
        let more = format!(":\"{}\",\"message\":{{\"content\":\"terceiro\"}}}}\n", ts(t0 + 400));
        let mut f = std::fs::OpenOptions::new().append(true).open(&file).unwrap();
        std::io::Write::write_all(&mut f, more.as_bytes()).unwrap();
        store.scan(&tmp.join(".claude/projects"));
        let s2 = store.snapshot();
        assert_eq!(s2.prompts, 3);
        assert_eq!(s2.commands, 2);
        assert_eq!(s2.work_by_day[&day], 200.0 + 200.0 + 0.0);

        let today = NaiveDate::parse_from_str(&day, "%Y-%m-%d").unwrap();
        let j = s2.to_json(today);
        assert_eq!(j["promptsToday"], json!(3));
        assert_eq!(j["streak"], json!(1));
        assert_eq!(j["promptsByHour"].as_array().unwrap().len(), 24);
        let _ = std::fs::remove_dir_all(&tmp);
    }

    #[test]
    fn streaks() {
        let mut s = UsageStats::default();
        for d in ["2026-11-01", "2026-11-02", "2026-11-03", "2026-11-10", "2026-11-25", "2026-11-26"] {
            s.days.insert(d.into());
        }
        let today = NaiveDate::from_ymd_opt(2026, 11, 27).unwrap();
        assert_eq!(s.longest_streak(), 3);
        assert_eq!(s.streak(today), 2); // ainda não usou hoje: conta até ontem
        s.days.insert("2026-11-27".into());
        assert_eq!(s.streak(today), 3);
        assert_eq!(s.streak(today + Duration::days(2)), 0);
    }
}

/// Conferência manual, só leitura: `cargo test real_scan -- --ignored --nocapture`.
#[cfg(test)]
mod real {
    use super::*;

    #[test]
    #[ignore]
    fn real_scan() {
        let t = std::time::Instant::now();
        let mut store = StatsStore::default();
        store.scan(&crate::paths::projects_dir());
        let s = store.snapshot();
        let today = Local::now().date_naive();
        println!("lido em {:?}", t.elapsed());
        println!(
            "prompts {} · comandos {} · falhas {} · dias {} · seguidos {} (recorde {}) · hoje {} prompts, {:.0} min",
            s.prompts, s.commands, s.failures, s.days.len(), s.streak(today), s.longest_streak(), s.prompts_today(today), s.work_today(today) / 60.0
        );
        println!("por hora {:?}", s.prompts_by_hour);
        println!("projetos {}", s.prompts_by_day_project.values().flat_map(|m| m.keys()).collect::<BTreeSet<_>>().len());
        println!("madrugador {} coruja {} fim de semana {} · último prompt {:?}", s.early_bird, s.night_owl, s.weekend, s.last_prompt);
        let unlocked: Vec<&str> = crate::achievements::ALL
            .iter()
            .filter(|a| (a.check)(&s, &crate::achievements::Extras::default()))
            .map(|a| a.id)
            .collect();
        println!("conquistas pelas estatísticas: {unlocked:?}");
        let xp = crate::pet::xp(&s, unlocked.len());
        println!("xp {xp} · nível {} ({})", crate::pet::level(xp), crate::pet::title(crate::pet::level(xp)));
        let t2 = std::time::Instant::now();
        store.scan(&crate::paths::projects_dir());
        println!("segunda passada (só o novo) em {:?}", t2.elapsed());
    }
}
