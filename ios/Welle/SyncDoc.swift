import Foundation
import CryptoKit

/* any json, compared by what it says, not by how it was written. entries from other devices are kept as they came, so what this app doesn't know about them survives the trip */
enum JSON: Codable, Hashable, Sendable {
    case null, bool(Bool), num(Double), str(String), arr([JSON]), obj([String: JSON])
    init(from d: Decoder) throws {
        let c = try d.singleValueContainer()
        if c.decodeNil() { self = .null } else if let v = try? c.decode(Bool.self) { self = .bool(v) } else if let v = try? c.decode(Double.self) { self = .num(v) }
        else if let v = try? c.decode(String.self) { self = .str(v) } else if let v = try? c.decode([JSON].self) { self = .arr(v) } else { self = .obj(try c.decode([String: JSON].self)) }
    }
    func encode(to e: Encoder) throws {
        var c = e.singleValueContainer()
        switch self {
        case .null: try c.encodeNil()
        case .bool(let v): try c.encode(v)
        case .num(let v): if v == v.rounded(), abs(v) < 9e15 { try c.encode(Int64(v)) } else { try c.encode(v) }
        case .str(let v): try c.encode(v)
        case .arr(let v): try c.encode(v)
        case .obj(let v): try c.encode(v)
        }
    }
    subscript(_ k: String) -> JSON? { if case .obj(let o) = self { return o[k] }; return nil }
    var text: String? { if case .str(let s) = self { return s }; return nil }
    var number: Double? { if case .num(let n) = self { return n }; return nil }
    var list: [JSON] { if case .arr(let a) = self { return a }; return [] }
    var map: [String: JSON] { if case .obj(let o) = self { return o }; return [:] }
    /* the first saved filters held one value per kind instead of a list */
    var texts: [String] { text.map { [$0] } ?? list.compactMap(\.text) }
}

/* what travels: my stations, saved filters, hidden stations and tags, names, songs heard, and the devices in the group. the web app's shape, to the letter */
struct SyncDoc: Codable, Equatable, Sendable {
    var s: [JSON] = [], f: [JSON] = [], h: [JSON] = [], t: [JSON] = []
    var n: [String: JSON] = [:], d: [String: JSON] = [:]
    var by: String?
    var g: [JSON]?, e: String? // songs and their list's mark; none in what a version from before them wrote
    struct Newer: Error {}

    init() {}
    init(from c: Decoder) throws {
        let j = try JSON(from: c)
        guard j["v"]?.number == 1 else { throw Newer() } // a shape this version doesn't know: leave it alone rather than write over it
        s = j["s"]?.list ?? []; f = j["f"]?.list ?? []; h = j["h"]?.list ?? []; t = j["t"]?.list ?? []
        n = j["n"]?.map ?? [:]; d = j["d"]?.map ?? [:]; by = j["by"]?.text
        if case .arr(let a)? = j["g"] { g = a; e = j["e"]?.text }
    }
    func encode(to e: Encoder) throws {
        var o: [String: JSON] = ["v": .num(1), "s": .arr(s), "f": .arr(f), "h": .arr(h), "t": .arr(t), "n": .obj(n), "d": .obj(d)]
        if let by { o["by"] = .str(by) }
        if let g { o["g"] = .arr(g) }
        if let mark = self.e { o["e"] = .str(mark) }
        try JSON.obj(o).encode(to: e)
    }

    /* ---------- what an entry goes by ---------- */
    static func id(_ x: JSON) -> String { x["id"]?.text ?? "" }
    static func tag(_ x: JSON) -> String { (x["f"]?.text ?? "") + "|" + (x["v"]?.text ?? "") }
    static func song(_ x: JSON) -> String { "\(x["s"]?.text ?? "")|\(x["t"]?.number ?? 0)" }
    static func filter(_ x: JSON) -> String { (x["pick"]?.map ?? [:]).map { ($0.key, $0.value.texts.sorted()) }.filter { !$0.1.isEmpty }.sorted { $0.0 < $1.0 }.map { $0.0 + ":" + $0.1.joined(separator: "\u{1}") }.joined(separator: "\u{2}") }

    /* ---------- the merge: what changed here since base is replayed on top of what the server has ---------- */
    /* songs came later than the rest, and a version from before them writes the doc without them. so their list has a mark: when it went missing, whoever puts it back
       gives it a new one, and a device that sees a mark it doesn't know adds the two lists up. otherwise it would take the gap for songs removed */
    static func merge(_ b: SyncDoc?, _ l: SyncDoc, _ r: SyncDoc) -> SyncDoc {
        let b = b ?? SyncDoc()
        var m = SyncDoc()
        m.s = lists(b.s, l.s, r.s, id); m.f = lists(b.f, l.f, r.f, filter); m.h = lists(b.h, l.h, r.h, id); m.t = lists(b.t, l.t, r.t, tag)
        for k in Set(l.n.keys).union(r.n.keys) { m.n[k] = l.n[k] != b.n[k] ? l.n[k] : r.n[k] }
        m.d = r.d; m.by = r.by
        let mark = r.g == nil ? nil : r.e
        m.e = mark ?? SyncBox.random(9)
        m.g = newest(lists(mark != nil && mark == b.e ? b.g ?? [] : [], l.g ?? [], r.g ?? [], song))
        return m
    }
    private static func newest(_ l: [JSON]) -> [JSON] {
        let keyed = l.map { ($0, $0["t"]?.number ?? 0, song($0)) } // in steps: xcode 15 can't work out the types in one go
        let byTime = keyed.sorted { a, b in a.1 != b.1 ? a.1 > b.1 : a.2 < b.2 }
        var n = 0, starred = 0 // starred ones are counted apart, as in Songs.tidy
        var out: [JSON] = []
        for z in byTime {
            if z.0["f"]?.number == 1 { starred += 1; if starred <= Songs.max { out.append(z.0) } } else { n += 1; if n <= Songs.max { out.append(z.0) } }
        }
        return out
    }
    private static func lists(_ b: [JSON], _ l: [JSON], _ r: [JSON], _ key: (JSON) -> String) -> [JSON] {
        func by(_ a: [JSON]) -> [String: JSON] { Dictionary(a.map { (key($0), $0) }, uniquingKeysWith: { _, z in z }) }
        let B = by(b), L = by(l), R = by(r)
        var out: [JSON] = [], seen = Set<String>()
        for x in l { let k = key(x); if B[k] == nil, R[k] == nil, seen.insert(k).inserted { out.append(x) } } // new here: newest first, like a save
        for x in r {
            let k = key(x)
            guard seen.insert(k).inserted, !(B[k] != nil && L[k] == nil) else { continue } // removed here
            if let y = L[k], y != B[k] { out.append(y) } else { out.append(R[k]!) }
        }
        return out
    }
    /* the same but for who wrote it last */
    func same(_ o: SyncDoc) -> Bool { s == o.s && f == o.f && h == o.h && t == o.t && n == o.n && d == o.d && g == o.g && e == o.e }

    /* ---------- what came in, in one line: one change is named, several are summed up. songs come in every few minutes while another device plays, so they come without a word ---------- */
    static func pick(_ x: JSON) -> Pick { Pick(Dictionary((x["pick"]?.map ?? [:]).compactMap { k, v in Facet(rawValue: k).map { ($0, v.texts) } }, uniquingKeysWith: { a, _ in a })) }
    static func news(_ b: SyncDoc, _ m: SyncDoc, orig: (String) -> String?) -> String {
        let by = m.by.flatMap { m.d[$0]?["n"]?.text }, on = by.map { " on your " + $0 } ?? " on another device"
        func diff(_ x: [JSON], _ y: [JSON], _ key: (JSON) -> String) -> (add: [JSON], gone: [JSON]) {
            let X = Set(x.map(key)), Y = Set(y.map(key))
            return (y.filter { !X.contains(key($0)) }, x.filter { !Y.contains(key($0)) })
        }
        func name(_ z: JSON) -> String { m.n[id(z)]?.text ?? z["name"]?.text ?? "Station" }
        func label(_ z: JSON) -> String { let v = z["v"]?.text ?? ""; return z["f"]?.text.flatMap(Facet.init(rawValue:))?.label(v) ?? v }
        var s = diff(b.s, m.s, id)
        let f = diff(b.f, m.f, filter), h = diff(b.h, m.h, id), t = diff(b.t, m.t, tag), hid = Set(h.add.map(id))
        s.gone.removeAll { hid.contains(id($0)) } // hiding a saved station takes it out of my stations too: that's one change, not two
        let rn = Set(b.n.keys).union(m.n.keys).filter { b.n[$0] != m.n[$0] }.sorted()
        var one = s.add.map { name($0) + " added" } + s.gone.map { name($0) + " removed" }
        one += f.add.map { pick($0).label + " saved" } + f.gone.map { pick($0).label + " removed" }
        one += h.add.map { "Hidden " + name($0) } + h.gone.map { name($0) + " shown again" }
        one += t.add.map { "Hidden " + label($0) } + t.gone.map { label($0) + " shown again" }
        one += rn.map { k in (m.n[k]?.text ?? orig(k)).map { "Renamed to " + $0 } ?? "Name reset" }
        if one.count < 2 { return one.first.map { $0 + on } ?? "" }
        let nf = f.add.count + f.gone.count, nh = h.add.count + h.gone.count + t.add.count + t.gone.count
        let sum = [s.add.isEmpty ? "" : count(s.add.count) + " added", s.gone.isEmpty ? "" : count(s.gone.count) + " removed", nf == 0 ? "" : count(nf, "filter"), nh == 0 ? "" : "\(nh) hidden", rn.isEmpty ? "" : count(rn.count, "name")]
        return "Synced from your \(by ?? "other device") · " + sum.filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

/* the group's mailbox. its code makes two things: the id the server sees, and the key it never sees */
struct SyncBox {
    enum Trouble: Error { case gone, status(Int), broken }
    static let api = "https://welle-sync.carlosmarchinfo.workers.dev"
    let id: String
    private let key: SymmetricKey, api: String

    /* room: "id" holds the lists, "now" what each device plays */
    init(_ code: String, api: String = SyncBox.api, room: String = "id") {
        func hash(_ t: String) -> SHA256Digest { SHA256.hash(data: Data(t.utf8)) }
        id = hash("welle.sync." + room + ":" + code).map { String(format: "%02x", $0) }.joined()
        key = SymmetricKey(data: hash("welle.sync.key:" + code))
        self.api = api
    }
    static func random(_ n: Int) -> String { b64((0..<n).map { _ in UInt8.random(in: 0...255) }) } // swift's own generator is the system's secure one
    private static let pair = Rx(#"#pair=([A-Za-z0-9_-]{22})(?![A-Za-z0-9_-])"#)
    static func code(in t: String) -> String? { pair.groups(t)?[1] }
    static func link(_ code: String) -> String { "https://welle-radio.netlify.app/#pair=" + code }

    static func b64<D: Sequence>(_ d: D) -> String where D.Element == UInt8 { Data(d).base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "") }
    static func unb64<S: StringProtocol>(_ t: S) -> Data? {
        let s = t.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        return Data(base64Encoded: s + String(repeating: "=", count: (4 - s.count % 4) % 4))
    }

    /* z or j (deflated or plain), the nonce, a dot, then the sealed text with its tag, as webcrypto writes it */
    func seal<T: Encodable>(_ doc: T) throws -> String {
        let j = JSONEncoder()
        j.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let plain = try j.encode(doc), small = try? (plain as NSData).compressed(using: .zlib) as Data // apple's zlib is bare deflate, the web's deflate-raw
        let box = try AES.GCM.seal(small ?? plain, using: key)
        return (small == nil ? "j" : "z") + SyncBox.b64(Data(box.nonce)) + "." + SyncBox.b64(box.ciphertext + box.tag)
    }
    func open(_ t: String) throws -> SyncDoc { try read(SyncDoc.self, t) }
    func read<T: Decodable>(_ type: T.Type, _ t: String) throws -> T {
        let p = t.dropFirst().split(separator: ".")
        guard p.count == 2, let iv = SyncBox.unb64(p[0]), let c = SyncBox.unb64(p[1]), c.count >= 16 else { throw Trouble.broken }
        let b = try AES.GCM.open(AES.GCM.SealedBox(nonce: AES.GCM.Nonce(data: iv), ciphertext: c.dropLast(16), tag: c.suffix(16)), using: key)
        return try JSONDecoder().decode(type, from: t.first == "z" ? (b as NSData).decompressed(using: .zlib) as Data : b)
    }

    private struct Post: Encodable { let v: Int, d: String }
    private struct Reply: Decodable { let v: Int?, d: String?, gone: Bool? }
    private func ask(_ method: String, _ body: Post? = nil) async throws -> (Int, Reply) {
        guard let u = URL(string: api + "/v1/" + id) else { throw URLError(.badURL) }
        var r = URLRequest(url: u, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        r.httpMethod = method
        if let body { r.httpBody = try JSONEncoder().encode(body); r.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        let (d, resp) = try await URLSession.shared.data(for: r), code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        if code == 410 { throw Trouble.gone }
        guard code == 200 || code == 409 else { throw Trouble.status(code) }
        let a = try JSONDecoder().decode(Reply.self, from: d)
        if a.gone == true, method != "DELETE" { throw Trouble.gone }
        return (code, a)
    }
    /* what's there and its version, or nil when nobody has written yet */
    func get() async throws -> (v: Int, d: String)? { let a = try await ask("GET").1; if let v = a.v, v > 0, let d = a.d { return (v, d) }; return nil }
    /* the new version, or nil when someone wrote first */
    func put(_ v: Int, _ d: String) async throws -> Int? { let (c, a) = try await ask("POST", Post(v: v, d: d)); return c == 409 ? nil : a.v }
    func delete() async throws { _ = try await ask("DELETE") }
}
