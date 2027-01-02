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

/* two tags you like as one filter, and three of the stations it holds */
struct Mix: Identifiable, Hashable { let pick: Pick, names: [String]; var id: String { pick.key } }
/* the stations gaining plays in one genre, most first */
struct Rising: Identifiable, Hashable { let g: String, list: [Station]; var id: String { g } }
/* a title, a line, the tag its picture is drawn from and its covers. one a day, in turn, the same as EDITS in the web app */
struct Theme: Hashable {
    let title, line, art: String, tags: [String]
    static let all: [Theme] = [
        Theme(title: "Play it back", line: "Every decade still has stations of its own.", art: "oldies", tags: ["1980s", "1970s", "1960s", "1990s", "1950s", "2000s"]),
        Theme(title: "After dark", line: "Slow stations for a late hour.", art: "chill", tags: ["downtempo", "chill", "lounge", "smooth jazz", "ambient", "chillout"]),
        Theme(title: "On the floor", line: "Somewhere it’s always Saturday night.", art: "techno", tags: ["house", "techno", "disco", "deep house", "trance", "drum and bass"]),
        Theme(title: "Warm currents", line: "Rhythms from the Caribbean to Lagos.", art: "reggae", tags: ["reggae", "salsa", "cumbia", "afrobeats", "dancehall", "bachata"]),
        Theme(title: "All talk", line: "Voices from everywhere, no songs.", art: "talk", tags: ["news", "talk", "comedy", "culture", "sports", "politics"]),
        Theme(title: "By hand", line: "Wood, wire and not much else.", art: "folk", tags: ["folk", "blues", "country", "bluegrass", "acoustic", "americana"]),
        Theme(title: "Louder", line: "For when the neighbours are out.", art: "metal", tags: ["metal", "hard rock", "punk", "alternative rock", "hardcore", "heavy metal"]),
    ]
}

extension Tags {
    /* each of your genres with a mood, a decade or a place, in the partners' order, as long as five stations have both. the same partner twice at most */
    static func mixes(_ stations: [Station], genres: [String], partners: [Tag]) -> [Mix] {
        var has: [String: [Facet: Tally]] = [:]
        for g in genres { has[g] = counts(stations, Pick(.genre, g)) }
        var use: [Tag: Int] = [:], seen = Set<String>(), out: [Mix] = []
        for _ in 0..<3 {
            for g in genres where out.count < 8 {
                var best: (t: Tag, n: Int)?
                for t in partners {
                    let n = use[t] ?? 0
                    if n > 1 || seen.contains(g + t.key) || n >= (best?.n ?? 9) { continue } // the least used so far, and of two alike the first
                    if (has[g]?[t.f]?[t.v] ?? 0) > 4 { best = (t: t, n: n) }
                }
                guard let p = best?.t else { continue }
                seen.insert(g + p.key); use[p, default: 0] += 1
                let o = Pick([.genre: [g], p.f: [p.v]])
                out.append(Mix(pick: o, names: names(stations.filter { o.fits($0) })))
            }
        }
        return out
    }
    /* the most played ones with a name that reads well */
    private static func names(_ l: [Station]) -> [String] {
        let few = l.filter { s in s.name.utf16.count <= 28 && (s.name.unicodeScalars.first.map { $0.properties.isAlphabetic || $0.properties.numericType != nil } ?? false) }
        return (few.count > 2 ? few : l).prefix(3).map { $0.name.trimmingCharacters(in: .whitespaces) }
    }

    /* your genres first, then well-known ones, each with at least three stations on the rise. up: those stations, fastest first */
    static let known = ["pop", "rock", "jazz", "electronic", "classical", "hip hop", "house", "soul", "ambient", "disco", "folk", "metal", "reggae", "blues", "country", "techno"]
    static func rising(_ up: [Station], mine: [String], hidden: Set<Tag>) -> [Rising] {
        var m: [String: [Station]] = [:], seen = Set<String>(), out: [Rising] = []
        for s in up { for t in s.tags { m[t, default: []].append(s) } }
        for g in Array(mine.prefix(4)) + known where out.count < 12 && seen.insert(g).inserted && !hidden.contains(Tag(f: .genre, v: g)) {
            if let l = m[g], l.count > 2 { out.append(Rising(g: g, list: Array(l.prefix(100)))) }
        }
        return out.count > 1 ? out : []
    }

    /* the day's theme, or the next one with at least three covers to show */
    static func theme(day: Int, _ by: [Facet: Tally]) -> (at: Theme, on: [(t: Tag, c: Int)])? {
        for i in Theme.all.indices {
            let z = Theme.all[(day + i) % Theme.all.count]
            var on: [(t: Tag, c: Int)] = []
            for v in z.tags { let t = Tag(f: Facet.kind(v), v: v); if let c = by[t.f]?[v], c > 1 { on.append((t: t, c: c)) } }
            if on.count > 2 { return (at: z, on: on) }
        }
        return nil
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

    /* for you: the first seven follow right now, the next seven what you like over time, and the rest take turns. here: the station playing, which right now leaves out */
    func forYou(_ stations: [Station], saved: Set<String>, hidden: Set<Tag>, mine: Bool, tagged: Bool, moment: Moment = Moment(), here: Station? = nil, now: Double = Date().timeIntervalSince1970) -> [Station] {
        guard !stations.isEmpty else { return [] }
        var n: [String: Int] = [:]
        for s in stations { for x in s.tags { n[x, default: 0] += 1 } }
        var leave = saved.union(moment.out)
        if let here { leave.insert(here.id) }
        var b: [Station] = []
        if mine {
            var p: [String: Double] = [:]
            for k in t.keys { p[k] = liked(k, now: now) }
            b = rank(p, stations, n, leave: leave, hidden: hidden, tagged: tagged)
        }
        guard moment.on(now) else { return b }
        var p: [String: Double] = [:], tag = false
        for k in moment.t.keys {
            let x = moment.points(k, now)
            p[k] = x
            if x >= 0.2, !k.hasPrefix("country|"), !k.hasPrefix("lang|"), !k.hasPrefix("region|") { tag = true }
        }
        let a = rank(p, stations, n, leave: leave, hidden: hidden, tagged: tag)
        var out = Array(a.prefix(7)), seen = Set(out.map(\.id))
        func add(_ s: Station) { if seen.insert(s.id).inserted { out.append(s) } }
        let need = out.count + 7
        for s in b { if out.count >= need { break }; add(s) }
        for i in 0..<100 { if i < a.count { add(a[i]) }; if i < b.count { add(b[i]) } }
        return Array(out.prefix(100))
    }
    /* stations that share the tags with points, rarer ones counting for more (up to a point), leaving out what you've saved, already know or just left.
       at most a quarter of what shows leans on the same tag, so one habit doesn't fill it */
    private func rank(_ points: [String: Double], _ stations: [Station], _ n: [String: Int], leave: Set<String>, hidden: Set<Tag>, tagged: Bool) -> [Station] {
        let all = Double(stations.count), off = Set(hidden.map(\.key))
        var w: [String: Double] = [:]
        for (k, p) in points where !off.contains(k) {
            let far = k.hasPrefix("country|") || k.hasPrefix("lang|"), root = abs(p).squareRoot()
            w[k] = (p < 0 ? -root : root) * (far ? 0.6 : 1)
        }
        var out: [(s: Station, lead: String, p: Double)] = []
        for (i, s) in stations.enumerated() where !leave.contains(s.id) && (h[s.id]?.p ?? 0) < 5 && s.name.utf16.count <= 60 { // a name that long is stuffed with search words
            var sum = 0.0, lead = "", lw = 0.0
            for (j, x) in s.tags.enumerated() {
                guard let y = w[s.kinds[j].rawValue + "|" + x] else { continue }
                let z = y * log(all / Swift.max(Double(n[x] ?? 1), all / 60))
                sum += z
                if z > lw { lw = z; lead = x }
            }
            let cw = w["country|" + s.country] ?? 0, lg = Swift.max(0, s.langs.map { w["lang|" + $0] ?? 0 }.max() ?? 0)
            if lead.isEmpty { // a place or a language alone counts only while there's no tag to go by
                if tagged || (cw <= 0 && lg == 0) { continue }
                lead = cw > lg ? "country" : "lang"
            }
            sum = sum / Double(Swift.max(1, s.tags.count)).squareRoot() + cw + lg
            if sum > 0 { out.append((s, lead, sum * (1 - 0.5 * Double(i) / all))) } // the list runs from the most played, so of two alike the better known comes first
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

/* right now: what you've done in the last minutes, beside what you like over time. a star, a save or a tag you tap counts at once, listening from 20 s and then every minute, a song's genre from 20 s, and leaving a station within 20 s counts against it.
   points halve every 10 minutes and live only in memory, so every visit starts from what you like over time. the same numbers as the web app's */
struct Moment {
    static let half = 600.0
    private(set) var t: [String: Taste.Mark] = [:]
    var out = Set<String>()                      // stations you just left: not in for you again this visit
    private var gave: [String: Double] = [:]     // stars and saves that count, and when; 0 for one taken off that was from before
    var star: (key: String, at: Date)?           // the song you starred last
    private var genre = ""

    func points(_ k: String, _ now: Double) -> Double { t[k].map { $0.p * pow(0.5, (now - $0.at) / Moment.half) } ?? 0 }
    func on(_ now: Double) -> Bool { t.keys.contains { points($0, now) >= 0.2 } }
    mutating func like(_ f: Facet, _ v: String, _ n: Double, now: Double = Date().timeIntervalSince1970) {
        guard !v.isEmpty, !Words.generic.contains(v) else { return }
        let k = f.rawValue + "|" + v, w = Swift.max(-4, points(k, now) + n)
        t[k] = abs(w) > 0.05 ? Taste.Mark(p: w, at: now) : nil
    }
    /* not: tags that aren't to blame */
    mutating func like(_ s: Station, _ n: Double, not: Set<String> = [], now: Double = Date().timeIntervalSince1970) {
        let m = n / Double(Swift.max(1, s.tags.count)).squareRoot()
        for (i, x) in s.tags.enumerated() where !not.contains(s.kinds[i].rawValue + "|" + x) { like(s.kinds[i], x, m, now: now) }
        if !not.contains("country|" + s.country) { like(.country, s.country, n * 0.5, now: now) }
        for l in s.langs where !not.contains("lang|" + l) { like(.lang, l, n * 0.5, now: now) }
    }
    mutating func like(_ o: Pick, _ n: Double) { for x in o.tags { like(x.f, x.v, n) } }
    /* a song says more about its genre than about the station that played it; without a genre the station stands in. src: that station, when it counts too */
    mutating func song(_ g: Int?, _ src: Station?, _ n: Double, now: Double = Date().timeIntervalSince1970) {
        let l = g.flatMap { Words.deezer[$0] } ?? []
        for x in l { like(Facet.kind(x), x, n / Double(l.count).squareRoot(), now: now) }
        if let src { like(src, l.isEmpty ? n : n * 0.3, now: now) }
    }
    /* a star or a save, and taking it back: undoing one leaves things as they were, and removing an old one says nothing about now */
    mutating func gift(_ k: String, _ on: Bool, now: Double = Date().timeIntervalSince1970, _ add: (inout Moment, Double) -> Void) {
        let was = gave[k]
        if on {
            if was == 0 { gave[k] = nil; return }
            gave[k] = now; add(&self, 10)
        } else if let was, was > 0 {
            gave[k] = nil; add(&self, -10 * pow(0.5, (now - was) / Moment.half))
        } else { gave[k] = 0 }
    }
    /* the genre you're on right now. another has to be clearly ahead to take its place, so two alike don't keep swapping */
    mutating func top(_ all: Tally, _ stations: Int, hidden: Set<Tag>, now: Double = Date().timeIntervalSince1970) -> String? {
        var l: [(v: String, p: Double)] = []
        for k in t.keys where k.hasPrefix("genre|") {
            let v = String(k.dropFirst(6)), p = points(k, now)
            guard p >= 0.4, !hidden.contains(Tag(f: .genre, v: v)), let n = all[v], Double(n) > Swift.max(1, Double(stations) / 700) else { continue }
            l.append((v: v, p: p * log(Double(n))))
        }
        l.sort { a, b in a.p != b.p ? a.p > b.p : a.v < b.v }
        guard let first = l.first else { genre = ""; return nil }
        let was = l.first { $0.v == genre }
        if let was, was.p >= first.p * 0.75 { return genre }
        genre = first.v
        return genre
    }
}
