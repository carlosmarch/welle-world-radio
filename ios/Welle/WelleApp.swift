import SwiftUI

@main @MainActor
struct WelleApp: App {
    @State private var radio = Radio()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(radio)
                .tint(Tok.or)
                .preferredColorScheme(radio.preferredColorScheme)
        }
    }
}

struct ContentView: View {
    @Environment(Radio.self) private var radio
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .bottom) {
            // main layout
            VStack(spacing: 0) {
                WorldMap()
                    .overlay(alignment: .topLeading) {
                        Brand().padding(.leading, 12).padding(.top, 10)
                    }
                    .overlay(alignment: .topTrailing) {
                        FilterButton().padding(.trailing, 12).padding(.top, 10)
                    }
                Readout()
                TuningScale()
                    .frame(height: 112)
                    .padding(.bottom, 6)
                // deck sits flush below the scale
                Deck()
            }

            // sheet drops from the top
            if radio.showSheet {
                SheetView()
                    .transition(reduceMotion
                        ? .opacity
                        : .asymmetric(insertion: .move(edge: .top), removal: .move(edge: .top))
                            .combined(with: .opacity))
                    .zIndex(10)
            }
        }
        .background(Tok.bg.ignoresSafeArea())
        .animation(.spring(response: 0.35, dampingFraction: 0.82), value: radio.showSheet)
        .task { await radio.boot() }
        .onChange(of: reduceMotion, initial: true) { _, v in radio.reduceMotion = v }
    }
}

/* wordmark, and beside it on wider screens a quiet status line */
struct Brand: View {
    @Environment(Radio.self) private var radio
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("Welle").font(.inter(20, .semibold)).tracking(-0.2).foregroundStyle(Tok.ink)
            if sizeClass == .regular, !radio.status.isEmpty {
                Text(radio.status).font(.inter(13)).foregroundStyle(Tok.mute).monospacedDigit()
            }
        }
        .padding(.vertical, 6).padding(.horizontal, 12)
        .background(Tok.bg.opacity(0.88), in: RoundedRectangle(cornerRadius: 12))
        .allowsHitTesting(false)
        .accessibilityElement(children: .combine)
    }
}

/* filter button — five-bar icon, opens the sheet */
struct FilterButton: View {
    @Environment(Radio.self) private var radio

    var body: some View {
        Button { radio.showSheet = true } label: {
            ZStack(alignment: .topTrailing) {
                // five-bar tuning icon
                TunerIcon()
                    .foregroundStyle(radio.filterActive ? Tok.or : Tok.ink)
                    .frame(width: 20, height: 14)
                    .padding(8)
                    .background(Tok.bg.opacity(0.88), in: RoundedRectangle(cornerRadius: 10))

                // orange dot badge when filter is active
                if radio.filterActive {
                    Circle().fill(Tok.or)
                        .frame(width: 8, height: 8)
                        .offset(x: 2, y: -2)
                        .transition(.scale.combined(with: .opacity))
                }
            }
        }
        .buttonStyle(.plain)
        .animation(.spring(response: 0.25, dampingFraction: 0.6), value: radio.filterActive)
        .accessibilityLabel(radio.filterActive ? "Filters active. Tap to open sheet." : "Open search and filters")
    }
}

/* five vertical bars with an orange needle — the tuning / filter icon */
struct TunerIcon: View {
    var body: some View {
        Canvas { ctx, sz in
            let n = 5, w = sz.width / CGFloat(n * 2 - 1), gap = w
            let heights: [CGFloat] = [0.45, 0.65, 1.0, 0.65, 0.45]
            for i in 0..<n {
                let x = CGFloat(i) * (w + gap)
                let h = heights[i] * sz.height
                let bar = Path(CGRect(x: x, y: sz.height - h, width: w, height: h))
                ctx.fill(bar, with: .foreground)
            }
            // the orange needle: third bar = centre
            let nx = CGFloat(2) * (w + gap) + w / 2 - 1
            let needle = Path(CGRect(x: nx, y: 0, width: 2, height: sz.height))
            ctx.fill(needle, with: .color(Tok.or))
        }
    }
}
