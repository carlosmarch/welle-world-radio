import SwiftUI

/* the bottom panel: what's playing, save and play, the scale, and the handle of the deck above it. in browse, and under settings on a phone, it's one slim bar: the scale stays with the map */
@MainActor struct DeviceView: View {
    @Environment(Radio.self) private var radio
    let w: CGFloat, safe: CGFloat, screen: CGFloat

    var body: some View {
        let phone = w <= 640, boot = radio.stage == .booting || radio.stage == .out, slim = !boot && (radio.mode == .tags || (!radio.settings.isEmpty && w < 900)), live = radio.stage == .live, wide = slim && w >= 900 // on a wide screen browse's bar runs edge to edge
        let foot: CGFloat = (phone ? 44 : 16) + safe, bottom = slim ? phone ? max(28, 8 + safe) : 16 + safe : phone && !boot && radio.scope != nil ? foot - 34 : foot // the pill sits in the foot: it already keeps the scale clear of the home gesture
        VStack(spacing: 14) {
            Playing(slim: slim, phone: phone).modifier(Rise(on: live, from: 16, late: 0.08))
            if !slim {
                TuningScale(height: phone ? 84 : 96, seeking: boot)
                    .tourAnchor("band")
                    .offset(y: boot ? foot + 22 - screen / 2 : 0) // starting: the scale alone, its needle in the middle of the screen
                    .opacity(radio.stage == .out ? 0 : 1)
                    .modifier(Rise(on: live || boot, from: 16, late: 0.16))
                if let sc = radio.scope { ScopePill(label: sc.label, n: sc.list.count).padding(.top, -6).modifier(Rise(on: live, from: 16, late: 0)) }
            }
        }
        .frame(maxWidth: wide ? .infinity : 960)
        .padding(.top, slim ? 20 : 22).padding(.horizontal, wide ? 24 : max(w * 0.04, 16)).padding(.bottom, bottom)
        .frame(maxWidth: .infinity)
        .background(Tok.bg)
        .background(alignment: .top) { DeckView(w: w, wide: wide, slim: slim).offset(y: -radio.deckH).opacity(live && radio.deckH > 0 ? 1 : 0) }
        .overlay(alignment: .top) { Grip().offset(y: -radio.deckH).opacity(live ? 1 : 0).animation(.easeOut(duration: 0.7).delay(0.16), value: live) }
        .overlay(alignment: .top) { ToastView().offset(y: -(radio.deckL > 0 ? radio.deckH : 0) - 52) }
    }
}
/* the start: things settle in from a little above or below */
@MainActor struct Rise: ViewModifier {
    let on: Bool, from: CGFloat, late: Double
    @Environment(\.accessibilityReduceMotion) private var still
    func body(content: Content) -> some View {
        content.offset(y: on || still ? 0 : from).animation(on ? .welle(0.9).delay(late) : nil, value: on)
            .opacity(on ? 1 : 0).animation(on ? .easeOut(duration: 0.7).delay(late) : nil, value: on)
    }
}
/* while the scale is held the name sinks out of its way and save and play shrink into their centres; let go and they come back one after the other */
@MainActor struct Held: ViewModifier {
    let on: Bool, late: Double, small: Bool
    @Environment(\.accessibilityReduceMotion) private var still
    func body(content: Content) -> some View {
        content.scaleEffect(on && small && !still ? 0.5 : 1).offset(y: on && !small && !still ? 12 : 0)
            .animation(on ? .easeOut(duration: 0.15) : (small ? Animation.pop(0.45) : Animation.welle(0.45)).delay(still ? 0 : late), value: on)
            .opacity(on ? 0 : 1)
            .animation(on ? .easeOut(duration: 0.15) : .easeOut(duration: 0.25).delay(still ? 0 : late), value: on)
    }
}

@MainActor struct Playing: View {
    @Environment(Radio.self) private var radio
    let slim: Bool, phone: Bool
    var body: some View {
        let held = radio.scaleHeld, sp = radio.smallArt, dp = radio.openPart, s = radio.tuned
        HStack(spacing: 0) {
            if let art = radio.art { // the song's cover, small while the big one isn't showing
                Image(uiImage: art).resizable().scaledToFill().frame(width: 44 * sp, height: 44 * sp).clipShape(RoundedRectangle(cornerRadius: 10))
                    .opacity(sp).padding(.trailing, 12 * sp)
                    .tapHold({ radio.artMenu() }, hold: { radio.artMenu() })
                    .accessibilityLabel("\(radio.artT): find it on Spotify or Deezer, or see songs heard").accessibilityHidden(sp <= 0.5).allowsHitTesting(sp > 0.5)
                    .modifier(Held(on: held, late: 0.05, small: false))
            }
            Name(slim: slim, phone: phone).modifier(Held(on: held, late: 0.05, small: false))
            SaveButton(on: radio.isSaved(s), label: radio.isSaved(s) ? "Remove from My stations" : "Add to My stations") { radio.powerUp(); radio.toggleSave() }
                .opacity(s == nil ? 0 : 1).disabled(s == nil).padding(.leading, 12)
                .modifier(Held(on: held, late: 0.12, small: true))
            PlayButton(playing: radio.playing, pops: radio.pops) { radio.playButton() } // it shrinks away as the deck comes up, and save slides into its place
                .scaleEffect(1 - dp, anchor: UnitPoint(x: 0.5 + 0.5 * dp, y: 0.5)).frame(width: 44 * (1 - dp), alignment: .trailing).padding(.leading, 12 * (1 - dp))
                .allowsHitTesting(dp < 1).accessibilityHidden(dp >= 1)
                .modifier(Held(on: held, late: 0.19, small: true))
        }
        .frame(minHeight: 48)
        .tourAnchor("name")
    }
}

/* the station's name and what's on. a tap pauses (in browse it leads back to the map), a long press opens its menu, a swipe moves the deck */
@MainActor struct Name: View {
    @Environment(Radio.self) private var radio
    let slim: Bool, phone: Bool
    var body: some View {
        let name = radio.tuned?.name ?? (radio.stations.isEmpty ? "Welle" : "—"), l = radio.line, size: CGFloat = slim ? 17 : phone ? 21 : 26
        VStack(alignment: .leading, spacing: slim ? 1 : 3) {
            HStack(spacing: 10) {
                Led()
                Letters(text: name, id: radio.tuned?.id ?? "", size: size, tracking: size * (slim ? -0.01 : -0.015))
            }
            (Text(l.lead) + Text(l.strong).fontWeight(.medium).foregroundColor(Tok.ink) + Text(l.rest)).font(.inter(slim ? 13 : 14)).foregroundStyle(Tok.mute)
                .lineLimit(1).truncationMode(.tail).frame(height: slim ? 18 : 20)
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .contentShape(Rectangle())
        .tapHold({ if radio.mode == .tags { if radio.settings.isEmpty { radio.tones.click() } else { radio.closeSettings() }; radio.setMode(.map) } else { radio.togglePause() } }, hold: { radio.openMenu() })
        .simultaneousGesture(DragGesture(minimumDistance: 20).onEnded { g in
            let y = g.translation.height
            if abs(y) > 36, abs(y) > abs(g.translation.width) { radio.setLevel(radio.deckL + (y < 0 ? 1 : -1)) }
        })
        .accessibilityHint(radio.mode == .tags ? "Shows it on the map" : "Pauses or resumes")
    }
}

/* grey when idle, blinking while loading, steady orange with thin rings spreading from it while playing */
@MainActor struct Led: View {
    @Environment(Radio.self) private var radio
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var out = false
    @State private var dim = false
    var body: some View {
        let st = radio.on && !radio.paused && radio.live != nil ? radio.player.state : .idle, lit = st == .playing, wait = st == .loading
        Circle().fill(lit || wait ? Tok.or : Tok.land).frame(width: 9, height: 9)
            .shadow(color: lit ? Tok.or : .clear, radius: 4)
            .opacity(wait && dim ? 0.25 : 1)
            .background { if lit, !still { ForEach(0..<2, id: \.self) { i in LedRing(late: Double(i) * 1.2) } } }
            .onChange(of: wait, initial: true) { _, w in
                guard !still else { return }
                if w { withAnimation(.easeInOut(duration: 0.5).repeatForever(autoreverses: true)) { dim = true } } else { withAnimation(.linear(duration: 0.1)) { dim = false } }
            }
            .animation(.easeOut(duration: 0.2), value: lit).accessibilityHidden(true)
    }
    @MainActor struct LedRing: View {
        let late: Double
        @State private var go = false
        var body: some View {
            Circle().stroke(Tok.or, lineWidth: 1).frame(width: 9, height: 9).scaleEffect(go ? 2.6 : 1).opacity(go ? 0 : 0.7).opacity(late > 0 && !go ? 0 : 1)
                .onAppear { withAnimation(.timingCurve(0.2, 0.6, 0.3, 1, duration: 2.4).repeatForever(autoreverses: false).delay(late)) { go = true } }
        }
    }
}

/* a new station: its name's letters rise from below and fade in, one after another. it stays one line of text, so it's set and cut off as usual */
@MainActor struct Letters: View {
    let text: String, id: String, size: CGFloat, tracking: CGFloat
    @State private var t0 = Date.distantPast
    @State private var moving = false
    @Environment(\.accessibilityReduceMotion) private var still
    private static let curve = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.2, y: 0.8), endControlPoint: UnitPoint(x: 0.2, y: 1))
    var body: some View {
        TimelineView(.animation(paused: !moving)) { tl in
            Text(moving ? line(tl.date.timeIntervalSince(t0)) : AttributedString(text)).font(.inter(size, .medium)).tracking(tracking).foregroundStyle(Tok.ink)
                .lineLimit(1).truncationMode(.tail).frame(height: size * 1.25)
        }
        .accessibilityLabel(text)
        .task(id: id + text) {
            guard !still, !text.isEmpty else { return }
            t0 = Date(); moving = true
            try? await Task.sleep(for: .milliseconds(560 + Int(step * 1000) * text.count))
            if !Task.isCancelled { moving = false }
        }
    }
    private var step: Double { min(0.028, 0.26 / Double(max(1, text.count))) }
    private func line(_ t: Double) -> AttributedString {
        var out = AttributedString()
        for (i, c) in text.enumerated() {
            var a = AttributedString(String(c))
            let p = Self.curve.value(at: max(0, min(1, (t - Double(i) * step) / 0.5)))
            if p < 1 { a.baselineOffset = -size * 0.6 * (1 - p); a.foregroundColor = Tok.ink.opacity(p) }
            out += a
        }
        return out
    }
}

/* what's tuned, under the scale; a tap clears it */
@MainActor struct ScopePill: View {
    @Environment(Radio.self) private var radio
    let label: String, n: Int
    var body: some View {
        Button { radio.clearScope() } label: {
            HStack(spacing: 8) {
                HStack(spacing: 4) { Text(label).lineLimit(1).truncationMode(.tail); Text("· " + n.formatted()).monospacedDigit().fixedSize() }.font(.inter(14, .medium)).foregroundStyle(Tok.ink)
                Text("×").font(.inter(17)).foregroundStyle(Tok.mute)
            }
            .padding(.leading, 14).padding(.trailing, 12).frame(height: 32)
        }
        .buttonStyle(Sunk(radius: 16)).padding(.vertical, 6).contentShape(Rectangle()).padding(.vertical, -6) // 44 to the finger
        .accessibilityLabel("\(label), \(count(n)): clear, back to all stations")
    }
}
