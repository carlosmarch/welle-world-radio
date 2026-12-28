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
    // matches web .booting → .pre → .entering sequence
    @State private var entered = false

    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 0) {
                // WorldMap fills remaining space; deck panel (DeckControls) overlays its bottom,
                // clipped so it slides out of the map — matches web .deckWrap{overflow:hidden}
                WorldMap()
                    .tourAnchor("map")
                    // web .pre .window>*{opacity:0;transform:translateY(-16px)}
                    .opacity(entered ? 1 : 0)
                    .offset(y: entered || reduceMotion ? 0 : -16)
                    .overlay(alignment: .topLeading) {
                        Brand().padding(.leading, 12).padding(.top, 10)
                    }
                    .overlay(alignment: .topTrailing) {
                        HStack(spacing: 8) {
                            MapTagsSwitcher()
                                .tourAnchor("views")
                            SettingsButton()
                        }
                        .padding(.trailing, 12).padding(.top, 10)
                    }
                    .overlay(alignment: .bottom) {
                        DeckControls()
                    }
                    .clipped()   // clips deck panel as it slides out — web overflow:hidden
                    .animation(radio.reduceMotion ? .easeOut(duration: 0.15) : .welle, value: radio.deckOpen)
                    .animation(radio.reduceMotion ? .easeOut(duration: 0.15) : .welle, value: radio.deckListOpen)

                // .device equivalent: DeckGrip at its very top (matches web .dgrip{top:0 of .device})
                // then readout + band below — all within a ZStack so grip overlays the top
                ZStack(alignment: .top) {
                    VStack(spacing: 0) {
                        // 22pt top padding matches web .device{padding-top:22px}
                        Readout()
                            .padding(.top, 22)
                            // web .entering .readout{transition-delay:.08s}
                            .opacity(entered ? 1 : 0)
                            .offset(y: entered || reduceMotion ? 0 : 16)
                            .animation(reduceMotion ? .easeOut(duration: 0.3) : .timingCurve(0.2, 0.8, 0.2, 1, duration: 0.9).delay(0.08), value: entered)
                        TuningScale()
                            .frame(height: 84)   // matches web .band{height:84px} at ≤640px
                            .tourAnchor("band")
                            .padding(.horizontal, 16) // matches web .device{padding:0 16px}
                            .padding(.top, 14)   // matches web .inner{gap:14px}
                            .padding(.bottom, radio.filterActive ? 10 : 44)
                            // web .entering .band{transition-delay:.16s}
                            .opacity(entered ? 1 : 0)
                            .offset(y: entered || reduceMotion ? 0 : 16)
                            .animation(reduceMotion ? .easeOut(duration: 0.3) : .timingCurve(0.2, 0.8, 0.2, 1, duration: 0.9).delay(0.16), value: entered)
                        // .scope: filter-active pill below the band
                        if radio.filterActive {
                            ScopeButton()
                                .padding(.bottom, 44)
                                .transition(.move(edge: .bottom).combined(with: .opacity))
                        }
                    }

                    // DeckGrip at the very top of .device — matches web .dgrip{position:absolute;top:0}
                    // 24pt tall so its centre lands 12pt into the readout, same as web
                    // web .entering .dgrip{transition:opacity .7s ease .16s} — opacity only, no Y transform
                    DeckGrip()
                        .tourAnchor("grip")
                        .opacity(entered ? 1 : 0)
                        .animation(reduceMotion ? .easeOut(duration: 0.15) : .easeOut(duration: 0.7).delay(0.16), value: entered)
                }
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

            // toast — fixed at bottom, above everything including sheet
            ToastBar()
                .padding(.bottom, 16)
                .zIndex(20)
        }
        .background(Tok.bg.ignoresSafeArea())
        .animation(.spring(response: 0.35, dampingFraction: 0.82), value: radio.showSheet)
        .task { await radio.boot() }
        .onChange(of: reduceMotion, initial: true) { _, v in radio.reduceMotion = v }
        // boot entering animation: fade/rise map and readout when stations first arrive
        // matches web .pre → .entering transition sequence
        .onChange(of: radio.stations.count) { old, new in
            guard old == 0, new > 0, !entered else { return }
            withAnimation(reduceMotion
                ? .easeOut(duration: 0.3)
                : .timingCurve(0.2, 0.8, 0.2, 1, duration: 0.9)) {
                entered = true
            }
        }
        // what's new — shown once per release to returning users (matches web maybeNews)
        .sheet(isPresented: Binding(
            get: { radio.showNews },
            set: { if !$0 { radio.dismissNews() } }
        )) {
            NavigationStack {
                WhatsNewView()
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .navigationBarTrailing) {
                            Button("Done") { radio.dismissNews() }
                                .font(.inter(15, .medium)).foregroundStyle(Tok.or)
                        }
                    }
            }
        }
        // onboarding — shown once to first-time users before the tour
        .overlay {
            if radio.showOnboarding {
                OnboardingView()
                    .environment(radio)
                    .transition(.opacity)
                    .animation(.easeOut(duration: 0.3), value: radio.showOnboarding)
                    .zIndex(25)
            }
        }
        // tour overlay — collects anchor preferences from child views
        .overlayPreferenceValue(TourAnchorKey.self) { anchors in
            if radio.showTour {
                TourView(anchors: anchors)
                    .environment(radio)
                    .transition(.opacity)
                    .animation(.easeOut(duration: 0.2), value: radio.showTour)
                    .zIndex(30)
            }
        }
    }
}

/* matches web .toast: ink pill at bottom centre, 40px tall, 4.5s auto-dismiss, optional Undo */
struct ToastBar: View {
    @Environment(Radio.self) private var radio

    var body: some View {
        if let t = radio.toast {
            HStack(spacing: 8) {
                Text(t.text)
                    .font(.inter(14, .medium))
                    .foregroundStyle(Tok.bg)
                    .lineLimit(1)
                if t.undo != nil {
                    Button("Undo") {
                        t.undo?()
                        radio.dismissToast()
                    }
                    .font(.inter(14, .semibold))
                    .foregroundStyle(Tok.or)
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .frame(height: 40)
            .background(Tok.ink, in: Capsule())
            .padding(.horizontal, 16)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .animation(.spring(response: 0.3, dampingFraction: 0.8), value: t.text)
        }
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

/* Map | Browse segmented switcher — matches web .views */
struct MapTagsSwitcher: View {
    @Environment(Radio.self) private var radio

    var body: some View {
        HStack(spacing: 2) {
            modeBtn("Map", active: !radio.showSheet) {
                radio.showSheet = false
            }
            modeBtn("Browse", active: radio.showSheet) {
                radio.showSheet = true
            }
        }
        .padding(3)
        .background(Tok.sunk.opacity(0.92), in: RoundedRectangle(cornerRadius: 14))
    }

    private func modeBtn(_ label: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.inter(14, .medium))
                .foregroundStyle(active ? Tok.ink : Tok.mute)
                .frame(height: 30)
                .padding(.horizontal, 12)
                .background {
                    if active {
                        RoundedRectangle(cornerRadius: 11)
                            .fill(Tok.bg)
                            .shadow(color: .black.opacity(0.12), radius: 1.5, x: 0, y: 1)
                    }
                }
        }
        .buttonStyle(.plain)
    }
}

/* filter button — five-bar icon with orange needle, opens the sheet */
struct FilterButton: View {
    @Environment(Radio.self) private var radio

    var body: some View {
        Button { radio.showSheet = true } label: {
            ZStack(alignment: .topTrailing) {
                TunerIcon()
                    .foregroundStyle(radio.filterActive ? Tok.or : Tok.ink)
                    .frame(width: 20, height: 20)
                    .padding(8)
                    .background(Tok.sunk.opacity(0.92), in: RoundedRectangle(cornerRadius: 14))

                if radio.filterActive {
                    // web .fbtn.on::after{top:5;right:5;width:7;height:7;background:or;box-shadow:0 0 0 2px sunk}
                    // ring (2pt sunk bg) + dot (7pt orange) → total 11pt, offset 2pt inward from dot position
                    ZStack {
                        Circle().fill(Tok.sunk).frame(width: 11, height: 11)
                        Circle().fill(Tok.or).frame(width: 7, height: 7)
                    }
                    .padding(.top, 3).padding(.trailing, 3)
                    .transition(.scale.combined(with: .opacity))
                }
            }
        }
        .buttonStyle(.plain)
        .animation(.spring(response: 0.25, dampingFraction: 0.6), value: radio.filterActive)
        .accessibilityLabel(radio.filterActive ? "Filters active. Tap to open sheet." : "Open search and filters")
        .tourAnchor("filterBtn")
    }
}

/* settings gear button — matches web .fbtn.cog, opens Settings directly */
struct SettingsButton: View {
    @Environment(Radio.self) private var radio

    var body: some View {
        Button { radio.showSheet = true; radio.openToSettings = true } label: {
            Image(systemName: "gearshape")
                .font(.system(size: 17, weight: .regular))
                .foregroundStyle(Tok.ink)
                .frame(width: 36, height: 36)
                .background(Tok.sunk.opacity(0.92), in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Settings")
    }
}

/* scope pill: shown below the tuning scale when a filter is active.
   matches web .scope{height:32px;border-radius:16px;background:--sunk} */
struct ScopeButton: View {
    @Environment(Radio.self) private var radio

    var body: some View {
        Button { radio.showSheet = true } label: {
            HStack(spacing: 6) {
                Text(radio.filterDescription)
                    .font(.inter(14, .medium))
                    .foregroundStyle(Tok.ink)
                    .lineLimit(1)
                Text("·")
                    .font(.inter(14))
                    .foregroundStyle(Tok.mute)
                Text(radio.filteredCount.formatted())
                    .font(.inter(14))
                    .foregroundStyle(Tok.mute)
                    .monospacedDigit()
                Button {
                    radio.clearFilter()
                } label: {
                    Text("×")
                        .font(.system(size: 17))
                        .foregroundStyle(Tok.mute)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)
            .frame(height: 32)
            .background(Tok.sunk, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Filter: \(radio.filterDescription). Tap to edit.")
    }
}

/* five vertical bars + orange needle — matches web filter icon SVG exactly.
   viewBox 0 0 24 24, bars: M4 15v4 M8 13v6 M12 15v4 M16 12v7 M20 15v4
   needle: M12 4v16, stroke-width:2.2, linecap:round */
struct TunerIcon: View {
    var body: some View {
        Canvas { ctx, sz in
            let sx = sz.width / 24, sy = sz.height / 24
            let sw = CGFloat(2.2) * sx
            let style = StrokeStyle(lineWidth: sw, lineCap: .round)
            // bars: (x, y1, y2) in 24×24 viewBox
            for (x, y1, y2): (CGFloat, CGFloat, CGFloat) in
                [(4,15,19),(8,13,19),(12,15,19),(16,12,19),(20,15,19)] {
                var p = Path()
                p.move(to: CGPoint(x: x*sx, y: y1*sy))
                p.addLine(to: CGPoint(x: x*sx, y: y2*sy))
                ctx.stroke(p, with: .foreground, style: style)
            }
            // orange needle
            var n = Path()
            n.move(to: CGPoint(x: 12*sx, y: 4*sy))
            n.addLine(to: CGPoint(x: 12*sx, y: 20*sy))
            ctx.stroke(n, with: .color(Tok.or), style: style)
        }
    }
}
