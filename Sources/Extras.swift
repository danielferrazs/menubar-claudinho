import Foundation
import IOKit.ps

/// On/off switches (Ajustes in the app window). All default to on.
enum Settings {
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

    static func on(_ key: String) -> Bool { UserDefaults.standard.object(forKey: key) as? Bool ?? true }
    static func set(_ key: String, _ v: Bool) { UserDefaults.standard.set(v, forKey: key) }
}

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
