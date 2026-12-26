import SwiftUI

/* the station name, the line under it, save and play */
struct Readout: View {
    @Environment(Radio.self) private var radio
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let s = radio.tuned, saved = radio.isSaved(s)
        HStack(spacing: 12) {
            Led(state: ledState)
            VStack(alignment: .leading, spacing: 2) {
                Text(s?.name ?? "—")
                    .font(.inter(21, .medium)).tracking(-0.3)
                    .foregroundStyle(Tok.ink).lineLimit(1)
                    .id(s?.id ?? "none")
                    .transition(reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .bottom).combined(with: .opacity), removal: .opacity))
                Text(meta)
                    .font(.inter(13)).foregroundStyle(Tok.mute).lineLimit(1)
                    .monospacedDigit()
            }
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .clipped()
            .contentShape(Rectangle())
            .onTapGesture { radio.togglePause() }
            .contextMenu {
                if s != nil {
                    Button(saved ? "Remove from My stations" : "Add to My stations", systemImage: saved ? "minus.circle" : "plus.circle") { radio.toggleSave() }
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityHint("Tap to pause or resume")
            .accessibilityAddTraits(.updatesFrequently)

            if s != nil {
                Button { radio.toggleSave() } label: { SaveMark(on: saved) }
                    .buttonStyle(.plain)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                    .accessibilityLabel(saved ? "Saved in My stations. Tap to remove" : "Add to My stations")
            }
            Button { radio.togglePause() } label: {
                ZStack {
                    Circle().fill(Tok.ink)
                    Glyph(kind: playing ? .pause : .play).fill(Tok.bg).frame(width: 18, height: 18)
                }
                .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(playing ? "Pause" : "Play")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .animation(reduceMotion ? .easeOut(duration: 0.15) : .welle, value: s?.id)
    }

    @MainActor private var playing: Bool { radio.on && !radio.paused && radio.tuned != nil }

    @MainActor private var ledState: Led.Mode {
        guard playing else { return .idle }
        switch radio.player.state {
        case .playing: return .on
        case .loading: return .wait
        default: return .idle
        }
    }

    @MainActor private var meta: String {
        guard let s = radio.tuned else { return radio.stations.isEmpty ? radio.status : "Between stations" }
        if playing && radio.player.state == .failed { return "This stream won’t play here. Try the next one." }
        if radio.focus > 0 || radio.sliding { return s.meta }
        return [playing ? radio.player.songTitle : nil, s.meta, radio.paused ? "paused" : nil]
            .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

/* grey when idle, pulsing orange while loading, steady orange with a glow while playing */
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
            .animation(state == .wait && !reduceMotion ? .easeInOut(duration: 0.6).repeatForever(autoreverses: true) : .easeOut(duration: 0.2), value: pulse)
            .onChange(of: state, initial: true) { _, st in pulse = st == .wait }
            .accessibilityHidden(true)
    }
}

/* save is always a plus in a ring; saved, it becomes an orange disc with a white check */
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
        .frame(width: 24, height: 24)
        .scaleEffect(on ? 1 : 0.94)
        .animation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.45), value: on)
    }
}

/* the few icons, drawn on the web app's 24×24 grid */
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
