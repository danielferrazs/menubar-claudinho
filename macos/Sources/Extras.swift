import ServiceManagement
import AppKit
import Foundation
import IOKit.ps
import QuartzCore

/// On/off switches (Ajustes in the app window). All default to on.
enum Settings {
    static let touchBar = "touchBar"          // show the Claudinho on the Touch Bar (Macs that have one)
    static let keepShowing = "keepShowing"
    static let autoShow = "autoShow"
    static let autoDance = "autoDance"        // dance on its own on special days
    static let breaks = "breaks"              // coffee and lunch reminders
    static let sleep = "sleep"                // doze off when idle for a while
    static let battery = "battery"            // react to low battery and the charger
    static let errors = "errors"              // facepalm when a command fails
    static let approve = "approveOnBar"       // allow / deny permission requests on the Touch Bar
    static let usageBar = "usageBar"          // thin plan-usage bar under the text
    static let minis = "minis"                // one small mascot per session
    static let pet = "pet"                    // gets sad and hungry without prompts (Tamagotchi)
    static let weather = "weather"            // umbrella, sunglasses, scarf from the weather
    static let music = "music"                // bobs along to Spotify / Apple Music
    static let surprises = "surprises"        // little random moments while idle

    static let followClaude = "followClaude"  // open and close together with the Claude app (default off)
    static let claudeBundle = "com.anthropic.claudefordesktop"
    static var claudeRunning: Bool { !NSRunningApplication.runningApplications(withBundleIdentifier: claudeBundle).isEmpty }

    static func on(_ key: String) -> Bool { UserDefaults.standard.object(forKey: key) as? Bool ?? true }
    static func set(_ key: String, _ v: Bool) { UserDefaults.standard.set(v, forKey: key) }
}

/// Language of every text the app shows: Portuguese or English.
/// The "language" setting is "auto" (follow the system), "pt" or "en".
enum Lang {
    static let key = "language"

    static var choice: String { UserDefaults.standard.string(forKey: key) ?? "auto" }

    /// True when texts should be in Portuguese.
    static var pt: Bool {
        switch choice {
        case "pt": return true
        case "en": return false
        default: return (Locale.preferredLanguages.first ?? "en").lowercased().hasPrefix("pt")
        }
    }

    /// Locale for numbers and dates in the chosen language.
    static var locale: Locale { Locale(identifier: pt ? "pt_BR" : "en_US") }

    /// The system region (decides which special days to celebrate), e.g. "BR" or "US".
    static var region: String {
        if let r = ProcessInfo.processInfo.environment["CLAUDINHO_REGION"], !r.isEmpty { return r }   // for testing
        return Locale.current.region?.identifier ?? ""
    }

    static func set(_ v: String) {
        UserDefaults.standard.set(v, forKey: key)
        NotificationCenter.default.post(name: changed, object: nil)
    }

    static let changed = Notification.Name("claudinho.languageChanged")
}

/// The text in the current language: L("Pronto", "Ready").
func L(_ pt: String, _ en: String) -> String { Lang.pt ? pt : en }

enum Battery {
    struct State { var level: Int; var charging: Bool; var plugged: Bool }

    static func read() -> State? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for ps in list {
            guard let d = IOPSGetPowerSourceDescription(info, ps)?.takeUnretainedValue() as? [String: Any],
                  d[kIOPSTypeKey] as? String == kIOPSInternalBatteryType else { continue }
            let cur = d[kIOPSCurrentCapacityKey] as? Int ?? 0
            let maxCap = max(1, d[kIOPSMaxCapacityKey] as? Int ?? 100)
            return State(level: cur * 100 / maxCap,
                         charging: d[kIOPSIsChargingKey] as? Bool ?? false,
                         plugged: (d[kIOPSPowerSourceStateKey] as? String) == kIOPSACPowerValue)
        }
        return nil
    }
}

/// Failed tool calls, written by the hook (PostToolUseFailure): ~/.claude/claudebar/errors/<session>
/// with the time on line 1 and the first line of the error on line 2.
enum ToolErrors {
    static let dir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude/claudebar/errors")

    /// The newest error since `after` (epoch seconds), if any.
    static func newest(after: Double) -> (at: Double, message: String)? {
        guard let files = try? FileManager.default.contentsOfDirectory(atPath: dir.path) else { return nil }
        var best: (Double, String)?
        for f in files where !f.hasPrefix(".") && !f.hasSuffix(".tmp") {
            guard let s = try? String(contentsOf: dir.appendingPathComponent(f), encoding: .utf8) else { continue }
            let lines = s.components(separatedBy: "\n")
            guard let at = Double(lines.first ?? ""), at > after else { continue }
            if best == nil || at > best!.0 { best = (at, lines.count > 1 ? lines[1] : "") }
        }
        return best
    }
}

extension Notification.Name {
    static let statsChanged = Notification.Name("touchbarclaude.statsChanged")
}

/// "Sem limite de uso": from the hook (StopFailure with error rate_limit, file ~/.claude/claudebar/limit)
/// or from the status line data (CLI) when a window is at 100%. Gives the reset time when it can.
enum UsageLimit {
    static let file = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude/claudebar/limit")

    private static var cache: (at: Double, value: (until: Date?, week: Bool)?)?

    /// nil = not limited. `until` = when it comes back, if known. (Checked at most every 2 s.)
    static func current(_ limits: Limits?) -> (until: Date?, week: Bool)? {
        let t = CACurrentMediaTime()
        if let c = cache, t - c.at < 2 { return c.value }
        let v = compute(limits)
        cache = (t, v)
        return v
    }

    private static func compute(_ limits: Limits?) -> (until: Date?, week: Bool)? {
        let now = Date()
        // Status line (exact reset times; only the CLI runs it).
        if let l = limits {
            if let w = l.week, w >= 99.5, let r = l.weekReset, r > now.timeIntervalSince1970 { return (Date(timeIntervalSince1970: r), true) }
            if let f = l.fiveHour, f >= 99.5, let r = l.fiveReset, r > now.timeIntervalSince1970 { return (Date(timeIntervalSince1970: r), false) }
        }
        // The hook's note about the last rate-limit error.
        guard let s = try? String(contentsOf: file, encoding: .utf8) else { return nil }
        let lines = s.components(separatedBy: "\n")
        guard let at = Double(lines.first ?? "") else { return nil }
        let hitAt = Date(timeIntervalSince1970: at)
        let text = lines.dropFirst().joined(separator: " ")
        let week = text.lowercased().contains("week") || text.lowercased().contains("seman")
        if let r = limits?.fiveReset, r > at, !week { return finish(Date(timeIntervalSince1970: r), week) }
        if let until = resetTime(in: text, after: hitAt) { return finish(until, week) }
        // No time in the message: assume it lasts at most 5 hours.
        return now.timeIntervalSince(hitAt) < 5 * 3600 ? (nil, week) : clear()
    }

    private static func finish(_ until: Date, _ week: Bool) -> (until: Date?, week: Bool)? {
        until > Date() ? (until, week) : clear()
    }

    private static func clear() -> (until: Date?, week: Bool)? {
        try? FileManager.default.removeItem(at: file)
        return nil
    }

    /// Finds "reset(s) (at) 7pm", "5:30 PM", "às 19h", "17:00", or "in 2 hours / 30 minutes".
    static func resetTime(in text: String, after: Date) -> Date? {
        let t = text.lowercased()
        if let m = t.range(of: #"in (\d+) (hour|hora)s?"#, options: .regularExpression),
           let n = Int(t[m].filter(\.isNumber)) { return after.addingTimeInterval(Double(n) * 3600) }
        if let m = t.range(of: #"in (\d+) (minute|minuto)s?"#, options: .regularExpression),
           let n = Int(t[m].filter(\.isNumber)) { return after.addingTimeInterval(Double(n) * 60) }
        guard let r = t.range(of: #"(reset|volta|renova)[^0-9]{0,20}(\d{1,2})(?::(\d{2}))?\s*(am|pm|h)?"#, options: .regularExpression) else { return nil }
        let part = String(t[r])
        guard let tm = part.range(of: #"(\d{1,2})(?::(\d{2}))?\s*(am|pm|h)?$"#, options: .regularExpression) else { return nil }
        let clock = String(part[tm])
        let nums = clock.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
        guard var h = nums.first, h <= 23 else { return nil }
        let min = nums.count > 1 ? nums[1] : 0
        if clock.hasSuffix("pm"), h < 12 { h += 12 }
        if clock.hasSuffix("am"), h == 12 { h = 0 }
        let cal = Calendar.current
        var d = cal.date(bySettingHour: h, minute: min, second: 0, of: after) ?? after
        if d <= after { d = cal.date(byAdding: .day, value: 1, to: d) ?? d }
        return d
    }

    /// "Volta em 2h13min", "Volta em 25min", "Volta em 2d 4h".
    static func backIn(_ until: Date?) -> String {
        guard let until else { return L("Volta em breve", "Back soon") }
        let s = max(60, Int(until.timeIntervalSinceNow))
        let d = s / 86400, h = s % 86400 / 3600, m = s % 3600 / 60
        if d > 0 { return L("Volta em ", "Back in ") + "\(d)d \(h)h" }
        if h > 0 { return L("Volta em ", "Back in ") + "\(h)h\(String(format: "%02d", m))min" }
        return L("Volta em ", "Back in ") + "\(m)min"
    }
}

/// "Abrir e fechar com o Claude": a plain LaunchAgent (only while the option is on) that runs
/// ClaudinhoWatcher, which opens Claudinho when the Claude app opens. A plain agent, not
/// SMAppService: that one pins the binary's signature and refuses to start after a rebuild.
enum ClaudeWatcher {
    static let label = "com.touchbarclaude.watcher"
    static var plist: URL { FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/LaunchAgents/\(label).plist") }

    static var exe: String { Bundle.main.bundleURL.appendingPathComponent("Contents/Library/LoginItems/ClaudinhoWatcher.app/Contents/MacOS/ClaudinhoWatcher").path }

    /// The agent is already there and points at this copy of the app.
    static var isCurrent: Bool {
        let args = NSDictionary(contentsOf: plist)?["ProgramArguments"] as? [String]
        return args?.first == exe
    }

    @discardableResult
    static func set(_ on: Bool) -> Bool {
        // Clean up the earlier SMAppService registration, if any.
        try? SMAppService.agent(plistName: "\(label).plist").unregister()
        launchctl(["bootout", "gui/\(getuid())/\(label)"])
        try? FileManager.default.removeItem(at: plist)
        guard on else { return true }
        let dict: [String: Any] = ["Label": label, "ProgramArguments": [exe], "RunAtLoad": true,
                                   "KeepAlive": true, "ProcessType": "Background"]
        try? FileManager.default.createDirectory(at: plist.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard (dict as NSDictionary).write(to: plist, atomically: true) else { return false }
        return launchctl(["bootstrap", "gui/\(getuid())", plist.path])
    }

    @discardableResult
    private static func launchctl(_ args: [String]) -> Bool {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        p.arguments = args
        p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return false }
        p.waitUntilExit()
        return p.terminationStatus == 0
    }
}
