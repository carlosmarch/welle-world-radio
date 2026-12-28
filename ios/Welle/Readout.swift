import SwiftUI

/* station name, the meta line, save and play */
struct Readout: View {
    @Environment(Radio.self) private var radio
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var burstSignal = 0
    @State private var wasSaved = false
    @State private var showRename = false
    @State private var renameText = ""

    var body: some View {
        let s = radio.displayStation
        let saved = radio.isSaved(s)
        let artURL = radio.deckOpen ? nil : radio.player.songArtURL   // fades away when deck opens (--sp logic)
        HStack(spacing: 12) {
            // .sart: small song cover beside the name, 44×44, border-radius 10 — matches web .sart
            if let url = artURL {
                AsyncImage(url: url) { phase in
                    if let img = phase.image {
                        img.resizable().scaledToFill()
                    } else {
                        RoundedRectangle(cornerRadius: 10).fill(Tok.sunk)
                    }
                }
                .frame(width: 44, height: 44)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .transition(.scale(scale: 0.8, anchor: .leading).combined(with: .opacity))
                .onTapGesture { radio.deckOpen = true }
            }
            VStack(alignment: .leading, spacing: 3) {
                // .top: led + name on same row (matches web .top{display:flex;gap:10px})
                HStack(spacing: 10) {
                    Led(state: ledState)
                    StationNameView(name: s.map { radio.displayName(for: $0) } ?? "—")
                        .font(.inter(21, .medium)).tracking(-0.3)
                        .foregroundStyle(Tok.ink).lineLimit(1)
                        .frame(height: 24)   // matches web #name{line-height:1.15×21≈24px}
                }
                Text(meta)
                    .font(.inter(14)).foregroundStyle(Tok.mute).lineLimit(1)
                    .monospacedDigit()
                    .frame(height: 20)   // matches web #meta{line-height:20px}
                    .id(meta)
                    .transition(.opacity)
            }
            .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
            .clipped()
            .contentShape(Rectangle())
            .onTapGesture { radio.togglePause() }
            // swipe up opens the deck
            .gesture(
                DragGesture(minimumDistance: 12)
                    .onEnded { v in if v.translation.height < -20 { radio.deckOpen = true } }
            )
            .contextMenu {
                if let s {
                    let sv = radio.isSaved(s)
                    Button(sv ? "Remove from My stations" : "Add to My stations",
                           systemImage: sv ? "minus.circle" : "plus.circle") { radio.toggleSave() }
                    Button("Rename", systemImage: "pencil") {
                        renameText = radio.displayName(for: s)
                        showRename = true
                    }
                    Button("Hide station", systemImage: "eye.slash", role: .destructive) { radio.hide(s) }
                }
            }
            .alert("Rename station", isPresented: $showRename) {
                TextField("Name", text: $renameText).autocorrectionDisabled()
                Button("Save") {
                    if let s = radio.displayStation { radio.rename(s, to: renameText) }
                }
                Button("Cancel", role: .cancel) {}
            }
            .accessibilityElement(children: .combine)
            .accessibilityHint("Tap to pause or resume. Swipe up to open controls.")
            .accessibilityAddTraits(.updatesFrequently)

            if s != nil {
                // ⊕ save button with burst
                ZStack {
                    Button { radio.toggleSave() } label: { SaveMark(on: saved) }
                        .buttonStyle(.plain)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                        .accessibilityLabel(saved ? "Saved in My stations. Tap to remove" : "Add to My stations")

                    SaveBurst(signal: burstSignal)
                        .allowsHitTesting(false)
                }
                .onChange(of: saved) { old, new in
                    if !old && new { burstSignal += 1 }
                    wasSaved = new
                }
            }

            // quick-play shrinks away as the deck opens (matches web --dp scale)
            if !radio.deckOpen {
                Button { radio.togglePause() } label: {
                    ZStack {
                        Circle().fill(Tok.ink)
                        Glyph(kind: playing ? .pause : .play).fill(Tok.bg).frame(width: 20, height: 20)
                    }
                    .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(playing ? "Pause" : "Play")
                .transition(.scale(scale: 0, anchor: .trailing).combined(with: .opacity))
            }
        }
        .padding(.horizontal, 16)
        .tourAnchor("readout")
        // web .inner.held .rrow>button{opacity:0} — all buttons fade while dragging the scale
        .opacity(radio.focus > 0.05 ? 0 : 1)
        .animation(.easeOut(duration: 0.15), value: radio.focus > 0.05)
        .animation(reduceMotion ? .easeOut(duration: 0.15) : .welle, value: s?.id)
        .animation(.easeOut(duration: 0.2), value: meta)
        .animation(reduceMotion ? .easeOut(duration: 0.15) : .welle, value: radio.deckOpen)
    }

    @MainActor private var playing: Bool { radio.on && !radio.paused && radio.displayStation != nil }

    @MainActor private var ledState: Led.Mode {
        guard playing else { return .idle }
        switch radio.player.state {
        case .playing: return .on
        case .loading: return .wait
        default: return .idle
        }
    }

    @MainActor private var meta: String {
        // when locked + browsing: show needle position
        if let caption = radio.needleCaption { return caption }
        guard let s = radio.displayStation else {
            return radio.stations.isEmpty ? radio.status : "Between stations"
        }
        if playing && radio.player.state == .failed { return "This stream won't play here. Try the next one." }
        if radio.focus > 0 || radio.sliding { return s.meta }
        return [playing ? radio.player.songTitle : nil, s.meta, radio.paused ? "paused" : nil]
            .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

// MARK: - save burst: orange dots fly out radially when saving

struct SaveBurst: View {
    let signal: Int

    var body: some View {
        ZStack {
            ForEach(0..<8, id: \.self) { i in
                BurstDot(angle: Double(i) / 8 * 2 * .pi - .pi / 2)
                    .id("\(signal)-\(i)")
            }
        }
    }
}

private struct BurstDot: View {
    let angle: Double
    @State private var active = false

    var body: some View {
        Circle()
            .fill(Tok.or)
            .frame(width: 4, height: 4)
            .offset(x: active ? 24 * cos(angle) : 0, y: active ? 24 * sin(angle) : 0)
            .opacity(active ? 0 : 1)
            .scaleEffect(active ? 0.4 : 1)
            .onAppear {
                withAnimation(.easeOut(duration: 0.42)) { active = true }
            }
    }
}

// MARK: - LED

struct Led: View {
    enum Mode { case idle, wait, on }
    let state: Mode
    @State private var pulse = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Circle()
            .fill(state == .idle ? Tok.land : Tok.or)
            .frame(width: 9, height: 9)
            .shadow(color: state == .on ? Tok.or : .clear, radius: 4)
            .opacity(state == .wait && pulse ? 0.35 : 1)
            .animation(state == .wait && !reduceMotion
                ? .easeInOut(duration: 0.6).repeatForever(autoreverses: true)
                : .easeOut(duration: 0.2), value: pulse)
            .onChange(of: state, initial: true) { _, st in pulse = st == .wait }
            .accessibilityHidden(true)
    }
}

// MARK: - save mark (⊕ / filled check)

struct SaveMark: View {
    let on: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Circle().fill(on ? Tok.or : .clear)
            Circle().stroke(on ? Tok.or : Tok.ink, lineWidth: 1.6)
            Glyph(kind: on ? .check : .plus)
                .stroke(on ? Color.white : Tok.ink, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
        }
        .frame(width: 26, height: 26)
        .scaleEffect(on ? 1 : 0.94)
        .animation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.45), value: on)
    }
}

// MARK: - rising name (matches web riseName: each grapheme rises from +6px with a cascade delay)

struct StationNameView: View {
    let name: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var chars: [(ch: String, idx: Int)]? = nil
    @State private var showing = false
    @State private var animTask: Task<Void, Never>?

    var body: some View {
        Text(name)
            .opacity(chars == nil ? 1 : 0)
            .overlay(alignment: .leading) {
                if let chars = chars {
                    let n = chars.count
                    let step = min(0.028, 0.260 / Double(max(1, n)))
                    HStack(spacing: 0) {
                        ForEach(chars, id: \.idx) { item in
                            Text(item.ch)
                                .fixedSize()
                                .offset(y: showing ? 0 : 6)
                                .opacity(showing ? 1 : 0)
                                .animation(
                                    .timingCurve(0.2, 0.8, 0.2, 1, duration: 0.5)
                                        .delay(Double(item.idx) * step),
                                    value: showing)
                        }
                    }
                }
            }
            .clipped()
            .onChange(of: name, initial: false) { _, newName in
                guard !reduceMotion, newName != "—", !newName.isEmpty else {
                    animTask?.cancel(); animTask = nil; chars = nil; return
                }
                animTask?.cancel()
                let graphemes = newName.map { String($0) }.enumerated().map { (i, c) in (ch: c, idx: i) }
                let n = graphemes.count
                let step = min(0.028, 0.260 / Double(max(1, n)))
                chars = graphemes
                showing = false
                animTask = Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 16_000_000)  // 1 frame at 60fps
                    guard !Task.isCancelled else { return }
                    showing = true
                    let total = 0.5 + Double(n) * step + 0.05
                    try? await Task.sleep(nanoseconds: UInt64(total * 1_000_000_000))
                    guard !Task.isCancelled else { return }
                    chars = nil
                }
            }
    }
}

// MARK: - icons

struct Glyph: Shape {
    enum Kind { case play, pause, plus, check }
    let kind: Kind

    func path(in r: CGRect) -> Path {
        let s = min(r.width, r.height) / 24
        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: r.minX + x * s, y: r.minY + y * s) }
        var path = Path()
        switch kind {
        case .play:
            path.move(to: p(7, 4)); path.addLine(to: p(20, 12)); path.addLine(to: p(7, 20)); path.closeSubpath()
        case .pause:
            path.addRoundedRect(in: CGRect(origin: p(5, 4), size: CGSize(width: 5 * s, height: 16 * s)), cornerSize: CGSize(width: s, height: s))
            path.addRoundedRect(in: CGRect(origin: p(14, 4), size: CGSize(width: 5 * s, height: 16 * s)), cornerSize: CGSize(width: s, height: s))
        case .plus:
            path.move(to: p(12, 7.5)); path.addLine(to: p(12, 16.5))
            path.move(to: p(7.5, 12)); path.addLine(to: p(16.5, 12))
        case .check:
            path.move(to: p(7.5, 12.5)); path.addLine(to: p(10.5, 15.5)); path.addLine(to: p(16.5, 9))
        }
        return path
    }
}
