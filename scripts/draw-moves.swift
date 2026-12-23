// Draws one looping storybook GIF per move.
//   swift scripts/draw-moves.swift docs/moves [sheetDir] [id ...]
// SKINS=puppy,lizard limits the skins (boy, princess, puppy, lizard).
//   swift scripts/draw-moves.swift --icon ios/KidsWorkoutCoach/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png
// sheetDir also gets contact sheets (each move's key poses) for checking.
import Foundation
import ImageIO
import CoreGraphics
import CoreText
import UniformTypeIdentifiers

let S: CGFloat = 480, outSize = 360
let space = CGColorSpace(name: CGColorSpace.sRGB)!

func rgb(_ h: Int, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((h >> 16) & 255) / 255, green: CGFloat((h >> 8) & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: a)
}
let hair = rgb(0x6B4430), eye = rgb(0x3A2A33), cream = rgb(0xFFF7E8), wood = rgb(0xB98A5E), woodDark = rgb(0x9A6F48)

// MARK: - geometry. Angles are clockwise from straight up: 90 = forward (right), 180 = down.

typealias P = CGPoint
func P2(_ x: CGFloat, _ y: CGFloat) -> P { P(x: x, y: y) }
func at(_ p: P, _ len: CGFloat, _ deg: CGFloat) -> P {
    let a = deg * .pi / 180
    return P(x: p.x + len * sin(a), y: p.y + len * cos(a))
}
func add(_ a: P, _ b: P) -> P { P(x: a.x + b.x, y: a.y + b.y) }
func mix(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat { a + (b - a) * t }
func mix(_ a: P, _ b: P, _ t: CGFloat) -> P { P(x: mix(a.x, b.x, t), y: mix(a.y, b.y, t)) }

let thighL: CGFloat = 68, shinL: CGFloat = 66, upperL: CGFloat = 44, foreL: CGFloat = 44

enum Limb {
    case ik(P, CGFloat)          // end target, bend side
    case fk(CGFloat, CGFloat)    // absolute angle of each segment
}
func solve(_ root: P, _ limb: Limb, _ l1: CGFloat, _ l2: CGFloat) -> (mid: P, end: P) {
    switch limb {
    case let .fk(a, b):
        let m = at(root, l1, a)
        return (m, at(m, l2, b))
    case let .ik(target, side):
        let dx = target.x - root.x, dy = target.y - root.y
        let d = max(abs(l1 - l2) + 0.01, min(l1 + l2 - 0.01, hypot(dx, dy)))
        let base = atan2(dx, dy) * 180 / .pi
        let off = acos(max(-1, min(1, (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)))) * 180 / .pi
        let m = at(root, l1, base + side * off)
        let e = atan2(target.x - m.x, target.y - m.y) * 180 / .pi
        return (m, at(m, l2, e))
    }
}

let floorY: CGFloat = 80
let ankleY: CGFloat = 98, handY: CGFloat = 90, kneeY: CGFloat = 96
func foot(_ x: CGFloat, _ y: CGFloat = ankleY) -> Limb { .ik(P2(x, y), -1) }
func hand(_ x: CGFloat, _ y: CGFloat, _ side: CGFloat = 1) -> Limb { .ik(P2(x, y), side) }
func arm(_ a: CGFloat, _ b: CGFloat? = nil) -> Limb { .fk(a, b ?? a) }
func leg(_ a: CGFloat, _ b: CGFloat? = nil) -> Limb { .fk(a, b ?? a) }

enum Face { case smile, none }

struct Pose {
    var front = false
    var hip = P2(230, 231)
    var torso: CGFloat = 2
    var head: CGFloat = 4
    var legN: Limb = .fk(179, 181), legF: Limb = .fk(179, 181)
    var armN: Limb = .fk(176, 172), armF: Limb = .fk(176, 172)
    var footN: CGFloat = 90, footF: CGFloat = 90   // direction the toes point
    var rope: CGFloat? = nil                       // skipping rope angle
    var reach: CGFloat = 1                         // longer arms where the head would hide them
}
func pose(_ edit: (inout Pose) -> Void = { _ in }) -> Pose { var p = Pose(); edit(&p); return p }
// front view: left limbs are "F", right limbs are "N"
func facing(_ edit: (inout Pose) -> Void = { _ in }) -> Pose {
    var p = Pose()
    p.front = true; p.hip = P2(240, 231); p.torso = 0; p.head = 0
    p.legN = .fk(177, 179); p.legF = .fk(183, 181)
    p.armN = .fk(165, 170); p.armF = .fk(195, 190)
    edit(&p); return p
}

struct Joints {
    var hip: P, chest: P, head: P
    var hipN: P, hipF: P, shN: P, shF: P
    var kneeN: P, ankleN: P, kneeF: P, ankleF: P
    var elbowN: P, handN: P, elbowF: P, handF: P
}
func joints(_ p: Pose) -> Joints {
    let chest = at(p.hip, 68, p.torso)
    let shoulder = at(p.hip, 62, p.torso)
    let farOff = p.front ? P2(0, 0) : P2(10, 5)
    let hipN = p.front ? at(p.hip, 15, p.torso + 90) : p.hip
    let hipF = p.front ? at(p.hip, 15, p.torso - 90) : add(p.hip, farOff)
    let shN = p.front ? at(shoulder, 25, p.torso + 90) : shoulder
    let shF = p.front ? at(shoulder, 25, p.torso - 90) : add(shoulder, farOff)
    // targets for far limbs shift with the far side, so both sides are authored alike
    func shifted(_ l: Limb) -> Limb { if case let .ik(t, s) = l { return .ik(add(t, farOff), s) }; return l }
    let ln = solve(hipN, p.legN, thighL, shinL), lf = solve(hipF, shifted(p.legF), thighL, shinL)
    let an = solve(shN, p.armN, upperL * p.reach, foreL * p.reach), af = solve(shF, shifted(p.armF), upperL * p.reach, foreL * p.reach)
    return Joints(hip: p.hip, chest: chest, head: at(chest, 62, p.head), hipN: hipN, hipF: hipF, shN: shN, shF: shF,
                  kneeN: ln.mid, ankleN: ln.end, kneeF: lf.mid, ankleF: lf.end,
                  elbowN: an.mid, handN: an.end, elbowF: af.mid, handF: af.end)
}

// MARK: - in-between poses

func angles(_ root: P, _ s: (mid: P, end: P)) -> (CGFloat, CGFloat) {
    func dir(_ a: P, _ b: P) -> CGFloat { atan2(b.x - a.x, b.y - a.y) * 180 / .pi }
    return (dir(root, s.mid), dir(s.mid, s.end))
}
func shortest(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat {
    var d = (b - a).truncatingRemainder(dividingBy: 360)
    if d > 180 { d -= 360 }
    if d < -180 { d += 360 }
    return a + d * t
}
func blend(_ a: Limb, _ b: Limb, _ ja: (P, P, P), _ jb: (P, P, P), _ t: CGFloat) -> Limb {
    switch (a, b) {
    case let (.ik(p, s), .ik(q, _)): return .ik(mix(p, q, t), s)
    case let (.fk(a1, a2), .fk(b1, b2)): return .fk(mix(a1, b1, t), mix(a2, b2, t))  // raw, so circles go round
    default:
        let x = angles(ja.0, (ja.1, ja.2)), y = angles(jb.0, (jb.1, jb.2))
        return .fk(shortest(x.0, y.0, t), shortest(x.1, y.1, t))
    }
}
func blend(_ a: Pose, _ b: Pose, _ t: CGFloat) -> Pose {
    let ja = joints(a), jb = joints(b)
    var p = a
    p.hip = mix(a.hip, b.hip, t); p.torso = mix(a.torso, b.torso, t); p.head = mix(a.head, b.head, t)
    p.reach = mix(a.reach, b.reach, t); p.footN = mix(a.footN, b.footN, t); p.footF = mix(a.footF, b.footF, t)
    p.legN = blend(a.legN, b.legN, (ja.hipN, ja.kneeN, ja.ankleN), (jb.hipN, jb.kneeN, jb.ankleN), t)
    p.legF = blend(a.legF, b.legF, (ja.hipF, ja.kneeF, ja.ankleF), (jb.hipF, jb.kneeF, jb.ankleF), t)
    p.armN = blend(a.armN, b.armN, (ja.shN, ja.elbowN, ja.handN), (jb.shN, jb.elbowN, jb.handN), t)
    p.armF = blend(a.armF, b.armF, (ja.shF, ja.elbowF, ja.handF), (jb.shF, jb.elbowF, jb.handF), t)
    if let x = a.rope, let y = b.rope { p.rope = mix(x, y, t) }
    return p
}

// MARK: - skins

enum Kind: String, CaseIterable { case boy, princess, puppy, lizard }
struct Skin {
    let kind: Kind
    let skin, skinFar, top, topFar, bottom, bottomFar, shoe, shoeFar, line: CGColor
}
let skins: [Skin] = [
    Skin(kind: .boy, skin: rgb(0xE0A878), skinFar: rgb(0xC48E62), top: rgb(0xF6937E), topFar: rgb(0xDB7B6A),
         bottom: rgb(0x5F82C9), bottomFar: rgb(0x4C6AAB), shoe: rgb(0xF7C85C), shoeFar: rgb(0xD9AC48), line: rgb(0x6B3F35, 0.75)),
    Skin(kind: .princess, skin: rgb(0xEDBB93), skinFar: rgb(0xD29F79), top: rgb(0xE879B0), topFar: rgb(0xC9619A),
         bottom: rgb(0xF4A3CB), bottomFar: rgb(0xD588B0), shoe: rgb(0xB07BD6), shoeFar: rgb(0x935FB9), line: rgb(0x7A3656, 0.75)),
    Skin(kind: .puppy, skin: rgb(0xE3A857), skinFar: rgb(0xC58C41), top: rgb(0xE3A857), topFar: rgb(0xC58C41),
         bottom: rgb(0xE3A857), bottomFar: rgb(0xC58C41), shoe: rgb(0xFFF0D2), shoeFar: rgb(0xE6D3AE), line: rgb(0x6E4423, 0.8)),
    Skin(kind: .lizard, skin: rgb(0x78C45A), skinFar: rgb(0x5FA644), top: rgb(0x78C45A), topFar: rgb(0x5FA644),
         bottom: rgb(0x78C45A), bottomFar: rgb(0x5FA644), shoe: rgb(0x8FD36C), shoeFar: rgb(0x73B755), line: rgb(0x2F5E2A, 0.85)),
]
var look = skins[0]
let belly = rgb(0xF4E79A), cream2 = rgb(0xFFF0D2), earBrown = rgb(0x9A5F30), gold = rgb(0xF9C846), locks = rgb(0x8A4B2C)

// MARK: - drawing

func dot(_ c: CGContext, _ p: P, _ r: CGFloat, _ col: CGColor) {
    c.setFillColor(col); c.fillEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
}
func oval(_ c: CGContext, _ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ col: CGColor) {
    c.setFillColor(col); c.fillEllipse(in: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2))
}
func box(_ c: CGContext, _ r: CGRect, _ radius: CGFloat, _ col: CGColor) {
    c.setFillColor(col)
    c.addPath(CGPath(roundedRect: r, cornerWidth: radius, cornerHeight: radius, transform: nil)); c.fillPath()
}
func soft(_ c: CGContext, _ draw: () -> Void) {
    c.saveGState()
    c.setShadow(offset: CGSize(width: -1.5, height: -2), blur: 7, color: rgb(0x40263F, 0.22))
    c.beginTransparencyLayer(auxiliaryInfo: nil); draw(); c.endTransparencyLayer()
    c.restoreGState()
}
func taper(_ c: CGContext, _ a: P, _ b: P, _ ra: CGFloat, _ rb: CGFloat, _ col: CGColor) {
    for i in 0...60 { let k = CGFloat(i) / 60; dot(c, mix(a, b, k), ra + (rb - ra) * k, col) }
}
typealias Seg = (P, P, CGFloat, CGFloat)
// One body part: every outline first, then every fill, so joints have no seams.
func part(_ c: CGContext, _ segs: [Seg], _ col: CGColor) {
    soft(c) {
        for (a, b, ra, rb) in segs { taper(c, a, b, ra + 2.5, rb + 2.5, look.line.copy(alpha: 1)!) }
        for (a, b, ra, rb) in segs { taper(c, a, b, ra, rb, col) }
    }
}
func poly(_ c: CGContext, _ pts: [P], _ col: CGColor, outline: Bool = true) {
    c.beginPath(); c.addLines(between: pts); c.closePath()
    c.setFillColor(col)
    if outline { c.setStrokeColor(look.line); c.setLineWidth(5); c.setLineJoin(.round); c.drawPath(using: .fillStroke) }
    else { c.fillPath() }
}
func hull(_ circles: [(P, CGFloat)]) -> [P] {
    var pts: [P] = []
    for (o, r) in circles { for i in 0..<24 { pts.append(at(o, r, CGFloat(i) * 15)) } }
    pts.sort { $0.x != $1.x ? $0.x < $1.x : $0.y < $1.y }
    func cross(_ o: P, _ a: P, _ b: P) -> CGFloat { (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x) }
    func half(_ list: [P]) -> [P] {
        var h: [P] = []
        for q in list { while h.count > 1 && cross(h[h.count - 2], h[h.count - 1], q) <= 0 { h.removeLast() }; h.append(q) }
        return Array(h.dropLast())
    }
    return half(pts) + half(pts.reversed())
}

enum Prop { case backWall, wall(CGFloat), chair(CGFloat), step(CGFloat), line }

func background(_ c: CGContext) {
    let sky = CGGradient(colorsSpace: space, colors: [rgb(0xFFF1DC), rgb(0xBFE0F7)] as CFArray, locations: [0, 1])!
    c.drawLinearGradient(sky, start: P2(0, 60), end: P2(0, S), options: [.drawsBeforeStartLocation])
    for (r, a) in [(52.0, 0.18), (42.0, 0.3), (30.0, 1.0)] { dot(c, P2(420, 420), r, rgb(0xFFDE85, a)) }
    for (x, y, r) in [(48.0, 408.0, 18.0), (74.0, 417.0, 25.0), (104.0, 408.0, 20.0)] { dot(c, P2(x, y), r, rgb(0xFFFFFF, 0.92)) }
    oval(c, 80, 40, 260, 110, rgb(0xB9DE9C))
    oval(c, 430, 20, 260, 115, rgb(0xA9D68E))
    oval(c, 240, -40, 420, 135, rgb(0x97CC7C))
    for (x, y) in [(42.0, 46.0), (108.0, 24.0), (392.0, 36.0), (446.0, 58.0), (312.0, 18.0)] {
        for k in 0..<5 {
            let a = CGFloat(k) * 2 * .pi / 5
            dot(c, P2(x + 6 * cos(a), y + 6 * sin(a)), 5, rgb(0xFFF7FA))
        }
        dot(c, P2(x, y), 4, rgb(0xF7C85C))
    }
}
func draw(_ c: CGContext, _ prop: Prop) {
    switch prop {
    case let .wall(x):   // x is the face the kid touches; wall fills away from centre
        let r = x < 240 ? CGRect(x: -20, y: floorY - 6, width: x + 20, height: 320) : CGRect(x: x, y: floorY - 6, width: 520 - x, height: 320)
        soft(c) { box(c, r, 10, rgb(0xE9D8C4)) }
        for i in 1..<6 { box(c, CGRect(x: r.minX, y: r.minY + CGFloat(i) * 52, width: r.width, height: 3), 1, rgb(0xD8C2A8)) }
    case let .chair(x):  // seat centre x
        soft(c) {
            box(c, CGRect(x: x - 50, y: floorY - 4, width: 13, height: 190), 6, woodDark)
            box(c, CGRect(x: x + 30, y: floorY - 4, width: 13, height: 82), 6, woodDark)
            box(c, CGRect(x: x - 52, y: floorY + 68, width: 102, height: 18), 8, wood)
            box(c, CGRect(x: x - 52, y: floorY + 160, width: 18, height: 40), 8, wood)
        }
    case let .step(x):
        soft(c) {
            box(c, CGRect(x: x, y: floorY - 6, width: 110, height: 40), 8, wood)
            box(c, CGRect(x: x - 4, y: floorY + 26, width: 118, height: 12), 5, woodDark)
        }
    case .line:
        box(c, CGRect(x: 20, y: floorY - 12, width: 440, height: 8), 4, cream)
    case .backWall:
        let r = CGRect(x: 96, y: floorY - 6, width: 288, height: 340)
        soft(c) { box(c, r, 14, rgb(0xE9D8C4)) }
        for i in 1..<7 { box(c, CGRect(x: r.minX, y: r.minY + CGFloat(i) * 50, width: r.width, height: 3), 1, rgb(0xD8C2A8)) }
    }
}

func shoeShape(_ c: CGContext, _ a: P, _ deg: CGFloat, _ col: CGColor, _ front: Bool) {
    c.saveGState(); c.translateBy(x: a.x, y: a.y)
    let bare = look.kind == .puppy || look.kind == .lizard
    if front {
        part(c, [(P2(-4, -8), P2(4, -8), 14, 14)], col)
        if bare { for x in [-7.0, 7.0] { taper(c, P2(x, -20), P2(x, -13), 1.5, 1.5, look.line) } }
        else { oval(c, 0, -19, 17, 4, cream) }
    } else {
        c.rotate(by: -(deg - 90) * .pi / 180)
        part(c, [(P2(-3, -7), P2(22, -9), 14, 11)], col)
        if bare { for x in [22.0, 29.0] { taper(c, P2(x, -17), P2(x, -10), 1.5, 1.5, look.line) } }
        else { taper(c, P2(-10, -18), P2(28, -18), 3.5, 3.5, cream) }
    }
    c.restoreGState()
}
func drawLeg(_ c: CGContext, _ hip: P, _ knee: P, _ ankle: P, _ toes: CGFloat, _ far: Bool, _ front: Bool) {
    let s = far ? look.skinFar : look.skin
    part(c, [(hip, knee, 15.5, 12.5), (knee, ankle, 12.5, 9.5)], s)
    if look.kind == .boy || look.kind == .princess { part(c, [(mix(ankle, knee, 0.2), ankle, 10.5, 10.5)], cream) }
    shoeShape(c, ankle, toes, far ? look.shoeFar : look.shoe, front)
}
func shortSeg(_ hip: P, _ knee: P) -> Seg { (hip, mix(hip, knee, 0.5), 20, 16.5) }
func drawArm(_ c: CGContext, _ sh: P, _ elbow: P, _ hnd: P, _ far: Bool) {
    let s = far ? look.skinFar : look.skin
    part(c, [(sh, elbow, 11.5, 9.5), (elbow, hnd, 9.5, 8), (hnd, hnd, 11.5, 11.5)], s)
    if look.kind == .boy { part(c, [(sh, mix(sh, elbow, 0.6), 13.5, 12)], far ? look.topFar : look.top) }
    if look.kind == .princess { part(c, [(sh, mix(sh, elbow, 0.22), 16, 15)], far ? look.topFar : look.top) }
}

func drawTail(_ c: CGContext, _ p: Pose) {
    guard look.kind == .puppy || look.kind == .lizard else { return }
    let lizard = look.kind == .lizard
    let root = at(p.hip, 14, p.torso)
    let pts: [P]
    if p.front { pts = lizard ? [root, P2(root.x + 46, root.y - 40), P2(root.x + 80, root.y - 34)] : [root, P2(root.x + 36, root.y + 6), P2(root.x + 48, root.y + 36)] }
    else {
        let back: CGFloat = p.torso < 180 ? 255 : 115
        let mid = at(root, lizard ? 52 : 36, back), tip = at(mid, lizard ? 46 : 26, back + (lizard ? -25 : 55))
        pts = [root, P2(mid.x, max(mid.y, floorY + 8)), P2(tip.x, max(tip.y, floorY + 6))]
    }
    part(c, [(pts[0], pts[1], lizard ? 18 : 11, lizard ? 11 : 9), (pts[1], pts[2], lizard ? 11 : 9, lizard ? 3 : 7)], look.skin)
}

func drawHead(_ c: CGContext, _ h: P, _ tilt: CGFloat, _ front: Bool, _ blink: Bool) {
    let k = look.kind
    c.saveGState()
    c.translateBy(x: h.x, y: h.y); c.rotate(by: -tilt * .pi / 180); c.scaleBy(x: 0.78, y: 0.78)
    func ball(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ col: CGColor) {
        oval(c, x, y, rx + 3, ry + 3, look.line.copy(alpha: 1)!); oval(c, x, y, rx, ry, col)
    }
    func eyeAt(_ e: P, _ w: CGFloat) {
        if blink {
            c.setStrokeColor(eye); c.setLineWidth(4); c.setLineCap(.round)
            c.beginPath(); c.move(to: P2(e.x - w, e.y)); c.addQuadCurve(to: P2(e.x + w, e.y), control: P2(e.x, e.y - 9)); c.strokePath()
        } else {
            oval(c, e.x, e.y, w, 13, eye)
            dot(c, P2(e.x + 3, e.y + 5), 4, rgb(0xFFFFFF)); dot(c, P2(e.x - 3, e.y - 5), 2, rgb(0xFFFFFF))
        }
    }
    func smile(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat = 13) {
        c.setFillColor(rgb(0x8E3B46))
        c.beginPath(); c.move(to: P2(x - w, y)); c.addQuadCurve(to: P2(x + w, y), control: P2(x, y - w * 1.7)); c.closePath(); c.fillPath()
    }
    func blush(_ x: CGFloat) { oval(c, x, -21, 10, 7, rgb(0xF08C80, 0.55)) }
    func crown(_ x: CGFloat) {
        poly(c, [P2(x - 28, 50), P2(x - 32, 84), P2(x - 14, 68), P2(x, 92), P2(x + 14, 68), P2(x + 32, 84), P2(x + 28, 50)], gold)
        dot(c, P2(x, 61), 6, rgb(0xE8508F))
    }
    func floppy(_ x: CGFloat, _ top: CGFloat, _ lean: CGFloat) {
        part(c, [(P2(x, top), P2(x + lean, top - 56), 14, 20)], earBrown)
    }
    soft(c) {
        switch (k, front) {
        case (.boy, true):
            ball(0, 8, 66, 63, hair); ball(-58, -8, 12, 12, look.skin); ball(58, -8, 12, 12, look.skin); ball(0, -5, 58, 55, look.skin)
            for (dx, dy, r) in [(-42.0, 33.0, 22.0), (-18.0, 49.0, 24.0), (12.0, 52.0, 23.0), (38.0, 38.0, 22.0)] { dot(c, P2(dx, dy), r, hair) }
            eyeAt(P2(-22, -1), 10); eyeAt(P2(22, -1), 10); blush(-39); blush(39); oval(c, 0, -13, 5, 3.5, look.skinFar); smile(0, -27)
        case (.boy, false):
            // true profile, facing +x: nose leads, hair covers the back
            ball(52, -10, 13, 11, look.skin); ball(2, -4, 55, 55, look.skin)
            c.saveGState(); c.addEllipse(in: CGRect(x: -68, y: -58, width: 136, height: 130)); c.clip()
            poly(c, [P2(-80, -40), P2(-80, 90), P2(70, 90), P2(62, 30), P2(28, 30), P2(4, 14), P2(-14, -34)], hair, outline: false)
            c.restoreGState()
            for (dx, dy, r) in [(-44.0, 26.0, 20.0), (-22.0, 45.0, 22.0), (8.0, 50.0, 21.0), (34.0, 40.0, 17.0), (-50.0, -4.0, 17.0)] { dot(c, P2(dx, dy), r, hair) }
            ball(-12, -10, 11, 13, look.skin); oval(c, -12, -10, 5, 7, look.skinFar)
            eyeAt(P2(33, 0), 9); blush(30); smile(43, -25, 10)
        case (.princess, true):
            ball(0, -6, 70, 72, locks); ball(0, -5, 56, 54, look.skin)
            for (dx, dy, r) in [(-36.0, 36.0, 22.0), (-10.0, 46.0, 24.0), (22.0, 44.0, 22.0)] { dot(c, P2(dx, dy), r, locks) }
            eyeAt(P2(-22, -3), 10); eyeAt(P2(22, -3), 10); blush(-38); blush(38); oval(c, 0, -15, 4, 3, look.skinFar); smile(0, -28)
            for x in [-31.0, 31.0] { taper(c, P2(x, 9), P2(x + (x < 0 ? -8 : 8), 14), 2, 1.5, eye) }
            crown(0)
        case (.princess, false):
            part(c, [(P2(-22, 6), P2(-42, -66), 44, 24)], locks)
            ball(50, -10, 10, 9, look.skin); ball(2, -4, 55, 55, look.skin)
            c.saveGState(); c.addEllipse(in: CGRect(x: -68, y: -58, width: 136, height: 132)); c.clip()
            poly(c, [P2(-80, -70), P2(-80, 90), P2(70, 90), P2(62, 30), P2(24, 34), P2(-4, 14), P2(-16, -60)], locks, outline: false)
            c.restoreGState()
            eyeAt(P2(33, -2), 9); taper(c, P2(40, 10), P2(50, 15), 2, 1.5, eye); blush(30); smile(43, -26, 10)
            crown(2)
        case (.puppy, true):
            ball(0, -2, 58, 56, look.skin); ball(0, -24, 34, 25, cream2)
            eyeAt(P2(-22, 8), 10); eyeAt(P2(22, 8), 10)
            oval(c, 0, -14, 13, 9, eye); dot(c, P2(4, -11), 3, rgb(0xFFFFFF))
            oval(c, 0, -40, 9, 9, rgb(0xF2788C)); smile(0, -27)
            floppy(-52, 34, -12); floppy(52, 34, 12)
        case (.puppy, false):
            ball(46, -18, 30, 23, cream2); ball(0, -2, 55, 54, look.skin); ball(46, -20, 29, 21, cream2)
            eyeAt(P2(26, 10), 9)
            oval(c, 73, -10, 12, 10, eye); dot(c, P2(76, -7), 3, rgb(0xFFFFFF))
            oval(c, 48, -40, 9, 8, rgb(0xF2788C)); smile(52, -28, 11)
            floppy(-12, 32, -10)
        case (.lizard, true):
            for x in [-36.0, 36.0] { ball(x, 40, 24, 24, look.skin) }
            ball(0, -6, 66, 48, look.skin)
            oval(c, 0, -30, 46, 20, belly)
            for x in [-36.0, 36.0] { dot(c, P2(x, 42), 17, rgb(0xFFFFFF)); eyeAt(P2(x, 41), 9) }
            dot(c, P2(-9, 2), 3.5, look.line); dot(c, P2(9, 2), 3.5, look.line); smile(0, -20, 24)
        case (.lizard, false):
            for (x, y, a) in [(-30.0, 44.0, -40.0), (-52.0, 20.0, -70.0), (-58.0, -10.0, -95.0)] {
                poly(c, [at(P2(x, y), 14, CGFloat(a) - 90), at(P2(x, y), 28, CGFloat(a)), at(P2(x, y), 14, CGFloat(a) + 90)], rgb(0xF29B4B))
            }
            ball(34, -16, 46, 30, look.skin); ball(-4, 0, 52, 50, look.skin)
            oval(c, 30, -30, 42, 14, belly)
            ball(14, 36, 23, 23, look.skin); dot(c, P2(18, 37), 16, rgb(0xFFFFFF)); eyeAt(P2(23, 37), 8)
            dot(c, P2(68, -6), 3.5, look.line)
            c.setStrokeColor(look.line); c.setLineWidth(4); c.setLineCap(.round)
            c.beginPath(); c.move(to: P2(26, -20)); c.addQuadCurve(to: P2(74, -18), control: P2(52, -34)); c.strokePath()
        }
    }
    c.restoreGState()
}

func drawTorso(_ c: CGContext, _ p: Pose, _ j: Joints) {
    let waist = at(p.hip, 12, p.torso), high = at(p.hip, p.front ? 56 : 60, p.torso)
    var body: [Seg] = [(waist, high, p.front ? 26 : 21, p.front ? 27 : 22)]
    if look.kind == .puppy || look.kind == .lizard {
        body += p.front ? [(j.hipF, j.hipN, 17, 17), (waist, p.hip, 25, 22)] : [(waist, p.hip, 21, 20)]
    }
    part(c, body, look.top)
    // belly patch, on the side the body faces
    if look.kind == .puppy || look.kind == .lizard {
        let off = p.front ? P2(0, 0) : at(P2(0, 0), 7, p.torso + 90)
        taper(c, add(at(p.hip, 16, p.torso), off), add(at(p.hip, 48, p.torso), off), p.front ? 17 : 13, p.front ? 16 : 12, look.kind == .lizard ? belly : cream2)
    }
}
func drawBottom(_ c: CGContext, _ p: Pose, _ j: Joints) {
    if look.kind == .princess {
        let a = mix(j.hipN, j.kneeN, 0.66), b = mix(j.hipF, j.kneeF, 0.66)
        let pts = hull([(at(p.hip, 24, p.torso), p.front ? 22 : 19), (a, 22), (b, 22)])
        soft(c) { poly(c, pts, look.bottom) }
        let w = at(p.hip, 26, p.torso)
        taper(c, at(w, p.front ? 23 : 19, p.torso - 90), at(w, p.front ? 23 : 19, p.torso + 90), 4, 4, gold)
    } else if look.kind == .boy {
        let waist = at(p.hip, 16, p.torso)
        part(c, p.front ? [shortSeg(j.hipF, j.kneeF), shortSeg(j.hipN, j.kneeN), (j.hipF, j.hipN, 18, 18), (waist, p.hip, 25, 22)]
                        : [shortSeg(j.hipN, j.kneeN), (waist, p.hip, 21, 21)], look.bottom)
        let w = at(p.hip, 24, p.torso)
        taper(c, at(w, p.front ? 23 : 19, p.torso - 90), at(w, p.front ? 23 : 19, p.torso + 90), 3, 3, cream)
    }
}

func drawKid(_ c: CGContext, _ p: Pose, blink: Bool) {
    let j = joints(p)
    let low = min(j.ankleN.y, j.ankleF.y, j.handN.y + 6, j.handF.y + 6, j.hip.y - 8)
    let xs = [j.ankleN.x, j.ankleF.x, j.hip.x, j.chest.x]
    let width = max(60, (xs.max()! - xs.min()!) / 2 + 45)
    let lift = max(0, low - ankleY)
    oval(c, (xs.max()! + xs.min()!) / 2, floorY - 2, max(40, width - lift * 0.4), 11, rgb(0x335926, 0.2))

    func rope(front: Bool) {
        guard let r = p.rope else { return }
        let mid = mix(j.handN, j.handF, 0.5)
        let k = cos(r * .pi / 180)   // 1 = overhead, -1 = under the feet
        if (sin(r * .pi / 180) >= 0) != front { return }
        let ctrl = P2(mid.x + 40 * sin(r * .pi / 180), k > 0 ? mid.y + 250 * k : mid.y + (mid.y - floorY + 40) * 1.6 * k)
        c.setStrokeColor(rgb(0xC9508A)); c.setLineWidth(6); c.setLineCap(.round)
        c.beginPath(); c.move(to: j.handF)
        if p.front { c.addCurve(to: j.handN, control1: P2(j.handF.x - 60, ctrl.y), control2: P2(j.handN.x + 60, ctrl.y)) }
        else { c.addQuadCurve(to: j.handN, control: ctrl) }
        c.strokePath()
    }
    func neck() { part(c, [(at(p.hip, 56, p.torso), mix(j.chest, j.head, 0.55), 10, 10)], look.skin) }
    func collar() {
        guard look.kind == .puppy else { return }
        let n = at(p.hip, 66, p.torso)
        taper(c, at(n, 16, p.torso - 90), at(n, 16, p.torso + 90), 5, 5, rgb(0xE5533D))
    }
    rope(front: false)
    drawTail(c, p)
    if p.front {
        drawLeg(c, j.hipF, j.kneeF, j.ankleF, p.footF, false, true)
        drawLeg(c, j.hipN, j.kneeN, j.ankleN, p.footN, false, true)
        neck()
        drawTorso(c, p, j)
        drawBottom(c, p, j)
        drawHead(c, j.head, p.head, true, blink)
        collar()
        drawArm(c, j.shF, j.elbowF, j.handF, false)
        drawArm(c, j.shN, j.elbowN, j.handN, false)
    } else {
        drawArm(c, j.shF, j.elbowF, j.handF, true)
        drawLeg(c, j.hipF, j.kneeF, j.ankleF, p.footF, true, false)
        if look.kind == .boy { part(c, [shortSeg(j.hipF, j.kneeF)], look.bottomFar) }
        drawLeg(c, j.hipN, j.kneeN, j.ankleN, p.footN, false, false)
        neck()
        drawTorso(c, p, j)
        drawBottom(c, p, j)
        drawHead(c, j.head, p.head, false, blink)
        collar()
        drawArm(c, j.shN, j.elbowN, j.handN, false)
    }
    rope(front: true)
}

// MARK: - moves

struct Move {
    let id: String
    let keys: [Pose]
    var go = 8, hold = 2          // frames to travel to the next pose, frames resting on it
    var props: [Prop] = []
}

let stand = pose()
let front = facing()
func squatPose(_ depth: CGFloat, armsOut: Bool = true) -> Pose {
    pose { p in
        p.legN = foot(232); p.legF = foot(232)
        p.hip = P2(mix(232, 186, depth), mix(231, 162, depth))
        p.torso = mix(2, 38, depth); p.head = mix(4, 14, depth)
        if armsOut { p.armN = arm(mix(174, 88, depth)); p.armF = p.armN }
    }
}
// hands and knees
func table(_ edit: (inout Pose) -> Void = { _ in }) -> Pose {
    pose { p in
        p.hip = P2(188, 170); p.torso = 84; p.head = 42
        p.legN = leg(178, 268); p.legF = leg(178, 268); p.footN = 250; p.footF = 250
        p.armN = hand(262, handY); p.armF = hand(262, handY)
        edit(&p)
    }
}
// lying on the belly, head to the right
func prone(_ edit: (inout Pose) -> Void = { _ in }) -> Pose {
    pose { p in
        p.hip = P2(184, 108); p.torso = 90; p.head = 34; p.reach = 1.45
        p.legN = leg(270); p.legF = leg(270); p.footN = 250; p.footF = 250
        p.armN = arm(96, 92); p.armF = arm(96, 92)
        edit(&p)
    }
}
// lying on the back, head to the left
func supine(_ edit: (inout Pose) -> Void = { _ in }) -> Pose {
    pose { p in
        p.hip = P2(268, 108); p.torso = 270; p.head = -80
        p.legN = foot(336); p.legF = foot(336)
        p.armN = arm(96, 92); p.armF = arm(96, 92)
        edit(&p)
    }
}
func plank(_ edit: (inout Pose) -> Void = { _ in }) -> Pose {
    pose { p in
        p.hip = P2(216, 141); p.torso = 68; p.head = 48
        p.legN = foot(92); p.legF = foot(92); p.footN = 130; p.footF = 130
        p.armN = hand(276, handY); p.armF = hand(276, handY)
        edit(&p)
    }
}

// walking in place: a lifts the near foot, b the far foot
func march(_ lift: CGFloat, near: Bool, swing: CGFloat = 40, toes: CGFloat = 90, lean: CGFloat = 2) -> Pose {
    pose { p in
        p.torso = lean
        let up = leg(180 - lift, 180 + lift * 0.15), down = leg(180)
        p.legN = near ? up : down; p.legF = near ? down : up
        p.armN = arm(180 + (near ? swing : -swing), 172 + (near ? swing : -swing) - 20)
        p.armF = arm(180 + (near ? -swing : swing), 172 + (near ? -swing : swing) - 20)
        p.footN = toes; p.footF = toes
    }
}
func stride(_ nearX: CGFloat, _ farX: CGFloat, hipY: CGFloat = 224, nearY: CGFloat = ankleY, farY: CGFloat = ankleY, toes: CGFloat = 90, arms: CGFloat = 25) -> Pose {
    pose { p in
        p.hip = P2(232, hipY)
        p.legN = foot(nearX, nearY); p.legF = foot(farX - 14, farY)
        p.footN = toes; p.footF = toes
        p.armN = arm(nearX > farX ? 180 + arms : 180 - arms); p.armF = arm(nearX > farX ? 180 - arms : 180 + arms)
    }
}

var moves: [Move] = []
func m(_ id: String, _ keys: [Pose], go: Int = 8, hold: Int = 2, props: [Prop] = []) {
    moves.append(Move(id: id, keys: keys, go: go, hold: hold, props: props))
}

// warm-ups
let jackOpen = facing { p in p.hip = P2(240, 228); p.legN = leg(157); p.armN = arm(48, 30); p.armF = arm(-48, -30) }
let jackDown = facing { p in p.armN = arm(172, 176); p.armF = arm(-172, -176) }
let jackOpenL = facing { p in p.hip = P2(240, 228); p.legF = leg(203); p.armN = arm(48, 30); p.armF = arm(-48, -30) }
m("step-jacks", [jackDown, jackOpen, jackDown, jackOpenL], go: 7, hold: 2)
m("jumping-jacks", [jackDown,
    facing { p in p.hip = P2(240, 258); p.legN = leg(166); p.legF = leg(194); p.armN = arm(95, 80); p.armF = arm(-95, -80) },
    facing { p in p.hip = P2(240, 222); p.legN = leg(154); p.legF = leg(206); p.armN = arm(48, 25); p.armF = arm(-48, -25) },
    facing { p in p.hip = P2(240, 258); p.legN = leg(166); p.legF = leg(194); p.armN = arm(95, 80); p.armF = arm(-95, -80) }], go: 4, hold: 1)
m("high-knees", [march(88, near: true), march(0, near: true, swing: 0), march(88, near: false), march(0, near: false, swing: 0)], go: 5, hold: 1)
m("slow-march", [march(55, near: true, swing: 25), march(0, near: true, swing: 0), march(55, near: false, swing: 25), march(0, near: false, swing: 0)], go: 9, hold: 1)
func ropePose(_ r: CGFloat, _ y: CGFloat) -> Pose {
    facing { p in p.hip = P2(240, y); p.armN = arm(150, 100); p.armF = arm(-150, -100); p.rope = r }
}
m("invisible-jump-rope", [ropePose(0, 231), ropePose(90, 231), ropePose(180, 254), ropePose(270, 231), ropePose(360, 231)], go: 3, hold: 0)
func hop(_ x: CGFloat, _ y: CGFloat, one: Bool, air: Bool = false) -> Pose {
    facing { p in
        p.hip = P2(x, y)
        p.armN = arm(air ? 100 : 135, air ? 80 : 120); p.armF = arm(air ? -100 : -135, air ? -80 : -120)
        if one { p.legN = leg(172, 215); p.legF = leg(182) } else { p.legN = leg(158, 172); p.legF = leg(202, 188) }
    }
}
m("hopscotch", [hop(190, 231, one: true), hop(215, 270, one: true, air: true), hop(240, 226, one: false), hop(265, 270, one: true, air: true),
                hop(290, 231, one: true), hop(265, 270, one: true, air: true), hop(240, 226, one: false), hop(215, 270, one: true, air: true)], go: 4, hold: 1)
func armCircle() -> [Pose] {
    (0...8).map { i in
        let a = CGFloat(i) * 45
        return facing { p in
            // small circles with arms held out to the sides
            let dx = 16 * cos(a * .pi / 180), dy = 16 * sin(a * .pi / 180)
            p.armN = arm(92 - dy - dx * 0.4, 90 - dy); p.armF = arm(-(92 - dy - dx * 0.4), -(90 - dy))
        }
    }
}
m("arm-circles", armCircle(), go: 3, hold: 0)
func windmill(_ near: Bool) -> Pose {
    pose { p in
        p.hip = P2(206, 224); p.torso = 92; p.head = 74
        p.legN = foot(232); p.legF = foot(232)
        let down = hand(near ? 250 : 248, 132), up = arm(-10, -14)
        p.armN = near ? down : up; p.armF = near ? up : down
    }
}
let tall = pose { p in p.legN = foot(232); p.legF = foot(232); p.armN = arm(88); p.armF = arm(-88) }
m("windmills", [windmill(true), windmill(false)], go: 12, hold: 4)
let fold = pose { p in
    p.hip = P2(150, 208); p.torso = 122; p.head = 100; p.legN = foot(128); p.legF = foot(128)
    p.armN = hand(226, handY); p.armF = hand(226, handY)
}
let walkStand = pose { p in p.hip = P2(128, 231); p.legN = foot(128); p.legF = foot(128) }
let walkMid = pose { p in
    p.hip = P2(188, 182); p.torso = 96; p.head = 74; p.legN = foot(120); p.legF = foot(120)
    p.armN = hand(300, handY); p.armF = hand(256, handY)
}
let walkPlank = pose { p in
    p.hip = P2(238, 141); p.torso = 68; p.head = 48; p.legN = foot(114); p.legF = foot(114); p.footN = 130; p.footF = 130
    p.armN = hand(298, handY); p.armF = hand(298, handY)
}
m("hand-walk-outs", [walkStand, fold, walkMid, walkPlank, walkMid, fold], go: 9, hold: 2)
func side(_ dx: CGFloat, tapLeft: Bool?, arms: CGFloat = 150, hipY: CGFloat = 226) -> Pose {
    facing { p in
        p.hip = P2(240 + dx, hipY)
        p.armN = arm(arms, arms - 40); p.armF = arm(-arms, -(arms - 40))
        p.legN = leg(166, 176); p.legF = leg(194, 184)
        if tapLeft == true { p.legF = leg(176, 196) }
        if tapLeft == false { p.legN = leg(184, 164) }
    }
}
m("step-touches", [side(-40, tapLeft: false, arms: 110), side(0, tapLeft: nil, arms: 160), side(40, tapLeft: true, arms: 110), side(0, tapLeft: nil, arms: 160)], go: 6, hold: 2)
m("side-shuffles", [side(-60, tapLeft: nil, arms: 135, hipY: 214),
    facing { p in p.hip = P2(212, 218); p.legN = leg(176, 184); p.legF = leg(184, 176); p.armN = arm(135, 95); p.armF = arm(-135, -95) },
    side(0, tapLeft: nil, arms: 135, hipY: 214), side(60, tapLeft: nil, arms: 135, hipY: 214),
    facing { p in p.hip = P2(268, 218); p.legN = leg(176, 184); p.legF = leg(184, 176); p.armN = arm(135, 95); p.armF = arm(-135, -95) },
    side(0, tapLeft: nil, arms: 135, hipY: 214)], go: 4, hold: 0)
func skate(_ right: Bool) -> Pose {
    facing { p in
        p.hip = P2(right ? 278 : 202, 214); p.torso = right ? 10 : -10; p.head = right ? 4 : -4
        if right { p.legN = leg(166, 188); p.legF = leg(196, 122); p.armF = arm(-250, -285); p.armN = arm(130, 110) }
        else { p.legF = leg(194, 172); p.legN = leg(164, 238); p.armN = arm(250, 285); p.armF = arm(-130, -110) }
    }
}
m("skater-steps", [skate(false), skate(true)], go: 9, hold: 3)
m("toe-walks", [stride(266, 210, hipY: 240, nearY: 114, farY: 110, toes: 140), stride(238, 232, hipY: 246, nearY: 112, farY: 126, toes: 140),
                stride(210, 266, hipY: 240, nearY: 110, farY: 114, toes: 140), stride(232, 238, hipY: 246, nearY: 126, farY: 112, toes: 140)], go: 6, hold: 0)
m("heel-walks", [stride(266, 206, toes: 60), stride(238, 232, hipY: 230, farY: 116, toes: 60),
                 stride(206, 266, toes: 60), stride(232, 238, hipY: 230, nearY: 116, toes: 60)], go: 7, hold: 0)
func kick(_ near: Bool) -> Pose {
    pose { p in
        p.torso = 6
        let back = leg(186, 318), down = leg(180)
        p.legN = near ? back : down; p.legF = near ? down : back
        if near { p.footN = 190 } else { p.footF = 190 }
        p.armN = arm(near ? 215 : 135, near ? 150 : 70); p.armF = arm(near ? 135 : 215, near ? 70 : 150)
    }
}
m("butt-kicks", [kick(true), stand, kick(false), stand], go: 4, hold: 1)
func patter(_ near: Bool) -> Pose {
    pose { p in
        p.torso = 16; p.head = 8; p.hip = P2(218, 214)
        p.legN = foot(236, near ? 122 : ankleY); p.legF = foot(226, near ? ankleY : 122)
        p.armN = arm(near ? 190 : 140, 95); p.armF = arm(near ? 140 : 190, 95)
    }
}
m("fast-feet", [patter(true), patter(false)], go: 2, hold: 0)
func ankle(_ a: CGFloat) -> Pose {
    let r = a * .pi / 180
    return pose { p in
        p.hip = P2(232, 231); p.legF = foot(232); p.legN = leg(148 + 6 * cos(r), 170 + 6 * sin(r))
        p.footN = 100 + 35 * sin(r); p.armF = hand(318, 236); p.armN = arm(168, 150)
    }
}
m("ankle-circles", (0...8).map { ankle(CGFloat($0) * 45) }, go: 3, hold: 0, props: [.wall(336)])
func tap(_ which: Int) -> Pose {
    pose { p in
        p.hip = P2(212, 228); p.legN = foot(212); p.legF = foot(212)
        if which == 1 { p.legN = foot(272, 144) }
        if which == 2 { p.legF = foot(272, 144) }
        p.armN = arm(which == 1 ? 215 : which == 2 ? 140 : 176); p.armF = arm(which == 1 ? 140 : which == 2 ? 215 : 176)
    }
}
m("step-toe-taps", [tap(1), tap(0), tap(2), tap(0)], go: 5, hold: 1, props: [.step(268)])
m("heel-to-toe-walk", [stride(270, 228, toes: 90, arms: 0), stride(250, 244, hipY: 229, farY: 118, arms: 0),
                       stride(228, 270, arms: 0), stride(244, 250, hipY: 229, nearY: 118, arms: 0)].map { q in
    var p = q; p.armN = arm(108, 100); p.armF = arm(-108, -100); return p }, go: 10, hold: 3, props: [.line])
m("backward-walk", [stride(262, 206), stride(232, 238, hipY: 230, nearY: 118), stride(206, 262), stride(238, 232, hipY: 230, farY: 118)].map { q in
    var p = q; p.head = -10; return p }, go: 8, hold: 0)
m("arm-swings", [pose { p in p.armN = arm(75); p.armF = arm(238) },
                 pose { p in p.armN = arm(238); p.armF = arm(75) }], go: 10, hold: 1)

// main moves
let chairSit = pose { p in p.hip = P2(176, 178); p.torso = 10; p.legN = foot(246); p.legF = foot(246); p.armN = arm(118, 60); p.armF = arm(118, 60) }
let chairLean = pose { p in p.hip = P2(180, 182); p.torso = 40; p.head = 16; p.legN = foot(246); p.legF = foot(246); p.armN = arm(92); p.armF = arm(92) }
let chairStand = pose { p in p.hip = P2(232, 231); p.legN = foot(246); p.legF = foot(246); p.armN = arm(172); p.armF = arm(172) }
m("sit-to-stand", [chairSit, chairLean, chairStand, chairLean], go: 8, hold: 3, props: [.chair(170)])
m("bodyweight-squat", [squatPose(0), squatPose(1)], go: 14, hold: 5)
let onFloor = pose { p in p.hip = P2(196, 231); p.legN = foot(196); p.legF = foot(196) }
let footUp = pose { p in p.hip = P2(218, 228); p.torso = 10; p.legN = foot(280, 136); p.legF = foot(196); p.armN = arm(195); p.armF = arm(150) }
let onStep = pose { p in p.hip = P2(280, 269); p.legN = foot(280, 136); p.legF = foot(280, 136) }
m("low-step-up", [onFloor, footUp, onStep, footUp], go: 9, hold: 3, props: [.step(264)])
m("wall-sit", [pose { p in p.hip = P2(148, 180); p.torso = 0; p.legN = foot(214); p.legF = foot(214); p.armN = arm(100, 88); p.armF = p.armN },
               pose { p in p.hip = P2(148, 174); p.torso = 0; p.legN = foot(214); p.legF = foot(214); p.armN = arm(100, 88); p.armF = p.armN }], go: 10, hold: 8, props: [.wall(120)])
let lungeTop = pose { p in p.legN = foot(232); p.legF = foot(232); p.armN = hand(318, 232); p.armF = arm(176) }
let lungeBack = pose { p in p.hip = P2(208, 218); p.legN = foot(246); p.legF = foot(162); p.armN = hand(318, 232); p.armF = arm(176); p.footF = 120 }
let lungeLow = pose { p in p.hip = P2(198, 164); p.legN = foot(260); p.legF = foot(138, 122); p.footF = 145; p.armN = hand(318, 196); p.armF = arm(176) }
m("supported-reverse-lunge", [lungeTop, lungeBack, lungeLow, lungeBack], go: 9, hold: 3, props: [.wall(336)])
let crouch = pose { p in p.hip = P2(116, 164); p.torso = 42; p.head = 16; p.legN = foot(160); p.legF = foot(160); p.armN = arm(215); p.armF = arm(215) }
let leap = pose { p in p.hip = P2(218, 270); p.torso = 26; p.legN = leg(128, 196); p.legF = leg(142, 210); p.armN = arm(70); p.armF = arm(70) }
let landing = pose { p in p.hip = P2(282, 164); p.torso = 38; p.head = 14; p.legN = foot(326); p.legF = foot(326); p.armN = arm(92); p.armF = arm(92) }
m("frog-jumps", [crouch, leap, landing, pose { p in p.hip = P2(310, 228); p.legN = foot(320); p.legF = foot(320) }, pose { p in p.hip = P2(140, 228); p.legN = foot(150); p.legF = foot(150) }], go: 6, hold: 2)
let starCrouch = facing { p in p.hip = P2(240, 186); p.legN = foot(272); p.legF = .ik(P2(208, ankleY), 1); p.armN = arm(160, 195); p.armF = arm(-160, -195) }
let star = facing { p in p.hip = P2(240, 272); p.legN = leg(143); p.legF = leg(217); p.armN = arm(62, 58); p.armF = arm(-62, -58) }
// front view knees bend outwards
let starDown: Pose = { var p = starCrouch; p.legN = .ik(P2(272, ankleY), -1); p.legF = .ik(P2(208, ankleY), 1); return p }()
m("star-jumps", [starDown, star, starDown, front], go: 6, hold: 3)
func bear(_ nearFwd: Bool) -> Pose {
    pose { p in
        p.hip = P2(184, 168); p.torso = 86; p.head = 44
        p.legN = .ik(P2(nearFwd ? 148 : 190, ankleY), -1); p.legF = .ik(P2(nearFwd ? 190 : 148, ankleY), -1)
        p.armN = hand(nearFwd ? 242 : 286, handY); p.armF = hand(nearFwd ? 286 : 242, handY)
        p.footN = 120; p.footF = 120
    }
}
m("bear-crawl", [bear(true), bear(false)], go: 8, hold: 1)
func crab(_ nearFwd: Bool) -> Pose {
    pose { p in
        p.hip = P2(228, 174); p.torso = 278; p.head = -6
        p.legN = foot(nearFwd ? 322 : 292); p.legF = foot(nearFwd ? 292 : 322)
        p.armN = hand(nearFwd ? 160 : 184, handY); p.armF = hand(nearFwd ? 184 : 160, handY)
    }
}
m("crab-walk", [crab(true), crab(false)], go: 8, hold: 1)
let dogA = table { p in p.reach = 1.45; p.armN = arm(90, 88); p.legF = leg(272, 270) }
let dogB = table { p in p.reach = 1.45; p.armF = arm(90, 88); p.legN = leg(272, 270) }
m("bird-dog", [table { p in p.reach = 1.01 }, dogA, table { p in p.reach = 1.01 }, dogB], go: 10, hold: 6)
m("superkid", [prone(), prone { p in p.legN = leg(283); p.legF = leg(283); p.armN = arm(74, 72); p.armF = arm(74, 72); p.head = 40 }], go: 10, hold: 8)
m("belly-down-yt-lifts", [prone { p in p.armN = arm(96, 92); p.armF = arm(96, 92) },
    prone { p in p.armN = arm(66); p.armF = arm(72); p.head = 42 },
    prone { p in p.armN = arm(96, 92); p.armF = arm(96, 92) },
    prone { p in p.armN = arm(20, 24); p.armF = arm(34, 30); p.head = 42 }], go: 9, hold: 7)
func raise(_ a: CGFloat) -> Pose { facing { p in p.armN = arm(a); p.armF = arm(-a) } }
m("standing-y-raises", [raise(168), raise(42)], go: 13, hold: 5)
m("shoulder-blade-squeezes", [facing { p in p.armN = arm(150, 62); p.armF = arm(-150, -62) },
                              facing { p in p.armN = arm(108, 25); p.armF = arm(-108, -25) }], go: 9, hold: 8)
let angelLow = facing { p in p.armN = arm(112, 6); p.armF = arm(-112, -6) }
let angelHigh = facing { p in p.armN = arm(52, 18); p.armF = arm(-52, -18) }
m("wall-angels", [angelLow, angelHigh], go: 14, hold: 4, props: [.backWall])
m("calf-raises", [pose(), pose { p in p.hip = P2(232, 252); p.legN = foot(232, 120); p.legF = foot(232, 120); p.footN = 142; p.footF = 142 }], go: 9, hold: 6)
m("glute-bridge", [supine(), supine { p in p.hip = P2(262, 158); p.torso = 250; p.head = -84 }], go: 11, hold: 7)
m("standing-side-leg-lifts", [facing { p in p.legN = leg(179); p.armF = hand(150, 232, -1); p.armN = arm(155, 195) },
                              facing { p in p.legN = leg(136); p.armF = hand(150, 232, -1); p.armN = arm(155, 195) }], go: 11, hold: 5, props: [.wall(128)])
let bugUp = supine { p in p.reach = 1.3; p.hip = P2(252, 108); p.legN = leg(0, 90); p.legF = leg(0, 90); p.armN = arm(0); p.armF = arm(0); p.footN = 30; p.footF = 30 }
var bugA = bugUp; bugA.armN = arm(-72, -76); bugA.legF = leg(70, 84)
var bugB = bugUp; bugB.armF = arm(-72, -76); bugB.legN = leg(70, 84)
m("dead-bug", [bugUp, bugA, bugUp, bugB], go: 12, hold: 4)
func pushUp(_ lean: CGFloat) -> Pose {
    pose { p in
        let ankleP = P2(148, ankleY)
        p.hip = at(ankleP, 133.9, lean); p.torso = lean; p.head = lean
        p.legN = .ik(ankleP, -1); p.legF = .ik(ankleP, -1); p.footN = 100; p.footF = 100
        p.armN = hand(322, 224); p.armF = hand(322, 224)
    }
}
m("wall-push-ups", [pushUp(20), pushUp(33)], go: 11, hold: 4, props: [.wall(336)])
let goodUp = pose { p in p.legN = foot(232); p.legF = foot(232); p.armN = arm(205, 80); p.armF = p.armN }
let goodDown = pose { p in p.hip = P2(196, 222); p.torso = 84; p.head = 60; p.legN = foot(232); p.legF = foot(232); p.armN = arm(285, 160); p.armF = p.armN }
m("bodyweight-good-morning", [goodUp, goodDown], go: 14, hold: 5)
m("short-plank", [plank(), plank { p in p.hip = P2(216, 144) }], go: 10, hold: 6)
let tapN = table { p in p.armN = hand(252, 158) }
let tapF = table { p in p.armF = hand(252, 158) }
m("tabletop-shoulder-taps", [table(), tapN, table(), tapF], go: 7, hold: 3)
m("hip-hinge", [squatPose(0, armsOut: false), pose { p in p.hip = P2(178, 214); p.torso = 76; p.head = 52; p.legN = foot(232); p.legF = foot(232); p.armN = arm(172); p.armF = arm(172) }], go: 14, hold: 5)

// cool-down
m("wall-stand", [pose { p in p.hip = P2(158, 231); p.torso = 0; p.head = 0 }, pose { p in p.hip = P2(158, 231); p.torso = 0; p.head = 0; p.armN = arm(168, 165); p.armF = p.armN }], go: 12, hold: 10, props: [.wall(108)])
func flamingo(_ sway: CGFloat) -> Pose {
    facing { p in
        p.hip = P2(240 + sway, 231); p.torso = sway * 0.4
        p.legF = .ik(P2(228, ankleY), 1); p.legN = leg(128, 222)
        p.armN = arm(125, 235); p.armF = arm(-125, -235)
    }
}
m("flamingo-balance", [flamingo(-4), flamingo(4)], go: 14, hold: 3)
func calf(_ push: CGFloat) -> Pose {
    pose { p in
        p.hip = P2(212 + push, 214 - push * 0.4); p.torso = 18 + push * 0.4; p.head = 12
        p.legN = foot(248); p.legF = foot(132)
        p.armN = hand(322, 238); p.armF = hand(322, 238)
    }
}
m("standing-calf-stretch", [calf(-4), calf(16)], go: 14, hold: 12, props: [.wall(336)])

// MARK: - output

func render(_ mv: Move, _ p: Pose, blink: Bool, size: Int) -> CGImage {
    let c = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.scaleBy(x: CGFloat(size) / S, y: CGFloat(size) / S)
    background(c)
    for prop in mv.props { draw(c, prop) }
    drawKid(c, p, blink: blink)
    return c.makeImage()!
}
func frames(_ mv: Move) -> [Pose] {
    var out: [Pose] = []
    for (i, a) in mv.keys.enumerated() {
        let b = mv.keys[(i + 1) % mv.keys.count]
        for _ in 0..<mv.hold { out.append(a) }
        for f in 0..<mv.go {
            var t = CGFloat(f) / CGFloat(mv.go)
            if mv.hold > 0 { t = (1 - cos(t * .pi)) / 2 }   // ease in and out
            // a full loop's closing pose equals its opening one: do not swing back
            out.append(blend(a, b, t))
        }
    }
    return out
}
func save(_ images: [CGImage], _ url: URL, gif: Bool) {
    let type = (gif ? UTType.gif : UTType.png).identifier as CFString
    let d = CGImageDestinationCreateWithURL(url as CFURL, type, images.count, nil)!
    if gif { CGImageDestinationSetProperties(d, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary) }
    for i in images {
        CGImageDestinationAddImage(d, i, gif ? [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 0.08]] as CFDictionary : nil)
    }
    precondition(CGImageDestinationFinalize(d))
}

// closed circles (rope, arm and ankle circles) repeat their first pose as their last
for i in moves.indices where ["invisible-jump-rope", "arm-circles", "ankle-circles"].contains(moves[i].id) {
    moves[i] = Move(id: moves[i].id, keys: Array(moves[i].keys.dropLast()), go: moves[i].go, hold: 0, props: moves[i].props)
}

let args = Array(CommandLine.arguments.dropFirst())
// --icon <png>: the app icon, the four buddies' faces.
if args.first == "--icon" {
    let c = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    // order: top left, top right, bottom left, bottom right
    let tiles: [(Kind, Int, CGFloat, CGFloat)] = [(.boy, 0x7FCBF5, 0, 512), (.princess, 0xB99AF0, 512, 512),
                                                  (.puppy, 0xFFD45C, 0, 0), (.lizard, 0xFF9E7A, 512, 0)]
    for (kind, back, x, y) in tiles {
        look = skins.first { $0.kind == kind }!
        c.setFillColor(rgb(back)); c.fill(CGRect(x: x, y: y, width: 512, height: 512))
        c.saveGState(); c.translateBy(x: x + 256, y: y + (kind == .princess ? 228 : 252)); c.scaleBy(x: 3.6, y: 3.6)
        drawHead(c, P2(0, 0), 0, true, false)
        c.restoreGState()
    }
    save([c.makeImage()!], URL(fileURLWithPath: args[1]), gif: false)
    exit(0)
}
let outDir = URL(fileURLWithPath: args[0])
try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
let only = Set(args.dropFirst(2))
let wanted = Set((ProcessInfo.processInfo.environment["SKINS"] ?? "").split(separator: ",").map(String.init))
let picked = moves.filter { only.isEmpty || only.contains($0.id) }

for one in skins where wanted.isEmpty || wanted.contains(one.kind.rawValue) {
look = one
// the boy is the default and sits at the top level
let dir = one.kind == .boy ? outDir : outDir.appendingPathComponent(one.kind.rawValue)
try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
for mv in picked {
    var list = frames(mv)
    if mv.id == "invisible-jump-rope" { // keep the rope turning one way across the loop seam
        for i in list.indices where i >= (mv.keys.count - 1) * mv.go { list[i].rope = 270 + 90 * CGFloat(i % mv.go) / CGFloat(mv.go) }
    }
    save(list.enumerated().map { render(mv, $0.element, blink: $0.offset % 40 == 1 || $0.offset % 40 == 2, size: outSize) },
         dir.appendingPathComponent("\(mv.id).gif"), gif: true)
}
}
print("drew \(picked.count) of \(moves.count)")

if args.count > 1 {
  for one in skins where wanted.isEmpty || wanted.contains(one.kind.rawValue) {
    look = one
    let sheetDir = URL(fileURLWithPath: args[1])
    let tile = 240, cols = 4, perSheet = 8
    for start in stride2(0, picked.count, perSheet) {
        let chunk = Array(picked[start..<min(start + perSheet, picked.count)])
        let W = tile * cols, H = tile * chunk.count
        let c = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        for (row, mv) in chunk.enumerated() {
            let y = H - tile * (row + 1)
            let list = frames(mv)
            for col in 0..<cols {
                let img = render(mv, list[col * list.count / cols], blink: false, size: tile)
                c.draw(img, in: CGRect(x: col * tile, y: y, width: tile, height: tile))
            }
            let text = CTLineCreateWithAttributedString(NSAttributedString(string: mv.id, attributes: [
                NSAttributedString.Key(kCTFontAttributeName as String): CTFontCreateWithName("Helvetica-Bold" as CFString, 16, nil)]))
            c.textPosition = CGPoint(x: 6, y: y + tile - 18); CTLineDraw(text, c)
        }
        save([c.makeImage()!], sheetDir.appendingPathComponent("\(one.kind.rawValue)-\(start / perSheet + 1).png"), gif: false)
    }
  }
}
func stride2(_ a: Int, _ b: Int, _ s: Int) -> [Int] { Array(Swift.stride(from: a, to: b, by: s)) }
