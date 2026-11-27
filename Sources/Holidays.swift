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
        let key = dayKey(now)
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

    /// Is today your own birthday (the "eu" line in the birthdays file)?
    static func isMyBirthday(_ date: Date = Date()) -> Bool {
        let c = Calendar(identifier: .gregorian).dateComponents([.month, .day], from: date)
        return readBirthdays().contains { $0.name.lowercased() == "eu" && $0.month == c.month && $0.day == c.day }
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

    private static func birthday(on date: Date) -> Holiday? {
        let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        let todays = readBirthdays().filter { $0.month == c.month && $0.day == c.day }
        guard !todays.isEmpty else { return nil }
        if todays.contains(where: { $0.name.lowercased() == "eu" }) {
            return Holiday(title: "Feliz aniversário! 🥳", subtitle: "Hoje o dia é seu, parabéns!", costume: .party)
        }
        if todays.count > 1 {
            let names = todays.map(\.name)
            let list = names.dropLast().joined(separator: ", ") + " e " + names.last!
            return Holiday(title: "\(list) fazem aniversário! 🎂", subtitle: "Já mandou os parabéns?", costume: .party)
        }
        let b = todays[0]
        var title = "\(b.name) faz aniversário! 🎂"
        if let y = b.year, let now = c.year, now > y { title = "\(b.name) faz \(now - y) anos! 🎂" }
        let sub = b.relation.isEmpty ? "Já mandou os parabéns?" : "Já mandou os parabéns pra \(b.relation)?"
        return Holiday(title: title, subtitle: sub, costume: .party)
    }

    // MARK: Holidays

    private static func holiday(on date: Date) -> Holiday? {
        let cal = Calendar(identifier: .gregorian)
        let c = cal.dateComponents([.year, .month, .day, .weekday], from: date)
        guard let y = c.year, let m = c.month, let d = c.day, let wd = c.weekday else { return nil }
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

        switch (m, d) {
        case (1, 1): return Holiday(title: "Feliz Ano Novo! 🎆", subtitle: "Bora codar muito em \(y)", costume: .party)
        case (1, 6): return Holiday(title: "Dia de Reis 👑", subtitle: "Hora de desmontar a árvore", costume: .crown)
        case (3, 8): return Holiday(title: "Dia da Mulher 💐", subtitle: "Salve todas as mulheres!")
        case (3, 14): return Holiday(title: "Aniversário do Claude 🎂", subtitle: "\(y - 2023) anos! E é Dia do π: 3,14159…", costume: .party)
        case (4, 1): return Holiday(title: "Dia da Mentira 🤥", subtitle: "Hoje o código compilou de primeira")
        case (4, 21): return Holiday(title: "Tiradentes 🇧🇷", subtitle: "Feriado! Bora descansar")
        case (4, 22): return Holiday(title: "Dia da Terra 🌎", subtitle: "Cuide bem do planeta")
        case (5, 1): return Holiday(title: "Dia do Trabalhador 🛠️", subtitle: "Hoje o Claude trabalha por você")
        case (5, 4): return Holiday(title: "May the 4th 🌌", subtitle: "Que a Força esteja com você")
        case (5, 24): return Holiday(title: "Dia do Café ☕", subtitle: "Combustível oficial do código")
        case (5, 25): return Holiday(title: "Dia do Orgulho Nerd 🤓", subtitle: "Não esqueça a toalha")
        case (6, 12): return Holiday(title: "Dia dos Namorados 💘", subtitle: "Eu e você, pair programming")
        case (6, 13): return Holiday(title: "Santo Antônio 💒", subtitle: "Dia do santo casamenteiro", costume: .straw)
        case (6, 24): return Holiday(title: "Arraiá do Claude! 🌽", subtitle: "Olha a cobra! É mentira!", costume: .straw)
        case (6, 29): return Holiday(title: "São Pedro 🔥", subtitle: "Último arraiá de junho", costume: .straw)
        case (7, 13): return Holiday(title: "Dia do Rock 🎸", subtitle: "Rock 'n' roll e commits")
        case (7, 20): return Holiday(title: "Dia do Amigo 🤝", subtitle: "Valeu pela parceria!")
        case (7, 26): return Holiday(title: "Dia dos Avós 👵👴", subtitle: "Liga pra eles hoje")
        case (8, 22): return Holiday(title: "Dia do Folclore 🧚", subtitle: "Cuidado com o Saci nos bugs")
        case (8, 29): return Holiday(title: "Dia do Gamer 🎮", subtitle: "GG, bem jogado")
        case (9, 7): return Holiday(title: "Independência 🇧🇷", subtitle: "Independência ou bug!")
        case (9, 22): return Holiday(title: "Chegou a primavera 🌸", subtitle: "Estação das flores")
        case (10, 12): return Holiday(title: "Dia das Crianças 🪁", subtitle: "Hoje o Claudinho é que manda")
        case (10, 15): return Holiday(title: "Dia do Professor 📚", subtitle: "Obrigado, mestres!")
        case (10, 31): return Holiday(title: "Halloween 🎃", subtitle: "E Dia do Saci! Bugs assustadores à solta", costume: .witch)
        case (11, 15): return Holiday(title: "Proclamação da República 🇧🇷", subtitle: "Feriado nacional")
        case (11, 20): return Holiday(title: "Dia da Consciência Negra ✊🏾", subtitle: "Respeito e memória")
        case (12, 24): return Holiday(title: "Véspera de Natal 🎄", subtitle: "Hoje tem ceia!", costume: .santa)
        case (12, 25): return Holiday(title: "Feliz Natal! 🎄", subtitle: "Ho ho ho, zero bugs", costume: .santa)
        case (12, 31): return Holiday(title: "Último dia do ano 🥂", subtitle: "Último deploy de \(y)", costume: .party)
        default: break
        }
        if dayOfYear == 256 { return Holiday(title: "Dia do Programador 💻", subtitle: "Dia 256 do ano, salve!") }
        if relEaster(-48) || relEaster(-47) { return Holiday(title: "É Carnaval! 🎭", subtitle: "Bloco do Claude na rua", costume: .mask) }
        if relEaster(0) { return Holiday(title: "Feliz Páscoa! 🐰", subtitle: "Caça aos ovos (e aos bugs)", costume: .bunny) }
        if relEaster(60) { return Holiday(title: "Corpus Christi ⛪", subtitle: "Feriadão à vista?") }
        if isNth(2, 1, of: 5) { return Holiday(title: "Dia das Mães 💐", subtitle: "Já ligou pra sua mãe?") }
        if isNth(2, 1, of: 8) { return Holiday(title: "Dia dos Pais 👔", subtitle: "Já ligou pro seu pai?") }
        if isNth(-1, 6, of: 7) { return Holiday(title: "Dia do Sysadmin 🖥️", subtitle: "Já tentou desligar e ligar de novo?") }
        if isBlackFriday() { return Holiday(title: "Black Friday 🛍️", subtitle: "Tokens em promoção? Quem dera") }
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
