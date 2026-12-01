import Cocoa
import SwiftUI

// MARK: - The app window (Início · Aniversários · Conquistas · Ajustes), in Claude's look

private enum Palette {
    static func dyn(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil) { a in
            let v = a.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
                           blue: CGFloat(v & 0xFF) / 255, alpha: 1)
        })
    }
    static let bg = dyn(0xF5F4EE, 0x262624)
    static let sidebar = dyn(0xEDEBE3, 0x1F1E1D)
    static let card = dyn(0xFFFFFF, 0x30302E)
    static let border = dyn(0xE3E0D6, 0x3D3D3A)
    static let text = dyn(0x1F1E1D, 0xF5F4EE)
    static let muted = dyn(0x6F6E69, 0xA8A69E)
    static let clay = Color(nsColor: NSColor(srgbRed: 0.851, green: 0.467, blue: 0.341, alpha: 1))
    static let claySoft = dyn(0xF6E3DA, 0x4A3329)
    static let gold = Color(nsColor: NSColor(srgbRed: 0.95, green: 0.76, blue: 0.31, alpha: 1))
}

private extension Font {
    static func serif(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font { .system(size: size, weight: weight, design: .serif) }
}

/// Live data for the window, refreshed every second and when the stats change.
final class AppState: ObservableObject {
    let model: StatusModel
    @Published var stats = StatsStore.shared.stats
    @Published var statusTitle = ""
    @Published var statusSubtitle = ""
    @Published var unlocked = Achievements.unlocked
    @Published var birthdays = BirthdayBook.load()
    private var timer: Timer?

    init(model: StatusModel) {
        self.model = model
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.refresh() }
        NotificationCenter.default.addObserver(forName: .statsChanged, object: nil, queue: .main) { [weak self] _ in self?.refresh() }
    }

    func refresh() {
        stats = StatsStore.shared.stats
        let s = model.scene()
        statusTitle = s.title.trimmingCharacters(in: CharacterSet(charactersIn: "."))
        statusSubtitle = s.subtitle
        unlocked = Achievements.unlocked
    }

    func reloadBirthdays() { birthdays = BirthdayBook.load() }
}

// MARK: Birthdays file (same format the bar reads)

struct BirthdayEntry: Identifiable, Hashable {
    var id = UUID()
    var day: Int
    var month: Int
    var year: Int?
    var name: String
    var relation: String

    var isMe: Bool { name.lowercased() == "eu" }

    var line: String {
        let date = String(format: "%02d/%02d", day, month) + (year.map { "/\($0)" } ?? "")
        return relation.isEmpty ? "\(date) \(name)" : "\(date) \(name), \(relation)"
    }

    /// Days until the next one (0 = today).
    var daysUntil: Int {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let y = cal.component(.year, from: today)
        for yy in [y, y + 1] {
            if let d = cal.date(from: DateComponents(year: yy, month: month, day: day)), d >= today {
                return cal.dateComponents([.day], from: today, to: d).day ?? 0
            }
        }
        return 0
    }
}

enum BirthdayBook {
    static let header = """
    # Aniversários do Claudinho
    # Um por linha:  DD/MM Nome, parentesco
    # O parentesco é opcional. Com o ano (DD/MM/AAAA), ele mostra a idade.
    # Use "eu" como nome para o seu aniversário.
    # Exemplo:  15/08/1990 Carlos, primo

    """

    static func load() -> [BirthdayEntry] {
        guard let text = try? String(contentsOf: Holiday.birthdaysFile, encoding: .utf8) else { return [] }
        var out: [BirthdayEntry] = []
        for raw in text.components(separatedBy: .newlines) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard !line.hasPrefix("#"), line.range(of: #"^\d{1,2}/\d{1,2}(/\d{4})?\s+\S"#, options: .regularExpression) != nil else { continue }
            let parts = line.split(separator: " ", maxSplits: 1).map(String.init)
            let d = parts[0].split(separator: "/").compactMap { Int($0) }
            guard d.count >= 2, parts.count == 2 else { continue }
            let who = parts[1].split(separator: ",", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            out.append(BirthdayEntry(day: d[0], month: d[1], year: d.count > 2 ? d[2] : nil, name: who[0], relation: who.count > 1 ? who[1] : ""))
        }
        return out.sorted { ($0.month, $0.day) < ($1.month, $1.day) }
    }

    static func save(_ entries: [BirthdayEntry]) {
        let body = entries.sorted { ($0.month, $0.day) < ($1.month, $1.day) }.map(\.line).joined(separator: "\n")
        try? (header + body + "\n").write(to: Holiday.birthdaysFile, atomically: true, encoding: .utf8)
    }
}

let monthNames = ["janeiro", "fevereiro", "março", "abril", "maio", "junho", "julho", "agosto", "setembro", "outubro", "novembro", "dezembro"]

// MARK: Views

enum Section: String, CaseIterable, Identifiable {
    case home = "Início", animations = "Animações", wardrobe = "Guarda-roupa", birthdays = "Aniversários", achievements = "Conquistas", settings = "Ajustes"
    var id: String { rawValue }
    var icon: String {
        switch self {
        case .home: return "house"
        case .animations: return "sparkles"
        case .wardrobe: return "tshirt"
        case .birthdays: return "gift"
        case .achievements: return "trophy"
        case .settings: return "slider.horizontal.3"
        }
    }
}

struct MainView: View {
    @ObservedObject var state: AppState
    @State private var section: Section = .home
    let actions: WindowActions

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider().overlay(Palette.border)
            ScrollView {
                Group {
                    switch section {
                    case .home: HomeView(state: state, actions: actions)
                    case .animations: AnimationsView(actions: actions)
                    case .wardrobe: WardrobeView(state: state)
                    case .birthdays: BirthdaysView(state: state)
                    case .achievements: AchievementsView(state: state)
                    case .settings: SettingsView(actions: actions)
                    }
                }
                .padding(.horizontal, 32)
                .padding(.top, 40)
                .padding(.bottom, 28)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(Palette.bg)
        }
        .foregroundStyle(Palette.text)
        .frame(minWidth: 780, minHeight: 560)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 4) {
            MascotPreview(model: state.model)
                .frame(width: 176, height: 46)
                .padding(.top, 44)
                .padding(.bottom, 10)
            Text("Claudinho")
                .font(.serif(17, .semibold))
                .padding(.horizontal, 10)
            Text(state.statusTitle)
                .font(.system(size: 11))
                .foregroundStyle(Palette.muted)
                .lineLimit(1)
                .padding(.horizontal, 10)
                .padding(.bottom, 18)
            ForEach(Section.allCases) { s in
                Button { section = s } label: {
                    HStack(spacing: 10) {
                        Image(systemName: s.icon).frame(width: 18)
                        Text(s.rawValue)
                        Spacer()
                    }
                    .font(.system(size: 13, weight: section == s ? .semibold : .regular))
                    .padding(.vertical, 7)
                    .padding(.horizontal, 10)
                    .background(RoundedRectangle(cornerRadius: 8).fill(section == s ? Palette.claySoft : .clear))
                    .foregroundStyle(section == s ? Palette.clay : Palette.text)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
        .padding(.horizontal, 12)
        .frame(width: 200)
        .background(Palette.sidebar)
    }
}

/// The mascot exactly as it moves on the Touch Bar (walking, hammering, dozing…), right on the
/// sidebar (its white details turn grey in light mode so they still show).
struct MascotPreview: NSViewRepresentable {
    let model: StatusModel
    func makeNSView(context: Context) -> PreviewView { PreviewView(model: model) }
    func updateNSView(_ v: PreviewView, context: Context) {}

    final class PreviewView: NSView {
        let model: StatusModel
        private var timer: Timer?
        init(model: StatusModel) {
            self.model = model
            super.init(frame: .zero)
            timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30, repeats: true) { [weak self] _ in self?.needsDisplay = true }
        }
        required init?(coder: NSCoder) { fatalError() }
        override var isFlipped: Bool { true }
        override func draw(_ dirtyRect: NSRect) {
            guard let c = NSGraphicsContext.current?.cgContext else { return }
            Renderer.onLight = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .aqua
            defer { Renderer.onLight = false }
            // Draw at the Touch Bar's own size (30 pt tall), scaled up.
            let scale = bounds.height / 30
            let w = bounds.width / scale
            let content: CGFloat = 8 + (22 + 107 + 70) * (30 / 110)   // mascot plus its walk
            c.saveGState()
            c.scaleBy(x: scale, y: scale)
            c.translateBy(x: max(0, (w - content) / 2), y: 0)
            Renderer.draw(c, bounds: NSRect(x: 0, y: 0, width: w, height: 30), scene: model.scene(), compact: false, text: false)
            c.restoreGState()
        }
        deinit { timer?.invalidate() }
    }
}

struct Card<Content: View>: View {
    var padding: CGFloat = 18
    var fill = false            // stretch to the row's height (rows use .fixedSize(vertical))
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, maxHeight: fill ? .infinity : nil, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 14).fill(Palette.card))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Palette.border, lineWidth: 1))
    }
}

struct PageTitle: View {
    let title: String
    let subtitle: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.serif(30, .medium))
            Text(subtitle).font(.system(size: 13)).foregroundStyle(Palette.muted)
        }
        .padding(.bottom, 22)
    }
}

struct HomeView: View {
    @ObservedObject var state: AppState
    let actions: WindowActions
    @State private var copied = false

    private var greeting: String {
        let h = Calendar.current.component(.hour, from: Date())
        return h < 12 ? "Bom dia" : h < 18 ? "Boa tarde" : "Boa noite"
    }
    private var today: String {
        let f = DateFormatter(); f.locale = Locale(identifier: "pt_BR"); f.dateFormat = "EEEE, d 'de' MMMM"
        return f.string(from: Date())
    }

    var body: some View {
        let s = state.stats
        let xp = Progression.xp(s), level = Progression.level(xp)
        let pet = PetState.from(s)
        let pt = Locale(identifier: "pt_BR")
        let weekWork = UsageStats.weekDays(weeksAgo: 0).map { s.workByDay[$0] ?? 0 }.reduce(0, +)
        VStack(alignment: .leading, spacing: 0) {
            // 1. Header
            HStack(alignment: .top) {
                PageTitle(title: "\(greeting)!", subtitle: today.prefix(1).uppercased() + today.dropFirst())
                Spacer()
                VStack(alignment: .trailing, spacing: 6) {
                    HStack(spacing: 10) {
                        Text("Nível \(level) · \(Progression.title(level))").font(.serif(17, .medium))
                        Menu {
                            Button("Copiar imagem") { Share.copy(Share.card(state)); copied = true }
                            Button("Salvar imagem…") { Share.save(Share.card(state)) }
                        } label: { Image(systemName: copied ? "checkmark" : "square.and.arrow.up") }
                        .menuStyle(.borderlessButton).fixedSize()
                        .help("Compartilhar seu progresso")
                    }
                    Bar(value: Progression.progress(xp)).frame(width: 200, height: 6)
                    Text("\(xp.formatted(.number.locale(pt))) XP · faltam \((Progression.start(of: level + 1) - xp).formatted(.number.locale(pt))) pro nível \(level + 1)")
                        .font(.system(size: 11)).foregroundStyle(Palette.muted)
                }
                .padding(.top, 8)
            }

            VStack(alignment: .leading, spacing: 14) {
                // 2. Today's special day
                if let h = Holiday.today() {
                    Card {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("HOJE").font(.system(size: 10, weight: .semibold)).foregroundStyle(Palette.clay)
                                Text(h.title).font(.serif(20, .medium))
                                Text(h.subtitle).font(.system(size: 12)).foregroundStyle(Palette.muted)
                            }
                            Spacer()
                            Button("Dançar 🕺") { actions.dance() }.buttonStyle(ClayButton())
                        }
                    }
                }

                // 3. The Claudinho right now
                Card {
                    HStack(spacing: 20) {
                        MascotPreview(model: state.model).frame(width: 150, height: 52)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("AGORA NA TOUCH BAR").font(.system(size: 10, weight: .semibold)).foregroundStyle(Palette.muted)
                            Text(state.statusTitle).font(.system(size: 15, weight: .semibold))
                            Text(state.statusSubtitle).font(.system(size: 12)).foregroundStyle(Palette.muted).lineLimit(1)
                            if Settings.on(Settings.weather), WeatherStore.shared.status == .ok {
                                Text("\(WeatherStore.shared.summary) em \(WeatherStore.shared.place.split(separator: ",").first.map(String.init) ?? "")")
                                    .font(.system(size: 11)).foregroundStyle(Palette.muted).padding(.top, 2)
                            }
                        }
                        Spacer(minLength: 20)
                        Divider().frame(height: 52)
                        VStack(alignment: .leading, spacing: 7) {
                            Text(Settings.on(Settings.pet) ? pet.label : "De boa").font(.system(size: 12, weight: .semibold)).lineLimit(1)
                            HStack(spacing: 8) { Text("❤️").font(.system(size: 10)).frame(width: 16); Bar(value: pet.happiness / 100).frame(height: 6) }
                            HStack(spacing: 8) { Text("⚡").font(.system(size: 10)).frame(width: 16); Bar(value: pet.energy / 100, color: Palette.gold).frame(height: 6) }
                        }
                        .frame(width: 220)
                    }
                }

                // 4. Numbers
                SectionLabel("Números")
                HStack(alignment: .top, spacing: 14) {
                    Tile(icon: "flame.fill", value: "\(s.streak)", label: s.streak == 1 ? "dia seguido" : "dias seguidos",
                         detail: "recorde: \(s.longestStreak) \(s.longestStreak == 1 ? "dia" : "dias")")
                    Tile(icon: "text.bubble.fill", value: s.prompts.formatted(.number.locale(pt)), label: "prompts",
                         detail: "\(s.promptsToday) hoje")
                    Tile(icon: "terminal.fill", value: s.commands.formatted(.number.locale(pt)), label: "comandos rodados",
                         detail: "em \(s.days.count) \(s.days.count == 1 ? "dia" : "dias") de uso")
                    Tile(icon: "clock.fill", value: Self.hours(s.workToday), label: "o Claude trabalhou hoje",
                         detail: "\(Self.hours(weekWork)) na semana")
                }
                .fixedSize(horizontal: false, vertical: true)

                // 5. History
                SectionLabel("Histórico")
                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Seu uso nos últimos 12 meses").font(.system(size: 13, weight: .semibold))
                            Spacer()
                            Text("menos").font(.system(size: 10)).foregroundStyle(Palette.muted)
                            ForEach(0..<5) { i in RoundedRectangle(cornerRadius: 2).fill(Heatmap.color(i)).frame(width: 10, height: 10) }
                            Text("mais").font(.system(size: 10)).foregroundStyle(Palette.muted)
                        }
                        Heatmap(byDay: s.promptsByDay)
                    }
                }
                WeekCard(stats: s)

                // 6. Coming up
                SectionLabel("Em breve")
                HStack(alignment: .top, spacing: 14) {
                    Card(fill: true) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("PRÓXIMA DATA ESPECIAL").font(.system(size: 10, weight: .semibold)).foregroundStyle(Palette.muted)
                            if let n = Holiday.next() {
                                Text(n.holiday.title).font(.serif(17, .medium))
                                Text(Self.when(n.date)).font(.system(size: 12)).foregroundStyle(Palette.muted)
                            }
                        }
                    }
                    Card(fill: true) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("CONQUISTAS").font(.system(size: 10, weight: .semibold)).foregroundStyle(Palette.muted)
                            Text("\(state.unlocked.count) de \(Achievements.all.count) desbloqueadas").font(.serif(17, .medium))
                            Bar(value: Double(state.unlocked.count) / Double(max(1, Achievements.all.count))).frame(height: 6).padding(.top, 4)
                        }
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    static func hours(_ secs: Double) -> String {
        let m = Int(secs / 60)
        return m < 60 ? "\(m)min" : "\(m / 60)h\(String(format: "%02d", m % 60))"
    }

    static func when(_ d: Date) -> String {
        let cal = Calendar.current
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: cal.startOfDay(for: d)).day ?? 0
        let f = DateFormatter(); f.locale = Locale(identifier: "pt_BR"); f.dateFormat = "d 'de' MMMM"
        return days == 1 ? "Amanhã, \(f.string(from: d))" : "\(f.string(from: d)) · em \(days) dias"
    }
}

/// A rounded progress bar in Claude's colours.
struct Bar: View {
    let value: Double
    var color: Color = Palette.clay
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Palette.border)
                Capsule().fill(color).frame(width: max(0, min(1, value)) * g.size.width)
            }
        }
    }
}

/// One square per day for the last 52 weeks, like GitHub's contribution graph.
struct Heatmap: View {
    let byDay: [String: Int]
    static let weeks = 52

    static func color(_ level: Int) -> Color {
        switch level {
        case 0: return Palette.border
        case 1: return Palette.clay.opacity(0.3)
        case 2: return Palette.clay.opacity(0.55)
        case 3: return Palette.clay.opacity(0.8)
        default: return Palette.clay
        }
    }

    private func level(_ n: Int) -> Int { n == 0 ? 0 : n < 10 ? 1 : n < 25 ? 2 : n < 45 ? 3 : 4 }

    var body: some View {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2
        let thisWeek = cal.dateInterval(of: .weekOfYear, for: Date())!.start
        let first = cal.date(byAdding: .day, value: -7 * (Self.weeks - 1), to: thisWeek)!
        let today = Date()
        let f = DateFormatter(); f.locale = Locale(identifier: "pt_BR"); f.dateFormat = "d 'de' MMM"
        return GeometryReader { g in
            let cell = min(16, (g.size.width - CGFloat(Self.weeks - 1) * 3) / CGFloat(Self.weeks))
            HStack(alignment: .top, spacing: 3) {
                ForEach(0..<Self.weeks, id: \.self) { w in
                    VStack(spacing: 3) {
                        ForEach(0..<7, id: \.self) { d in
                            let date = cal.date(byAdding: .day, value: w * 7 + d, to: first)!
                            let n = byDay[UsageStats.dayKey(date)] ?? 0
                            RoundedRectangle(cornerRadius: 2.5)
                                .fill(date > today ? Color.clear : Self.color(level(n)))
                                .frame(width: cell, height: cell)
                                .help("\(f.string(from: date)): \(n) prompts")
                        }
                    }
                }
            }
        }
        .frame(height: 7 * 13.5 + 6 * 3)
    }
}

/// This week vs last week, the busiest day, your favourite hour and top projects.
struct WeekCard: View {
    let stats: UsageStats
    private let names = ["seg", "ter", "qua", "qui", "sex", "sáb", "dom"]

    var body: some View {
        let this = UsageStats.weekDays(weeksAgo: 0), last = UsageStats.weekDays(weeksAgo: 1)
        let counts = this.map { stats.promptsByDay[$0] ?? 0 }
        let total = counts.reduce(0, +), prev = last.map { stats.promptsByDay[$0] ?? 0 }.reduce(0, +)
        let maxC = max(1, counts.max() ?? 1)
        let best = counts.enumerated().max { $0.element < $1.element }
        let hour = stats.promptsByHour.enumerated().max { $0.element < $1.element }?.offset ?? 0
        var projects: [String: Int] = [:]
        for d in this { for (k, v) in stats.promptsByDayProject[d] ?? [:] { projects[k.hasPrefix("scratch-") ? "Sem pasta" : k, default: 0] += v } }
        let top = projects.sorted { $0.value > $1.value }.prefix(3)
        let diff = prev == 0 ? nil : Int((Double(total - prev) / Double(prev) * 100).rounded())
        let work = this.map { stats.workByDay[$0] ?? 0 }.reduce(0, +)

        return Card {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Sua semana").font(.serif(19, .medium))
                    Spacer()
                    if let diff {
                        Text(diff >= 0 ? "▲ \(diff)% vs semana passada" : "▼ \(-diff)% vs semana passada")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(diff >= 0 ? Color.green.opacity(0.8) : Palette.muted)
                    }
                }
                // Three equal columns: prompts per day, highlights, projects.
                HStack(alignment: .top, spacing: 28) {
                    VStack(alignment: .leading, spacing: 10) {
                        ColumnTitle("Por dia")
                        HStack(alignment: .bottom, spacing: 6) {
                            ForEach(0..<7, id: \.self) { i in
                                VStack(spacing: 4) {
                                    RoundedRectangle(cornerRadius: 3)
                                        .fill(counts[i] == 0 ? Palette.border : Palette.clay)
                                        .frame(height: max(4, 64 * CGFloat(counts[i]) / CGFloat(maxC)))
                                    Text(names[i]).font(.system(size: 10)).foregroundStyle(Palette.muted)
                                }
                                .frame(maxWidth: .infinity)
                            }
                        }
                        .frame(height: 84, alignment: .bottom)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(alignment: .leading, spacing: 10) {
                        ColumnTitle("Destaques")
                        Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 10) {
                            GridRow {
                                Fact(label: "Prompts", value: "\(total)")
                                Fact(label: "Claude trabalhou", value: HomeView.hours(work))
                            }
                            GridRow {
                                Fact(label: "Dia mais ativo", value: best.map { $0.element > 0 ? names[$0.offset] : "—" } ?? "—")
                                Fact(label: "Horário favorito", value: "\(hour)h")
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(alignment: .leading, spacing: 10) {
                        ColumnTitle("Projetos")
                        if top.isEmpty { Text("—").foregroundStyle(Palette.muted) }
                        ForEach(Array(top), id: \.key) { p in
                            HStack {
                                Text(p.key).font(.system(size: 12, weight: .medium)).lineLimit(1)
                                Spacer()
                                Text("\(p.value) prompts").font(.system(size: 11)).foregroundStyle(Palette.muted)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }
}

struct ColumnTitle: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text.uppercased()).font(.system(size: 10, weight: .semibold)).foregroundStyle(Palette.muted)
    }
}

struct Fact: View {
    let label: String
    let value: String
    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label).font(.system(size: 10)).foregroundStyle(Palette.muted)
            Text(value).font(.system(size: 14, weight: .semibold))
        }
    }
}

/// A shareable picture of your streak and level.
enum Share {
    @MainActor static func card(_ state: AppState) -> NSImage {
        let s = state.stats
        let xp = Progression.xp(s), level = Progression.level(xp)
        Renderer.onLight = true
        let mascot = NSImage(size: NSSize(width: 360, height: 220), flipped: true) { r in
            guard let c = NSGraphicsContext.current?.cgContext else { return false }
            // The dance finale: a jump with both arms up, confetti around.
            Renderer.drawCentered(c, bounds: r, scene: Scene(mood: .idle, t: 0, title: "", subtitle: "", dance: danceDuration - 0.5,
                                                             costume: Holiday.today()?.costume, accessories: Outfit.all))
            return true
        }
        let view = VStack(spacing: 14) {
            Image(nsImage: mascot).resizable().frame(width: 360, height: 220)
            Text("🔥 \(s.streak) \(s.streak == 1 ? "dia seguido" : "dias seguidos")").font(.serif(40, .medium))
            Text("Nível \(level) · \(Progression.title(level))").font(.serif(22))
            HStack(spacing: 28) {
                Fact(label: "prompts", value: "\(s.prompts)")
                Fact(label: "comandos", value: "\(s.commands)")
                Fact(label: "dias", value: "\(s.days.count)")
                Fact(label: "conquistas", value: "\(Achievements.unlocked.count)/\(Achievements.all.count)")
            }
            Text("Claudinho").font(.system(size: 12, weight: .medium)).foregroundStyle(Palette.clay).padding(.top, 6)
        }
        .padding(40)
        .frame(width: 640, height: 640)
        .background(Color(nsColor: NSColor(srgbRed: 0.96, green: 0.957, blue: 0.933, alpha: 1)))
        .foregroundStyle(Color(nsColor: NSColor(srgbRed: 0.12, green: 0.12, blue: 0.11, alpha: 1)))
        .environment(\.colorScheme, .light)
        let r = ImageRenderer(content: view)
        r.scale = 2
        let img = r.nsImage ?? NSImage()
        Renderer.onLight = false
        return img
    }

    static func copy(_ img: NSImage) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.writeObjects([img])
    }

    static func save(_ img: NSImage) {
        let p = NSSavePanel()
        p.nameFieldStringValue = "Claudinho.png"
        p.allowedContentTypes = [.png]
        guard p.runModal() == .OK, let url = p.url, let tiff = img.tiffRepresentation,
              let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else { return }
        try? png.write(to: url)
    }
}

/// One number in the "Números" row: icon, value, what it is, and a small detail underneath.
struct Tile: View {
    let icon: String
    let value: String
    let label: String
    let detail: String
    var body: some View {
        Card(padding: 16, fill: true) {
            VStack(alignment: .leading, spacing: 3) {
                Image(systemName: icon).font(.system(size: 13)).foregroundStyle(Palette.clay).padding(.bottom, 6)
                Text(value).font(.serif(26, .medium))
                Text(label).font(.system(size: 12)).foregroundStyle(Palette.text)
                Spacer(minLength: 4)
                Text(detail).font(.system(size: 11)).foregroundStyle(Palette.muted)
            }
        }
    }
}

/// A small heading between groups of cards.
struct SectionLabel: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 11, weight: .semibold))
            .tracking(0.8)
            .foregroundStyle(Palette.muted)
            .padding(.top, 10)
    }
}

struct ClayButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 14).padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 8).fill(Palette.clay.opacity(configuration.isPressed ? 0.75 : 1)))
    }
}

struct BirthdaysView: View {
    @ObservedObject var state: AppState
    @State private var name = ""
    @State private var relation = ""
    @State private var day = 1
    @State private var month = 1
    @State private var year = ""
    @State private var isMe = false
    @State private var editing: BirthdayEntry?        // the one being edited, if any

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            PageTitle(title: "Aniversários", subtitle: "No dia, o Claudinho põe chapéu de festa e dança pra lembrar você.")

            Card {
                VStack(alignment: .leading, spacing: 12) {
                    Text(editing == nil ? "Adicionar" : "Editar aniversário").font(.serif(17, .medium))
                    HStack(spacing: 10) {
                        TextField("Nome", text: $name).disabled(isMe)
                        TextField("Parentesco (opcional)", text: $relation).disabled(isMe)
                    }
                    .textFieldStyle(.roundedBorder)
                    HStack(spacing: 10) {
                        Picker("", selection: $day) { ForEach(1...31, id: \.self) { Text("\($0)").tag($0) } }
                            .labelsHidden().frame(width: 70)
                        Picker("", selection: $month) { ForEach(1...12, id: \.self) { Text(monthNames[$0 - 1]).tag($0) } }
                            .labelsHidden().frame(width: 130)
                        TextField("Ano (opcional)", text: $year).textFieldStyle(.roundedBorder).frame(width: 120)
                        Toggle("É o meu", isOn: $isMe).toggleStyle(.checkbox)
                        Spacer()
                        if editing != nil {
                            Button("Cancelar") { clear() }.buttonStyle(.plain).foregroundStyle(Palette.muted)
                        }
                        Button(editing == nil ? "Adicionar" : "Salvar") { save() }
                            .buttonStyle(ClayButton())
                            .disabled(!isMe && name.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }

            if state.birthdays.isEmpty {
                Text("Nenhum aniversário ainda.").foregroundStyle(Palette.muted).padding(.top, 6)
            }
            ForEach(state.birthdays.sorted { $0.daysUntil < $1.daysUntil }) { b in
                Card(padding: 14) {
                    HStack(spacing: 14) {
                        Text(b.isMe ? "🥳" : "🎂").font(.system(size: 24))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(b.isMe ? "Você" : b.name).font(.system(size: 14, weight: .semibold))
                            Text(([String(format: "%d de %@", b.day, monthNames[max(0, min(11, b.month - 1))])] + (b.relation.isEmpty ? [] : [b.relation]))
                                .joined(separator: " · "))
                                .font(.system(size: 12)).foregroundStyle(Palette.muted)
                        }
                        Spacer()
                        Text(b.daysUntil == 0 ? "Hoje! 🎉" : b.daysUntil == 1 ? "Amanhã" : "em \(b.daysUntil) dias")
                            .font(.system(size: 11, weight: .semibold))
                            .padding(.horizontal, 9).padding(.vertical, 4)
                            .background(Capsule().fill(b.daysUntil <= 7 ? Palette.claySoft : Palette.bg))
                            .foregroundStyle(b.daysUntil <= 7 ? Palette.clay : Palette.muted)
                        Button { startEditing(b) } label: { Image(systemName: "pencil") }
                            .buttonStyle(.plain).foregroundStyle(editing?.line == b.line ? Palette.clay : Palette.muted)
                            .help("Editar")
                        Button { remove(b) } label: { Image(systemName: "trash") }
                            .buttonStyle(.plain).foregroundStyle(Palette.muted)
                            .help("Remover")
                    }
                }
            }

            Button("Abrir o arquivo no Finder") { NSWorkspace.shared.activateFileViewerSelecting([Holiday.birthdaysFile]) }
                .buttonStyle(.link).font(.system(size: 12)).padding(.top, 4)
        }
        .onAppear { state.reloadBirthdays() }
    }

    private func startEditing(_ b: BirthdayEntry) {
        editing = b
        isMe = b.isMe
        name = b.isMe ? "" : b.name
        relation = b.relation
        day = b.day
        month = b.month
        year = b.year.map(String.init) ?? ""
    }

    private func clear() {
        editing = nil
        name = ""; relation = ""; year = ""; isMe = false; day = 1; month = 1
    }

    /// Adds a new one, or replaces the one being edited.
    private func save() {
        var list = BirthdayBook.load()
        if let e = editing { list.removeAll { $0.line == e.line } }
        list.append(BirthdayEntry(day: day, month: month, year: Int(year.trimmingCharacters(in: .whitespaces)),
                                  name: isMe ? "eu" : name.trimmingCharacters(in: .whitespaces),
                                  relation: isMe ? "" : relation.trimmingCharacters(in: .whitespaces)))
        BirthdayBook.save(list)
        clear()
        state.reloadBirthdays()
    }

    private func remove(_ b: BirthdayEntry) {
        if editing?.line == b.line { clear() }
        BirthdayBook.save(BirthdayBook.load().filter { $0.line != b.line })
        state.reloadBirthdays()
    }
}

struct AchievementsView: View {
    @ObservedObject var state: AppState
    private let cols = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            PageTitle(title: "Conquistas", subtitle: "\(state.unlocked.count) de \(Achievements.all.count) desbloqueadas. Quando você ganha uma, o Claudinho comemora.")
            LazyVGrid(columns: cols, spacing: 14) {
                ForEach(Achievements.all) { a in
                    let at = state.unlocked[a.id]
                    Card(padding: 16) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(at == nil ? "🔒" : a.emoji).font(.system(size: 30))
                                .grayscale(at == nil ? 1 : 0)
                            Text(a.title).font(.system(size: 14, weight: .semibold))
                            Text(a.detail).font(.system(size: 12)).foregroundStyle(Palette.muted)
                                .fixedSize(horizontal: false, vertical: true)
                            if let at {
                                Text("Desbloqueada em " + Self.date(at)).font(.system(size: 10, weight: .medium)).foregroundStyle(Palette.clay)
                            } else {
                                Text("Bloqueada").font(.system(size: 10, weight: .medium)).foregroundStyle(Palette.muted)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 120, alignment: .topLeading)
                    }
                    .opacity(at == nil ? 0.6 : 1)
                }
            }
        }
    }

    static func date(_ epoch: Double) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "pt_BR"); f.dateFormat = "d/MM/yyyy"
        return f.string(from: Date(timeIntervalSince1970: epoch))
    }
}

struct SettingRow: View {
    let key: String
    let title: String
    let detail: String
    var onChange: (() -> Void)?
    @State private var on: Bool

    init(_ key: String, _ title: String, _ detail: String, onChange: (() -> Void)? = nil) {
        self.key = key; self.title = title; self.detail = detail; self.onChange = onChange
        _on = State(initialValue: Settings.on(key))
    }

    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13, weight: .medium))
                Text(detail).font(.system(size: 11)).foregroundStyle(Palette.muted)
            }
            Spacer()
            Toggle("", isOn: $on)
                .labelsHidden()
                .toggleStyle(.switch)
                .tint(Palette.clay)
        }
        .onChange(of: on) { _, v in Settings.set(key, v); onChange?() }
        .padding(.vertical, 4)
    }
}

struct SettingsView: View {
    let actions: WindowActions
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            PageTitle(title: "Ajustes", subtitle: "Ligue e desligue o que o Claudinho faz.")
            Card {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Barra de menus").font(.serif(17, .medium))
                    Text("O Claudinho mora na barra de menus: clique nele para abrir o painel (com Permitir e Negar), clique duas vezes no Claudinho do painel para abrir o Claude, e use o botão direito para o menu.")
                        .font(.system(size: 11)).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, 6)
                    SettingRow(Settings.approve, "Permitir e negar pelo Claudinho", "Quando o Claude pede permissão, aparecem os botões Permitir, Negar e Ver.") { actions.approveChanged() }
                    ModeRow(key: Settings.menuText, default: .auto, title: "Status escrito na barra de menus",
                            detail: "Ex.: “Matutando”, “Precisa de você” ao lado do Claudinho. Automático: quando a Touch Bar não está à vista.")
                    ModeRow(key: Settings.floating, default: .never, title: "Tirinha flutuante",
                            detail: "Uma tirinha por cima das janelas. Arraste para onde quiser.")
                    TouchBarStatusLine()
                }
            }
            if TouchBarPresence.hasTouchBar {
                Card {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Touch Bar").font(.serif(17, .medium)).padding(.bottom, 4)
                        SettingRow(Settings.touchBar, "Mostrar na Touch Bar", "O Claudinho ocupa a Touch Bar, com brilho, mídia e volume ao lado.") { actions.touchBarChanged() }
                        SettingRow(Settings.keepShowing, "Manter na Touch Bar", "Volta sempre que o status muda, mesmo depois de esconder.")
                        SettingRow(Settings.minis, "Um Claudinho por sessão", "Com 2 ou mais sessões em ação (trabalhando, pedindo permissão ou recém-terminadas), cada uma ganha um bonequinho. Toque para ir até ela.")
                        SettingRow(Settings.usageBar, "Barrinha de uso do plano", "Linha fina embaixo do texto com o uso do limite de 5 horas.")
                    }
                }
            }
            Card {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Personalidade").font(.serif(17, .medium)).padding(.bottom, 4)
                    SettingRow(Settings.autoDance, "Dançar sozinho em datas especiais", "Feriados e aniversários, de vez em quando, com a mensagem do dia.")
                    SettingRow(Settings.breaks, "Lembretes de café e almoço", "Café às 10h e às 15h, almoço ao meio-dia.")
                    SettingRow(Settings.sleep, "Cochilar quando parado", "Depois de 10 minutos sem nada (ou de madrugada), ele dorme.")
                    SettingRow(Settings.battery, "Reagir à bateria", "Sua com bateria baixa e come um raio quando você liga o carregador.")
                    SettingRow(Settings.errors, "Facepalm quando um comando falha", "Uma reação rápida quando um teste ou build dá erro.")
                    SettingRow(Settings.surprises, "Surpresas", "De vez em quando, quando está parado, ele apronta alguma coisa.")
                    SettingRow(Settings.pet, "Humor de bichinho", "Seus prompts alimentam o Claudinho. Sem eles por um dia, ele fica com saudade.")
                    SettingRow(Settings.music, "Dançar no ritmo da música", "Balança com o Spotify ou o Música tocando e mostra o nome da música. O macOS pede permissão na primeira vez.")
                }
            }
            Card {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Clima").font(.serif(17, .medium)).padding(.bottom, 4)
                    SettingRow(Settings.weather, "Reagir ao clima", "Guarda-chuva na chuva, óculos escuros no sol forte e cachecol no frio.") { WeatherStore.shared.refresh() }
                    CityField()
                }
            }
        }
    }
}

/// What the window can ask the app to do.
struct WindowActions {
    var dance: () -> Void
    var previewHoliday: () -> Void
    var preview: (Special) -> Void
    var approveChanged: () -> Void
    var touchBarChanged: () -> Void = {}
    var play: (AnimationItem) -> Void = { _ in }
}

struct AnimationsView: View {
    let actions: WindowActions
    @State private var playing: String?
    private let cols = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            PageTitle(title: "Animações", subtitle: "Tudo o que o Claudinho sabe fazer. Toque em “Ver na Touch Bar” para ver lá.")
            ForEach(AnimationCatalog.groups, id: \.self) { g in
                Text(g).font(.serif(19, .medium)).padding(.top, 8)
                LazyVGrid(columns: cols, spacing: 14) {
                    ForEach(AnimationCatalog.all.filter { $0.group == g }) { item in
                        Card(padding: 12) {
                            VStack(alignment: .leading, spacing: 8) {
                                SceneLoopView(item: item).frame(height: 66)
                                Text(item.title).font(.system(size: 13, weight: .semibold))
                                Text(item.detail).font(.system(size: 11)).foregroundStyle(Palette.muted)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .frame(maxWidth: .infinity, minHeight: 28, alignment: .topLeading)
                                Button(playing == item.id ? "Tocando na Touch Bar…" : "Ver na Touch Bar") {
                                    actions.play(item)
                                    playing = item.id
                                    let id = item.id
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 6) { if playing == id { playing = nil } }
                                }
                                .buttonStyle(.link)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(Palette.clay)
                            }
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Window controller

final class AppWindowController: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    private let model: StatusModel
    private let actions: WindowActions

    init(model: StatusModel, actions: WindowActions) {
        self.model = model
        self.actions = actions
    }

    func show() {
        if window == nil {
            let state = AppState(model: model)
            // Opens at this size (centred) the first time each launch; resizing after that sticks until you quit.
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1149, height: 841),
                             styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                             backing: .buffered, defer: false)
            w.titlebarAppearsTransparent = true
            w.titleVisibility = .hidden
            w.title = "Claudinho"
            w.isReleasedWhenClosed = false
            w.contentView = NSHostingView(rootView: MainView(state: state, actions: actions))
            w.center()
            w.delegate = self
            window = w
        }
        NSApp.setActivationPolicy(.regular)        // a Dock icon while the window is open
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ n: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }

    /// The Dock icon follows the system theme: ivory (B) in light mode, night (A) in dark mode.
    static func appIcon() -> NSImage? {
        let dark = NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        return Bundle.main.url(forResource: dark ? "AppIcon-dark" : "AppIcon-light", withExtension: "png").flatMap(NSImage.init(contentsOf:))
    }

    private static var themeObserver: NSKeyValueObservation?

    /// Sets the Dock icon now and again whenever light / dark mode changes.
    static func followTheme() {
        NSApp.applicationIconImage = appIcon()
        themeObserver = NSApp.observe(\.effectiveAppearance) { _, _ in
            DispatchQueue.main.async { NSApp.applicationIconImage = appIcon() }
        }
    }
}

/// The city for the weather. Sent to Open-Meteo (free, no account) only once you type it here.
/// Shows what it found, so you know it worked.
struct CityField: View {
    @State private var city = WeatherStore.city
    @ObservedObject private var weather = WeatherStore.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Cidade").font(.system(size: 13, weight: .medium))
                    Text("Escreva “Cidade” ou “Cidade, Estado”. Usada só para buscar o clima no Open-Meteo.")
                        .font(.system(size: 11)).foregroundStyle(Palette.muted)
                }
                Spacer()
                TextField("Ex.: Campinas, São Paulo", text: $city)
                    .textFieldStyle(.roundedBorder).frame(width: 240)
                    .onSubmit { save() }
                Button("Salvar") { save() }.buttonStyle(ClayButton())
            }
            HStack(spacing: 6) {
                switch weather.status {
                case .off:
                    Text(Settings.on(Settings.weather) ? "Nenhuma cidade ainda." : "O clima está desligado.")
                case .loading:
                    ProgressView().controlSize(.small)
                    Text("Buscando o clima…")
                case .ok:
                    Text("📍 \(weather.place.isEmpty ? WeatherStore.city : weather.place)  ·  \(weather.summary) agora")
                        .foregroundStyle(Palette.text)
                case .notFound:
                    Text("Não achei essa cidade. Tente só o nome, ou “Cidade, Estado”.").foregroundStyle(Palette.clay)
                case .failed:
                    Text("Não consegui buscar o clima agora (sem internet?). Tento de novo em 30 minutos.").foregroundStyle(Palette.clay)
                }
            }
            .font(.system(size: 12))
            .foregroundStyle(Palette.muted)
        }
        .padding(.vertical, 4)
    }

    private func save() {
        let c = city.trimmingCharacters(in: .whitespaces)
        city = c
        WeatherStore.city = c
    }
}

/// Dress the Claudinho: one piece per slot, unlocked with levels and achievements.
struct WardrobeView: View {
    @ObservedObject var state: AppState
    @State private var worn: [Slot: Accessory] = Dictionary(uniqueKeysWithValues: Slot.allCases.compactMap { s in Outfit.worn(s).map { (s, $0) } })
    private let cols = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    var body: some View {
        let level = Progression.level(Progression.xp(state.stats))
        VStack(alignment: .leading, spacing: 14) {
            PageTitle(title: "Guarda-roupa", subtitle: "Vista o Claudinho. Peças novas aparecem com os níveis e as conquistas. Em datas especiais, a fantasia do dia vai por cima.")
            Card {
                HStack(spacing: 20) {
                    MascotPreview(model: state.model).frame(width: 200, height: 72)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Vestindo agora").font(.system(size: 10, weight: .semibold)).foregroundStyle(Palette.muted)
                        Text(worn.isEmpty ? "Nada, só o charme" : Slot.allCases.compactMap { worn[$0]?.name }.joined(separator: " · "))
                            .font(.system(size: 14, weight: .semibold))
                        Text("Nível \(level) · \(Progression.title(level))").font(.system(size: 12)).foregroundStyle(Palette.muted)
                    }
                    Spacer()
                }
            }
            ForEach(Slot.allCases, id: \.self) { slot in
                Text(slot.rawValue).font(.serif(19, .medium)).padding(.top, 6)
                LazyVGrid(columns: cols, spacing: 14) {
                    ForEach(Accessory.allCases.filter { $0.slot == slot }) { a in
                        let open = a.isUnlocked(level: level)
                        let on = worn[slot] == a
                        Button {
                            guard open else { return }
                            let new: Accessory? = on ? nil : a
                            Outfit.wear(new, in: slot)
                            worn[slot] = new
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                AccessoryThumb(accessory: a).frame(height: 54).opacity(open ? 1 : 0.35)
                                Text(a.name).font(.system(size: 13, weight: .semibold))
                                Text(open ? (on ? "Vestindo ✓" : "Toque para vestir") : "🔒 " + a.unlockHint)
                                    .font(.system(size: 11)).foregroundStyle(on ? Palette.clay : Palette.muted)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 14).fill(on ? Palette.claySoft : Palette.card))
                            .overlay(RoundedRectangle(cornerRadius: 14).stroke(on ? Palette.clay : Palette.border, lineWidth: on ? 1.5 : 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

/// The Claudinho wearing just this piece.
struct AccessoryThumb: NSViewRepresentable {
    let accessory: Accessory
    func makeNSView(context: Context) -> Thumb { Thumb(accessory: accessory) }
    func updateNSView(_ v: Thumb, context: Context) {}
    final class Thumb: NSView {
        let accessory: Accessory
        init(accessory: Accessory) { self.accessory = accessory; super.init(frame: .zero) }
        required init?(coder: NSCoder) { fatalError() }
        override var isFlipped: Bool { true }
        override func draw(_ dirtyRect: NSRect) {
            guard let c = NSGraphicsContext.current?.cgContext else { return }
            Renderer.onLight = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .aqua
            defer { Renderer.onLight = false }
            Renderer.drawCentered(c, bounds: bounds, scene: Scene(mood: .idle, t: 0.3, title: "", subtitle: "", accessories: [accessory]))
        }
    }
}

/// Automático / Sempre / Nunca, for things that follow whether the Touch Bar is in view.
struct ModeRow: View {
    let key: String
    let title: String
    let detail: String
    @State private var mode: ShowMode

    init(key: String, default d: ShowMode, title: String, detail: String) {
        self.key = key; self.title = title; self.detail = detail
        _mode = State(initialValue: ShowMode.get(key, default: d))
    }

    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13, weight: .medium))
                Text(detail).font(.system(size: 11)).foregroundStyle(Palette.muted)
            }
            Spacer()
            Picker("", selection: $mode) {
                Text("Automático").tag(ShowMode.auto)
                Text("Sempre").tag(ShowMode.always)
                Text("Nunca").tag(ShowMode.never)
            }
            .labelsHidden().pickerStyle(.segmented).frame(width: 250)
        }
        .onChange(of: mode) { _, v in UserDefaults.standard.set(v.rawValue, forKey: key) }
        .padding(.vertical, 4)
    }
}

/// What "Automático" sees right now.
struct TouchBarStatusLine: View {
    @State private var text = ""
    private let timer = Timer.publish(every: 2, on: .main, in: .common).autoconnect()
    var body: some View {
        Text(text).font(.system(size: 11)).foregroundStyle(Palette.muted).padding(.top, 4)
            .onAppear(perform: update).onReceive(timer) { _ in update() }
    }
    private func update() {
        text = !TouchBarPresence.hasTouchBar ? "Agora: este Mac não tem Touch Bar, então o Automático fica sempre ligado."
            : TouchBarPresence.lidClosed ? "Agora: Mac fechado. O Automático está ligado."
            : "Agora: a Touch Bar está à vista. O Automático está desligado."
    }
}
