import Cocoa
import QuartzCore
import ApplicationServices

// MARK: - Private Touch Bar API (the same calls Pock / MTMR use to own the Touch Bar globally)

enum PrivateTouchBar {
    private static let dfr = dlopen("/System/Library/PrivateFrameworks/DFRFoundation.framework/DFRFoundation", RTLD_NOW)

    static func setControlStripPresence(_ id: NSTouchBarItem.Identifier, _ on: Bool) {
        guard let sym = dlsym(dfr, "DFRElementSetControlStripPresenceForIdentifier") else { return }
        typealias F = @convention(c) (CFString, Bool) -> Void
        unsafeBitCast(sym, to: F.self)(id.rawValue as CFString, on)
    }

    static func showCloseBox(_ on: Bool) {
        guard let sym = dlsym(dfr, "DFRSystemModalShowsCloseBoxWhenFrontMost") else { return }
        typealias F = @convention(c) (Bool) -> Void
        unsafeBitCast(sym, to: F.self)(on)
    }

    static func addSystemTrayItem(_ item: NSTouchBarItem) {
        let sel = NSSelectorFromString("addSystemTrayItem:")
        guard let m = class_getClassMethod(NSTouchBarItem.self, sel) else { return }
        typealias F = @convention(c) (AnyClass, Selector, NSTouchBarItem) -> Void
        unsafeBitCast(method_getImplementation(m), to: F.self)(NSTouchBarItem.self, sel, item)
    }

    static func present(_ bar: NSTouchBar, trayId: NSTouchBarItem.Identifier) {
        showCloseBox(false)
        // placement 1: take the whole Touch Bar, including the slot where the ✕ close box sits.
        let full = NSSelectorFromString("presentSystemModalTouchBar:placement:systemTrayItemIdentifier:")
        if let m = class_getClassMethod(NSTouchBar.self, full) {
            typealias F = @convention(c) (AnyClass, Selector, NSTouchBar, Int, NSString) -> Void
            unsafeBitCast(method_getImplementation(m), to: F.self)(NSTouchBar.self, full, bar, 1, trayId.rawValue as NSString)
            return
        }
        let sel = NSSelectorFromString("presentSystemModalTouchBar:systemTrayItemIdentifier:")
        guard let m = class_getClassMethod(NSTouchBar.self, sel) else { return }
        typealias F = @convention(c) (AnyClass, Selector, NSTouchBar, NSString) -> Void
        unsafeBitCast(method_getImplementation(m), to: F.self)(NSTouchBar.self, sel, bar, trayId.rawValue as NSString)
    }

    static func minimize(_ bar: NSTouchBar) {
        let sel = NSSelectorFromString("minimizeSystemModalTouchBar:")
        guard let m = class_getClassMethod(NSTouchBar.self, sel) else { return }
        typealias F = @convention(c) (AnyClass, Selector, NSTouchBar) -> Void
        unsafeBitCast(method_getImplementation(m), to: F.self)(NSTouchBar.self, sel, bar)
    }
}

// MARK: - Status model (reads the files the Claude Code hook writes)

final class StatusModel {
    struct Session { var id: String; var state: String; var since: Double; var workStart: Double; var updated: Double; var tool: String }

    static let dir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude/claudebar/sessions")
    static let doneHold: Double = 60         // wave the flag this long, then go back to idle
    static let staleWorking: Double = 20 * 60

    private(set) var mood: Mood = .idle
    private(set) var animStart = CACurrentMediaTime()
    private(set) var sessions: [Session] = []
    private var lastPoll = 0.0
    private var preview: (mood: Mood, until: Double)?
    private var danceStart: Double?
    private var danceStyle = 0, nextDanceStyle = 0
    private var greeting: Holiday?          // shown while dancing instead of today's (menu preview)
    var onAchievementCheck: (() -> Void)?

    // Little surprises now and then while the Claudinho is idle.
    private var nextSurprise = CACurrentMediaTime() + Double.random(in: 150 ... 420)

    private func maybeSurprise(_ now: Double) {
        guard now >= nextSurprise else { return }
        nextSurprise = now + Double.random(in: 300 ... 900)
        guard Settings.on(Settings.surprises), computeMood() == .idle, mood == .idle, preview == nil,
              !isDancing, special == nil, showcase == nil,
              now - animStart < 540,                                   // not while dozing
              !(Settings.on(Settings.music) && MusicStore.shared.nowPlaying != nil) else { return }
        let walkT = { (t: Double) in now - self.animStart + t }       // keep his idle stroll going
        UserDefaults.standard.set(UserDefaults.standard.integer(forKey: "ach.surprises") + 1, forKey: "ach.surprises")
        onAchievementCheck?()
        switch Int.random(in: 0 ..< 10) {
        case 0: startSpecial(.coffee, 7, L("Pausa pro café ☕", "Coffee break ☕"), L("Ninguém é de ferro", "Nobody's made of steel"))
        case 1: startSpecial(.lunch, 7, L("Lanchinho 🍽️", "Snack time 🍽️"), L("Bateu uma fominha", "Feeling a bit peckish"))
        case 2, 3: dance()
        case 4:
            let a = Accessory.allCases.randomElement()!
            show(for: 9) { t in Scene(mood: .idle, t: walkT(t), title: L("Desfile 👗", "Fashion show 👗"), subtitle: L("Provando: ", "Trying on: ") + a.name.lowercased(), accessories: [a]) }
        case 5:
            let c: [(Costume, String)] = [(.party, L("chapéu de festa", "a party hat")), (.santa, L("gorro de Natal", "a Santa hat")), (.straw, L("chapéu de palha", "a straw hat")),
                                          (.witch, L("chapéu de bruxa", "a witch hat")), (.crown, L("coroa", "a crown")), (.mask, L("máscara", "a mask")), (.bunny, L("orelhinhas", "bunny ears"))]
            let pick = c.randomElement()!
            show(for: 9) { t in Scene(mood: .idle, t: walkT(t), title: L("Fantasia surpresa 🎭", "Surprise costume 🎭"), subtitle: L("Hoje eu sou de \(pick.1)", "Today I'm wearing \(pick.1)"), costume: pick.0) }
        case 6:
            show(for: 7) { t in Scene(mood: .idle, t: t, title: L("Cantarolando 🎶", "Humming 🎶"), subtitle: L("Uma musiquinha na cabeça", "A little tune stuck in my head"), music: true) }
        case 7:
            show(for: 7) { t in Scene(mood: .idle, t: walkT(t), title: L("Vai que chove ☂️", "Just in case ☂️"), subtitle: L("Testando o guarda-chuva", "Testing the umbrella"), rain: true) }
        case 8: startSpecial(.facepalm, 3.2, L("Ih…", "Uh-oh…"), L("Lembrei de um bug 🤦", "Just remembered a bug 🤦"))
        default: startSpecial(.charge, 3.6, L("Recarregando ⚡", "Recharging ⚡"), L("Energia nunca é demais", "You can never have too much energy"))
        }
    }

    /// A scene from the app window's gallery, shown on the bar for a few seconds.
    private var showcase: (start: Double, until: Double, make: (Double) -> Scene)?
    func show(for seconds: Double, _ make: @escaping (Double) -> Scene) {
        let now = CACurrentMediaTime()
        showcase = (now, now + seconds, make)
    }

    // Short scenes that take over the bar for a few seconds.
    private var special: (kind: Special, start: Double, until: Double, title: String, subtitle: String, alert: Bool)?
    private var breaksShown: [String: String] = [:]     // slot -> day it was shown
    private var lastErrorSeen = Date().timeIntervalSince1970
    private(set) var battery = Battery.read()
    private var lastBatteryRead = 0.0

    func startSpecial(_ kind: Special, _ duration: Double, _ title: String, _ subtitle: String, alert: Bool = false) {
        let now = CACurrentMediaTime()
        special = (kind, now, now + duration, title, subtitle, alert)
    }

    /// Coffee at 10:00 and 15:00, lunch at 12:00, once a day each (within half an hour of the time).
    private func checkBreaks() {
        guard Settings.on(Settings.breaks) else { return }
        let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
        let mins = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        let today = UsageStats.dayKey(Date())
        let slots: [(String, Int, Special, String, String)] = [
            ("10", 600, .coffee, L("Hora do café ☕", "Coffee time ☕"), L("Bora uma pausa?", "Time for a break?")),
            ("12", 720, .lunch, L("Hora do almoço 🍽️", "Lunch time 🍽️"), L("Saco vazio não para em pé", "Can't code on an empty stomach")),
            ("15", 900, .coffee, L("Café da tarde ☕", "Afternoon coffee ☕"), L("Um cafezinho pra recarregar", "A little coffee to recharge")),
        ]
        for (id, at, kind, title, sub) in slots where mins >= at && mins < at + 30 && breaksShown[id] != today {
            breaksShown[id] = today
            startSpecial(kind, 8, title, sub)
            return
        }
    }

    private func checkBattery(_ now: Double) {
        guard now - lastBatteryRead > 5 else { return }
        lastBatteryRead = now
        let prev = battery
        battery = Battery.read()
        if Settings.on(Settings.battery), let b = battery, let p = prev, b.plugged, !p.plugged {
            startSpecial(.charge, 3.6, L("Nham! ⚡", "Yum! ⚡"), L("Carregando: ", "Charging: ") + "\(b.level)%")
        }
    }

    private func checkErrors() {
        guard let e = ToolErrors.newest(after: lastErrorSeen) else { return }
        lastErrorSeen = e.at
        guard Settings.on(Settings.errors), Date().timeIntervalSince1970 - e.at < 15 else { return }
        startSpecial(.facepalm, 3.2, L("Ops!", "Oops!"), e.message.isEmpty ? L("Um comando falhou", "A command failed") : L("Falhou: ", "Failed: ") + Self.short(e.message, 50), alert: true)
    }
    /// On special days the mascot dances on its own now and then: shortly after launch, then every 12-25 min.
    private var nextAutoDance = CACurrentMediaTime() + 8
    /// Per session: the tool in use and what it's working on (command, file, search...), from the hook.
    private var activity: [String: (tool: String, detail: String)] = [:]
    var onMoodChange: ((Mood) -> Void)?

    /// Easter egg: tap the mascot 5 times fast. Each call starts the next dance in turn.
    func dance(greeting g: Holiday? = nil) {
        greeting = g
        var seen = Set((UserDefaults.standard.array(forKey: "ach.dances") as? [Int]) ?? [])
        if seen.insert(nextDanceStyle).inserted {
            UserDefaults.standard.set(Array(seen), forKey: "ach.dances")
            onAchievementCheck?()
        }
        danceStyle = nextDanceStyle
        nextDanceStyle = (nextDanceStyle + 1) % danceStyles
        danceStart = CACurrentMediaTime()
    }

    var isDancing: Bool {
        guard let d = danceStart else { return false }
        return CACurrentMediaTime() - d < danceDuration
    }

    /// Nothing lively going on: Ready (or a few seconds after Done), no dance, special scene,
    /// preview or busy mini session. The animations then run at a lower frame rate, which is
    /// most of the time and most of the CPU.
    var isCalm: Bool {
        let now = CACurrentMediaTime()
        let settled = mood == .idle || (mood == .done && now - animStart > 6)
        return settled && !isDancing && showcase == nil && preview == nil
            && !(special.map { now < $0.until } ?? false) && miniSessions.isEmpty
    }

    /// Ready and calm (no music): Claudinho holds still and only blinks now and then, so the
    /// frame barely ever changes and almost nothing gets redrawn.
    var isStill: Bool {
        mood == .idle && isCalm && !(Settings.on(Settings.music) && MusicStore.shared.nowPlaying != nil)
    }
    /// While still: eyes shut for a moment every few seconds.
    var stillBlinking: Bool { fmod(CACurrentMediaTime() - animStart, Self.stillBlinkEvery) < 0.16 }
    static let stillBlinkEvery = 4.0
    // Two moments of the idle clip, both standing at rest on the left: eyes open and eyes shut.
    private static let stillOpenT = 14.9, stillShutT = 14.7

    func tick() {
        let now = CACurrentMediaTime()
        guard now - lastPoll >= 0.4 else { return }
        lastPoll = now
        sessions = Self.readSessions()
        activity = Self.readActivity()
        request = Settings.on(Settings.approve) ? Self.readRequest() : nil
        if now >= nextAutoDance {
            nextAutoDance = now + Double.random(in: 12 * 60 ... 25 * 60)
            // Not while Claude is asking for permission: that one matters more.
            if Settings.on(Settings.autoDance), Holiday.today() != nil, !isDancing, computeMood() != .waiting { dance() }
        }
        if let s = special, now >= s.until { special = nil }
        if computeMood() != .waiting && !isDancing && special == nil { checkBreaks() }
        checkBattery(now)
        checkErrors()
        maybeSurprise(now)
        if MusicStore.shared.nowPlaying != nil, Settings.on(Settings.music), !UserDefaults.standard.bool(forKey: "ach.music") {
            UserDefaults.standard.set(true, forKey: "ach.music")
            onAchievementCheck?()
        }
        if working.count >= 3, !UserDefaults.standard.bool(forKey: "ach.multitask") {
            UserDefaults.standard.set(true, forKey: "ach.multitask")
            onAchievementCheck?()
        }
        var m = computeMood()
        if let p = preview {
            if now < p.until { m = p.mood } else { preview = nil }
        }
        setMood(m)
    }

    func startPreview(_ m: Mood) {
        preview = (m, CACurrentMediaTime() + (m == .done ? 20 : 12))
        mood = m == .idle ? .working : .idle   // force a change so the animation restarts
        lastPoll = 0
        tick()
    }

    private func setMood(_ m: Mood) {
        guard m != mood else { return }
        mood = m
        animStart = CACurrentMediaTime()
        onMoodChange?(m)
    }

    private static func readSessions() -> [Session] {
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(atPath: dir.path) else { return [] }
        let now = Date().timeIntervalSince1970
        var out: [Session] = []
        for f in files where !f.hasPrefix(".") {
            let url = dir.appendingPathComponent(f)
            guard let s = try? String(contentsOf: url, encoding: .utf8) else { continue }
            let parts = s.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: " ", maxSplits: 4).map(String.init)
            guard parts.count >= 4, let since = Double(parts[1]), let ws = Double(parts[2]), let up = Double(parts[3]) else { continue }
            if now - up > 12 * 3600 { try? fm.removeItem(at: url); continue }   // abandoned session
            out.append(Session(id: f, state: parts[0], since: since, workStart: ws, updated: up, tool: parts.count > 4 ? parts[4] : ""))
        }
        return out
    }

    private static func readActivity() -> [String: (tool: String, detail: String)] {
        let dir = Self.dir.deletingLastPathComponent().appendingPathComponent("activity")
        guard let files = try? FileManager.default.contentsOfDirectory(atPath: dir.path) else { return [:] }
        var out: [String: (tool: String, detail: String)] = [:]
        for f in files where !f.hasPrefix(".") && !f.hasSuffix(".tmp") {
            guard let s = try? String(contentsOf: dir.appendingPathComponent(f), encoding: .utf8) else { continue }
            let lines = s.components(separatedBy: "\n")
            out[f] = (lines.first ?? "", lines.count > 1 ? lines[1] : "")
        }
        return out
    }

    // MARK: Permission requests (allow / deny on the Touch Bar)

    struct Request { let session: String; let at: Double; let tool: String; let detail: String }
    private(set) var request: Request?
    private static let base = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude/claudebar")

    private static func readRequest() -> Request? {
        let dir = base.appendingPathComponent("requests")
        guard let files = try? FileManager.default.contentsOfDirectory(atPath: dir.path) else { return nil }
        let now = Date().timeIntervalSince1970
        var oldest: Request?
        for f in files where !f.hasPrefix(".") && !f.hasSuffix(".tmp") {
            guard let s = try? String(contentsOf: dir.appendingPathComponent(f), encoding: .utf8) else { continue }
            let l = s.components(separatedBy: "\n")
            guard let at = Double(l.first ?? ""), now - at < 30 else { continue }   // the hook gives up after 25 s
            let r = Request(session: f, at: at, tool: l.count > 1 ? l[1] : "", detail: l.count > 2 ? l[2] : "")
            if oldest == nil || at < oldest!.at { oldest = r }
        }
        return oldest
    }

    /// "allow", "deny" or "dialog" (leave it to the normal prompt).
    func answer(_ value: String) {
        guard let r = request else { return }
        let dir = Self.base.appendingPathComponent("answers")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try? value.write(to: dir.appendingPathComponent(r.session), atomically: true, encoding: .utf8)
        try? FileManager.default.removeItem(at: Self.base.appendingPathComponent("requests/\(r.session)"))
        request = nil
        if value == "dialog" { activate(session: r.session) }
    }

    // MARK: One small mascot per session

    /// Sessions doing something right now (working, asking for permission, or just finished),
    /// with the mood each is in. Shown only when 2 or more are active: idle sessions don't count.
    var miniSessions: [(id: String, mood: Mood)] {
        guard Settings.on(Settings.minis) else { return [] }
        let now = Date().timeIntervalSince1970
        let active: [(id: String, mood: Mood)] = sessions.sorted { $0.id < $1.id }.compactMap { s in
            switch s.state {
            case "waiting": return (s.id, .waiting)
            case "working" where now - s.updated < Self.staleWorking: return (s.id, .working)
            case "done" where now - s.since < Self.doneHold: return (s.id, .done)
            default: return nil
            }
        }
        return active.count >= 2 ? active : []
    }

    var working: [Session] {
        let now = Date().timeIntervalSince1970
        return sessions.filter { $0.state == "working" && now - $0.updated < Self.staleWorking }
    }
    var waiting: [Session] { sessions.filter { $0.state == "waiting" } }
    var done: [Session] {
        let now = Date().timeIntervalSince1970
        return sessions.filter { $0.state == "done" && now - $0.since < Self.doneHold }
    }

    private func computeMood() -> Mood {
        if !waiting.isEmpty { return .waiting }
        if !working.isEmpty { return .working }
        if !done.isEmpty { return .done }
        return .idle
    }

    // MARK: Details (shown when you tap the mascot)

    private let reader = TranscriptReader()
    private var detailCache: (at: Double, details: SessionDetails?, limits: Limits?)?

    /// The session the bar is currently about: the one driving the mood, else the most recent.
    var focusSession: Session? {
        let group: [Session]
        switch mood {
        case .waiting: group = waiting
        case .working: group = working
        case .done: group = done
        case .idle: group = sessions
        }
        return (group.isEmpty ? sessions : group).max { $0.updated < $1.updated }
    }

    func detailInfo() -> (SessionDetails?, Limits?) {
        let now = CACurrentMediaTime()
        if let c = detailCache, now - c.at < 1 { return (c.details, c.limits) }
        var d: SessionDetails?
        let sid = focusSession?.id
        if let sid {
            let meta = Self.dir.deletingLastPathComponent().appendingPathComponent("meta/\(sid)")
            if let lines = try? String(contentsOf: meta, encoding: .utf8).split(separator: "\n").map(String.init),
               let path = lines.first {
                d = reader.details(transcript: path, cwd: lines.count > 1 ? lines[1] : "")
            }
        }
        let l = Limits.read(sessionId: sid)
        detailCache = (now, d, l)
        return (d, l)
    }

    // MARK: Jump to the session (tap)

    /// Brings the app running the focus session to the front (Terminal, iTerm, VS Code, Claude...).
    func activateFocusApp() { activate(session: focusSession?.id) }

    /// Brings the app running the given session to the front.
    func activate(session sid: String?) {
        var target: NSRunningApplication?
        if let sid {
            let meta = Self.dir.deletingLastPathComponent().appendingPathComponent("meta/\(sid)")
            let lines = (try? String(contentsOf: meta, encoding: .utf8))?
                .components(separatedBy: "\n") ?? []
            // Walk up from the first ancestor still alive to the GUI app that owns it.
            let pids = (lines.count > 3 ? lines[3] : "").split(separator: " ").compactMap { pid_t($0) }
            if let live = pids.first(where: { kill($0, 0) == 0 }) { target = Self.guiApp(above: live) }
            if target == nil, lines.count > 2, !lines[2].isEmpty {
                target = NSRunningApplication.runningApplications(withBundleIdentifier: lines[2]).first
            }
        }
        if target == nil {   // no session info: fall back to the Claude desktop app if it's open
            target = NSRunningApplication.runningApplications(withBundleIdentifier: "com.anthropic.claudefordesktop").first
        }
        guard let app = target else { return }
        app.activate(options: [.activateIgnoringOtherApps, .activateAllWindows])
        Self.restoreIfMinimized(app)
    }

    /// Activating an app doesn't bring back a minimized window. If none of its windows are showing,
    /// un-minimize the most recent one (Accessibility); without that permission, "reopen" the app
    /// like clicking its Dock icon, which restores a window in most apps.
    private static func restoreIfMinimized(_ app: NSRunningApplication) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            if AXIsProcessTrusted() {
                let ax = AXUIElementCreateApplication(app.processIdentifier)
                var value: CFTypeRef?
                guard AXUIElementCopyAttributeValue(ax, kAXWindowsAttribute as CFString, &value) == .success,
                      let windows = value as? [AXUIElement], !windows.isEmpty else { return reopen(app) }
                func minimized(_ w: AXUIElement) -> Bool {
                    var v: CFTypeRef?
                    return AXUIElementCopyAttributeValue(w, kAXMinimizedAttribute as CFString, &v) == .success && (v as? Bool) == true
                }
                guard windows.allSatisfy(minimized), let w = windows.first else { return }
                AXUIElementSetAttributeValue(w, kAXMinimizedAttribute as CFString, kCFBooleanFalse)
                AXUIElementPerformAction(w, kAXRaiseAction as CFString)
                app.activate(options: [.activateIgnoringOtherApps])
            } else {
                reopen(app)
            }
        }
    }

    private static func reopen(_ app: NSRunningApplication) {
        guard let url = app.bundleURL else { return }
        let cfg = NSWorkspace.OpenConfiguration()
        cfg.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: cfg)
    }

    private static func guiApp(above pid: pid_t) -> NSRunningApplication? {
        var p = pid
        for _ in 0..<20 where p > 1 {
            if let app = NSRunningApplication(processIdentifier: p), app.activationPolicy == .regular { return app }
            p = parentPid(p)
        }
        return nil
    }

    private static func parentPid(_ pid: pid_t) -> pid_t {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
        guard sysctl(&mib, 4, &info, &size, nil, 0) == 0, size > 0 else { return 0 }
        return info.kp_eproc.e_ppid
    }

    // MARK: Text for the bar

    /// The current scene; while dancing, the normal status text stays (a holiday greeting on special days).
    func scene() -> Scene {
        if let sc = showcase {
            let now = CACurrentMediaTime()
            if now < sc.until { return sc.make(now - sc.start) }
            showcase = nil
        }
        var s = statusScene()
        if isStill { s.t = stillBlinking ? Self.stillShutT : Self.stillOpenT }
        let nowT = CACurrentMediaTime()
        if let h = Holiday.today() { s.costume = h.costume }
        // Wardrobe, plus what the weather calls for in any empty slot.
        var acc = Outfit.all
        let w = Settings.on(Settings.weather) ? WeatherStore.shared.kind : nil
        if w == .sun, !acc.contains(where: { $0.slot == .face }) { acc.append(.sunglasses) }
        if w == .cold, !acc.contains(where: { $0.slot == .neck }) { acc.append(.scarf) }
        s.accessories = acc
        s.rain = w == .rain
        if Settings.on(Settings.battery), let b = battery, b.level <= 15, !b.plugged { s.sweat = true }
        if let sp = special, nowT < sp.until, danceStart == nil, mood != .waiting {
            s.special = sp.kind
            s.specialT = nowT - sp.start
            s.title = sp.title
            s.subtitle = sp.subtitle
            s.alert = sp.alert
            return s
        }
        if let d = danceStart {
            let dt = CACurrentMediaTime() - d
            if dt < danceDuration {
                s.dance = dt
                s.danceStyle = danceStyle
                if let h = greeting ?? Holiday.today() { s.title = h.title; s.subtitle = h.subtitle }
            } else {
                danceStart = nil
                greeting = nil
            }
        }
        return s
    }

    private func statusScene() -> Scene {
        let t = CACurrentMediaTime() - animStart
        let now = Date().timeIntervalSince1970
        let isPreview = preview != nil
        switch mood {
        case .idle:
            let hour = Calendar.current.component(.hour, from: Date())
            let playing = Settings.on(Settings.music) && MusicStore.shared.nowPlaying != nil
            let limited = UsageLimit.current(detailInfo().1) != nil      // "Sem limite de uso" wins over dozing
            if Settings.on(Settings.sleep), !isPreview, !playing, !limited, t > 600 || (hour < 6 && t > 60) {
                return Scene(mood: .idle, t: t, title: L("Dormindo", "Sleeping"), subtitle: L("zzz… manda um prompt pra me acordar", "zzz… send a prompt to wake me up"), sleeping: true)
            }
            let stats = StatsStore.shared.stats
            if let lim = UsageLimit.current(detailInfo().1) {
                return Scene(mood: .idle, t: t, title: lim.week ? L("Sem limite na semana", "Weekly limit reached") : L("Sem limite de uso", "Usage limit reached"),
                             subtitle: UsageLimit.backIn(lim.until))
            }
            if Settings.on(Settings.music), let song = MusicStore.shared.nowPlaying {
                return Scene(mood: .idle, t: t, title: L("Curtindo", "Grooving"), subtitle: "♪ " + Self.short(song, 48), music: true)
            }
            if Settings.on(Settings.pet), StatsStore.shared.loaded, PetState.from(stats).sad {
                return Scene(mood: .idle, t: t, title: L("Com saudade", "Missing you"), subtitle: L("Tô com fome de prompt 🥺", "I'm hungry for prompts 🥺"), sad: true)
            }
            return Scene(mood: .idle, t: t, title: L("Pronto", "Ready"), subtitle: L("Esperando seu prompt", "Waiting for your prompt"))
        case .waiting:
            if let r = request {
                return Scene(mood: .waiting, t: t, title: L("Permitir?", "Allow?"), subtitle: Self.label(for: r.tool, detail: r.detail))
            }
            let n = waiting.count
            return Scene(mood: .waiting, t: t, title: L("Precisa de você", "Needs you"),
                         subtitle: n > 1 ? L("\(n) sessões pedindo permissão", "\(n) sessions asking for permission") : L("O Claude está pedindo permissão", "Claude is asking for permission"))
        case .working:
            let dots = String(repeating: ".", count: Int(t * 2.5) % 4)
            let w = working.sorted { $0.updated > $1.updated }
            var sub: String
            if let s = w.first, !isPreview {
                let a = activity[s.id]
                let detail = (a?.tool == s.tool) ? (a?.detail ?? "") : ""
                sub = "\(Self.label(for: s.tool, detail: detail)) · \(Self.duration(now - s.workStart))"
                if w.count > 1 { sub += L(" · \(w.count) sessões", " · \(w.count) sessions") }
            } else {
                sub = "$ npm test · \(Self.duration(t))"
            }
            // A new spinner verb every few seconds, starting somewhere different each prompt.
            let seed = Int(working.first?.workStart ?? 0) % SpinnerVerbs.all.count
            let verb = SpinnerVerbs.all[(seed + Int(t / 3.2) * 11) % SpinnerVerbs.all.count]  // 11 is coprime with the count, so every verb comes up
            return Scene(mood: .working, t: t, title: verb + dots, subtitle: sub)
        case .done:
            var sub = L("Tudo pronto", "All set")
            if let s = done.max(by: { $0.since < $1.since }), !isPreview {
                // A peek at Claude's answer; the time it took if there's no text to show.
                if let reply = detailInfo().0?.lastText, let first = Self.firstSentence(reply) {
                    sub = first
                } else if s.workStart > 0, s.since > s.workStart {
                    sub = L("Terminou em ", "Finished in ") + Self.duration(s.since - s.workStart)
                }
            }
            return Scene(mood: .done, t: t, title: L("Feito!", "Done!"), subtitle: sub)
        }
    }

    static func label(for tool: String, detail: String = "") -> String {
        let d = short(detail, 46)
        switch tool {
        case "": return L("Pensando", "Thinking")
        case "Bash": return d.isEmpty ? L("Rodando um comando", "Running a command") : "$ " + d
        case "BashOutput", "KillShell": return L("Rodando um comando", "Running a command")
        case "Edit", "MultiEdit", "Write", "NotebookEdit": return d.isEmpty ? L("Editando arquivos", "Editing files") : L("Editando ", "Editing ") + d
        case "Read": return d.isEmpty ? L("Lendo arquivos", "Reading files") : L("Lendo ", "Reading ") + d
        case "Grep", "Glob", "LS": return d.isEmpty ? L("Buscando no código", "Searching the code") : L("Buscando “\(d)”", "Searching “\(d)”")
        case "WebFetch": return d.isEmpty ? L("Navegando na web", "Browsing the web") : L("Abrindo ", "Opening ") + d
        case "WebSearch": return d.isEmpty ? L("Pesquisando na web", "Searching the web") : L("Pesquisando “\(d)”", "Searching “\(d)”")
        case "Task", "Agent": return d.isEmpty ? L("Rodando um subagente", "Running a subagent") : L("Subagente: ", "Subagent: ") + d
        case "TodoWrite": return L("Planejando", "Planning")
        default: return tool.hasPrefix("mcp__") ? L("Usando uma ferramenta", "Using a tool") : tool
        }
    }

    static func short(_ s: String, _ n: Int) -> String { s.count > n ? String(s.prefix(n - 1)) + "…" : s }

    /// First sentence of a reply, without markdown, short enough for the bar.
    static func firstSentence(_ text: String) -> String? {
        // First line of prose: skip code blocks, headings and table rows.
        var inCode = false, line = ""
        for raw in text.components(separatedBy: "\n") {
            let l = raw.trimmingCharacters(in: .whitespaces)
            if l.hasPrefix("```") { inCode.toggle(); continue }
            if inCode || l.isEmpty || l.hasPrefix("#") || l.hasPrefix("|") { continue }
            line = l
            break
        }
        for junk in ["**", "__", "`", "#"] { line = line.replacingOccurrences(of: junk, with: "") }
        while let f = line.first, "-*>• ".contains(f) { line.removeFirst() }
        // Markdown links: keep the text, drop the URL.
        line = line.replacingOccurrences(of: #"\[([^\]]*)\]\([^)]*\)"#, with: "$1", options: .regularExpression)
        if let r = line.range(of: #"[.!?](\s|$)"#, options: .regularExpression) { line = String(line[..<r.lowerBound]) + String(line[r.lowerBound]) }
        line = line.trimmingCharacters(in: .whitespaces)
        return line.isEmpty ? nil : short(line, 70)
    }

    static func duration(_ s: Double) -> String {
        let s = Int(max(0, s))
        if s < 60 { return "\(s)s" }
        if s < 3600 { return "\(s / 60)m \(s % 60)s" }
        return "\(s / 3600)h \(s % 3600 / 60)m"
    }
}

// MARK: - Spinner verbs (the playful words Claude Code shows while it works)

enum SpinnerVerbs {
    // Words of similar width, so the subtitle column stays tight (it sits after the widest one).
    static var all: [String] { Lang.pt ? pt : en }
    static let pt = [
        "Forjando", "Matutando", "Cozinhando", "Tramando", "Rabiscando", "Maquinando", "Bolando",
        "Garimpando", "Lapidando", "Ruminando", "Tricotando", "Cogitando", "Claudeando", "Fuçando",
        "Esculpindo", "Ponderando", "Burilando", "Martelando", "Costurando", "Pensando", "Marinando",
        "Remexendo", "Fermentando", "Arquitetando", "Destrinchando", "Engenhando", "Peneirando", "Moldando",
    ]
    // Same count (28, coprime with 11) so every verb still comes up.
    static let en = [
        "Forging", "Pondering", "Cooking", "Plotting", "Scribbling", "Brewing", "Scheming",
        "Mining", "Polishing", "Mulling", "Knitting", "Musing", "Clauding", "Tinkering",
        "Sculpting", "Weighing", "Honing", "Hammering", "Stitching", "Thinking", "Marinating",
        "Stirring", "Fermenting", "Architecting", "Untangling", "Engineering", "Sifting", "Molding",
    ]
}

// MARK: - Views

final class MascotView: NSView {
    let model: StatusModel
    let compact: Bool
    var onTap: (() -> Void)?
    var onLongPress: (() -> Void)?
    private var swallowTap = false
    /// Width the full bar needs to show all of its text.
    func neededWidth() -> CGFloat {
        if showingDetails {
            let (d, l) = model.detailInfo()
            return DetailsRenderer.neededWidth(details: d, limits: l)
        }
        return Renderer.neededWidth(model.scene()) + minisWidth
    }

    /// Full bar only: show model / context / usage instead of the status text.
    var detailsUntil: Double = 0
    var showingDetails: Bool { !compact && CACurrentMediaTime() < detailsUntil }
    /// Tap: Claudinho ⇄ details (model, context, usage limits). Stays until the next tap.
    func toggleDetails() {
        detailsUntil = showingDetails ? 0 : .greatestFiniteMagnitude
        needsDisplay = true
    }

    init(model: StatusModel, compact: Bool) {
        self.model = model
        self.compact = compact
        super.init(frame: NSRect(x: 0, y: 0, width: compact ? 46 : MascotView.fullWidth, height: 30))
        wantsLayer = true
        let tap = NSClickGestureRecognizer(target: self, action: #selector(tapped(_:)))
        tap.allowedTouchTypes = .direct
        addGestureRecognizer(tap)
        let hold = NSPressGestureRecognizer(target: self, action: #selector(held(_:)))
        hold.allowedTouchTypes = .direct
        hold.minimumPressDuration = 0.45
        addGestureRecognizer(hold)
    }
    required init?(coder: NSCoder) { fatalError() }

    /// What is left of the 940 pt the Touch Bar gives the app once the system-size controls are in.
    static let fullWidth: CGFloat = 300   // starting size; BarView sizes it to its text
    override var isFlipped: Bool { true }
    override var intrinsicContentSize: NSSize { NSSize(width: compact ? 46 : Self.fullWidth, height: 30) }

    var onTapSession: ((String) -> Void)?
    static let miniWidth: CGFloat = 40
    private var minisWidth: CGFloat { compact ? 0 : CGFloat(model.miniSessions.count) * Self.miniWidth }

    @objc private func tapped(_ g: NSClickGestureRecognizer) {
        if swallowTap { swallowTap = false; return }   // the finger-up that ended a long press
        let minis = compact ? [] : model.miniSessions
        let x = g.location(in: self).x, x0 = bounds.width - minisWidth
        if !minis.isEmpty, x >= x0 {
            let i = min(minis.count - 1, Int((x - x0) / Self.miniWidth))
            onTapSession?(minis[i].id)
            return
        }
        onTap?()
    }

    /// Small mascots at the right end, one per session, each in its own mood. The one the
    /// text is about gets a little underline. Tap one to jump to that session.
    private func drawMinis(_ c: CGContext) {
        let minis = model.miniSessions
        guard !minis.isEmpty else { return }
        let x0 = bounds.width - minisWidth
        let t = CACurrentMediaTime()
        let focus = model.focusSession?.id
        for (i, m) in minis.enumerated() {
            let r = NSRect(x: x0 + CGFloat(i) * Self.miniWidth, y: 2, width: Self.miniWidth, height: bounds.height - 6)
            let seed = Double(abs(m.id.hashValue % 1000)) / 100        // so they don't all move in sync
            Renderer.draw(c, bounds: r.insetBy(dx: 4, dy: 0), scene: Scene(mood: m.mood, t: t + seed, title: "", subtitle: ""), compact: true)
            if m.id == focus {
                c.setFillColor(CGColor(srgbRed: 0.85, green: 0.47, blue: 0.34, alpha: 1))
                c.fill(CGRect(x: r.minX + 12, y: bounds.height - 2.5, width: r.width - 24, height: 2))
            }
        }
    }

    @objc private func held(_ g: NSPressGestureRecognizer) {
        guard g.state == .began else { return }
        swallowTap = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in self?.swallowTap = false }
        onLongPress?()
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let c = NSGraphicsContext.current?.cgContext else { return }
        if showingDetails {
            Renderer.draw(c, bounds: NSRect(x: 0, y: 0, width: 46, height: bounds.height), scene: model.scene(), compact: true)
            let (d, l) = model.detailInfo()
            DetailsRenderer.draw(c, bounds: bounds, details: d, limits: l)
        } else {
            let main = NSRect(x: 0, y: 0, width: bounds.width - minisWidth, height: bounds.height)
            Renderer.draw(c, bounds: main, scene: model.scene(), compact: compact)
            if !compact, Settings.on(Settings.usageBar), let pct = model.detailInfo().1?.fiveHour { drawUsageBar(c, pct / 100, maxX: main.maxX) }
            if !compact { drawMinis(c) }
        }
    }

    /// A thin bar along the bottom of the text: how much of the 5-hour plan limit is used.
    private func drawUsageBar(_ c: CGContext, _ pct: Double, maxX: CGFloat) {
        let x0 = Renderer.textX(height: bounds.height), w = maxX - x0 - 8
        guard w > 20 else { return }
        let y = bounds.height - 2.5
        c.setFillColor(CGColor(gray: 1, alpha: 0.12))
        c.fill(CGRect(x: x0, y: y, width: w, height: 1.5))
        let p = min(1, max(0, pct))
        let col: CGColor = p < 0.6 ? CGColor(srgbRed: 0.55, green: 0.82, blue: 0.49, alpha: 0.9)
            : p < 0.85 ? CGColor(srgbRed: 0.95, green: 0.76, blue: 0.31, alpha: 0.9)
            : CGColor(srgbRed: 0.91, green: 0.40, blue: 0.36, alpha: 0.9)
        c.setFillColor(col)
        c.fill(CGRect(x: x0, y: y, width: max(1.5, w * CGFloat(p)), height: 1.5))
    }
}

/// The whole app area: the mascot on the left gets as much room as its text needs, and the
/// buttons on the right shrink (down to minButton) or grow (up to the system size) to fill the rest.
final class BarView: NSView {
    static let width: CGFloat = 994   // presented full-width, this Touch Bar is 1004 pt
    static let gap: CGFloat = 8
    let mascot: MascotView
    let controls: ControlsView
    let approval: ApprovalView
    private var mascotWidth: CGFloat = -1
    private var asking = false

    init(mascot: MascotView, controls: ControlsView, approval: ApprovalView) {
        self.mascot = mascot
        self.controls = controls
        self.approval = approval
        super.init(frame: NSRect(x: 0, y: 0, width: Self.width, height: 30))
        addSubview(mascot)
        addSubview(controls)
        addSubview(approval)
        approval.isHidden = true
        widthAnchor.constraint(equalToConstant: Self.width).isActive = true
        update()
    }
    required init?(coder: NSCoder) { fatalError() }
    override var intrinsicContentSize: NSSize { NSSize(width: Self.width, height: 30) }

    func update() {
        // A permission request: Permitir / Negar / Ver take the place of the system controls.
        let ask = mascot.model.request != nil
        if ask != asking {
            asking = ask
            approval.isHidden = !ask
            controls.isHidden = ask
            mascotWidth = -1
        }
        if ask {
            let aw = ApprovalView.width
            let mw = Self.width - aw - Self.gap
            guard mw != mascotWidth else { return }
            mascotWidth = mw
            mascot.frame = NSRect(x: 0, y: 0, width: mw, height: 30)
            approval.frame = NSRect(x: Self.width - aw, y: 0, width: aw, height: 30)
            return
        }
        // Round up to steps of 24 pt so the buttons don't twitch as a timer ticks over.
        let need = ceil(mascot.neededWidth() / 24) * 24
        let maxMascot = Self.width - ControlsView.width(forButton: ControlsView.minButton) - Self.gap
        let m = min(max(need, 150), maxMascot)
        let b = min(ControlsView.maxButton, max(ControlsView.minButton,
                    floor((Self.width - m - Self.gap - ControlsView.gaps) / 8)))
        controls.setButtonWidth(b)
        let cw = ControlsView.width(forButton: b)
        let mw = Self.width - cw - Self.gap   // any spare room goes to the mascot
        guard mw != mascotWidth else { return }
        mascotWidth = mw
        mascot.frame = NSRect(x: 0, y: 0, width: mw, height: 30)
        controls.frame = NSRect(x: Self.width - cw, y: 0, width: cw, height: 30)
    }
}

// MARK: - App

final class AppDelegate: NSObject, NSApplicationDelegate, NSTouchBarDelegate, NSMenuDelegate {
    let model = StatusModel()
    let trayId = NSTouchBarItem.Identifier("com.touchbarclaude.tray")
    let mainId = NSTouchBarItem.Identifier("com.touchbarclaude.main")
    var controlsView: ControlsView!
    var barView: BarView!
    var windowController: AppWindowController!

    @objc func openWindow() { windowController.show() }

    /// Opened by ClaudinhoWatcher along with Claude: start quietly, without the window. macOS
    /// can send a "reopen" some time after such a launch; it isn't you asking, because the app
    /// wasn't brought to the front. Opening it from Spotlight or Raycast brings it to the front.
    private let launchedInBackground = CommandLine.arguments.contains("--background")

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if launchedInBackground, !NSApp.isActive { return false }
        openWindow()
        return false
    }
    var bar: NSTouchBar!
    var trayView: MascotView!
    var fullView: MascotView!
    var statusItem: NSStatusItem!
    var menuBar: MenuBarController!
    var timer: Timer?
    let statusLine = NSMenuItem(title: "", action: nil, keyEquivalent: "")

    /// Bring the bar back on every status change, Ready included. Closing it with ✕ (or Hide)
    /// still works: it stays closed until Claude's status next changes.
    var keepShowing: Bool {
        get { UserDefaults.standard.object(forKey: "keepShowing") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "keepShowing") }
    }
    let keepItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    let nextHolidayItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    /// While any screenshot UI is on screen (⌘⇧3 thumbnail, ⌘⇧4 crosshair, ⌘⇧5 toolbar, ⌘⇧6),
    /// the bar steps aside so the Touch Bar shows the screenshot controls (Cancel, Options...).
    private var steppedAside = false
    private var lastScreenshotCheck = 0.0
    private static let screenshotApps: Set<String> = ["com.apple.screencaptureui", "com.apple.screencapture", "com.apple.Screenshot"]

    /// Checks window owners only (no window titles or contents, so no Screen Recording permission).
    private static func screenshotOnScreen() -> Bool {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return false }
        return list.contains { w in
            let name = (w[kCGWindowOwnerName as String] as? String ?? "").lowercased()
            if name.contains("screencapture") || name == "screenshot" { return true }
            guard let pid = w[kCGWindowOwnerPID as String] as? pid_t else { return false }
            return screenshotApps.contains(NSRunningApplication(processIdentifier: pid)?.bundleIdentifier ?? "")
        }
    }

    private func checkScreenshot() {
        let now = CACurrentMediaTime()
        guard now - lastScreenshotCheck > 0.4 else { return }
        lastScreenshotCheck = now
        let on = Self.screenshotOnScreen()
        if on, !steppedAside {
            steppedAside = true
            PrivateTouchBar.minimize(bar)
        } else if !on, steppedAside {
            steppedAside = false
            if keepShowing { showBar() }
        }
    }

    var autoShow: Bool {
        get { UserDefaults.standard.object(forKey: "autoShow") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "autoShow") }
    }

    func applicationDidFinishLaunching(_ n: Notification) {
        let titleFont = NSFont.systemFont(ofSize: 14, weight: .semibold)
        Renderer.workingTitleWidth = (SpinnerVerbs.pt + SpinnerVerbs.en)
            .map { NSAttributedString(string: $0 + "...", attributes: [.font: titleFont]).size().width }
            .max() ?? 82
        fullView = MascotView(model: model, compact: false)
        trayView = MascotView(model: model, compact: true)
        trayView.widthAnchor.constraint(equalToConstant: 46).isActive = true
        // Tray: tap jumps to the app running Claude; long-press opens the bar on the details.
        trayView.onTap = { [weak self] in self?.showBar() }
        trayView.onLongPress = { [weak self] in
            self?.showBar()
            self?.fullView.detailsUntil = CACurrentMediaTime() + 15
        }
        fullView.onTap = { [weak self] in self?.handleTap() }
        fullView.onLongPress = { [weak self] in self?.fullView.toggleDetails() }

        bar = NSTouchBar()
        bar.delegate = self
        controlsView = ControlsView()
        let approval = ApprovalView { [weak self] v in self?.model.answer(v) }
        barView = BarView(mascot: fullView, controls: controlsView, approval: approval)
        fullView.onTapSession = { [weak self] id in self?.model.activate(session: id) }
        Self.syncApproveFlag()
        bar.defaultItemIdentifiers = [mainId]

        let tray = NSCustomTouchBarItem(identifier: trayId)
        tray.view = trayView
        PrivateTouchBar.addSystemTrayItem(tray)
        PrivateTouchBar.setControlStripPresence(trayId, Settings.on(Settings.touchBar))
        PrivateTouchBar.showCloseBox(false)   // no ✕: hide the bar from the menu bar icon instead

        setupMenuBar()
        SystemControls.requestAccessIfNeeded()

        AppWindowController.followTheme()
        windowController = AppWindowController(model: model, actions: WindowActions(
            dance: { [weak self] in self?.showBar(); self?.model.dance() },
            previewHoliday: { [weak self] in self?.previewNextHoliday() },
            preview: { [weak self] k in
                self?.showBar()
                switch k {
                case .coffee: self?.model.startSpecial(.coffee, 8, L("Hora do café ☕", "Coffee time ☕"), L("Bora uma pausa?", "Time for a break?"))
                case .lunch: self?.model.startSpecial(.lunch, 8, L("Hora do almoço 🍽️", "Lunch time 🍽️"), L("Saco vazio não para em pé", "Can't code on an empty stomach"))
                case .charge: self?.model.startSpecial(.charge, 3.6, L("Nham! ⚡", "Yum! ⚡"), L("Carregando", "Charging"))
                case .facepalm: self?.model.startSpecial(.facepalm, 3.2, L("Ops!", "Oops!"), L("Falhou: Exit code 1", "Failed: Exit code 1"), alert: true)
                }
            },
            approveChanged: { Self.syncApproveFlag() },
            touchBarChanged: { [weak self] in self?.applyTouchBar() },
            play: { [weak self] item in
                self?.showBar()
                // Long enough to see the whole thing (at least 6 s, at most 12 s).
                self?.model.show(for: min(12, max(6, item.loop))) { t in item.make(t.truncatingRemainder(dividingBy: item.loop)) }
            }))

        StatsStore.shared.onUpdate = { [weak self] s in self?.checkAchievements(s) }
        model.onAchievementCheck = { [weak self] in self?.checkAchievements(StatsStore.shared.stats) }
        StatsStore.shared.start()
        WeatherStore.shared.start()
        MusicStore.shared.start()

        model.onMoodChange = { [weak self] m in
            guard let self, !self.steppedAside else { return }
            if self.keepShowing || (self.autoShow && m != .idle) { self.showBar() }
        }
        model.tick()
        showBar()

        // 15 frames a second on the Touch Bar (7.5 when calm): smooth enough, a fraction of the CPU.
        timer = Timer(timeInterval: 1.0 / 15, repeats: true) { [weak self] _ in self?.frame() }
        RunLoop.main.add(timer!, forMode: .common)

        // Keep the watcher's LaunchAgent pointing at wherever this copy of the app lives.
        if UserDefaults.standard.bool(forKey: Settings.followClaude), !ClaudeWatcher.isCurrent { ClaudeWatcher.set(true) }
        // "Abrir e fechar com o Claude": quit when the Claude app quits. ClaudinhoWatcher
        // (a tiny login item) opens Claudinho again when Claude opens.
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main) { n in
            let app = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            if app?.bundleIdentifier == Settings.claudeBundle, UserDefaults.standard.bool(forKey: Settings.followClaude) {
                NSApp.terminate(nil)
            }
        }
    }

    private var barTick = 0
    private var barBlink = false
    private func frame() {
        model.tick()
        checkScreenshot()
        barTick += 1
        if model.isStill {
            // Still (Ready): redraw only when the eyes open or shut, plus once a second.
            let b = model.stillBlinking
            guard b != barBlink || barTick % 15 == 0 else { return }
            barBlink = b
        } else {
            // Calm otherwise (a few seconds after Done...): every other frame.
            guard barTick % 2 == 0 || !model.isCalm else { return }
        }
        barView.update()   // sizes the bar to its text (Permitir / Negar take over when asked)
        // Only redraw what the Touch Bar is actually showing (no window = not on screen).
        if fullView.window?.isVisible == true { fullView.needsDisplay = true }
        if trayView.window?.isVisible == true { trayView.needsDisplay = true }
    }

    // One tap: Claudinho ⇄ usage limits (details). Two taps: jump to the Claude session.
    // 5 fast taps: dance. A tap waits a moment to see whether more are coming.
    private var tapCount = 0
    private var pendingTap: DispatchWorkItem?

    private func handleTap() {
        pendingTap?.cancel()
        if model.isDancing {          // already dancing: every tap switches to the next dance
            tapCount = 0
            model.dance()
            return
        }
        tapCount += 1
        if tapCount >= 5 {
            tapCount = 0
            model.dance()
            return
        }
        let w = DispatchWorkItem { [weak self] in
            guard let self else { return }
            switch self.tapCount {
            case 1: self.fullView.toggleDetails(); self.barView.update()   // resize at once
            case 2, 3, 4: self.model.activateFocusApp()
            default: break
            }
            self.tapCount = 0
        }
        pendingTap = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: w)
    }

    /// New achievements: the mascot dances and shows it, one at a time.
    private func checkAchievements(_ s: UsageStats) {
        guard StatsStore.shared.loaded else { return }
        if Holiday.isMyBirthday(), s.promptsToday > 0 { UserDefaults.standard.set(true, forKey: "ach.birthday") }
        // Level up: dance and show it (the first time just remembers the level).
        let level = Progression.level(Progression.xp(s))
        let last = UserDefaults.standard.integer(forKey: "pet.level")
        UserDefaults.standard.set(level, forKey: "pet.level")
        if last > 0, level > last {
            showBar()
            model.dance(greeting: Holiday(title: L("Subiu de nível! ⭐", "Level up! ⭐"), subtitle: L("Nível ", "Level ") + "\(level) · \(Progression.title(level))"))
        }
        for (i, a) in Achievements.evaluate(s).enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 9 + (level > last && last > 0 ? 9 : 0)) { [weak self] in
                self?.showBar()
                self?.model.dance(greeting: Holiday(title: L("Conquista! ", "Achievement! ") + "\(a.emoji) \(a.title)", subtitle: a.detail))
            }
        }
        NotificationCenter.default.post(name: .statsChanged, object: nil)
    }

    /// The hook only waits for the Touch Bar when this file exists (option on, app running).
    static func syncApproveFlag() {
        let url = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude/claudebar/approve-on")
        if Settings.on(Settings.approve) {
            FileManager.default.createFile(atPath: url.path, contents: Data())
        } else {
            try? FileManager.default.removeItem(at: url)
        }
    }

    func applicationWillTerminate(_ n: Notification) {
        try? FileManager.default.removeItem(at: FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude/claudebar/approve-on"))
    }

    /// The Touch Bar is one of the places the Claudinho lives (a feature you can turn off).
    @objc func showBar() {
        guard Settings.on(Settings.touchBar), TouchBarPresence.hasTouchBar else { return }
        PrivateTouchBar.present(bar, trayId: trayId)
    }

    func applyTouchBar() {
        let on = Settings.on(Settings.touchBar)
        PrivateTouchBar.setControlStripPresence(trayId, on)
        if on { showBar() } else { PrivateTouchBar.minimize(bar) }
    }
    @objc func hideBar() { PrivateTouchBar.minimize(bar) }

    @objc private func toggleKeep(_ sender: NSMenuItem) {
        keepShowing.toggle()
        sender.state = keepShowing ? .on : .off
        if keepShowing { showBar() }
    }

    func touchBar(_ touchBar: NSTouchBar, makeItemForIdentifier id: NSTouchBarItem.Identifier) -> NSTouchBarItem? {
        let item = NSCustomTouchBarItem(identifier: id)
        switch id {
        case mainId: item.view = barView
        default: return nil
        }
        return item
    }

    // MARK: Menu bar

    private func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.image = Self.menuIcon()
        let menu = NSMenu()
        menu.delegate = self
        fillMenu(menu)
        // Left click: the pocket Touch Bar; right click: this menu. The icon is the live Claudinho.
        menuBar = MenuBarController(item: statusItem, menu: menu, model: model,
                                    answer: { [weak self] v in self?.model.answer(v) },
                                    openApp: { [weak self] in self?.openWindow() })
    }

    /// Menu language it was last filled in, so it can be refilled after a change.
    private var menuIsPT: Bool?

    private func fillMenu(_ menu: NSMenu) {
        menu.removeAllItems()
        menuIsPT = Lang.pt
        statusLine.isEnabled = false
        menu.addItem(statusLine)
        menu.addItem(.separator())
        menu.addItem(withTitle: L("Abrir Claudinho…", "Open Claudinho…"), action: #selector(openWindow), keyEquivalent: "o").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: L("Mostrar na Touch Bar", "Show on Touch Bar"), action: #selector(showBar), keyEquivalent: "").target = self
        menu.addItem(withTitle: L("Esconder da Touch Bar", "Hide from Touch Bar"), action: #selector(hideBar), keyEquivalent: "").target = self
        keepItem.title = L("Manter na Touch Bar", "Keep on Touch Bar")
        keepItem.action = #selector(toggleKeep(_:))
        keepItem.target = self
        keepItem.state = keepShowing ? .on : .off
        menu.addItem(keepItem)
        let auto = menu.addItem(withTitle: L("Aparecer quando o status mudar", "Show when the status changes"), action: #selector(toggleAuto(_:)), keyEquivalent: "")
        auto.target = self
        auto.state = autoShow ? .on : .off
        menu.addItem(.separator())
        let previewMenu = NSMenu()
        for (title, m) in [(L("Pronto", "Ready"), Mood.idle), (L("Trabalhando", "Working"), .working), (L("Precisa de você", "Needs you"), .waiting), (L("Feito + bandeira", "Done + flag"), .done)] {
            let it = previewMenu.addItem(withTitle: title, action: #selector(preview(_:)), keyEquivalent: "")
            it.target = self
            it.representedObject = m.rawValue
        }
        let danceItem = previewMenu.addItem(withTitle: L("Dancinha 🕺", "Little dance 🕺"), action: #selector(previewDance), keyEquivalent: "")
        danceItem.target = self
        nextHolidayItem.title = L("Próxima data especial", "Next special day")
        nextHolidayItem.action = #selector(previewNextHoliday)
        nextHolidayItem.target = self
        previewMenu.addItem(nextHolidayItem)
        let p = menu.addItem(withTitle: L("Prévia da animação", "Animation preview"), action: nil, keyEquivalent: "")
        menu.setSubmenu(previewMenu, for: p)
        menu.addItem(.separator())
        menu.addItem(withTitle: L("Editar aniversários…", "Edit birthdays…"), action: #selector(editBirthdays), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: L("Sair do Claudinho", "Quit Claudinho"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    }

    func menuWillOpen(_ menu: NSMenu) {
        if menuIsPT != Lang.pt { fillMenu(menu) }
        let s = model.scene()
        statusLine.title = "\(s.title.trimmingCharacters(in: CharacterSet(charactersIn: "."))) — \(s.subtitle)"
        keepItem.state = keepShowing ? .on : .off
        if let n = Holiday.next() {
            let f = DateFormatter()
            f.dateFormat = Lang.pt ? "dd/MM" : "MM/dd"
            nextHolidayItem.title = L("Próxima data: ", "Next: ") + "\(n.holiday.title) (\(f.string(from: n.date)))"
        }
    }

    @objc private func toggleAuto(_ sender: NSMenuItem) {
        autoShow.toggle()
        sender.state = autoShow ? .on : .off
    }

    @objc func previewNextHoliday() {
        showBar()
        model.dance(greeting: Holiday.next()?.holiday)
    }

    @objc private func editBirthdays() {
        let url = Holiday.birthdaysFile
        if !FileManager.default.fileExists(atPath: url.path) {
            let header = L("# Aniversários do Claudinho\n# Um por linha:  DD/MM Nome, parentesco\n# Use \"eu\" como nome para o seu aniversário.\n\n",
                           "# Claudinho birthdays\n# One per line:  DD/MM Name, relation   (day first, then month)\n# Use \"me\" as the name for your own birthday.\n\n")
            try? header.write(to: url, atomically: true, encoding: .utf8)
        }
        NSWorkspace.shared.open([url], withApplicationAt: URL(fileURLWithPath: "/System/Applications/TextEdit.app"),
                                configuration: NSWorkspace.OpenConfiguration())
    }

    @objc private func previewDance() {
        showBar()
        model.dance()
    }

    @objc private func preview(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let m = Mood(rawValue: raw) else { return }
        showBar()
        model.startPreview(m)
    }

    private static func menuIcon() -> NSImage {
        let img = NSImage(size: NSSize(width: 26, height: 18), flipped: true) { r in
            guard let c = NSGraphicsContext.current?.cgContext else { return false }
            Renderer.draw(c, bounds: r.insetBy(dx: 0, dy: 0), scene: Scene(mood: .idle, t: 0, title: "", subtitle: ""), compact: true)
            return true
        }
        return img
    }
}

// `Claudinho --version` style CLI flags are not needed; just run the app.
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
