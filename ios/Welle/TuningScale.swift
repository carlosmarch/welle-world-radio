import SwiftUI

/* the instrument: one bar per station, west to east, under a single orange needle. it grows under the finger, and the station's name rides on the needle.
   before any station arrives it's empty, the needle drifting across as if searching for a signal */
@MainActor struct TuningScale: View {
    @Environment(Radio.self) private var radio
    @Environment(\.accessibilityReduceMotion) private var still
    let height: CGFloat
    var seeking = false
    @State private var drag: (x: CGFloat, last: CGFloat, t: Date, moved: Bool)?

    @GestureState private var down = false // it falls back by itself, even when the system takes the touch away

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, gap = Radio.gap(w)
            TimelineView(.animation(paused: !seeking || still)) { tl in
                let list = radio.list, pos = radio.pos, focus = radio.focus, tuned = radio.tuned, peek = radio.peek, locked = radio.locked, ids = radio.savedIDs, all = Double(max(1, radio.stations.count)), lift = Double(radio.deckH)
                Canvas { ctx, size in
                    let W = Double(size.width), H = Double(size.height)
                    if seeking { seek(ctx, W, W / 2, H - 8, gap, tl.date.timeIntervalSinceReferenceDate) }
                    else if list.isEmpty { ctx.draw(Text(radio.mode == .tags ? "No stations" : "No stations in view. Zoom out on the map.").font(.inter(14)).foregroundStyle(Tok.mute), at: CGPoint(x: W / 2, y: H - 8 - Double(height) / 2)) }
                    else { bars(ctx, W, H, gap, list, pos, focus, tuned, peek, locked, ids, all, lift) }
                }
            }
            .frame(width: w, height: height * 2) // room above for the bars to rise into
            .mask(LinearGradient(stops: seeking ? [.init(color: .clear, location: 0.12), .init(color: .black, location: 0.4), .init(color: .black, location: 0.6), .init(color: .clear, location: 0.88)]
                                               : [.init(color: .clear, location: 0), .init(color: .black, location: 0.1), .init(color: .black, location: 0.9), .init(color: .clear, location: 1)], startPoint: .leading, endPoint: .trailing))
            .offset(y: -height).allowsHitTesting(false)
            .frame(width: w, height: height, alignment: .top)
            .contentShape(Rectangle())
            .gesture(touch(w, gap))
        }
        .frame(height: height)
        .onChange(of: down) { _, d in if !d, drag != nil { DispatchQueue.main.async { if drag != nil { drag = nil; radio.scaleEnd(tapped: nil, idle: 1000, gap: 11) } } } }
        .accessibilityElement()
        .accessibilityLabel("Tuning scale: stations in view, ordered west to east")
        .accessibilityValue(radio.anchor.map { $0.name + ($0 != radio.tuned ? " (not tuned)" : "") } ?? "No station")
        .accessibilityAdjustableAction { radio.bandStep($0 == .increment ? 1 : -1) }
    }

    private func touch(_ w: CGFloat, _ gap: Double) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .updating($down) { _, d, _ in d = true }
            .onChanged { g in
                guard var d = drag else { drag = (g.startLocation.x, g.startLocation.x, g.time, false); radio.scaleBegin(); return }
                if abs(g.location.x - d.x) > 3 { d.moved = true }
                if d.moved { radio.scaleDrag(g.location.x - d.last, max(1, g.time.timeIntervalSince(d.t) * 1000), gap: gap); d.last = g.location.x }
                d.t = g.time; drag = d
            }
            .onEnded { g in
                guard let d = drag else { return }
                drag = nil
                radio.scaleEnd(tapped: d.moved ? nil : g.location.x - w / 2, idle: g.time.timeIntervalSince(d.t) * 1000, gap: gap)
            }
    }
    private func bars(_ ctx: GraphicsContext, _ W: Double, _ H: Double, _ gap: Double, _ list: [Station], _ pos: Double, _ focus: Double, _ tuned: Station?, _ peek: Station?, _ locked: Bool, _ ids: Set<String>, _ all: Double, _ lift: Double) {
        let cx = W / 2, base = H - 8, bh = Double(height), S: Double = gap * (1 + 1.6 * focus), bw: Double = 2 + focus
        var maxH: Double = (bh - 22) * (0.5 + 0.5 * focus) * (1 + 0.8 * focus)
        if focus > 0 { let room: Double = base - 16 - 44.5 - (bh - 84) + lift; maxH = max((bh - 22) * 0.5, min(maxH, room)) } // held, it grows up but its name stays clear of the deck's handle
        let half = cx / S, first = max(0, Int((pos - half).rounded(.down)) - 1), last = min(list.count - 1, Int((pos + half).rounded(.up)) + 1)
        guard first <= last else { return }
        var ticks = Path(), dots = Path()
        for i in (first - 1)...last { let x: Double = cx + (Double(i) + 0.5 - pos) * S; ticks.addRect(CGRect(x: x.rounded(), y: base - 6, width: 1, height: 6)) }
        ctx.fill(ticks, with: .color(Tok.mute.opacity(0.35)))
        for i in first...last {
            let s = list[i], x: Double = (cx + (Double(i) - pos) * S - bw / 2).rounded(), t: Double = pow(max(0, 1 - Double(s.rank) / all), 1.6), h: Double = maxH * (0.32 + 0.68 * t)
            let me = s == tuned, a: Double = me || (locked && s == peek) ? 1 : 0.4 + t * 0.55
            ctx.fill(Path(CGRect(x: x, y: base - h, width: bw, height: h)), with: .color((me ? Tok.or : Tok.ink).opacity(a)))
            if ids.contains(s.id) { dots.addEllipse(in: CGRect(x: x + bw / 2 - 2.5, y: base - h - 8.5, width: 5, height: 5)) }
        }
        ctx.fill(dots, with: .color(Tok.or))
        let top: Double = base - maxH - 16
        ctx.fill(Path(CGRect(x: cx - 1.5, y: top, width: 3, height: H - top)), with: .color(Tok.or))
        if locked, focus < 0.95 { // a small padlock tops the needle
            let y = top - 12, c = Tok.or.opacity(1 - focus)
            var p = Path()
            p.addArc(center: CGPoint(x: cx, y: y), radius: 3, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
            ctx.stroke(p, with: .color(c), lineWidth: 1.6)
            ctx.fill(Path(CGRect(x: cx - 4.5, y: y, width: 9, height: 7)), with: .color(c))
        }
        if focus > 0.05, let at = locked ? list[max(0, min(list.count - 1, Int(pos.rounded())))] : tuned, list.contains(at) {
            let n = at.name.count > 40 ? String(at.name.prefix(38)) + "…" : at.name
            let t = ctx.resolve(Text(n).font(.inter(14, .medium)).foregroundStyle(Tok.ink.opacity(focus)))
            let tw = min(Double(t.measure(in: CGSize(width: W, height: 40)).width), W * 0.9), x = max(tw / 2 + 8, min(W - tw / 2 - 8, cx))
            ctx.draw(t, at: CGPoint(x: x, y: top - 4), anchor: .bottom)
        }
    }
    /* two slow waves: unhurried, never quite periodic */
    private func seek(_ ctx: GraphicsContext, _ w: Double, _ cx: Double, _ base: Double, _ gap: Double, _ now: Double) {
        let t = now.truncatingRemainder(dividingBy: 10_000), x = still ? cx : cx + sin(t * 0.9) * sin(t * 0.37 + 1) * w * 0.22
        var p = Path(), tx = cx.truncatingRemainder(dividingBy: gap) - gap
        while tx < w + gap { p.addRect(CGRect(x: tx.rounded(), y: base - 6, width: 1, height: 6)); tx += gap }
        ctx.fill(p, with: .color(Tok.mute.opacity(0.35)))
        ctx.fill(Path(CGRect(x: x - 1, y: base - 24, width: 2, height: 28)), with: .color(Tok.or))
    }
}
