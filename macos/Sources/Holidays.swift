import Foundation

/// Special days: on these the mascot dances now and then on its own, showing a greeting
/// instead of the status (and also when you make it dance).
/// Birthdays come from ~/.claude/claudebar/aniversarios.txt (one per line: "DD/MM Name, relation").
struct Holiday {
    let title: String
    let subtitle: String
    var costume: Costume? = nil      // worn all day

    static let birthdaysFile = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".claude/claudebar/aniversarios.txt")

    private static var cache: (day: String, value: Holiday?, at: Double)?

    /// Today's special day, if any (cached; the scene asks for it every frame while dancing).
    static func today() -> Holiday? {
        let now = Date()
        let key = dayKey(now) + (Lang.pt ? "pt" : "en")
        if let c = cache, c.day == key, now.timeIntervalSince1970 - c.at < 30 { return c.value }
        let v = on(now)
        cache = (key, v, now.timeIntervalSince1970)
        return v
    }

    /// The next special day after today, within a year (for the menu preview).
    static func next(after date: Date = Date()) -> (date: Date, holiday: Holiday)? {
        let cal = Calendar(identifier: .gregorian)
        for i in 1...366 {
            guard let d = cal.date(byAdding: .day, value: i, to: date) else { continue }
            if let h = on(d) { return (d, h) }
        }
        return nil
    }

    /// Birthdays first, then holidays.
    static func on(_ date: Date) -> Holiday? {
        birthday(on: date) ?? holiday(on: date)
    }

    private static func dayKey(_ d: Date) -> String {
        let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: d)
        return "\(c.year ?? 0)-\(c.month ?? 0)-\(c.day ?? 0)"
    }

    /// Is today your own birthday (the "eu" or "me" line in the birthdays file)?
    static func isMyBirthday(_ date: Date = Date()) -> Bool {
        let c = Calendar(identifier: .gregorian).dateComponents([.month, .day], from: date)
        return readBirthdays().contains { isMe($0.name) && $0.month == c.month && $0.day == c.day }
    }

    // MARK: Birthdays

    private struct Birthday { let month: Int, day: Int, year: Int?, name: String, relation: String }

    private static func readBirthdays() -> [Birthday] {
        guard let text = try? String(contentsOf: birthdaysFile, encoding: .utf8) else { return [] }
        var out: [Birthday] = []
        for raw in text.components(separatedBy: .newlines) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") { continue }
            guard line.range(of: #"^\d{1,2}/\d{1,2}(/\d{4})?\s+\S"#, options: .regularExpression) != nil else { continue }
            let parts = line.split(separator: " ", maxSplits: 1).map(String.init)
            guard parts.count == 2 else { continue }
            let date = parts[0].split(separator: "/").compactMap { Int($0) }
            guard date.count >= 2 else { continue }
            let who = parts[1].split(separator: ",", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            out.append(Birthday(month: date[1], day: date[0], year: date.count > 2 ? date[2] : nil,
                                name: who[0], relation: who.count > 1 ? who[1] : ""))
        }
        return out
    }

    private static func isMe(_ name: String) -> Bool { ["eu", "me"].contains(name.lowercased()) }

    private static func birthday(on date: Date) -> Holiday? {
        let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        let todays = readBirthdays().filter { $0.month == c.month && $0.day == c.day }
        guard !todays.isEmpty else { return nil }
        if todays.contains(where: { isMe($0.name) }) {
            return Holiday(title: L("Feliz aniversário! 🥳", "Happy birthday! 🥳"),
                           subtitle: L("Hoje o dia é seu, parabéns!", "Today is all about you!"), costume: .party)
        }
        let wishes = L("Já mandou os parabéns?", "Sent your wishes yet?")
        if todays.count > 1 {
            let names = todays.map(\.name)
            let list = names.dropLast().joined(separator: ", ") + L(" e ", " and ") + names.last!
            return Holiday(title: L("\(list) fazem aniversário! 🎂", "\(list) have birthdays! 🎂"), subtitle: wishes, costume: .party)
        }
        let b = todays[0]
        var title = L("\(b.name) faz aniversário! 🎂", "\(b.name)'s birthday! 🎂")
        if let y = b.year, let now = c.year, now > y { title = L("\(b.name) faz \(now - y) anos! 🎂", "\(b.name) turns \(now - y)! 🎂") }
        let sub = Lang.pt && !b.relation.isEmpty ? "Já mandou os parabéns pra \(b.relation)?" : wishes
        return Holiday(title: title, subtitle: sub, costume: .party)
    }

    // MARK: Holidays
    // Which days appear depends on the system region (Brazil, United States, elsewhere);
    // the texts follow the app language.

    private static func h(_ ptTitle: String, _ ptSub: String, _ enTitle: String, _ enSub: String, _ costume: Costume? = nil) -> Holiday {
        Holiday(title: L(ptTitle, enTitle), subtitle: L(ptSub, enSub), costume: costume)
    }

    private static func holiday(on date: Date) -> Holiday? {
        let cal = Calendar(identifier: .gregorian)
        let c = cal.dateComponents([.year, .month, .day, .weekday], from: date)
        guard let y = c.year, let m = c.month, let d = c.day, let wd = c.weekday else { return nil }
        let region = Lang.region
        let br = region == "BR", us = region == "US"
        let dayOfYear = cal.ordinality(of: .day, in: .year, for: date) ?? 0
        let easter = easterSunday(y, cal)
        func relEaster(_ offset: Int) -> Bool {
            guard let e = easter, let x = cal.date(byAdding: .day, value: offset, to: e) else { return false }
            return cal.isDate(x, inSameDayAs: date)
        }
        /// The n-th given weekday of a month (1 = Sunday ... 7 = Saturday); n = -1 for the last one.
        func isNth(_ n: Int, _ weekday: Int, of month: Int) -> Bool {
            guard m == month, wd == weekday else { return false }
            if n > 0 { return (d - 1) / 7 + 1 == n }
            let days = cal.range(of: .day, in: .month, for: date)?.count ?? 31
            return d + 7 > days
        }
        // Black Friday: the day after the 4th Thursday of November.
        func isBlackFriday() -> Bool {
            guard m == 11, wd == 6, let thu = cal.date(byAdding: .day, value: -1, to: date) else { return false }
            return (cal.component(.day, from: thu) - 1) / 7 + 1 == 4
        }

        // Everywhere
        switch (m, d) {
        case (1, 1): return h("Feliz Ano Novo! 🎆", "Bora codar muito em \(y)", "Happy New Year! 🎆", "Lots of code ahead in \(y)", .party)
        case (3, 8): return h("Dia da Mulher 💐", "Salve todas as mulheres!", "Women's Day 💐", "Here's to all women!")
        case (3, 14): return h("Aniversário do Claude 🎂", "\(y - 2023) anos! E é Dia do π: 3,14159…",
                               "Claude's birthday 🎂", "\(y - 2023) years old! And it's Pi Day: 3.14159…", .party)
        case (4, 1): return h("Dia da Mentira 🤥", "Hoje o código compilou de primeira", "April Fools' Day 🤥", "The code compiled on the first try today")
        case (4, 22): return h("Dia da Terra 🌎", "Cuide bem do planeta", "Earth Day 🌎", "Take good care of the planet")
        case (5, 1): return h("Dia do Trabalhador 🛠️", "Hoje o Claude trabalha por você", "Workers' Day 🛠️", "Today Claude works for you")
        case (5, 4): return h("May the 4th 🌌", "Que a Força esteja com você", "May the 4th 🌌", "May the Force be with you")
        case (5, 25): return h("Dia do Orgulho Nerd 🤓", "Não esqueça a toalha", "Towel Day 🤓", "Don't forget your towel")
        case (10, 31): return h("Halloween 🎃", br ? "E Dia do Saci! Bugs assustadores à solta" : "Bugs assustadores à solta",
                                "Halloween 🎃", "Spooky bugs on the loose", .witch)
        case (12, 24): return h("Véspera de Natal 🎄", "Hoje tem ceia!", "Christmas Eve 🎄", "Feast tonight!", .santa)
        case (12, 25): return h("Feliz Natal! 🎄", "Ho ho ho, zero bugs", "Merry Christmas! 🎄", "Ho ho ho, zero bugs", .santa)
        case (12, 31): return h("Último dia do ano 🥂", "Último deploy de \(y)", "New Year's Eve 🥂", "Last deploy of \(y)", .party)
        default: break
        }

        if br {
            switch (m, d) {
            case (1, 6): return h("Dia de Reis 👑", "Hora de desmontar a árvore", "Three Kings' Day 👑", "Time to take down the tree", .crown)
            case (4, 21): return h("Tiradentes 🇧🇷", "Feriado! Bora descansar", "Tiradentes Day 🇧🇷", "Holiday! Time to rest")
            case (5, 24): return h("Dia do Café ☕", "Combustível oficial do código", "Coffee Day ☕", "The official fuel of code")
            case (6, 12): return h("Dia dos Namorados 💘", "Eu e você, pair programming", "Valentine's Day 💘", "You and me, pair programming")
            case (6, 13): return h("Santo Antônio 💒", "Dia do santo casamenteiro", "St. Anthony's Day 💒", "The matchmaker saint's day", .straw)
            case (6, 24): return h("Arraiá do Claude! 🌽", "Olha a cobra! É mentira!", "Claude's June Festival! 🌽", "Look, a snake! Just kidding!", .straw)
            case (6, 29): return h("São Pedro 🔥", "Último arraiá de junho", "St. Peter's Day 🔥", "The last June festival", .straw)
            case (7, 13): return h("Dia do Rock 🎸", "Rock 'n' roll e commits", "Rock Day 🎸", "Rock 'n' roll and commits")
            case (7, 20): return h("Dia do Amigo 🤝", "Valeu pela parceria!", "Friendship Day 🤝", "Thanks for the partnership!")
            case (7, 26): return h("Dia dos Avós 👵👴", "Liga pra eles hoje", "Grandparents' Day 👵👴", "Give them a call today")
            case (8, 22): return h("Dia do Folclore 🧚", "Cuidado com o Saci nos bugs", "Folklore Day 🧚", "Watch out for the Saci in your bugs")
            case (8, 29): return h("Dia do Gamer 🎮", "GG, bem jogado", "Gamer Day 🎮", "GG, well played")
            case (9, 7): return h("Independência 🇧🇷", "Independência ou bug!", "Independence Day 🇧🇷", "Independence or bug!")
            case (9, 22): return h("Chegou a primavera 🌸", "Estação das flores", "Spring is here 🌸", "Season of flowers")
            case (10, 12): return h("Dia das Crianças 🪁", "Hoje o Claudinho é que manda", "Children's Day 🪁", "Today Claudinho is the boss")
            case (10, 15): return h("Dia do Professor 📚", "Obrigado, mestres!", "Teachers' Day 📚", "Thank you, teachers!")
            case (11, 15): return h("Proclamação da República 🇧🇷", "Feriado nacional", "Republic Day 🇧🇷", "National holiday")
            case (11, 20): return h("Dia da Consciência Negra ✊🏾", "Respeito e memória", "Black Awareness Day ✊🏾", "Respect and memory")
            default: break
            }
        } else {
            switch (m, d) {
            case (2, 14): return h("Dia dos Namorados 💘", "Eu e você, pair programming", "Valentine's Day 💘", "You and me, pair programming")
            case (3, 17): return h("Dia de São Patrício ☘️", "Só commits verdes", "St. Patrick's Day ☘️", "Green commits only")
            case (10, 1): return h("Dia Internacional do Café ☕", "Combustível oficial do código", "International Coffee Day ☕", "The official fuel of code")
            case (7, 4) where us: return h("Independência dos EUA 🇺🇸", "Fogos e commits fresquinhos", "Independence Day 🇺🇸", "Fireworks and fresh commits")
            default: break
            }
        }

        if dayOfYear == 256 { return h("Dia do Programador 💻", "Dia 256 do ano, salve!", "Programmer's Day 💻", "Day 256 of the year, cheers!") }
        if relEaster(0) { return h("Feliz Páscoa! 🐰", "Caça aos ovos (e aos bugs)", "Happy Easter! 🐰", "Hunting eggs (and bugs)", .bunny) }
        if isNth(2, 1, of: 5) { return h("Dia das Mães 💐", "Já ligou pra sua mãe?", "Mother's Day 💐", "Called your mom yet?") }
        if isNth(-1, 6, of: 7) { return h("Dia do Sysadmin 🖥️", "Já tentou desligar e ligar de novo?", "Sysadmin Day 🖥️", "Have you tried turning it off and on again?") }
        if br {
            if relEaster(-48) || relEaster(-47) { return h("É Carnaval! 🎭", "Bloco do Claude na rua", "It's Carnival! 🎭", "Claude's parade hits the street", .mask) }
            if relEaster(60) { return h("Corpus Christi ⛪", "Feriadão à vista?", "Corpus Christi ⛪", "Long weekend ahead?") }
            if isNth(2, 1, of: 8) { return h("Dia dos Pais 👔", "Já ligou pro seu pai?", "Father's Day 👔", "Called your dad yet?") }
        } else {
            if isNth(3, 1, of: 6) { return h("Dia dos Pais 👔", "Já ligou pro seu pai?", "Father's Day 👔", "Called your dad yet?") }
            if us && isNth(4, 5, of: 11) { return h("Ação de Graças 🦃", "Obrigado por codar comigo!", "Thanksgiving 🦃", "Thanks for coding with me!") }
        }
        if isBlackFriday() { return h("Black Friday 🛍️", "Tokens em promoção? Quem dera", "Black Friday 🛍️", "Tokens on sale? If only") }
        return nil
    }

    /// Gregorian Easter Sunday (anonymous algorithm).
    private static func easterSunday(_ y: Int, _ cal: Calendar) -> Date? {
        let a = y % 19, b = y / 100, c = y % 100, d = b / 4, e = b % 4
        let f = (b + 8) / 25, g = (b - f + 1) / 3, h = (19 * a + b - d - g + 15) % 30
        let i = c / 4, k = c % 4, l = (32 + 2 * e + 2 * i - h - k) % 7
        let m = (a + 11 * h + 22 * l) / 451
        let month = (h + l - 7 * m + 114) / 31, day = (h + l - 7 * m + 114) % 31 + 1
        return cal.date(from: DateComponents(year: y, month: month, day: day))
    }
}
