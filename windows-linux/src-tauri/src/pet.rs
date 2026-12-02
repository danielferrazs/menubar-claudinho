//! XP, níveis, o lado Tamagotchi e o guarda-roupa (porte de Pet.swift).

use crate::lang::t;
use crate::stats::UsageStats;
use chrono::NaiveDate;
use std::collections::BTreeMap;

/// XP: tirado das estatísticas (só o último nível visto fica guardado).
pub fn xp(s: &UsageStats, unlocked_count: usize) -> i64 {
    s.prompts as i64 * 10 + s.commands as i64 * 2 + s.days.len() as i64 * 25 + unlocked_count as i64 * 50
}

/// O nível n começa em 100·(n-1)² XP: 1 → 0, 2 → 100, 3 → 400, 5 → 1.600, 10 → 8.100…
pub fn level(xp: i64) -> i64 {
    ((xp.max(0) as f64 / 100.0).sqrt()) as i64 + 1
}

pub fn start_of(level: i64) -> i64 {
    100 * (level - 1) * (level - 1)
}

pub fn title(level: i64) -> &'static str {
    match level {
        ..=2 => t("Novato", "Rookie"),
        3..=4 => t("Aprendiz", "Apprentice"),
        5..=7 => t("Parceiro", "Partner"),
        8..=11 => t("Veterano", "Veteran"),
        12..=19 => t("Mestre", "Master"),
        _ => t("Lenda", "Legend"),
    }
}

/// Quanto já andou dentro do nível atual (0…1).
pub fn progress(xp: i64) -> f64 {
    let l = level(xp);
    (xp - start_of(l)) as f64 / ((start_of(l + 1) - start_of(l)).max(1)) as f64
}

/// Seus prompts alimentam o Claudinho; dias sem eles o deixam com saudade.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct PetState {
    pub energy: f64,    // 0…100: cai uns 3 pontos por hora sem prompt
    pub happiness: f64, // 0…100: sequências e os prompts de hoje animam
}

impl PetState {
    pub fn sad(&self) -> bool {
        self.energy < 25.0
    }

    pub fn label(&self) -> &'static str {
        if self.energy < 25.0 {
            t("Com saudade… tô com fome de prompt 🥺", "Missing you… I'm hungry for prompts 🥺")
        } else if self.happiness > 75.0 {
            t("Feliz da vida 😄", "Happy as can be 😄")
        } else if self.energy < 50.0 {
            t("Um pouco cansado", "A little tired")
        } else {
            t("De boa", "Chilling")
        }
    }

    pub fn from(s: &UsageStats, now: f64, today: NaiveDate) -> PetState {
        let hours = s.last_prompt.map(|l| (now - l) / 3600.0).unwrap_or(999.0);
        let today_n = s.prompts_today(today) as f64;
        let energy = 100.0 - hours * 3.0 + (today_n * 2.0).min(30.0);
        let days_away = (hours / 24.0 - 1.0).max(0.0);
        let happy = 30.0 + (s.streak(today) as f64 * 8.0).min(40.0) + (today_n * 3.0).min(30.0) - days_away * 25.0;
        PetState { energy: energy.clamp(0.0, 100.0), happiness: happy.clamp(0.0, 100.0) }
    }
}

// MARK: Guarda-roupa

pub const SLOTS: [&str; 3] = ["head", "face", "neck"];

pub struct Accessory {
    pub id: &'static str,
    pub slot: &'static str,
    /// (português, English)
    names: (&'static str, &'static str),
    hints: (&'static str, &'static str),
}

const fn acc(id: &'static str, slot: &'static str, names: (&'static str, &'static str), hints: (&'static str, &'static str)) -> Accessory {
    Accessory { id, slot, names, hints }
}

pub const ACCESSORIES: [Accessory; 8] = [
    acc("cap", "head", ("Boné", "Cap"), ("Nível 2", "Level 2")),
    acc("beanie", "head", ("Gorro de lã", "Beanie"), ("Conquista “Esquentando”", "Achievement “Warming up”")),
    acc("headphones", "head", ("Fone de ouvido", "Headphones"), ("Nível 5", "Level 5")),
    acc("flower", "head", ("Florzinha", "Little flower"), ("Nível 10", "Level 10")),
    acc("sunglasses", "face", ("Óculos escuros", "Sunglasses"), ("Nível 3", "Level 3")),
    acc("nerdGlasses", "face", ("Óculos de nerd", "Nerd glasses"), ("Conquista “Mão na massa”", "Achievement “Hands-on”")),
    acc("scarf", "neck", ("Cachecol", "Scarf"), ("Nível 4", "Level 4")),
    acc("bowtie", "neck", ("Gravata-borboleta", "Bow tie"), ("Conquista “Papo bom”", "Achievement “Good chat”")),
];

pub fn accessory(id: &str) -> Option<&'static Accessory> {
    ACCESSORIES.iter().find(|a| a.id == id)
}

impl Accessory {
    pub fn name(&self) -> &'static str {
        t(self.names.0, self.names.1)
    }
    pub fn hint(&self) -> &'static str {
        t(self.hints.0, self.hints.1)
    }
    pub fn unlocked(&self, level: i64, unlocked: &BTreeMap<String, f64>) -> bool {
        match self.id {
            "cap" => level >= 2,
            "sunglasses" => level >= 3,
            "scarf" => level >= 4,
            "headphones" => level >= 5,
            "flower" => level >= 10,
            "bowtie" => unlocked.contains_key("p100"),
            "nerdGlasses" => unlocked.contains_key("c100"),
            "beanie" => unlocked.contains_key("s3"),
            _ => false,
        }
    }
}

/// O que está vestido, na ordem cabeça, rosto, pescoço.
pub fn worn(outfit: &BTreeMap<String, String>) -> Vec<&'static str> {
    SLOTS
        .iter()
        .filter_map(|slot| outfit.get(*slot).and_then(|id| accessory(id)).filter(|a| a.slot == *slot).map(|a| a.id))
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn levels() {
        assert_eq!(level(0), 1);
        assert_eq!(level(99), 1);
        assert_eq!(level(100), 2);
        assert_eq!(level(399), 2);
        assert_eq!(level(400), 3);
        assert_eq!(level(1600), 5);
        assert_eq!(level(8100), 10);
        assert_eq!(start_of(10), 8100);
        assert_eq!(title(1), "Novato");
        assert_eq!(title(3), "Aprendiz");
        assert_eq!(title(7), "Parceiro");
        assert_eq!(title(8), "Veterano");
        assert_eq!(title(19), "Mestre");
        assert_eq!(title(20), "Lenda");
        assert!((progress(250) - 0.5).abs() < 1e-9);
        let mut s = UsageStats { prompts: 3, commands: 5, ..Default::default() };
        s.days.insert("2026-11-27".into());
        assert_eq!(xp(&s, 2), 30 + 10 + 25 + 100);
    }

    #[test]
    fn pet_mood() {
        let today = NaiveDate::from_ymd_opt(2026, 11, 27).unwrap();
        let now = 1_000_000.0;
        let s = UsageStats::default();
        assert!(PetState::from(&s, now, today).sad());
        let s = UsageStats { last_prompt: Some(now - 3600.0), ..Default::default() };
        let p = PetState::from(&s, now, today);
        assert_eq!(p.energy, 97.0);
        assert!(!p.sad());
        assert_eq!(p.label(), "De boa");
        let s = UsageStats { last_prompt: Some(now - 30.0 * 3600.0), ..Default::default() };
        assert_eq!(PetState::from(&s, now, today).label(), "Com saudade… tô com fome de prompt 🥺");
        crate::lang::test_set(false, "US");
        assert_eq!(PetState::from(&s, now, today).label(), "Missing you… I'm hungry for prompts 🥺");
        assert_eq!(title(20), "Legend");
        assert_eq!(accessory("bowtie").unwrap().name(), "Bow tie");
    }

    #[test]
    fn wardrobe() {
        let mut u = BTreeMap::new();
        assert!(accessory("cap").unwrap().unlocked(2, &u));
        assert!(!accessory("flower").unwrap().unlocked(9, &u));
        assert!(!accessory("bowtie").unwrap().unlocked(50, &u));
        u.insert("p100".into(), 1.0);
        assert!(accessory("bowtie").unwrap().unlocked(1, &u));
        let mut o = BTreeMap::new();
        o.insert("neck".to_string(), "scarf".to_string());
        o.insert("head".to_string(), "cap".to_string());
        o.insert("face".to_string(), "cap".to_string()); // lugar errado: ignorado
        assert_eq!(worn(&o), vec!["cap", "scarf"]);
    }
}
