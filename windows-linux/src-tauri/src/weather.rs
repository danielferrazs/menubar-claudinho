//! O clima (porte de World.swift): Open-Meteo, grátis e sem conta. Só roda com o ajuste ligado
//! e uma cidade escolhida. Atualiza a cada 30 minutos, numa thread própria.

use crate::settings::{self, WeatherCache};
use serde_json::{json, Value};
use std::sync::{Condvar, Mutex};
use std::time::Duration;

#[derive(Clone, Debug, PartialEq)]
pub struct Weather {
    pub status: &'static str, // off | loading | ok | notFound | failed
    pub place: String,
    pub temperature: Option<i64>,
    pub kind: Option<&'static str>, // rain | sun | cold | mild
}

impl Weather {
    const fn off() -> Weather {
        Weather { status: "off", place: String::new(), temperature: None, kind: None }
    }

    fn emoji(&self) -> &'static str {
        match self.kind {
            Some("rain") => "🌧️",
            Some("sun") => "☀️",
            Some("cold") => "🧣",
            Some("mild") => "⛅",
            _ => "",
        }
    }

    pub fn summary(&self) -> String {
        let Some(t) = self.temperature else { return String::new() };
        let what = match self.kind {
            Some("rain") => crate::lang::t("chovendo", "raining"),
            Some("sun") => crate::lang::t("sol forte", "sunny"),
            Some("cold") => crate::lang::t("frio", "cold"),
            _ => crate::lang::t("tempo ameno", "mild"),
        };
        format!("{} {t}° · {what}", self.emoji())
    }

    pub fn to_json(&self) -> Value {
        json!({ "status": self.status, "place": self.place, "temperature": self.temperature, "kind": self.kind, "summary": self.summary() })
    }
}

static STATE: Mutex<Weather> = Mutex::new(Weather::off());
static WAKE: (Mutex<bool>, Condvar) = (Mutex::new(false), Condvar::new());

pub fn current() -> Weather {
    STATE.lock().unwrap().clone()
}

/// O que o clima pede agora (com o ajuste ligado).
pub fn kind() -> Option<&'static str> {
    if settings::on("weather") {
        STATE.lock().unwrap().kind
    } else {
        None
    }
}

/// Pede uma atualização já (mudou a cidade ou o ajuste).
pub fn refresh_soon() {
    let (m, c) = &WAKE;
    *m.lock().unwrap() = true;
    c.notify_all();
}

/// Roda para sempre; `changed` é chamado quando há algo novo para a janela.
pub fn run(changed: impl Fn()) {
    loop {
        let before = current();
        refresh(&changed);
        if current() != before {
            changed();
        }
        let (m, c) = &WAKE;
        let g = m.lock().unwrap();
        let (mut g, _) = c.wait_timeout_while(g, Duration::from_secs(30 * 60), |woken| !*woken).unwrap();
        *g = false;
    }
}

fn set(w: Weather) {
    *STATE.lock().unwrap() = w;
}

/// Código do tempo (WMO) + temperatura → o que o Claudinho veste.
pub fn classify(code: i64, temp: f64, day: bool) -> &'static str {
    if (51..=67).contains(&code) || (80..=82).contains(&code) || code >= 95 {
        "rain"
    } else if temp <= 17.0 {
        "cold"
    } else if code <= 1 && day && temp >= 24.0 {
        "sun"
    } else {
        "mild"
    }
}

fn refresh(changed: &impl Fn()) {
    let (on, city, cache) = settings::read(|d| (d.on("weather"), d.city.trim().to_string(), d.weather.clone()));
    if !on || city.is_empty() {
        set(Weather::off());
        return;
    }
    let place = cache.as_ref().filter(|c| c.city == city).map(|c| c.place.clone()).unwrap_or_default();
    set(Weather { status: "loading", place, temperature: None, kind: None });
    changed();
    let coords = match cache.filter(|c| c.city == city) {
        Some(c) => Some(c),
        None => match geocode(&city) {
            Ok(Some(c)) => {
                let c2 = c.clone();
                settings::update(|d| {
                    if d.city.trim() == city {
                        d.weather = Some(c2);
                    }
                });
                Some(c)
            }
            Ok(None) => None,
            Err(()) => {
                set(Weather { status: "failed", place: String::new(), temperature: None, kind: None });
                return;
            }
        },
    };
    let Some(c) = coords else {
        set(Weather { status: "notFound", place: String::new(), temperature: None, kind: None });
        return;
    };
    match forecast(c.lat, c.lon) {
        Some((temp, code, day)) => set(Weather {
            status: "ok",
            place: c.place,
            temperature: Some(temp.round() as i64),
            kind: Some(classify(code, temp, day)),
        }),
        None => set(Weather { status: "failed", place: c.place, temperature: None, kind: None }),
    }
}

fn agent() -> ureq::Agent {
    let b = ureq::AgentBuilder::new().timeout(Duration::from_secs(15));
    match native_tls::TlsConnector::new() {
        Ok(tls) => b.tls_connector(std::sync::Arc::new(tls)).build(),
        Err(_) => b.build(),
    }
}

fn forecast(lat: f64, lon: f64) -> Option<(f64, i64, bool)> {
    let v: Value = agent()
        .get("https://api.open-meteo.com/v1/forecast")
        .query("latitude", &lat.to_string())
        .query("longitude", &lon.to_string())
        .query("current", "temperature_2m,weather_code,is_day")
        .call()
        .ok()?
        .into_string()
        .ok()
        .and_then(|t| serde_json::from_str(&t).ok())?;
    let cur = &v["current"];
    let temp = cur["temperature_2m"].as_f64()?;
    let code = cur["weather_code"].as_f64()? as i64;
    let day = cur["is_day"].as_f64().unwrap_or(1.0) as i64 == 1;
    Some((temp, code, day))
}

/// Sem acentos e em minúsculas, para comparar "São Paulo" com "sao paulo".
pub fn fold(s: &str) -> String {
    s.to_lowercase()
        .chars()
        .map(|c| match c {
            'á' | 'à' | 'â' | 'ã' | 'ä' | 'å' => 'a',
            'é' | 'è' | 'ê' | 'ë' => 'e',
            'í' | 'ì' | 'î' | 'ï' => 'i',
            'ó' | 'ò' | 'ô' | 'õ' | 'ö' => 'o',
            'ú' | 'ù' | 'û' | 'ü' => 'u',
            'ç' => 'c',
            'ñ' => 'n',
            'ý' | 'ÿ' => 'y',
            c => c,
        })
        .collect()
}

/// Entre os resultados da busca, o da região pedida ("Cidade, Estado"); senão, o primeiro.
pub fn pick<'a>(results: &'a [Value], region: &str) -> Option<&'a Value> {
    if region.is_empty() {
        return results.first();
    }
    let want = fold(region);
    let s = |r: &Value, k: &str| fold(r[k].as_str().unwrap_or(""));
    results
        .iter()
        .find(|r| {
            let (a, c, cc) = (s(r, "admin1"), s(r, "country"), s(r, "country_code"));
            a.contains(&want) || (want.contains(&a) && !a.is_empty()) || c == want || cc == want
        })
        .or_else(|| results.first())
}

/// "Cidade" ou "Cidade, Estado" → coordenadas. `Err` = sem internet / a busca falhou.
fn geocode(query: &str) -> Result<Option<WeatherCache>, ()> {
    let mut parts = query.splitn(2, ',').map(str::trim);
    let name = parts.next().unwrap_or("");
    let region = parts.next().unwrap_or("");
    let v: Value = agent()
        .get("https://geocoding-api.open-meteo.com/v1/search")
        .query("name", name)
        .query("count", "20")
        .query("language", crate::lang::code())
        .call()
        .map_err(|_| ())?
        .into_string()
        .ok()
        .and_then(|t| serde_json::from_str(&t).ok())
        .ok_or(())?;
    let results = v["results"].as_array().cloned().unwrap_or_default();
    let Some(r) = pick(&results, region) else { return Ok(None) };
    let (Some(lat), Some(lon)) = (r["latitude"].as_f64(), r["longitude"].as_f64()) else { return Ok(None) };
    let place = [r["name"].as_str(), r["admin1"].as_str()].into_iter().flatten().collect::<Vec<_>>().join(", ");
    Ok(Some(WeatherCache { city: query.to_string(), lat, lon, place }))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn kinds_and_summary() {
        assert_eq!(classify(61, 25.0, true), "rain");
        assert_eq!(classify(95, 30.0, true), "rain");
        assert_eq!(classify(0, 15.0, true), "cold");
        assert_eq!(classify(0, 28.0, true), "sun");
        assert_eq!(classify(0, 28.0, false), "mild");
        assert_eq!(classify(3, 22.0, true), "mild");
        let w = Weather { status: "ok", place: "Campinas, São Paulo".into(), temperature: Some(19), kind: Some("rain") };
        assert_eq!(w.summary(), "🌧️ 19° · chovendo");
        assert_eq!(Weather::off().summary(), "");
        crate::lang::test_set(false, "US");
        assert_eq!(w.summary(), "🌧️ 19° · raining");
    }

    #[test]
    fn picks_the_state() {
        let r = vec![
            json!({"name":"Campinas","admin1":"Goiás","country":"Brasil","country_code":"BR","latitude":1.0,"longitude":1.0}),
            json!({"name":"Campinas","admin1":"São Paulo","country":"Brasil","country_code":"BR","latitude":2.0,"longitude":2.0}),
        ];
        assert_eq!(pick(&r, "").unwrap()["latitude"], json!(1.0));
        assert_eq!(pick(&r, "sao paulo").unwrap()["latitude"], json!(2.0));
        assert_eq!(pick(&r, "Goiás").unwrap()["latitude"], json!(1.0));
        assert_eq!(pick(&r, "br").unwrap()["latitude"], json!(1.0));
        assert_eq!(pick(&r, "Narnia").unwrap()["latitude"], json!(1.0));
        assert!(pick(&[], "x").is_none());
    }
}

/// Conferência manual, com internet e HOME temporário: `cargo test live_weather -- --ignored --nocapture`.
#[cfg(test)]
mod live {
    use super::*;

    #[test]
    #[ignore]
    fn live_weather() {
        assert!(!crate::paths::home().join(".claude/settings.json").exists(), "use um HOME temporário");
        settings::update(|d| settings::set(d, "city", &json!("Campinas, São Paulo")));
        refresh(&|| {});
        println!("{}", current().to_json());
        println!("{:?}", settings::read(|d| d.weather.clone()));
    }
}
