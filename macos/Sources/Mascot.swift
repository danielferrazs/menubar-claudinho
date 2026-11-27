import Cocoa
import QuartzCore

// The mascot is built only from rectangles (same idea as the Codrops article), in a
// 1-unit grid where the body spans x 6...100 and the feet touch the ground at y = 84.
// Everything is drawn procedurally every frame from the current mood + elapsed time.

enum Mood: String { case idle, working, waiting, done }

struct ArmPose { var dx: CGFloat = 0; var dy: CGFloat = 0; var rot: CGFloat = 0 }
enum EyeStyle { case normal, focused, happy }

struct Pose {
    var gx: CGFloat = 0, gy: CGFloat = 0
    var bodyDX: CGFloat = 0, bodyDY: CGFloat = 0, bodyRot: CGFloat = 0, bodySY: CGFloat = 1
    var eyeDX: CGFloat = 0, eyeDY: CGFloat = 0, blink: CGFloat = 1, eyes: EyeStyle = .normal
    var lArm = ArmPose(), rArm = ArmPose()
    var legRot: [CGFloat] = [0, 0, 0, 0]
    var legSY: [CGFloat] = [1, 1, 1, 1]
    var legLift: [CGFloat] = [0, 0, 0, 0]
    var rArmHidden = false
    var rArmReach: CGFloat = 0    // extra arm length out to the right (the arm stays rooted in the body)
    var legUpperDX: CGFloat = 0
    var legHipPivot = false       // walking: legs swing from the hip (and get clipped by the ground)   // two-part legs: feet stay planted, the upper part sways with the body
}

struct Scene {
    var mood: Mood
    var t: Double          // seconds since this mood started
    var title: String
    var subtitle: String
    var dance: Double? = nil   // seconds into the easter-egg dance (tap the mascot 5 times fast)
    var danceStyle = 0         // which dance (see dancePose)
    var costume: Costume? = nil   // worn all day on special days
    var special: Special? = nil   // a short scene that takes over (coffee, lunch, charging, facepalm)
    var specialT: Double = 0      // seconds into it
    var sleeping = false          // idle for a long while: dozing with zzz
    var sweat = false             // battery low: a drop of sweat
    var alert = false             // subtitle in red (a command failed)
    var accessories: [Accessory] = []   // from the wardrobe (and the weather)
    var rain = false              // raining where you are: umbrella and drops
    var sad = false               // Tamagotchi: hungry for prompts
    var music = false             // something is playing: bobbing along with notes
    var plain = false             // no confetti (the app icon)
}

enum Costume { case party, santa, straw, witch, crown, mask, bunny }
enum Special { case coffee, lunch, charge, facepalm }

let danceDuration = 4.2
let danceStyles = 5

// MARK: - Geometry & palette

private enum G {
    // Same proportions as the reference (Codrops article): one ~11-unit "pixel" grid.
    // Outer legs line up with the body's edges; arms are leg-width blocks on each side.
    static let body = CGRect(x: 11, y: 0, width: 85, height: 60)
    // Hands are 22x22 squares centred on the body edge: at rest half is tucked inside the
    // body (11 wide showing); when an arm moves, the whole square swings out.
    static let lArm = CGRect(x: 0, y: 22, width: 22, height: 22)
    static let rArm = CGRect(x: 85, y: 22, width: 22, height: 22)
    static let lPivot = CGPoint(x: 11, y: 33)
    static let rPivot = CGPoint(x: 96, y: 33)
    static let eyeX: [CGFloat] = [20, 76]
    static let eyeY: CGFloat = 12, eyeSize: CGFloat = 11
    static let legX: [CGFloat] = [11, 32, 64, 85]
    static let legW: CGFloat = 11, hip: CGFloat = 60, ground: CGFloat = 86
    static let bodyPivot = CGPoint(x: 53.5, y: 60)
    // vertical units visible in the bar: -21 ... 89
    static let viewTop: CGFloat = -21, viewUnits: CGFloat = 110
}

private func rgb(_ v: UInt32) -> CGColor {
    CGColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
            blue: CGFloat(v & 0xFF) / 255, alpha: 1)
}

private enum C {
    static let clay = rgb(0xD97757)
    static let eye = rgb(0x2A1B16)
    static let wood = rgb(0x8A5A3B)
    static let steel = rgb(0xA7AFB8)
    static let steelDark = rgb(0x7D858F)
    static let brick = rgb(0xC9B8A6)
    static let brickNew = rgb(0xF0DCC4)
    // The white bits (paper, pole, steam, zzz…) turn a warm grey on a light background (app window).
    static var pole: CGColor { Renderer.onLight ? rgb(0x9A9286) : rgb(0xD9D4CB) }
    static var whitePole: CGColor { Renderer.onLight ? rgb(0x9A9286) : rgb(0xFFFFFF) }
    static let gold = rgb(0xF2C14E)
    static let ink = rgb(0x1E1E1E)
    static let flagDark = rgb(0x4A4A4A)   // visible on the black Touch Bar
    static var paper: CGColor { Renderer.onLight ? rgb(0x9A9286) : rgb(0xF4F1EA) }
    static var confetti: [CGColor] { [0xD97757, 0xF2C14E, 0x6FB7E8, 0x8BD17C, 0xE86FA8, Renderer.onLight ? 0x9A9286 : 0xF4F1EA].map(rgb) }
}

// MARK: - Easing / helpers (GSAP-style)

private func clamp01(_ x: Double) -> Double { min(1, max(0, x)) }
private func seg(_ t: Double, _ a: Double, _ b: Double) -> Double { clamp01((t - a) / (b - a)) }
private func power2Out(_ x: Double) -> Double { 1 - (1 - x) * (1 - x) }
private func power2InOut(_ x: Double) -> Double { x < 0.5 ? 2 * x * x : 1 - pow(-2 * x + 2, 2) / 2 }
private func power3In(_ x: Double) -> Double { x * x * x }
private func lerp(_ a: Double, _ b: Double, _ k: Double) -> Double { a + (b - a) * k }
private func rad(_ deg: CGFloat) -> CGFloat { deg * .pi / 180 }
private func fmod(_ a: Double, _ b: Double) -> Double { let r = a.truncatingRemainder(dividingBy: b); return r < 0 ? r + b : r }

/// Tiny deterministic RNG so particles look random but stay stable frame to frame.
private struct LCG {
    var s: UInt64
    init(_ seed: Int) { s = UInt64(truncatingIfNeeded: seed &* 2654435761 &+ 1013904223) | 1 }
    mutating func next() -> Double {
        s = s &* 6364136223846793005 &+ 1442695040888963407
        return Double((s >> 33) & 0xFFFFFF) / Double(0xFFFFFF)
    }
}

// MARK: - Poses per mood

private func breathe(_ p: inout Pose, _ t: Double) {
    let b = sin(t * 2 * .pi / 2.8)
    p.bodySY = 1 + 0.02 * CGFloat(b)
    p.lArm.dy -= 0.7 * CGFloat(b)
    p.rArm.dy -= 0.7 * CGFloat(b)
}

private func blink(_ p: inout Pose, _ t: Double) {
    let bt = fmod(t, 3.7)
    if bt > 3.56 || (Int(t / 3.7) % 3 == 2 && bt > 3.30 && bt < 3.42) { p.blink = 0.15 }
}

/// Lean left (k < 0) or right (k > 0): eyes, body and legs move in one beat.
private func lean(_ p: inout Pose, _ k: Double) {
    let a = CGFloat(abs(k)), s: CGFloat = k < 0 ? -1 : 1
    p.eyeDX += 3 * s * a
    p.bodyRot += 3 * s * a
    p.bodyDX += 3 * s * a
    p.bodyDY -= 5 * a
    let rot: [CGFloat] = k < 0 ? [-7, -8, -8, -9] : [9, 8, 8, 7]
    let sy: [CGFloat] = k < 0 ? [0.35, 0.3, 0.2, 0.15] : [0.15, 0.2, 0.3, 0.35]
    for i in 0..<4 { p.legRot[i] += rot[i] * a; p.legSY[i] += sy[i] * a }
}

// Idle, based on the "Walking Claude" clip: look around (lean left, lean right), look down,
// a small hop, then a crouched scuttle to the right where the lowered body pushes the legs
// into the ground clip so only stubs show. Then the same on the other side, walking back.
private let walkDistance: CGFloat = 70
private let lookDuration = 3.4     // lean L, lean R, settle, look down, hop
private let walkDuration = 1.5
private let restDuration = 0.6      // short pause before looking around (walk starts at 4 s)
private let restAfterWalk = 1.8    // breathe and blink after arriving
private let idleHalf = restDuration + lookDuration + walkDuration + restAfterWalk
private let idleLoop = idleHalf * 2

private func power3InOut(_ x: Double) -> Double { x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2 }
private func sineOut(_ x: Double) -> Double { sin(x * .pi / 2) }
private func power1InOut(_ x: Double) -> Double { power2InOut(x) * 0.5 + x * 0.5 }

private func idlePose(_ t: Double) -> Pose {
    var p = Pose()
    let lt = fmod(t, idleLoop)
    let goingBack = lt >= idleHalf
    let u = goingBack ? lt - idleHalf : lt        // time within this half
    let dir: CGFloat = goingBack ? -1 : 1         // walking direction for this half
    let startX: CGFloat = goingBack ? walkDistance : 0
    p.gx = startX

    if u < restDuration {
        // Quiet moment: breathe and blink.
        breathe(&p, u)
        blink(&p, t)
        return p
    }
    let v = u - restDuration
    if v < lookDuration {
        // Lean left, hold; lean right, hold; settle with eyes down; hop.
        var k = 0.0
        if v < 1.0 { k = -power2Out(seg(v, 0, 0.35)) }
        else if v < 2.0 { k = lerp(-1, 1, power2InOut(seg(v, 1.0, 1.35))) }
        else { k = 1 - power2Out(seg(v, 2.0, 2.3)) }
        lean(&p, k)
        if v < 2.3 { blink(&p, t) }
        if v >= 2.3 { p.eyeDY = CGFloat(4 * power2Out(seg(v, 2.3, 2.45))) }  // look down
        if v >= 2.55 && v < 2.65 {                                           // crouch, gathering
            let c = power3In(seg(v, 2.55, 2.65))
            p.bodyDY = CGFloat(8 * c); p.lArm.dy = CGFloat(4 * c); p.rArm.dy = CGFloat(4 * c)
        } else if v >= 2.65 && v < 3.15 {                                    // the hop
            let h = v < 2.9 ? sineOut(seg(v, 2.65, 2.9)) : 1 - power3In(seg(v, 2.9, 3.15))
            p.gy = CGFloat(-14 * h)
            p.gx += dir * CGFloat(6 * seg(v, 2.65, 3.15))
        } else if v >= 3.15 {                                                // land low into the walk
            let c = power2Out(seg(v, 3.15, 3.4))
            p.gx += dir * 6
            p.bodyDY = CGFloat(9 * c); p.lArm.dy = CGFloat(-2 * c); p.rArm.dy = CGFloat(-2 * c)
            p.legHipPivot = true
            p.eyeDY = CGFloat(4 * (1 - c))
            p.eyeDX = 4 * dir * CGFloat(c)
        }
        return p
    }
    // Crouched scuttle: the body stays low, legs swing from the hip in alternating pairs.
    let w = v - lookDuration
    if w < walkDuration {
        let prog = power1InOut(seg(w, 0, walkDuration - 0.2))
        p.gx += dir * (6 + (walkDistance - 6) * CGFloat(prog))
        p.legHipPivot = true
        let phase = w / 0.26 * 2 * .pi
        let standUp = seg(w, walkDuration - 0.2, walkDuration)
        let low = 9 * (1 - power2Out(standUp))
        p.bodyDY = CGFloat(low + 1.5 * abs(sin(phase)) * (1 - standUp))
        p.eyeDX = 4 * dir
        for i in 0..<4 {
            let s = sin(phase + (i % 2 == 0 ? 0 : .pi)) * (1 - standUp)
            // Alternate pairs: one pair lifts clear of the ground while the other is planted.
            // (The legs reach below the ground while crouched, so lift from the crouch depth.)
            let up: CGFloat = s > 0.15 ? 7 : 0
            p.legLift[i] = CGFloat(low) + up
        }
        p.lArm.dy = CGFloat(-2 * (1 - standUp)); p.rArm.dy = p.lArm.dy
    } else {
        p.gx = startX + dir * walkDistance
        breathe(&p, w - walkDuration)
        blink(&p, t)
    }
    return p
}

private let hammerPeriod = 0.72
private let hammerImpact = 0.58

private func hammerAngle(_ u: Double) -> Double {
    if u < 0.34 { return lerp(95, -35, power2Out(u / 0.34)) }               // wind up
    if u < 0.48 { return -35 - 5 * sin(.pi * (u - 0.34) / 0.14) }           // anticipation
    if u < hammerImpact { return lerp(-35, 95, power3In((u - 0.48) / 0.10)) } // strike
    return 95 - 10 * sin(.pi * (u - hammerImpact) / (hammerPeriod - hammerImpact)) // rebound
}

private func workingPose(_ t: Double) -> Pose {
    var p = Pose()
    let u = fmod(t, hammerPeriod)
    let ang = hammerAngle(u)
    p.rArm.rot = CGFloat(ang)
    p.bodyRot = CGFloat((ang - 30) / 65 * 2.5)
    p.bodyDX = CGFloat((ang - 30) / 65 * 1.5)
    if u >= hammerImpact {
        let k = 1 - (u - hammerImpact) / (hammerPeriod - hammerImpact)
        p.bodySY = 1 - 0.05 * CGFloat(k)
        p.lArm.dy = 2 * CGFloat(k)
    }
    p.eyes = .normal                 // eyes fully open while working
    p.eyeDX = 3
    p.rArmReach = 11                 // hammer arm is longer: reaches a full square out of the body
    for i in 0..<4 { p.legRot[i] = p.bodyRot * 0.8 }
    return p
}

private func waitingPose(_ t: Double) -> Pose {
    var p = Pose()
    breathe(&p, t)
    blink(&p, t)
    p.eyeDY = -2
    // Shrug: both hands fully out (whole 22x22 squares, touching the body). They pop up with
    // the shoulders, hang there a beat, then drop with a little overshoot bounce and rest.
    let u = fmod(t, 1.6)
    var lift = 0.0                                   // + = up
    if u < 0.14 { lift = power2Out(u / 0.14) }                                    // quick pop up
    else if u < 0.55 { lift = 1 }                                                 // hold the shrug
    else if u < 0.68 { lift = lerp(1, -0.45, power3In(seg(u, 0.55, 0.68))) }      // drop
    else if u < 0.84 { lift = lerp(-0.45, 0.15, power2Out(seg(u, 0.68, 0.84))) }  // bounce back up
    else if u < 0.96 { lift = lerp(0.15, 0, power2InOut(seg(u, 0.84, 0.96))) }    // settle
    p.lArm.dx = -11
    p.rArm.dx = 11
    let handsLower: CGFloat = 9                      // whole shrug sits lower on the body
    p.lArm.dy += handsLower - CGFloat(8 * lift)
    p.rArm.dy += handsLower - CGFloat(8 * lift)
    p.bodyDY -= CGFloat(3 * max(0, lift))            // shoulders come up with the hands
    p.eyeDY -= CGFloat(1 * max(0, lift))
    return p
}

// Easter egg dances (tap the mascot 5 times fast; tap again while dancing for the next one).
// Every dance ends with the same finale: a jump with both arms up.
// Arms are 22x22 blocks that rotate around their own centre, so rotating them does little:
// they're placed instead (like the shrug in waitingPose), using the spots below.
private typealias ArmSpot = (x: CGFloat, y: CGFloat)   // x: outwards from the body, y: down
private let armRest: ArmSpot = (0, 0), armOut: ArmSpot = (11, 0), armUp: ArmSpot = (11, -27)
private let armHigh: ArmSpot = (16, -34), armDown: ArmSpot = (8, 12), armHip: ArmSpot = (7, 8)

private func mix(_ a: ArmSpot, _ b: ArmSpot, _ k: Double) -> ArmSpot {
    (a.x + (b.x - a.x) * CGFloat(k), a.y + (b.y - a.y) * CGFloat(k))
}
private func place(_ p: inout Pose, left l: ArmSpot, right r: ArmSpot) {
    p.lArm.dx = -l.x; p.lArm.dy = l.y
    p.rArm.dx = r.x;  p.rArm.dy = r.y
}

private func dancePose(_ style: Int, _ t: Double) -> Pose {
    if t > danceDuration - 0.7 {
        var p = Pose()
        p.eyes = .happy
        let u = seg(t, danceDuration - 0.7, danceDuration - 0.35)
        p.gy = CGFloat(-12 * sin(u * .pi))
        place(&p, left: armHigh, right: armHigh)
        p.bodySY = 1.04
        return p
    }
    switch style % danceStyles {
    case 1: return robotPose(t)
    case 2: return jumpingJackPose(t)
    case 3: return moonwalkPose(t)
    case 4: return discoPose(t)
    default: return groovePose(t)
    }
}

/// Groove: side to side with a hop on every beat, one arm up and the other out, swapping.
private func groovePose(_ t: Double) -> Pose {
    var p = Pose()
    p.eyes = .happy
    let beat = 0.32
    let swing = sin(t * .pi / beat)                 // -1 ... 1, one side per beat
    lean(&p, swing * 0.7)
    p.gx = CGFloat(9 * swing)
    p.gy = CGFloat(-7 * abs(swing))
    let k = (swing + 1) / 2
    place(&p, left: mix(armOut, armUp, k), right: mix(armUp, armOut, k))
    if Int(t / (beat * 4)) % 2 == 1 { p.bodyRot += CGFloat(6 * swing) }   // extra wiggle every other bar
    return p
}

/// Robot: stiff, snapping from one pose to the next on every beat.
private func robotPose(_ t: Double) -> Pose {
    var p = Pose()
    p.eyes = .focused
    let beat = 0.28
    let step = Int(t / beat) % 4
    let snap = seg(fmod(t, beat), 0, 0.05)           // quick snap into each pose
    let poses: [(l: ArmSpot, r: ArmSpot, dx: CGFloat)] = [
        (armUp, armOut, -3), (armUp, armUp, 0), (armOut, armUp, 3), (armDown, armDown, 0),
    ]
    let prev = poses[(step + 3) % 4], cur = poses[step]
    place(&p, left: mix(prev.l, cur.l, snap), right: mix(prev.r, cur.r, snap))
    p.bodyDX = prev.dx + (cur.dx - prev.dx) * CGFloat(snap)
    p.eyeDX = cur.dx * 1.3
    p.gy = step == 3 ? -3 : 0
    p.legLift = step % 2 == 0 ? [4, 0, 4, 0] : [0, 4, 0, 4]
    return p
}

/// Jumping jacks: hop with arms flying up and legs splaying out, land with a squash.
private func jumpingJackPose(_ t: Double) -> Pose {
    var p = Pose()
    p.eyes = .happy
    let u = fmod(t, 0.5) / 0.5
    let open = sin(u * .pi)
    p.gy = CGFloat(-12 * open)
    place(&p, left: mix(armDown, armHigh, open), right: mix(armDown, armHigh, open))
    p.legRot = [-14, -5, 5, 14].map { $0 * CGFloat(open) }
    if u < 0.12 { p.bodySY = 0.92 }
    return p
}

/// Moonwalk: glides one way while facing the other, legs taking turns, then back again.
private func moonwalkPose(_ t: Double) -> Pose {
    var p = Pose()
    let phase = fmod(t, 3.0) / 3.0
    let goingLeft = phase < 0.5
    let k = goingLeft ? phase * 2 : (phase - 0.5) * 2
    p.gx = CGFloat(goingLeft ? 35 - 70 * k : -35 + 70 * k)
    let face: CGFloat = goingLeft ? 1 : -1           // looks opposite to where it's gliding
    p.eyeDX = 4 * face
    p.bodyRot = -4 * face
    let beat = Int(t / 0.22) % 2
    p.legLift = beat == 0 ? [7, 0, 7, 0] : [0, 7, 0, 7]
    let sw = (sin(t * 2 * .pi / 0.44) + 1) / 2
    place(&p, left: mix(armRest, armOut, sw), right: mix(armOut, armRest, sw))
    return p
}

/// Disco: one arm points high up and out, then down across, the other hand on the hip.
private func discoPose(_ t: Double) -> Pose {
    var p = Pose()
    p.eyes = .happy
    let k = sin(t * 2 * .pi / 0.8)                  // -1 ... 1
    let up = (k + 1) / 2
    place(&p, left: armHip, right: mix(armDown, armHigh, up))
    p.bodyRot = CGFloat(5 * k)
    p.bodyDX = CGFloat(3 * k)
    p.gy = CGFloat(-3 * abs(k))
    p.eyeDX = CGFloat(3 * k)
    return p
}

private let celebrateDuration = 3.0   // three full stomp cycles (24 frames x 125 ms)
private let stompFrame = 0.125

private func stompPose(_ f: Int) -> Pose {
    var p = Pose()
    p.eyes = .happy
    let m: CGFloat = f >= 4 ? -1 : 1     // frames 4...7 mirror 0...3
    switch f % 4 {
    case 0:
        p.bodyRot = -6 * m; p.bodyDX = -3 * m
        if m > 0 { p.lArm.rot = 70; p.rArm.rot = 10; p.legLift = [0, 0, 6, 6] }
        else { p.rArm.rot = -70; p.lArm.rot = -10; p.legLift = [6, 6, 0, 0] }
    case 1:
        p.gy = -11; p.bodySY = 1.04; p.lArm.rot = 78; p.rArm.rot = -78
    case 2:
        p.gy = -4; p.lArm.rot = 50; p.rArm.rot = -50
    default:
        p.bodySY = 0.92; p.lArm.rot = 20; p.rArm.rot = -20
    }
    return p
}

// Flag waver, matched to the reference clip: the pole always stays vertical and the flag is
// a sequence of drawn poses (edge-on, streaming right, streaming left, up-left), one per
// 80 ms. The hand pulls against the flag, the body sways opposite to it (feet planted), and
// the low left hand drops when the body shifts left. The first three poses (the flag rising)
// play once, then the loop repeats.
private let flagFrame = 0.08
private enum FlagShape { case limp, half, edge, right, left, leftHigh }
private struct FlagKey { let shape: FlagShape; let sway: CGFloat; let hand: CGFloat; let lhand: CGFloat }
private let flagRise: [FlagKey] = [
    FlagKey(shape: .limp, sway: 0, hand: 0, lhand: 0),
    FlagKey(shape: .half, sway: 0, hand: 0, lhand: 0),
    FlagKey(shape: .edge, sway: -2, hand: -1, lhand: 0),
]
private let flagLoop: [FlagKey] = [
    FlagKey(shape: .right, sway: -5, hand: -3, lhand: 4),
    FlagKey(shape: .right, sway: -5, hand: -4, lhand: 4),
    FlagKey(shape: .edge, sway: 0, hand: 0, lhand: 0),
    FlagKey(shape: .edge, sway: 0, hand: 0, lhand: 0),
    FlagKey(shape: .left, sway: 4, hand: 3, lhand: 0),
    FlagKey(shape: .left, sway: 4, hand: 4, lhand: 0),
    FlagKey(shape: .leftHigh, sway: 4, hand: 5, lhand: 0),
    FlagKey(shape: .leftHigh, sway: 0, hand: 5, lhand: 0),
    FlagKey(shape: .edge, sway: 0, hand: 0, lhand: 0),
]

private func flagKey(_ tf: Double) -> FlagKey {
    let step = Int(tf / flagFrame)
    return step < flagRise.count ? flagRise[step] : flagLoop[(step - flagRise.count) % flagLoop.count]
}

private func flagPose(_ tf: Double) -> Pose {
    var p = Pose()
    let k = flagKey(tf)
    p.eyes = .happy
    p.rArmHidden = true
    p.bodyDX = k.sway
    p.legUpperDX = k.sway
    p.lArm.dx = -11                            // left hand fully out: the whole 22x22 square
    p.lArm.dy = 10 + k.lhand
    return p
}

/// Flag cells for a pose as (column, row): column 0 is the pole, negative is left;
/// row 0 is level with the top of the pole and rows grow downwards. Outlines traced from
/// the reference clip (cells are ~0.4 of a leg wide, the flag ~11 cells across).
private func flagCells(_ shape: FlagShape) -> [(Int, Int)] {
    var cells: [(Int, Int)] = []
    func column(_ c: Int, _ top: Int, _ bottom: Int, ragged: Bool = false) {
        guard bottom >= top else { return }
        for r in top...bottom where !(ragged && (r - top) % 2 == 1) { cells.append((c, r)) }
    }
    switch shape {
    case .limp:                                    // hanging down the pole
        column(1, 0, 4)
        column(2, 1, 5, ragged: true)
    case .half:                                    // lifting out to the right, still drooping
        for c in 1...5 { column(c, c / 2, c / 2 + 3, ragged: c == 5) }
    case .edge:                                    // turning through: a stub left, bulk right
        column(-1, 0, 3)
        for c in 1...4 { column(c, c / 3, 5 - c / 2, ragged: c == 4) }
    case .right:                                   // streaming right, sloping down to the tip
        for c in 1...7 { let top = max(0, (c - 2) / 2); column(c, top, top + 3, ragged: c == 7) }
    case .left:                                    // streaming left, the far end curling down
        for c in 1...6 {
            let top = c <= 4 ? 0 : c - 4
            let bottom = c <= 3 ? 3 : c
            column(-c, top, bottom, ragged: c == 6)
        }
    case .leftHigh:                                // whipped up-left, far end flicked up a row
        for c in 1...7 {
            let top = c >= 4 ? -1 : 0
            let bottom = c <= 3 ? 4 : 3
            column(-c, top, bottom, ragged: c == 7)
        }
    }
    return cells
}

/// How far up the view reaches: zooms out for the flag so the pole fits in the 30 pt bar.
private func viewTop(_ sc: Scene) -> CGFloat {
    if sc.dance != nil { return -40 }             // room for the hops and raised arms
    if sc.special == .coffee || sc.special == .lunch || sc.special == .charge { return -34 }
    if sc.costume != nil, sc.mood != .done { return -38 }   // room for the hat
    if sc.sleeping { return -30 }                  // room for the zzz
    if sc.rain || sc.music { return -40 }          // room for the umbrella / the notes
    if sc.accessories.contains(where: { $0.slot == .head }) { return -30 }
    guard sc.mood == .done else { return G.viewTop }
    let celebrateTop: CGFloat = -80     // room for the reaching hand and the confetti
    if sc.t <= celebrateDuration { return celebrateTop }
    return CGFloat(lerp(Double(celebrateTop), -38, power2InOut(seg(sc.t - celebrateDuration, 0, 0.35))))
}

// MARK: - Renderer

enum Renderer {
    /// Drawing on a light background (the app window in light mode): white details go grey.
    static var onLight = false

    /// Draws the scene into `bounds` of a flipped view.
    static func draw(_ c: CGContext, bounds: CGRect, scene: Scene, compact: Bool, text: Bool = true) {
        let s0 = bounds.height / G.viewUnits
        let top = viewTop(scene)
        let s = bounds.height / (G.ground + 3 - top)
        let keepCentre = G.body.midX * (s0 - s)     // zooming keeps the mascot centred where it was
        let x0: CGFloat = (compact ? bounds.minX + 2 + 10 * s0 : bounds.minX + 8 + 22 * s0) + keepCentre

        if !compact && text {
            drawText(scene, x: bounds.minX + 8 + 22 * s0 + 206 * s0 + 10, maxX: bounds.maxX - 6, bounds: bounds)
        }

        c.saveGState()
        c.clip(to: bounds)
        c.translateBy(x: x0, y: bounds.minY - top * s)
        c.scaleBy(x: s, y: s)
        drawStage(c, scene, compact: compact)
        c.restoreGState()
    }

    private static var costume: Costume?
    private static var accessories: [Accessory] = []
    private static var umbrella = false

    private static func drawStage(_ c: CGContext, _ sc: Scene, compact: Bool) {
        costume = sc.costume
        accessories = sc.accessories
        umbrella = sc.rain && sc.special == nil && sc.dance == nil
        if sc.rain { drawRain(c, sc.t) }
        defer { if sc.sweat { drawSweat(c, sc.t) } }
        let t = sc.t
        if let sp = sc.special, sc.dance == nil {
            let u = sc.specialT
            switch sp {
            case .coffee: drawMascot(c, coffeePose(u), bodyProp: { c in drawCoffee(c, u) })
            case .lunch: drawMascot(c, lunchPose(u), bodyProp: { c in drawLunch(c, u) })
            case .charge: drawBolt(c, u); drawMascot(c, chargePose(u))
            case .facepalm: drawMascot(c, facepalmPose(u), bodyProp: { c in drawPalm(c, u) })
            }
            return
        }
        if sc.mood == .idle, sc.sleeping {
            drawMascot(c, sleepPose(t))
            drawZzz(c, t)
            return
        }
        if sc.mood == .idle, sc.dance == nil, sc.music {
            drawMascot(c, musicPose(t))
            drawNotes(c, t)
            return
        }
        if sc.mood == .idle, sc.dance == nil, sc.sad {
            drawMascot(c, sadPose(t), bodyProp: { c in drawTear(c, t) })
            return
        }
        if let d = sc.dance {
            if !sc.plain { drawConfetti(c, d) }
            drawMascot(c, dancePose(sc.danceStyle, d))
            return
        }
        switch sc.mood {
        case .idle:
            var p = idlePose(t)
            if compact { p.gx = 0 }
            drawMascot(c, p)

        case .waiting:
            let p = waitingPose(t)
            drawMascot(c, p)
            drawBubble(c, t)

        case .working:
            if !compact { drawWall(c, t) }
            drawMascot(c, workingPose(t), prop: drawHammer)
            drawSparks(c, t)

        case .done:
            drawConfetti(c, t)      // behind the mascot
            if t < celebrateDuration {
                drawStompSprite(c, Int(t / stompFrame) % 8)
            } else {
                let tf = t - celebrateDuration
                drawMascot(c, flagPose(tf), bodyProp: { c in drawFlag(c, tf) })
            }
        }
    }

    // MARK: Mascot

    private static func applyArm(_ c: CGContext, _ a: ArmPose, pivot: CGPoint) {
        c.translateBy(x: a.dx, y: a.dy)
        c.translateBy(x: pivot.x, y: pivot.y)
        c.rotate(by: rad(a.rot))
        c.translateBy(x: -pivot.x, y: -pivot.y)
    }

    private static func applyBody(_ c: CGContext, _ p: Pose) {
        c.translateBy(x: p.bodyDX, y: p.bodyDY)
        c.translateBy(x: G.bodyPivot.x, y: G.bodyPivot.y)
        c.rotate(by: rad(p.bodyRot))
        c.scaleBy(x: 1, y: p.bodySY)
        c.translateBy(x: -G.bodyPivot.x, y: -G.bodyPivot.y)
    }

    static func drawMascot(_ c: CGContext, _ p: Pose, prop: ((CGContext) -> Void)? = nil,
                           bodyProp: ((CGContext) -> Void)? = nil) {
        c.saveGState()
        c.translateBy(x: p.gx, y: p.gy)

        // Legs pivot at the feet and are clipped at the ground so stretching never pokes through.
        c.saveGState()
        c.clip(to: CGRect(x: -60, y: -80, width: 300, height: 80 + G.ground))
        c.setFillColor(C.clay)
        for i in 0..<4 {
            c.saveGState()
            if p.legHipPivot {
                c.translateBy(x: G.legX[i] + G.legW / 2, y: G.hip + p.bodyDY)
                c.rotate(by: rad(p.legRot[i]))
                let len = G.ground - G.hip - p.legLift[i]
                c.fill(CGRect(x: -G.legW / 2, y: -6, width: G.legW, height: len + 6))
                c.restoreGState()
                continue
            }
            c.translateBy(x: G.legX[i] + G.legW / 2, y: G.ground)
            c.rotate(by: rad(p.legRot[i]))
            c.scaleBy(x: 1, y: p.legSY[i])
            let full = G.ground - G.hip + 6
            if p.legUpperDX != 0 {
                let foot: CGFloat = 9
                c.fill(CGRect(x: -G.legW / 2, y: -foot, width: G.legW, height: foot))
                c.fill(CGRect(x: -G.legW / 2 + p.legUpperDX, y: -full, width: G.legW, height: full - foot + 0.5))
            } else {
                c.fill(CGRect(x: -G.legW / 2, y: -full, width: G.legW, height: full - p.legLift[i]))
            }
            c.restoreGState()
        }
        c.restoreGState()

        c.saveGState()
        applyBody(c, p)
        c.setFillColor(C.clay)
        var arms = [(p.lArm, G.lArm, G.lPivot)]
        if !p.rArmHidden {
            var r = G.rArm; r.size.width += p.rArmReach
            arms.append((p.rArm, r, G.rPivot))
        }
        for (arm, rect, pivot) in arms {
            c.saveGState(); applyArm(c, arm, pivot: pivot); c.fill(rect); c.restoreGState()
        }
        c.fill(G.body)
        drawEyes(c, p)
        for a in accessories where !(a.slot == .head && costume != nil) { drawAccessory(c, a, p) }
        if let k = costume { drawCostume(c, k, p) }
        if umbrella { drawUmbrella(c) }
        bodyProp?(c)
        if let prop {
            c.saveGState(); applyArm(c, p.rArm, pivot: G.rPivot); prop(c); c.restoreGState()
        }
        c.restoreGState()
        c.restoreGState()
    }

    private static func drawEyes(_ c: CGContext, _ p: Pose) {
        c.setFillColor(C.eye)
        c.setStrokeColor(C.eye)
        for ex in G.eyeX {
            let x = ex + p.eyeDX, y = G.eyeY + p.eyeDY
            switch p.eyes {
            case .normal:
                let h = G.eyeSize * p.blink
                c.fill(CGRect(x: x, y: y + (G.eyeSize - h) / 2, width: G.eyeSize, height: h))
            case .focused:
                c.fill(CGRect(x: x, y: y + 3, width: G.eyeSize, height: 6))
            case .happy:
                // Pixel ^ made of 6-unit blocks: a bar with a block under each end.
                // Nudged slightly towards the middle of the face.
                // Centred 22 units either side of the middle of the face.
                let cx = (ex < G.body.midX ? G.body.midX - 24 : G.body.midX + 24) + p.eyeDX
                let topGap: CGFloat = 8.5
                let hy = G.body.minY + topGap + p.eyeDY
                c.fill(CGRect(x: cx - 6, y: hy, width: 12, height: 6))
                c.fill(CGRect(x: cx - 12, y: hy + 6, width: 6, height: 6))
                c.fill(CGRect(x: cx + 6, y: hy + 6, width: 6, height: 6))
            }
        }
    }

    // MARK: Props (drawn in right-arm space; hand is around x 98...116, y 26...42)

    private static func drawHammer(_ c: CGContext) {
        // Drawn for the long (reaching) arm: the hand end is at x 107...118.
        c.setFillColor(C.wood)
        c.fill(CGRect(x: 110, y: 4, width: 5, height: 30))
        c.setFillColor(C.steel)
        c.fill(CGRect(x: 101, y: -4, width: 23, height: 11))
        c.setFillColor(C.steelDark)
        c.fill(CGRect(x: 119, y: -4, width: 5, height: 11))
        // The whole arm is drawn again on top, from inside the body to the hand, so it stays
        // joined to the body however far it swings (no gap at the shoulder).
        c.setFillColor(C.clay)
        c.fill(CGRect(x: G.rArm.minX, y: G.rArm.minY, width: G.rArm.width + 11, height: G.rArm.height))
    }

    /// Drawn in body space: raised hand on the body's top-right corner, a vertical pole, and
    /// the flag as 5-unit checker cells (white and grey, since the Touch Bar is black).
    private static func drawFlag(_ c: CGContext, _ tf: Double) {
        let k = flagKey(tf)
        let g: CGFloat = 6.5                     // big flag cells, fewer of them
        // Hand sticks out of the body's right side at arm height, gripping the pole.
        let handTop: CGFloat = G.rArm.minY
        let hx = G.rArm.minX + k.hand
        c.setFillColor(C.clay)
        c.fill(CGRect(x: hx, y: handTop, width: G.rArm.width, height: G.rArm.height))

        // When the flag whips up-left, the top of the pole kicks one cell out to the right of
        // the part in the hand, leaving a step in the pole (as in the reference).
        let poleX = hx + 15
        let topShift: CGFloat = k.shape == .leftHigh ? g : 0
        let poleTopY: CGFloat = handTop - 7 * g
        for (col, row) in flagCells(k.shape) {
            c.setFillColor((row + col) % 2 == 0 ? C.paper : C.flagDark)
            c.fill(CGRect(x: poleX + topShift + CGFloat(col) * g, y: poleTopY + CGFloat(row) * g,
                          width: g, height: g))
        }
        c.setFillColor(C.whitePole)     // white pole
        var y = poleTopY
        while y < handTop {
            let lower = y >= handTop - 3 * g
            c.fill(CGRect(x: lower ? poleX : poleX + topShift, y: y, width: g, height: g + 0.3))
            y += g
        }
    }

    // MARK: World effects

    private static func drawWall(_ c: CGContext, _ t: Double) {
        // A brick lands every second hammer strike; the wall resets after 16 bricks.
        let strikes = t < hammerImpact ? 0 : Int((t - hammerImpact) / hammerPeriod) + 1
        let n = (strikes / 2) % 17
        for i in 0..<n {
            let row = i / 4, col = i % 4
            var y = G.ground - CGFloat(row + 1) * 8 + 1
            let x = 135 + CGFloat(col) * 13 + (row % 2 == 1 ? 6 : 0)
            var color = C.brick
            if i == n - 1 {
                let landed = hammerImpact + Double(2 * n - 1) * hammerPeriod
                let k = clamp01((t - landed) / 0.16)
                y -= CGFloat(14 * (1 - k) * (1 - k))
                if t - landed < 0.5 { color = C.brickNew }
            }
            c.setFillColor(color)
            c.fill(CGRect(x: x, y: y, width: 12, height: 7))
        }
    }

    private static func drawSparks(_ c: CGContext, _ t: Double) {
        guard t >= hammerImpact else { return }
        let k = Int((t - hammerImpact) / hammerPeriod)
        let age = t - (hammerImpact + Double(k) * hammerPeriod)
        guard age < 0.26 else { return }
        var rng = LCG(k)
        for i in 0..<6 {
            let ang = -Double.pi * (0.15 + 0.7 * rng.next())
            let v = 90 + 80 * rng.next()
            let x = 133 + cos(ang) * v * age
            let y = 52 + sin(ang) * v * age + 260 * age * age
            c.setFillColor(i % 2 == 0 ? C.gold : C.paper)
            let sz: CGFloat = age < 0.15 ? 4 : 3
            c.fill(CGRect(x: (x / 2).rounded() * 2, y: (y / 2).rounded() * 2, width: sz, height: sz))
        }
    }

    // MARK: Celebration (sprite frames measured from the reference clip)

    /// One stomp frame. Drawn on the reference's pixel grid: P = one leg width, x in pixels
    /// from the body's left edge, y in pixels up from the ground. Frames: 0 squat, 1-3 reach
    /// up-right (the tilt is drawn as half-pixel steps, not a rotation), 4 squat, 5-7 mirrored.
    private static func drawStompSprite(_ c: CGContext, _ frame: Int) {
        let P: CGFloat = G.legW
        let mirrored = frame >= 5
        let f = frame >= 4 ? frame - 4 : frame
        func px(_ x: CGFloat) -> CGFloat { mirrored ? 8 - x : x }
        // Pieces are collected and filled as one shape, so touching columns have no seams.
        var rects: [CGRect] = []
        func cell(_ x0: CGFloat, _ y0: CGFloat, _ x1: CGFloat, _ y1: CGFloat) {
            let a = px(x0), b = px(x1)
            rects.append(CGRect(x: G.body.minX + min(a, b) * P, y: G.ground - y1 * P,
                                width: abs(b - a) * P, height: (y1 - y0) * P))
        }
        var eyes: [(CGFloat, CGFloat)] = []
        if f == 0 {
            // Squat: low body, both hands straight out as full squares, stubby legs.
            for lx in [0, 2, 5, 7] as [CGFloat] { cell(lx, 0, lx + 1, 1.5) }
            cell(0, 1, 8, 6.75)
            cell(-2, 1.75, 0, 3.75)
            cell(8, 1.75, 10, 3.75)
            eyes = [(0.9, 3.75), (5.9, 3.75)]
        } else {
            let reachHigh = f == 2
            let lift: CGFloat = f == 3 ? 0.3 : (f == 2 ? 0.3 : 0)   // stomp: far legs leave the ground
            let drop: CGFloat = reachHigh ? -0.25 : 0
            // Legs: near pair planted, far pair (under the raised hand) a little shorter.
            cell(0, 0, 1, 2.6); cell(2, 0, 3, 2.6)
            cell(5, lift, 6, 3.1); cell(7, lift, 8, 3.1)
            // Body columns step up towards the raised hand.
            cell(0, 2.33 + drop, 2, 8.5 + drop)
            cell(2, 2.33 + drop, 4, 9.0 + drop)
            cell(4, 2.8 + drop, 8, 9.5 + drop)
            // Raised hand: a tall block on the top corner; angled further out when reaching high.
            if reachHigh {
                cell(7.5, 8.2, 8, 9.6)
                cell(7.9, 8.25, 9.5, 10.45)
                cell(8, 7.9, 9.0, 8.3)
                cell(8, 7.6, 8.5, 7.95)
            } else {
                cell(7.75, 7.5, 9.75, 10.4)
            }
            // Other hand sticks straight out (lower on the high reach).
            if reachHigh { cell(-2, 2.9, 0, 4.9) } else { cell(-2, 4.25, 0, 6.3) }
            eyes = [(0.9, 6.45 + drop), (6.0, 7.5 + drop)]
        }
        c.setFillColor(C.clay)
        c.beginPath(); c.addRects(rects); c.fillPath()
        rects.removeAll()
        for (ex, ey) in eyes { cell(ex, ey, ex + 1, ey + 1) }
        c.setFillColor(C.eye)
        c.beginPath(); c.addRects(rects); c.fillPath()
    }

    /// Confetti burst sprite, transcribed from the reference's 8 frames. Each frame is a fixed
    /// scatter of 12 px squares (pairs make the bars and diagonals) in a 235 px cell: a tight
    /// cluster that spreads, drifts down and thins out to one dot. The whole cell moves through
    /// the air with the article's particleYOffsets. 0 = orange, 1 = pink, 2 = blue.
    private static let burstY: [CGFloat] = [-65, -72, -76, -70, -58, -42, -22, 0]
    private static let burstFrames: [[(CGFloat, CGFloat, Int)]] = [
        [(43, 39, 0), (55, 39, 0), (103, 44, 1), (91, 56, 1), (18, 72, 2), (18, 84, 2),
         (56, 72, 1), (56, 84, 1), (103, 86, 0), (91, 98, 0), (30, 109, 2), (42, 121, 2),
         (113, 119, 2), (101, 131, 2)],
        [(67, 20, 0), (79, 20, 0), (135, 20, 1), (147, 20, 1), (67, 46, 1), (79, 58, 1),
         (19, 51, 2), (31, 63, 2), (114, 85, 0), (126, 85, 0), (54, 109, 2), (66, 109, 2),
         (149, 121, 2), (161, 133, 2)],
        [(81, 21, 0), (69, 33, 0), (149, 32, 1), (161, 44, 1), (69, 65, 1), (81, 65, 1),
         (12, 78, 2), (24, 78, 2), (116, 86, 0), (128, 98, 0), (55, 109, 2), (43, 121, 2),
         (163, 127, 2), (163, 139, 2)],
        [(73, 26, 0), (73, 38, 0), (204, 34, 1), (204, 46, 1), (67, 66, 1), (55, 78, 1),
         (17, 92, 2), (140, 92, 0), (152, 92, 0), (37, 119, 2), (37, 131, 2),
         (198, 136, 2), (186, 148, 2)],
        [(70, 56, 0), (82, 68, 0), (204, 88, 1), (70, 109, 1), (17, 120, 2), (157, 127, 0),
         (32, 154, 2), (198, 172, 2), (186, 184, 2)],
        [(59, 99, 0), (189, 127, 1), (17, 193, 2), (177, 222, 2)],
        [(17, 149, 0), (147, 176, 1)],
        [(17, 203, 1)],
    ]
    private static let confettiColors: [CGColor] = [rgb(0xD97757), rgb(0xC46686), rgb(0x6A9BCC)]

    private static func drawConfetti(_ c: CGContext, _ t: Double) {
        // Burst 1 fires one frame in, when the right hand is up; burst 2 (mirrored, from the
        // left) fires six frames in, at the opposite stomp. Each repeats every 8 frames.
        let cycle = 8 * stompFrame
        let k: CGFloat = 0.42                      // reference px -> mascot units (square ~ half a leg)
        let cellW = 235 * k
        let sq = 12 * k
        for (delay, mirrored) in [(stompFrame, false), (6 * stompFrame, true)] {
            guard t >= delay else { continue }
            let n = floor((t - delay) / cycle)
            let start = delay + n * cycle
            guard start < celebrateDuration else { continue }
            let frame = Int((t - start) / stompFrame)
            guard frame < 8 else { continue }
            let cellX = mirrored ? G.body.midX + 15 - cellW : G.body.midX - 15
            let cellY: CGFloat = -40 + burstY[frame] * 0.6
            for (x, y, col) in burstFrames[frame] {
                let lx = mirrored ? cellW - x * k - sq : x * k      // scale(-1, 1) for burst 2
                c.setFillColor(confettiColors[col])
                c.fill(CGRect(x: cellX + lx, y: cellY + y * k, width: sq, height: sq))
            }
        }
    }

    /// Pixel "?" in the mascot's orange, synced to the shrug: it pops up and tips over as the
    /// hands go up, wobbles while the shrug is held, and lands with a little bounce.
    private static let questionGlyph = [
        ".###.",
        "#...#",
        "....#",
        "..##.",
        "..#..",
        ".....",
        "..#..",
    ]
    private static func drawBubble(_ c: CGContext, _ t: Double) {
        let u = fmod(t, 1.6)
        var hop = 0.0, tilt = 0.0
        if u < 0.16 { hop = sin(u / 0.16 * .pi / 2) }                                  // pop up
        else if u < 0.55 { hop = 1; tilt = 12 * sin((u - 0.16) / 0.39 * 2 * .pi) }    // wobble
        else if u < 0.7 { hop = 1 - power3In(seg(u, 0.55, 0.7)) * 1.25 }               // drop
        else if u < 0.86 { hop = lerp(-0.25, 0, power2Out(seg(u, 0.7, 0.86))) }       // bounce
        let px: CGFloat = 4
        let w = px * 5, h = px * 7
        let origin = CGPoint(x: 114, y: -12 - CGFloat(hop) * 5)
        c.saveGState()
        c.translateBy(x: origin.x + w / 2, y: origin.y + h)          // tip from the bottom dot
        c.rotate(by: rad(CGFloat(tilt)))
        c.translateBy(x: -w / 2, y: -h)
        c.setFillColor(C.clay)
        var rects: [CGRect] = []
        for (r, row) in questionGlyph.enumerated() {
            for (col, ch) in row.enumerated() where ch == "#" {
                rects.append(CGRect(x: CGFloat(col) * px, y: CGFloat(r) * px, width: px, height: px))
            }
        }
        c.beginPath(); c.addRects(rects); c.fillPath()
        c.restoreGState()
    }

    // MARK: Text

    static var workingTitleWidth: CGFloat = 82

    /// The mascot alone, centred in `bounds` (the app window's animation gallery).
    /// `stayPut`: no idle stroll / brick wall (small spots like the menu bar panel).
    static func drawCentered(_ c: CGContext, bounds: CGRect, scene: Scene, stayPut: Bool = false) {
        let top = viewTop(scene)
        let s = bounds.height / (G.ground + 3 - top)
        c.saveGState()
        c.clip(to: bounds)
        c.translateBy(x: bounds.midX - G.body.midX * s, y: bounds.minY - top * s)
        c.scaleBy(x: s, y: s)
        drawStage(c, scene, compact: stayPut)
        c.restoreGState()
    }

    /// Where the status text starts in the full bar.
    static func textX(height: CGFloat = 30) -> CGFloat { 8 + 22 * (height / G.viewUnits) + 206 * (height / G.viewUnits) + 10 }

    /// Width the full bar needs so the whole title and subtitle are visible (mirrors drawText).
    static func neededWidth(_ sc: Scene, height: CGFloat = 30) -> CGFloat {
        let s0 = height / G.viewUnits
        let x = 8 + 22 * s0 + 206 * s0 + 10
        let title = NSAttributedString(string: sc.title, attributes: [.font: NSFont.systemFont(ofSize: 14, weight: .semibold)]).size().width
        let col = sc.mood == .working ? max(workingTitleWidth, title) : title
        let sub = NSAttributedString(string: sc.subtitle, attributes: [.font: NSFont.systemFont(ofSize: 12, weight: .regular)]).size().width
        return ceil(x + col + 10 + sub + 8)
    }

    private static func drawText(_ sc: Scene, x: CGFloat, maxX: CGFloat, bounds: CGRect) {
        let title = NSAttributedString(string: sc.title, attributes: [
            .font: NSFont.systemFont(ofSize: 14, weight: .semibold),
            .foregroundColor: NSColor.white,
        ])
        let para = NSMutableParagraphStyle()
        para.lineBreakMode = .byTruncatingTail
        let sub = NSAttributedString(string: sc.subtitle, attributes: [
            .paragraphStyle: para,
            .font: NSFont.systemFont(ofSize: 12, weight: .regular),
            .foregroundColor: sc.alert ? NSColor(srgbRed: 1, green: 0.45, blue: 0.4, alpha: 1) : NSColor(white: 1, alpha: 0.6),
        ])
        let th = title.size().height
        let y = bounds.midY - th / 2
        title.draw(at: NSPoint(x: x, y: y))
        // While working, the subtitle sits after a fixed column (wide enough for the longest
        // spinner verb plus "..."), so it doesn't jump as the words and dots change.
        let titleCol = sc.mood == .working ? workingTitleWidth : title.size().width
        let subX = x + titleCol + 10
        sub.draw(with: NSRect(x: subX, y: y + (th - sub.size().height) / 2 + 0.5, width: max(0, maxX - subX), height: sub.size().height),
                 options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
    }
}


// MARK: - Extra scenes: sleep, coffee, lunch, charging, facepalm, costumes

private func px(_ c: CGContext, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ col: CGColor) {
    c.setFillColor(col)
    c.fill(CGRect(x: x, y: y, width: w, height: h))
}

private enum C2 {
    static var white: CGColor { Renderer.onLight ? rgb(0xA39C90) : rgb(0xF4F1EA) }
    static let red = rgb(0xD64541)
    static let gold = rgb(0xF2C14E)
    static let blue = rgb(0x6FB7E8)
    static let pink = rgb(0xE86FA8)
    static let straw = rgb(0xE8C77A)
    static let strawDark = rgb(0xC9A04E)
    static let purple = rgb(0x7D4CA8)
    static let night = rgb(0x3B2A4A)
    static let orange = rgb(0xF28C38)
    static let coffee = rgb(0x6B4226)
    static let green = rgb(0x8BD17C)
    static let drop = rgb(0x7FC8F8)
}

/// Dozing: eyes shut, slow deep breaths, sunk a little lower.
func sleepPose(_ t: Double) -> Pose {
    var p = Pose()
    let b = sin(t * 2 * .pi / 4.2)
    p.blink = 0.12
    p.eyeDY = 3
    p.bodyDY = 3 + CGFloat(1.5 * b)
    p.bodySY = 1 + 0.025 * CGFloat(b)
    p.lArm.dy = 4; p.rArm.dy = 4
    return p
}

/// Coffee: cup in the right hand, lifted for a sip now and then.
func coffeePose(_ t: Double) -> Pose {
    var p = Pose()
    let u = fmod(t, 2.6)
    let sip = u > 1.4 && u < 2.2 ? sin(seg(u, 1.4, 2.2) * .pi) : 0
    p.rArm.dx = 6; p.rArm.dy = CGFloat(6 - 16 * sip)
    p.eyes = sip > 0.5 ? .happy : .normal
    p.eyeDX = 2
    p.bodyRot = CGFloat(-2 * sip)
    breathe(&p, t)
    return p
}

/// Lunch: a bowl held in front, the spoon hand going up and down.
func lunchPose(_ t: Double) -> Pose {
    var p = Pose()
    p.eyes = .happy
    let bite = max(0, sin(t * 2 * .pi / 1.1))
    p.lArm.dx = 10; p.lArm.dy = 16
    p.rArm.dx = -8; p.rArm.dy = CGFloat(16 - 14 * bite)
    p.eyeDY = 2
    p.gy = CGFloat(-1.5 * bite)
    return p
}

/// Charging: catches a lightning bolt and gets a jolt of energy.
func chargePose(_ t: Double) -> Pose {
    var p = Pose()
    let k = fmod(t, 1.2)
    let jolt = k > 0.55 && k < 0.85 ? sin(seg(k, 0.55, 0.85) * .pi) : 0
    p.eyes = jolt > 0 ? .happy : .normal
    p.eyeDX = jolt > 0 ? 0 : 4
    p.gy = CGFloat(-9 * jolt)
    p.lArm.dx = CGFloat(-11 * jolt); p.lArm.dy = CGFloat(-20 * jolt)
    p.rArm.dx = CGFloat(11 * jolt); p.rArm.dy = CGFloat(-20 * jolt)
    p.bodySY = 1 + 0.05 * CGFloat(jolt)
    return p
}

/// Facepalm: the right hand comes up over the eye, body slumps.
func facepalmPose(_ t: Double) -> Pose {
    var p = Pose()
    let up = power2Out(seg(t, 0, 0.25))
    p.rArmHidden = up > 0.5            // the hand over the face is drawn on top (drawPalm)
    p.rArm.dx = CGFloat(-12 * up); p.rArm.dy = CGFloat(-15 * up)
    p.bodyRot = CGFloat(-4 * up)
    p.bodyDY = CGFloat(3 * up)
    p.eyeDY = CGFloat(3 * up)
    p.blink = 1 - 0.6 * CGFloat(up)
    p.lArm.dy = CGFloat(4 * up)
    let shake = t > 0.4 ? sin((t - 0.4) * 2 * .pi / 0.5) : 0     // slow head shake
    p.bodyDX = CGFloat(2 * shake)
    return p
}

extension Renderer {
    /// Little pixel "z"s drifting up and to the right.
    static func drawZzz(_ c: CGContext, _ t: Double) {
        for i in 0..<3 {
            let k = fmod(t / 2.4 + Double(i) / 3, 1)
            let s = CGFloat(4 + 3 * k)
            let x = 100 + CGFloat(22 * k), y = 4 - CGFloat(38 * k)
            let a = CGFloat(k < 0.15 ? k / 0.15 : (k > 0.75 ? (1 - k) / 0.25 : 1))
            let col = C2.white.copy(alpha: a) ?? C2.white
            px(c, x, y, s * 3, s, col)                      // top bar
            px(c, x + s * 2, y + s, s, s, col)              // diagonal
            px(c, x + s, y + s * 2, s, s, col)
            px(c, x, y + s * 3, s * 3, s, col)              // bottom bar
        }
    }

    /// The facepalm hand, over the right eye, a shade darker so it reads against the face.
    static func drawPalm(_ c: CGContext, _ t: Double) {
        let up = power2Out(seg(t, 0, 0.25))
        guard up > 0.5 else { return }
        px(c, 70, 5 + CGFloat(10 * (1 - up)), 24, 22, rgb(0xC0613F))
        px(c, 92, 14, 10, 14, rgb(0xC0613F))          // wrist back to the body edge
    }

    static func drawSweat(_ c: CGContext, _ t: Double) {
        let k = fmod(t, 1.6) / 1.6
        let y = -2 + CGFloat(16 * k)
        let col = C2.drop.copy(alpha: CGFloat(1 - k)) ?? C2.drop
        px(c, 100, y, 5, 5, col)
        px(c, 101, y - 3, 3, 3, col)
    }

    /// Mug in the right hand (drawn in body space, following the hand).
    static func drawCoffee(_ c: CGContext, _ t: Double) {
        let u = fmod(t, 2.6)
        let sip = u > 1.4 && u < 2.2 ? sin(seg(u, 1.4, 2.2) * .pi) : 0
        let hx: CGFloat = 85 + 6 + 20, hy: CGFloat = 22 + CGFloat(6 - 16 * sip)
        px(c, hx, hy - 4, 16, 18, C2.white)                // mug
        px(c, hx + 16, hy + 1, 5, 9, C2.white)             // handle
        px(c, hx + 2, hy - 4, 12, 3, C2.coffee)            // coffee
        for i in 0..<2 {                                    // steam
            let k = fmod(t * 0.9 + Double(i) * 0.5, 1)
            let a = CGFloat(1 - k) * 0.8
            px(c, hx + 4 + CGFloat(i) * 6 + CGFloat(2 * sin(k * 6)), hy - 10 - CGFloat(18 * k), 3, 5, C2.white.copy(alpha: a) ?? C2.white)
        }
    }

    /// Bowl in front with food and steam; a spoon in the right hand.
    static func drawLunch(_ c: CGContext, _ t: Double) {
        let bite = max(0, sin(t * 2 * .pi / 1.1))
        px(c, 24, 44, 60, 6, C2.green)                       // food
        px(c, 38, 42, 10, 4, C2.red)
        px(c, 58, 41, 9, 5, C2.gold)
        px(c, 20, 48, 68, 10, C2.white)                      // bowl
        px(c, 28, 58, 52, 6, C2.white)
        let sx: CGFloat = 70, sy: CGFloat = 30 - CGFloat(14 * bite)
        px(c, sx, sy, 4, 18, rgb(0xA7AFB8))                  // spoon
        px(c, sx - 2, sy - 4, 8, 6, rgb(0xA7AFB8))
        for i in 0..<3 {
            let k = fmod(t * 0.8 + Double(i) / 3, 1)
            px(c, 32 + CGFloat(i) * 16 + CGFloat(2 * sin(k * 7)), 36 - CGFloat(26 * k), 3, 5, C2.white.copy(alpha: CGFloat(1 - k) * 0.7) ?? C2.white)
        }
    }

    /// A lightning bolt flying in from the right and into the mascot, once per 1.2 s.
    static func drawBolt(_ c: CGContext, _ t: Double) {
        let k = fmod(t, 1.2) / 0.55
        guard k < 1 else { return }
        let x = 190 - CGFloat(120 * power2InOut(min(1, k))), y: CGFloat = 8
        let rects: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [(6, 0, 8, 6), (3, 6, 8, 6), (0, 12, 14, 5), (6, 17, 7, 6), (4, 23, 6, 6)]
        for r in rects { px(c, x + r.0, y + r.1, r.2, r.3, C2.gold) }
    }

    /// Hats and masks for special days, drawn in body space (body spans x 11...96, y 0...60).
    static func drawCostume(_ c: CGContext, _ k: Costume, _ p: Pose) {
        switch k {
        case .party:
            let rows: [(CGFloat, CGFloat)] = [(6, -30), (14, -24), (22, -18), (30, -12), (38, -6)]
            for (i, r) in rows.enumerated() { px(c, 53.5 - r.0 / 2, r.1, r.0, 6, i % 2 == 0 ? C2.gold : C2.blue) }
            px(c, 49.5, -37, 8, 7, C2.pink)
        case .santa:
            px(c, 22, -14, 64, 8, C2.red)
            px(c, 32, -21, 46, 7, C2.red)
            px(c, 46, -27, 34, 6, C2.red)
            px(c, 74, -24, 16, 6, C2.red)                    // tip flopping right
            px(c, 88, -27, 10, 10, C2.white)                 // pompom
            px(c, 14, -6, 80, 8, C2.white)                   // brim
        case .straw:
            px(c, 26, -18, 56, 12, C2.straw)
            px(c, 26, -10, 56, 4, C2.red)                    // band
            px(c, -4, -6, 116, 6, C2.strawDark)              // brim
            px(c, 34, -16, 5, 4, C2.strawDark); px(c, 62, -15, 5, 4, C2.strawDark)
        case .witch:
            px(c, 30, -12, 48, 7, C2.night)
            px(c, 38, -19, 32, 7, C2.night)
            px(c, 46, -26, 18, 7, C2.night)
            px(c, 54, -32, 12, 6, C2.night)
            px(c, 62, -36, 8, 5, C2.night)                   // bent tip
            px(c, 30, -9, 48, 4, C2.orange)                  // band
            px(c, 0, -5, 108, 5, C2.night)                   // brim
        case .crown:
            px(c, 22, -8, 64, 8, C2.gold)
            for x in [22, 48.5, 75] as [CGFloat] { px(c, x, -16, 10, 8, C2.gold) }
            px(c, 50, -6, 7, 5, C2.red)
            px(c, 28, -5, 5, 4, C2.blue); px(c, 74, -5, 5, 4, C2.blue)
        case .mask:
            px(c, 13, 8, 82, 19, C2.purple)
            px(c, 13, 8, 82, 3, C2.gold)
            px(c, 90, -14, 7, 22, C2.pink)                   // feather
            px(c, 96, -18, 6, 14, C2.gold)
            drawEyesOnTop(c, p)
        case .bunny:
            for x in [26, 70] as [CGFloat] {
                px(c, x, -30, 12, 30, C2.white)
                px(c, x + 3, -26, 6, 22, C2.pink)
            }
        }
    }

    /// The mask covers the face; the eyes show through it.
    private static func drawEyesOnTop(_ c: CGContext, _ p: Pose) {
        c.setFillColor(C.clay)                         // eye holes show the face
        for ex in [20, 76] as [CGFloat] { c.fill(CGRect(x: ex + p.eyeDX - 2, y: 12 + p.eyeDY - 2, width: 15, height: 15)) }
        c.setFillColor(rgb(0x2A1B16))
        for ex in [20, 76] as [CGFloat] { c.fill(CGRect(x: ex + p.eyeDX, y: 12 + p.eyeDY, width: 11, height: 11 * p.blink)) }
    }
}


// MARK: - Wardrobe, weather, mood and music

/// Sad: eyes down, shoulders low, slow sighs.
func sadPose(_ t: Double) -> Pose {
    var p = Pose()
    let b = sin(t * 2 * .pi / 3.6)
    p.eyeDY = 4
    p.eyeDX = -1
    p.bodyDY = 3 + CGFloat(b)
    p.lArm.dy = 6; p.rArm.dy = 6
    p.bodyRot = -2
    blink(&p, t)
    return p
}

/// Bobbing to the music: a bounce on every beat, leaning side to side.
func musicPose(_ t: Double) -> Pose {
    var p = Pose()
    p.eyes = .happy
    let beat = 0.5
    let k = sin(t * .pi / beat)
    p.bodyDY = CGFloat(3 * abs(k))
    p.bodyRot = CGFloat(3 * k)
    p.eyeDX = CGFloat(2 * k)
    p.lArm.dy = CGFloat(3 * abs(k)); p.rArm.dy = CGFloat(3 * abs(k))
    p.legSY = [1, 1, 1, 1].map { $0 - 0.04 * CGFloat(abs(k)) }
    return p
}

extension Renderer {
    /// Little music notes floating up from the mascot.
    static func drawNotes(_ c: CGContext, _ t: Double) {
        for i in 0..<2 {
            let k = fmod(t / 1.8 + Double(i) * 0.5, 1)
            let a = CGFloat(k < 0.2 ? k / 0.2 : (k > 0.7 ? (1 - k) / 0.3 : 1))
            let col = (i == 0 ? C2.gold : C2.blue).copy(alpha: a) ?? C2.gold
            let x = 104 + CGFloat(i) * 14 + CGFloat(4 * sin(k * 6)), y = 10 - CGFloat(40 * k)
            px(c, x, y + 8, 7, 6, col)          // note head
            px(c, x + 5, y - 4, 2, 13, col)     // stem
            px(c, x + 5, y - 4, 6, 3, col)      // flag
        }
    }

    /// A tear rolling down from the right eye.
    static func drawTear(_ c: CGContext, _ t: Double) {
        let k = fmod(t, 2.4) / 2.4
        guard k < 0.8 else { return }
        let a = CGFloat(k < 0.6 ? 1 : (0.8 - k) / 0.2)
        px(c, 84, 28 + CGFloat(22 * k), 5, 6, C2.drop.copy(alpha: a) ?? C2.drop)
    }

    /// Rain drops falling across the stage (behind the mascot).
    static func drawRain(_ c: CGContext, _ t: Double) {
        let col = C2.drop.copy(alpha: 0.6) ?? C2.drop
        for i in 0..<14 {
            let x = CGFloat(-30 + (i * 37) % 260)
            let k = fmod(t * 1.4 + Double(i) * 0.37, 1)
            px(c, x - CGFloat(6 * k), -40 + CGFloat(128 * k), 2, 7, col)
        }
    }

    /// An umbrella held in the left hand, open over the head.
    static func drawUmbrella(_ c: CGContext) {
        let canopy = rgb(0x6FB7E8), stripe = rgb(0xF4F1EA), handle = rgb(0x5A4636)
        px(c, 2, -24, 3, 50, handle)                       // shaft down to the left hand
        px(c, 2, 26, 8, 3, handle)                         // hook
        px(c, -28, -26, 64, 6, canopy)
        px(c, -20, -32, 48, 6, canopy)
        px(c, -8, -37, 24, 5, canopy)
        px(c, 1, -41, 5, 4, handle)                        // tip
        for x in [-22, -4, 14] as [CGFloat] { px(c, x, -26, 6, 6, stripe) }
    }

    /// Wardrobe pieces, drawn in body space (body x 11...96, y 0...60; eyes at y 12...23).
    static func drawAccessory(_ c: CGContext, _ a: Accessory, _ p: Pose) {
        let ex = p.eyeDX, ey = p.eyeDY
        switch a {
        case .cap:
            px(c, 22, -13, 62, 13, rgb(0x3E6FB0))
            px(c, 70, -4, 40, 5, rgb(0x2F558A))            // brim to the right
            px(c, 48, -17, 10, 4, rgb(0x2F558A))           // button
        case .beanie:
            for (i, y) in [-16, -11, -6].enumerated() { px(c, 20, CGFloat(y), 68, 5, i % 2 == 0 ? C2.red : C2.white) }
            px(c, 16, -2, 76, 5, C2.red)
            px(c, 47, -23, 12, 8, C2.white)                // pompom
        case .headphones:
            px(c, 16, -10, 76, 5, rgb(0x3A3A3A))           // band
            px(c, 12, -6, 5, 12, rgb(0x3A3A3A)); px(c, 91, -6, 5, 12, rgb(0x3A3A3A))
            px(c, 5, 4, 12, 22, rgb(0x2A2A2A)); px(c, 91, 4, 12, 22, rgb(0x2A2A2A))
            px(c, 7, 8, 4, 14, C2.pink); px(c, 97, 8, 4, 14, C2.pink)
        case .flower:
            px(c, 14, -12, 8, 6, C2.pink); px(c, 26, -12, 8, 6, C2.pink)
            px(c, 20, -18, 8, 6, C2.pink); px(c, 20, -6, 8, 6, C2.pink)
            px(c, 20, -12, 8, 6, C2.gold)
            px(c, 30, -4, 6, 4, C2.green)
        case .sunglasses:
            let k = rgb(0x151515)
            px(c, 15 + ex, 9 + ey, 22, 15, k); px(c, 71 + ex, 9 + ey, 22, 15, k)
            px(c, 37 + ex, 12 + ey, 34, 3, k)              // bridge
            px(c, 11, 11 + ey, 4, 3, k); px(c, 93, 11 + ey, 4, 3, k)   // arms
            px(c, 18 + ex, 11 + ey, 5, 3, rgb(0x6A6A6A)); px(c, 74 + ex, 11 + ey, 5, 3, rgb(0x6A6A6A))  // shine
        case .nerdGlasses:
            let k = rgb(0x1E1E1E)
            for x in [15, 71] as [CGFloat] {
                px(c, x + ex, 7 + ey, 21, 3, k); px(c, x + ex, 26 + ey, 21, 3, k)
                px(c, x + ex, 7 + ey, 3, 22, k); px(c, x + 18 + ex, 7 + ey, 3, 22, k)
            }
            px(c, 36 + ex, 14 + ey, 35, 3, k)
        case .scarf:
            px(c, 9, 46, 90, 10, C2.red)
            for x in [20, 44, 68, 88] as [CGFloat] { px(c, x, 46, 6, 10, C2.white) }
            px(c, 70, 56, 12, 18, C2.red)                   // the end hanging down
            px(c, 70, 66, 12, 4, C2.white)
        case .bowtie:
            let b = rgb(0x7D4CA8)
            px(c, 38, 44, 14, 14, b); px(c, 56, 44, 14, 14, b)
            px(c, 50, 47, 8, 8, rgb(0x5E3585))
        }
    }
}
