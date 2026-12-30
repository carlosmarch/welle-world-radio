import SwiftUI
import UIKit

/* the world through the speaker grille: a dot matrix, station dots, and what's tuned in orange. zoomed out it curves into a globe; it wraps west to east without an edge */
@MainActor struct WorldMap: View {
    @Environment(Radio.self) private var radio
    static let grille = 7.0

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation(paused: radio.wave == nil)) { tl in
                let P = radio.proj, wave = radio.wave, scope = radio.scope, tuned = radio.tuned, land = radio.land, pts = radio.pts, saved = radio.saved.map { Pt(radio.byId[$0.id] ?? $0) }
                Canvas { ctx, size in
                    guard P.W > 0 else { return }
                    let ring = wave.flatMap { Ring(P, tl.date.timeIntervalSince($0.t0), $0.out, tuned) }
                    if let land { Self.grille(ctx, P, land, ring) }
                    let t = P.k / 1024, r = t > 12 ? 3.2 : t > 5 ? 2.4 : 1.7
                    if let scope {
                        ctx.fill(Self.dots(pts, P, r), with: .color(Tok.dot.opacity(0.16)))
                        ctx.fill(Self.dots(scope.pts, P, r), with: .color(Tok.dot))
                    } else { ctx.fill(Self.dots(pts, P, r), with: .color(Tok.dot)) }
                    var rings = Path()
                    for z in saved { if let p = P.spot(z), p.x > -8, p.x < P.W + 8 { rings.addEllipse(in: CGRect(x: p.x - r - 3, y: p.y - r - 3, width: 2 * r + 6, height: 2 * r + 6)) } }
                    ctx.stroke(rings, with: .color(Tok.or), lineWidth: 1.5)
                    if let s = tuned, let p = P.spot(Pt(s)) { let q = r + 1.5; ctx.fill(Path(ellipseIn: CGRect(x: p.x - q, y: p.y - q, width: 2 * q, height: 2 * q)), with: .color(Tok.or)) }
                }
            }
            .overlay { if radio.mode == .map { MapTouch(radio: radio) } }
            .onAppear { radio.setSize(geo.size) }
            .onChange(of: geo.size) { _, s in if radio.settings.isEmpty || s.width >= 900 || s.width != radio.size.width { radio.setSize(s) } } // on a phone settings covers the map while the panel shrinks: it stays as it was, and is there again when settings closes
        }
        .accessibilityElement()
        .accessibilityLabel("World map of radio stations. Drag to tune, pinch to zoom.")
        .accessibilityValue(radio.tuned?.name ?? "Between stations")
    }

    /* cities hold hundreds of stations on one spot: each point of the screen gets one dot */
    private static func dots(_ pts: [Pt], _ P: Geo.Proj, _ r: Double) -> Path {
        let w = Int(P.W) + 10, h = Int(P.H) + 10
        var seen = [Bool](repeating: false, count: max(1, w * h) * 4), path = Path()
        for p in pts {
            guard let q = P.spot(p), q.x > -4, q.y > -4, q.x < P.W + 4, q.y < P.H + 4 else { continue }
            let i = Int((q.y + 5) * 2) * w * 2 + Int((q.x + 5) * 2)
            if i < seen.count { if seen[i] { continue }; seen[i] = true }
            path.addEllipse(in: CGRect(x: q.x - r, y: q.y - r, width: 2 * r, height: 2 * r))
        }
        return path
    }

    /* play sends a radio wave out from the station through the grille; pause draws it back in. the dots bunch up at each crest like air in a sound wave, swell as it passes, then settle back.
       measured on screen from the station's dot, so the rings stay round, and gone within about half the screen's reach */
    struct Ring {
        let ox, oy, w, e: Double, rs: [(r: Double, a: Double)]
        init?(_ P: Geo.Proj, _ t: Double, _ out: Bool, _ s: Station?) {
            let p = t / (out ? 1.6 : 0.9)
            guard p >= 0, p < 1 else { return nil }
            let S = min(.pi * 0.6 * P.R, hypot(P.W, P.H) / 2), M = S * 0.45
            func ss(_ x: Double) -> Double { x <= 0 ? 0 : x >= 1 ? 1 : x * x * (3 - 2 * x) }
            var l: [(Double, Double)] = []
            if out { for i in 0..<2 { let q = (p - Double(i) * 0.25) / 0.75; if q > 0, q < 1 { l.append((M * (1 - pow(1 - q, 3)), ss(q / 0.14) * pow(1 - q, 1.3) * (i == 1 ? 0.6 : 1))) } } } // each eases in from nothing and out to nothing, so the grille never jumps
            else { l.append((M * (1 - p * p), ss(p / 0.2) * 0.9 * (1 - ss(p)))) }
            rs = l; e = l.map(\.1).max() ?? 0; w = S * 0.05
            let at = s.flatMap { P.spot(Pt($0)) } ?? CGPoint(x: P.W / 2, y: P.H / 2)
            ox = at.x; oy = at.y
        }
        /* how high the crest is here, and which way it shoves the dot: out behind the crest, in ahead of it */
        func at(_ x: Double, _ y: Double) -> (t: Double, push: Double) {
            let a = hypot(x - ox, y - oy)
            var t = 0.0, s = 0.0
            for z in rs { let k = (a - z.r) / w; if k > -3, k < 3 { let h = z.a * exp(-k * k); t += h; s -= k * h } }
            return (min(1, t), s)
        }
    }

    private static func grille(_ ctx: GraphicsContext, _ P: Geo.Proj, _ land: LandMask, _ ring: Ring?) {
        let G = grille, cols = Int((P.W / G).rounded(.up)), rows = Int((P.H / G).rounded(.up)), g = P.g, rd = G * 0.27, n = 12
        var ink = [Path](repeating: Path(), count: n), glow = ink
        let thin = ring.map { 1 - min(1, $0.e * 3) } ?? 1 // while a wave runs every other ocean dot fades out: half the dots to move, the same picture
        for r in 0..<rows {
            let y = (Double(r) + 0.5) * G, my = Int(((P.cy + (y - P.H / 2) / P.k * 2) * 1024).rounded(.down)), Y = (P.H / 2 - y) / P.R
            for c in 0..<cols {
                let x = (Double(c) + 0.5) * G
                var a = 0.0, on = false, t = 0.0, push = 0.0, Z = -1.0
                if g < 1, my >= 0, my < 1024 {
                    let fx = P.cx + (x - P.W / 2) / P.k
                    on = land.at(min(2047, Int((fx - fx.rounded(.down)) * 2048)), my)
                    if on { a = 1 - g }
                }
                if g > 0 { // the same grille, the globe seen through it: each hole looks straight down onto the sphere, lit by how much it faces us
                    let X = (x - P.W / 2) / P.R, q = 1 - X * X - Y * Y
                    if q > 0 {
                        Z = q.squareRoot()
                        let v = P.e * X + P.n * Y + P.u * Z
                        let l = land.at(min(2047, Int((atan2(v.y, v.x) / .pi + 1) / 2 * 2048)), min(1023, max(0, Int((0.5 - asin(max(-1, min(1, v.z))) / .pi) * 1024))))
                        a += g * (l ? 110 + 145 * Z : 8 + 18 * Z) / 255
                        if g >= 0.5 { on = l }
                    } else if g >= 0.5 { on = false }
                }
                if let ring, g < 0.5 ? my >= 0 && my < 1024 : Z > 0 {
                    let w = ring.at(x, y), z = g < 0.5 ? 1 : 0.4 + 0.6 * Z
                    if w.t > 0.01 { t = w.t * (on ? 1 : 0.45) * z; push = w.push * z }
                    if !on, thin < 1, (r + c) & 1 == 1 { a *= thin; t *= thin }
                }
                if a < 0.01, t < 0.03 { continue }
                var px = x, py = y
                if push != 0, let ring { let dx = x - ring.ox, dy = y - ring.oy, L = max(1e-6, hypot(dx, dy)); px += dx / L * push * G * 2.4; py += dy / L * push * G * 2.4 }
                let rr = rd * (1 + 1.1 * t), box = CGRect(x: px - rr, y: py - rr, width: 2 * rr, height: 2 * rr)
                if a >= 0.01 { ink[min(n - 1, Int(a * Double(n)))].addEllipse(in: box) }
                if t >= 0.03 { glow[min(n - 1, Int(t * Double(n)))].addEllipse(in: box) }
            }
        }
        for b in 0..<n where !ink[b].isEmpty { ctx.fill(ink[b], with: .color(Tok.land.opacity(b == n - 1 ? 1 : (Double(b) + 0.5) / Double(n)))) }
        for b in 0..<n where !glow[b].isEmpty { ctx.fill(glow[b], with: .color(Tok.or.opacity((Double(b) + 0.5) / Double(n) * 0.6))) }
    }
}

/* one finger pans, two pinch about where they are, and a short press that barely moves is a tap */
struct MapTouch: UIViewRepresentable {
    let radio: Radio
    func makeUIView(context: Context) -> Pad { let p = Pad(); p.radio = radio; p.isMultipleTouchEnabled = true; p.backgroundColor = .clear; return p }
    func updateUIView(_ p: Pad, context: Context) { p.radio = radio }

    final class Pad: UIView {
        weak var radio: Radio?
        private var on: [UITouch] = [], c = CGPoint.zero, d: CGFloat = 0, start = CGPoint.zero, t0 = 0.0, moved = false, many = false

        private func measure() -> (CGPoint, CGFloat) {
            let p = on.map { $0.location(in: self) }
            guard let a = p.first else { return (.zero, 0) }
            guard p.count > 1 else { return (a, 0) }
            let b = p[1]
            return (CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2), hypot(a.x - b.x, a.y - b.y))
        }
        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            if on.isEmpty, let t = touches.first { start = t.location(in: self); t0 = t.timestamp; moved = false; many = false; radio?.mapTouch() }
            on += touches
            if on.count > 1 { many = true }
            (c, d) = measure()
        }
        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
            let (p, q) = measure()
            if !moved { // a real tap wobbles a little
                guard many || hypot(p.x - start.x, p.y - start.y) > 6 else { return }
                moved = true; c = p; d = q; radio?.mapBegin()
                return
            }
            radio?.mapMove(p.x - c.x, p.y - c.y, scale: d > 0 && q > 0 ? q / d : 1, at: p)
            c = p; d = q
        }
        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { up(touches, tap: true) }
        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { up(touches, tap: false) }
        private func up(_ touches: Set<UITouch>, tap: Bool) {
            let t = touches.first
            on.removeAll { touches.contains($0) }
            (c, d) = measure()
            guard on.isEmpty else { return }
            if moved { radio?.mapEnd() } else if tap, !many, let t, t.timestamp - t0 <= 0.6 { radio?.mapTap(t.location(in: self)) } else { radio?.syncBand() }
        }
    }
}
