//! A personalidade do Claudinho (porte do StatusModel da versão Mac): danças, datas especiais,
//! café e almoço, bateria, facepalm quando um comando falha, surpresinhas, conquistas e níveis.
//! Recebe o status "cru" (de status.rs) e devolve o que o painel, a tirinha e a janela mostram.

use crate::achievements::{self, Extras};
use crate::holidays::{self, Holiday};
use crate::lang::{is_pt, t as tr};
use crate::paths;
use crate::pet;
use crate::settings;
use crate::stats::{self, UsageStats};
use crate::status::{self, DanceStyle, Scene, SpecialKind, Status, Timed};
use crate::weather;
use chrono::{Local, Timelike};
use serde_json::Value;
use std::collections::{HashMap, VecDeque};

pub const DANCE_DURATION: f64 = 4.2;
pub const DANCE_STYLES: u32 = 5;

#[derive(Clone)]
struct Special {
    kind: &'static str,
    start: f64,
    until: f64,
    title: String,
    subtitle: String,
    alert: bool,
}

/// Uma cena que toma conta por uns segundos (surpresas e "Ver no Claudinho" da galeria).
#[derive(Clone)]
struct Showcase {
    until: f64,
    status: Status,
}

#[derive(Clone, Copy, PartialEq, Debug)]
pub struct BatteryState {
    pub level: i64,
    pub plugged: bool,
}

fn read_battery() -> Option<BatteryState> {
    let manager = starship_battery::Manager::new().ok()?;
    let b = manager.batteries().ok()?.flatten().next()?;
    let level = (b.state_of_charge().get::<starship_battery::units::ratio::percent>()).round() as i64;
    let plugged = matches!(b.state(), starship_battery::State::Charging | starship_battery::State::Full);
    Some(BatteryState { level, plugged })
}

/// O erro mais novo depois de `after` (o hook grava em `errors/<sessão>`: hora e a primeira linha).
fn newest_error(after: f64) -> Option<(f64, String)> {
    let mut best: Option<(f64, String)> = None;
    for e in std::fs::read_dir(paths::dir("errors")).into_iter().flatten().flatten() {
        let name = e.file_name().to_string_lossy().to_string();
        if name.starts_with('.') || name.ends_with(".tmp") {
            continue;
        }
        let Ok(s) = std::fs::read_to_string(e.path()) else { continue };
        let mut lines = s.split('\n');
        let Some(at) = lines.next().and_then(|l| l.trim().parse::<f64>().ok()) else { continue };
        if at > after && best.as_ref().is_none_or(|b| at > b.0) {
            best = Some((at, lines.next().unwrap_or("").to_string()));
        }
    }
    best
}

fn rand_in(lo: f64, hi: f64) -> f64 {
    lo + fastrand::f64() * (hi - lo)
}

pub struct Engine {
    // A dança (5 toques no Claudinho, datas especiais, conquistas).
    dance_start: Option<f64>,
    dance_style: u32,
    next_dance_style: u32,
    greeting: Option<Holiday>, // mostrado enquanto dança, no lugar do de hoje
    next_auto_dance: f64,
    // Cenas curtas.
    special: Option<Special>,
    showcase: Option<Showcase>,
    breaks_shown: HashMap<&'static str, String>,
    last_error_seen: f64,
    battery: Option<BatteryState>,
    last_battery_read: f64,
    next_surprise: f64,
    // Comemorações na fila (uma a cada 9 s).
    celebrations: VecDeque<(f64, Holiday)>,
    /// Alguém pediu uma nova olhada nas conquistas (dança vista, surpresa, multitarefa…).
    pub achievements_dirty: bool,
    // O humor "de verdade" (das sessões) e desde quando.
    base_mood: String,
    base_since: f64,
}

impl Engine {
    pub fn new() -> Engine {
        let now = paths::now();
        Engine {
            dance_start: None,
            dance_style: 0,
            next_dance_style: 0,
            greeting: None,
            next_auto_dance: now + 8.0,
            special: None,
            showcase: None,
            breaks_shown: HashMap::new(),
            last_error_seen: now,
            battery: None,
            last_battery_read: 0.0,
            next_surprise: now + rand_in(150.0, 420.0),
            celebrations: VecDeque::new(),
            achievements_dirty: false,
            base_mood: "idle".into(),
            base_since: now,
        }
    }

    pub fn is_dancing(&self, now: f64) -> bool {
        self.dance_start.is_some_and(|d| now - d < DANCE_DURATION)
    }

    /// Começa a próxima dança (cada chamada passa para a seguinte).
    pub fn dance(&mut self, greeting: Option<Holiday>, now: f64) {
        self.greeting = greeting;
        let style = self.next_dance_style;
        if settings::update(|d| d.dances_seen.insert(style)) {
            self.achievements_dirty = true;
        }
        self.dance_style = style;
        self.next_dance_style = (style + 1) % DANCE_STYLES;
        self.dance_start = Some(now);
    }

    fn start_special(&mut self, kind: &'static str, duration: f64, title: &str, subtitle: &str, alert: bool, now: f64) {
        self.special = Some(Special { kind, start: now, until: now + duration, title: title.into(), subtitle: subtitle.into(), alert });
    }

    fn show(&mut self, seconds: f64, status: Status, now: f64) {
        self.showcase = Some(Showcase { until: now + seconds, status });
    }

    /// Café às 10:00 e às 15:00, almoço às 12:00, uma vez por dia cada (até meia hora depois).
    fn check_breaks(&mut self, now: f64) {
        if !settings::on("breaks") {
            return;
        }
        let t = Local::now();
        let mins = t.hour() * 60 + t.minute();
        let today = stats::day_key(t.date_naive());
        let slots: [(&'static str, u32, &'static str, &str, &str); 3] = [
            ("10", 600, "coffee", tr("Hora do café ☕", "Coffee time ☕"), tr("Bora uma pausa?", "Time for a break?")),
            ("12", 720, "lunch", tr("Hora do almoço 🍽️", "Lunch time 🍽️"), tr("Saco vazio não para em pé", "Can't code on an empty stomach")),
            ("15", 900, "coffee", tr("Café da tarde ☕", "Afternoon coffee ☕"), tr("Um cafezinho pra recarregar", "A little coffee to recharge")),
        ];
        for (id, at, kind, title, sub) in slots {
            if mins >= at && mins < at + 30 && self.breaks_shown.get(id) != Some(&today) {
                self.breaks_shown.insert(id, today);
                self.start_special(kind, 8.0, title, sub, false, now);
                return;
            }
        }
    }

    fn check_battery(&mut self, now: f64) {
        if now - self.last_battery_read <= 5.0 {
            return;
        }
        self.last_battery_read = now;
        if !settings::on("battery") {
            self.battery = None;
            return;
        }
        let prev = self.battery;
        self.battery = read_battery();
        if let (Some(b), Some(p)) = (self.battery, prev) {
            if b.plugged && !p.plugged {
                self.start_special("charge", 3.6, tr("Nham! ⚡", "Yum! ⚡"), &format!("{}: {}%", tr("Carregando", "Charging"), b.level), false, now);
            }
        }
    }

    fn check_errors(&mut self, now: f64) {
        let Some((at, msg)) = newest_error(self.last_error_seen) else { return };
        self.last_error_seen = at;
        if !settings::on("errors") || now - at >= 15.0 {
            return;
        }
        let sub = if msg.is_empty() {
            tr("Um comando falhou", "A command failed").to_string()
        } else {
            format!("{}: {}", tr("Falhou", "Failed"), status::short(&msg, 50))
        };
        self.start_special("facepalm", 3.2, tr("Ops!", "Oops!"), &sub, true, now);
    }

    /// Surpresinhas de vez em quando, com ele parado.
    fn maybe_surprise(&mut self, base: &Status, now: f64) {
        if now < self.next_surprise {
            return;
        }
        self.next_surprise = now + rand_in(300.0, 900.0);
        if !settings::on("surprises")
            || base.mood != "idle"
            || self.is_dancing(now)
            || self.special.is_some()
            || self.showcase.is_some()
            || now - self.base_since >= 540.0
        // não enquanto cochila
        {
            return;
        }
        settings::update(|d| d.surprises += 1);
        self.achievements_dirty = true;
        let idle = |title: &str, subtitle: &str, scene: Scene| Status {
            mood: "idle".into(),
            title: title.into(),
            subtitle: subtitle.into(),
            request: None,
            request_session: None,
            sleeping: false,
            scene,
        };
        match fastrand::u32(0..10) {
            0 => self.start_special("coffee", 7.0, tr("Pausa pro café ☕", "Coffee break ☕"), tr("Ninguém é de ferro", "Nobody's made of steel"), false, now),
            1 => self.start_special("lunch", 7.0, tr("Lanchinho 🍽️", "Snack time 🍽️"), tr("Bateu uma fominha", "Feeling a little peckish"), false, now),
            2 | 3 => self.dance(None, now),
            4 => {
                let a = &pet::ACCESSORIES[fastrand::usize(0..pet::ACCESSORIES.len())];
                let scene = Scene { accessories: vec![a.id.into()], ..Default::default() };
                let sub = format!("{}: {}", tr("Provando", "Trying on"), a.name().to_lowercase());
                self.show(9.0, idle(tr("Desfile 👗", "Fashion show 👗"), &sub, scene), now);
            }
            5 => {
                let c = [
                    ("party", "chapéu de festa", "party hat"),
                    ("santa", "gorro de Natal", "Santa hat"),
                    ("straw", "chapéu de palha", "straw hat"),
                    ("witch", "chapéu de bruxa", "witch hat"),
                    ("crown", "coroa", "crown"),
                    ("mask", "máscara", "mask"),
                    ("bunny", "orelhinhas", "bunny ears"),
                ];
                let (costume, pt_name, en_name) = c[fastrand::usize(0..c.len())];
                let scene = Scene { costume: Some(costume.into()), ..Default::default() };
                let sub = if is_pt() { format!("Hoje eu sou de {pt_name}") } else { format!("Today's look: {en_name}") };
                self.show(9.0, idle(tr("Fantasia surpresa 🎭", "Surprise costume 🎭"), &sub, scene), now);
            }
            6 => self.show(7.0, idle(tr("Cantarolando 🎶", "Humming 🎶"), tr("Uma musiquinha na cabeça", "A little tune stuck in my head"),
                                     Scene { music: true, ..Default::default() }), now),
            7 => self.show(7.0, idle(tr("Vai que chove ☂️", "Just in case it rains ☂️"), tr("Testando o guarda-chuva", "Testing the umbrella"),
                                     Scene { rain: true, ..Default::default() }), now),
            8 => self.start_special("facepalm", 3.2, tr("Ih…", "Uh-oh…"), tr("Lembrei de um bug 🤦", "Just remembered a bug 🤦"), false, now),
            _ => self.start_special("charge", 3.6, tr("Recarregando ⚡", "Recharging ⚡"), tr("Energia nunca é demais", "You can never have too much energy"), false, now),
        }
    }

    /// O contexto para status.rs (cochilo, Permitir/Negar, saudade).
    pub fn ctx(&self, now: f64) -> status::Ctx {
        let (sleep, approve, pet_on, music_on) = settings::read(|d| (d.on("sleep"), d.on("approve"), d.on("pet"), d.on("music")));
        let now_playing = if music_on { crate::music::current() } else { None };
        if now_playing.is_some() && !settings::read(|d| d.music_played) {
            settings::update(|d| d.music_played = true);   // conquista "DJ"
        }
        let pet_sad = pet_on
            && stats::current().is_some_and(|s| pet::PetState::from(&s, now, holidays::today_date()).sad());
        status::Ctx {
            idle_for: if self.base_mood == "idle" { now - self.base_since } else { 0.0 },
            hour: Local::now().hour(),
            sleep,
            approve,
            pet_sad,
            now_playing,
        }
    }

    /// A cada 0,4 s: as reações, e o status final com a cena.
    pub fn tick(&mut self, base: Status, n_working: usize, now: f64) -> Status {
        if base.mood != self.base_mood {
            self.base_mood = base.mood.clone();
            self.base_since = now;
        }
        if now >= self.next_auto_dance {
            self.next_auto_dance = now + rand_in(12.0 * 60.0, 25.0 * 60.0);
            // Não enquanto o Claude pede permissão: isso importa mais.
            if settings::on("autoDance") && holidays::today().is_some() && !self.is_dancing(now) && base.mood != "waiting" {
                self.dance(None, now);
            }
        }
        if self.special.as_ref().is_some_and(|s| now >= s.until) {
            self.special = None;
        }
        if self.showcase.as_ref().is_some_and(|s| now >= s.until) {
            self.showcase = None;
        }
        if base.mood != "waiting" && !self.is_dancing(now) && self.special.is_none() {
            self.check_breaks(now);
        }
        self.check_battery(now);
        self.check_errors(now);
        self.maybe_surprise(&base, now);
        if n_working >= 3 && !settings::read(|d| d.multitask) {
            settings::update(|d| d.multitask = true);
            self.achievements_dirty = true;
        }
        // Comemorações na fila.
        if let Some((_, g)) = self.celebrations.pop_front_if(|c| now >= c.0) {
            self.dance(Some(g), now);
        }
        self.scene(base, now)
    }

    fn scene(&mut self, mut s: Status, now: f64) -> Status {
        if let Some(sc) = &self.showcase {
            let mut st = sc.status.clone();
            st.request = s.request.clone();
            st.request_session = s.request_session.clone();
            return st;
        }
        let today = holidays::today();
        s.scene.costume = today.as_ref().and_then(|h| h.costume).map(String::from);
        // Guarda-roupa, mais o que o clima pede num lugar vazio.
        let mut acc: Vec<&str> = settings::read(|d| pet::worn(&d.outfit));
        let slot_of = |id: &str| pet::accessory(id).map(|a| a.slot);
        let w = weather::kind();
        if w == Some("sun") && !acc.iter().any(|a| slot_of(a) == Some("face")) {
            acc.push("sunglasses");
        }
        if w == Some("cold") && !acc.iter().any(|a| slot_of(a) == Some("neck")) {
            acc.push("scarf");
        }
        s.scene.accessories = acc.into_iter().map(String::from).collect();
        s.scene.rain = w == Some("rain");
        if settings::on("battery") && self.battery.is_some_and(|b| b.level <= 15 && !b.plugged) {
            s.scene.sweat = true;
        }
        if let Some(sp) = &self.special {
            if now < sp.until && self.dance_start.is_none() && s.mood != "waiting" {
                s.scene.special = Some(Timed { what: SpecialKind { kind: sp.kind.into() }, since: sp.start });
                s.title = sp.title.clone();
                s.subtitle = sp.subtitle.clone();
                s.scene.alert = sp.alert;
                s.sleeping = false;
                return s;
            }
        }
        if let Some(d) = self.dance_start {
            if now - d < DANCE_DURATION {
                s.scene.dance = Some(Timed { what: DanceStyle { style: self.dance_style }, since: d });
                if let Some(h) = self.greeting.clone().or(today) {
                    s.title = h.title;
                    s.subtitle = h.subtitle;
                }
                s.sleeping = false;
            } else {
                self.dance_start = None;
                self.greeting = None;
            }
        }
        s
    }

    /// "Ver no Claudinho" da galeria: a cena dada, com o texto dado, por uns segundos.
    pub fn preview(&mut self, scene: &Value, title: String, subtitle: String, seconds: f64, now: f64) {
        let num = |k: &str| scene[k].as_f64();
        let mood = scene["mood"].as_str().filter(|m| ["idle", "working", "waiting", "done"].contains(m)).unwrap_or("idle");
        // A dança e o special podem vir como no desenho (segundos dentro) ou como no status ({…, since}).
        let dance = match &scene["dance"] {
            Value::Number(n) => Some(Timed {
                what: DanceStyle { style: num("danceStyle").unwrap_or(0.0) as u32 % DANCE_STYLES },
                since: now - n.as_f64().unwrap_or_default(),
            }),
            Value::Object(o) => Some(Timed {
                what: DanceStyle { style: o.get("style").and_then(Value::as_f64).unwrap_or(0.0) as u32 % DANCE_STYLES },
                since: now,
            }),
            _ => None,
        };
        let special = match &scene["special"] {
            Value::String(k) => Some(Timed { what: SpecialKind { kind: k.clone() }, since: now - num("specialT").unwrap_or(0.0) }),
            Value::Object(o) => o.get("kind").and_then(Value::as_str).map(|k| Timed { what: SpecialKind { kind: k.into() }, since: now }),
            _ => None,
        };
        let flag = |k: &str| scene[k].as_bool().unwrap_or(false);
        let st = Status {
            mood: mood.into(),
            title,
            subtitle,
            request: None,
            request_session: None,
            sleeping: flag("sleeping"),
            scene: Scene {
                dance,
                special,
                costume: scene["costume"].as_str().map(String::from),
                accessories: scene["accessories"]
                    .as_array()
                    .map(|a| a.iter().filter_map(Value::as_str).map(String::from).collect())
                    .unwrap_or_default(),
                rain: flag("rain"),
                music: flag("music"),
                sad: flag("sad"),
                sweat: flag("sweat"),
                alert: flag("alert"),
            },
        };
        self.show(seconds.clamp(1.0, 60.0), st, now);
    }

    /// Conquistas novas e subida de nível: ele dança e mostra, uma de cada vez.
    /// Devolve `true` se algo mudou (para avisar a janela).
    pub fn check_achievements(&mut self, s: &UsageStats, now: f64) -> bool {
        self.achievements_dirty = false;
        let today = holidays::today_date();
        let birthdays = holidays::birthdays_cached();
        let (leveled, fresh) = settings::update(|d| {
            if holidays::is_my_birthday(today, &birthdays) && s.prompts_today(today) > 0 {
                d.birthday_coding = true;
            }
            let level = pet::level(pet::xp(s, d.unlocked.len()));
            let last = d.last_level;
            d.last_level = level;
            let leveled = (last > 0 && level > last).then_some(level);
            let e = Extras::from(d, birthdays.clone());
            let fresh = achievements::evaluate(s, &e, d, now);
            (leveled, fresh)
        });
        if let Some(level) = leveled {
            let subtitle = format!("{} {level} · {}", tr("Nível", "Level"), pet::title(level));
            self.dance(Some(Holiday { title: tr("Subiu de nível! ⭐", "Level up! ⭐").into(), subtitle, costume: None }), now);
        }
        let mut at = now + if leveled.is_some() { 9.0 } else { 0.0 };
        if let Some(last) = self.celebrations.back() {
            at = at.max(last.0 + 9.0);
        }
        for a in &fresh {
            let title = format!("{} {} {}", tr("Conquista!", "Achievement!"), a.emoji, a.title());
            self.celebrations.push_back((at, Holiday { title, subtitle: a.detail().into(), costume: None }));
            at += 9.0;
        }
        leveled.is_some() || !fresh.is_empty()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn idle() -> Status {
        Status {
            mood: "idle".into(),
            title: "Pronto".into(),
            subtitle: "Esperando seu prompt".into(),
            request: None,
            request_session: None,
            sleeping: false,
            scene: Scene::default(),
        }
    }

    #[test]
    fn preview_maps_scene() {
        let mut e = Engine::new();
        let now = 1000.0;
        let scene = serde_json::json!({"mood":"idle","dance":1.5,"danceStyle":3,"special":null,"costume":"santa","accessories":["cap"],"rain":true});
        e.preview(&scene, "Moonwalk".into(), "Desliza".into(), 8.0, now);
        let s = e.scene(idle(), now + 1.0);
        assert_eq!(s.title, "Moonwalk");
        assert_eq!(s.scene.dance, Some(Timed { what: DanceStyle { style: 3 }, since: now - 1.5 }));
        assert_eq!(s.scene.costume.as_deref(), Some("santa"));
        assert_eq!(s.scene.accessories, vec!["cap".to_string()]);
        assert!(s.scene.rain);
        let j = serde_json::to_value(&s).unwrap();
        assert_eq!(j["scene"]["dance"], serde_json::json!({"style": 3, "since": now - 1.5}));
    }

    #[test]
    fn special_text_wins_and_dance_cycles() {
        let mut e = Engine::new();
        let now = 1000.0;
        e.start_special("facepalm", 3.2, "Ops!", "Falhou: x", true, now);
        let s = e.scene(idle(), now + 1.0);
        assert_eq!(s.title, "Ops!");
        assert!(s.scene.alert);
        assert_eq!(s.scene.special.as_ref().unwrap().what.kind, "facepalm");
        // Pedindo permissão: o special não aparece.
        let mut w = idle();
        w.mood = "waiting".into();
        w.title = "Precisa de você".into();
        assert_eq!(e.scene(w, now + 1.0).title, "Precisa de você");
        // Depois do tempo, volta ao normal.
        assert_eq!(e.scene(idle(), now + 4.0).scene.special, None);
    }
}
