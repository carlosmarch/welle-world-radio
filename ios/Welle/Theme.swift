import SwiftUI
import UIKit

/* the same tokens as the web app's :root, light and dark. orange is the only colour */
enum Tok {
    static let bg = dyn(0xffffff, 0x161616)
    static let ink = dyn(0x1d1d1b, 0xecebe6)
    static let mute = dyn(0x7c7a74, 0x8d8b85)
    static let land = dyn(0xcfcdc7, 0x3d3d3b)
    static let dot = dyn(0x262624, 0xd8d6d0)
    static let sunk = dyn(0xf2f1ed, 0x242424)
    static let line = dyn(0xcfccc4, 0x2e2e2c)
    static let or = Color(UIColor(hex: 0xef5a1f))
    static let orPressed = Color(UIColor(hex: 0xe0501a))

    private static func dyn(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }
}

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(red: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255,
                  blue: CGFloat(hex & 0xff) / 255, alpha: alpha)
    }
}

/* inter tight is bundled; if it ever fails to register, swiftui falls back to the system face */
extension Font {
    static func inter(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .custom("Inter Tight", size: size).weight(weight)
    }
}

/* fast out, soft settle: the web app's cubic-bezier(.2,.8,.2,1) */
extension Animation {
    static let welle = Animation.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.3)
}
