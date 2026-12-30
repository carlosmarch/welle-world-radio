import SwiftUI

/* the handle: slide it up a stop at a time, the player and then the list, or tap it for the next one */
@MainActor struct Grip: View {
    @Environment(Radio.self) private var radio
    @State private var from: CGFloat?
    @GestureState private var down = false
    var body: some View {
        let l = radio.deckL, top = l >= radio.stops.count - 1
        Capsule().fill(radio.locked ? Tok.or : Tok.mute).opacity(radio.locked ? 1 : 0.6).frame(width: 40, height: 5).animation(.easeOut(duration: 0.2), value: radio.locked)
            .frame(width: 120, height: 24).padding(.vertical, 10).contentShape(Rectangle()) // 44 to the finger
            .onChange(of: down) { _, d in if !d, from != nil { DispatchQueue.main.async { if from != nil { from = nil; radio.deckDrop(0) } } } } // the system took the touch away
            .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .global)
                .updating($down) { _, d, _ in d = true }
                .onChanged { g in
                    guard from != nil || abs(g.translation.height) > 4 else { return }
                    if from == nil { from = radio.deckH }
                    radio.deckDrag(from! - g.translation.height)
                }
                .onEnded { g in if from == nil { radio.tapGrip() } else { from = nil; radio.deckDrop(g.velocity.height / 1000) } })
            .tourAnchor("grip")
            .padding(.vertical, -10)
            .accessibilityElement().accessibilityAddTraits(.isButton).accessibilityLabel(l == 0 ? "Show player controls" : top ? "Hide player controls" : "Show more")
            .accessibilityAction { radio.tapGrip() }
    }
}

/* the cover, big or small, and the controls slide the deck as the handle does, a stop at a time. a tap still does what's under it: only once the finger moves does the slide take over */
@MainActor struct DeckSlide: ViewModifier {
    @Environment(Radio.self) private var radio
    @State private var from: CGFloat?
    @State private var level = 0
    @GestureState private var down = false
    func body(content: Content) -> some View {
        content.contentShape(Rectangle())
            .onChange(of: down) { _, d in if !d, from != nil { DispatchQueue.main.async { if from != nil { from = nil; radio.deckSlid(0, 0, from: level) } } } } // the system took the touch away
            .highPriorityGesture(DragGesture(minimumDistance: 10, coordinateSpace: .global)
                .updating($down) { _, d, _ in d = true }
                .onChanged { g in
                    let y = g.translation.height
                    if from == nil {
                        guard abs(y) > abs(g.translation.width) else { return }
                        from = radio.deckH; level = radio.deckL
                    }
                    if let from { radio.deckDrag(from - y) }
                }
                .onEnded { g in
                    guard from != nil else { return }
                    from = nil
                    radio.deckSlid(g.translation.height, g.velocity.height / 1000, from: level)
                })
    }
}

/* above the panel: the cover of the song, the controls, and at the last stop the stations on the scale */
@MainActor struct DeckView: View {
    @Environment(Radio.self) private var radio
    @Environment(\.accessibilityReduceMotion) private var still
    let w: CGFloat, wide: Bool, slim: Bool
    var body: some View {
        let most: CGFloat = wide ? .infinity : 960
        let lp = radio.listPart, ds = 1 - lp, art = radio.artH, pad = wide ? 24 : max(w * 0.04, 16)
        VStack(spacing: 0) {
            /* there from the moment the deck opens, at the height it will have, behind an opening that grows with the deck: the rows rise with the panel instead of finding their place on the way */
            if radio.deckL > 0 || radio.deckH > 0 {
                DeckList().frame(maxWidth: most).frame(height: radio.listH)
                    .frame(minHeight: 0, maxHeight: .infinity, alignment: .top).clipped()
                    .mask(VStack(spacing: 0) { LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 12); Color.black; LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 16) })
                    .contentShape(Rectangle()).allowsHitTesting(radio.deckL > 1).accessibilityHidden(radio.deckL < 2)
            }
            if let img = radio.art, art > 0 {
                let side = max(0, art - 24)
                Image(uiImage: img).resizable().scaledToFill().frame(width: side * ds, height: side * ds).background(Tok.sunk).clipShape(RoundedRectangle(cornerRadius: 14))
                    .tapHold(shrink: true, { radio.artMenu() }, hold: { radio.artMenu() }).padding(.top, 6)
                    .frame(maxWidth: .infinity).frame(height: art * ds, alignment: .top).clipped()
                    .offset(x: still ? 0 : -(1 - ds) * min(w * 0.38, 400)).opacity(min(1, ds * 4)).allowsHitTesting(lp <= 0.5)
                    .accessibilityLabel("\(radio.artT): find it on Spotify or Deezer, star it, or see songs heard").accessibilityHidden(lp > 0.5)
                    .modifier(DeckSlide())
                    .transition(.opacity)
            }
            Controls(slim: slim).frame(maxWidth: most).frame(height: 60).modifier(DeckSlide())
        }
        .padding(.top, 24).padding(.horizontal, pad).padding(.bottom, 22)
        .frame(maxWidth: .infinity).frame(height: max(radio.deckH, radio.deckC), alignment: .top)
        .background(Tok.bg, in: UnevenRoundedRectangle(topLeadingRadius: 20, topTrailingRadius: 20))
        .shadow(color: .black.opacity(0.06), radius: 12, y: -10)
        .accessibilityElement(children: .contain).accessibilityLabel("Player controls").accessibilityHidden(radio.deckL == 0)
    }
}

@MainActor struct Controls: View {
    @Environment(Radio.self) private var radio
    let slim: Bool
    var body: some View {
        ZStack {
            HStack(spacing: 22) {
                side("prev", "Previous station") { radio.stepTune(-1) }
                PlayButton(playing: radio.playing, size: 60, icon: 26, pops: radio.pops) { radio.playButton() }
                side("next", "Next station") { radio.stepTune(1) }
            }
            HStack {
                if !slim { lock } else { side("random", "Random station", cap: "Random") { radio.surprise() } } // one spot: there's no scale to lock in the slim bar
                Spacer()
                let open = radio.deckL > 1
                side("list", "Stations on the scale", cap: "List", ground: open ? Tok.land : Tok.sunk, capTint: open ? Tok.ink : Tok.mute) { radio.setLevel(open ? 1 : 2) }.accessibilityAddTraits(open ? .isSelected : [])
            }
        }
    }
    private func side(_ icon: String, _ label: String, cap: String? = nil, ground: Color = Tok.sunk, tint: Color = Tok.ink, capTint: Color = Tok.mute, act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Icon(name: icon, size: 22, line: 2).foregroundStyle(tint).frame(width: 48, height: 48).background(ground, in: Circle()).contentShape(Circle())
                .overlay(alignment: .bottom) { if let cap { Text(cap).font(.inter(12, .medium)).foregroundStyle(capTint).fixedSize().offset(y: 21) } }
        }
        .buttonStyle(Give()).accessibilityLabel(label)
    }
    private var lock: some View {
        let on = radio.locked, off = radio.peeking
        return side(on ? "locked" : "unlocked", off ? "Tune to \(radio.peek?.name ?? "") and unlock" : on ? "Unlock the station" : "Lock the station: browse the scale without changing what plays",
                    cap: off ? "Tune" : on ? "Locked" : "Lock", ground: on ? Tok.or : Tok.sunk, tint: on ? .white : Tok.ink, capTint: on ? Tok.or : Tok.mute) { radio.setLock(!on) }
            .overlay(alignment: .topTrailing) { // the needle is off what's playing: a small badge says it will tune
                Icon(name: "play", size: 11).foregroundStyle(Tok.bg).offset(x: 0.5).frame(width: 22, height: 22).background(Tok.ink, in: Circle()).overlay(Circle().stroke(Tok.bg, lineWidth: 2).padding(-1))
                    .offset(x: 3, y: -3).scaleEffect(off ? 1 : 0).animation(.pop(0.2), value: off).allowsHitTesting(false)
            }
            .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/* the stations on the scale, in its order. tap one and the list stays */
@MainActor struct DeckList: View {
    @Environment(Radio.self) private var radio
    var body: some View {
        ScrollViewReader { at in
            ScrollView {
                LazyVStack(spacing: 0) { ForEach(radio.rows) { s in StationRow(s: s, cover: true, go: { radio.deckPick(s) }, hold: { radio.deckHold(s) }).id(s.id) } }.padding(.top, 6).padding(.bottom, 14)
                    .background(alignment: .top) { ScrollSpy(pull: { d, v, end in radio.listPulled(d, v, end) }) }
            }
            .scrollIndicators(.hidden)
            .onAppear { if let t = radio.tuned { at.scrollTo(t.id, anchor: .center) } }
            .onChange(of: radio.tuned) { _, t in if let t { at.scrollTo(t.id) } } // only as far as it takes to bring it into view
            .onChange(of: radio.deckL > 1) { _, on in // scrolled away and closed: it opens on what's playing again
                guard on, let t = radio.tuned else { return }
                var now = Transaction(); now.disablesAnimations = true
                withTransaction(now) { at.scrollTo(t.id, anchor: .center) }
            }
            .onChange(of: radio.rows.first) { if let t = radio.tuned { at.scrollTo(t.id, anchor: .center) } }
        }
    }
}
