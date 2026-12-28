import Foundation
import CoreGraphics

/* the coastline, rasterised once into a 2048×1024 bitmap; the map samples it to decide which grille dots are land */
struct LandMask: Sendable {
    static let w = 2048, h = 1024
    let bits: [UInt8]

    func isLand(x: Double, y: Double) -> Bool {
        let mx = Int(x * Double(Self.w)), my = Int(y * Double(Self.h))
        guard mx >= 0, mx < Self.w, my >= 0, my < Self.h else { return false }
        return bits[my * Self.w + mx] > 127
    }

    /* natural earth ne_110m_land ships inside the app, so the grille draws offline and on first launch */
    static func load() -> LandMask? {
        guard let u = Bundle.main.url(forResource: "ne_110m_land", withExtension: "geojson"),
              let d = try? Data(contentsOf: u),
              let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
              let feats = j["features"] as? [[String: Any]] else { return nil }
        var bits = [UInt8](repeating: 0, count: w * h)
        let ok = bits.withUnsafeMutableBytes { buf -> Bool in
            guard let ctx = CGContext(data: buf.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            // flip so that row 0 of the bitmap is the north edge
            ctx.translateBy(x: 0, y: CGFloat(h))
            ctx.scaleBy(x: 1, y: -1)
            ctx.setFillColor(gray: 1, alpha: 1)
            for f in feats {
                guard let g = f["geometry"] as? [String: Any], let type = g["type"] as? String else { continue }
                var polys: [[[[Double]]]] = []
                if type == "Polygon", let c = g["coordinates"] as? [[[Double]]] { polys = [c] }
                else if type == "MultiPolygon", let c = g["coordinates"] as? [[[[Double]]]] { polys = c }
                for poly in polys {
                    let path = CGMutablePath()
                    for ring in poly {
                        for (i, p) in ring.enumerated() where p.count >= 2 {
                            let pt = CGPoint(x: (p[0] + 180) / 360 * Double(w), y: (90 - p[1]) / 180 * Double(h))
                            if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
                        }
                        path.closeSubpath()
                    }
                    ctx.addPath(path)
                    ctx.fillPath(using: .evenOdd)
                }
            }
            return true
        }
        return ok ? LandMask(bits: bits) : nil
    }
}
