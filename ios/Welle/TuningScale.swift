import SwiftUI

/* the instrument: one bar per station, west to east, under a single orange needle.
   when locked, a padlock sits above the needle. a scope pill appears when a filter is active */
struct TuningScale: View {
    @Environment(Radio.self) private var radio
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lastX: CGFloat?
    @State private var moved = false

    var body: some View {
        VStack(spacing: 0) {
            // scope pill — shown when a filter is active
            if radio.filterActive {
                scopePill
                    .padding(.bottom, 4)
                    .transition(.scale(scale: 0.9).combined(with: .opacity))
            }

            GeometryReader { geo in
                let w = geo.size.width, base = w < 500 ? 11.0 : 14.0
                let list = radio.list, pos = radio.pos, focus = radio.focus, tuned = radio.tuned
                let n = Double(max(1, radio.stations.count)), savedIDs = Set(radio.saved.map(\.id))
                let loading = radio.stations.isEmpty
                let isLocked = radio.locked
                TimelineView(.animation(paused: !loading || reduceMotion)) { tl in
                    Canvas { ctx, sz in
                        let cx = sz.width / 2, floor = sz.height - 8
                        let room = floor - 34
                        let maxH = room * (0.55 + 0.45 * focus)
                        if loading {
                            seek(ctx, sz, cx: cx, floor: floor, base: base, t: tl.date.timeIntervalSinceReferenceDate)
                            return
                        }
                        if list.isEmpty {
                            ctx.draw(Text("No stations in view. Zoom out on the map.").font(.inter(14)).foregroundStyle(Tok.mute),
                                     at: CGPoint(x: cx, y: floor - room / 2))
                            return
                        }
                        let S = base * (1 + 1.6 * focus), bw = 2 + focus
                        let first = max(0, Int((pos - cx / S).rounded(.down)) - 1)
                        let last = min(list.count - 1, Int((pos + cx / S).rounded(.up)) + 1)
                        var ticks = Path()
                        for i in (first - 1)...max(first - 1, last) {
                            ticks.addRect(CGRect(x: (cx + (Double(i) + 0.5 - pos) * S).rounded(), y: floor - 6, width: 1, height: 6))
                        }
                        ctx.fill(ticks, with: .color(Tok.mute.opacity(0.35)))
                        if first <= last {
                            for i in first...last {
                                let s = list[i], x = cx + (Double(i) - pos) * S - bw / 2
                                let t = pow(1 - Double(s.rank) / n, 1.6), hh = maxH * (0.32 + 0.68 * t), me = s == tuned
                                ctx.fill(Path(CGRect(x: x.rounded(), y: floor - hh, width: bw, height: hh)),
                                         with: .color(me ? Tok.or : Tok.ink.opacity(0.4 + t * 0.55)))
                                if savedIDs.contains(s.id) {
                                    ctx.fill(Path(ellipseIn: CGRect(x: x + bw / 2 - 2.5, y: floor - hh - 8.5, width: 5, height: 5)), with: .color(Tok.or))
                                }
                            }
                        }
                        let ntop = floor - maxH - 12
                        // the needle
                        ctx.fill(Path(CGRect(x: cx.rounded() - 1.5, y: ntop, width: 3, height: sz.height - ntop)), with: .color(Tok.or))
                        // lock indicator above needle
                        if isLocked {
                            let lockSz: CGFloat = 11
                            let lockRect = CGRect(x: cx - lockSz / 2, y: ntop - lockSz - 6, width: lockSz, height: lockSz)
                            // padlock body
                            var body = Path()
                            let br: CGFloat = 2
                            body.addRoundedRect(in: lockRect.insetBy(dx: 0, dy: lockSz * 0.25),
                                               cornerSize: CGSize(width: br, height: br))
                            ctx.fill(body, with: .color(Tok.or))
                            // padlock shackle
                            var shackle = Path()
                            let sw = lockSz * 0.55, sh = lockSz * 0.38
                            let sx = cx - sw / 2, sy = lockRect.minY + lockSz * 0.25 - sh
                            shackle.move(to: CGPoint(x: sx, y: sy + sh))
                            shackle.addLine(to: CGPoint(x: sx, y: sy + br))
                            shackle.addArc(center: CGPoint(x: cx, y: sy + br), radius: sw / 2, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
                            shackle.addLine(to: CGPoint(x: sx + sw, y: sy + sh))
                            ctx.stroke(shackle, with: .color(Tok.or), lineWidth: 2)
                        }
                        // name riding on the needle while held
                        if focus > 0.05, let t = tuned, list.contains(t) {
                            var c = ctx
                            c.opacity = focus
                            let name = radio.displayName(for: t)
                            let label = c.resolve(Text(name).font(.inter(14, .medium)).foregroundStyle(Tok.ink))
                            let tw = min(label.measure(in: CGSize(width: sz.width * 0.6, height: 30)).width, sz.width * 0.6)
                            c.draw(label, at: CGPoint(x: max(tw / 2 + 8, min(sz.width - tw / 2 - 8, cx)), y: ntop - 4), anchor: .bottom)
                        }
                    }
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { v in
                            if lastX == nil { lastX = v.startLocation.x; moved = false; radio.scaleBegin() }
                            if abs(v.translation.width) > 4 { moved = true }
                            if moved, let lx = lastX { radio.scaleDrag(by: v.location.x - lx, base: base) }
                            if moved { lastX = v.location.x }
                        }
                        .onEnded { v in
                            lastX = nil
                            if moved { radio.scaleEnd(velocity: v.velocity.width, base: base) }
                            else { radio.scaleEnd(velocity: 0, base: base); radio.scaleTap(offset: v.location.x - w / 2, base: base) }
                        }
                )
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: radio.filterActive)
        .accessibilityElement()
        .accessibilityLabel("Tuning scale")
        .accessibilityValue(radio.tuned.map { radio.displayName(for: $0) } ?? "No station")
        .accessibilityAdjustableAction { d in
            switch d {
            case .increment: radio.step(1)
            case .decrement: radio.step(-1)
            @unknown default: break
            }
        }
    }

    // scope pill: "Genre · Country · N ×" with clear button
    @MainActor private var scopePill: some View {
        HStack(spacing: 6) {
            Text(radio.filterDescription)
                .font(.inter(13, .medium))
                .foregroundStyle(Tok.or)
            Text("· \(radio.filteredCount)")
                .font(.inter(13))
                .foregroundStyle(Tok.mute)
                .monospacedDigit()
            Button {
                radio.clearFilter()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Tok.mute)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Clear filter")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Tok.sunk, in: Capsule())
    }

    /* before any station arrives: an empty scale, the needle drifting as if searching for a signal */
    private func seek(_ ctx: GraphicsContext, _ sz: CGSize, cx: Double, floor: Double, base: Double, t: Double) {
        let x = reduceMotion ? cx : cx + sin(t * 0.9) * sin(t * 0.37 + 1) * sz.width * 0.22
        var ticks = Path()
        var tx = cx.truncatingRemainder(dividingBy: base) - base
        while tx < sz.width + base { ticks.addRect(CGRect(x: tx.rounded(), y: floor - 6, width: 1, height: 6)); tx += base }
        ctx.fill(ticks, with: .color(Tok.mute.opacity(0.35)))
        ctx.fill(Path(CGRect(x: x.rounded() - 1, y: floor - 24, width: 2, height: 28)), with: .color(Tok.or))
    }
}
