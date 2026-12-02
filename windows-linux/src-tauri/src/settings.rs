//! Ajustes e tudo o que o Claudinho guarda entre uma abertura e outra (porte dos `UserDefaults`
//! da versão Mac): `~/.claude/claudebar/claudinho-dados.json`.

use crate::paths;
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use std::collections::{BTreeMap, BTreeSet};
use std::sync::Mutex;

/// Os liga/desliga dos Ajustes. Todos começam ligados.
pub const SWITCHES: [&str; 12] = [
    "autoDance", // dançar sozinho em datas especiais
    "breaks",    // lembretes de café e almoço
    "sleep",     // cochilar quando parado
    "battery",   // reagir à bateria
    "errors",    // facepalm quando um comando falha
    "approve",   // Permitir / Negar pelo Claudinho
    "surprises", // surpresinhas quando está parado
    "pet",       // humor de bichinho (Tamagotchi)
    "weather",   // guarda-chuva, óculos escuros e cachecol pelo clima
    "minis",     // um Claudinho por sessão
    "music",     // dançar no ritmo da música (ainda sem leitor de música aqui)
    "usageBar",  // barrinha de uso do plano
];

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq)]
pub struct WeatherCache {
    pub city: String,
    pub lat: f64,
    pub lon: f64,
    pub place: String,
}

#[derive(Serialize, Deserialize, Default, Clone, Debug)]
#[serde(default, rename_all = "camelCase")]
pub struct Data {
    pub settings: BTreeMap<String, bool>,
    pub floating: Option<String>,
    /// "auto" | "pt" | "en" (texts in Portuguese or English; auto follows the system)
    pub language: Option<String>,
    pub city: String,
    /// lugar ("head" | "face" | "neck") -> peça
    pub outfit: BTreeMap<String, String>,
    /// conquista -> quando foi desbloqueada (epoch em segundos)
    pub unlocked: BTreeMap<String, f64>,
    pub achievements_initialized: bool,
    pub last_level: i64,
    pub dances_seen: BTreeSet<u32>,
    pub surprises: i64,
    pub multitask: bool,
    pub birthday_coding: bool,
    pub music_played: bool,
    pub weather: Option<WeatherCache>,
}

impl Data {
    pub fn on(&self, key: &str) -> bool {
        *self.settings.get(key).unwrap_or(&true)
    }
    pub fn floating(&self) -> String {
        match self.floating.as_deref() {
            Some(f @ ("auto" | "always" | "never")) => f.to_string(),
            _ => "never".into(),
        }
    }
    pub fn language(&self) -> String {
        match self.language.as_deref() {
            Some(l @ ("auto" | "pt" | "en")) => l.to_string(),
            _ => "auto".into(),
        }
    }
    pub fn to_settings_json(&self) -> Value {
        let mut m = serde_json::Map::new();
        for k in SWITCHES {
            m.insert(k.into(), json!(self.on(k)));
        }
        m.insert("floating".into(), json!(self.floating()));
        m.insert("city".into(), json!(self.city));
        m.insert("language".into(), json!(self.language()));
        // The language actually in use ("pt" | "en"), with "auto" already resolved.
        m.insert("lang".into(), json!(crate::lang::code()));
        Value::Object(m)
    }
}

static STORE: Mutex<Option<Data>> = Mutex::new(None);

fn load() -> Data {
    let d: Data = std::fs::read_to_string(paths::data_file())
        .ok()
        .and_then(|s| serde_json::from_str(&s).ok())
        .unwrap_or_default();
    crate::lang::set_choice(&d.language());
    d
}

/// Lê (sem gravar).
pub fn read<R>(f: impl FnOnce(&Data) -> R) -> R {
    let mut g = STORE.lock().unwrap();
    f(g.get_or_insert_with(load))
}

/// Muda e grava.
pub fn update<R>(f: impl FnOnce(&mut Data) -> R) -> R {
    let mut g = STORE.lock().unwrap();
    let d = g.get_or_insert_with(load);
    let r = f(d);
    if let Ok(s) = serde_json::to_string_pretty(d) {
        paths::write_atomic(&paths::data_file(), &s);
    }
    r
}

pub fn on(key: &str) -> bool {
    read(|d| d.on(key))
}

/// O que `set_setting` aceita. Devolve `false` se a chave ou o valor não servem.
pub fn set(d: &mut Data, key: &str, value: &Value) -> bool {
    match (key, value) {
        ("floating", Value::String(s)) if ["auto", "always", "never"].contains(&s.as_str()) => d.floating = Some(s.clone()),
        ("language", Value::String(s)) if ["auto", "pt", "en"].contains(&s.as_str()) => {
            d.language = Some(s.clone());
            crate::lang::set_choice(s);
        }
        ("city", Value::String(s)) => {
            let c = s.trim().to_string();
            if c != d.city {
                d.city = c;
                d.weather = None; // outra cidade: procura de novo
            }
        }
        (k, Value::Bool(b)) if SWITCHES.contains(&k) => {
            d.settings.insert(k.into(), *b);
        }
        _ => return false,
    }
    true
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn defaults_and_set() {
        let mut d = Data::default();
        assert!(d.on("breaks"));
        assert_eq!(d.floating(), "never");
        assert!(set(&mut d, "breaks", &json!(false)));
        assert!(!d.on("breaks"));
        assert!(set(&mut d, "floating", &json!("always")));
        assert!(!set(&mut d, "floating", &json!("sometimes")));
        assert!(!set(&mut d, "nope", &json!(true)));
        assert_eq!(d.language(), "auto");
        assert!(set(&mut d, "language", &json!("en")));
        assert!(!set(&mut d, "language", &json!("fr")));
        assert!(!set(&mut d, "language", &json!(true)));
        assert_eq!(d.language(), "en");
        d.weather = Some(WeatherCache { city: "X".into(), lat: 0.0, lon: 0.0, place: "X".into() });
        assert!(set(&mut d, "city", &json!(" Campinas, SP ")));
        assert_eq!(d.city, "Campinas, SP");
        assert!(d.weather.is_none());
        let j = d.to_settings_json();
        assert_eq!(j["breaks"], json!(false));
        assert_eq!(j["pet"], json!(true));
        assert_eq!(j["floating"], json!("always"));
        assert_eq!(j["language"], json!("en"));
        assert!(j["lang"] == json!("pt") || j["lang"] == json!("en"));
        // Ida e volta pelo JSON.
        let back: Data = serde_json::from_str(&serde_json::to_string(&d).unwrap()).unwrap();
        assert_eq!(back.city, "Campinas, SP");
        assert_eq!(back.language(), "en");
        assert!(!back.on("breaks"));
    }
}
