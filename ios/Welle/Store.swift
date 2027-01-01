import Foundation

/* personal state lives on the device, every key prefixed welle. like the web app */
enum Store {
    static var hook: ((String) -> Void)? // sync hears of every change
    static func get<T: Decodable>(_ key: String, _ fallback: T) -> T {
        guard let d = UserDefaults.standard.data(forKey: "welle." + key),
              let v = try? JSONDecoder().decode(T.self, from: d) else { return fallback }
        return v
    }
    static func set<T: Encodable>(_ key: String, _ value: T) {
        if let d = try? JSONEncoder().encode(value) { UserDefaults.standard.set(d, forKey: "welle." + key) }
        hook?(key)
    }
}

/* the station list, so the scale is ready the moment the app opens, even offline. v3: with their websites */
struct Kept: Codable, Sendable {
    let t: Date, all: Bool, list: [Station] // all: with the stations that have no coordinates
    var age: TimeInterval { Date().timeIntervalSince(t) }

    private static func file(_ v: Int) -> URL? { FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?.appendingPathComponent("stations-v\(v).json") }
    private static var url: URL? { file(3) }
    static func read() -> Kept? {
        guard let u = url, let d = try? Data(contentsOf: u), let k = try? JSONDecoder().decode(Kept.self, from: d), !k.list.isEmpty else { return nil }
        return k
    }
    static func write(_ list: [Station], all: Bool) {
        guard let u = url, let d = try? JSONEncoder().encode(Kept(t: Date(), all: all, list: list)) else { return }
        if let old = file(2) { try? FileManager.default.removeItem(at: old) }
        try? d.write(to: u, options: .atomic)
    }
}

/* where the map was looking: centre in 0…1 world coordinates, k = world width in points */
struct ViewPoint: Codable { var x: Double; var y: Double; var k: Double }

/* a station you heard, kept with what it takes to play it again, and when */
struct Heard: Codable { let s: Station, t: Date }

/* a song you've heard: artist, title, station and its name, when, and its cover and deezer's number for its genre, if known */
struct Song: Codable, Hashable {
    var a: String, b: String, s: String, n: String, t: Date, c: String?, g: Int? = nil
    var f: Int? = nil // 1 when starred
    var line: String { a + " – " + b }
    var ms: Double { (t.timeIntervalSince1970 * 1000).rounded() } // as sync writes it
    var key: String { "\(s)|\(ms)" }
}
