//! As 38 conquistas (porte de Stats.swift).

use crate::holidays::{self, Birthday};
use crate::pet;
use crate::settings::Data;
use crate::stats::UsageStats;
use chrono::NaiveDate;
use serde_json::{json, Value};

/// O que as estatísticas não veem, guardado pelo próprio app.
#[derive(Default, Clone)]
pub struct Extras {
    pub multitask: bool,       // 3 sessões trabalhando ao mesmo tempo
    pub dances_seen: usize,    // danças diferentes vistas
    pub birthday_coding: bool, // usou o Claude Code no seu aniversário
    pub music_played: bool,    // dançou no ritmo de uma música
    pub surprises: i64,        // surpresinhas vistas
    pub outfit_pieces: usize,  // peças vestidas agora
    pub weather_set: bool,     // cidade para o clima
    pub birthdays: Vec<Birthday>,
    pub unlocked_count: usize, // para o XP (conquistas de nível)
}

impl Extras {
    pub fn from(d: &Data, birthdays: Vec<Birthday>) -> Extras {
        Extras {
            multitask: d.multitask,
            dances_seen: d.dances_seen.len(),
            birthday_coding: d.birthday_coding,
            music_played: d.music_played,
            surprises: d.surprises,
            outfit_pieces: pet::worn(&d.outfit).len(),
            weather_set: !d.city.trim().is_empty(),
            birthdays,
            unlocked_count: d.unlocked.len(),
        }
    }
}

pub struct Achievement {
    pub id: &'static str,
    pub emoji: &'static str,
    pub title: &'static str,
    pub detail: &'static str,
    pub check: fn(&UsageStats, &Extras) -> bool,
}

const fn a(id: &'static str, emoji: &'static str, title: &'static str, detail: &'static str, check: fn(&UsageStats, &Extras) -> bool) -> Achievement {
    Achievement { id, emoji, title, detail, check }
}

fn level(s: &UsageStats, e: &Extras) -> i64 {
    pet::level(pet::xp(s, e.unlocked_count))
}

fn festive(s: &UsageStats, e: &Extras) -> bool {
    s.days.iter().filter_map(|d| NaiveDate::parse_from_str(d, "%Y-%m-%d").ok()).any(|d| holidays::on(d, &e.birthdays).is_some())
}

fn projects(s: &UsageStats) -> usize {
    let mut set = std::collections::BTreeSet::new();
    for m in s.prompts_by_day_project.values() {
        for k in m.keys().filter(|k| !k.starts_with("scratch-")) {
            set.insert(k.as_str());
        }
    }
    set.len()
}

fn max_day(s: &UsageStats) -> u64 {
    s.prompts_by_day.values().copied().max().unwrap_or(0)
}

pub const ALL: [Achievement; 38] = [
    a("first", "👋", "Olá, Claude", "Mandou o primeiro prompt", |s, _| s.prompts >= 1),
    a("p100", "💬", "Papo bom", "100 prompts", |s, _| s.prompts >= 100),
    a("p1000", "🗣️", "Tagarela", "1.000 prompts", |s, _| s.prompts >= 1000),
    a("c100", "⌨️", "Mão na massa", "100 comandos rodados", |s, _| s.commands >= 100),
    a("c1000", "🚀", "Máquina de comandos", "1.000 comandos rodados", |s, _| s.commands >= 1000),
    a("f10", "🐛", "Errar é humano", "10 comandos que deram erro", |s, _| s.failures >= 10),
    a("s3", "🔥", "Esquentando", "3 dias seguidos", |s, _| s.longest_streak() >= 3),
    a("s7", "🔥", "Semana on fire", "7 dias seguidos", |s, _| s.longest_streak() >= 7),
    a("s30", "🌋", "Vulcão", "30 dias seguidos", |s, _| s.longest_streak() >= 30),
    a("d50", "📅", "Veterano", "50 dias usando o Claude", |s, _| s.days.len() >= 50),
    a("early", "🌅", "Madrugador", "Um prompt entre 5h e 7h", |s, _| s.early_bird),
    a("owl", "🦉", "Coruja", "Um prompt entre meia-noite e 4h", |s, _| s.night_owl),
    a("weekend", "🏖️", "Nem no fim de semana", "Usou num sábado ou domingo", |s, _| s.weekend),
    a("multi", "🧠", "Multitarefa", "3 sessões trabalhando ao mesmo tempo", |_, e| e.multitask),
    a("dancer", "🕺", "Pé de valsa", "Viu as 5 danças", |_, e| e.dances_seen >= 5),
    a("bday", "🥳", "Codando no aniversário", "Usou o Claude no seu aniversário", |_, e| e.birthday_coding),
    // Volume
    a("p500", "📣", "Conversador", "500 prompts", |s, _| s.prompts >= 500),
    a("p5000", "🏛️", "Lenda do papo", "5.000 prompts", |s, _| s.prompts >= 5000),
    a("c5000", "🤖", "Terminal humano", "5.000 comandos rodados", |s, _| s.commands >= 5000),
    a("f100", "🪲", "Caçador de bugs", "100 comandos que deram erro (e seguiu em frente)", |s, _| s.failures >= 100),
    // Dias
    a("s14", "📆", "Duas semanas firme", "14 dias seguidos", |s, _| s.longest_streak() >= 14),
    a("s100", "💯", "Centenário", "100 dias seguidos", |s, _| s.longest_streak() >= 100),
    a("d100", "🗓️", "Cem dias", "100 dias usando o Claude", |s, _| s.days.len() >= 100),
    a("d365", "🎂", "Um ano juntos", "365 dias usando o Claude", |s, _| s.days.len() >= 365),
    // Intensidade
    a("busy50", "⚡", "Dia cheio", "50 prompts num dia só", |s, _| max_day(s) >= 50),
    a("busy100", "🏃", "Maratona", "100 prompts num dia só", |s, _| max_day(s) >= 100),
    a("work8", "💼", "Expediente completo", "O Claude trabalhou 8 horas num dia", |s, _| {
        s.work_by_day.values().copied().fold(0.0, f64::max) >= 8.0 * 3600.0
    }),
    a("work100", "⏳", "Cem horas", "O Claude trabalhou 100 horas pra você", |s, _| s.work_by_day.values().sum::<f64>() >= 100.0 * 3600.0),
    a("hours12", "🕰️", "Qualquer hora", "Usou em 12 horários diferentes do dia", |s, _| s.prompts_by_hour.iter().filter(|n| **n > 0).count() >= 12),
    a("projects5", "🧭", "Explorador", "Usou em 5 projetos diferentes", |s, _| projects(s) >= 5),
    a("festive", "🎉", "Festeiro", "Usou o Claude numa data especial", festive),
    // Níveis
    a("lvl10", "⭐", "Nível 10", "Chegou ao nível 10", |s, e| level(s, e) >= 10),
    a("lvl20", "🌟", "Nível 20", "Chegou ao nível 20", |s, e| level(s, e) >= 20),
    // O Claudinho
    a("style", "👔", "Estiloso", "Vestiu uma peça em cada lugar ao mesmo tempo", |_, e| e.outfit_pieces >= 3),
    a("dj", "🎧", "DJ", "Fez o Claudinho dançar no ritmo de uma música", |_, e| e.music_played),
    a("surprise10", "🎁", "Cheio de surpresas", "Viu 10 surpresas do Claudinho", |_, e| e.surprises >= 10),
    a("weather", "🌦️", "Meteorologista", "Configurou o clima da sua cidade", |_, e| e.weather_set),
    a("family", "👨‍👩‍👧", "Família reunida", "Cadastrou 5 aniversários", |_, e| e.birthdays.len() >= 5),
];

/// Desbloqueia o que já foi conquistado e devolve as novas. A primeira vez (o histórico de
/// antes do app acompanhar as conquistas) desbloqueia em silêncio.
pub fn evaluate(s: &UsageStats, e: &Extras, d: &mut Data, now: f64) -> Vec<&'static Achievement> {
    let mut fresh = vec![];
    for a in ALL.iter() {
        if !d.unlocked.contains_key(a.id) && (a.check)(s, e) {
            d.unlocked.insert(a.id.into(), now);
            fresh.push(a);
        }
    }
    if !d.achievements_initialized {
        d.achievements_initialized = true;
        return vec![];
    }
    fresh
}

/// O formato de `get_achievements`.
pub fn list_json(d: &Data) -> Value {
    Value::Array(
        ALL.iter()
            .map(|a| json!({ "id": a.id, "emoji": a.emoji, "title": a.title, "detail": a.detail, "unlockedAt": d.unlocked.get(a.id) }))
            .collect(),
    )
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ids_are_unique() {
        let mut ids: Vec<&str> = ALL.iter().map(|a| a.id).collect();
        ids.sort();
        ids.dedup();
        assert_eq!(ids.len(), 38);
    }

    #[test]
    fn first_evaluation_is_silent_then_celebrates() {
        let mut d = Data::default();
        let mut s = UsageStats { prompts: 1, ..Default::default() };
        s.days.insert("2026-11-25".into());
        let e = Extras::default();
        assert!(evaluate(&s, &e, &mut d, 10.0).is_empty());
        assert_eq!(d.unlocked.get("first"), Some(&10.0));
        assert!(d.achievements_initialized);
        // Nada novo: nada a comemorar.
        assert!(evaluate(&s, &e, &mut d, 20.0).is_empty());
        // 100 prompts e um dia especial (Natal): duas novas.
        s.prompts = 100;
        s.days.insert("2025-12-25".into());
        let fresh: Vec<&str> = evaluate(&s, &e, &mut d, 30.0).iter().map(|a| a.id).collect();
        assert_eq!(fresh, vec!["p100", "festive"]);
        assert_eq!(d.unlocked.get("first"), Some(&10.0));
        // Extras: danças, guarda-roupa, família.
        let mut e = Extras { dances_seen: 5, outfit_pieces: 3, surprises: 10, weather_set: true, ..Default::default() };
        e.birthdays = holidays::parse_birthdays("1/1 A\n2/2 B\n3/3 C\n4/4 D\n5/5 E\n");
        let fresh: Vec<&str> = evaluate(&s, &e, &mut d, 40.0).iter().map(|a| a.id).collect();
        assert_eq!(fresh, vec!["dancer", "style", "surprise10", "weather", "family"]);
        let j = list_json(&d);
        assert_eq!(j.as_array().unwrap().len(), 38);
        assert_eq!(j[0]["unlockedAt"], json!(10.0));
        assert_eq!(j[2]["unlockedAt"], Value::Null);
    }

    #[test]
    fn streak_projects_and_levels() {
        let mut s = UsageStats::default();
        for d in ["2026-01-01", "2026-01-02", "2026-01-03"] {
            s.days.insert(d.into());
        }
        for (i, p) in ["a", "b", "c", "d", "scratch-1", "e"].iter().enumerate() {
            s.prompts_by_day_project.entry(format!("2026-01-0{}", i % 3 + 1)).or_default().insert(p.to_string(), 1);
        }
        let e = Extras::default();
        let ok = |id: &str| (ALL.iter().find(|a| a.id == id).unwrap().check)(&s, &e);
        assert!(ok("s3"));
        assert!(!ok("s7"));
        assert!(ok("projects5"));
        assert!(ok("festive")); // 1º de janeiro
        assert!(!ok("lvl10"));
        s.prompts = 810;
        let ok = |id: &str| (ALL.iter().find(|a| a.id == id).unwrap().check)(&s, &e);
        assert!(ok("lvl10"));
    }
}
