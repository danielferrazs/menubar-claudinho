//! Lê `~/.claude/claudebar/` e decide o que o Claudinho mostra (porte do StatusModel da versão Mac).

use crate::paths::{self, now};
use serde::Serialize;

#[derive(Clone)]
struct Session { id: String, state: String, since: f64, work: f64, updated: f64, tool: String }

#[derive(Serialize, Clone, PartialEq, Debug)]
pub struct Status {
    pub mood: String,             // idle | working | waiting | done
    pub title: String,
    pub subtitle: String,
    pub request: Option<String>,  // o que o Claude pede para fazer (Permitir / Negar)
    pub request_session: Option<String>,
    pub sleeping: bool,
}

const DONE_HOLD: f64 = 60.0;
const STALE_WORKING: f64 = 20.0 * 60.0;

/// As palavrinhas de quando ele está trabalhando (as mesmas da versão Mac).
const VERBS: [&str; 28] = [
    "Forjando", "Matutando", "Cozinhando", "Tramando", "Rabiscando", "Maquinando", "Bolando",
    "Garimpando", "Lapidando", "Ruminando", "Tricotando", "Cogitando", "Claudeando", "Fuçando",
    "Esculpindo", "Ponderando", "Burilando", "Martelando", "Costurando", "Pensando", "Marinando",
    "Remexendo", "Fermentando", "Arquitetando", "Destrinchando", "Engenhando", "Peneirando", "Moldando",
];

fn read_sessions() -> Vec<Session> {
    let dir = paths::dir("sessions");
    let t = now();
    let mut out = vec![];
    for e in std::fs::read_dir(&dir).into_iter().flatten().flatten() {
        let name = e.file_name().to_string_lossy().to_string();
        if name.starts_with('.') || name.ends_with(".tmp") { continue; }
        let Ok(s) = std::fs::read_to_string(e.path()) else { continue };
        let p: Vec<&str> = s.trim().splitn(5, ' ').collect();
        if p.len() < 4 { continue; }
        let (Ok(since), Ok(work), Ok(up)) = (p[1].parse::<f64>(), p[2].parse::<f64>(), p[3].parse::<f64>()) else { continue };
        if t - up > 12.0 * 3600.0 { let _ = std::fs::remove_file(e.path()); continue; }   // sessão abandonada
        out.push(Session { id: name, state: p[0].into(), since, work, updated: up, tool: p.get(4).unwrap_or(&"").to_string() });
    }
    out
}

fn read_lines(path: std::path::PathBuf) -> Vec<String> {
    std::fs::read_to_string(path).map(|s| s.lines().map(String::from).collect()).unwrap_or_default()
}

fn short(s: &str, n: usize) -> String {
    if s.chars().count() > n { format!("{}…", s.chars().take(n - 1).collect::<String>()) } else { s.to_string() }
}

pub fn label(tool: &str, detail: &str) -> String {
    let d = short(detail, 46);
    let or = |empty: &str, with: String| if d.is_empty() { empty.to_string() } else { with };
    match tool {
        "" => "Pensando".into(),
        "Bash" | "PowerShell" => or("Rodando um comando", format!("$ {d}")),
        "BashOutput" | "KillShell" => "Rodando um comando".into(),
        "Edit" | "MultiEdit" | "Write" | "NotebookEdit" => or("Editando arquivos", format!("Editando {d}")),
        "Read" => or("Lendo arquivos", format!("Lendo {d}")),
        "Grep" | "Glob" | "LS" => or("Buscando no código", format!("Buscando “{d}”")),
        "WebFetch" => or("Navegando na web", format!("Abrindo {d}")),
        "WebSearch" => or("Pesquisando na web", format!("Pesquisando “{d}”")),
        "Task" | "Agent" => or("Rodando um subagente", format!("Subagente: {d}")),
        "TodoWrite" => "Planejando".into(),
        t if t.starts_with("mcp__") => "Usando uma ferramenta".into(),
        t => t.into(),
    }
}

pub fn duration(s: f64) -> String {
    let s = s.max(0.0) as i64;
    if s < 60 { format!("{s}s") } else if s < 3600 { format!("{}m {}s", s / 60, s % 60) } else { format!("{}h {}m", s / 3600, s % 3600 / 60) }
}

/// Monta o status. `idle_for`: há quantos segundos está parado (para cochilar).
pub fn compute(idle_for: f64) -> Status {
    let t = now();
    let sessions = read_sessions();
    let waiting: Vec<&Session> = sessions.iter().filter(|s| s.state == "waiting").collect();
    let mut working: Vec<&Session> = sessions.iter().filter(|s| s.state == "working" && t - s.updated < STALE_WORKING).collect();
    let done: Vec<&Session> = sessions.iter().filter(|s| s.state == "done" && t - s.since < DONE_HOLD).collect();

    // Pedido de permissão mais antigo (o hook desiste depois de 25 s).
    let mut request: Option<(String, f64, String)> = None;
    for e in std::fs::read_dir(paths::dir("requests")).into_iter().flatten().flatten() {
        let name = e.file_name().to_string_lossy().to_string();
        if name.ends_with(".tmp") { continue; }
        let l = read_lines(e.path());
        let Some(at) = l.first().and_then(|s| s.parse::<f64>().ok()) else { continue };
        if t - at > 30.0 { continue; }
        let lbl = label(l.get(1).map(|s| s.as_str()).unwrap_or(""), l.get(2).map(|s| s.as_str()).unwrap_or(""));
        if request.as_ref().map_or(true, |r| at < r.1) { request = Some((name, at, lbl)); }
    }

    let mk = |mood: &str, title: String, subtitle: String| Status {
        mood: mood.into(), title, subtitle,
        request: request.as_ref().map(|r| r.2.clone()), request_session: request.as_ref().map(|r| r.0.clone()), sleeping: false,
    };

    if !waiting.is_empty() || request.is_some() {
        if let Some(r) = &request { return mk("waiting", "Permitir?".into(), r.2.clone()); }
        let n = waiting.len();
        return mk("waiting", "Precisa de você".into(),
                  if n > 1 { format!("{n} sessões pedindo permissão") } else { "O Claude está pedindo permissão".into() });
    }
    if !working.is_empty() {
        working.sort_by(|a, b| b.updated.partial_cmp(&a.updated).unwrap());
        let s = working[0];
        let a = read_lines(paths::dir("activity").join(&s.id));
        let detail = if a.first().map(|x| x == &s.tool).unwrap_or(false) { a.get(1).cloned().unwrap_or_default() } else { String::new() };
        let mut sub = format!("{} · {}", label(&s.tool, &detail), duration(t - s.work));
        if working.len() > 1 { sub += &format!(" · {} sessões", working.len()); }
        let seed = (s.work as i64).rem_euclid(VERBS.len() as i64) as usize;
        let verb = VERBS[(seed + ((t - s.work) / 3.2) as usize * 11) % VERBS.len()];
        let dots = ".".repeat(((t * 2.5) as usize) % 4);
        return mk("working", format!("{verb}{dots}"), sub);
    }
    if let Some(s) = done.iter().max_by(|a, b| a.since.partial_cmp(&b.since).unwrap()) {
        let sub = if s.work > 0.0 && s.since > s.work { format!("Terminou em {}", duration(s.since - s.work)) } else { "Tudo pronto".into() };
        return mk("done", "Feito!".into(), sub);
    }
    // Parado: sem limite de uso? dormindo? ou só esperando.
    if paths::base().join("limit").exists() {
        let at = read_lines(paths::base().join("limit")).first().and_then(|s| s.parse::<f64>().ok()).unwrap_or(0.0);
        if t - at < 5.0 * 3600.0 { return mk("idle", "Sem limite de uso".into(), "Volta em breve".into()); }
    }
    let mut st = mk("idle", "Pronto".into(), "Esperando seu prompt".into());
    if idle_for > 600.0 {
        st.title = "Dormindo".into();
        st.subtitle = "zzz… manda um prompt pra me acordar".into();
        st.sleeping = true;
    }
    st
}

/// Responde ao pedido de permissão: "allow", "deny" ou "dialog" (deixa para o pedido normal).
pub fn answer(session: &str, value: &str) {
    paths::write_atomic(&paths::dir("answers").join(session), value);
    let _ = std::fs::remove_file(paths::dir("requests").join(session));
}
