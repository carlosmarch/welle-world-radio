import SwiftUI
import UIKit
import AVFoundation
import UIKit.UIGestureRecognizerSubclass

/* the pieces every screen is built from: rows, covers, the save ring, round buttons */
extension Color {
    static func pair(_ l: UInt32, _ d: UInt32) -> Color { Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: d) : UIColor(hex: l) }) }
}
extension Tok {
    static let sunk2 = Color.pair(0xe9e7e1, 0x2c2c2c) // a sunk button pressed, and the ground under a cover on a tile
    static let press = Color.pair(0xf4f3ef, 0x222222) // a row pressed
    static let key = Color.pair(0x2a2a28, 0x3a3a38)   // the dark of the keys, in both themes
    static let onKey = Color.pair(0xffffff, 0xecebe6)
    static let rim = Color.pair(0xe4e2dc, 0x333333)   // the outline of a chip
    static let chosen = Color.pair(0xfdf1ea, 0x2a201b)
}
extension Animation {
    static func welle(_ d: Double) -> Animation { .timingCurve(0.2, 0.8, 0.2, 1, duration: d) }
    static func pop(_ d: Double) -> Animation { .timingCurve(0.2, 0.8, 0.2, 1.4, duration: d) }
}

/* tap, and long-press for the options. a scroll cancels both */
@MainActor struct TapHold: ViewModifier {
    var shrink = false
    let tap: () -> Void, hold: (() -> Void)?
    @State private var down = false
    @Environment(\.accessibilityReduceMotion) private var still
    func body(content: Content) -> some View {
        let v = content.contentShape(Rectangle())
            .scaleEffect(shrink && down && !still ? 0.97 : 1).animation(.easeOut(duration: 0.15), value: down)
            .onTapGesture(perform: tap)
            .onLongPressGesture(minimumDuration: 0.48, maximumDistance: 8, perform: { hold?() }, onPressingChanged: { down = $0 })
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { tap() }
        if let hold { v.accessibilityAction(named: "Options") { hold() } } else { v }
    }
}
extension View {
    func tapHold(shrink: Bool = false, _ tap: @escaping () -> Void, hold: (() -> Void)? = nil) -> some View { modifier(TapHold(shrink: shrink, tap: tap, hold: hold)) }
}

/* buttons answer the finger by giving a little, or by a quiet ground */
struct Give: ButtonStyle { var to: CGFloat = 0.95; func makeBody(configuration c: Configuration) -> some View { c.label.scaleEffect(c.isPressed ? to : 1) } }
struct RowPress: ButtonStyle {
    var radius: CGFloat = 12
    func makeBody(configuration c: Configuration) -> some View { c.label.contentShape(Rectangle()).background(c.isPressed ? Tok.press : .clear, in: RoundedRectangle(cornerRadius: radius)) }
}
struct Fade: ButtonStyle { func makeBody(configuration c: Configuration) -> some View { c.label.contentShape(Rectangle()).opacity(c.isPressed ? 0.6 : 1) } }
struct Sunk: ButtonStyle { var radius: CGFloat = 20; func makeBody(configuration c: Configuration) -> some View { c.label.background(c.isPressed ? Tok.sunk2 : Tok.sunk, in: RoundedRectangle(cornerRadius: radius)).contentShape(RoundedRectangle(cornerRadius: radius)) } }
/* the one orange button on a screen */
struct Go: ButtonStyle { var radius: CGFloat = 20; func makeBody(configuration c: Configuration) -> some View { c.label.foregroundStyle(.white).background(c.isPressed ? Tok.orPressed : Tok.or, in: RoundedRectangle(cornerRadius: radius)).contentShape(RoundedRectangle(cornerRadius: radius)) } }

/* save: one icon everywhere. a plus in a ring, and once saved an orange disc with a check */
@MainActor struct SaveRing: View {
    let on: Bool
    var size: CGFloat = 26, ring: CGFloat = 1.5, tint = Tok.mute
    var body: some View {
        let k = size / 24
        ZStack {
            Circle().fill(on ? Tok.or : .clear).frame(width: 20 * k, height: 20 * k)
            Circle().stroke(on ? Tok.or : tint, lineWidth: ring * k).frame(width: 20 * k, height: 20 * k)
            Path { p in
                if on { p.move(to: CGPoint(x: 7.6 * k, y: 12.4 * k)); p.addLine(to: CGPoint(x: 10.6 * k, y: 15.4 * k)); p.addLine(to: CGPoint(x: 16.4 * k, y: 9.2 * k)) }
                else { p.move(to: CGPoint(x: 12 * k, y: 7.5 * k)); p.addLine(to: CGPoint(x: 12 * k, y: 16.5 * k)); p.move(to: CGPoint(x: 7.5 * k, y: 12 * k)); p.addLine(to: CGPoint(x: 16.5 * k, y: 12 * k)) }
            }.stroke(on ? .white : tint, style: StrokeStyle(lineWidth: (ring + 0.3) * k, lineCap: .round, lineJoin: .round))
        }
        .frame(width: size, height: size).animation(.easeOut(duration: 0.2), value: on)
    }
}
/* the save button: it pops, and a small burst of orange dots flies out */
@MainActor struct SaveButton: View {
    let on: Bool, label: String, act: () -> Void
    @State private var pop = false
    @State private var burst: CGFloat = 1
    @State private var seed: [Speck] = []
    @Environment(\.accessibilityReduceMotion) private var still
    struct Speck { let x, y, s: CGFloat, ink: Bool, late: Double }
    var body: some View {
        Button(action: act) {
            SaveRing(on: on).scaleEffect(pop ? 1.2 : 1).frame(width: 44, height: 44).contentShape(Circle())
                .background { Burst(p: burst, specks: seed).allowsHitTesting(false) }
        }
        .buttonStyle(Fade())
        .accessibilityLabel(label).accessibilityAddTraits(on ? .isSelected : [])
        .onChange(of: on) { _, v in
            guard v, !still else { return }
            withAnimation(.pop(0.14)) { pop = true }
            withAnimation(.pop(0.21).delay(0.14)) { pop = false }
            seed = (0..<10).map { i in let a = Double(i) / 10 * 2 * .pi + .random(in: -0.25...0.25), d = Double.random(in: 22...34); return Speck(x: cos(a) * d, y: sin(a) * d, s: .random(in: 4...7), ink: i % 3 == 2, late: .random(in: 0...0.1)) }
            burst = 0
            withAnimation(.linear(duration: 0.7)) { burst = 1 }
        }
    }
    struct Burst: View, Animatable { // not @MainActor: swiftui reads animatableData from anywhere. its body is on the main actor by itself
        var p: CGFloat
        let specks: [Speck]
        var animatableData: CGFloat { get { p } set { p = newValue } }
        private static let curve = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.15, y: 0.7), endControlPoint: UnitPoint(x: 0.3, y: 1))
        var body: some View {
            ZStack {
                if p < 1 {
                    ForEach(specks.indices, id: \.self) { i in
                        let z = specks[i], t = max(0, min(1, (Double(p) * 0.7 - z.late) / 0.6)), e = CGFloat(Self.curve.value(at: t))
                        Circle().fill(z.ink ? Tok.ink : Tok.or).frame(width: z.s, height: z.s).scaleEffect(0.6 - 0.1 * e).offset(x: z.x * e, y: z.y * e)
                            .opacity(t <= 0 || t >= 1 ? 0 : t < 0.6 ? 1 : (1 - t) / 0.4)
                    }
                }
            }
        }
    }
}
/* the round play button. pressed, it gives and springs back; the icon just swaps */
@MainActor struct PlayButton: View {
    let playing: Bool
    var size: CGFloat = 44, icon: CGFloat = 20, label: String? = nil, pops = 0
    let act: () -> Void
    @State private var scale: CGFloat = 1
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        Button(action: act) {
            Icon(name: playing ? "pause" : "play", size: icon).foregroundStyle(Tok.bg).frame(width: size, height: size).background(Tok.ink, in: Circle()).contentShape(Circle())
        }
        .buttonStyle(Give()).scaleEffect(scale)
        .onChange(of: pops) {
            guard !still else { return }
            scale = 0.88
            withAnimation(.welle(0.17)) { scale = 1.07 }
            withAnimation(.welle(0.17).delay(0.17)) { scale = 1 }
        }
        .accessibilityLabel(label ?? (playing ? "Pause" : "Play"))
    }
}

/* ---------- covers ---------- */
/* the shape and its echoes, then the dots it holds. the face is the page's colour on the sunk surface, its outlines hairlines, so the dots do the drawing */
enum CoverInk {
    private static let paths: [CoverShape: Path] = Dictionary(uniqueKeysWithValues: CoverShape.allCases.map { ($0, path($0)) })
    private static func path(_ s: CoverShape) -> Path {
        var p = Path()
        for z in s.steps {
            switch z {
            case .move(let x, let y): p.move(to: CGPoint(x: x, y: y))
            case .line(let x, let y): p.addLine(to: CGPoint(x: x, y: y))
            case .curve(let a, let b, let c, let d, let x, let y): p.addCurve(to: CGPoint(x: x, y: y), control1: CGPoint(x: a, y: b), control2: CGPoint(x: c, y: d))
            case .close: p.closeSubpath()
            }
        }
        return p
    }
    static func draw(_ a: CoverArt, _ c: GraphicsContext, _ w: Double, ground: Color, pixel: Double) {
        for q in a.squares {
            guard let shape = paths[q.shape] else { continue }
            let box = Path(CGRect(x: q.x * w, y: q.y * w, width: q.w * w, height: q.h * w)), r = q.r * w
            let line = max(pixel, q.cap ? min(1, q.line * w) : q.line * w)
            var x = c
            x.clip(to: box)
            if q.flip { x.fill(box, with: .color(Tok.ink)) }
            func at(_ i: Int) -> GraphicsContext {
                var z = x
                z.translateBy(x: (q.cx + q.dx * Double(i)) * w, y: (q.cy + q.dy * Double(i)) * w)
                z.scaleBy(x: r, y: r)
                return z
            }
            for i in stride(from: q.echoes, through: 0, by: -1) { // filling over the stroke leaves only the outline of the whole
                let z = at(i)
                if !q.spot { z.stroke(shape, with: .color(q.flip ? Tok.mute : Tok.land), style: StrokeStyle(lineWidth: 2 * line / r, lineJoin: .round)) }
                z.fill(shape, with: .color(q.flip ? Tok.ink : i == 0 ? Tok.bg : ground))
            }
            x.clip(to: shape.applying(CGAffineTransform(a: r, b: 0, c: 0, d: r, tx: q.cx * w, ty: q.cy * w)))
            for (dots, col) in [(q.quiet, q.flip ? Tok.mute : Tok.land), (q.on, q.flip ? Tok.bg : q.spot ? Tok.or : Tok.dot)] {
                var p = Path()
                for d in dots { let r = max(0.25, d.r * w); p.addEllipse(in: CGRect(x: d.x * w - r, y: d.y * w - r, width: 2 * r, height: 2 * r)) }
                x.fill(p, with: .color(col))
            }
        }
    }
}
@MainActor struct CoverView: View {
    let of: CoverOf
    var size: CGFloat? = nil, radius: CGFloat = 12, ground = Tok.sunk, now = false, wide = false, high = false // wide: a station's place on a 16:9 cover. high: the disc sits at the top, clear of a name across the foot
    @Environment(Radio.self) private var radio
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.displayScale) private var px
    @State private var art: CoverArt?
    private struct Key: Hashable { let of: CoverOf, small: Bool, wide: Bool, v: Int, mine: [String] }
    @MainActor private static var kept: [Key: CoverArt] = [:]

    var body: some View {
        let small = (size ?? 148) < 80, key = Key(of: of, small: small, wide: wide, v: radio.worldV, mine: of == .mine ? radio.saved.map(\.id) : []) // the cover of my stations is a map of them
        Canvas { c, s in
            guard let a = art ?? Self.kept[key] else { return }
            CoverInk.draw(a, c, Double(s.width), ground: ground, pixel: 1 / max(1, Double(px)))
        }
        .aspectRatio(wide ? 16 / 9 : 1, contentMode: .fit).frame(width: size, height: size.map { wide ? $0 * 9 / 16 : $0 })
        .background(ground)
        .overlay(alignment: small ? .center : high ? .topTrailing : .bottomTrailing) { // the tuned one gets the orange disc: in the corner, or in the middle of a small one
            NowDisc(size: !small ? 40 : (size ?? 56) < 50 ? 28 : 32, small: small, live: now && radio.playing)
                .scaleEffect(now || still ? 1 : 0.7).opacity(now ? 1 : 0).animation(still ? .easeOut(duration: 0.15) : .pop(0.28), value: now).padding(small ? 0 : 10)
        }
        .clipShape(RoundedRectangle(cornerRadius: radius))
        .task(id: key) {
            if let k = Self.kept[key] { art = k; return }
            var w = radio.world
            if of == .mine { w.mine = radio.listing(.saved, "") }
            let o = of, world = w, wide = wide
            let a = await Task.detached(priority: .userInitiated) { Covers.draw(o, small: small, world, h: wide ? 0.5625 : 1) }.value
            guard !Task.isCancelled else { return }
            if Self.kept.count > 400 { Self.kept.removeAll() }
            Self.kept[key] = a; art = a
        }
        .accessibilityHidden(true)
    }
}
/* a tall piece of the grille, beside a theme: the right half of one big pattern, so a record looks out from the edge. light dots on the keys' dark in both themes */
@MainActor struct TallArt: View {
    let tag: Tag
    var body: some View {
        Canvas { c, s in
            let q = 8.5, w = Double(s.width), h = Double(s.height)
            guard w > 0, h > 0 else { return }
            let nx = Int((w / q).rounded(.up)), ny = Int((h / q).rounded(.up)) | 1, mid = (ny - 1) / 2
            let g = Covers.pattern(tag.f.rawValue, tag.v, ny, false)
            var on = Path(), quiet = Path()
            for j in 0..<ny {
                for i in 0..<nx {
                    let a: Double = 0.1 + 0.9 * min(1, abs(g(mid + i, j))), r: Double = max(0.25, q * 0.45 * a)
                    let x: Double = (Double(i) + 0.5) * q, y: Double = h / 2 + Double(j - mid) * q
                    let dot = CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)
                    if a <= 0.16 { quiet.addEllipse(in: dot) } else { on.addEllipse(in: dot) }
                }
            }
            c.fill(quiet, with: .color(Tok.mute))
            c.fill(on, with: .color(Tok.onKey))
        }
        .background(Tok.key).accessibilityHidden(true)
    }
}
/* four bars of the scale on an orange disc. they move while it plays and stand still while paused */
@MainActor struct NowDisc: View {
    let size: CGFloat, small: Bool, live: Bool
    @Environment(\.accessibilityReduceMotion) private var still
    private static let bars: [(h: CGFloat, beat: Double, late: Double)] = [(8, 0.9, 0), (18, 0.7, 0.5), (12, 1.1, 0.3), (6, 0.8, 0.7)]
    var body: some View {
        let k: CGFloat = small ? 0.8 : 1, go = live && !still
        TimelineView(.animation(paused: !go)) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            HStack(spacing: 2 * k) {
                ForEach(Self.bars.indices, id: \.self) { i in
                    let b = Self.bars[i], s: CGFloat = go ? CGFloat(0.8 - 0.35 * cos((t + b.late) / b.beat * Double.pi)) : 1 // from 0.45 to 1.15 and back
                    Capsule().fill(.white).frame(width: 2.5 * k, height: b.h * k * s)
                }
            }
            .frame(width: size, height: size)
        }
        .background { Circle().fill(Tok.or).shadow(color: .black.opacity(0.18), radius: 3, y: 1) }
    }
}
/* a record's cover, from the song service's id for it */
@MainActor struct SongCover: View {
    let id: String?
    var size: CGFloat = 44, radius: CGFloat = 8, ground = Tok.sunk
    var body: some View {
        ZStack {
            ground
            Icon(name: "genre", size: 20, line: 2).foregroundStyle(Tok.mute)
            if let id, let u = Songs.art(id, 250) { AsyncImage(url: u) { $0.resizable().scaledToFill() } placeholder: { Color.clear } }
        }
        .frame(width: size, height: size).clipShape(RoundedRectangle(cornerRadius: radius)).accessibilityHidden(true)
    }
}

/* ---------- rows: everything in a list is one ---------- */
@MainActor struct RowText: View {
    let title: String
    var sub: String? = nil, on = false, dim = false
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.inter(16, .medium)).foregroundStyle(on ? Tok.or : dim ? Tok.mute : Tok.ink)
            if let sub, !sub.isEmpty { Text(sub).font(.inter(13)).foregroundStyle(Tok.mute).padding(.top, 2) }
        }
        .lineLimit(1).truncationMode(.tail).frame(maxWidth: .infinity, alignment: .leading)
    }
}
/* a star is only for songs: an outline that fills with orange */
@MainActor struct StarMark: View {
    let on: Bool
    var tint = Tok.mute
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var pop = false
    var body: some View {
        Icon(name: on ? "starred" : "star").foregroundStyle(on ? Tok.or : tint)
            .scaleEffect(pop ? 1.2 : 1).animation(.timingCurve(0.2, 0.8, 0.2, 1.4, duration: 0.18), value: pop)
            .onChange(of: on) { _, now in
                guard now, !still else { return }
                pop = true
                Task { @MainActor in try? await Task.sleep(for: .milliseconds(150)); pop = false }
            }
    }
}
extension View {
    func rowBox() -> some View { padding(.horizontal, 12).padding(.vertical, 8).frame(maxWidth: .infinity, minHeight: 56, alignment: .leading) }
}
@MainActor struct StationRow: View {
    let s: Station
    var sub: String? = nil, mark = true, dim = false, cover = false, ground = Tok.sunk
    let go: () -> Void
    var hold: (() -> Void)? = nil
    @Environment(Radio.self) private var radio
    var body: some View {
        let saved = radio.savedIDs.contains(s.id), now = radio.tuned == s
        HStack(spacing: 12) {
            if cover { CoverView(of: .spot(s), size: 44, radius: 8, ground: ground, now: now).opacity(dim && !now ? 0.5 : 1) }
            RowText(title: s.name, sub: sub ?? radio.sub(s), on: now, dim: dim)
            if mark, saved { SaveRing(on: true, size: 20).accessibilityLabel("saved") }
        }
        .rowBox().tapHold(go, hold: hold ?? { radio.openMenu(radio.byId[s.id] ?? s) })
    }
}
@MainActor struct Sec: View { let t: String; init(_ t: String) { self.t = t }; var body: some View { Text(t).font(.inter(13)).foregroundStyle(Tok.mute).frame(maxWidth: .infinity, alignment: .leading).padding(EdgeInsets(top: 20, leading: 12, bottom: 6, trailing: 12)).accessibilityAddTraits(.isHeader) } }
@MainActor struct Hint: View { let t: String; init(_ t: String) { self.t = t }; var body: some View { Text(t).font(.inter(13)).foregroundStyle(Tok.mute).frame(maxWidth: .infinity, alignment: .leading).padding(EdgeInsets(top: 10, leading: 12, bottom: 2, trailing: 12)) } }
@MainActor struct Empty: View { let t: String; init(_ t: String) { self.t = t }; var body: some View { Text(t).font(.inter(15)).lineSpacing(4).foregroundStyle(Tok.mute).frame(maxWidth: .infinity, alignment: .leading).padding(12) } }

/* a small segmented control, sunk, the chosen part raised */
@MainActor struct Seg<T: Hashable>: View {
    let items: [(T, String)], on: T, pick: (T) -> Void
    var body: some View {
        HStack(spacing: 4) {
            ForEach(items, id: \.0) { k, l in
                Button { pick(k) } label: {
                    Text(l).font(.inter(14, .medium)).foregroundStyle(k == on ? Tok.ink : Tok.mute).lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: .infinity, minHeight: 40)
                        .background { if k == on { RoundedRectangle(cornerRadius: 12).fill(Tok.bg).shadow(color: .black.opacity(0.12), radius: 1.5, y: 1) } }.contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityAddTraits(k == on ? .isSelected : [])
            }
        }
        .padding(4).background(Tok.sunk, in: RoundedRectangle(cornerRadius: 16))
    }
}
/* chips that wrap onto as many lines as they need */
struct Flow: Layout {
    var gap: CGFloat = 8
    private func lay(_ w: CGFloat, _ v: Subviews) -> (CGSize, [CGPoint]) {
        var x: CGFloat = 0, y: CGFloat = 0, h: CGFloat = 0, at: [CGPoint] = []
        for s in v {
            let z = s.sizeThatFits(ProposedViewSize(width: w, height: nil))
            if x > 0, x + z.width > w { x = 0; y += h + gap; h = 0 }
            at.append(CGPoint(x: x, y: y)); x += z.width + gap; h = max(h, z.height)
        }
        return (CGSize(width: w, height: y + h), at)
    }
    func sizeThatFits(proposal p: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { lay(p.width ?? 320, subviews).0 }
    func placeSubviews(in b: CGRect, proposal p: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (i, o) in lay(b.width, subviews).1.enumerated() { subviews[i].place(at: CGPoint(x: b.minX + o.x, y: b.minY + o.y), anchor: .topLeading, proposal: ProposedViewSize(width: b.width, height: nil)) }
    }
}
/* the tour's and onboarding's dots: the step you're on is a short orange bar */
@MainActor struct Dots: View {
    let n: Int, on: Int
    var body: some View {
        HStack(spacing: 6) { ForEach(0..<n, id: \.self) { i in Capsule().fill(i == on ? Tok.or : Tok.land).frame(width: i == on ? 16 : 6, height: 6) } }
            .animation(.easeOut(duration: 0.2), value: on).frame(maxWidth: .infinity, alignment: .leading).accessibilityHidden(true)
    }
}

/* ---------- the scroll view under a page: where it is, moving it without a jump, and pulling a sheet down from its top ---------- */
@MainActor final class ScrollGrip {
    weak var view: UIScrollView?
    private var due: CGFloat = 0
    func top() { guard let v = view else { return }; v.setContentOffset(CGPoint(x: 0, y: -v.adjustedContentInset.top), animated: false) }
    /* something above what you tapped came or went: move by as much, in the same frame as the page gets its new height */
    func shift(_ d: CGFloat) { due += d; DispatchQueue.main.async { [weak self] in self?.settle() } }
    /* swipes between chips: where the page is, a still of it, and putting it somewhere even if what's there has yet to get its height */
    private var want: CGFloat?
    var y: CGFloat { view.map { $0.contentOffset.y + $0.adjustedContentInset.top } ?? 0 }
    var still: UIView? { view?.snapshotView(afterScreenUpdates: false) }
    func place(_ y: CGFloat) { want = y; if let v = view { v.contentOffset.y = y - v.adjustedContentInset.top } }
    func free() { want = nil }
    func settle() {
        if let w = want, let v = view { due = 0; v.contentOffset.y = min(w - v.adjustedContentInset.top, ScrollGrip.end(v)); return }
        guard due != 0, let v = view else { due = 0; return }
        let d = due; due = 0
        v.contentOffset.y = max(0, min(max(0, v.contentSize.height - v.bounds.height), v.contentOffset.y + d))
    }
    static func end(_ v: UIScrollView) -> CGFloat { let i = v.adjustedContentInset; return max(-i.top, v.contentSize.height + i.bottom - v.bounds.height) }
}
enum Swipe { case began, moved, ended, cancelled }
/* a picture of a view, where it was */
struct Still: UIViewRepresentable {
    let view: UIView
    func makeUIView(context: Context) -> UIView { view.isUserInteractionEnabled = false; return view }
    func updateUIView(_ v: UIView, context: Context) {}
}
struct ScrollSpy: UIViewRepresentable {
    var grip: ScrollGrip? = nil
    var moved: ((CGFloat) -> Void)? = nil
    var pull: ((CGFloat, CGFloat, Bool) -> Void)? = nil // how far below its top the finger is, how fast (points a millisecond), and whether it has let go
    var back: ((CGFloat, CGFloat, Bool) -> Void)? = nil // the same for a swipe to the right
    var turn: ((Swipe, CGFloat, CGFloat) -> Void)? = nil // a swipe to either side: how far from where it began, and how fast
    func makeUIView(context: Context) -> Spy { let v = Spy(); v.isUserInteractionEnabled = false; return v }
    func updateUIView(_ v: Spy, context: Context) { v.spy = self; v.look() }

    final class Spy: UIView {
        var spy: ScrollSpy?
        private weak var sv: UIScrollView?
        private var obs: [NSKeyValueObservation] = [], from: CGFloat?, side = false
        private var way: Bool?, x0: CGFloat = 0, pin: CGFloat = 0 // of a turn: sideways (true) or a scroll
        override func didMoveToWindow() { super.didMoveToWindow(); look() }
        func look() {
            if sv == nil {
                var p = superview
                while let q = p, !(q is UIScrollView) { p = q.superview }
                guard let s = p as? UIScrollView else { return }
                sv = s
                obs = [s.observe(\.contentOffset) { [weak self] s, _ in MainActor.assumeIsolated { self?.spy?.moved?(s.contentOffset.y + s.adjustedContentInset.top) } },
                       s.observe(\.contentSize) { [weak self] _, _ in MainActor.assumeIsolated { self?.spy?.grip?.settle() } }]
                s.panGestureRecognizer.addTarget(self, action: #selector(pan))
            }
            spy?.grip?.view = sv
        }
        /* decided once, as the finger sets off. then the page holds its height: only its sides move */
        private func turn(_ g: UIPanGestureRecognizer, _ s: UIScrollView, _ tell: (Swipe, CGFloat, CGFloat) -> Void) {
            let t = g.translation(in: nil), v = g.velocity(in: nil).x / 1000
            switch g.state {
            case .began: way = nil
            case .changed:
                if way == nil {
                    guard max(abs(t.x), abs(t.y)) > 8 else { return }
                    let sideways = abs(t.x) > abs(t.y) * 1.3 && !onShelf(g, s)
                    way = sideways
                    if sideways { x0 = t.x; tell(.began, t.x, v); pin = s.contentOffset.y }
                }
                if way == true { s.contentOffset.y = min(pin, ScrollGrip.end(s)); tell(.moved, t.x - x0, v) }
            default:
                if way == true {
                    tell(g.state == .ended ? .ended : .cancelled, t.x - x0, v)
                    DispatchQueue.main.async { s.setContentOffset(s.contentOffset, animated: false) } // no glide up or down from it
                }
                way = nil
            }
        }
        /* a shelf that scrolls keeps its own swipes */
        private func onShelf(_ g: UIPanGestureRecognizer, _ s: UIScrollView) -> Bool {
            var p = s.hitTest(g.location(in: s), with: nil)
            while let q = p, q !== s {
                if let h = q as? UIScrollView, h.contentSize.width > h.bounds.width + 1 { return true }
                p = q.superview
            }
            return false
        }
        @objc private func pan(_ g: UIPanGestureRecognizer) {
            if let f = spy?.turn, let s = sv { turn(g, s, f); return }
            guard let spy, spy.pull != nil || spy.back != nil, let s = sv else { return }
            let y = g.translation(in: nil).y, x = g.translation(in: nil).x, v = g.velocity(in: nil), top = -s.adjustedContentInset.top
            func tell(_ end: Bool) {
                guard let f = from else { return }
                if side { spy.back?(max(0, x - f), v.x / 1000, end) } else { s.contentOffset.y = top; spy.pull?(max(0, y - f), v.y / 1000, end) } // the page holds still while the sheet moves
            }
            switch g.state {
            case .began: from = nil
            case .changed:
                if from == nil {
                    if spy.back != nil, x > 8, x > abs(y) * 1.3 { side = true; from = x }
                    else if spy.pull != nil, s.contentOffset.y <= top, y > 0, y > abs(x) * 1.3 { side = false; from = y }
                }
                tell(false)
            default: tell(true); from = nil
            }
        }
    }
}

/* a silent clip that plays round and round while it's on screen. it's fetched whole and played from a file: AVPlayer only takes a video from a server that sends it in parts, and the site's doesn't */
struct Clip: UIViewRepresentable {
    let url: URL
    func makeUIView(context: Context) -> Screen { let v = Screen(); v.isUserInteractionEnabled = false; v.show(url); return v }
    func updateUIView(_ v: Screen, context: Context) { v.show(url) }
    static func dismantleUIView(_ v: Screen, coordinator: ()) { v.end() }
    final class Screen: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        private var player: AVQueuePlayer?, loop: AVPlayerLooper?, url: URL?, fetch: Task<Void, Never>?
        func show(_ u: URL) {
            guard u != url else { return }
            url = u
            fetch?.cancel()
            fetch = Task { @MainActor [weak self] in
                guard let file = await Screen.file(u), !Task.isCancelled else { return }
                self?.play(file)
            }
        }
        private static func file(_ u: URL) async -> URL? {
            let dir = FileManager.default.temporaryDirectory
            let f = dir.appendingPathComponent(u.lastPathComponent)
            guard let (data, res) = try? await URLSession.shared.data(from: u) else { return nil }
            guard (res as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            do { try data.write(to: f, options: .atomic) } catch { return nil }
            return f
        }
        private func play(_ u: URL) {
            let p = AVQueuePlayer()
            p.isMuted = true; p.preventsDisplaySleepDuringVideoPlayback = false
            loop = AVPlayerLooper(player: p, templateItem: AVPlayerItem(url: u))
            let l = layer as! AVPlayerLayer
            l.player = p; l.videoGravity = .resizeAspectFill
            player = p; p.play()
        }
        func end() { fetch?.cancel(); player?.pause(); loop?.disableLooping(); loop = nil; player = nil }
    }
}

/* hears that a finger came down anywhere, and takes nothing from whoever it was meant for */
struct TouchSpy: UIViewRepresentable {
    let heard: (UITouch?) -> Void
    func makeUIView(context: Context) -> Ear { let v = Ear(); v.isUserInteractionEnabled = false; v.spy.heard = heard; return v }
    func updateUIView(_ v: Ear, context: Context) { v.spy.heard = heard }
    final class Ear: UIView {
        let spy = Spy(target: nil, action: nil)
        override func didMoveToWindow() { super.didMoveToWindow(); spy.view?.removeGestureRecognizer(spy); window?.addGestureRecognizer(spy) }
    }
    final class Spy: UIGestureRecognizer {
        var heard: ((UITouch?) -> Void)?
        override init(target: Any?, action: Selector?) { super.init(target: target, action: action); cancelsTouchesInView = false; delaysTouchesEnded = false }
        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) { heard?(touches.first); state = .failed }
    }
}
