import Foundation

/// Usage stats, worked out from the Claude Code transcripts in ~/.claude/projects (so they
/// include everything since you started using Claude Code, not just since this app was installed).
/// Read incrementally in the background: only bytes added since the last pass.
struct UsageStats {
    var prompts = 0
    var commands = 0            // Bash tool calls
    var failures = 0            // tool results marked as errors
    var days: Set<String> = []  // "yyyy-MM-dd" (local) with at least one prompt
    var promptsByDay: [String: Int] = [:]
    var earlyBird = false       // a prompt between 5:00 and 6:59
    var nightOwl = false        // a prompt between 0:00 and 3:59
    var weekend = false         // a prompt on a Saturday or Sunday
    var lastPrompt: Date?
    var workByDay: [String: Double] = [:]          // seconds Claude spent on your prompts, per day
    var promptsByHour = [Int](repeating: 0, count: 24)
    var promptsByDayProject: [String: [String: Int]] = [:]   // day -> project folder -> prompts

    var workToday: Double { workByDay[Self.dayKey(Date())] ?? 0 }

    /// The 7 days of a week (Monday first); `weeksAgo` 0 = this week.
    static func weekDays(weeksAgo: Int) -> [String] {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2
        let start = cal.dateInterval(of: .weekOfYear, for: Date())!.start
        let ws = cal.date(byAdding: .day, value: -7 * weeksAgo, to: start)!
        return (0..<7).map { dayKey(cal.date(byAdding: .day, value: $0, to: ws)!) }
    }

    static func dayKey(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    var promptsToday: Int { promptsByDay[Self.dayKey(Date())] ?? 0 }

    /// Days in a row with prompts, ending today (or yesterday, if you haven't used it yet today).
    var streak: Int {
        let cal = Calendar.current
        var d = Date()
        if !days.contains(Self.dayKey(d)) { d = cal.date(byAdding: .day, value: -1, to: d)! }
        var n = 0
        while days.contains(Self.dayKey(d)) {
            n += 1
            d = cal.date(byAdding: .day, value: -1, to: d)!
        }
        return n
    }

    var longestStreak: Int {
        let cal = Calendar.current
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
        let sorted = days.compactMap { f.date(from: $0) }.sorted()
        var best = 0, cur = 0
        var prev: Date?
        for d in sorted {
            if let p = prev, cal.dateComponents([.day], from: p, to: d).day == 1 { cur += 1 } else { cur = 1 }
            best = max(best, cur)
            prev = d
        }
        return best
    }
}

final class StatsStore {
    static let shared = StatsStore()
    private(set) var stats = UsageStats()
    private(set) var loaded = false
    var onUpdate: ((UsageStats) -> Void)?

    private let queue = DispatchQueue(label: "touchbarclaude.stats", qos: .utility)
    private var offsets: [String: UInt64] = [:]
    private var tails: [String: Data] = [:]
    private var working = UsageStats()
    /// Per transcript: the prompt being worked on (its start) and the last activity seen after it.
    private var turns: [String: (start: Date, last: Date)] = [:]
    private let iso: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
    private let isoNoFrac = ISO8601DateFormatter()
    private var timer: Timer?

    func start() {
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in self?.refresh() }
    }

    func refresh() {
        queue.async { [weak self] in
            guard let self else { return }
            self.scan()
            var snap = self.working
            for t in self.turns.values { Self.addTurn(t, to: &snap) }   // prompts still being worked on
            DispatchQueue.main.async {
                self.stats = snap
                self.loaded = true
                self.onUpdate?(snap)
            }
        }
    }

    private func scan() {
        let root = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude/projects")
        guard let en = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.fileSizeKey]) else { return }
        for case let url as URL in en where url.pathExtension == "jsonl" {
            let path = url.path
            guard let fh = FileHandle(forReadingAtPath: path) else { continue }
            defer { try? fh.close() }
            let size = (try? fh.seekToEnd()) ?? 0
            var off = offsets[path] ?? 0
            if size < off { off = 0; tails[path] = Data() }      // rewritten: start over (may double count, rare)
            guard size > off else { continue }
            try? fh.seek(toOffset: off)
            let chunk = (tails[path] ?? Data()) + fh.readDataToEndOfFile()
            offsets[path] = size
            var lines = chunk.split(separator: UInt8(ascii: "\n"), omittingEmptySubsequences: false)
            tails[path] = Data(lines.removeLast())
            for line in lines where !line.isEmpty { apply(Data(line), path: path) }
        }
    }

    private func date(_ s: String?) -> Date? {
        guard let s else { return nil }
        return iso.date(from: s) ?? isoNoFrac.date(from: s)
    }

    /// Time from a prompt to the last thing Claude did for it (capped, in case a session was left open).
    private static func addTurn(_ t: (start: Date, last: Date), to s: inout UsageStats) {
        let secs = min(3 * 3600, max(0, t.last.timeIntervalSince(t.start)))
        s.workByDay[UsageStats.dayKey(t.start), default: 0] += secs
    }

    private func apply(_ line: Data, path: String) {
        // Cheap filter before parsing JSON.
        guard line.count < 4_000_000,
              let obj = try? JSONSerialization.jsonObject(with: line) as? [String: Any] else { return }
        if (obj["isSidechain"] as? Bool) == true || (obj["isMeta"] as? Bool) == true { return }
        let type = obj["type"] as? String
        guard let msg = obj["message"] as? [String: Any] else { return }
        let when = date(obj["timestamp"] as? String)
        if let w = when, let t = turns[path], w > t.last { turns[path] = (t.start, w) }
        if type == "user" {
            var isPrompt = false
            if let s = msg["content"] as? String {
                isPrompt = !s.hasPrefix("<")                       // skip slash-command / caveat wrappers
            } else if let arr = msg["content"] as? [[String: Any]] {
                for item in arr {
                    switch item["type"] as? String {
                    case "text": if let t = item["text"] as? String, !t.hasPrefix("<") { isPrompt = true }
                    case "tool_result": if (item["is_error"] as? Bool) == true { working.failures += 1 }
                    default: break
                    }
                }
            }
            if isPrompt, let d = date(obj["timestamp"] as? String) {
                working.prompts += 1
                let key = UsageStats.dayKey(d)
                working.days.insert(key)
                working.promptsByDay[key, default: 0] += 1
                if let t = turns[path] { Self.addTurn(t, to: &working) }
                turns[path] = (d, d)
                if working.lastPrompt == nil || d > working.lastPrompt! { working.lastPrompt = d }
                if let cwd = obj["cwd"] as? String, !cwd.isEmpty {
                    working.promptsByDayProject[key, default: [:]][(cwd as NSString).lastPathComponent, default: 0] += 1
                }
                let c = Calendar.current.dateComponents([.hour, .weekday], from: d)
                if let h = c.hour {
                    working.promptsByHour[h] += 1
                    if h >= 5 && h < 7 { working.earlyBird = true }
                    if h < 4 { working.nightOwl = true }
                }
                if c.weekday == 1 || c.weekday == 7 { working.weekend = true }
            }
        } else if type == "assistant", let arr = msg["content"] as? [[String: Any]] {
            for item in arr where item["type"] as? String == "tool_use" && item["name"] as? String == "Bash" {
                working.commands += 1
            }
        }
    }
}

// MARK: - Achievements

struct Achievement: Identifiable {
    let id: String
    let emoji: String
    let title: String
    let detail: String
    let check: (UsageStats, AchievementExtras) -> Bool
}

/// Things the stats can't see, kept by the app itself.
struct AchievementExtras {
    var multitask = false        // 3 sessions working at the same time
    var dancesSeen: Set<Int> = []
    var birthdayCoding = false   // used Claude Code on your own birthday
    var musicPlayed = false      // danced along to a song
    var surprises = 0            // random moments seen
    var outfitPieces = 0         // pieces worn right now
    var weatherSet = false       // a city for the weather
    var birthdays = 0            // people in the birthdays file

    static func load() -> AchievementExtras {
        let d = UserDefaults.standard
        var e = AchievementExtras()
        e.multitask = d.bool(forKey: "ach.multitask")
        e.dancesSeen = Set((d.array(forKey: "ach.dances") as? [Int]) ?? [])
        e.birthdayCoding = d.bool(forKey: "ach.birthday")
        e.musicPlayed = d.bool(forKey: "ach.music")
        e.surprises = d.integer(forKey: "ach.surprises")
        e.outfitPieces = Outfit.all.count
        e.weatherSet = !WeatherStore.city.trimmingCharacters(in: .whitespaces).isEmpty
        e.birthdays = BirthdayBook.load().count
        return e
    }
}

enum Achievements {
    static var all: [Achievement] { [
        Achievement(id: "first", emoji: "👋", title: L("Olá, Claude", "Hello, Claude"), detail: L("Mandou o primeiro prompt", "Sent your first prompt")) { s, _ in s.prompts >= 1 },
        Achievement(id: "p100", emoji: "💬", title: L("Papo bom", "Good chat"), detail: L("100 prompts", "100 prompts")) { s, _ in s.prompts >= 100 },
        Achievement(id: "p1000", emoji: "🗣️", title: L("Tagarela", "Chatterbox"), detail: L("1.000 prompts", "1,000 prompts")) { s, _ in s.prompts >= 1000 },
        Achievement(id: "c100", emoji: "⌨️", title: L("Mão na massa", "Hands-on"), detail: L("100 comandos rodados", "100 commands run")) { s, _ in s.commands >= 100 },
        Achievement(id: "c1000", emoji: "🚀", title: L("Máquina de comandos", "Command machine"), detail: L("1.000 comandos rodados", "1,000 commands run")) { s, _ in s.commands >= 1000 },
        Achievement(id: "f10", emoji: "🐛", title: L("Errar é humano", "To err is human"), detail: L("10 comandos que deram erro", "10 commands that failed")) { s, _ in s.failures >= 10 },
        Achievement(id: "s3", emoji: "🔥", title: L("Esquentando", "Warming up"), detail: L("3 dias seguidos", "3 days in a row")) { s, _ in s.longestStreak >= 3 },
        Achievement(id: "s7", emoji: "🔥", title: L("Semana on fire", "Week on fire"), detail: L("7 dias seguidos", "7 days in a row")) { s, _ in s.longestStreak >= 7 },
        Achievement(id: "s30", emoji: "🌋", title: L("Vulcão", "Volcano"), detail: L("30 dias seguidos", "30 days in a row")) { s, _ in s.longestStreak >= 30 },
        Achievement(id: "d50", emoji: "📅", title: L("Veterano", "Veteran"), detail: L("50 dias usando o Claude", "50 days using Claude")) { s, _ in s.days.count >= 50 },
        Achievement(id: "early", emoji: "🌅", title: L("Madrugador", "Early bird"), detail: L("Um prompt entre 5h e 7h", "A prompt between 5 and 7am")) { s, _ in s.earlyBird },
        Achievement(id: "owl", emoji: "🦉", title: L("Coruja", "Night owl"), detail: L("Um prompt entre meia-noite e 4h", "A prompt between midnight and 4am")) { s, _ in s.nightOwl },
        Achievement(id: "weekend", emoji: "🏖️", title: L("Nem no fim de semana", "Not even on weekends"), detail: L("Usou num sábado ou domingo", "Used it on a Saturday or Sunday")) { s, _ in s.weekend },
        Achievement(id: "multi", emoji: "🧠", title: L("Multitarefa", "Multitasker"), detail: L("3 sessões trabalhando ao mesmo tempo", "3 sessions working at the same time")) { _, e in e.multitask },
        Achievement(id: "dancer", emoji: "🕺", title: L("Pé de valsa", "Dancing queen"), detail: L("Viu as 5 danças", "Saw all 5 dances")) { _, e in e.dancesSeen.count >= danceStyles },
        Achievement(id: "bday", emoji: "🥳", title: L("Codando no aniversário", "Birthday coder"), detail: L("Usou o Claude no seu aniversário", "Used Claude on your birthday")) { _, e in e.birthdayCoding },

        // Volume
        Achievement(id: "p500", emoji: "📣", title: L("Conversador", "Conversationalist"), detail: L("500 prompts", "500 prompts")) { s, _ in s.prompts >= 500 },
        Achievement(id: "p5000", emoji: "🏛️", title: L("Lenda do papo", "Chat legend"), detail: L("5.000 prompts", "5,000 prompts")) { s, _ in s.prompts >= 5000 },
        Achievement(id: "c5000", emoji: "🤖", title: L("Terminal humano", "Human terminal"), detail: L("5.000 comandos rodados", "5,000 commands run")) { s, _ in s.commands >= 5000 },
        Achievement(id: "f100", emoji: "🪲", title: L("Caçador de bugs", "Bug hunter"), detail: L("100 comandos que deram erro (e seguiu em frente)", "100 commands that failed (and you kept going)")) { s, _ in s.failures >= 100 },
        // Days
        Achievement(id: "s14", emoji: "📆", title: L("Duas semanas firme", "Two solid weeks"), detail: L("14 dias seguidos", "14 days in a row")) { s, _ in s.longestStreak >= 14 },
        Achievement(id: "s100", emoji: "💯", title: L("Centenário", "Centurion"), detail: L("100 dias seguidos", "100 days in a row")) { s, _ in s.longestStreak >= 100 },
        Achievement(id: "d100", emoji: "🗓️", title: L("Cem dias", "A hundred days"), detail: L("100 dias usando o Claude", "100 days using Claude")) { s, _ in s.days.count >= 100 },
        Achievement(id: "d365", emoji: "🎂", title: L("Um ano juntos", "A year together"), detail: L("365 dias usando o Claude", "365 days using Claude")) { s, _ in s.days.count >= 365 },
        // Intensity
        Achievement(id: "busy50", emoji: "⚡", title: L("Dia cheio", "Busy day"), detail: L("50 prompts num dia só", "50 prompts in a single day")) { s, _ in (s.promptsByDay.values.max() ?? 0) >= 50 },
        Achievement(id: "busy100", emoji: "🏃", title: L("Maratona", "Marathon"), detail: L("100 prompts num dia só", "100 prompts in a single day")) { s, _ in (s.promptsByDay.values.max() ?? 0) >= 100 },
        Achievement(id: "work8", emoji: "💼", title: L("Expediente completo", "Full shift"), detail: L("O Claude trabalhou 8 horas num dia", "Claude worked 8 hours in one day")) { s, _ in (s.workByDay.values.max() ?? 0) >= 8 * 3600 },
        Achievement(id: "work100", emoji: "⏳", title: L("Cem horas", "A hundred hours"), detail: L("O Claude trabalhou 100 horas pra você", "Claude worked 100 hours for you")) { s, _ in s.workByDay.values.reduce(0, +) >= 100 * 3600 },
        Achievement(id: "hours12", emoji: "🕰️", title: L("Qualquer hora", "Any time"), detail: L("Usou em 12 horários diferentes do dia", "Used it at 12 different hours of the day")) { s, _ in s.promptsByHour.filter { $0 > 0 }.count >= 12 },
        Achievement(id: "projects5", emoji: "🧭", title: L("Explorador", "Explorer"), detail: L("Usou em 5 projetos diferentes", "Used it in 5 different projects")) { s, _ in
            Set(s.promptsByDayProject.values.flatMap { $0.keys }.filter { !$0.hasPrefix("scratch-") }).count >= 5 },
        Achievement(id: "festive", emoji: "🎉", title: L("Festeiro", "Party animal"), detail: L("Usou o Claude numa data especial", "Used Claude on a special day")) { s, _ in
            let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
            return s.days.contains { f.date(from: $0).map { Holiday.on($0.addingTimeInterval(12 * 3600)) != nil } ?? false } },
        // Levels
        Achievement(id: "lvl10", emoji: "⭐", title: L("Nível 10", "Level 10"), detail: L("Chegou ao nível 10", "Reached level 10")) { s, _ in Progression.level(Progression.xp(s)) >= 10 },
        Achievement(id: "lvl20", emoji: "🌟", title: L("Nível 20", "Level 20"), detail: L("Chegou ao nível 20", "Reached level 20")) { s, _ in Progression.level(Progression.xp(s)) >= 20 },
        // The Claudinho
        Achievement(id: "style", emoji: "👔", title: L("Estiloso", "Stylish"), detail: L("Vestiu uma peça em cada lugar ao mesmo tempo", "Wore one piece in every spot at once")) { _, e in e.outfitPieces >= 3 },
        Achievement(id: "dj", emoji: "🎧", title: L("DJ", "DJ"), detail: L("Fez o Claudinho dançar no ritmo de uma música", "Made Claudinho dance to a song")) { _, e in e.musicPlayed },
        Achievement(id: "surprise10", emoji: "🎁", title: L("Cheio de surpresas", "Full of surprises"), detail: L("Viu 10 surpresas do Claudinho", "Saw 10 of Claudinho's surprises")) { _, e in e.surprises >= 10 },
        Achievement(id: "weather", emoji: "🌦️", title: L("Meteorologista", "Weather watcher"), detail: L("Configurou o clima da sua cidade", "Set up the weather for your city")) { _, e in e.weatherSet },
        Achievement(id: "family", emoji: "👨‍👩‍👧", title: L("Família reunida", "Family reunion"), detail: L("Cadastrou 5 aniversários", "Added 5 birthdays")) { _, e in e.birthdays >= 5 },
    ] }

    /// When each one was unlocked (epoch seconds).
    static var unlocked: [String: Double] {
        get { (UserDefaults.standard.dictionary(forKey: "ach.unlocked") as? [String: Double]) ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: "ach.unlocked") }
    }

    /// Unlocks whatever is now earned and returns the new ones. The very first check
    /// (history from before the app tracked achievements) unlocks quietly.
    static func evaluate(_ s: UsageStats) -> [Achievement] {
        let e = AchievementExtras.load()
        var u = unlocked
        let first = !UserDefaults.standard.bool(forKey: "ach.initialized")
        var fresh: [Achievement] = []
        for a in all where u[a.id] == nil && a.check(s, e) {
            u[a.id] = Date().timeIntervalSince1970
            fresh.append(a)
        }
        unlocked = u
        if first { UserDefaults.standard.set(true, forKey: "ach.initialized"); return [] }
        return fresh
    }
}
