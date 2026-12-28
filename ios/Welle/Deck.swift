import SwiftUI

/* DeckGrip: always sits at the map/readout boundary, matching .dgrip top:0 of .device.
   Tap or drag to open / close the controls panel. 3 levels: closed → controls → list */
struct DeckGrip: View {
    @Environment(Radio.self) private var radio
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let isLocked = radio.locked
        HStack {
            Capsule()
                .fill(isLocked ? Tok.or : Tok.mute.opacity(0.6))
                .frame(width: 40, height: 5)
                .animation(.easeOut(duration: 0.2), value: isLocked)
        }
        .frame(maxWidth: .infinity, minHeight: 24)   // 24pt matches web .dgrip height:24px
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 8)
                .onEnded { v in
                    let dy = v.translation.height
                    if dy < -20 {
                        // swipe up: closed → controls → list
                        if radio.deckOpen && !radio.deckListOpen { radio.deckListOpen = true }
                        else { radio.deckOpen = true }
                    } else if dy > 20 {
                        // swipe down: list → controls → closed
                        if radio.deckListOpen { radio.deckListOpen = false }
                        else { radio.deckOpen = false }
                    }
                }
        )
        .onTapGesture {
            if radio.deckListOpen { radio.deckListOpen = false }
            else { radio.deckOpen.toggle() }
        }
        .accessibilityLabel(radio.deckListOpen ? "Close station list" : (radio.deckOpen ? "Close controls" : "Open controls"))
        .accessibilityAddTraits(.isButton)
    }
}

/* DeckControls: always-present panel matching web's deckWrap{position:absolute;bottom:100%}.
   The grip is always visible at the top; player controls slide in below when deck opens.
   Overlaid at WorldMap's bottom with .clipped() so controls slide out of the map area. */
struct DeckControls: View {
    @Environment(Radio.self) private var radio
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // Panel only — grip is a separate DeckGrip view in ContentView at .device top
        if radio.deckOpen {
            controlsSection
                .frame(maxWidth: .infinity)
                .transition(reduceMotion
                    ? .opacity
                    : .asymmetric(
                        insertion: .move(edge: .bottom).combined(with: .opacity),
                        removal:   .move(edge: .bottom).combined(with: .opacity)))
                .background { panelBg(isLocked: radio.locked) }
        }
    }

    // MARK: – controls: Random ·· Prev · Play · Next ·· Lock

    @MainActor @ViewBuilder private var controlsSection: some View {
        // .dlist: station list — shown when deckListOpen, above controls — matches web .dlist
        if radio.deckListOpen {
            deckList
                .transition(.move(edge: .bottom).combined(with: .opacity))
        }
        // .dart: big song cover above controls — matches web .dart{height:max(120,min(264,vh*0.4-96))}
        // shown only when art is loaded and list is not open; on iPhone 15 Pro (852pt): ~244pt
        if !radio.deckListOpen, let url = radio.player.songArtURL {
            GeometryReader { geo in
                let h = max(120, min(264, geo.size.height * 0.4 - 96))
                AsyncImage(url: url) { phase in
                    if let img = phase.image {
                        img.resizable().scaledToFill()
                    } else {
                        Color.clear
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: h)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .padding(.horizontal, 16)
                .padding(.top, 6)
            }
            .frame(height: 260)
            .transition(.scale(scale: 0.95).combined(with: .opacity))
        }
        ZStack(alignment: .top) {
            // centred: Prev · Play · Next — 60pt tall, top-aligned
            HStack(spacing: 22) {
                CtrlBtn(systemName: "backward.end.fill", label: "Previous") { radio.step(-1) }
                mainPlay
                CtrlBtn(systemName: "forward.end.fill", label: "Next") { radio.step(1) }
            }
            // floating: Lock left, List right — matches web map mode .pbtn.lock{left:0} .pbtn.list{right:0}
            // (Random is in Browse; in iOS, Browse covers the deck so deck = map mode only)
            HStack {
                lockBtn
                Spacer()
                listBtn
            }
            .padding(.top, 6)
            .padding(.horizontal, 16)
        }
        .padding(.top, 24)   // matches web .deck padding:24px top
        .padding(.bottom, 8) // 24+74+8=106pt total = web --dh:106px
    }

    // MARK: – deck station list (.dlist)

    @MainActor private var deckList: some View {
        let stations = radio.list.filter { !radio.hiddenIDs.contains($0.id) }
        return ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(stations) { s in
                        DeckListRow(s: s)
                            .id(s.id)
                    }
                }
                .padding(.vertical, 6)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 240)
            .onAppear {
                // scroll current station into view
                if let id = radio.displayStation?.id {
                    proxy.scrollTo(id, anchor: .center)
                }
            }
            .onChange(of: radio.displayStation?.id) { _, id in
                if let id { withAnimation { proxy.scrollTo(id, anchor: .center) } }
            }
        }
    }

    // MARK: – main play (60 × 60, ink fill)

    @MainActor private var mainPlay: some View {
        Button { radio.togglePause() } label: {
            ZStack {
                Circle().fill(Tok.ink)
                Glyph(kind: radio.on && !radio.paused ? .pause : .play)
                    .fill(Tok.bg)
                    .frame(width: 22, height: 22)
            }
            .frame(width: 60, height: 60)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(radio.on && !radio.paused ? "Pause" : "Play")
    }

    // MARK: – random

    @MainActor private var randBtn: some View {
        Button { radio.randomStation() } label: {
            VStack(spacing: 5) {
                ZStack {
                    Circle().fill(Tok.sunk)
                    Image(systemName: "shuffle")
                        .font(.system(size: 17))
                        .foregroundStyle(Tok.ink)
                }
                .frame(width: 48, height: 48)
                Text("Random")
                    .font(.inter(12, .medium))
                    .foregroundStyle(Tok.mute)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Random station")
    }

    // MARK: – list toggle (.pbtn.list): open/close station list — matches web listBtn

    @MainActor private var listBtn: some View {
        let isOpen = radio.deckListOpen
        return Button { radio.deckListOpen.toggle() } label: {
            VStack(spacing: 5) {
                ZStack {
                    Circle().fill(isOpen ? Tok.land : Tok.sunk)
                    Image(systemName: "list.bullet")
                        .font(.system(size: 15))
                        .foregroundStyle(isOpen ? Tok.ink : Tok.ink)
                }
                .frame(width: 48, height: 48)
                Text("List")
                    .font(.inter(12, .medium))
                    .foregroundStyle(isOpen ? Tok.ink : Tok.mute)
            }
        }
        .buttonStyle(.plain)
        .padding(.trailing, 6)
        .animation(.easeOut(duration: 0.2), value: isOpen)
        .accessibilityLabel(isOpen ? "Close station list" : "Stations on the scale")
    }

    // MARK: – lock / tune

    @MainActor private var lockBtn: some View {
        let isLocked = radio.locked
        let onDiff = isLocked && radio.tuned != radio.lockedStation

        return Button {
            if onDiff { radio.tuneLocked() }
            else { radio.toggleLock() }
        } label: {
            VStack(spacing: 5) {
                ZStack {
                    Circle().fill(isLocked ? Tok.or : Tok.sunk)
                    Image(systemName: isLocked ? "lock.fill" : "lock.open")
                        .font(.system(size: 17))
                        .foregroundStyle(isLocked ? .white : Tok.ink)
                }
                .frame(width: 48, height: 48)
                .overlay(alignment: .topTrailing) {
                    if onDiff {
                        ZStack {
                            Circle().fill(Tok.ink).frame(width: 18, height: 18)
                            Glyph(kind: .play).fill(Tok.bg).frame(width: 9, height: 9)
                        }
                        .shadow(color: Tok.bg, radius: 2)
                        .offset(x: 3, y: -3)
                        .transition(.scale.combined(with: .opacity))
                    }
                }
                Text(onDiff ? "Tune" : (isLocked ? "Locked" : "Lock"))
                    .font(.inter(12, .medium))
                    .foregroundStyle(isLocked ? Tok.or : Tok.mute)
            }
        }
        .buttonStyle(.plain)
        .animation(.easeOut(duration: 0.2), value: isLocked)
        .animation(.easeOut(duration: 0.2), value: onDiff)
        .accessibilityLabel(onDiff ? "Tune to current station" : (isLocked ? "Unlock" : "Lock the station"))
    }

    // MARK: – panel background (rounded top corners, shadow, orange lock accent)

    private func panelBg(isLocked: Bool) -> some View {
        UnevenRoundedRectangle(
            topLeadingRadius: 20, bottomLeadingRadius: 0,
            bottomTrailingRadius: 0, topTrailingRadius: 20
        )
        .fill(Tok.bg)
        .shadow(color: .black.opacity(0.06), radius: 12, x: 0, y: -10)
        .overlay(alignment: .top) {
            if isLocked {
                UnevenRoundedRectangle(
                    topLeadingRadius: 20, bottomLeadingRadius: 0,
                    bottomTrailingRadius: 0, topTrailingRadius: 20
                )
                .fill(Tok.or)
                .frame(height: 2)
                .transition(.opacity)
            }
        }
    }
}

// MARK: – deck list row (matches web dlRow / .row.now)

private struct DeckListRow: View {
    @Environment(Radio.self) private var radio
    let s: Station

    var body: some View {
        let isCurrent = radio.displayStation?.id == s.id
        Button { radio.tuneToStation(s) } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(radio.displayName(for: s))
                        .font(.inter(16, .medium))
                        .foregroundStyle(isCurrent ? Tok.or : Tok.ink)
                        .lineLimit(1)
                    Text(s.rowMeta)
                        .font(.inter(13))
                        .foregroundStyle(Tok.mute)
                        .lineLimit(1)
                }
                Spacer()
                if isCurrent {
                    Led(state: radio.player.state == .playing ? .on : .wait)
                }
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(isCurrent ? Tok.or.opacity(0.08) : Color.clear)
    }
}

// MARK: – Prev / Next button

private struct CtrlBtn: View {
    let systemName: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().fill(Tok.sunk)
                Image(systemName: systemName)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(Tok.ink)
            }
            .frame(width: 48, height: 48)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

