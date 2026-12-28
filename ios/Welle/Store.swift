import Foundation

/* personal state lives on the device, every key prefixed welle. like the web app */
enum Store {
    static func get<T: Decodable>(_ key: String, _ fallback: T) -> T {
        guard let d = UserDefaults.standard.data(forKey: "welle." + key),
              let v = try? JSONDecoder().decode(T.self, from: d) else { return fallback }
        return v
    }
    static func set<T: Encodable>(_ key: String, _ value: T) {
        if let d = try? JSONEncoder().encode(value) { UserDefaults.standard.set(d, forKey: "welle." + key) }
    }
}

/* the last station list, so the scale is ready the moment the app opens, even offline */
enum Cache {
    private static var url: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?.appendingPathComponent("stations.json")
    }
    static func read() -> [Station]? {
        guard let u = url, let d = try? Data(contentsOf: u) else { return nil }
        return try? JSONDecoder().decode([Station].self, from: d)
    }
    static func write(_ s: [Station]) {
        guard let u = url, let d = try? JSONEncoder().encode(s) else { return }
        try? d.write(to: u, options: .atomic)
    }
}

/* where the map was looking: centre in 0…1 world coordinates, k = world width in points */
struct ViewPoint: Codable { var x: Double; var y: Double; var k: Double }
