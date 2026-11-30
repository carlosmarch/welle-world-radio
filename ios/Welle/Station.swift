import Foundation

struct Station: Codable, Identifiable, Hashable {
    let id: String
    var name: String
    let url: String
    let lat: Double
    let lon: Double
    let country: String
    let state: String
    let codec: String
    let bitrate: Int
    let tags: [String]
    var rank: Int = 0

    /* equirectangular, normalised to 0…1: x runs west to east, y north to south */
    var x: Double { (lon + 180) / 360 }
    var y: Double { (90 - lat) / 180 }

    /* Auvergne-Rhône-Alpes · France · AAC 64 kbps */
    var meta: String {
        let fmt = codec.isEmpty ? "" : codec + (bitrate > 0 ? " \(bitrate) kbps" : "")
        return [state != country ? state : "", country, fmt].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    static func == (a: Station, b: Station) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }
}

/* ---------- radio browser ---------- */
enum RadioBrowser {
    static let mirrors = ["https://de1.api.radio-browser.info", "https://fi1.api.radio-browser.info", "https://at1.api.radio-browser.info"]
    static let query = "/json/stations/search?has_geo_info=true&hidebroken=true&order=clickcount&reverse=true&limit=8000"

    private struct Raw: Decodable {
        let stationuuid: String
        let name: String?
        let url: String?
        let url_resolved: String?
        let geo_lat: Double?
        let geo_long: Double?
        let country: String?
        let state: String?
        let codec: String?
        let bitrate: Int?
        let hls: Int?
        let tags: String?
    }

    /* tries the mirrors in random order; the same cleaning as the web app: real coordinates, no hls, no duplicates */
    static func fetch() async throws -> [Station] {
        var lastError: Error = URLError(.cannotLoadFromNetwork)
        for host in mirrors.shuffled() {
            guard let u = URL(string: host + query) else { continue }
            var req = URLRequest(url: u, timeoutInterval: 10)
            req.setValue("Welle/0.1 (iOS)", forHTTPHeaderField: "User-Agent")
            do {
                let (data, resp) = try await URLSession.shared.data(for: req)
                guard (resp as? HTTPURLResponse)?.statusCode == 200 else { continue }
                let raw = try JSONDecoder().decode([Raw].self, from: data)
                let out = clean(raw)
                if !out.isEmpty { return out }
            } catch { lastError = error }
        }
        throw lastError
    }

    private static func clean(_ raw: [Raw]) -> [Station] {
        var seen = Set<String>(), out: [Station] = []
        out.reserveCapacity(raw.count)
        for s in raw {
            guard let url = (s.url_resolved?.isEmpty == false ? s.url_resolved : s.url), !url.isEmpty,
                  s.hls != 1, let lat = s.geo_lat, let lon = s.geo_long, !(lat == 0 && lon == 0),
                  abs(lat) <= 90, abs(lon) <= 180 else { continue }
            let name = (s.name ?? "").split(whereSeparator: \.isWhitespace).joined(separator: " ")
            guard !name.isEmpty else { continue }
            let key = name.lowercased() + "|" + String(format: "%.1f%.1f", lat, lon)
            guard seen.insert(key).inserted else { continue }
            let tags = (s.tags ?? "").lowercased().split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            out.append(Station(id: s.stationuuid, name: name, url: url, lat: lat, lon: lon, country: s.country ?? "",
                               state: s.state ?? "", codec: s.codec ?? "", bitrate: s.bitrate ?? 0,
                               tags: Array(tags.prefix(6)), rank: out.count))
        }
        return out
    }
}
