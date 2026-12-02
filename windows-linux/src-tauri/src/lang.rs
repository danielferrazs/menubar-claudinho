//! Language (Portuguese or English) and region (which special days to celebrate).
//!
//! - The `language` setting is "auto" | "pt" | "en" (stored in claudinho-dados.json).
//!   "auto" = Portuguese when the system language starts with "pt", English otherwise.
//! - The region ("BR", "US"…) comes from the system locale and only decides which special
//!   days show up; their texts follow the language.
//!
//! The choice is kept in an atomic (set by settings.rs whenever the data file is loaded or the
//! setting changes), so `is_pt()` never locks the settings store and can be called from inside
//! `settings::read` / `settings::update`.

use std::sync::atomic::{AtomicU8, Ordering};
use std::sync::OnceLock;

// 0 = not loaded yet, 1 = auto, 2 = pt, 3 = en
static CHOICE: AtomicU8 = AtomicU8::new(0);

/// Called by settings.rs with the saved choice ("auto" | "pt" | "en").
pub fn set_choice(choice: &str) {
    let v = match choice {
        "pt" => 2,
        "en" => 3,
        _ => 1,
    };
    CHOICE.store(v, Ordering::Relaxed);
}

/// The rule: "pt" / "en" win; "auto" looks at the system language.
pub fn resolve(choice: &str, system_language: &str) -> bool {
    match choice {
        "pt" => true,
        "en" => false,
        _ => system_language.trim().to_lowercase().starts_with("pt"),
    }
}

/// "pt" or "en", the language in use now.
pub fn code() -> &'static str {
    if is_pt() {
        "pt"
    } else {
        "en"
    }
}

#[cfg(test)]
thread_local! {
    static TEST_PT: std::cell::Cell<Option<bool>> = const { std::cell::Cell::new(None) };
    static TEST_REGION: std::cell::RefCell<Option<String>> = const { std::cell::RefCell::new(None) };
}

/// Tests run in Portuguese and in Brazil unless a test says otherwise (per thread).
#[cfg(test)]
pub fn test_set(pt: bool, region: &str) {
    TEST_PT.with(|c| c.set(Some(pt)));
    TEST_REGION.with(|c| *c.borrow_mut() = Some(region.to_string()));
}

/// Show texts in Portuguese?
pub fn is_pt() -> bool {
    #[cfg(test)]
    {
        TEST_PT.with(|c| c.get()).unwrap_or(true)
    }
    #[cfg(not(test))]
    {
        let mut v = CHOICE.load(Ordering::Relaxed);
        if v == 0 {
            // First use: loading the settings sets the choice (the store is not locked here,
            // since anything running inside settings::read/update already loaded it).
            crate::settings::read(|_| ());
            v = CHOICE.load(Ordering::Relaxed);
        }
        match v {
            2 => true,
            3 => false,
            _ => resolve("auto", system_language()),
        }
    }
}

/// The text in the current language: `t("Pronto", "Ready")`.
pub fn t<'a>(pt: &'a str, en: &'a str) -> &'a str {
    if is_pt() {
        pt
    } else {
        en
    }
}

/// Region code from a locale name: "pt_BR.UTF-8" → "BR", "en-US" → "US", "C" → None.
pub fn region_of(locale: &str) -> Option<String> {
    let base = locale.split(['.', '@']).next().unwrap_or("");
    base.split(['_', '-'])
        .skip(1)
        .find(|p| p.len() == 2 && p.chars().all(|c| c.is_ascii_alphabetic()))
        .map(|p| p.to_ascii_uppercase())
}

/// The system region ("BR", "US"…), or "" when unknown.
pub fn region() -> String {
    #[cfg(test)]
    {
        TEST_REGION.with(|c| c.borrow().clone()).unwrap_or_else(|| "BR".into())
    }
    #[cfg(not(test))]
    {
        static REGION: OnceLock<String> = OnceLock::new();
        REGION.get_or_init(system_region).clone()
    }
}

/// The system language, e.g. "pt_BR.UTF-8", "en-US" or "pt" (cached).
#[cfg_attr(test, allow(dead_code))]
pub fn system_language() -> &'static str {
    static LANG: OnceLock<String> = OnceLock::new();
    LANG.get_or_init(detect_language)
}

// Linux (and macOS, only for development): the usual locale variables.
#[cfg(not(windows))]
fn env_locales() -> Vec<String> {
    ["LC_ALL", "LC_MESSAGES", "LANG"]
        .iter()
        .filter_map(|k| std::env::var(k).ok())
        .map(|v| v.trim().to_string())
        .filter(|v| !v.is_empty() && v != "C" && v != "POSIX" && !v.starts_with("C."))
        .collect()
}

#[cfg(not(windows))]
#[cfg_attr(test, allow(dead_code))]
fn detect_language() -> String {
    env_locales().into_iter().next().unwrap_or_else(|| "en".into())
}

#[cfg(not(windows))]
#[cfg_attr(test, allow(dead_code))]
fn system_region() -> String {
    env_locales().iter().find_map(|l| region_of(l)).unwrap_or_default()
}

// Windows: the display language (UI) for the texts, the user locale ("pt-BR") for the region.
#[cfg(windows)]
#[cfg_attr(test, allow(dead_code))]
fn detect_language() -> String {
    use windows::Win32::Globalization::GetUserDefaultUILanguage;
    let id = unsafe { GetUserDefaultUILanguage() };
    // Primary language id 0x16 = Portuguese.
    if id & 0x3ff == 0x16 {
        "pt".into()
    } else {
        "en".into()
    }
}

#[cfg(windows)]
#[cfg_attr(test, allow(dead_code))]
fn user_locale() -> String {
    use windows::Win32::Globalization::GetUserDefaultLocaleName;
    let mut buf = [0u16; 85];
    let n = unsafe { GetUserDefaultLocaleName(&mut buf) };
    if n <= 1 {
        return String::new();
    }
    String::from_utf16_lossy(&buf[..(n as usize - 1)])
}

#[cfg(windows)]
#[cfg_attr(test, allow(dead_code))]
fn system_region() -> String {
    region_of(&user_locale()).unwrap_or_default()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn resolves_language() {
        assert!(resolve("pt", "en_US.UTF-8"));
        assert!(!resolve("en", "pt_BR.UTF-8"));
        assert!(resolve("auto", "pt_BR.UTF-8"));
        assert!(resolve("auto", "pt-PT"));
        assert!(resolve("auto", "PT"));
        assert!(!resolve("auto", "en_US.UTF-8"));
        assert!(!resolve("auto", "es-ES"));
        assert!(!resolve("auto", ""));
        assert!(!resolve("whatever", "fr_FR"));
    }

    #[test]
    fn regions() {
        assert_eq!(region_of("pt_BR.UTF-8").as_deref(), Some("BR"));
        assert_eq!(region_of("en-US").as_deref(), Some("US"));
        assert_eq!(region_of("en_us").as_deref(), Some("US"));
        assert_eq!(region_of("de_DE@euro").as_deref(), Some("DE"));
        assert_eq!(region_of("zh-Hans-CN").as_deref(), Some("CN"));
        assert_eq!(region_of("C"), None);
        assert_eq!(region_of("pt"), None);
        assert_eq!(region_of(""), None);
    }

    #[test]
    fn t_follows_language() {
        test_set(false, "US");
        assert_eq!(t("Pronto", "Ready"), "Ready");
        assert_eq!(code(), "en");
        assert_eq!(region(), "US");
        test_set(true, "BR");
        assert_eq!(t("Pronto", "Ready"), "Pronto");
        assert_eq!(code(), "pt");
    }
}
