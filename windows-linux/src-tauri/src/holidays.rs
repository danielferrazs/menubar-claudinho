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
    pub fn is_me(&self) -> bool {
        self.name.to_lowercase() == "eu"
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

pub const BIRTHDAYS_HEADER: &str = "# Aniversários do Claudinho\n\
# Um por linha:  DD/MM Nome, parentesco\n\
# O parentesco é opcional. Com o ano (DD/MM/AAAA), ele mostra a idade.\n\
# Use \"eu\" como nome para o seu aniversário.\n\
# Exemplo:  15/08/1990 Carlos, primo\n\n";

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

fn birthday(date: NaiveDate, list: &[Birthday]) -> Option<Holiday> {
    let todays: Vec<&Birthday> = list.iter().filter(|b| b.month == date.month() && b.day == date.day()).collect();
    if todays.is_empty() {
        return None;
    }
    if todays.iter().any(|b| b.is_me()) {
        return h("Feliz aniversário! 🥳", "Hoje o dia é seu, parabéns!", Some("party"));
    }
    if todays.len() > 1 {
        let names: Vec<&str> = todays.iter().map(|b| b.name.as_str()).collect();
        let list = format!("{} e {}", names[..names.len() - 1].join(", "), names[names.len() - 1]);
        return h(format!("{list} fazem aniversário! 🎂"), "Já mandou os parabéns?", Some("party"));
    }
    let b = todays[0];
    let mut title = format!("{} faz aniversário! 🎂", b.name);
    if let Some(y) = b.year {
        if date.year() > y {
            title = format!("{} faz {} anos! 🎂", b.name, date.year() - y);
        }
    }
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

fn holiday(date: NaiveDate) -> Option<Holiday> {
    let (y, m, d) = (date.year(), date.month(), date.day());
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

    match (m, d) {
        (1, 1) => return h("Feliz Ano Novo! 🎆", format!("Bora codar muito em {y}"), Some("party")),
        (1, 6) => return h("Dia de Reis 👑", "Hora de desmontar a árvore", Some("crown")),
        (3, 8) => return h("Dia da Mulher 💐", "Salve todas as mulheres!", None),
        (3, 14) => return h("Aniversário do Claude 🎂", format!("{} anos! E é Dia do π: 3,14159…", y - 2023), Some("party")),
        (4, 1) => return h("Dia da Mentira 🤥", "Hoje o código compilou de primeira", None),
        (4, 21) => return h("Tiradentes 🇧🇷", "Feriado! Bora descansar", None),
        (4, 22) => return h("Dia da Terra 🌎", "Cuide bem do planeta", None),
        (5, 1) => return h("Dia do Trabalhador 🛠️", "Hoje o Claude trabalha por você", None),
        (5, 4) => return h("May the 4th 🌌", "Que a Força esteja com você", None),
        (5, 24) => return h("Dia do Café ☕", "Combustível oficial do código", None),
        (5, 25) => return h("Dia do Orgulho Nerd 🤓", "Não esqueça a toalha", None),
        (6, 12) => return h("Dia dos Namorados 💘", "Eu e você, pair programming", None),
        (6, 13) => return h("Santo Antônio 💒", "Dia do santo casamenteiro", Some("straw")),
        (6, 24) => return h("Arraiá do Claude! 🌽", "Olha a cobra! É mentira!", Some("straw")),
        (6, 29) => return h("São Pedro 🔥", "Último arraiá de junho", Some("straw")),
        (7, 13) => return h("Dia do Rock 🎸", "Rock 'n' roll e commits", None),
        (7, 20) => return h("Dia do Amigo 🤝", "Valeu pela parceria!", None),
        (7, 26) => return h("Dia dos Avós 👵👴", "Liga pra eles hoje", None),
        (8, 22) => return h("Dia do Folclore 🧚", "Cuidado com o Saci nos bugs", None),
        (8, 29) => return h("Dia do Gamer 🎮", "GG, bem jogado", None),
        (9, 7) => return h("Independência 🇧🇷", "Independência ou bug!", None),
        (9, 22) => return h("Chegou a primavera 🌸", "Estação das flores", None),
        (10, 12) => return h("Dia das Crianças 🪁", "Hoje o Claudinho é que manda", None),
        (10, 15) => return h("Dia do Professor 📚", "Obrigado, mestres!", None),
        (10, 31) => return h("Halloween 🎃", "E Dia do Saci! Bugs assustadores à solta", Some("witch")),
        (11, 15) => return h("Proclamação da República 🇧🇷", "Feriado nacional", None),
        (11, 20) => return h("Dia da Consciência Negra ✊🏾", "Respeito e memória", None),
        (12, 24) => return h("Véspera de Natal 🎄", "Hoje tem ceia!", Some("santa")),
        (12, 25) => return h("Feliz Natal! 🎄", "Ho ho ho, zero bugs", Some("santa")),
        (12, 31) => return h("Último dia do ano 🥂", format!("Último deploy de {y}"), Some("party")),
        _ => {}
    }
    if date.ordinal() == 256 {
        return h("Dia do Programador 💻", "Dia 256 do ano, salve!", None);
    }
    if rel_easter(-48) || rel_easter(-47) {
        return h("É Carnaval! 🎭", "Bloco do Claude na rua", Some("mask"));
    }
    if rel_easter(0) {
        return h("Feliz Páscoa! 🐰", "Caça aos ovos (e aos bugs)", Some("bunny"));
    }
    if rel_easter(60) {
        return h("Corpus Christi ⛪", "Feriadão à vista?", None);
    }
    if is_nth(2, 1, 5) {
        return h("Dia das Mães 💐", "Já ligou pra sua mãe?", None);
    }
    if is_nth(2, 1, 8) {
        return h("Dia dos Pais 👔", "Já ligou pro seu pai?", None);
    }
    if is_nth(-1, 6, 7) {
        return h("Dia do Sysadmin 🖥️", "Já tentou desligar e ligar de novo?", None);
    }
    if black_friday() {
        return h("Black Friday 🛍️", "Tokens em promoção? Quem dera", None);
    }
    None
}

/// Aniversários primeiro, depois as datas comemorativas.
pub fn on(date: NaiveDate, birthdays: &[Birthday]) -> Option<Holiday> {
    birthday(date, birthdays).or_else(|| holiday(date))
}

/// A próxima data especial depois de `date` (até um ano).
pub fn next(date: NaiveDate, birthdays: &[Birthday]) -> Option<(NaiveDate, Holiday)> {
    (1..=366).map(|i| date + Duration::days(i)).find_map(|d| on(d, birthdays).map(|h| (d, h)))
}

pub fn today_date() -> NaiveDate {
    Local::now().date_naive()
}

// Hoje (com cache: o núcleo pergunta várias vezes por segundo).
struct Cache {
    day: NaiveDate,
    at: f64,
    value: Option<Holiday>,
    birthdays: Vec<Birthday>,
}
static CACHE: Mutex<Option<Cache>> = Mutex::new(None);

fn cached() -> std::sync::MutexGuard<'static, Option<Cache>> {
    let mut g = CACHE.lock().unwrap();
    let day = today_date();
    let now = paths::now();
    if !g.as_ref().is_some_and(|c| c.day == day && now - c.at < 30.0) {
        let birthdays = read_birthdays();
        *g = Some(Cache { day, at: now, value: on(day, &birthdays), birthdays });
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
        assert!(text.starts_with("# Aniversários do Claudinho\n"));
        assert!(text.contains("\n15/08/1990 Carlos, primo\n"));
        assert!(text.contains("\n03/12 Ana, irmã\n"));
        assert_eq!(sorted(parse_birthdays(&text)), sorted(b));
    }
}
