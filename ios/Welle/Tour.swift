import SwiftUI

/* where the tour's targets are on screen */
struct TourKey: PreferenceKey {
    static let defaultValue: [String: Anchor<CGRect>] = [:]
    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) { value.merge(nextValue()) { _, b in b } }
}
extension View { func tourAnchor(_ id: String) -> some View { anchorPreference(key: TourKey.self, value: .bounds) { [id: $0] } } }

/* shown once, the first time stations arrive; settings can play it again. a spotlight cut out of a dim veil, and a small card that says what's in it */
@MainActor struct TourView: View {
    @Environment(Radio.self) private var radio
    @Environment(\.accessibilityReduceMotion) private var still
    let at: [String: Anchor<CGRect>]
    @State private var high: CGFloat = 170
    private static let steps: [(id: String, pad: CGFloat, t: String, x: String)] = [
        ("band", 8, "Tune with the scale", "Every bar is a live station, ordered *west to east*. Drag, flick or tap a bar and the map glides along."),
        ("map", -12, "Or drag the map", "The station closest to the *centre* tunes in. Pinch to zoom; zoom out for the globe."),
        ("views", 8, "Map or Browse", "Swap the map for a page to *browse*: search, My stations and tags. Tap Rock, then Germany, to hear rock from Germany."),
        ("name", 8, "Play and save", "Play sits beside the name. *⊕* adds a station to My stations; long-press the name for more."),
        ("grip", 8, "More controls", "Slide the handle up for *previous · next*, the *list* of stations, and Lock to browse without changing what plays.")]

    var body: some View {
        GeometryReader { geo in
            if let i = radio.tour, i < Self.steps.count {
                let st = Self.steps[i], W = geo.size.width, H = geo.size.height, r = at[st.id].map { geo[$0] } ?? CGRect(x: W / 2, y: H / 2, width: 0, height: 0)
                let x0 = max(4, r.minX - st.pad), y0 = max(4, r.minY - st.pad), hole = CGRect(x: x0, y: y0, width: max(0, min(W - 4, r.maxX + st.pad) - x0), height: max(0, min(H - 4, r.maxY + st.pad) - y0))
                let cw = min(340, W - 32), left = max(16, min(W - cw - 16, r.midX - cw / 2))
                let want = H - hole.maxY >= high + 32 ? hole.maxY + 16 : hole.minY >= high + 32 ? hole.minY - high - 16 : hole.midY - high / 2 // a big target (the map): the card sits inside it
                let last = i == Self.steps.count - 1
                ZStack(alignment: .topLeading) {
                    Veil(hole: hole).fill(Color.black.opacity(0.52), style: FillStyle(eoFill: true)).contentShape(Rectangle()).onTapGesture {} // it swallows taps, so nothing tunes behind it
                    RoundedRectangle(cornerRadius: 16).stroke(Tok.or.opacity(0.9), lineWidth: 2).frame(width: hole.width + 2, height: hole.height + 2).offset(x: hole.minX - 1, y: hole.minY - 1).allowsHitTesting(false)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(st.t).font(.inter(18, .semibold)).tracking(-0.18).foregroundStyle(Tok.ink).padding(.bottom, 6).accessibilityAddTraits(.isHeader)
                        words(st.x).font(.inter(15)).lineSpacing(3.5).foregroundStyle(Tok.mute).fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 8) {
                            Dots(n: Self.steps.count, on: i)
                            if !last { Button { radio.endTour(false) } label: { Text("Skip").font(.inter(15, .medium)).foregroundStyle(Tok.mute).padding(.horizontal, 8).frame(height: 40) }.buttonStyle(Fade()) }
                            if i > 0 { Button { radio.tourStep(i - 1) } label: { Text("Back").font(.inter(15, .medium)).foregroundStyle(Tok.ink).padding(.horizontal, 16).frame(height: 40) }.buttonStyle(Sunk()) }
                            Button { if last { radio.endTour(true) } else { radio.tourStep(i + 1) } } label: { Text(last ? radio.on ? "Done" : "Start listening" : "Next").font(.inter(15, .semibold)).padding(.horizontal, 16).frame(height: 40) }.buttonStyle(Go())
                        }.padding(.top, 16).fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(EdgeInsets(top: 18, leading: 18, bottom: 14, trailing: 18)).frame(width: cw, alignment: .leading)
                    .background(Tok.bg, in: RoundedRectangle(cornerRadius: 20)).shadow(color: .black.opacity(0.3), radius: 25, y: 18)
                    .background { GeometryReader { c in Color.clear.onChange(of: c.size.height, initial: true) { _, h in high = h } } }
                    .offset(x: left, y: max(16, min(H - high - 16, want)))
                    .accessibilityElement(children: .contain).accessibilityLabel("Step \(i + 1) of \(Self.steps.count): \(st.t)").accessibilityAddTraits(.isModal)
                }
                .animation(still ? nil : .welle(0.4), value: i)
            }
        }
    }
    /* the words between stars stand out */
    private func words(_ t: String) -> Text { t.split(separator: "*", omittingEmptySubsequences: false).enumerated().reduce(Text("")) { a, p in a + (p.offset % 2 == 1 ? Text(String(p.element)).fontWeight(.medium).foregroundColor(Tok.ink) : Text(String(p.element))) } }

    struct Veil: Shape {
        var hole: CGRect
        var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, CGFloat>> {
            get { .init(.init(hole.minX, hole.minY), .init(hole.width, hole.height)) }
            set { hole = CGRect(x: newValue.first.first, y: newValue.first.second, width: newValue.second.first, height: newValue.second.second) }
        }
        func path(in r: CGRect) -> Path { var p = Path(r.insetBy(dx: -200, dy: -200)); p.addRoundedRect(in: hole, cornerSize: CGSize(width: 16, height: 16)); return p } // it reaches past its own bounds, so the edges of the screen are dimmed too
    }
}
