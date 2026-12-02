//! Datas especiais (porte de Holidays.swift): nesses dias o Claudinho dança sozinho de vez em quando
//! e mostra um recado. Os aniversários vêm de `~/.claude/claudebar/aniversarios.txt`
//! (um por linha: "DD/MM Nome, parentesco" ou "DD/MM/AAAA Nome, parentesco").

use crate::paths;
use chrono::{Datelike, Duration, Local, NaiveDate};
use serde::{Deserialize, Serialize};
use std::sync::Mutex;

#[derive(Clone, Debug, PartialEq)]
pub struct Holiday {
    pub title: String,
    pub subtitle: String,
    /// Fantasia do dia inteiro: party | santa | straw | witch | crown | mask | bunny
    pub costume: Option<&'static str>,
}

fn h(title: impl Into<String>, subtitle: impl Into<String>, costume: Option<&'static str>) -> Option<Holiday> {
    Some(Holiday { title: title.into(), subtitle: subtitle.into(), costume })
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Birthday {
    pub day: u32,
    pub month: u32,
    pub year: Option<i32>,
    pub name: String,
    #[serde(default)]
    pub relation: String,
}

impl Birthday {
    /// The "yourself" line: "eu" or "me".
    pub fn is_me(&self) -> bool {
        matches!(self.name.trim().to_lowercase().as_str(), "eu" | "me")
    }
    /// "15/08/1990 Carlos, primo" (o mesmo formato que a versão Mac grava).
    pub fn line(&self) -> String {
        let mut date = format!("{:02}/{:02}", self.day, self.month);
        if let Some(y) = self.year {
            date += &format!("/{y}");
        }
        if self.relation.trim().is_empty() {
            format!("{date} {}", self.name.trim())
        } else {
            format!("{date} {}, {}", self.name.trim(), self.relation.trim())
        }
    }
}

/// Written in both languages (lines starting with # are ignored when reading).
pub const BIRTHDAYS_HEADER: &str = "# Aniversários do Claudinho · Claudinho's birthdays\n\
# Um por linha:  DD/MM Nome, parentesco  ·  One per line:  DD/MM Name, relation\n\
# O parentesco é opcional. Com o ano (DD/MM/AAAA), ele mostra a idade.\n\
# The relation is optional. With the year (DD/MM/YYYY), it shows the age.\n\
# Use \"eu\" (ou \"me\") como nome para o seu aniversário  ·  Use \"me\" as the name for your own birthday.\n\
# Exemplo · Example:  15/08/1990 Carlos, primo\n\n";

/// `^\d{1,2}/\d{1,2}(/\d{4})?\s+\S`
fn looks_like_birthday(line: &str) -> bool {
    let date: String = line.chars().take_while(|c| !c.is_whitespace()).collect();
    let rest = &line[date.len()..];
    if !rest.starts_with(char::is_whitespace) || rest.trim().is_empty() {
        return false;
    }
    let p: Vec<&str> = date.split('/').collect();
    let digits = |s: &str, lo: usize, hi: usize| (lo..=hi).contains(&s.len()) && s.chars().all(|c| c.is_ascii_digit());
    match p.len() {
        2 => digits(p[0], 1, 2) && digits(p[1], 1, 2),
        3 => digits(p[0], 1, 2) && digits(p[1], 1, 2) && digits(p[2], 4, 4),
        _ => false,
    }
}

/// Lê o arquivo de aniversários (na ordem do arquivo).
pub fn parse_birthdays(text: &str) -> Vec<Birthday> {
    let mut out = vec![];
    for raw in text.lines() {
        let line = raw.trim();
        if line.is_empty() || line.starts_with('#') || !looks_like_birthday(line) {
            continue;
        }
        let Some((date, who)) = line.split_once(char::is_whitespace) else { continue };
        let d: Vec<u32> = date.split('/').filter_map(|x| x.parse().ok()).collect();
        if d.len() < 2 {
            continue;
        }
        let mut w = who.trim().splitn(2, ',').map(|s| s.trim().to_string());
        let name = w.next().unwrap_or_default();
        let relation = w.next().unwrap_or_default();
        out.push(Birthday { day: d[0], month: d[1], year: d.get(2).map(|y| *y as i32), name, relation });
    }
    out
}

pub fn read_birthdays() -> Vec<Birthday> {
    std::fs::read_to_string(paths::birthdays_file()).map(|s| parse_birthdays(&s)).unwrap_or_default()
}

/// Ordenados por mês e dia (como a lista da janela).
pub fn sorted(mut list: Vec<Birthday>) -> Vec<Birthday> {
    list.sort_by_key(|b| (b.month, b.day));
    list
}

pub fn birthdays_text(list: &[Birthday]) -> String {
    let body: Vec<String> = sorted(list.to_vec()).iter().filter(|b| !b.name.trim().is_empty()).map(Birthday::line).collect();
    format!("{BIRTHDAYS_HEADER}{}\n", body.join("\n"))
}

pub fn save_birthdays(list: &[Birthday]) {
    paths::write_atomic(&paths::birthdays_file(), &birthdays_text(list));
    *CACHE.lock().unwrap() = None;
}

/// Hoje é o seu aniversário (a linha "eu")?
pub fn is_my_birthday(date: NaiveDate, list: &[Birthday]) -> bool {
    list.iter().any(|b| b.is_me() && b.month == date.month() && b.day == date.day())
}

fn birthday(date: NaiveDate, list: &[Birthday], pt: bool) -> Option<Holiday> {
    let todays: Vec<&Birthday> = list.iter().filter(|b| b.month == date.month() && b.day == date.day()).collect();
    if todays.is_empty() {
        return None;
    }
    if todays.iter().any(|b| b.is_me()) {
        return if pt {
            h("Feliz aniversário! 🥳", "Hoje o dia é seu, parabéns!", Some("party"))
        } else {
            h("Happy birthday! 🥳", "Today is all about you!", Some("party"))
        };
    }
    if todays.len() > 1 {
        let names: Vec<&str> = todays.iter().map(|b| b.name.as_str()).collect();
        let and = if pt { "e" } else { "and" };
        let list = format!("{} {and} {}", names[..names.len() - 1].join(", "), names[names.len() - 1]);
        return if pt {
            h(format!("{list} fazem aniversário! 🎂"), "Já mandou os parabéns?", Some("party"))
        } else {
            h(format!("{list} have birthdays! 🎂"), "Sent your wishes yet?", Some("party"))
        };
    }
    let b = todays[0];
    let age = b.year.filter(|y| date.year() > *y).map(|y| date.year() - y);
    if !pt {
        let title = match age {
            Some(n) => format!("{} turns {n}! 🎂", b.name),
            None => format!("{}'s birthday! 🎂", b.name),
        };
        return h(title, "Sent your wishes yet?", Some("party"));
    }
    let title = match age {
        Some(n) => format!("{} faz {n} anos! 🎂", b.name),
        None => format!("{} faz aniversário! 🎂", b.name),
    };
    let sub = if b.relation.is_empty() { "Já mandou os parabéns?".to_string() } else { format!("Já mandou os parabéns pra {}?", b.relation) };
    h(title, sub, Some("party"))
}

/// Domingo de Páscoa (algoritmo anônimo gregoriano).
pub fn easter(y: i32) -> NaiveDate {
    let (a, b, c) = (y % 19, y / 100, y % 100);
    let (d, e) = (b / 4, b % 4);
    let f = (b + 8) / 25;
    let g = (b - f + 1) / 3;
    let h = (19 * a + b - d - g + 15) % 30;
    let (i, k) = (c / 4, c % 4);
    let l = (32 + 2 * e + 2 * i - h - k) % 7;
    let m = (a + 11 * h + 22 * l) / 451;
    let month = (h + l - 7 * m + 114) / 31;
    let day = (h + l - 7 * m + 114) % 31 + 1;
    NaiveDate::from_ymd_opt(y, month as u32, day as u32).unwrap()
}

fn days_in_month(y: i32, m: u32) -> u32 {
    let next = if m == 12 { NaiveDate::from_ymd_opt(y + 1, 1, 1) } else { NaiveDate::from_ymd_opt(y, m + 1, 1) };
    next.unwrap().pred_opt().unwrap().day()
}

/// Language and region for the special days: the region decides WHICH days, the language the texts.
#[derive(Clone, Debug, PartialEq)]
pub struct Loc {
    pub pt: bool,
    pub region: String,
}

impl Loc {
    pub fn current() -> Loc {
        Loc { pt: crate::lang::is_pt(), region: crate::lang::region() }
    }
}

fn holiday(date: NaiveDate, loc: &Loc) -> Option<Holiday> {
    let (y, m, d) = (date.year(), date.month(), date.day());
    let br = loc.region == "BR";
    let us = loc.region == "US";
    // Title and subtitle in the chosen language.
    let l = |pt_t: &str, pt_s: &str, en_t: &str, en_s: &str, costume: Option<&'static str>| {
        if loc.pt { h(pt_t, pt_s, costume) } else { h(en_t, en_s, costume) }
    };
    let wd = date.weekday().num_days_from_sunday() + 1; // 1 = domingo … 7 = sábado (como no Swift)
    let e = easter(y);
    let rel_easter = |off: i64| e + Duration::days(off) == date;
    // O n-ésimo dia da semana do mês; n = -1 para o último.
    let is_nth = |n: i32, weekday: u32, month: u32| {
        if m != month || wd != weekday {
            return false;
        }
        if n > 0 {
            return ((d - 1) / 7 + 1) as i32 == n;
        }
        d + 7 > days_in_month(y, m)
    };
    // Black Friday: o dia depois da 4ª quinta-feira de novembro.
    let black_friday = || {
        if m != 11 || wd != 6 {
            return false;
        }
        let thu = date - Duration::days(1);
        (thu.day() - 1) / 7 + 1 == 4
    };
    let n = y - 2023;

    match (m, d) {
        // Everywhere
        (1, 1) => return l("Feliz Ano Novo! 🎆", &format!("Bora codar muito em {y}"), "Happy New Year! 🎆", &format!("Lots of code ahead in {y}"), Some("party")),
        (3, 8) => return l("Dia da Mulher 💐", "Salve todas as mulheres!", "Women's Day 💐", "Here's to all women!", None),
        (3, 14) => return l("Aniversário do Claude 🎂", &format!("{n} anos! E é Dia do π: 3,14159…"),
                            "Claude's birthday 🎂", &format!("{n} years old! And it's Pi Day: 3.14159…"), Some("party")),
        (4, 1) => return l("Dia da Mentira 🤥", "Hoje o código compilou de primeira", "April Fools' Day 🤥", "The code compiled on the first try today", None),
        (4, 22) => return l("Dia da Terra 🌎", "Cuide bem do planeta", "Earth Day 🌎", "Take good care of the planet", None),
        (5, 1) => return l("Dia do Trabalhador 🛠️", "Hoje o Claude trabalha por você", "Workers' Day 🛠️", "Today Claude works for you", None),
        (5, 4) => return l("May the 4th 🌌", "Que a Força esteja com você", "May the 4th 🌌", "May the Force be with you", None),
        (5, 25) => return l("Dia do Orgulho Nerd 🤓", "Não esqueça a toalha", "Towel Day 🤓", "Don't forget your towel", None),
        (10, 31) => return l("Halloween 🎃", if br { "E Dia do Saci! Bugs assustadores à solta" } else { "Bugs assustadores à solta" },
                             "Halloween 🎃", "Spooky bugs on the loose", Some("witch")),
        (12, 24) => return l("Véspera de Natal 🎄", "Hoje tem ceia!", "Christmas Eve 🎄", "Feast tonight!", Some("santa")),
        (12, 25) => return l("Feliz Natal! 🎄", "Ho ho ho, zero bugs", "Merry Christmas! 🎄", "Ho ho ho, zero bugs", Some("santa")),
        (12, 31) => return l("Último dia do ano 🥂", &format!("Último deploy de {y}"), "New Year's Eve 🥂", &format!("Last deploy of {y}"), Some("party")),
        // Brazil only
        (1, 6) if br => return l("Dia de Reis 👑", "Hora de desmontar a árvore", "Three Kings' Day 👑", "Time to take down the tree", Some("crown")),
        (4, 21) if br => return l("Tiradentes 🇧🇷", "Feriado! Bora descansar", "Tiradentes Day 🇧🇷", "Holiday! Time to rest", None),
        (5, 24) if br => return l("Dia do Café ☕", "Combustível oficial do código", "Coffee Day ☕", "The official fuel of code", None),
        (6, 12) if br => return l("Dia dos Namorados 💘", "Eu e você, pair programming", "Valentine's Day 💘", "You and me, pair programming", None),
        (6, 13) if br => return l("Santo Antônio 💒", "Dia do santo casamenteiro", "St. Anthony's Day 💒", "The matchmaker saint's day", Some("straw")),
        (6, 24) if br => return l("Arraiá do Claude! 🌽", "Olha a cobra! É mentira!", "Claude's June Festival! 🌽", "Look, a snake! Just kidding!", Some("straw")),
        (6, 29) if br => return l("São Pedro 🔥", "Último arraiá de junho", "St. Peter's Day 🔥", "The last June festival", Some("straw")),
        (7, 13) if br => return l("Dia do Rock 🎸", "Rock 'n' roll e commits", "Rock Day 🎸", "Rock 'n' roll and commits", None),
        (7, 20) if br => return l("Dia do Amigo 🤝", "Valeu pela parceria!", "Friendship Day 🤝", "Thanks for the partnership!", None),
        (7, 26) if br => return l("Dia dos Avós 👵👴", "Liga pra eles hoje", "Grandparents' Day 👵👴", "Give them a call today", None),
        (8, 22) if br => return l("Dia do Folclore 🧚", "Cuidado com o Saci nos bugs", "Folklore Day 🧚", "Watch out for the Saci in your bugs", None),
        (8, 29) if br => return l("Dia do Gamer 🎮", "GG, bem jogado", "Gamer Day 🎮", "GG, well played", None),
        (9, 7) if br => return l("Independência 🇧🇷", "Independência ou bug!", "Independence Day 🇧🇷", "Independence or bug!", None),
        (9, 22) if br => return l("Chegou a primavera 🌸", "Estação das flores", "Spring is here 🌸", "Season of flowers", None),
        (10, 12) if br => return l("Dia das Crianças 🪁", "Hoje o Claudinho é que manda", "Children's Day 🪁", "Today Claudinho is the boss", None),
        (10, 15) if br => return l("Dia do Professor 📚", "Obrigado, mestres!", "Teachers' Day 📚", "Thank you, teachers!", None),
        (11, 15) if br => return l("Proclamação da República 🇧🇷", "Feriado nacional", "Republic Day 🇧🇷", "National holiday", None),
        (11, 20) if br => return l("Dia da Consciência Negra ✊🏾", "Respeito e memória", "Black Awareness Day ✊🏾", "Respect and memory", None),
        // Everywhere except Brazil
        (2, 14) if !br => return l("Dia dos Namorados 💘", "Eu e você, pair programming", "Valentine's Day 💘", "You and me, pair programming", None),
        (3, 17) if !br => return l("Dia de São Patrício ☘️", "Só commits verdes", "St. Patrick's Day ☘️", "Green commits only", None),
        (10, 1) if !br => return l("Dia Internacional do Café ☕", "Combustível oficial do código", "International Coffee Day ☕", "The official fuel of code", None),
        // United States only
        (7, 4) if us => return l("Independência dos EUA 🇺🇸", "Fogos e commits fresquinhos", "Independence Day 🇺🇸", "Fireworks and fresh commits", None),
        _ => {}
    }
    if date.ordinal() == 256 {
        return l("Dia do Programador 💻", "Dia 256 do ano, salve!", "Programmer's Day 💻", "Day 256 of the year, cheers!", None);
    }
    if br && (rel_easter(-48) || rel_easter(-47)) {
        return l("É Carnaval! 🎭", "Bloco do Claude na rua", "It's Carnival! 🎭", "Claude's parade hits the street", Some("mask"));
    }
    if rel_easter(0) {
        return l("Feliz Páscoa! 🐰", "Caça aos ovos (e aos bugs)", "Happy Easter! 🐰", "Hunting eggs (and bugs)", Some("bunny"));
    }
    if br && rel_easter(60) {
        return l("Corpus Christi ⛪", "Feriadão à vista?", "Corpus Christi ⛪", "Long weekend ahead?", None);
    }
    if is_nth(2, 1, 5) {
        return l("Dia das Mães 💐", "Já ligou pra sua mãe?", "Mother's Day 💐", "Called your mom yet?", None);
    }
    // Father's Day: 2nd Sunday of August in Brazil, 3rd Sunday of June elsewhere.
    if (br && is_nth(2, 1, 8)) || (!br && is_nth(3, 1, 6)) {
        return l("Dia dos Pais 👔", "Já ligou pro seu pai?", "Father's Day 👔", "Called your dad yet?", None);
    }
    if is_nth(-1, 6, 7) {
        return l("Dia do Sysadmin 🖥️", "Já tentou desligar e ligar de novo?", "Sysadmin Day 🖥️", "Have you tried turning it off and on again?", None);
    }
    if us && is_nth(4, 5, 11) {
        return l("Ação de Graças 🦃", "Obrigado por codar comigo!", "Thanksgiving 🦃", "Thanks for coding with me!", None);
    }
    if black_friday() {
        return l("Black Friday 🛍️", "Tokens em promoção? Quem dera", "Black Friday 🛍️", "Tokens on sale? If only", None);
    }
    None
}

/// Aniversários primeiro, depois as datas comemorativas (no idioma e na região de agora).
pub fn on(date: NaiveDate, birthdays: &[Birthday]) -> Option<Holiday> {
    on_in(date, birthdays, &Loc::current())
}

pub fn on_in(date: NaiveDate, birthdays: &[Birthday], loc: &Loc) -> Option<Holiday> {
    birthday(date, birthdays, loc.pt).or_else(|| holiday(date, loc))
}

/// A próxima data especial depois de `date` (até um ano).
pub fn next(date: NaiveDate, birthdays: &[Birthday]) -> Option<(NaiveDate, Holiday)> {
    let loc = Loc::current();
    (1..=366).map(|i| date + Duration::days(i)).find_map(|d| on_in(d, birthdays, &loc).map(|h| (d, h)))
}

pub fn today_date() -> NaiveDate {
    Local::now().date_naive()
}

// Hoje (com cache: o núcleo pergunta várias vezes por segundo).
struct Cache {
    day: NaiveDate,
    loc: Loc,
    at: f64,
    value: Option<Holiday>,
    birthdays: Vec<Birthday>,
}
static CACHE: Mutex<Option<Cache>> = Mutex::new(None);

fn cached() -> std::sync::MutexGuard<'static, Option<Cache>> {
    let mut g = CACHE.lock().unwrap();
    let day = today_date();
    let now = paths::now();
    let loc = Loc::current();
    if !g.as_ref().is_some_and(|c| c.day == day && c.loc == loc && now - c.at < 30.0) {
        let birthdays = read_birthdays();
        *g = Some(Cache { day, at: now, value: on_in(day, &birthdays, &loc), birthdays, loc });
    }
    g
}

pub fn today() -> Option<Holiday> {
    cached().as_ref().and_then(|c| c.value.clone())
}

pub fn birthdays_cached() -> Vec<Birthday> {
    cached().as_ref().map(|c| c.birthdays.clone()).unwrap_or_default()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn ymd(y: i32, m: u32, d: u32) -> NaiveDate {
        NaiveDate::from_ymd_opt(y, m, d).unwrap()
    }
    fn title(y: i32, m: u32, d: u32) -> Option<String> {
        on(ymd(y, m, d), &[]).map(|h| h.title)
    }

    #[test]
    fn easter_dates() {
        assert_eq!(easter(2024), ymd(2024, 3, 31));
        assert_eq!(easter(2025), ymd(2025, 4, 20));
        assert_eq!(easter(2026), ymd(2026, 4, 5));
        assert_eq!(easter(2027), ymd(2027, 3, 28));
    }

    #[test]
    fn carnaval_pascoa_corpus() {
        // 2026: Carnaval 16 e 17/02, Páscoa 05/04, Corpus Christi 04/06.
        assert_eq!(title(2026, 2, 16).as_deref(), Some("É Carnaval! 🎭"));
        assert_eq!(title(2026, 2, 17).as_deref(), Some("É Carnaval! 🎭"));
        assert_eq!(title(2026, 2, 18), None);
        assert_eq!(on(ymd(2026, 2, 17), &[]).unwrap().costume, Some("mask"));
        assert_eq!(title(2026, 4, 5).as_deref(), Some("Feliz Páscoa! 🐰"));
        assert_eq!(on(ymd(2026, 4, 5), &[]).unwrap().costume, Some("bunny"));
        assert_eq!(title(2026, 6, 4).as_deref(), Some("Corpus Christi ⛪"));
        // 2027: Carnaval 08 e 09/02, Páscoa 28/03, Corpus Christi 27/05.
        assert_eq!(title(2027, 2, 8).as_deref(), Some("É Carnaval! 🎭"));
        assert_eq!(title(2027, 2, 9).as_deref(), Some("É Carnaval! 🎭"));
        assert_eq!(title(2027, 2, 10), None);
        assert_eq!(title(2027, 3, 28).as_deref(), Some("Feliz Páscoa! 🐰"));
        assert_eq!(title(2027, 5, 27).as_deref(), Some("Corpus Christi ⛪"));
    }

    #[test]
    fn fixed_and_floating_days() {
        assert_eq!(title(2026, 12, 25).as_deref(), Some("Feliz Natal! 🎄"));
        assert_eq!(on(ymd(2026, 1, 1), &[]).unwrap().subtitle, "Bora codar muito em 2026");
        assert_eq!(on(ymd(2026, 3, 14), &[]).unwrap().subtitle, "3 anos! E é Dia do π: 3,14159…");
        // Dia do Programador: 13/09 (ano normal), 12/09 (bissexto).
        assert_eq!(title(2026, 9, 13).as_deref(), Some("Dia do Programador 💻"));
        assert_eq!(title(2028, 9, 12).as_deref(), Some("Dia do Programador 💻"));
        // Dia das Mães 2026: 10/05; Dia dos Pais 2026: 09/08; Sysadmin 2026: 31/07.
        assert_eq!(title(2026, 5, 10).as_deref(), Some("Dia das Mães 💐"));
        assert_eq!(title(2026, 5, 3), None);
        assert_eq!(title(2026, 8, 9).as_deref(), Some("Dia dos Pais 👔"));
        assert_eq!(title(2026, 7, 31).as_deref(), Some("Dia do Sysadmin 🖥️"));
        assert_eq!(title(2026, 7, 24), None);
        // Black Friday: 27/11/2026 e 26/11/2027.
        assert_eq!(title(2026, 11, 27).as_deref(), Some("Black Friday 🛍️"));
        assert_eq!(title(2027, 11, 26).as_deref(), Some("Black Friday 🛍️"));
        assert_eq!(title(2026, 11, 20).as_deref(), Some("Dia da Consciência Negra ✊🏾"));
        assert_eq!(title(2026, 11, 26), None);
    }

    #[test]
    fn next_day() {
        let (d, h) = next(ymd(2026, 11, 27), &[]).unwrap();
        assert_eq!(d, ymd(2026, 12, 24));
        assert_eq!(h.costume, Some("santa"));
    }

    #[test]
    fn birthdays_parse_and_greet() {
        let text = "# comentário\n\n15/08/1990 Carlos, primo\n3/12 Ana,irmã\n28/11 eu\nlixo aqui\n32 x\n1/2/90 Ano curto\n07/07 Bia\n07/07 Gabi, amiga\n07/07 Edu\n";
        let b = parse_birthdays(text);
        assert_eq!(b.len(), 6);
        assert_eq!(b[0], Birthday { day: 15, month: 8, year: Some(1990), name: "Carlos".into(), relation: "primo".into() });
        assert_eq!(b[1], Birthday { day: 3, month: 12, year: None, name: "Ana".into(), relation: "irmã".into() });
        assert!(b[2].is_me());
        let carlos = on(ymd(2026, 8, 15), &b).unwrap();
        assert_eq!(carlos.title, "Carlos faz 36 anos! 🎂");
        assert_eq!(carlos.subtitle, "Já mandou os parabéns pra primo?");
        assert_eq!(carlos.costume, Some("party"));
        assert_eq!(on(ymd(2026, 11, 28), &b).unwrap().title, "Feliz aniversário! 🥳");
        assert!(is_my_birthday(ymd(2026, 11, 28), &b));
        assert_eq!(on(ymd(2026, 7, 7), &b).unwrap().title, "Bia, Gabi e Edu fazem aniversário! 🎂");
        // Aniversário vence feriado.
        let natal = vec![Birthday { day: 25, month: 12, year: None, name: "Jesus".into(), relation: String::new() }];
        assert_eq!(on(ymd(2026, 12, 25), &natal).unwrap().title, "Jesus faz aniversário! 🎂");
        assert_eq!(on(ymd(2026, 12, 25), &natal).unwrap().subtitle, "Já mandou os parabéns?");
        // Grava e lê de volta.
        let text = birthdays_text(&b);
        assert!(text.starts_with("# Aniversários do Claudinho"));
        assert!(text.contains("\n15/08/1990 Carlos, primo\n"));
        assert!(text.contains("\n03/12 Ana, irmã\n"));
        assert_eq!(sorted(parse_birthdays(&text)), sorted(b));
    }

    fn in_loc(y: i32, m: u32, d: u32, pt: bool, region: &str) -> Option<Holiday> {
        on_in(ymd(y, m, d), &[], &Loc { pt, region: region.into() })
    }

    #[test]
    fn region_decides_which_days() {
        // Valentine's Day: 06/12 in Brazil, 02/14 everywhere else.
        assert_eq!(in_loc(2026, 2, 14, true, "BR"), None);
        assert_eq!(in_loc(2026, 6, 12, true, "BR").unwrap().title, "Dia dos Namorados 💘");
        assert_eq!(in_loc(2026, 2, 14, false, "US").unwrap().title, "Valentine's Day 💘");
        assert_eq!(in_loc(2026, 2, 14, true, "PT").unwrap().title, "Dia dos Namorados 💘");
        assert_eq!(in_loc(2026, 6, 12, false, "US"), None);
        // Thanksgiving (4th Thursday of November): only in the US.
        assert_eq!(in_loc(2026, 11, 26, false, "US").unwrap().title, "Thanksgiving 🦃");
        assert_eq!(in_loc(2026, 11, 26, true, "US").unwrap().title, "Ação de Graças 🦃");
        assert_eq!(in_loc(2026, 11, 26, false, "GB"), None);
        assert_eq!(in_loc(2026, 11, 26, true, "BR"), None);
        assert_eq!(in_loc(2026, 11, 27, false, "GB").unwrap().title, "Black Friday 🛍️");
        // July 4th only in the US; Carnival only in Brazil.
        assert_eq!(in_loc(2026, 7, 4, false, "US").unwrap().title, "Independence Day 🇺🇸");
        assert_eq!(in_loc(2026, 7, 4, false, "GB"), None);
        assert_eq!(in_loc(2026, 2, 16, false, "BR").unwrap().title, "It's Carnival! 🎭");
        assert_eq!(in_loc(2026, 2, 16, false, "US"), None);
        // Father's Day: 08/09/2026 in Brazil, 06/21/2026 elsewhere.
        assert_eq!(in_loc(2026, 8, 9, false, "BR").unwrap().title, "Father's Day 👔");
        assert_eq!(in_loc(2026, 8, 9, false, "US"), None);
        assert_eq!(in_loc(2026, 6, 21, false, "US").unwrap().title, "Father's Day 👔");
        assert_eq!(in_loc(2026, 6, 21, true, "BR"), None);
        // Halloween: the Saci only in Brazil.
        assert_eq!(in_loc(2026, 10, 31, true, "BR").unwrap().subtitle, "E Dia do Saci! Bugs assustadores à solta");
        assert_eq!(in_loc(2026, 10, 31, true, "US").unwrap().subtitle, "Bugs assustadores à solta");
        assert_eq!(in_loc(2026, 10, 31, false, "BR").unwrap().subtitle, "Spooky bugs on the loose");
        // Same day, other language.
        assert_eq!(in_loc(2026, 3, 14, false, "").unwrap().subtitle, "3 years old! And it's Pi Day: 3.14159…");
        assert_eq!(in_loc(2026, 12, 25, false, "").unwrap().title, "Merry Christmas! 🎄");
    }

    #[test]
    fn birthdays_in_english() {
        let b = parse_birthdays("15/08/1990 Carlos, primo\n28/11 Me\n07/07 Bia\n07/07 Gabi\n03/12 Ana, irmã\n");
        assert!(b[1].is_me());
        let en = Loc { pt: false, region: "US".into() };
        assert_eq!(on_in(ymd(2026, 8, 15), &b, &en).unwrap().title, "Carlos turns 36! 🎂");
        assert_eq!(on_in(ymd(2026, 8, 15), &b, &en).unwrap().subtitle, "Sent your wishes yet?");
        assert_eq!(on_in(ymd(2026, 12, 3), &b, &en).unwrap().title, "Ana's birthday! 🎂");
        assert_eq!(on_in(ymd(2026, 11, 28), &b, &en).unwrap().title, "Happy birthday! 🥳");
        assert_eq!(on_in(ymd(2026, 11, 28), &b, &en).unwrap().subtitle, "Today is all about you!");
        assert_eq!(on_in(ymd(2026, 7, 7), &b, &en).unwrap().title, "Bia and Gabi have birthdays! 🎂");
        assert!(is_my_birthday(ymd(2026, 11, 28), &b));
    }
}
