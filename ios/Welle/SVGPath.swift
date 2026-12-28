import Foundation
import CoreGraphics

/* reads the path data of the web app's icons, so both draw the same lines. only what those icons use: m l h v c s a z, in either case */
enum SVGPath {
    static func path(_ d: String, scale: Double = 1, shift: Double = 0) -> CGPath {
        let out = CGMutablePath(), b = Array(d.utf8)
        var i = 0, cmd: UInt8 = 0, x = 0.0, y = 0.0, sx = 0.0, sy = 0.0, cx = 0.0, cy = 0.0, last: UInt8 = 0
        func pt(_ px: Double, _ py: Double) -> CGPoint { CGPoint(x: px * scale + shift, y: py * scale + shift) }
        func skip() { while i < b.count, b[i] == 32 || b[i] == 44 || b[i] == 10 { i += 1 } }
        func num() -> Double {
            skip()
            let from = i
            var dot = false
            if i < b.count, b[i] == 45 || b[i] == 43 { i += 1 }
            while i < b.count {
                if b[i] == 46 { if dot { break }; dot = true; i += 1 } // ".5.5" is two numbers
                else if b[i] >= 48 && b[i] <= 57 { i += 1 } else { break }
            }
            return Double(String(decoding: b[from..<i], as: UTF8.self)) ?? 0
        }
        func flag() -> Bool { skip(); guard i < b.count else { return false }; i += 1; return b[i - 1] == 49 } // flags can be glued to the next number
        while true {
            skip()
            guard i < b.count else { break }
            if (b[i] | 32) >= 97 && (b[i] | 32) <= 122 { cmd = b[i]; i += 1 } else if cmd == 0 { break }
            let rel = cmd >= 97, ox = rel ? x : 0, oy = rel ? y : 0, c = cmd | 32
            switch c {
            case UInt8(ascii: "m"):
                x = ox + num(); y = oy + num(); sx = x; sy = y
                out.move(to: pt(x, y))
                cmd = rel ? UInt8(ascii: "l") : UInt8(ascii: "L") // more pairs after a move are lines
            case UInt8(ascii: "l"): x = ox + num(); y = oy + num(); out.addLine(to: pt(x, y))
            case UInt8(ascii: "h"): x = ox + num(); out.addLine(to: pt(x, y))
            case UInt8(ascii: "v"): y = oy + num(); out.addLine(to: pt(x, y))
            case UInt8(ascii: "c"), UInt8(ascii: "s"):
                var x1 = x, y1 = y
                if c == UInt8(ascii: "c") { x1 = ox + num(); y1 = oy + num() }
                else if last == UInt8(ascii: "c") || last == UInt8(ascii: "s") { x1 = 2 * x - cx; y1 = 2 * y - cy }
                let x2 = ox + num(), y2 = oy + num()
                x = ox + num(); y = oy + num()
                out.addCurve(to: pt(x, y), control1: pt(x1, y1), control2: pt(x2, y2))
                cx = x2; cy = y2
            case UInt8(ascii: "a"):
                let rx = num(), ry = num(), rot = num(), large = flag(), sweep = flag(), nx = ox + num(), ny = oy + num()
                for s in arc(x, y, rx, ry, rot, large, sweep, nx, ny) { out.addCurve(to: pt(s[4], s[5]), control1: pt(s[0], s[1]), control2: pt(s[2], s[3])) }
                x = nx; y = ny
            case UInt8(ascii: "z"): out.closeSubpath(); x = sx; y = sy; last = c; cmd = 0; continue
            default: return out
            }
            last = c
        }
        return out
    }

    /* an svg arc as béziers, a quarter turn at most each */
    private static func arc(_ x0: Double, _ y0: Double, _ rx0: Double, _ ry0: Double, _ rot: Double, _ large: Bool, _ sweep: Bool, _ x1: Double, _ y1: Double) -> [[Double]] {
        var rx = abs(rx0), ry = abs(ry0)
        guard rx > 0, ry > 0, x0 != x1 || y0 != y1 else { return [[x0, y0, x1, y1, x1, y1]] }
        let f = rot * .pi / 180, cf = cos(f), sf = sin(f), dx = (x0 - x1) / 2, dy = (y0 - y1) / 2
        let px = cf * dx + sf * dy, py = -sf * dx + cf * dy, l = px * px / (rx * rx) + py * py / (ry * ry)
        if l > 1 { rx *= l.squareRoot(); ry *= l.squareRoot() }
        let n = rx * rx * ry * ry - rx * rx * py * py - ry * ry * px * px, m = rx * rx * py * py + ry * ry * px * px
        let q = (large == sweep ? -1 : 1) * max(0, n / m).squareRoot(), ux = q * rx * py / ry, uy = -q * ry * px / rx
        let cx = cf * ux - sf * uy + (x0 + x1) / 2, cy = sf * ux + cf * uy + (y0 + y1) / 2
        let a0 = atan2((py - uy) / ry, (px - ux) / rx)
        let a1 = atan2((-py - uy) / ry, (-px - ux) / rx)
        var da: Double = a1 - a0
        if sweep && da < 0 { da += 2 * .pi } else if !sweep && da > 0 { da -= 2 * .pi }
        let quarters: Double = abs(da) / (Double.pi / 2) - 1e-9, k = max(1, Int(quarters.rounded(.up))), d: Double = da / Double(k), t: Double = 4 / 3 * tan(d / 4)
        func at(_ a: Double, _ ex: Double, _ ey: Double) -> (Double, Double) { // a point, or one pushed along its tangent
            let ca = cos(a), sa = sin(a), vx: Double = rx * (ca - ex * sa), vy: Double = ry * (sa + ey * ca)
            return (cx + cf * vx - sf * vy, cy + sf * vx + cf * vy)
        }
        return (0..<k).map { i in
            let a = a0 + Double(i) * d, b = a + d, p = at(a, t, t), r = at(b, -t, -t), e = at(b, 0, 0)
            return [p.0, p.1, r.0, r.1, e.0, e.1]
        }
    }
}
