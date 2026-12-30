import Foundation

/* the song a station says it's playing: worth showing only when it looks like Artist - Title */
enum Songs {
    static let max = 500, keep: TimeInterval = 180
    private static let ihr = Rx(#"^(.*?) - text="(.*?)" song_spot="([A-Za-z0-9_])""#), file = Rx(#"\.(mp3|m4a|wav|flac)$"#, ignoreCase: true)
    private static let web = Rx(#"https?:|www\.|[A-Za-z0-9_]\.(com|net|org|info|fm|ru|de)\b"#, ignoreCase: true), dash = Rx(#"^(.*?) [-–—˗] (.*)$"#)
    private static let none = Rx(#"^(unknown( artist)?|untitled|undefined|null|n/?a|advert[A-Za-z0-9_]*|ads?|commercials?( break)?|werbung|publicidad|publicit[eé]|jingles?|station id|on air)$"#, ignoreCase: true)
    private static let num = try! NSRegularExpression(pattern: "&#([0-9]{1,6});")

    static func tidy(_ raw: String?, _ s: Station) -> String {
        guard var x = raw else { return "" }
        if let g = ihr.groups(x) { // iHeart stations: M is music, the rest talk and ads
            if g[3] != "M" { return "" }
            x = g[1] + " - " + g[2]
        }
        x = file.replace(x, "")
        for m in num.matches(in: x, range: NSRange(location: 0, length: x.utf16.count)).reversed() {
            guard let r = Range(m.range, in: x), let d = Range(m.range(at: 1), in: x), let c = UInt32(x[d]).flatMap(Unicode.Scalar.init) else { continue }
            x.replaceSubrange(r, with: String(Character(c)))
        }
        for (k, v) in [("&quot;", "\""), ("&apos;", "'"), ("&lt;", "<"), ("&gt;", ">"), ("&amp;", "&")] { x = x.replacingOccurrences(of: k, with: v) }
        var u = String.UnicodeScalarView()
        for c in x.unicodeScalars { u.append(c.value < 0x20 || (0x7f...0x9f).contains(c.value) || (0x200b...0x200f).contains(c.value) || (0x202a...0x202e).contains(c.value) || c.value == 0xfeff ? " " : c) }
        let t = String(u).split(whereSeparator: \.isWhitespace).joined(separator: " ")
        if t.isEmpty || t.utf16.count > 160 || t.contains("\u{fffd}") || "{[<".contains(t.first!) || web.hit(t) { return "" }
        guard let g = dash.groups(t), !g[1].isEmpty else { return "" }
        let a = g[1].trimmingCharacters(in: .whitespaces), b = g[2].trimmingCharacters(in: .whitespaces), fa = Txt.bare(a), fb = Txt.bare(b), me = [s.name, s.orig].map(Txt.bare)
        if fa.isEmpty || fb.isEmpty || fa == fb || !(a + b).unicodeScalars.contains(where: Txt.isLetter) || none.hit(a) || none.hit(b) || me.contains(fa) || me.contains(fb) { return "" }
        return a + " – " + b
    }
    /* newest first, one of each: the same order on every device, so they settle on the same list */
    static func tidy(_ l: [Song]) -> [Song] {
        var seen = Set<String>()
        let once = l.map { ($0, $0.ms, $0.key) }.filter { seen.insert($0.2).inserted } // in steps: xcode 15 can't work out the types in one go
        let byTime = once.sorted { a, b in a.1 != b.1 ? a.1 > b.1 : a.2 < b.2 }
        var n = 0, starred = 0 // starred ones are counted apart, so newer songs never push them out
        var out: [Song] = []
        for z in byTime {
            if z.0.f == 1 { starred += 1; if starred <= max { out.append(z.0) } } else { n += 1; if n <= max { out.append(z.0) } }
        }
        return out
    }
    static func parts(_ t: String) -> (a: String, b: String) {
        guard let r = t.range(of: " – ") else { return ("", t) }
        return (String(t[..<r.lowerBound]), String(t[r.upperBound...]))
    }

    /* a search, not a match: stations send only text. brackets like [1sZV and slashes only get in its way */
    static let services = [("spotify", "Spotify", "https://open.spotify.com/search/"), ("deezer", "Deezer", "https://www.deezer.com/search/")]
    private static let brackets = Rx(#"\[[^\]]*\]?"#), ok = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.!~*'()")
    static func url(_ t: String, _ base: String) -> URL? {
        let q = brackets.replace(t.replacingOccurrences(of: " – ", with: " "), " ").map { $0 == "/" || $0 == "\\" ? " " : String($0) }.joined()
            .split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return q.addingPercentEncoding(withAllowedCharacters: ok).flatMap { URL(string: base + $0) }
    }
    /* its cover: the worker finds it on deezer and sends the picture's id, so this phone never sends a title anywhere */
    static func art(_ a: String, _ n: Int) -> URL? { URL(string: "https://cdn-images.dzcdn.net/images/cover/\(a)/\(n)x\(n)-000000-80-0-0.jpg") }

    static func day(_ d: Date, now: Date = Date(), _ c: Calendar = .current) -> String {
        let k = c.dateComponents([.day], from: c.startOfDay(for: d), to: c.startOfDay(for: now)).day ?? 0
        if k <= 0 { return "Today" }
        if k == 1 { return "Yesterday" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_GB"); f.calendar = c
        f.dateFormat = k < 7 ? "EEEE" : c.component(.year, from: d) == c.component(.year, from: now) ? "d MMMM" : "d MMMM yyyy"
        return f.string(from: d)
    }

    /* what the worker says about a station: a song, nothing right now, missed this time, or never */
    struct Answer: Decodable { let t: String?, a: String?, g: Int?, miss: String?, no: Bool? }
    static let api = "https://welle-now.carlosmarchinfo.workers.dev/v1/"
    static func ask(_ id: String) async -> Answer? {
        guard let u = URL(string: api + id) else { return nil }
        var r = URLRequest(url: u, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 12)
        r.setValue("app://radio.welle.app", forHTTPHeaderField: "Origin") // says who's asking: the worker answers only the origins it lists
        guard let (d, resp) = try? await URLSession.shared.data(for: r), (resp as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return try? JSONDecoder().decode(Answer.self, from: d)
    }
    static func isID(_ s: String) -> Bool { s.count == 36 && s.allSatisfy { $0 == "-" || ("0"..."9").contains($0) || ("a"..."f").contains($0) } }
    static func isArt(_ s: String) -> Bool { s.count == 32 && s.allSatisfy { ("0"..."9").contains($0) || ("a"..."f").contains($0) } }
}

/* welle's own count of plays (plays/ in the repo): 20 s on a station is one, at most one a day for each station here. it's told the station and nothing else, and what was counted today is remembered only on this phone */
enum Plays {
    struct Counted: Codable { let d: String, s: [String] }
    static let api = "https://welle-plays.carlosmarchinfo.workers.dev/v1/"
    static func day(_ t: Date = Date()) -> String { String(ISO8601DateFormatter().string(from: t).prefix(10)) } // utc, as the counter's days
    static func had(_ d: String) -> [String] { let c = Store.get("counted", nil as Counted?); return c?.d == d ? c!.s : [] }
    static func isID(_ s: String) -> Bool { Songs.isID(s) && UUID(uuidString: s) != nil }
    static func count(_ id: String) async {
        let d = day()
        guard isID(id), !had(d).contains(id), let u = URL(string: api + id) else { return }
        var r = URLRequest(url: u, timeoutInterval: 12)
        r.httpMethod = "POST"
        r.setValue("app://radio.welle.app", forHTTPHeaderField: "Origin")
        guard let (_, resp) = try? await URLSession.shared.data(for: r), let c = (resp as? HTTPURLResponse)?.statusCode, (200..<300).contains(c) else { return }
        await MainActor.run { Store.set("counted", Counted(d: d, s: had(d) + [id])) }
    }
}
