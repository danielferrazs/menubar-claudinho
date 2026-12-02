//! "Sem limite de uso" (porte de UsageLimit em Extras.swift): vem do hook (StopFailure com
//! `rate_limit`, arquivo `~/.claude/claudebar/limit`) ou dos dados da status line, quando há.
//! Diz quando volta, se der para saber.

use crate::paths;
use chrono::{DateTime, Duration, Local, TimeZone};
use regex::Regex;
use std::sync::{Mutex, OnceLock};

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Limited {
    pub until: Option<f64>, // epoch em segundos
    pub week: bool,
}

/// Uso do plano (status line da versão Mac, em `~/.claude/claudebar/status/*.json`, se existir).
#[derive(Default, Clone, Copy)]
struct Limits {
    five_hour: Option<f64>,
    five_reset: Option<f64>,
    week: Option<f64>,
    week_reset: Option<f64>,
}

fn read_limits() -> Option<Limits> {
    let dir = paths::dir("status");
    let newest = std::fs::read_dir(dir)
        .ok()?
        .flatten()
        .filter(|e| e.path().extension().is_some_and(|x| x == "json"))
        .max_by_key(|e| e.metadata().and_then(|m| m.modified()).ok())?;
    let v: serde_json::Value = serde_json::from_str(&std::fs::read_to_string(newest.path()).ok()?).ok()?;
    let rl = &v["rate_limits"];
    Some(Limits {
        five_hour: rl["five_hour"]["used_percentage"].as_f64(),
        five_reset: rl["five_hour"]["resets_at"].as_f64(),
        week: rl["seven_day"]["used_percentage"].as_f64(),
        week_reset: rl["seven_day"]["resets_at"].as_f64(),
    })
}

static CACHE: Mutex<Option<(f64, Option<Limited>)>> = Mutex::new(None);

/// `None` = sem limite. (Olha no máximo a cada 2 s.)
pub fn current() -> Option<Limited> {
    let t = paths::now();
    let mut g = CACHE.lock().unwrap();
    if let Some((at, v)) = *g {
        if t - at < 2.0 {
            return v;
        }
    }
    let v = compute(t);
    *g = Some((t, v));
    v
}

fn compute(now: f64) -> Option<Limited> {
    let limits = read_limits();
    if let Some(l) = limits {
        if let (Some(w), Some(r)) = (l.week, l.week_reset) {
            if w >= 99.5 && r > now {
                return Some(Limited { until: Some(r), week: true });
            }
        }
        if let (Some(f), Some(r)) = (l.five_hour, l.five_reset) {
            if f >= 99.5 && r > now {
                return Some(Limited { until: Some(r), week: false });
            }
        }
    }
    let file = paths::base().join("limit");
    let text = std::fs::read_to_string(&file).ok()?;
    let r = from_note(&text, limits.and_then(|l| l.five_reset), now);
    if r.is_none() {
        let _ = std::fs::remove_file(&file); // já passou
    }
    r
}

/// O recado do hook: hora na linha 1, depois a mensagem e os detalhes do erro.
fn from_note(text: &str, five_reset: Option<f64>, now: f64) -> Option<Limited> {
    let mut lines = text.split('\n');
    let at: f64 = lines.next()?.trim().parse().ok()?;
    let rest = lines.collect::<Vec<_>>().join(" ");
    let low = rest.to_lowercase();
    let week = low.contains("week") || low.contains("seman");
    let finish = |until: f64| if until > now { Some(Limited { until: Some(until), week }) } else { None };
    if let Some(r) = five_reset {
        if r > at && !week {
            return finish(r);
        }
    }
    let hit = Local.timestamp_opt(at as i64, 0).single()?;
    if let Some(until) = reset_time(&rest, hit) {
        return finish(until.timestamp() as f64);
    }
    // Sem hora na mensagem: supõe que dura no máximo 5 horas.
    if now - at < 5.0 * 3600.0 {
        Some(Limited { until: None, week })
    } else {
        None
    }
}

fn re(cell: &'static OnceLock<Regex>, pat: &str) -> &'static Regex {
    cell.get_or_init(|| Regex::new(pat).unwrap())
}

/// Acha "reset(s) (at) 7pm", "5:30 PM", "às 19h", "17:00" ou "in 2 hours / 30 minutes".
pub fn reset_time(text: &str, after: DateTime<Local>) -> Option<DateTime<Local>> {
    static HOURS: OnceLock<Regex> = OnceLock::new();
    static MINUTES: OnceLock<Regex> = OnceLock::new();
    static CLOCK: OnceLock<Regex> = OnceLock::new();
    let t = text.to_lowercase();
    if let Some(c) = re(&HOURS, r"in (\d+) (hour|hora)s?").captures(&t) {
        let n: i64 = c[1].parse().ok()?;
        return Some(after + Duration::hours(n));
    }
    if let Some(c) = re(&MINUTES, r"in (\d+) (minute|minuto)s?").captures(&t) {
        let n: i64 = c[1].parse().ok()?;
        return Some(after + Duration::minutes(n));
    }
    let c = re(&CLOCK, r"(reset|volta|renova)[^0-9]{0,20}(\d{1,2})(?::(\d{2}))?\s*(am|pm|h)?").captures(&t)?;
    let mut h: u32 = c[2].parse().ok()?;
    if h > 23 {
        return None;
    }
    let min: u32 = c.get(3).and_then(|m| m.as_str().parse().ok()).unwrap_or(0);
    match c.get(4).map(|m| m.as_str()) {
        Some("pm") if h < 12 => h += 12,
        Some("am") if h == 12 => h = 0,
        _ => {}
    }
    let naive = after.date_naive().and_hms_opt(h, min.min(59), 0)?;
    let mut d = Local.from_local_datetime(&naive).earliest().unwrap_or(after);
    if d <= after {
        d += Duration::days(1);
    }
    Some(d)
}

/// "Volta em 2h13min", "Volta em 25min", "Volta em 2d 4h".
/// English: "Back in 2h 13m", "Back in 25m", "Back in 2d 4h".
pub fn back_in(until: Option<f64>, now: f64) -> String {
    let pt = crate::lang::is_pt();
    let Some(until) = until else { return if pt { "Volta em breve" } else { "Back soon" }.into() };
    let s = ((until - now) as i64).max(60);
    let (d, h, m) = (s / 86400, s % 86400 / 3600, s % 3600 / 60);
    let when = if d > 0 {
        format!("{d}d {h}h")
    } else if h > 0 {
        if pt { format!("{h}h{m:02}min") } else { format!("{h}h {m:02}m") }
    } else if pt {
        format!("{m}min")
    } else {
        format!("{m}m")
    };
    format!("{} {when}", if pt { "Volta em" } else { "Back in" })
}

#[cfg(test)]
mod tests {
    use super::*;
    use chrono::Timelike;

    fn at(h: u32, m: u32) -> DateTime<Local> {
        Local.with_ymd_and_hms(2026, 11, 27, h, m, 0).unwrap()
    }

    #[test]
    fn reset_times() {
        let after = at(14, 10);
        let r = reset_time("5-hour limit reached ∙ resets 7pm", after).unwrap();
        assert_eq!((r.hour(), r.minute(), r.date_naive()), (19, 0, after.date_naive()));
        let r = reset_time("Limit reached · resets at 5:30 PM (America/Sao_Paulo)", after).unwrap();
        assert_eq!((r.hour(), r.minute()), (17, 30));
        let r = reset_time("O limite volta às 19h", after).unwrap();
        assert_eq!(r.hour(), 19);
        let r = reset_time("renova 17:00", after).unwrap();
        assert_eq!((r.hour(), r.minute()), (17, 0));
        // Já passou hoje: amanhã.
        let r = reset_time("resets 9am", after).unwrap();
        assert_eq!((r.hour(), r.date_naive()), (9, after.date_naive().succ_opt().unwrap()));
        let r = reset_time("resets 12am", after).unwrap();
        assert_eq!(r.hour(), 0);
        assert_eq!(reset_time("try again in 2 hours", after).unwrap(), after + Duration::hours(2));
        assert_eq!(reset_time("tente de novo in 30 minutos", after).unwrap(), after + Duration::minutes(30));
        assert_eq!(reset_time("resets 99", after), None);
        assert_eq!(reset_time("rate limited", after), None);
    }

    #[test]
    fn back_in_text() {
        assert_eq!(back_in(None, 0.0), "Volta em breve");
        assert_eq!(back_in(Some(25.0 * 60.0 + 5.0), 0.0), "Volta em 25min");
        assert_eq!(back_in(Some(2.0 * 3600.0 + 13.0 * 60.0), 0.0), "Volta em 2h13min");
        assert_eq!(back_in(Some(2.0 * 86400.0 + 4.0 * 3600.0 + 60.0), 0.0), "Volta em 2d 4h");
        assert_eq!(back_in(Some(10.0), 0.0), "Volta em 1min");
        crate::lang::test_set(false, "US");
        assert_eq!(back_in(None, 0.0), "Back soon");
        assert_eq!(back_in(Some(2.0 * 3600.0 + 13.0 * 60.0), 0.0), "Back in 2h 13m");
        assert_eq!(back_in(Some(25.0 * 60.0 + 5.0), 0.0), "Back in 25m");
    }

    #[test]
    fn notes() {
        let hit = at(14, 10).timestamp() as f64;
        let note = format!("{}\nYou've hit your limit · resets 7pm\n\n", hit as i64);
        let l = from_note(&note, None, hit + 60.0).unwrap();
        assert_eq!(l.until, Some(at(19, 0).timestamp() as f64));
        assert!(!l.week);
        // Já voltou.
        assert_eq!(from_note(&note, None, at(19, 1).timestamp() as f64), None);
        // Sem hora: até 5 horas.
        let note = format!("{}\nWeekly limit reached\n", hit as i64);
        let l = from_note(&note, None, hit + 3600.0).unwrap();
        assert_eq!(l, Limited { until: None, week: true });
        assert_eq!(from_note(&note, None, hit + 6.0 * 3600.0), None);
        assert_eq!(from_note("lixo", None, hit), None);
    }
}
