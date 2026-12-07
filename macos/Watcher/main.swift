// ClaudinhoWatcher: a tiny background helper (on only with "Abrir e fechar com o Claude").
// When the Claude app opens, it opens Claudinho. Claudinho quits by itself when Claude quits.
// Launch notifications don't always reach a background helper, so it also takes a cheap look
// every second. It only acts when Claude goes from closed to open, so quitting Claudinho
// by hand while Claude is open is respected.
import AppKit

// The bundle id to follow; an argument overrides it (for testing with another app).
let claude = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "com.anthropic.claudefordesktop"
// The helper is its own little app (own bundle id, so the system doesn't take it for Claudinho)
// at Claudinho.app/Contents/Library/LoginItems/ClaudinhoWatcher.app.
let appURL = Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent()

func claudeRunning() -> Bool {
    NSWorkspace.shared.runningApplications.contains { $0.bundleIdentifier == claude }
}

func openClaudinho() {
    guard UserDefaults(suiteName: "com.touchbarclaude.app")?.bool(forKey: "followClaude") == true else { return }
    let cfg = NSWorkspace.OpenConfiguration()
    cfg.activates = false
    cfg.arguments = ["--background"]   // Claudinho then skips its window on this launch
    NSWorkspace.shared.openApplication(at: appURL, configuration: cfg) { _, err in
        NSLog("ClaudinhoWatcher: opening %@ %@", appURL.path, err.map { "failed: \($0)" } ?? "ok")
    }
}

var wasRunning = claudeRunning()
func check() {
    let now = claudeRunning()
    if now, !wasRunning { NSLog("ClaudinhoWatcher: %@ opened", claude); openClaudinho() }
    wasRunning = now
}

NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main) { _ in check() }
NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main) { _ in check() }
let timer = Timer(timeInterval: 1, repeats: true) { _ in check() }
timer.tolerance = 0.3
RunLoop.main.add(timer, forMode: .common)
// At login (or right after turning the option on), Claude may already be open.
if wasRunning { openClaudinho() }

NSApplication.shared.setActivationPolicy(.prohibited)
NSApplication.shared.run()
