import SwiftUI

// MARK: – anchor propagation so TourView knows where target elements are

struct TourAnchorKey: PreferenceKey {
    typealias Value = [String: Anchor<CGRect>]
    static var defaultValue: [String: Anchor<CGRect>] = [:]
    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
        value.merge(nextValue()) { _, new in new }
    }
}

extension View {
    func tourAnchor(_ id: String) -> some View {
        anchorPreference(key: TourAnchorKey.self, value: .bounds) { [id: $0] }
    }
}

// MARK: – tour steps (matches web TOUR[])

struct TourStep {
    let anchorID: String
    let padding: CGFloat
    let title: String
    let body: String
}

let tourSteps: [TourStep] = [
    TourStep(anchorID: "band", padding: 8,
             title: "Tune with the scale",
             body: "Every bar is a live station, ordered west to east. Drag, flick or tap a bar and the map glides along."),
    TourStep(anchorID: "map", padding: -12,
             title: "Or drag the map",
             body: "The station closest to the centre tunes in. Pinch or scroll to zoom."),
    TourStep(anchorID: "views", padding: 8,
             title: "Map or Browse",
             body: "Swap the map for a page to browse: search, My stations and tags. Tap Rock, then Germany, to hear rock from Germany."),
    TourStep(anchorID: "readout", padding: 8,
             title: "Play and save",
             body: "Play sits beside the name. ⊕ adds a station to My stations; long-press the name for more."),
    TourStep(anchorID: "grip", padding: 8,
             title: "More controls",
             body: "Slide the handle up for previous · next, the list of stations, and Lock to browse without changing what plays."),
]

// MARK: – the tour overlay

struct TourView: View {
    @Environment(Radio.self) private var radio
    let anchors: [String: Anchor<CGRect>]
    @State private var step = 0

    private var current: TourStep { tourSteps[step] }
    private var isLast: Bool { step == tourSteps.count - 1 }

    var body: some View {
        GeometryReader { proxy in
            let frame = anchors[current.anchorID].map { proxy[$0] }
            ZStack {
                // dark veil with spotlight hole — matches web .tspot box-shadow veil
                if let f = frame {
                    let pad = current.padding
                    let spot = CGRect(x: f.minX - pad, y: f.minY - pad,
                                     width: f.width + pad * 2, height: f.height + pad * 2)
                    // scrim with hole
                    Rectangle()
                        .fill(.black.opacity(0.52))
                        .mask {
                            Rectangle()
                                .overlay(alignment: .topLeading) {
                                    RoundedRectangle(cornerRadius: 16)
                                        .frame(width: spot.width, height: spot.height)
                                        .position(x: spot.midX, y: spot.midY)
                                        .blendMode(.destinationOut)
                                }
                        }
                    // orange ring — matches web .tspot::after{box-shadow:0 0 0 2px var(--or)}
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Tok.or.opacity(0.9), lineWidth: 2)
                        .frame(width: spot.width, height: spot.height)
                        .position(x: spot.midX, y: spot.midY)
                    // card positioned below or above the spotlight
                    tourCard(spot: spot, proxy: proxy)
                } else {
                    // fallback if anchor not found
                    Rectangle().fill(.black.opacity(0.52))
                }
            }
            .animation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.4), value: step)
        }
        // ignoresSafeArea on the GR so proxy[$0] uses full-screen coordinates,
        // matching the global space in which anchors are stored
        .ignoresSafeArea()
        // block all interaction behind the tour except the card
        .contentShape(Rectangle())
        .onTapGesture {}  // absorb taps through the veil
    }

    @MainActor @ViewBuilder
    private func tourCard(spot: CGRect, proxy: GeometryProxy) -> some View {
        let cardWidth: CGFloat = min(340, proxy.size.width - 32)
        let cardPadding: CGFloat = 16
        let below = proxy.size.height - (spot.maxY + cardPadding)

        VStack(alignment: .leading, spacing: 0) {
            // title + description — matches web .ttitle{font-size:18px;letter-spacing:-.01em}
            Text(current.title)
                .font(.inter(18, .semibold)).tracking(-0.18).foregroundStyle(Tok.ink)
                .lineLimit(2)
            Text(current.body)
                .font(.inter(15)).foregroundStyle(Tok.mute)
                .lineLimit(4)
                .padding(.top, 6)
            // footer: dots + Skip + Back + Next — matches web .tfoot{margin-top:16px}
            HStack(spacing: 8) {
                // progress dots — matches web .tdots
                HStack(spacing: 6) {
                    ForEach(0..<tourSteps.count, id: \.self) { i in
                        Capsule()
                            .fill(i == step ? Tok.or : Tok.land)
                            .frame(width: i == step ? 16 : 6, height: 6)
                            .animation(.easeOut(duration: 0.2), value: step)
                    }
                }
                Spacer()
                // Skip (hidden on last step) — web .tbtn.sk{font:500 15px;padding:0 8px;background:none}
                if !isLast {
                    Button("Skip") { endTour() }
                        .font(.inter(15, .medium)).foregroundStyle(Tok.mute)
                        .padding(.horizontal, 8)
                        .buttonStyle(.plain)
                }
                // Back (hidden on first step) — web .tbtn{font:500 15px;height:40px;padding:0 16px}
                if step > 0 {
                    Button("Back") { withAnimation { step -= 1 } }
                        .font(.inter(15, .medium)).foregroundStyle(Tok.ink)
                        .padding(.horizontal, 16).frame(height: 40)
                        .background(Tok.sunk, in: Capsule())
                        .buttonStyle(.plain)
                }
                // Next / Done — web .tbtn.go{font:600 15px;height:40px;padding:0 16px}
                Button(isLast ? (radio.on ? "Done" : "Start listening") : "Next") {
                    if isLast { endTour() } else { withAnimation { step += 1 } }
                }
                .font(.inter(15, .semibold)).foregroundStyle(.white)
                .padding(.horizontal, 16).frame(height: 40)
                .background(Tok.or, in: Capsule())
                .buttonStyle(.plain)
            }
            .padding(.top, 16)
        }
        .padding(18)
        .frame(width: cardWidth, alignment: .leading)
        .background(Tok.bg, in: RoundedRectangle(cornerRadius: 20))
        .shadow(color: .black.opacity(0.3), radius: 25, x: 0, y: 18)
        .position(x: proxy.size.width / 2,
                  y: max(16 + 90, min(proxy.size.height - 16 - 90,
                         below > 180 ? spot.maxY + cardPadding + 90 : spot.minY - cardPadding - 90)))
    }

    @MainActor private func endTour() {
        radio.dismissTour()
    }
}
