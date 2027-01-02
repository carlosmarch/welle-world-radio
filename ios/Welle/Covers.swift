import Foundation

/* covers. a cover's shape says what it is before its name does: a station is always a circle, a tag never is. each kind of tag has a shape of its own, and a genre the one of its family.
   the shape holds the grille, and each kind has its own way of filling it: a genre is the pattern of its family (all rock leans, all house is four to the floor), a mood a wave (calm is slow, a party is fast),
   a decade its numerals, a language a letter of its own, a topic a pattern of its own, a country its own map with its stations lit, my stations a map of yours.
   a tag's outline goes out behind it like a wave, off the edge of the cover; a station's circle stands alone.
   the same numbers as the web app's drawCover(), so a tag has the same cover in both. a pattern gets the dot's place (u, v from -1 to 1; i, j of n), a pace k and the tag's own number p */
enum CoverOf: Hashable {
    case mine            // my stations: a map with them lit
    case spot(Station)   // where a station is
    case pick(Pick)
}

struct CoverArt: Sendable {
    struct Dot: Sendable { let x, y, r: Double } // in parts of the cover's width, like everything here
    struct Square: Sendable {
        let x, y, w, h: Double, flip: Bool, spot: Bool // flip: light dots on ink. spot: a station's place, in orange as on the map
        let shape: CoverShape, cx, cy, r, dx, dy: Double, echoes: Int, line: Double, cap: Bool // the shape's middle and reach, how far each echo steps, and its hairline: capped at a point on big covers
        let on: [Dot], quiet: [Dot]
    }
    let squares: [Square]
}

/* drawn from -1 to 1. every part turns the same way, so filled over their strokes they join into one */
enum CoverShape: String, CaseIterable, Sendable {
    case station, pills, decks, lean, spikes, crown, steps, petals, cloud, violin, domes, sway, gem, pair, waves, arches, bubble, sheet, clover
    enum Step: Sendable { case move(Double, Double), line(Double, Double), curve(Double, Double, Double, Double, Double, Double), close }

    var steps: [Step] {
        var o = Pen()
        switch self {
        case .station: o.dot(0, 0, 1)
        case .pills: for i in 0..<3 { let k = Double(i); o.box(-1 + k * 0.6, -1 + k * 0.18, 0.8, 1.64, 0.4) } // three side by side, each a step lower
        case .decks: for i in 0..<3 { o.box(i == 1 ? -1 : -0.72, -1 + Double(i) * 0.66, 1.72, 0.68, 0.34) } // three on top of each other, the middle one pushed out
        case .lean:
            o.box(-0.98, -1, 0.94, 2, 0.3); o.box(0.04, -1, 0.94, 2, 0.3)
            o.lean(0.86, -0.3)
        case .spikes: o.poly((0..<22).map { i in let r = i % 2 == 0 ? 1.04 : 0.72, a = Pen.turn(i, 22); return (cos(a) * r, sin(a) * r) })
        case .crown:
            o.box(-1, -1, 0.9, 2, 0.45); o.box(0.1, -1, 0.9, 2, 0.45)
            o.poly([(-0.55, -0.2), (-0.3, -0.62), (-0.15, -0.42), (0, -0.9), (0.15, -0.42), (0.3, -0.62), (0.55, -0.2), (0.55, 0.5), (0.3, 0.8), (0.15, 0.6), (0, 1), (-0.15, 0.6), (-0.3, 0.8), (-0.55, 0.5)])
        case .steps: o.dot(-0.48, 0.48, 0.52); o.dot(0, 0, 0.56); o.dot(0.48, -0.48, 0.52)
        case .petals:
            o.dot(0, 0, 0.72)
            for i in 0..<8 { let a = Pen.turn(i, 8); o.dot(cos(a) * 0.68, sin(a) * 0.68, 0.32) }
        case .cloud: o.dot(-0.5, 0.12, 0.5); o.dot(0.5, 0.12, 0.5); o.dot(0, -0.28, 0.56); o.box(-0.62, 0, 1.24, 0.62, 0.3)
        case .violin: o.dot(0, -0.5, 0.5); o.dot(0, 0.36, 0.64); o.box(-0.4, -0.4, 0.8, 0.7, 0.1)
        case .domes: o.box(-1, -0.1, 1.04, 0.94, 0.52, 0.52, 0, 0); o.box(-0.04, -0.1, 1.04, 0.94, 0.52, 0.52, 0, 0); o.box(-0.6, -0.84, 1.2, 1.2, 0.6, 0.6, 0, 0)
        case .sway: o.box(-1, -1, 1.5, 1.06, 0.53, 0.53, 0, 0.53); o.box(-0.5, -0.06, 1.5, 1.06, 0, 0.53, 0.53, 0.53)
        case .gem: for (x, y) in [(0, -0.48), (0.48, 0), (0, 0.48), (-0.48, 0)] as [(Double, Double)] { o.poly([(x, y - 0.52), (x + 0.52, y), (x, y + 0.52), (x - 0.52, y)]) }
        case .pair: o.dot(-0.38, -0.2, 0.62); o.dot(0.38, 0.2, 0.62)
        case .waves: for i in 0..<4 { o.box(i % 2 == 0 ? -1 : -0.78, -0.96 + Double(i) * 0.48, 1.78, 0.5, 0.25) }
        case .arches: o.box(-1, -0.84, 1.02, 1.68, 0.5, 0.5, 0.06, 0.06); o.box(-0.02, -0.84, 1.02, 1.68, 0.5, 0.5, 0.06, 0.06) // one for each numeral
        case .bubble: o.box(-0.94, -0.94, 1.88, 1.88, 0.94, 0.94, 0.94, 0.06) // a word spoken
        case .sheet: o.box(-0.92, -0.92, 1.84, 1.84, 0.06, 0.8, 0.06, 0.8)
        case .clover:
            for (x, y) in [(-0.44, -0.44), (0.44, -0.44), (0.44, 0.44), (-0.44, 0.44)] as [(Double, Double)] { o.dot(x, y, 0.56) }
            o.box(-0.5, -0.5, 1, 1, 0.1)
        }
        return o.out
    }

    private static let byFamily: [String: CoverShape] = [
        "pads": .pills, "echo": .pills, "bend": .pills, "beat": .decks, "step": .decks, "slant": .lean, "hatch": .lean, "zig": .spikes, "star": .spikes, "snow": .spikes,
        "rings": .crown, "notes": .steps, "swirl": .petals, "ball": .petals, "disc": .petals, "burst": .petals, "glow": .cloud, "staff": .violin, "hills": .domes,
        "sway": .sway, "weave": .gem, "braid": .pair, "print": .sheet, "lanes": .sheet, "turns": .sheet, "stairs": .sheet, "sends": .sheet]
    static func of(_ f: Facet, _ v: String) -> CoverShape {
        if f == .genre { return byFamily[Covers.family(v)] ?? .crown }
        if v == "oldies" { return .petals }
        switch f {
        case .mood: return .waves
        case .era: return .arches
        case .topic: return .sheet
        case .lang: return .bubble
        default: return .clover
        }
    }

    private struct Pen {
        var out: [Step] = []
        static func turn(_ i: Int, _ n: Int) -> Double { Double(i) / Double(n) * 2 * Double.pi - Double.pi / 2 }
        mutating func poly(_ l: [(Double, Double)]) {
            for (i, p) in l.enumerated() { out.append(i == 0 ? .move(p.0, p.1) : .line(p.0, p.1)) }
            out.append(.close)
        }
        mutating func dot(_ x: Double, _ y: Double, _ r: Double) { box(x - r, y - r, 2 * r, 2 * r, r) }
        mutating func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ a: Double) { box(x, y, w, h, a, a, a, a) }
        /* a corner for each radius, clockwise from the top left */
        mutating func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ a: Double, _ b: Double, _ c: Double, _ d: Double) {
            let k = 0.44772, X = x + w, Y = y + h // how far a quarter turn's handles stop short of the corner
            out.append(.move(x + a, y))
            out.append(.line(X - b, y)); out.append(.curve(X - b * k, y, X, y + b * k, X, y + b))
            out.append(.line(X, Y - c)); out.append(.curve(X, Y - c * k, X - c * k, Y, X - c, Y))
            out.append(.line(x + d, Y)); out.append(.curve(x + d * k, Y, x, Y - d * k, x, Y - d))
            out.append(.line(x, y + a)); out.append(.curve(x, y + a * k, x + a * k, y, x + a, y))
            out.append(.close)
        }
        mutating func lean(_ k: Double, _ s: Double) {
            func t(_ x: Double, _ y: Double) -> Double { x * k + y * s }
            out = out.map { z in
                switch z {
                case .move(let x, let y): return .move(t(x, y), y)
                case .line(let x, let y): return .line(t(x, y), y)
                case .curve(let a, let b, let c, let d, let x, let y): return .curve(t(a, b), b, t(c, d), d, t(x, y), y)
                case .close: return .close
                }
            }
        }
    }
}

/* what the maps on covers are drawn from */
struct CoverWorld {
    var stations: [Station] = []
    var land: LandMask?
    var mine: [Station] = [] // only filled in for the cover of my stations
    private var byLand: [String: [Station]] = [:]
    init(_ s: [Station] = [], _ l: LandMask? = nil) { stations = s; land = l; byLand = Dictionary(grouping: s, by: \.country) }
    func of(_ f: Facet, _ v: String) -> [Station] { f == .region ? stations.filter { $0.state == v } : byLand[v] ?? [] }
    func isLand(_ mx: Int, _ my: Int) -> Bool { land?.at(mx, my) ?? false }
}

enum Covers {
    typealias Grid = (Int, Int) -> Double
    static let BW = 1024.0, BH = 512.0

    static func hseed(_ t: String) -> Double {
        var h: UInt32 = 2166136261
        for c in t.unicodeScalars { h = (h ^ UInt32(String(c).utf16.first!)) &* 16777619 }
        h ^= h >> 13
        return Double(h &* 1540483477) / 4294967296
    }
    /* a number as javascript writes it, since it goes into the next seed */
    static func js(_ d: Double) -> String {
        if d == d.rounded(), abs(d) < 1e15 { return String(Int(d)) }
        let s = "\(d)"
        guard let e = s.firstIndex(of: "e") else { return s }
        let x = Int(s[s.index(after: e)...]) ?? 0, m = s[..<e].replacingOccurrences(of: ".", with: "").replacingOccurrences(of: "-", with: ""), sign = d < 0 ? "-" : ""
        if x >= -7, x < 0 { // javascript goes on to six zeros before it writes an exponent
            let digits = m.hasSuffix("0") && m.count > 1 ? String(m.dropLast()) : m
            if x >= -6 { return sign + "0." + String(repeating: "0", count: -x - 1) + digits }
        }
        return (s[..<e].hasSuffix(".0") ? String(s[..<e].dropLast(2)) : String(s[..<e])) + "e" + String(x)
    }
    private static func saw(_ t: Double) -> Double { abs((t.truncatingRemainder(dividingBy: 1) + 1).truncatingRemainder(dividingBy: 1) * 2 - 1) }
    private static func hump(_ d: Double, _ w: Double) -> Double { exp(-d * d / w / w) }
    private static func crisp(_ a: Double) -> Double { let a = min(1, max(0, a)); return a * a * (3 - 2 * a) } // fewer half-sized dots, so edges stay clear

    static func field(_ kind: String, _ u: Double, _ v: Double, _ k: Double, _ p: Double, _ P: String, _ i: Int, _ j: Int, _ n: Int) -> Double {
        func h(_ s: String) -> Double { hseed(P + s) }
        let N = Double(n), I = Double(i), J = Double(j)
        switch kind {
        case "rings": return 0.5 + 0.5 * cos(hypot(u - (p - 0.5) * 0.9, v - (0.5 - h("y")) * 0.9) * k * 2.2)
        case "wave":
            let m = k > 5 ? 1.0 : 1 + Double(Int(h("n") * 3)), y = (v - (0.62 - 0.12 * m) * sin(u * k + h("w") * 6.28)) * m
            var a = 0.0
            for q in 0..<Int(m) { let d: Double = y - (Double(q) - (m - 1) / 2) * 1.25; a = max(a, exp(-(d * d * 9))) }
            return a // one to three lines, side by side; a fast one runs alone
        case "pads": // a sampler's pads: the ones hit are full, the rest wait as a single dot
            let m = n > 12 ? 4 : 3, o = n > 12 ? 1 : 0, x = i - o, y = j - o
            if x < 0 || y < 0 || x > m * 4 - 2 || y > m * 4 - 2 || x % 4 > 2 || y % 4 > 2 { return 0 }
            let a = x / 4, b = y / 4, M = Double(m)
            if h("q\(a),\(b)") > 0.62 || (a == Int(p * M) && b == Int((p * 97).truncatingRemainder(dividingBy: M))) { return 1 }
            return x % 4 == 1 && y % 4 == 1 ? 0.6 : 0
        case "burst":
            let x = u - (p - 0.5) * 0.7, y = v - 0.75, d = hypot(x, y), rays: Double = n > 12 ? 10 : 8, turn: Double = p > 0.5 ? 3.14 : 0
            return d < 0.34 ? 1 : d < 0.56 ? 0 : 0.5 + 0.7 * cos(atan2(y, x) * rays + turn)
        case "echo": // one hit, and what comes back of it
            let x = (p > 0.5 ? u : -u) + 0.6, d = hypot(x, v), t = (d - 0.32) / (n > 12 ? 0.42 : 0.56)
            if d < 0.32 { return 1 }
            return x < 0 || abs(v) > x * 1.5 + 0.1 ? 0 : (0.5 - 0.5 * cos(t * 6.28)) * (1.1 - t * 0.2)
        case "notes":
            if j % 2 != 0 { return 0 }
            let q = h("j\(j)"), l = 2 + Int(h("l\(j)") * N * 0.35), a = Int(q * Double(n - l)), b = a + l + 2 + Int(h("m\(j)") * 3)
            return (i >= a && i < a + l) || (i >= b && i < b + (l >> 1) + 1) ? 0.95 : 0
        case "step":
            let w = n > 12 ? 4 : 3, off = i + Int(p * Double(w)), c = off / w, s = c % 2 != 0 ? -1.0 : 1.0, m = (N - 1) / 2, y = (m * (0.35 + 0.35 * h("s")) + 0.5).rounded(.down)
            return abs(J - m - s * y) < 1 || (off % w == 0 && abs(J - m) <= y) ? 0.95 : 0
        case "beat": return max(0, cos(u * k * 1.5) * cos(v * k * 1.5))
        case "zig":
            let way: Double = p > 0.5 ? 0.55 : -0.55, fast: Double = k > 4.6 ? 1.5 : 1
            return 0.5 + 0.5 * cos((v + way * saw(u * fast + 0.5)) * k * 2)
        case "slant": let w: Double = p > 0.5 ? v : -v; return 0.5 + 0.5 * sin((u + w) * k * 1.2 + p * 6)
        case "hatch": let c: Double = k * 1.15, a: Double = sin((u + v) * c), b: Double = sin((u - v) * c); return 0.5 + 0.6 * a * b
        case "swirl": let arms: Double = p > 0.5 ? 2 : 3, r: Double = hypot(u, v) * k * 1.3; return 0.5 + 0.5 * cos(r - atan2(v, u) * arms + p * 6)
        case "staff": return pow(0.5 + 0.5 * cos((v + 0.14 * sin(u * 2.6 + p * 6)) * 13), 1.5)
        case "bend": return 0.5 + 0.5 * cos((v + (p > 0.5 ? 0.5 : -0.5) * hump(u - (p - 0.5) * 0.5, 0.42)) * k * 1.9)
        case "hills": // one ridge behind another, each fading into its valley, with a gap so they stay apart
            let m = n > 12 ? 2 : 1, gap: Double = m > 1 ? 0.56 : 0.8, fall: Double = m > 1 ? 1.6 : 1.2, high: Double = m > 1 ? 0.2 : 0.22, clear: Double = m > 1 ? 0.14 : 0.22
            for q in stride(from: m, through: 0, by: -1) {
                let pace: Double = 1.9 + h("a\(q)") * 1.5, start: Double = h("h\(q)") * 6.28
                let y: Double = -0.62 + Double(q) * gap + high * sin(u * pace + start)
                if v >= y { return 1.05 - (v - y) * fall }
                if v > y - clear { return 0 }
            }
            return 0
        case "sway": return 0.5 + 0.5 * sin((u + 0.3 * sin(v * 3.2 + p * 6)) * k * 1.6)
        case "weave": return 0.5 + 0.5 * cos((abs(u) + abs(v)) * k * 1.9 + (p > 0.5 ? .pi : 0))
        case "glow": return max(hump(hypot(u - (p - 0.5) * 0.7, v - 0.25 + h("g") * 0.5), 0.62), 0.7 * hump(hypot(u + (p - 0.5) * 1.7, v + 0.75), 0.3))
        case "ball":
            let r = hypot(u, v) / 0.94
            if r > 1 { return 0 }
            let z = (1 - r * r).squareRoot(), l = max(0, 0.62 * z + (p > 0.5 ? 0.5 : -0.5) * u - 0.55 * v)
            return 0.3 + 0.7 * min(1, l * 1.3) * (cos(atan2(u, z) * 7) * cos(asin(v / 0.94) * 7) > -0.1 ? 1 : 0.45)
        case "disc": let r = hypot(u, v); return r > 0.97 || r < 0.1 ? 0 : r < 0.36 ? 0.95 : r < 0.5 ? 0 : 0.74 + 0.24 * cos(atan2(v, u) * 2 - p * 6)
        /* topics are patterns too, never little pictures: each takes the shape of the thing rather than drawing it. news runs from headline to small print, talk is two voices taking turns */
        case "print":
            let b = n > 12 ? [4, 1, 3, 1, 2, 1, 1, 1, 1, 1, 1] : [3, 1, 2, 1, 1, 1, 1, 1]
            var y = 0, x = 0
            while x < b.count - 1 && j >= y + b[x] { y += b[x]; x += 1 }
            return x % 2 != 0 ? 0 : I < N * (x > 0 ? 0.62 + 0.38 * h("p\(x)") : 1) ? 0.95 : 0
        case "turns": let b = j / 3, l = N * (0.35 + 0.3 * h("t\(b)")); return j % 3 > 1 ? 0 : (b % 2 != 0 ? I >= N - l : I < l) ? 0.95 : 0
        case "voice": let r = abs(v) / (1.02 - u * u * 0.92), w: Double = n > 12 ? 12.5 : 9.4; return r > 1 ? 0 : 0.5 + 0.5 * cos(r * w)
        case "lanes": return 0.5 + 0.5 * cos(hypot(max(0, abs(u + (p - 0.5) * 0.5) - 0.45), v) * 13)
        case "blocks": return i < 1 || j < 1 || i > n - 2 || j > n - 2 ? 0 : pow(h("k\((i - 1) / 3),\((j - 1) / 3)"), 1.2)
        case "slip": return (j + (u > (p - 0.5) * 0.6 ? 2 : 0)) % 4 < 2 ? 0.95 : 0
        case "arches": return 0.5 + 0.5 * cos(hypot(u, min(0, v - 0.1)) * 12.5)
        case "star": let x = abs(u), y = abs(v); return 0.5 + 0.5 * cos(min(max(x, y), (x + y) / 1.414) * (p > 0.5 ? 13 : 11.5))
        case "fade": let x: Double = p > 0.5 ? 1 : -1, y: Double = h("y") > 0.5 ? 1 : -1; return 1.05 - 0.62 * hypot(u - x, v - y)
        case "sends": return 0.5 + 0.5 * cos(hypot(u - (p - 0.5) * 0.8, v - 1.05) * 10 - 1)
        case "spot": let d = hypot(u - (p - 0.5) * 0.6, v - (h("y") - 0.5) * 0.6); return max(hump(d, 0.24), 0.9 * hump(d - 0.68, 0.13))
        case "meet": let a = hypot(u + 0.33, v + (p - 0.5) * 0.5) < 0.62, b = hypot(u - 0.33, v - (p - 0.5) * 0.5) < 0.62; return a && b ? 1 : a || b ? 0.52 : 0
        case "stairs": let w = n > 12 ? 3 : 2; return (n - 1 - j) / w <= (p > 0.5 ? i : n - 1 - i) / w - 1 ? 0.95 : 0
        case "code": return i % 3 > 1 || j % 3 > 1 ? 0 : h("d\(i / 3),\(j / 3)") > 0.48 ? 0.95 : 0.2
        case "isobar": return 0.5 + 0.5 * cos((hypot(u + 0.7, v * 1.2 - 0.3) + 0.45 * sin(u * 2 + p * 6) + 0.4 * cos(v * 2.4 + p * 4)) * 8)
        case "flow":
            if j % 2 != 0 { return 0 }
            let l = N * 0.6, x = ((((j >> 1) % 2 != 0 ? I : N - I) + h("f\(j)") * N).truncatingRemainder(dividingBy: l)) / l
            return x < 0.12 ? 0 : pow(x, 1.4)
        case "house": let y = v - 0.75, d = hypot(u, y); return y > 0.06 || d < 0.42 || d > 1.7 ? 0 : 0.5 + 0.5 * cos(d * 15.7 + (p > 0.5 ? 0 : 3.14))
        case "braid": let y = 0.5 * sin(u * k * 0.8 + p * 6); return max(hump(v - y, 0.17), hump(v + y, 0.17))
        case "snow": return (i + j) % 2 != 0 ? 0 : pow(h("z\(i),\(j)"), 2.6)
        default: return 0
        }
    }

    static func family(_ v: String) -> String {
        let t = Txt.flat(v)
        if let f = Words.family.first(where: { $0.1.hit(t) }) { return f.0 }
        return ["rings", "weave", "slant", "swirl", "staff", "hatch", "beat", "sway"][Int(hseed("genre" + v) * 8)]
    }
    static func glyph(_ v: String) -> String {
        if let g = Words.glyph[v] { return g }
        let t = Txt.flat(v), w = t.trimmingCharacters(in: .whitespaces)
        if let g = w.split(separator: " ").compactMap({ Words.glyph[String($0)] }).first { return g }
        if let g = Words.glyphWord.first(where: { $0.1.hit(t) }) { return g.0 }
        return String(Txt.title(w.isEmpty ? v : w).prefix(2))
    }

    /* one value's pattern. f is the facet's name */
    static func pattern(_ f: String, _ v: String, _ n: Int, _ small: Bool) -> Grid {
        let kind = f == "mood" ? "wave" : f == "topic" ? Words.topicField[v] ?? "turns" : v == "oldies" ? "disc" : family(v)
        let p = hseed(f + v), P = js(p), k = f == "mood" ? Words.moodSpeed[v] ?? 4 : (3 + hseed(v + "k") * 2.2) * (small ? 0.8 : 1), m = Double(n - 1)
        return { i, j in crisp(field(kind, Double(i) / m * 2 - 1, Double(j) / m * 2 - 1, k, p, P, i, j, n)) }
    }
    private static func wrap(_ x: Double) -> Double { x - BW * (x / BW).rounded(.down) }
    static func near(_ x: Double, _ ref: Double) -> Double { BW * ((ref - x) / BW + 0.5).rounded(.down) }

    /* the box most of its stations fit in, so one far island doesn't shrink the rest. below zero: land, in the grille's own grey */
    private static func placeGrid(_ st: [Station], _ n: Int, _ genre: String?, _ w: CoverWorld, mine: Bool = false) -> Grid { // yours are few, so they stand out more
        guard !st.isEmpty else { return { _, _ in 0 } }
        let xs0 = st.map { $0.x * BW }.sorted(), rx = xs0[xs0.count >> 1]
        let xs = st.map { $0.x * BW + near($0.x * BW, rx) }.sorted(), ys = st.map { $0.y * BH }.sorted(), lo = Int(Double(xs.count) * 0.04), hi = xs.count - 1 - lo
        let cx = (xs[lo] + xs[hi]) / 2, cy = (ys[lo] + ys[hi]) / 2, side = max(16, (xs[hi] - xs[lo]) * 1.3, (ys[hi] - ys[lo]) * 1.3), q = side / Double(n), x0 = cx - side / 2, y0 = cy - side / 2
        var g = [Double](repeating: 0, count: n * n)
        for s in genre.map({ t in st.filter { $0.vals(.genre).contains(t) } }) ?? st { // with a genre, only its stations are lit
            let x = s.x * BW, i = Int(((x + near(x, cx) - x0) / q).rounded(.down)), j = Int(((s.y * BH - y0) / q).rounded(.down))
            if i >= 0, j >= 0, i < n, j < n { g[j * n + i] += 1 }
        }
        return { i, j in
            let k = g[j * n + i]
            if k > 0 { return mine ? 1 : 0.62 + min(0.38, log2(k) * 0.09) }
            let x: Double = wrap(x0 + (Double(i) + 0.5) * q) * 2, y: Double = (y0 + (Double(j) + 0.5) * q) * 2
            return w.isLand(Int(x), Int(y.rounded(.down))) ? (mine ? -0.3 : -0.42) : 0
        }
    }
    /* a station's cover: where it is, the land around it with room in the middle for one big dot, orange as on the map */
    private static func spotGrid(_ s: Station, _ n: Int, _ w: CoverWorld) -> Grid {
        let q = 56 / Double(n), m = n >> 1
        return { i, j in
            if abs(i - m) + abs(j - m) < 3 { return 0 }
            let x: Double = wrap(s.x * BW + Double(i - m) * q) * 2, y: Double = (s.y * BH + Double(j - m) * q) * 2
            return w.isLand(Int(x), Int(y.rounded(.down))) ? -0.5 : 0
        }
    }

    private enum One { case mine, spot(Station), tag(Tag) }
    private static func square(_ o: One, _ ox: Double, _ oy: Double, _ w: Double, _ small: Bool, _ under: String?, _ world: CoverWorld, h: Double? = nil) -> CoverArt.Square {
        var f = "saved", v = "", land = false, num = false, letter = false
        var shape = CoverShape.clover
        if case .tag(let t) = o { shape = .of(t.f, t.v); f = t.f.rawValue; v = t.v; land = t.f == .country || t.f == .region; num = t.f == .era && v != "oldies"; letter = t.f == .lang }
        if case .spot = o { f = "spot"; land = true; shape = .station }
        if case .mine = o { land = true }
        let n = land || num || letter ? (small ? 13 : land ? 23 : 21) : small ? 9 : 15
        let flip = f == "saved" || (!land && hseed(v + (under ?? "") + "~") > 0.72)
        let g: Grid
        switch o {
        case .spot(let s): g = spotGrid(s, n, world)
        case .mine: g = placeGrid(world.mine, n, nil, world, mine: true)
        case .tag(let t) where land: g = placeGrid(world.of(t.f, v), n, under, world)
        case .tag where letter: g = Glyphs.grid(glyph(v), n)
        case .tag where num: g = Glyphs.grid(numerals(v), n)
        default: g = pattern(f, v, n, small)
        }
        let ground = under.map { pattern("genre", $0, n, small) }, base = land || num || letter ? 0.15 : 0.1
        /* the echoes go one of eight ways, the tag's own; a station has none, and sits in the middle */
        let h = h ?? w, m = min(w, h), one = shape == .station, a = Double(Int(hseed(f + v + "a") * 8)) * Double.pi / 4
        let dx = one ? 0 : cos(a), dy = one ? 0 : sin(a), reach = m * (one ? 0.42 : 0.36), k = one ? 1 : max(abs(dx), abs(dy))
        let step = m * (small ? 0.085 : 0.052) / k.squareRoot(), echoes = one ? 0 : Int((m * 0.95 / step).rounded(.up))
        let cx = ox + w / 2 - dx * m * 0.09 / k, cy = oy + h / 2 - dy * m * 0.09 / k, q = 2 * reach / Double(n)
        var on: [CoverArt.Dot] = [], quiets: [CoverArt.Dot] = []
        for j in 0..<n {
            for i in 0..<n {
                let a = g(i, j)
                var r = abs(a), quiet = a < 0
                if land { if r == 0 { continue } } else { r = base + (1 - base) * min(1, r); quiet = r <= 0.16 } // even the quiet dots show: it's a grille
                if let ground, quiet || r < 0.3 { quiet = true; r = 0.15 + 0.6 * ground(i, j) }
                let d = CoverArt.Dot(x: cx - reach + (Double(i) + 0.5) * q, y: cy - reach + (Double(j) + 0.5) * q, r: q * 0.47 * r)
                if quiet { quiets.append(d) } else { on.append(d) }
            }
        }
        if one { on = [CoverArt.Dot(x: cx, y: cy, r: reach * (small ? 0.22 : 0.11))] }
        return CoverArt.Square(x: ox, y: oy, w: w, h: h, flip: flip, spot: one, shape: shape, cx: cx, cy: cy, r: reach, dx: dx * step, dy: dy * step, echoes: echoes,
                               line: m * (small ? 0.014 : 0.0065), cap: !small, on: on, quiet: quiets)
    }
    static func numerals(_ v: String) -> String {
        var t = v
        if t.count > 4, t.prefix(4).allSatisfy(\.isNumber) { t = String(t.dropFirst(2)) }
        return t.hasSuffix("s") ? String(t.dropLast()) : t
    }

    /* h: how tall a wide cover is, as a part of its width */
    static func draw(_ o: CoverOf, small: Bool, _ w: CoverWorld, h: Double = 1) -> CoverArt {
        let vs: [One]
        switch o {
        case .mine: vs = [.mine]
        case .spot(let s): vs = [.spot(s)]
        case .pick(let p): vs = p.tags.map { .tag($0) }
        }
        guard vs.count > 1, case .pick(let p) = o else { return CoverArt(squares: vs.prefix(1).map { square($0, 0, 0, 1, small, nil, w, h: h) }) }
        let t = p.tags
        if t.count == 2, let gi = t.firstIndex(where: { $0.f == .genre }), t[1 - gi].f != .genre, t[1 - gi].f != .topic { // a genre and one other tag make one picture: germany, its land in rock's stripes
            return CoverArt(squares: [square(vs[1 - gi], 0, 0, 1, small, t[gi].v, w)])
        }
        let four = vs.count > 3 ? Array(vs.prefix(4)) : vs.count == 3 ? vs + [vs[0]] : [vs[0], vs[1], vs[1], vs[0]] // other mixes share the cover, four up; so do a genre and a topic, since one pattern over another reads as neither
        return CoverArt(squares: four.enumerated().map { i, z in square(z, Double(i % 2) / 2, Double(i / 2) / 2, 0.5, true, nil, w) })
    }

    /* how much of each cell a letter fills */
    static func cells(_ px: [UInt8], _ q: Int, _ n: Int) -> Grid {
        let w = n * q
        var g = [Double](repeating: 0, count: n * n)
        for y in 0..<w { for x in 0..<w { g[(y / q) * n + x / q] += Double(px[y * w + x]) / 255 / Double(q * q) } }
        return { i, j in crisp(g[j * n + i]) }
    }
}
