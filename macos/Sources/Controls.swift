import Cocoa
import CoreAudio
import AudioToolbox
import ApplicationServices

// MARK: - System controls (brightness, media, volume)
//
// The mascot takes the whole Touch Bar, so these stand in for the expanded Control Strip.
// With Accessibility permission, brightness and volume press the real keys (so macOS shows its own
// current on-screen indicator). Without it they talk to the system directly and draw the older one.

enum SystemControls {
    static let step: Float = 1.0 / 16   // same step size as the brightness / volume keys

    // Real special keys (NX_KEYTYPE_*), posted as system-defined events. Needs Accessibility.
    enum Key: Int { case soundUp = 0, soundDown = 1, brightnessUp = 2, brightnessDown = 3, mute = 7 }
    private static var askedForAccess = false

    /// At launch: if Accessibility isn't granted yet, let macOS show its permission prompt right away.
    static func requestAccessIfNeeded() {
        guard !AXIsProcessTrusted(), !askedForAccess else { return }
        askedForAccess = true
        let opt = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([opt: true] as CFDictionary)
    }

    /// Presses and releases a special key. False when there's no Accessibility permission yet
    /// (the first time, macOS is asked to show its permission prompt).
    static func press(_ key: Key) -> Bool {
        guard AXIsProcessTrusted() else {
            if !askedForAccess {
                askedForAccess = true
                let opt = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
                _ = AXIsProcessTrustedWithOptions([opt: true] as CFDictionary)
            }
            return false
        }
        for down in [true, false] {
            let flags = NSEvent.ModifierFlags(rawValue: down ? 0xa00 : 0xb00)
            let data1 = (key.rawValue << 16) | ((down ? 0xa : 0xb) << 8)
            guard let e = NSEvent.otherEvent(with: .systemDefined, location: .zero, modifierFlags: flags, timestamp: 0,
                                             windowNumber: 0, context: nil, subtype: 8, data1: data1, data2: -1),
                  let cg = e.cgEvent else { return false }
            cg.post(tap: .cghidEventTap)
        }
        return true
    }

    // Display brightness (DisplayServices, private)
    private static let ds = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_NOW)
    private typealias GetB = @convention(c) (UInt32, UnsafeMutablePointer<Float>) -> Int32
    private typealias SetB = @convention(c) (UInt32, Float) -> Int32

    static func changeDisplayBrightness(by d: Float) {
        if press(d > 0 ? .brightnessUp : .brightnessDown) { return }
        guard let g = dlsym(ds, "DisplayServicesGetBrightness"), let s = dlsym(ds, "DisplayServicesSetBrightness") else { return }
        let id = CGMainDisplayID()
        var b: Float = 0
        guard unsafeBitCast(g, to: GetB.self)(id, &b) == 0 else { return }
        let nb = clamp((b / step).rounded() * step + d)   // snap to the 1/16 grid like the keys
        _ = unsafeBitCast(s, to: SetB.self)(id, nb)
        showOSD(.brightness, level: nb)
    }

    // Media (MediaRemote, private): the same commands the media keys send to whatever is playing
    enum Media: Int32 { case playPause = 2, next = 4, previous = 5 }
    private static let mr = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_NOW)

    static func media(_ cmd: Media) {
        guard let s = dlsym(mr, "MRMediaRemoteSendCommand") else { return }
        typealias Send = @convention(c) (Int32, CFDictionary?) -> Bool
        _ = unsafeBitCast(s, to: Send.self)(cmd.rawValue, nil)
    }

    // Volume (CoreAudio, default output device)
    private static func outputDevice() -> AudioObjectID? {
        var dev = AudioObjectID(0)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        var a = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice,
                                           mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &a, 0, nil, &size, &dev) == noErr, dev != 0 else { return nil }
        return dev
    }
    private static var volumeAddr = AudioObjectPropertyAddress(mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
                                                               mScope: kAudioDevicePropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)
    private static var muteAddr = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyMute,
                                                             mScope: kAudioDevicePropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)

    static var isMuted: Bool {
        guard let dev = outputDevice() else { return false }
        var m: UInt32 = 0, size = UInt32(4)
        return AudioObjectGetPropertyData(dev, &muteAddr, 0, nil, &size, &m) == noErr && m != 0
    }

    private static var volume: Float {
        guard let dev = outputDevice() else { return 0 }
        var v: Float32 = 0, size = UInt32(4)
        return AudioObjectGetPropertyData(dev, &volumeAddr, 0, nil, &size, &v) == noErr ? v : 0
    }

    static func setMuted(_ on: Bool) {
        guard let dev = outputDevice() else { return }
        var m: UInt32 = on ? 1 : 0
        AudioObjectSetPropertyData(dev, &muteAddr, 0, nil, 4, &m)
    }

    static func toggleMute() {
        if press(.mute) { return }
        setMuted(!isMuted)
        showVolumeOSD()
    }

    static func changeVolume(by d: Float) {
        if press(d > 0 ? .soundUp : .soundDown) { return }
        guard let dev = outputDevice() else { return }
        // Snap to the 1/16 grid like the volume keys do.
        var nv = Float32(clamp((volume / step).rounded() * step + d))
        AudioObjectSetPropertyData(dev, &volumeAddr, 0, nil, 4, &nv)
        if d > 0, isMuted { setMuted(false) }      // turning it up unmutes, like the keys
        if nv == 0 { setMuted(true) }
        showVolumeOSD()
    }

    private static func showVolumeOSD() {
        if isMuted { showOSD(.speakerMuted, level: 0) } else { showOSD(.speaker, level: volume) }
    }

    // On-screen indicator (OSD.framework, private): the same overlay the brightness / volume keys show
    private enum OSDImage: Int64 { case brightness = 1, speaker = 3, speakerMuted = 4 }
    private static let osd: NSObject? = {
        _ = dlopen("/System/Library/PrivateFrameworks/OSD.framework/OSD", RTLD_NOW)
        guard let cls = NSClassFromString("OSDManager") as? NSObject.Type else { return nil }
        return cls.perform(NSSelectorFromString("sharedManager"))?.takeUnretainedValue() as? NSObject
    }()

    private static func showOSD(_ image: OSDImage, level: Float) {
        let sel = NSSelectorFromString("showImage:onDisplayID:priority:msecUntilFade:filledChiclets:totalChiclets:locked:")
        guard let m = osd, m.responds(to: sel) else { return }
        typealias F = @convention(c) (AnyObject, Selector, Int64, UInt32, UInt32, UInt32, UInt32, UInt32, Bool) -> Void
        unsafeBitCast(m.method(for: sel), to: F.self)(m, sel, image.rawValue, CGMainDisplayID(), 0x1F4, 1000,
                                                     UInt32((level * 16).rounded()), 16, false)
    }

    private static func clamp(_ v: Float) -> Float { min(1, max(0, v)) }
}

// MARK: - The row of buttons

/// A Touch Bar button drawn like the system ones. It handles touches itself, so a button that
/// repeats (brightness / volume) keeps going while your finger stays on it.
final class TouchButton: NSView {
    private let image: NSImage
    private var label: String?
    private var fill: NSColor?
    private let repeats: Bool
    private let onFire: () -> Void
    var tint: NSColor = .white { didSet { needsDisplay = true } }
    private var pressed = false { didSet { needsDisplay = true } }
    private var timer: Timer?

    init(image: NSImage, repeats: Bool, onFire: @escaping () -> Void) {
        self.image = image
        self.repeats = repeats
        self.onFire = onFire
        super.init(frame: NSRect(x: 0, y: 0, width: 72, height: 30))
        allowedTouchTypes = .direct
        wantsLayer = true
    }
    required init?(coder: NSCoder) { fatalError() }

    /// A text button (Permitir / Negar / Ver), optionally coloured.
    convenience init(label: String, symbol: String? = nil, fill: NSColor? = nil, onFire: @escaping () -> Void) {
        self.init(image: symbol.flatMap { NSImage(systemSymbolName: $0, accessibilityDescription: label) } ?? NSImage(),
                  repeats: false, onFire: onFire)
        self.label = label
        self.fill = fill
    }

    override func touchesBegan(with event: NSEvent) {
        pressed = true
        guard repeats else { return }          // plain buttons fire on release, like the system ones
        onFire()
        timer?.invalidate()
        // .common mode: while a finger is on the Touch Bar the run loop is tracking it, and
        // timers in the default mode would only fire after you let go.
        timer = Self.commonTimer(0.4, repeats: false) { [weak self] in
            guard let self, self.pressed else { return }
            self.timer = Self.commonTimer(0.08, repeats: true) { [weak self] in self?.onFire() }
        }
    }

    override func touchesEnded(with event: NSEvent) {
        let fire = pressed && !repeats
        stop()
        if fire { onFire() }
    }

    override func touchesCancelled(with event: NSEvent) { stop() }

    private static func commonTimer(_ t: TimeInterval, repeats: Bool, _ f: @escaping () -> Void) -> Timer {
        let timer = Timer(timeInterval: t, repeats: repeats) { _ in f() }
        RunLoop.main.add(timer, forMode: .common)
        return timer
    }

    private func stop() {
        timer?.invalidate()
        timer = nil
        pressed = false
    }

    override func draw(_ dirtyRect: NSRect) {
        let r = bounds.insetBy(dx: 0, dy: 0)
        let base = fill ?? NSColor(white: 0.24, alpha: 1)
        (pressed ? base.blended(withFraction: 0.35, of: .white) ?? base : base).setFill()
        NSBezierPath(roundedRect: r, xRadius: 6, yRadius: 6).fill()
        if let label {
            let a = NSAttributedString(string: label, attributes: [.font: NSFont.systemFont(ofSize: 14, weight: .semibold), .foregroundColor: NSColor.white])
            let hasIcon = image.isValid && image.size.width > 0
            let icon = hasIcon ? (image.withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 14, weight: .semibold)
                .applying(NSImage.SymbolConfiguration(paletteColors: [.white]))) ?? image) : nil
            let iw = icon.map { $0.size.width + 6 } ?? 0
            let total = iw + a.size().width
            var x = (r.width - total) / 2
            if let icon {
                icon.draw(in: NSRect(x: x, y: (r.height - icon.size.height) / 2, width: icon.size.width, height: icon.size.height))
                x += iw
            }
            a.draw(at: NSPoint(x: x, y: (r.height - a.size().height) / 2))
            return
        }
        let config = NSImage.SymbolConfiguration(pointSize: 19, weight: .regular)   // same glyph size as a system Touch Bar button
            .applying(NSImage.SymbolConfiguration(paletteColors: [tint]))
        let img = image.withSymbolConfiguration(config) ?? image
        let s = img.size
        img.draw(in: NSRect(x: (r.width - s.width) / 2, y: (r.height - s.height) / 2, width: s.width, height: s.height))
    }
}

final class ControlsView: NSStackView {
    static let maxButton: CGFloat = 72   // the size of the system Touch Bar buttons
    static let minButton: CGFloat = 36   // still comfortably tappable, icon fully visible
    static let gaps: CGFloat = 5 * 4 + 2 * 10   // 8 buttons in groups of 2, 3, 3
    static func width(forButton b: CGFloat) -> CGFloat { 8 * b + gaps }
    private var widthConstraints: [NSLayoutConstraint] = []
    private(set) var buttonWidth: CGFloat = 72
    private var muteButton: TouchButton!

    init() {
        super.init(frame: .zero)
        orientation = .horizontal
        spacing = 10
        addArrangedSubview(group([
            button("sun.min", L("Diminuir brilho", "Brightness down"), repeats: true) { SystemControls.changeDisplayBrightness(by: -SystemControls.step) },
            button("sun.max", L("Aumentar brilho", "Brightness up"), repeats: true) { SystemControls.changeDisplayBrightness(by: SystemControls.step) },
        ]))
        addArrangedSubview(group([
            button("backward.fill", L("Anterior", "Previous")) { SystemControls.media(.previous) },
            button("playpause.fill", L("Tocar/Pausar", "Play/Pause")) { SystemControls.media(.playPause) },
            button("forward.fill", L("Próxima", "Next")) { SystemControls.media(.next) },
        ]))
        muteButton = button("speaker.slash.fill", L("Mudo", "Mute")) { [weak self] in
            SystemControls.toggleMute(); self?.refresh()
        }
        addArrangedSubview(group([
            muteButton,
            button("speaker.wave.1.fill", L("Diminuir volume", "Volume down"), repeats: true) { [weak self] in
                SystemControls.changeVolume(by: -SystemControls.step); self?.refresh()
            },
            button("speaker.wave.3.fill", L("Aumentar volume", "Volume up"), repeats: true) { [weak self] in
                SystemControls.changeVolume(by: SystemControls.step); self?.refresh()
            },
        ]))
        refresh()
    }
    required init(coder: NSCoder) { fatalError() }

    override var intrinsicContentSize: NSSize { NSSize(width: Self.width(forButton: buttonWidth), height: 30) }

    func setButtonWidth(_ w: CGFloat) {
        guard w != buttonWidth else { return }
        buttonWidth = w
        widthConstraints.forEach { $0.constant = w }
    }

    /// Mute button shows the current state (orange when muted).
    func refresh() {
        muteButton.tint = SystemControls.isMuted ? .systemOrange : .white
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            guard let self else { return }
            self.muteButton.tint = SystemControls.isMuted ? .systemOrange : .white
        }
    }

    private func group(_ buttons: [NSView]) -> NSStackView {
        let s = NSStackView(views: buttons)
        s.orientation = .horizontal
        s.spacing = 4
        return s
    }

    private func button(_ symbol: String, _ label: String, repeats: Bool = false, _ act: @escaping () -> Void) -> TouchButton {
        let img = NSImage(systemSymbolName: symbol, accessibilityDescription: label) ?? NSImage()
        let b = TouchButton(image: img, repeats: repeats, onFire: act)
        let c = b.widthAnchor.constraint(equalToConstant: buttonWidth)
        c.isActive = true
        widthConstraints.append(c)
        b.heightAnchor.constraint(equalToConstant: 30).isActive = true
        return b
    }
}

/// Permitir / Negar / Ver, shown in place of the system controls while Claude asks for permission.
final class ApprovalView: NSStackView {
    static let width: CGFloat = 116 + 116 + 72 + 2 * 6

    init(onAnswer: @escaping (String) -> Void) {
        super.init(frame: NSRect(x: 0, y: 0, width: Self.width, height: 30))
        orientation = .horizontal
        spacing = 6
        let allow = TouchButton(label: L("Permitir", "Allow"), symbol: "checkmark", fill: NSColor(srgbRed: 0.20, green: 0.55, blue: 0.30, alpha: 1)) { onAnswer("allow") }
        let deny = TouchButton(label: L("Negar", "Deny"), symbol: "xmark", fill: NSColor(srgbRed: 0.70, green: 0.24, blue: 0.22, alpha: 1)) { onAnswer("deny") }
        let look = TouchButton(label: L("Ver", "View")) { onAnswer("dialog") }
        for (b, w) in [(allow, 116), (deny, 116), (look, 72)] as [(TouchButton, CGFloat)] {
            b.widthAnchor.constraint(equalToConstant: w).isActive = true
            b.heightAnchor.constraint(equalToConstant: 30).isActive = true
            addArrangedSubview(b)
        }
    }
    required init(coder: NSCoder) { fatalError() }
}
