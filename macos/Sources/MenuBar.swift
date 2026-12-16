import Cocoa
import SwiftUI

// MARK: - Is the Touch Bar in view?

enum TouchBarPresence {
    /// This Mac has a Touch Bar at all (its system process is running).
    static let hasTouchBar: Bool = {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep")
        p.arguments = ["-x", "TouchBarServer"]
        try? p.run(); p.waitUntilExit()
        return p.terminationStatus == 0
    }()

    /// The built-in screen is off: the lid is closed (using an external monitor).
    static var lidClosed: Bool {
        var count: UInt32 = 0
        CGGetActiveDisplayList(0, nil, &count)
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        CGGetActiveDisplayList(count, &ids, &count)
        return !ids.contains { CGDisplayIsBuiltin($0) != 0 }
    }

    /// You can't see the Touch Bar right now (no Touch Bar, or the Mac is closed).
    static var hidden: Bool { !hasTouchBar || lidClosed }
}

/// "Automático" options follow whether the Touch Bar is in view.
enum ShowMode: String, CaseIterable {
    case auto, always, never
    static func get(_ key: String, default d: ShowMode) -> ShowMode {
        UserDefaults.standard.string(forKey: key).flatMap(ShowMode.init(rawValue:)) ?? d
    }
    var on: Bool {
        switch self {
        case .always: return true
        case .never: return false
        case .auto: return TouchBarPresence.hidden
        }
    }
}

extension Settings {
    static let menuText = "menuText"        // status text next to the menu bar Claudinho
    static let floating = "floating"        // the floating mini Touch Bar
}

// MARK: - Live state for the pocket views

final class PocketState: ObservableObject {
    let model: StatusModel
    @Published var title = ""
    @Published var subtitle = ""
    @Published var request: String?          // what Claude is asking to do
    @Published var mouseNear = false           // the pointer is over / near the panel (shows the pin)
    @Published var pinned = UserDefaults.standard.bool(forKey: "pocket.pinned") {
        didSet { UserDefaults.standard.set(pinned, forKey: "pocket.pinned") }
    }
    private var timer: Timer?

    init(model: StatusModel) {
        self.model = model
        refresh()
        timer = Timer(timeInterval: 0.4, repeats: true) { [weak self] _ in self?.refresh() }
        RunLoop.main.add(timer!, forMode: .common)
    }

    private func refresh() {
        let s = model.scene()
        let t = s.title.trimmingCharacters(in: CharacterSet(charactersIn: ". "))
        if t != title { title = t }
        // Just the status: drop the streak and weather bits the bar appends ("· 🔥 3 dias", "· 🌧️ 24°").
        let sub = s.subtitle.components(separatedBy: " · ")
            .filter { !$0.contains("🔥") && !$0.contains("°") }
            .joined(separator: " · ")
        if sub != subtitle { subtitle = sub }
        let r = model.request.map { StatusModel.label(for: $0.tool, detail: $0.detail) }
        if r != request { request = r }

    }

}

/// A live mascot (or any scene), centred, on whatever background it sits on.
struct LiveMascot: NSViewRepresentable {
    let scene: () -> Scene
    var fps: Double = 30
    var stayPut = false
    /// When given, the mascot follows its pace: fewer frames when calm, almost none when still.
    var model: StatusModel? = nil
    func makeNSView(context: Context) -> V { let v = V(scene: scene, fps: fps); v.stayPut = stayPut; v.model = model; return v }
    func updateNSView(_ v: V, context: Context) {}

    final class V: NSView {
        let scene: () -> Scene
        var stayPut = false
        weak var model: StatusModel?
        private var timer: Timer?
        private var ticks = 0
        private var lastBlink = false
        init(scene: @escaping () -> Scene, fps: Double) {
            self.scene = scene
            super.init(frame: .zero)
            let perSecond = Int(fps.rounded())
            timer = Timer(timeInterval: 1 / fps, repeats: true) { [weak self] _ in
                guard let self, self.window?.isVisible == true else { return }
                self.ticks += 1
                if let m = self.model, m.isStill {
                    // Still: only when the eyes open or shut, plus once a second.
                    let b = m.stillBlinking
                    guard b != self.lastBlink || self.ticks % max(1, perSecond) == 0 else { return }
                    self.lastBlink = b
                } else if let m = self.model, m.isCalm {
                    guard self.ticks % 3 == 0 else { return }   // calm: a third of the frames
                }
                self.needsDisplay = true
            }
            RunLoop.main.add(timer!, forMode: .common)
        }
        required init?(coder: NSCoder) { fatalError() }
        deinit { timer?.invalidate() }
        override var isFlipped: Bool { true }
        override func draw(_ dirtyRect: NSRect) {
            guard let c = NSGraphicsContext.current?.cgContext else { return }
            Renderer.onLight = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .aqua
            defer { Renderer.onLight = false }
            Renderer.drawCentered(c, bounds: bounds, scene: scene(), stayPut: stayPut)
        }
    }
}

/// Permitir / Negar / Ver.
struct AnswerButtons: View {
    let answer: (String) -> Void
    var compact = false
    var body: some View {
        HStack(spacing: 6) {
            Button { answer("allow") } label: { Label(compact ? "" : L("Permitir", "Allow"), systemImage: "checkmark") }
                .buttonStyle(.borderedProminent).tint(Color(red: 0.20, green: 0.58, blue: 0.32))
            Button { answer("deny") } label: { Label(compact ? "" : L("Negar", "Deny"), systemImage: "xmark") }
                .buttonStyle(.borderedProminent).tint(Color(red: 0.75, green: 0.26, blue: 0.23))
            Button(L("Ver", "View")) { answer("dialog") }.buttonStyle(.bordered)
        }
        .controlSize(compact ? .small : .regular)
        .labelStyle(compact ? AnyLabelStyle(.iconOnly) : AnyLabelStyle(.titleAndIcon))
    }
}

struct AnyLabelStyle: LabelStyle {
    private let make: (Configuration) -> AnyView
    init<S: LabelStyle>(_ s: S) { make = { AnyView(s.makeBody(configuration: $0)) } }
    func makeBody(configuration: Configuration) -> some View { make(configuration) }
}

/// The popover from the menu bar Claudinho, in the system's own look: just him and his status
/// (plus Permitir / Negar when Claude asks). The pin keeps it open.
struct PocketBarView: View {
    @ObservedObject var pocket: PocketState
    @State private var nearPin = false
    let answer: (String) -> Void
    let togglePin: () -> Void
    var drag: (Bool) -> Void = { _ in }     // true = drag started, false = moved / ended

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                // Room for the umbrella, notes and dance moves; he stays in place (no stroll) so nothing is cut off.
                LiveMascot(scene: { [model = pocket.model] in var s = model.scene(); s.title = ""; s.subtitle = ""; return s }, stayPut: true, model: pocket.model)
                    .frame(width: 112, height: 58)
                VStack(alignment: .leading, spacing: 3) {
                    Text(pocket.title).font(.headline)
                    Text(pocket.subtitle).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                }
                Spacer(minLength: 24)
            }
            .contentShape(Rectangle())
            .onTapGesture(count: 2) { pocket.model.activateFocusApp() }   // double-click: open Claude
            .gesture(DragGesture(minimumDistance: 3)
                .onChanged { _ in if pocket.pinned { drag(true) } }
                .onEnded { _ in if pocket.pinned { drag(false) } })
            .onHover { inside in
                guard pocket.pinned else { return }        // the open hand only when it can be dragged
                if inside { NSCursor.openHand.push() } else { NSCursor.pop() }
            }

            if let r = pocket.request {
                VStack(alignment: .leading, spacing: 8) {
                    Text(L("O Claude quer permissão para:", "Claude wants permission to:")).font(.caption).foregroundStyle(.secondary)
                    Text(r).font(.system(.callout, design: .monospaced)).lineLimit(3)
                        .padding(8).frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.06)))
                    AnswerButtons(answer: answer)
                }
            }
        }
        .padding(14)
        .frame(width: 320)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.primary.opacity(0.08), lineWidth: 1))
        .overlay(alignment: .topTrailing) {
            Button(action: togglePin) {
                Image(systemName: pocket.pinned ? "pin.fill" : "pin")
                    .rotationEffect(.degrees(pocket.pinned ? 0 : 45))
                    .foregroundStyle(pocket.pinned ? Color.accentColor : .secondary)
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(pocket.pinned ? L("Desafixar", "Unpin") : L("Fixar: fica sempre aberto", "Pin: stays open"))
            .padding(8)
            .opacity(pocket.mouseNear ? 1 : 0)            // only when the mouse comes near
            .animation(.easeInOut(duration: 0.15), value: pocket.mouseNear)
        }
    }
}

/// The floating strip: small and translucent, above other windows. Drag it anywhere.
struct FloatingBarView: View {
    @ObservedObject var pocket: PocketState
    let answer: (String) -> Void
    var body: some View {
        HStack(spacing: 10) {
            LiveMascot(scene: { [model = pocket.model] in var s = model.scene(); s.title = ""; s.subtitle = ""; return s }, model: pocket.model)
                .frame(width: 56, height: 34)
            VStack(alignment: .leading, spacing: 1) {
                Text(pocket.title).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                Text(pocket.request ?? pocket.subtitle).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 0)
            if pocket.request != nil { AnswerButtons(answer: answer, compact: true) }
        }
        .padding(.horizontal, 10)
        .frame(width: 340, height: 48)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.primary.opacity(0.08), lineWidth: 1))
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { pocket.model.activateFocusApp() }
    }
}

// MARK: - Controller

/// A borderless panel that can become key (for the buttons) without taking focus from your app.
final class PocketPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

final class MenuBarController: NSObject {
    private let item: NSStatusItem
    private let menu: NSMenu
    private let model: StatusModel
    private let pocket: PocketState
    private let answer: (String) -> Void
    private let openApp: () -> Void
    private var pocketPanel: PocketPanel!
    private var panel: NSPanel?
    private var timer: Timer?
    private var lastTitle = ""
    private var outsideClicks: Any?
    private var dragStart: (mouse: NSPoint, origin: NSPoint)?

    init(item: NSStatusItem, menu: NSMenu, model: StatusModel, answer: @escaping (String) -> Void, openApp: @escaping () -> Void) {
        self.item = item
        self.menu = menu
        self.model = model
        self.pocket = PocketState(model: model)
        self.answer = answer
        self.openApp = openApp
        super.init()

        item.button?.target = self
        item.button?.action = #selector(clicked)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        item.button?.imagePosition = .imageLeading

        let p = PocketPanel(contentRect: NSRect(x: 0, y: 0, width: 320, height: 90),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.level = .statusBar
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        p.backgroundColor = .clear
        p.isOpaque = false
        p.hasShadow = true
        p.hidesOnDeactivate = false
        p.contentView = NSHostingView(rootView: PocketBarView(
            pocket: pocket,
            answer: { [weak self] v in
                self?.answer(v)
                if v != "dialog", self?.pocket.pinned == false { self?.hidePocket() }
            },
            togglePin: { [weak self] in self?.togglePin() },
            drag: { [weak self] moving in self?.drag(moving) }))
        pocketPanel = p
        if pocket.pinned { DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in self?.showPocket() } }

        // The little Claudinho moves at 8 frames a second (4 when calm): lively, but easy on the CPU.
        timer = Timer(timeInterval: 1.0 / 8, repeats: true) { [weak self] _ in self?.frame() }
        RunLoop.main.add(timer!, forMode: .common)
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            self?.updateFloating()
        }
        updateFloating()
    }

    @objc private func clicked() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            item.menu = menu                       // right click: the usual menu
            item.button?.performClick(nil)
            item.menu = nil
            return
        }
        if pocketPanel.isVisible { hidePocket() } else { showPocket() }
    }

    // MARK: The pocket panel

    private func showPocket() {
        fitPocket()
        pocketPanel.orderFrontRegardless()
        // Not pinned: a click anywhere else closes it (clicks inside this app don't come here).
        if outsideClicks == nil {
            outsideClicks = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
                guard let self, !self.pocket.pinned else { return }
                self.hidePocket()
            }
        }
    }

    private func hidePocket() {
        pocketPanel.orderOut(nil)
        if let m = outsideClicks { NSEvent.removeMonitor(m); outsideClicks = nil }
    }

    /// Size it to its content and put it in place: under the icon, or (pinned) where you left it.
    private func fitPocket() {
        guard let view = pocketPanel.contentView else { return }
        let size = view.fittingSize
        var origin: NSPoint
        if pocket.pinned, let saved = UserDefaults.standard.array(forKey: "pocket.origin") as? [Double], saved.count == 2 {
            // Keep the top edge where you put it, so growing (Permitir / Negar) goes downwards.
            origin = NSPoint(x: saved[0], y: saved[1] - size.height)
        } else if let iconFrame = item.button?.window?.frame {
            origin = NSPoint(x: iconFrame.midX - size.width / 2, y: iconFrame.minY - size.height - 6)
        } else {
            return
        }
        if let screen = (item.button?.window?.screen ?? NSScreen.main)?.visibleFrame, !pocket.pinned {
            origin.x = min(max(origin.x, screen.minX + 8), screen.maxX - size.width - 8)
        }
        let frame = NSRect(origin: origin, size: size)
        if pocketPanel.frame != frame { pocketPanel.setFrame(frame, display: true) }
    }

    /// Pinned: stays open when you click elsewhere, can be dragged, and comes back after a restart.
    /// Unpinned: goes back under the icon.
    private func togglePin() {
        pocket.pinned.toggle()
        if !pocket.pinned { UserDefaults.standard.removeObject(forKey: "pocket.origin") }
        fitPocket()
    }

    /// Dragging the pinned panel (from its top part): follows the mouse, remembers the spot.
    private func drag(_ moving: Bool) {
        let mouse = NSEvent.mouseLocation
        guard let start = dragStart else {
            dragStart = (mouse, pocketPanel.frame.origin)
            return
        }
        let o = NSPoint(x: start.origin.x + mouse.x - start.mouse.x, y: start.origin.y + mouse.y - start.mouse.y)
        pocketPanel.setFrameOrigin(o)
        if !moving {
            dragStart = nil
            UserDefaults.standard.set([Double(o.x), Double(o.y + pocketPanel.frame.height)], forKey: "pocket.origin")
        }
    }

    private var tick = 0
    private var lastBlink = false
    private func frame() {
        if pocketPanel.isVisible, tick % 3 == 0, dragStart == nil { fitPocket() }   // grows / shrinks with its content
        let near = pocketPanel.isVisible && pocketPanel.frame.insetBy(dx: -24, dy: -24).contains(NSEvent.mouseLocation)
        if near != pocket.mouseNear { pocket.mouseNear = near }
        tick += 1
        // Still (Ready): only when the eyes open or shut, plus once a second.
        // Calm otherwise: every other frame.
        if model.isStill {
            let b = model.stillBlinking
            if b != lastBlink || tick % 8 == 0 { lastBlink = b; setIconIfChanged(model.scene()) }
        } else if tick % 2 == 0 || !model.isCalm {
            setIconIfChanged(model.scene())
        }
        // Text next to it, when the Touch Bar can't be seen (or always / never, from Ajustes).
        guard tick % 4 == 0 else { return }
        let show = ShowMode.get(Settings.menuText, default: .auto).on
        let t = show ? " " + model.scene().title.trimmingCharacters(in: CharacterSet(charactersIn: ". ")) : ""
        if t != lastTitle {
            lastTitle = t
            item.button?.title = t
        }
        if tick % 16 == 0 { updateFloating() }
    }

    // Every new image makes macOS re-snapshot the status item (once per menu bar), which is what
    // cost the CPU. So each frame is drawn into a small bitmap first, and handed to the button
    // only when some pixel actually changed.
    private static let iconSize = NSSize(width: 26, height: 18)
    private var lastIconPixels = Data()
    private var lastIconScale: CGFloat = 0

    private func setIconIfChanged(_ scene: Scene) {
        let scale = max(1, NSScreen.screens.map(\.backingScaleFactor).max() ?? 2)
        let w = Int(Self.iconSize.width * scale), h = Int(Self.iconSize.height * scale)
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
        ctx.translateBy(x: 0, y: CGFloat(h))     // top-left origin, like the flipped NSImage before
        ctx.scaleBy(x: scale, y: -scale)
        let saved = NSGraphicsContext.current
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
        Renderer.draw(ctx, bounds: NSRect(origin: .zero, size: Self.iconSize), scene: scene, compact: true)
        NSGraphicsContext.current = saved

        guard let raw = ctx.data else { return }
        let pixels = Data(bytes: raw, count: w * h * 4)
        if pixels == lastIconPixels, scale == lastIconScale, item.button?.image != nil { return }
        lastIconPixels = pixels
        lastIconScale = scale
        guard let cg = ctx.makeImage() else { return }
        item.button?.image = NSImage(cgImage: cg, size: Self.iconSize)
    }

    /// Shows or hides the floating strip, following Ajustes and whether the Touch Bar is in view.
    func updateFloating() {
        let show = ShowMode.get(Settings.floating, default: .never).on
        if show, panel == nil {
            let p = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 340, height: 48),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            p.isFloatingPanel = true
            p.level = .floating
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            p.isMovableByWindowBackground = true
            p.backgroundColor = .clear
            p.isOpaque = false
            p.hasShadow = true
            p.hidesOnDeactivate = false
            p.contentView = NSHostingView(rootView: FloatingBarView(pocket: pocket, answer: answer))
            if !p.setFrameUsingName("FloatingTouchBar"), let s = NSScreen.main {
                // First time: top-right of the main screen, just under the menu bar.
                p.setFrameOrigin(NSPoint(x: s.visibleFrame.maxX - 356, y: s.visibleFrame.maxY - 64))
            }
            p.setFrameAutosaveName("FloatingTouchBar")
            panel = p
        }
        if show { panel?.orderFrontRegardless() } else { panel?.orderOut(nil) }
    }
}
