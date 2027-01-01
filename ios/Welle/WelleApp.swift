import SwiftUI

@MainActor @main struct WelleApp: App {
    @State private var radio = Radio()
    var body: some Scene { WindowGroup { RootView().environment(radio).tint(Tok.or).preferredColorScheme(radio.theme.scheme) } }
}

/* the window (map or browse, and settings over it) and under it the player, always the same one */
@MainActor struct RootView: View {
    @Environment(Radio.self) private var radio
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.scenePhase) private var phase

    var body: some View {
        @Bindable var r = radio
        GeometryReader { geo in
            let safe = geo.safeAreaInsets, h = geo.size.height + safe.top + safe.bottom
            VStack(spacing: 0) {
                WindowView()
                DeviceView(w: geo.size.width, safe: safe.bottom, screen: h).zIndex(1)
            }
            .frame(width: geo.size.width, height: geo.size.height + safe.bottom)
            .onAppear { radio.screenH = h; radio.bottomSafe = safe.bottom }
            .onChange(of: h) { _, v in radio.screenH = v; radio.artRoom() }
        }
        .ignoresSafeArea(.keyboard)
        .background(Tok.bg.ignoresSafeArea())
        .overlay { if radio.offline { Offline() } }
        .overlay { MenuView() }
        .overlay { NewsView() }
        .overlay { AnnView() }
        .background { TouchSpy { radio.finger = $0; radio.touchedAt = Date(); radio.sync.pickup.touched() } }
        .overlayPreferenceValue(TourKey.self) { at in if radio.tour != nil { TourView(at: at).transition(.opacity) } }
        .overlay { if radio.onb != nil { Onboarding().transition(.opacity) } }
        .sheet(item: $r.sharing) { ShareSheet(item: $0).presentationDetents([.medium, .large]).ignoresSafeArea() }
        .onChange(of: still, initial: true) { _, v in radio.still = v }
        .onChange(of: phase) { _, p in if p != .active { radio.listenFlush() }; radio.sync.active(p == .active); if p == .background { radio.sync.leave() } }
        .dynamicTypeSize(...DynamicTypeSize.xLarge) // the layout is drawn to the point, like the web app's
        .task { await radio.boot() }
    }
}

@MainActor struct WindowView: View {
    @Environment(Radio.self) private var radio
    var body: some View {
        let live = radio.stage == .live, finding = radio.mode == .tags && radio.browse.searching
        let slip: CGFloat = finding ? radio.browse.lift : 0, shown: Double = 1 + Double(slip) / 50 // the header, as the search box takes its place
        GeometryReader { geo in
            ZStack(alignment: .top) {
                WorldMap().modifier(Arriving()).tourAnchor("map").opacity(live || radio.home ? 1 : 0).offset(y: live || radio.home || radio.still ? 0 : -16)
                    .animation(radio.home ? .timingCurve(0.3, 0.2, 0.3, 1, duration: 1.2) : .welle(0.9), value: live || radio.home)
                    .accessibilityHidden(radio.mode == .tags)
                Tok.or.opacity(0.3).frame(width: 2).opacity(radio.sliding && radio.mode == .map ? 1 : 0).animation(.easeOut(duration: radio.sliding ? 0.15 : 0.35), value: radio.sliding).allowsHitTesting(false)
                if radio.mode == .tags { Tok.bg; BrowseView(w: geo.size.width).padding(.top, 56).animation(radio.browse.glide) { $0.offset(y: radio.browse.lift) }.modifier(Rise(on: live, from: -16, late: 0)) }
                Header(w: geo.size.width).animation(radio.browse.glide) { $0.offset(y: slip).opacity(shown) } // while searching, the box takes its place, and the two move as one
                    .allowsHitTesting(!finding).accessibilityHidden(finding).modifier(Rise(on: live, from: -16, late: 0))
                SettingsSheet(size: geo.size)
            }
            .onAppear { radio.roofH = geo.size.height - 54 }
            .onChange(of: geo.size.height) { _, h in radio.roofH = h - 54; if radio.deckL > 1 { radio.artRoom() } }
        }
        .clipped()
    }
}

@MainActor struct Header: View {
    @Environment(Radio.self) private var radio
    let w: CGFloat
    @State private var turns = 0.0
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text("Welle").font(.inter(20, .semibold)).tracking(-0.2).foregroundStyle(Tok.ink)
                if w > 460, !radio.all.isEmpty { Text("\(radio.stations.count.formatted()) stations").font(.inter(13)).foregroundStyle(Tok.mute) }
            }
            .padding(.horizontal, 12).padding(.vertical, 6).background(Tok.bg.opacity(0.88), in: RoundedRectangle(cornerRadius: 12)).allowsHitTesting(false)
            Spacer(minLength: 0)
            HStack(spacing: 2) { view(.map, "Map"); view(.tags, "Browse") }
                .padding(3).background(Tok.sunk.opacity(0.92), in: RoundedRectangle(cornerRadius: 14)).tourAnchor("views").accessibilityElement(children: .contain).accessibilityLabel("View")
            Button {
                if !radio.still { withAnimation(.timingCurve(0.3, 1.4, 0.5, 1, duration: 0.6)) { turns += 120 } }
                radio.openSettings()
            } label: {
                Icon(name: "cog", size: 20, line: 2).rotationEffect(.degrees(turns)).foregroundStyle(Tok.ink).frame(width: 36, height: 36).background(Tok.sunk.opacity(0.92), in: RoundedRectangle(cornerRadius: 14)).padding(4).contentShape(Rectangle())
            }.buttonStyle(Fade()).padding(-4).accessibilityLabel("Settings")
        }
        .padding(.horizontal, 12).padding(.top, 10)
    }
    private func view(_ m: Mode, _ t: String) -> some View {
        let on = radio.mode == m
        return Button { if !on { radio.tones.click(); radio.setMode(m) } } label: {
            Text(t).font(.inter(14, .medium)).foregroundStyle(on ? Tok.ink : Tok.mute).padding(.horizontal, 12).frame(height: 30)
                .background { if on { RoundedRectangle(cornerRadius: 11).fill(Tok.bg).shadow(color: .black.opacity(0.12), radius: 1.5, y: 1) } }.padding(.vertical, 7).contentShape(Rectangle()).padding(.vertical, -7)
        }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    }
}

/* no list on the phone and no network: say so, and offer the way forward */
@MainActor struct Offline: View {
    @Environment(Radio.self) private var radio
    var body: some View {
        VStack(spacing: 16) {
            Text("Couldn’t reach Radio Browser. Check your connection.").font(.inter(15)).foregroundStyle(Tok.mute).multilineTextAlignment(.center)
            Button { radio.tones.click(); Task { await radio.boot() } } label: { Text("Try again").font(.inter(15, .medium)).foregroundStyle(Tok.ink).padding(.horizontal, 20).frame(height: 44) }.buttonStyle(Sunk(radius: 22))
        }.padding(24).offset(y: 110)
    }
}
