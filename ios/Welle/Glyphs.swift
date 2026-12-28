import UIKit
import CoreText

/* letters and numerals drawn through the grille: inter tight semibold, as big as the cover allows, measured cell by cell */
enum Glyphs {
    static func grid(_ t: String, _ n: Int) -> Covers.Grid {
        let q = 6, w = n * q
        var px = [UInt8](repeating: 0, count: w * w)
        func line(_ size: CGFloat) -> CTLine {
            let wght = 2003265652 // the font's weight axis
            let d = UIFontDescriptor(fontAttributes: [.family: "Inter Tight", UIFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String): [wght: 600]])
            return CTLineCreateWithAttributedString(NSAttributedString(string: t, attributes: [.font: UIFont(descriptor: d, size: size), .foregroundColor: UIColor.white]))
        }
        var size = CGFloat(w) * 0.8, l = line(size)
        let adv = CTLineGetTypographicBounds(l, nil, nil, nil), ink = CTLineGetBoundsWithOptions(l, .useGlyphPathBounds)
        size *= min(1.5, CGFloat(w) * 0.84 / max(1, CGFloat(adv)), CGFloat(w) * 0.72 / max(1, ink.height))
        l = line(size)
        let width = CGFloat(CTLineGetTypographicBounds(l, nil, nil, nil)), box = CTLineGetBoundsWithOptions(l, .useGlyphPathBounds)
        px.withUnsafeMutableBytes { buf in
            guard let c = CGContext(data: buf.baseAddress, width: w, height: w, bitsPerComponent: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return }
            c.textPosition = CGPoint(x: (CGFloat(w) - width) / 2, y: CGFloat(w) / 2 - box.midY) // row 0 of the bitmap is the top, y counts from the bottom
            CTLineDraw(l, c)
        }
        return Covers.cells(px, q, n)
    }
}
