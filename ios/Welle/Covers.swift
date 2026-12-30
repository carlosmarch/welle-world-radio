import Foundation

/* covers. each kind of tag has its own way of filling the grille: a genre is the pattern of its family (all rock leans, all house is four to the floor), a mood a wave (calm is slow, a party is fast),
   a decade its numerals, a language a letter of its own, a topic a pattern of its own, a country its own map with its stations lit, my stations a map of yours.
   the same numbers as the web app's drawCover(), so a tag has the same cover in both. a pattern gets the dot's place (u, v from -1 to 1; i, j of n), a pace k and the tag's own number p */
enum CoverOf: Hashable {
    case mine            // my stations: a map with them lit
    case spot(Station)   // where a station is
    case pick(Pick)
}

struct CoverArt: Sendable {
    struct Dot: Sendable { let x, y, r: Double } // in parts of the cover's width
    struct Square: Sendable { let x, y, w: Double; let flip: Bool; var spot = false; let on: [Dot], quiet: [Dot] } // flip: light dots on ink. spot: a station's place, in orange as on the map
    let squares: [Square]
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
        case "cuts": // a record cut in four and put back in another order, as a break is sampled: some quarters whole, some just the groove. never all in place, or it's only a circle
            let m = n / 2, a = i > m ? 1 : 0, b = j > m ? 1 : 0, q = a + b * 2, M = Double(m)
            if i == m || j == m { return 0 }
            let order = 1 + Int(p * 255), thin = 1 + Int(h("r") * 14)
            let t = (3 - q) ^ ((order >> (q * 2)) & 3)
            let x: Double = (Double(i % (m + 1)) + 0.5) / M, y: Double = (Double(j % (m + 1)) + 0.5) / M
            let r: Double = hypot(t & 1 != 0 ? 1 - x : x, t & 2 != 0 ? 1 - y : y)
            func edge(_ d: Double) -> Double { min(1, max(0, 0.5 + d * M * 0.8)) }
            return edge(1 - r) * ((thin >> q) & 1 != 0 ? edge(r - 0.55) : 1)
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
    /* a station's cover: where it is, the land around it with one big dot in the middle, orange as on the map */
    private static func spotGrid(_ s: Station, _ n: Int, _ w: CoverWorld, _ nx: Int? = nil, _ ny: Int? = nil) -> Grid {
        let q = 56 / Double(n), m = (nx ?? n) >> 1, k = (ny ?? n) >> 1
        return { i, j in
            let d = abs(i - m) + abs(j - k)
            if d < 2 { return d > 0 ? 0.6 : 1 }
            if d == 2 { return 0 }
            let x: Double = wrap(s.x * BW + Double(i - m) * q) * 2, y: Double = (s.y * BH + Double(j - k) * q) * 2
            return w.isLand(Int(x), Int(y.rounded(.down))) ? -0.5 : 0
        }
    }

    /* the same on a wide cover, h as a part of its width: dots of the same reach, more of them across */
    static func wide(_ s: Station, _ h: Double, _ world: CoverWorld) -> CoverArt {
        let nx = 27, q = 0.94 / Double(nx), ny = (Int(h * 0.94 / q) - 1) | 1, g = spotGrid(s, 23, world, nx, ny), ox = 0.03, oy = (h - Double(ny) * q) / 2
        var on: [CoverArt.Dot] = [], quiet: [CoverArt.Dot] = []
        for j in 0..<ny {
            for i in 0..<nx {
                let a = g(i, j)
                if a == 0 { continue }
                let d = CoverArt.Dot(x: ox + (Double(i) + 0.5) * q, y: oy + (Double(j) + 0.5) * q, r: q * 0.47 * abs(a))
                if a < 0 { quiet.append(d) } else { on.append(d) }
            }
        }
        return CoverArt(squares: [CoverArt.Square(x: 0, y: 0, w: 1, flip: false, spot: true, on: on, quiet: quiet)])
    }

    private enum One { case mine, spot(Station), tag(Tag) }
    private static func square(_ o: One, _ ox: Double, _ oy: Double, _ w: Double, _ small: Bool, _ under: String?, _ world: CoverWorld) -> CoverArt.Square {
        var f = "saved", v = "", land = false, num = false, letter = false
        if case .tag(let t) = o { f = t.f.rawValue; v = t.v; land = t.f == .country || t.f == .region; num = t.f == .era && v != "oldies"; letter = t.f == .lang }
        if case .spot = o { f = "spot"; land = true }
        if case .mine = o { land = true }
        let n = land || num || letter ? (small ? 15 : land ? 23 : 21) : small ? 11 : 17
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
        let ground = under.map { pattern("genre", $0, n, small) }, pad = w * 0.07, q = (w - pad * 2) / Double(n), base = land || num || letter ? 0.15 : 0.1
        var on: [CoverArt.Dot] = [], quiets: [CoverArt.Dot] = []
        for j in 0..<n {
            for i in 0..<n {
                let a = g(i, j)
                var r = abs(a), quiet = a < 0
                if land { if r == 0 { continue } } else { r = base + (1 - base) * min(1, r); quiet = r <= 0.16 } // even the quiet dots show: it's a grille
                if let ground, quiet || r < 0.3 { quiet = true; r = 0.15 + (flip ? 0.55 : 0.8) * ground(i, j) }
                let d = CoverArt.Dot(x: ox + pad + (Double(i) + 0.5) * q, y: oy + pad + (Double(j) + 0.5) * q, r: q * 0.47 * r)
                if quiet { quiets.append(d) } else { on.append(d) }
            }
        }
        return CoverArt.Square(x: ox, y: oy, w: w, flip: flip, spot: f == "spot", on: on, quiet: quiets)
    }
    static func numerals(_ v: String) -> String {
        var t = v
        if t.count > 4, t.prefix(4).allSatisfy(\.isNumber) { t = String(t.dropFirst(2)) }
        return t.hasSuffix("s") ? String(t.dropLast()) : t
    }

    static func draw(_ o: CoverOf, small: Bool, _ w: CoverWorld) -> CoverArt {
        let vs: [One]
        switch o {
        case .mine: vs = [.mine]
        case .spot(let s): vs = [.spot(s)]
        case .pick(let p): vs = p.tags.map { .tag($0) }
        }
        guard vs.count > 1, case .pick(let p) = o else { return CoverArt(squares: vs.prefix(1).map { square($0, 0, 0, 1, small, nil, w) }) }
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
