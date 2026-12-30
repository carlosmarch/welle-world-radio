import Foundation

/* how many stations carry each value of one kind, in the order they were first seen, so ties always fall the same way */
struct Tally {
    private var at: [String: Int] = [:]
    private(set) var items: [(v: String, c: Int)] = []
    mutating func add(_ v: String, _ n: Int = 1) {
        if let i = at[v] { items[i].c += n } else { at[v] = items.count; items.append((v, n)) }
    }
    subscript(v: String) -> Int? { at[v].map { items[$0].c } }
    var ranked: [(v: String, c: Int)] {
        items.enumerated().sorted { $0.element.c != $1.element.c ? $0.element.c > $1.element.c : $0.offset < $1.offset }.map(\.element)
    }
}

enum Tags {
    static let max = 48

    /* what each value would leave with the rest of the pick: a kind's own values don't narrow it. one pass for all seven kinds */
    static func counts(_ stations: [Station], _ o: Pick = Pick(), hidden: Set<Tag> = []) -> [Facet: Tally] {
        var m = Dictionary(uniqueKeysWithValues: Facet.allCases.map { ($0, Tally()) })
        let want = o.facets.map { ($0, Set(o[$0])) }
        for s in stations {
            var miss: Facet?, out = false
            for (f, w) in want where !s.vals(f).contains(where: w.contains) {
                if miss != nil { out = true; break }
                miss = f
            }
            if out { continue }
            func add(_ f: Facet, _ v: String) { if (miss == nil || miss == f) && (hidden.isEmpty || !hidden.contains(Tag(f: f, v: v))) { m[f]!.add(v) } }
            for (i, t) in s.tags.enumerated() { add(s.kinds[i], t) }
            for l in s.langs { add(.lang, l) }
            if !s.country.isEmpty { add(.country, s.country) }
            if !s.state.isEmpty, s.state != s.country { add(.region, s.state) }
        }
        for (f, _) in want { for v in o[f] where m[f]![v] == nil { m[f]!.add(v, 0) } }
        return m
    }

    /* tags that turn up on the same stations, weighed so the ones that go with everything don't always win */
    static func kin(_ t: String, _ stations: [Station], hidden: Set<Tag>) -> [(v: String, c: Int)] {
        var all = Tally(), w = Tally()
        for s in stations {
            let me = s.tags.contains(t)
            for (i, x) in s.tags.enumerated() where x != t && !Words.generic.contains(x) && !hidden.contains(Tag(f: s.kinds[i], v: x)) {
                all.add(x)
                if me { w.add(x) }
            }
        }
        var out: [(v: String, p: Double, c: Int, i: Int)] = []
        for (v, c) in w.items where c > 2 && Facet.kind(v) != .topic { let n = all[v] ?? 1; out.append((v: v, p: Double(c) / Double(n).squareRoot(), c: n, i: out.count)) }
        return out.sorted { a, b in a.p != b.p ? a.p > b.p : a.i < b.i }.map { (v: $0.v, c: $0.c) }
    }

    /* stations like a song you heard. its genre comes from deezer; without one, the genres of the station that played it (src) stand in. the first three come from three countries when they can */
    static func like(_ x: Song, src: Station?, _ stations: [Station], saved: Set<String>, hidden: Set<Tag>) -> [Station] {
        func genres(_ s: Station) -> [String] { s.tags.indices.filter { s.kinds[$0] == .genre && !Words.generic.contains(s.tags[$0]) && !hidden.contains(Tag(f: .genre, v: s.tags[$0])) }.map { s.tags[$0] } }
        let want = Set((x.g.flatMap { Words.deezer[$0] } ?? []).filter { !hidden.contains(Tag(f: .genre, v: $0)) }), own = Set(src.map(genres) ?? [])
        if want.isEmpty, own.isEmpty { return [] }
        let all = Double(stations.count)
        var n: [String: Int] = [:], out: [(s: Station, p: Double, i: Int)] = []
        for s in stations { for t in s.tags where own.contains(t) { n[t, default: 0] += 1 } }
        for (i, s) in stations.enumerated() where s.id != x.s && !saved.contains(s.id) && s.name.utf16.count <= 60 {
            let g = genres(s), hit = g.contains(where: want.contains)
            guard want.isEmpty ? g.contains(where: own.contains) : hit else { continue }
            var p: Double = hit ? 6 : 0
            for t in g where own.contains(t) { p += log(all / Double(n[t] ?? 1)) }
            p /= Double(Swift.max(1, s.tags.count)).squareRoot()
            if let src {
                if s.country == src.country { p += 0.3 }
                if s.langs.contains(where: src.langs.contains) { p += 0.3 }
            }
            out.append((s: s, p: p * (1 - 0.5 * Double(i) / all), i: i))
        }
        out.sort { a, b in a.p != b.p ? a.p > b.p : a.i < b.i }
        var top: [Station] = [], rest: [Station] = [], lands = Set<String>()
        for o in out.prefix(100) { if top.count < 3, lands.insert(o.s.country).inserted { top.append(o.s) } else { rest.append(o.s) } }
        return top + rest
    }

    /* the same stations grouped by tag instead of place: each sits under its most common genre, or tag. the scale runs through the groups biggest first */
    static func groups(_ pool: [Station], shared: Set<String>, hidden: Set<Tag>) -> [(t: String, list: [Station])] {
        func ok(_ s: Station, _ i: Int) -> Bool { !Words.generic.contains(s.tags[i]) && !shared.contains(s.tags[i]) && (hidden.isEmpty || !hidden.contains(Tag(f: s.kinds[i], v: s.tags[i]))) }
        var cnt: [String: Int] = [:], by: [String: [Station]] = [:]
        for s in pool { for i in s.tags.indices where ok(s, i) { cnt[s.tags[i], default: 0] += 1 } }
        for s in pool {
            var best = "", bc = 0
            for i in s.tags.indices where ok(s, i) {
                let c = cnt[s.tags[i]]! + (s.kinds[i] == .genre ? 1_000_000 : 0)
                if c > bc { bc = c; best = s.tags[i] }
            }
            by[best, default: []].append(s)
        }
        let g = by.filter { !$0.key.isEmpty }.sorted { $0.value.count != $1.value.count ? $0.value.count > $1.value.count : $0.key < $1.key }
        let rest = (g.dropFirst(max).flatMap(\.value) + (by[""] ?? [])).sorted { $0.rank < $1.rank }
        return g.prefix(max).map { (t: $0.key, list: $0.value) } + (rest.isEmpty ? [] : [(t: "", list: rest)])
    }
}

/* what you like, learned here and kept here: minutes listened, stations and filters saved, tags you stay with, what you pick from a search. points halve every 30 days, so it follows you.
   it never leaves the device */
struct Taste: Codable {
    struct Mark: Codable { var p: Double; var at: Double }
    var t: [String: Mark] = [:]
    var h: [String: Mark] = [:] // minutes heard, by station
    var o: [Facet] = []         // the kinds picked in onboarding
    static let half = 2_592_000.0, max = 300

    func liked(_ k: String, now: Double = Date().timeIntervalSince1970) -> Double { t[k].map { $0.p * pow(0.5, (now - $0.at) / Taste.half) } ?? 0 }
    mutating func like(_ f: Facet, _ v: String, _ n: Double, now: Double = Date().timeIntervalSince1970) {
        guard !v.isEmpty, !Words.generic.contains(v) else { return }
        let k = f.rawValue + "|" + v, w = liked(k, now: now) + n
        t[k] = w > 0.05 ? Mark(p: (w * 100).rounded() / 100, at: now) : nil
    }
    /* a station with many tags says less about each */
    mutating func like(_ s: Station, _ n: Double) {
        let m = n / Double(Swift.max(1, s.tags.count)).squareRoot()
        for (i, x) in s.tags.enumerated() { like(s.kinds[i], x, m) }
        like(.country, s.country, n * 0.5)
        for l in s.langs { like(.lang, l, n * 0.5) }
    }
    mutating func like(_ o: Pick, _ n: Double) { for x in o.tags { like(x.f, x.v, n) } }
    mutating func heard(_ s: Station, _ sec: Double) {
        guard sec >= 20 else { return }
        let m = min(20, sec / 60)
        h[s.id] = Mark(p: (((h[s.id]?.p ?? 0) + m) * 10).rounded() / 10, at: Date().timeIntervalSince1970)
        like(s, m)
    }
    mutating func trim() {
        if t.count > Taste.max { let now = Date().timeIntervalSince1970; for (k, _) in t.sorted(by: { liked($0.key, now: now) > liked($1.key, now: now) }).dropFirst(Taste.max) { t[k] = nil } }
        if h.count > Taste.max { for (k, _) in h.sorted(by: { $0.value.at > $1.value.at }).dropFirst(Taste.max) { h[k] = nil } }
    }

    /* your tags of a kind, best first. ones hardly any station has would lead nowhere, so wider tags weigh more */
    func tops(_ f: Facet, _ all: Tally, _ stations: Int) -> [String] {
        t.keys.filter { $0.hasPrefix(f.rawValue + "|") }.compactMap { k -> (String, Double)? in
            let v = String(k.dropFirst(f.rawValue.count + 1)), w = liked(k)
            guard w >= 3, let n = all[v], Double(n) > Swift.max(1, Double(stations) / 700), !v.allSatisfy(\.isNumber) else { return nil }
            return (v, w * log(Double(n)))
        }.sorted { $0.1 != $1.1 ? $0.1 > $1.1 : $0.0 < $1.0 }.map(\.0)
    }

    /* for you: stations that share the tags you like, rarer ones counting for more (up to a point), leaving out what you've saved or already know.
       at most a quarter of what shows leans on the same tag, so one habit doesn't fill it */
    func forYou(_ stations: [Station], saved: Set<String>, hidden: Set<Tag>, tagged: Bool) -> [Station] {
        guard !stations.isEmpty else { return [] }
        let all = Double(stations.count)
        var n: [String: Int] = [:], w: [String: Double] = [:]
        for s in stations { for x in s.tags { n[x, default: 0] += 1 } }
        let off = Set(hidden.map(\.key))
        for k in t.keys where !off.contains(k) { w[k] = liked(k).squareRoot() * (k.hasPrefix("country|") || k.hasPrefix("lang|") ? 0.6 : 1) }
        var out: [(s: Station, lead: String, p: Double)] = []
        for (i, s) in stations.enumerated() where !saved.contains(s.id) && (h[s.id]?.p ?? 0) < 5 && s.name.utf16.count <= 60 { // a name that long is stuffed with search words
            var sum = 0.0, lead = "", lw = 0.0
            for (j, x) in s.tags.enumerated() {
                guard let y = w[s.kinds[j].rawValue + "|" + x] else { continue }
                let z = y * log(all / Swift.max(Double(n[x] ?? 1), all / 60))
                sum += z
                if z > lw { lw = z; lead = x }
            }
            let cw = w["country|" + s.country] ?? 0, lg = s.langs.map { w["lang|" + $0] ?? 0 }.max() ?? 0
            if lead.isEmpty { // a place or a language alone counts only while there's no tag to go by
                if tagged || (cw == 0 && lg == 0) { continue }
                lead = cw > lg ? "country" : "lang"
            }
            sum = sum / Double(Swift.max(1, s.tags.count)).squareRoot() + cw + lg
            out.append((s, lead, sum * (1 - 0.5 * Double(i) / all))) // the list runs from the most played, so of two alike the better known comes first
        }
        let order = out.enumerated().sorted { $0.element.p != $1.element.p ? $0.element.p > $1.element.p : $0.offset < $1.offset }.map(\.element)
        var pick: [Station] = [], rest: [Station] = [], c: [String: Int] = [:]
        for o in order {
            if pick.count >= 100 { break }
            if c[o.lead, default: 0] < 4 * (1 + pick.count / 14) { c[o.lead, default: 0] += 1; pick.append(o.s) } else { rest.append(o.s) }
        }
        return Array((pick + rest).prefix(100))
    }
}
