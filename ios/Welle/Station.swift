import Foundation

/* ---------- words ---------- */
/* a regular expression that behaves as in the web app: \w is ascii there */
struct Rx: @unchecked Sendable {
    private let re: NSRegularExpression
    init(_ p: String, ignoreCase: Bool = false) {
        re = try! NSRegularExpression(pattern: p.replacingOccurrences(of: "\\w", with: "[A-Za-z0-9_]"), options: ignoreCase ? [.caseInsensitive] : [])
    }
    func hit(_ s: String) -> Bool { re.firstMatch(in: s, range: NSRange(location: 0, length: s.utf16.count)) != nil }
    func groups(_ s: String) -> [String]? {
        guard let m = re.firstMatch(in: s, range: NSRange(location: 0, length: s.utf16.count)) else { return nil }
        return (0..<m.numberOfRanges).map { Range(m.range(at: $0), in: s).map { r in String(s[r]) } ?? "" }
    }
    func replace(_ s: String, _ with: String) -> String { re.stringByReplacingMatches(in: s, range: NSRange(location: 0, length: s.utf16.count), withTemplate: with) }
}

enum Txt {
    /* no accents, no capitals: how everything is searched and compared */
    static func norm(_ t: String) -> String {
        var u = String.UnicodeScalarView()
        for c in t.decomposedStringWithCanonicalMapping.unicodeScalars where !(0x300...0x36f).contains(c.value) { u.append(c) }
        return String(u).lowercased()
    }
    private static func letter(_ c: Unicode.Scalar) -> Bool {
        if c.isASCII { return (c.value >= 97 && c.value <= 122) || (c.value >= 48 && c.value <= 57) || (c.value >= 65 && c.value <= 90) }
        switch c.properties.generalCategory {
        case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter, .decimalNumber, .letterNumber, .otherNumber: return true
        default: return false
        }
    }
    static func isLetter(_ c: Unicode.Scalar) -> Bool { letter(c) && !(c.isASCII && c.value < 65) && ![.decimalNumber, .letterNumber, .otherNumber].contains(c.properties.generalCategory) }
    /* letters and numbers only, one space between words and one at each end, so a pattern can ask for whole words */
    static func flat(_ t: String) -> String {
        var u = String.UnicodeScalarView(" ".unicodeScalars), gap = false, begun = false
        for c in norm(t).unicodeScalars {
            if letter(c) { if gap && begun { u.append(" ") }; gap = false; begun = true; u.append(c) } else { gap = true }
        }
        u.append(" ")
        return String(u)
    }
    /* the same without the spaces, for telling a song from a station's name */
    static func bare(_ t: String) -> String { String(String.UnicodeScalarView(t.lowercased().unicodeScalars.filter(letter))) }
    static func title(_ t: String) -> String {
        var u = String.UnicodeScalarView(), start = true
        for c in t.unicodeScalars {
            if start, c.value >= 97, c.value <= 122 { u.append(Unicode.Scalar(c.value - 32)!) } else { u.append(c) }
            start = c == "-" || c.properties.isWhitespace
        }
        return String(u)
    }
    static func creed(_ name: String, _ tags: String) -> Bool {
        let n = flat(name), t = flat(tags)
        if Words.umma.hit(n) || (Words.umma.hit(t) && (faith.hit(t) || !Words.mixed.hit(t))) { return true }
        if other.hit(t + n) { return false }
        if Words.creed.hit(n) || n.contains(" gospel ") { return true }
        if xmas.hit(n) || t.contains(" community access ") { return false }
        return Words.creed.hit(t) || t.contains(" orthodox ") || (t.contains(" gospel ") && !Words.secular.hit(t))
    }
    private static let other = Rx(#" (?:jewish|torah|hebrew) "#), faith = Rx(#" religi\w* "#), xmas = Rx(#" (?:christmas|xmas|weihnacht\w*|navidad) "#)
    static func secular(_ tags: [String]) -> [String] { tags.filter { !Words.creed.hit(flat($0)) && !Words.umma.hit(flat($0)) } }
    static func tell(_ name: String) -> [String] {
        let n = ["little rock", "round rock", "good news"].reduce(flat(name)) { $0.replacingOccurrences(of: $1, with: "") }
        var out: [String] = []
        for (t, x) in Words.tell where x.hit(n) { out.append(t); if out.count > 3 { break } }
        return out
    }
}

/* ---------- kinds of tag ---------- */
enum Facet: String, CaseIterable, Codable, Hashable {
    case genre, mood, era, topic, lang, country, region
    var name: String {
        switch self {
        case .genre: "Genre"; case .mood: "Mood"; case .era: "Era"; case .topic: "Topic"
        case .lang: "Language"; case .country: "Country"; case .region: "Region"
        }
    }
    var plural: String {
        switch self {
        case .genre: "genres"; case .mood: "moods"; case .era: "eras"; case .topic: "topics"
        case .lang: "languages"; case .country: "countries"; case .region: "regions"
        }
    }
    /* a region is shown as written, a country by its everyday name; the rest are title-cased tags */
    func label(_ v: String) -> String { self == .country ? Facet.land(v) : self == .region ? v : Txt.title(v) }
    /* radio browser gives countries their formal names. people see the everyday one; stations, filters and links keep the original */
    static func land(_ c: String) -> String { Words.lands[c] ?? (c.hasPrefix("The ") ? String(c.dropFirst(4)) : c) }
    private static let decade = Rx(#"^((19|20)?\d0s|oldies)$"#)
    static func kind(_ t: String) -> Facet { Words.mood.contains(t) ? .mood : Words.topic.contains(t) ? .topic : decade.hit(t) ? .era : .genre }
}

struct Tag: Hashable { let f: Facet, v: String; var key: String { f.rawValue + "|" + v } }

/* a filter: a few values per kind, either-or inside a kind and narrowing across them */
struct Pick: Codable, Hashable {
    private(set) var v: [Facet: [String]] = [:]
    init() {}
    init(_ f: Facet, _ x: String) { v = [f: [x]] }
    init(_ d: [Facet: [String]]) { for (f, a) in d { self[f] = a } }
    subscript(f: Facet) -> [String] {
        get { v[f] ?? [] }
        set { var seen = Set<String>(); let a = newValue.filter { seen.insert($0).inserted }; v[f] = a.isEmpty ? nil : a }
    }
    var isEmpty: Bool { v.isEmpty }
    var facets: [Facet] { Facet.allCases.filter { v[$0] != nil } }
    var tags: [Tag] { facets.flatMap { f in self[f].map { Tag(f: f, v: $0) } } }
    func has(_ t: Tag) -> Bool { self[t.f].contains(t.v) }
    /* the same tags in any order are the same filter */
    var key: String { facets.map { f in f.rawValue + ":" + self[f].sorted().joined(separator: "\u{1}") }.joined(separator: "\u{2}") }
    var label: String { facets.map { f in self[f].map(f.label).joined(separator: ", ") }.joined(separator: " · ") }
    func fits(_ s: Station, except: Facet? = nil) -> Bool {
        for (f, want) in v where f != except { if !s.vals(f).contains(where: want.contains) { return false } }
        return true
    }

    /* filters saved by the first version of the app spelled language out and always held all seven */
    private enum K: String, CodingKey { case genre, mood, era, topic, language, country, region }
    private static let keys: [(Facet, K)] = [(.genre, .genre), (.mood, .mood), (.era, .era), (.topic, .topic), (.lang, .language), (.country, .country), (.region, .region)]
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: K.self)
        for (f, k) in Pick.keys { self[f] = try c.decodeIfPresent([String].self, forKey: k) ?? [] }
    }
    func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: K.self)
        for (f, k) in Pick.keys where v[f] != nil { try c.encode(v[f]!, forKey: k) }
    }
}

/* ---------- a station ---------- */
final class Station: Codable, Identifiable, Hashable, @unchecked Sendable {
    let id: String
    private(set) var orig: String
    var name: String // what you call it: orig until you rename it
    var url: String, country: String, state: String, codec: String
    var bitrate: Int, clicks: Int, clicktrend: Int
    var tags: [String], langs: [String]
    var approx = false // no coordinates of its own: settled near a station that has some
    var told = false   // its tags were read from its name
    var thin = false   // standing in from my stations until its details arrive
    var site: String?  // its website: empty when it has none, nil on one saved before the app kept it
    var rank = 0
    private(set) var lat: Double, lon: Double
    /* equirectangular, normalised to 0…1: x runs west to east, y north to south. v: the same place on a unit globe */
    private(set) var x = 0.0, y = 0.0, v = SIMD3<Double>(0, 0, 0)
    private(set) var kinds: [Facet] = []
    private var _hay: String?

    init(id: String, name: String, url: String, lat: Double = .nan, lon: Double = .nan, country: String = "", state: String = "", codec: String = "", bitrate: Int = 0,
         tags: [String] = [], langs: [String] = [], clicks: Int = 0, clicktrend: Int = 0, approx: Bool = false, told: Bool = false, site: String? = nil) {
        self.id = id; orig = name; self.name = name; self.url = url; self.lat = lat; self.lon = lon; self.country = country; self.state = state
        self.codec = codec; self.bitrate = bitrate; self.tags = tags; self.langs = langs; self.clicks = clicks; self.clicktrend = clicktrend; self.approx = approx; self.told = told; self.site = site
        sort(); place(lat, lon)
    }
    func place(_ la: Double, _ lo: Double) {
        lat = la; lon = lo
        guard la.isFinite, lo.isFinite else { return }
        x = (lo + 180) / 360; y = (90 - la) / 180
        let l = lo * .pi / 180, p = la * .pi / 180
        v = SIMD3(cos(p) * cos(l), cos(p) * sin(l), sin(p))
    }
    func setTags(_ t: [String]) { tags = t; sort(); _hay = nil }
    func call(_ n: String?) { name = n ?? orig; _hay = nil }
    private func sort() { kinds = tags.map(Facet.kind) }

    func vals(_ f: Facet) -> [String] {
        switch f {
        case .lang: return langs
        case .country: return country.isEmpty ? [] : [country]
        case .region: return state.isEmpty || state == country ? [] : [state]
        default: return kinds.indices.compactMap { kinds[$0] == f ? tags[$0] : nil }
        }
    }
    var place: String { state != country ? state : "" }
    var land: String { Facet.land(country) }
    var hay: String {
        if let h = _hay { return h }
        let h = Txt.norm(([name, state, country, Words.lands[country] ?? ""] + langs + tags).joined(separator: " "))
        _hay = h
        return h
    }
    /* one from outside this phone's list, with only what was saved: it needs its details looked up */
    var bare: Bool { tags.isEmpty || site == nil }
    /* one that was only standing in gets its details */
    func fill(_ o: Station) {
        orig = o.orig // one that came from another device had only the name you gave it
        url = o.url; country = o.country; state = o.state; codec = o.codec; bitrate = o.bitrate; langs = o.langs; clicks = o.clicks; clicktrend = o.clicktrend
        approx = o.approx; told = o.told; site = o.site; thin = false
        if o.lat.isFinite { place(o.lat, o.lon) }
        setTags(o.tags)
    }

    private enum K: String, CodingKey { case id, name, url, lat, lon, country, state, codec, bitrate, tags, langs, clicks, clicktrend, approx, told, site }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: K.self)
        id = try c.decode(String.self, forKey: .id)
        orig = try c.decode(String.self, forKey: .name); name = orig
        url = try c.decode(String.self, forKey: .url)
        lat = try c.decode(Double.self, forKey: .lat); lon = try c.decode(Double.self, forKey: .lon)
        func s(_ k: K) -> String { (try? c.decodeIfPresent(String.self, forKey: k)) ?? "" }
        func n(_ k: K) -> Int { (try? c.decodeIfPresent(Int.self, forKey: k)) ?? 0 }
        func a(_ k: K) -> [String] { (try? c.decodeIfPresent([String].self, forKey: k)) ?? [] }
        func b(_ k: K) -> Bool { (try? c.decodeIfPresent(Bool.self, forKey: k)) ?? false }
        country = s(.country); state = s(.state); codec = s(.codec); bitrate = n(.bitrate); clicks = n(.clicks); clicktrend = n(.clicktrend)
        tags = a(.tags); langs = a(.langs); approx = b(.approx); told = b(.told); site = try? c.decodeIfPresent(String.self, forKey: .site)
        sort(); place(lat, lon)
    }
    func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: K.self)
        try c.encode(id, forKey: .id); try c.encode(orig, forKey: .name); try c.encode(url, forKey: .url); try c.encode(lat, forKey: .lat); try c.encode(lon, forKey: .lon)
        try c.encode(country, forKey: .country); try c.encode(state, forKey: .state); try c.encode(codec, forKey: .codec); try c.encode(bitrate, forKey: .bitrate)
        try c.encode(tags, forKey: .tags); try c.encode(langs, forKey: .langs); try c.encode(clicks, forKey: .clicks); try c.encode(clicktrend, forKey: .clicktrend)
        if approx { try c.encode(true, forKey: .approx) }
        if told { try c.encode(true, forKey: .told) }
        try c.encodeIfPresent(site, forKey: .site)
    }
    static func == (a: Station, b: Station) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }
}

/* a station few people play, and when it was last heard */
struct Rare {
    let s: Station, at: Date
    func ago(_ now: Date = Date()) -> String {
        let h = Int((now.timeIntervalSince(at) / 3600).rounded()), d = Int((Double(h) / 24).rounded())
        return h < 36 ? "\(h) hours ago" : d < 60 ? "\(d) days ago" : "\(Int((Double(d) / 30).rounded())) months ago"
    }
}

/* ---------- radio browser ---------- */
enum RadioBrowser {
    static let mirrors = ["https://de1.api.radio-browser.info", "https://fi1.api.radio-browser.info", "https://de2.api.radio-browser.info"]
    private(set) static var host = mirrors[0] // the one that answered last goes first

    struct Raw: Decodable {
        let stationuuid: String
        let name, url, url_resolved, country, state, codec, tags, language, homepage: String?
        let geo_lat, geo_long: Double?
        let bitrate, hls, clickcount, clicktrend, lastcheckok: Int?
        let clicktimestamp_iso8601: String?
    }

    /* one station as welle keeps it, or nil when it won't play here. without coordinates it's marked approx: settle() finds it a place */
    static func station(_ s: Raw) -> Station? {
        guard let url = s.url_resolved?.isEmpty == false ? s.url_resolved : s.url, !url.isEmpty, s.hls != 1 else { return nil }
        let name = (s.name ?? "").split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard !name.isEmpty, !Txt.creed(name, s.tags ?? "") else { return nil }
        let la = s.geo_lat ?? .nan, lo = s.geo_long ?? .nan, at = la.isFinite && lo.isFinite && (la != 0 || lo != 0) && abs(la) <= 90 && abs(lo) <= 180
        let tags = Array(Txt.secular(split(s.tags, ",")).prefix(6))
        return Station(id: s.stationuuid, name: name, url: url, lat: at ? la : .nan, lon: at ? lo : .nan, country: s.country ?? "", state: s.state ?? "",
                       codec: s.codec ?? "", bitrate: s.bitrate ?? 0, tags: tags.isEmpty ? Txt.tell(name) : tags, langs: Array(split(s.language, ",;/").prefix(3)),
                       clicks: s.clickcount ?? 0, clicktrend: s.clicktrend ?? 0, approx: !at, told: tags.isEmpty, site: site(s.homepage))
    }
    /* listeners type these addresses in: only a real web address gets through */
    static func site(_ t: String?) -> String {
        guard let u = URL(string: (t ?? "").trimmingCharacters(in: .whitespacesAndNewlines)), let k = u.scheme?.lowercased(), k == "https" || k == "http",
              let h = u.host, h.contains(".") else { return "" }
        return u.absoluteString
    }
    static func split(_ t: String?, _ seps: String) -> [String] {
        (t ?? "").lowercased().split(whereSeparator: seps.contains).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }

    /* many popular stations have no coordinates. each settles near a place that already has a station, in its state when we know a few there, otherwise in its country.
       its id picks the place, so it's the same every time, and one placed before stays where it was. no country, no place */
    static func settle(_ l: [Station], _ base: [Station], known: [String: Station] = [:]) -> [Station] {
        var by: [String: [Station]]?
        func key(_ c: String, _ st: String) -> String { c + "|" + Txt.norm(st).trimmingCharacters(in: .whitespacesAndNewlines) }
        func index() -> [String: [Station]] {
            if let by { return by }
            var m: [String: [Station]] = [:], seen: [String: Set<String>] = [:]
            for s in base where !s.approx && !s.country.isEmpty {
                let p = fix(s.lat) + "," + fix(s.lon) // each place once: a city full of stations doesn't draw them all in
                for k in Set([key(s.country, ""), key(s.country, s.state)]) where seen[k, default: []].insert(p).inserted { m[k, default: []].append(s) }
            }
            by = m
            return m
        }
        return l.compactMap { s in
            guard s.approx, !s.lat.isFinite else { return s }
            if let was = known[s.id], was.lat.isFinite { s.place(was.lat, was.lon); return s }
            guard !s.country.isEmpty else { return nil }
            let m = index(), st = s.state.isEmpty ? nil : m[key(s.country, s.state)]
            guard let a = (st?.count ?? 0) > 2 ? st : m[key(s.country, "")] else { return nil }
            let hex = Array(s.id.replacingOccurrences(of: "-", with: ""))
            func n(_ i: Int) -> Double { i < hex.count ? Double(Int(String(hex[i..<min(hex.count, i + 6)]), radix: 16) ?? 0) / 16777216 : 0 }
            let c = a[min(a.count - 1, Int(n(0) * Double(a.count)))], t = n(6) * 2 * .pi, q = 0.5 * n(20)
            s.place(c.lat + q * sin(t), c.lon + q * cos(t) / max(0.2, cos(c.lat * .pi / 180)))
            return s
        }
    }
    /* one decimal, halves away from zero as in the web app, so both see the same repeats */
    private static func fix(_ d: Double) -> String { let q = abs(d) * 4; return String(format: "%.1f", q == q.rounded() && q.truncatingRemainder(dividingBy: 2) == 1 ? (d < 0 ? -1 : 1) * ((abs(d) * 10).rounded(.down) + 1) / 10 : d) }

    /* one entry per station, most played first. the same name in the same spot is a repeat, and so is one without a place when its country already has that name */
    static func twin(_ s: Station) -> String { Txt.norm(s.orig) + "|" + (s.approx ? s.country : fix(s.lat) + fix(s.lon)) }
    static func namesake(_ s: Station) -> String { Txt.norm(s.orig) + "|" + s.country }
    static func uniq(_ l: [Station], seen known: Set<String> = []) -> [Station] {
        var seen = known, out: [Station] = []
        for ap in [false, true] {
            for s in l where s.approx == ap {
                let t = twin(s)
                if seen.contains(s.id) || seen.contains(t) { continue }
                seen.insert(s.id); seen.insert(t); seen.insert(namesake(s))
                out.append(s)
            }
        }
        return out.enumerated().sorted { $0.element.clicks != $1.element.clicks ? $0.element.clicks > $1.element.clicks : $0.offset < $1.offset }.map(\.element)
    }

    /* ---------- the network ---------- */
    static func get(_ h: String, _ path: String, _ q: [(String, String)], wait: TimeInterval = 8) async throws -> [Raw] {
        guard var c = URLComponents(string: h + path) else { throw URLError(.badURL) }
        if !q.isEmpty { c.queryItems = q.map { URLQueryItem(name: $0.0, value: $0.1) } }
        c.percentEncodedQuery = c.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        guard let u = c.url else { throw URLError(.badURL) }
        var r = URLRequest(url: u, timeoutInterval: wait)
        r.setValue("Welle/1.0", forHTTPHeaderField: "User-Agent")
        let (d, resp) = try await URLSession.shared.data(for: r)
        guard (resp as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode([Raw].self, from: d)
    }
    static func search(_ h: String, _ p: [(String, String)], limit: Int = 100) async throws -> [Raw] {
        try await get(h, "/json/stations/search", [("hidebroken", "true"), ("order", "clickcount"), ("reverse", "true"), ("limit", String(limit))] + p)
    }
    static var hosts: [String] { [host] + mirrors.filter { $0 != host } }

    /* the most played stations with coordinates; without them for the ones that have none */
    static func list(geo: Bool, limit: Int, wait: TimeInterval) async -> [Station]? {
        for h in mirrors.shuffled() {
            guard let raw = try? await get(h, "/json/stations/search", [("has_geo_info", geo ? "true" : "false"), ("hidebroken", "true"), ("order", "clickcount"), ("reverse", "true"), ("limit", String(limit))], wait: wait) else { continue }
            host = h
            let out = raw.compactMap(station).filter { $0.approx != geo }
            if !out.isEmpty { return geo ? uniq(out) : out }
        }
        return nil
    }
    /* the stations without coordinates, which come after the start so they never hold it up */
    static func rest(_ list: [Station]?) async -> [Station]? {
        var l = list
        if l == nil { l = await self.list(geo: true, limit: 8000, wait: 60) }
        guard let l, let r = await self.list(geo: false, limit: 6000, wait: 60) else { return nil }
        return uniq(l + settle(r, l))
    }
    /* the list this phone loads is the most played, so the rarely heard come from the rest: three hundred at random, less the ones that failed their last check, were never played, or were played in the last 6 hours */
    static func rare() async -> [Rare] {
        for h in hosts {
            guard let raw = try? await get(h, "/json/stations/search", [("hidebroken", "true"), ("order", "random"), ("limit", "300"), ("has_geo_info", "true")]) else { continue }
            return rare(raw)
        }
        return []
    }
    static func rare(_ raw: [Raw], now: Date = Date()) -> [Rare] {
        let iso = ISO8601DateFormatter()
        return raw.compactMap { r in
            guard r.lastcheckok == 1, (r.clickcount ?? 0) <= 3, let t = r.clicktimestamp_iso8601.flatMap(iso.date(from:)), now.timeIntervalSince(t) > 6 * 3600 else { return nil }
            guard let s = station(r), !s.approx, s.name.utf16.count <= 60, !Words.rareCreed.hit(Txt.flat(s.name)) else { return nil }
            return Rare(s: s, at: t)
        }
    }
    /* by id, a hundred per request */
    static func byID(_ ids: [String]) async -> [Station] {
        var got: [Station] = []
        for i in stride(from: 0, to: ids.count, by: 100) {
            let part = ids[i..<min(ids.count, i + 100)].joined(separator: ",")
            for h in hosts { if let raw = try? await get(h, "/json/stations/byuuid", [("uuids", part)]) { got += raw.compactMap(station); break } }
        }
        return got
    }
    /* tells radio browser a station was played, as every radio that uses it is asked to */
    static func click(_ id: String) {
        guard id.count == 36, let u = URL(string: host + "/json/url/" + id) else { return }
        var r = URLRequest(url: u, timeoutInterval: 10)
        r.setValue("Welle/1.0", forHTTPHeaderField: "User-Agent")
        URLSession.shared.dataTask(with: r).resume()
    }

    /* several questions at once to one mirror, then to the next when it can't answer them */
    static func ask(_ qs: [(p: [(String, String)], limit: Int, all: Bool)], keep: @escaping @Sendable (Raw, Bool) -> Station?) async -> (ok: Bool, got: [Station]) {
        var got: [Station] = [], ok = false
        for h in hosts {
            let rs = await withTaskGroup(of: (Int, [Station]?).self) { g -> [(Int, [Station]?)] in
                for (i, q) in qs.enumerated() {
                    g.addTask { (i, (try? await search(h, q.p, limit: q.limit))?.compactMap { keep($0, q.all) }) }
                }
                var a: [(Int, [Station]?)] = []
                for await r in g { a.append(r) }
                return a.sorted { $0.0 < $1.0 }
            }
            if Task.isCancelled { break }
            got = rs.flatMap { $0.1 ?? [] }
            ok = rs.allSatisfy { $0.1 != nil }
            if ok || !got.isEmpty { break }
        }
        return (ok, got)
    }
    /* names, tags and places that hold the words. a country among them narrows the rest (“jazz brazil”), and words in another order still match a name */
    static func far(_ raw: String, countries: [String]) async -> (ok: Bool, list: [Station]) {
        let ws = raw.split(whereSeparator: \.isWhitespace).map(String.init), nw = ws.map(Txt.norm), term = " " + nw.joined(separator: " ") + " "
        let c = countries.flatMap { n in [n, Facet.land(n)].map { (n, $0) } }.filter { !$0.1.isEmpty && term.contains(" " + Txt.norm($0.1) + " ") }.max { $0.1.count < $1.1.count } // by its formal or its everyday name
        var qs: [(p: [(String, String)], limit: Int, all: Bool)] = [([("name", raw)], 100, false), ([("tag", raw)], 100, false), ([("state", raw)], 100, false)]
        if let c {
            let cw = Txt.norm(c.1).split(separator: " ").map(String.init), cc = [("country", c.0), ("countryExact", "true")]
            let i = nw.indices.first { k in cw.indices.allSatisfy { k + $0 < nw.count && nw[k + $0] == cw[$0] } } ?? 0
            let rest = ws.indices.filter { $0 < i || $0 >= i + cw.count }.map { ws[$0] }.joined(separator: " ")
            if rest.isEmpty { qs.append((cc, 100, false)) } else { qs += [(cc + [("name", rest)], 100, false), (cc + [("tag", rest)], 100, false)] }
        } else if ws.count > 1 {
            let w = ws.filter { !["radio", "rádio", "ràdio", "fm", "am", "the"].contains($0.lowercased()) }.max { $0.count < $1.count } ?? raw
            qs.append(([("name", w)], 300, true))
        }
        let a = await ask(qs) { r, all -> Station? in
            guard let s = station(r), !all || nw.allSatisfy(s.hay.contains) else { return nil }
            return s
        }
        return (a.ok, a.got)
    }
    /* the rest of a filter: one request per combination, since values in a kind are either-or and kinds narrow each other */
    static func more(_ o: Pick) async -> (ok: Bool, list: [Station]) {
        var qs: [(p: [(String, String)], t: [String])] = [([], [])]
        func cross(_ a: [String], _ f: (inout (p: [(String, String)], t: [String]), String) -> Void) {
            if !a.isEmpty { qs = qs.flatMap { x in a.map { v in var y = x; f(&y, v); return y } } }
        }
        if !o[.region].isEmpty { cross(o[.region]) { $0.p.append(("state", $1)) } } else { cross(o[.country]) { $0.p += [("country", $1), ("countryExact", "true")] } }
        cross(o[.lang]) { $0.p.append(("language", $1)) }
        for f in [Facet.genre, .mood, .era, .topic] { cross(o[f]) { $0.t.append($1) } }
        let want = Set([Facet.genre, .mood, .era, .topic].flatMap { o[$0] })
        let r = await ask(qs.prefix(12).map { q in (q.p + (q.t.count > 1 ? [("tagList", q.t.joined(separator: ","))] : q.t.isEmpty ? [] : [("tag", q.t[0]), ("tagExact", "true")]), 400, false) }) { raw, _ in
            guard let s = station(raw) else { return nil }
            let add = split(raw.tags, ",").filter { want.contains($0) && !s.tags.contains($0) } // a tag you filter by counts even past the six we keep
            if !add.isEmpty { s.setTags(s.tags + add) }
            return o.fits(s) ? s : nil
        }
        return (r.ok, r.got)
    }
}
