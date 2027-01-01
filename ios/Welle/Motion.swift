import SwiftUI

/* the globe and the flat map. zoomed out, the grille curves into a globe; zoomed in, it lies flat. the world wraps west to east */
enum Geo {
    static func wrap(_ x: Double) -> Double { x - x.rounded(.down) }
    static func near(_ x: Double, _ ref: Double) -> Double { (ref - x + 0.5).rounded(.down) }
    static func globe(_ k: Double, _ s: CGSize) -> Double { // 1 globe … 0 flat, set by how big the globe would be on screen
        guard s.width > 0 else { return 0 }
        let t = max(0, min(1, (k / .pi / Double(min(s.width, s.height)) - 1.1) / 0.9))
        return 1 - t * t * (3 - 2 * t)
    }
    struct Proj {
        let cx, cy, k, R, g, W, H: Double
        let e, n, u: SIMD3<Double>
        init(_ x: Double, _ y: Double, _ k: Double, _ s: CGSize) {
            cx = wrap(x); cy = y; self.k = k; W = s.width; H = s.height; R = k / (2 * .pi); g = globe(k, s)
            let l = (cx * 360 - 180) * .pi / 180, p = (90 - y * 180) * .pi / 180, sl = sin(l), cl = cos(l), sp = sin(p), cp = cos(p)
            e = SIMD3(-sl, cl, 0); n = SIMD3(-sp * cl, -sp * sl, cp); u = SIMD3(cp * cl, cp * sl, sp)
        }
        /* a station on screen: the flat position and the globe position, blended by g. nil when it's on the far side */
        func spot(_ p: Pt) -> CGPoint? {
            var fx = p.x - cx
            fx -= (fx + 0.5).rounded(.down)
            let x = W / 2 + fx * k, y = H / 2 + (p.y - cy) * k / 2
            if g == 0 { return CGPoint(x: x, y: y) }
            if (p.v * u).sum() < 0 { return nil }
            let gx = W / 2 + R * (p.v * e).sum(), gy = H / 2 - R * (p.v * n).sum()
            return CGPoint(x: x + (gx - x) * g, y: y + (gy - y) * g)
        }
        func holds(_ p: CGPoint) -> Bool { p.x >= 0 && p.x <= W && p.y >= 0 && p.y <= H }
    }
}

extension Radio {
    /* ---------- the map ---------- */
    var minK: Double { 0.42 * Double(min(size.width, size.height)) * 2 * .pi } // all the way out: the whole globe, with a margin
    var maxK: Double { 90 * 1024 }
    var proj: Geo.Proj { Geo.Proj(cx, cy, k, size) }
    var rest: Double { easing ?? k } // the zoom the map is at or, while it eases in from browse, the one it settles at
    func clamp() {
        let z = max(minK, min(maxK, rest))
        if easing == nil { k = z } else { easing = z }
        let h = Double(size.height) / z // half the view, in world heights
        cy = h * 2 > 0.86 ? 0.45 : max(0.02 + h, min(0.88 - h, cy))
    }
    func setSize(_ s: CGSize) {
        guard s.width > 0, s.height > 0, s != size else { return }
        let first = k == 0
        size = s
        if first {
            let v = Store.get("view", ViewPoint?.none)
            if let v { cx = v.x; cy = v.y }
            k = max(minK, v?.k ?? Double(s.width) / 260 * 1024)
        }
        clamp()
        rebuild()
        if first { autoTune() }
    }
    func saveView() { if intro == nil { Store.set("view", ViewPoint(x: Geo.wrap(cx), y: cy, k: rest)) } }

    /* a finger on the map: it pans and zooms about where the fingers are, and the station nearest the centre tunes in */
    func mapTouch() { touchedAt = Date(); cutFlight(); powerUp(); fm = (nil, rest) }
    func mapBegin() { if moving { halt() }; dragging = true }
    func mapMove(_ dx: Double, _ dy: Double, scale: Double, at p: CGPoint) {
        cx -= dx / k; cy -= dy / (k / 2)
        if scale != 1 {
            easing = nil // a pinch takes the zoom over from where it is; a drag or a tap lets it finish easing in
            let k1 = max(minK, min(maxK, k * scale)), px = Double(p.x - size.width / 2), py = Double(p.y - size.height / 2)
            cx += px / k - px / k1; cy += (py / k - py / k1) * 2
            k = k1
        }
        clamp()
        followMap(); autoTune()
    }
    func mapEnd() { guard dragging else { return }; dragging = false; hissOff(); saveView(); rebuild(); settleMap() }
    /* tap a dot to tune it: the needle sweeps to it along the scale and the map glides it under the ring */
    func mapTap(_ p: CGPoint) {
        cutFlight(); powerUp()
        let P = proj
        var bi = -1, bd = 22.0 * 22
        for i in pts.indices { if let q = P.spot(pts[i]) { let d = pow(q.x - p.x, 2) + pow(q.y - p.y, 2); if d < bd { bd = d; bi = i } } }
        guard bi >= 0 else { return }
        let s = stations[bi]
        guard s != (locked ? peek : tuned) else { return }
        tones.click(); halt(); cutFlight()
        if !list.contains(s) { rebuild(also: s) }
        guard let i = list.firstIndex(of: s) else { if scope != nil { setScope(nil) }; fly(s, 0, rebuild: true); return }
        lastIdx = idxAt(pos); vel = 0; target = Double(i); kick()
    }

    /* ---------- what's on the scale ---------- */
    func rebuild(quiet: Bool = false, also: Station? = nil) {
        guard !stations.isEmpty, k > 0 || mode == .tags else { return }
        if mode == .tags {
            let shared = Set(pick.facets.filter { pick[$0].count == 1 }.map { pick[$0][0] })
            groups = Tags.groups(scope?.list ?? stations, shared: scope?.kind == .pick ? shared : [], hidden: htSet)
            groupOf = [:]
            for (i, g) in groups.enumerated() { for s in g.list { groupOf[s.id] = i } }
            list = groups.flatMap(\.list); lastIdx = -1
            pos = anchor.flatMap(list.firstIndex(of:)).map(Double.init) ?? clampPos(pos)
            fillRows()
            return
        }
        let P = Geo.Proj(cx, cy, rest, size), c = P.cx, rel = { (x: Double) in x - c + Geo.near(x, c) } // west to east from the centre of the view, across the date line too
        if let sc = scope { list = sc.list.prefix(400).sorted { $0.x != $1.x ? $0.x < $1.x : $0.y < $1.y } }
        else {
            var v: [Station] = []
            for i in pts.indices { if let p = P.spot(pts[i]), P.holds(p) { v.append(stations[i]); if v.count == 400 { break } } }
            for x in [tuned, peek, also] { if let x, on_.contains(x.id), !v.contains(x), let p = P.spot(Pt(x)), P.holds(p) { v.append(x) } } // zoomed out the scale holds only the 400 most played, but what's tuned or tapped always gets its bar
            let far: [(s: Station, x: Double)] = v.map { (s: $0, x: rel($0.x)) }
            list = far.sorted { a, b in a.x != b.x ? a.x < b.x : a.s.y < b.s.y }.map { $0.s }
        }
        lastIdx = -1
        fillRows()
        if quiet { return }
        if let i = anchor.flatMap(list.firstIndex(of:)) { pos = Double(i) } else {
            pos = Double(list.indices.min { abs(rel(list[$0].x)) < abs(rel(list[$1].x)) } ?? 0)
            if locked, tuned != nil, !list.isEmpty { peek = list[Int(pos)] } // locked: the needle and the line under the name agree on where it is
        }
    }
    func syncBand() { if scaleHeld || moving { return }; if let i = anchor.flatMap(list.firstIndex(of:)) { pos = Double(i) } }
    func clampPos(_ p: Double) -> Double { max(0, min(Double(max(0, list.count - 1)), p)) }
    func idxAt(_ p: Double) -> Int { Int((clampPos(p) + 0.5).rounded(.down)) }
    private func pointAt(_ p: Double, _ ref: Double) -> (x: Double, y: Double) {
        let p = clampPos(p), i = Int(p), a = list[i], b = list[min(i + 1, list.count - 1)], f = p - Double(i), ax = a.x + Geo.near(a.x, ref), bx = b.x + Geo.near(b.x, ax)
        return (ax + (bx - ax) * f, a.y + (b.y - a.y) * f)
    }

    /* ---------- the map and the scale move as one ---------- */
    /* dragging the map slides the scale under the needle, ticking as bars pass, and letting go settles both on the station it tuned */
    private func posAtCentre() -> Double {
        let n = list.count
        guard n > 0 else { return 0 }
        let c = scope == nil ? cx : Geo.wrap(cx), r = { (i: Int) in let x = self.list[i].x; return self.scope == nil ? x + Geo.near(x, c) - c : x - c }
        if r(0) >= 0 { return 0 }
        if r(n - 1) <= 0 { return Double(n - 1) }
        var lo = 0, hi = n - 1
        while hi - lo > 1 { let m = (lo + hi) >> 1; if r(m) <= 0 { lo = m } else { hi = m } }
        let a = r(lo), b = r(hi)
        return Double(lo) + (b > a ? -a / (b - a) : 0)
    }
    func followMap() {
        guard mode == .map, !moving, !scaleHeld, !stations.isEmpty else { return }
        if scope == nil { rebuild(quiet: true) }
        guard !list.isEmpty else { return }
        pos = posAtCentre()
        let s = list[idxAt(pos)]
        if s != fm.s { if fm.s != nil, fm.k == rest { tickBar(s) }; fm.s = s } // ticks only for a pan: a pinch reshuffles the bars
    }
    private func tickBar(_ s: Station) { tones.tick(1 - Double(s.rank) / Double(max(1, stations.count))); if scaleHeld || dragging { detent.selectionChanged() } }
    /* a pan lets go onto its station or, when it ends between stations, the nearest one; a zoom stays where it was put */
    func settleMap() {
        fm.s = nil
        guard mode == .map, !moving, !scaleHeld, !list.isEmpty, abs(rest - fm.k) <= 1e-3 else { return }
        pos = posAtCentre()
        var i = anchor.flatMap(list.firstIndex(of:))
        lastIdx = i == nil ? -1 : idxAt(pos)
        if i == nil { i = nearest(Geo.wrap(cx), cy, k).flatMap(list.firstIndex(of:)) ?? idxAt(pos) }
        vel = 0; target = Double(i!); kick()
    }

    /* ---------- one loop drives the scale (drag, momentum, snap) and a camera that glides after it ---------- */
    func kick() { guard !moving, !list.isEmpty else { return }; moving = true; sliding = true; lastT = 0; ticker.start() }
    func halt() { sliding = false; hissOff(); moving = false; vel = 0; target = nil; gliding = nil }

    func frame(_ now: Double) {
        let dt = lastT == 0 ? 1000.0 / 60 : min(40, max(1, (now - lastT) * 1000))
        lastT = now
        if var f = flight {
            if f.t0 == 0 { f.t0 = now; flight = f }
            let p = min(1, (now - f.t0) / f.dur)
            f.step(p)
            if p >= 1, flight != nil { flight = nil; f.done(true) }
        }
        if let a = arrived { arrive(now, a) }
        if moving { step(dt) }
        if focus != focusTo { focus += (focusTo - focus) * (still ? 1 : 1 - pow(0.75, dt / 16.7)); if abs(focusTo - focus) < 0.01 { focus = focusTo } }
        if !moving, flight == nil, arrived == nil, focus == focusTo { ticker.stop(); lastT = 0 }
    }
    private func step(_ dt: Double) {
        guard !list.isEmpty else { halt(); return }
        if !scaleHeld {
            if target == nil, abs(vel) > 0.0004 { // glide
                pos += vel * dt; vel *= pow(0.9955, dt)
                if pos <= 0 || pos >= Double(list.count - 1) { pos = clampPos(pos); vel = 0 }
                if abs(vel) < 0.0035 { target = Double(idxAt(pos + vel * 90)) } // pick a landing
            } else if target == nil { target = Double(idxAt(pos)) }
            if let t0 = target { let t = Double(idxAt(t0)); target = t; pos += (t - pos) * (1 - exp(-dt / (still ? 1 : 85))); if abs(t - pos) < 0.002 { pos = t } }
        }
        let i = idxAt(pos)
        if i != lastIdx {
            if lastIdx >= 0 { tickBar(list[i]) }
            lastIdx = i
            if locked { peek = list[i]; flash = nil } else if list[i] != tuned { setTuned(list[i]) }
        }
        if !locked { let fr = pos - (pos + 0.5).rounded(.down); hiss(0.18 + 0.82 * min(1, abs(fr) * 2.4), fr) }
        let map = mode == .map, g = gliding ?? (cx, cy), t = pointAt(pos, g.x)
        var near = true
        if map {
            let far = hypot((t.x - g.x) * k, (t.y - g.y) * k / 2) > Double(size.width), e = 1 - exp(-dt / (still ? 1 : far ? 160 : 70))
            let c = (x: g.x + (t.x - g.x) * e, y: g.y + (t.y - g.y) * e)
            gliding = c; cx = c.x; cy = c.y; clamp()
            near = hypot((t.x - c.x) * k, (t.y - c.y) * k / 2) < 0.4
        }
        guard !scaleHeld, let tg = target, pos == tg, near else { return }
        if reband { reband = false; if map, scope == nil { rebuild() } } // after a random spin the scale holds what's on screen again
        if map { cx = t.x; cy = t.y; clamp() }
        halt(); syncBand()
        if map { saveView() }
    }

    /* the scale under a finger */
    static func gap(_ w: Double) -> Double { w < 500 ? 11 : 14 }
    func scaleBegin() {
        guard !list.isEmpty else { return }
        cutFlight(); powerUp()
        scaleHeld = true; vel = 0; target = nil; focusTo = 1
        tones.grab(); detent.prepare(); kick(); ticker.start()
    }
    func scaleDrag(_ dx: Double, _ ms: Double, gap: Double) {
        guard scaleHeld else { return }
        let d = -dx / (gap * (1 + 1.6 * focus))
        pos = clampPos(pos + d); vel = vel * 0.6 + d / max(1, ms) * 0.4
        kick()
    }
    /* tapped: how far from the needle, in points; nil after a drag. idle: how long the finger lay still before letting go */
    func scaleEnd(tapped x: Double?, idle ms: Double, gap: Double) {
        guard scaleHeld else { return }
        touchedAt = Date(); scaleHeld = false
        if let x {
            vel = 0
            let i = idxAt(pos + x / (gap * (1 + 1.6 * focus)))
            target = Double(i)
            if locked, i == idxAt(pos) { // tapping the needle tunes the station under it, and says so
                let s = list[i]
                if s != tuned { commit(s); tell("Tuned to \(s.name) · still locked") } else { tell("\(s.name) is playing · browse the scale freely") }
            }
        } else {
            if ms > 90 { vel = 0 }
            let m = min(0.06, max(0.012, Double(list.count) / 600))
            vel = max(-m, min(m, vel)); target = nil // flick → glide
        }
        focusTo = 0
        tones.drop(); kick(); ticker.start()
    }
    func bandStep(_ d: Int) { guard !list.isEmpty else { return }; cutFlight(); powerUp(); vel = 0; target = Double(idxAt((target ?? pos) + Double(d))); kick() }
    /* previous and next always change station, locked or not */
    func stepTune(_ d: Int) {
        guard !list.isEmpty else { return }
        cutFlight(); powerUp()
        let i = max(0, min(list.count - 1, (tuned.flatMap(list.firstIndex(of:)) ?? idxAt(pos)) + d))
        tones.click()
        if locked, list[i] != tuned { setTuned(list[i]) }
        vel = 0; target = Double(i); kick()
    }

    /* ---------- flights ---------- */
    func cutFlight() { if let f = flight { flight = nil; f.done(false) } }
    static func inOut(_ t: Double) -> Double { t < 0.5 ? 4 * t * t * t : 1 - pow(-2 * t + 2, 3) / 2 }

    /* over to a station the short way round, rising as it crosses and coming down on it */
    func fly(_ s: Station, _ to: Double, rebuild re: Bool) {
        cutFlight(); setTuned(s)
        let k1 = max(rest, to), x1 = s.x + Geo.near(s.x, cx)
        easing = nil // a flight takes the zoom over from where it is
        let done = { [weak self] (ok: Bool) in guard let r = self else { return }; if ok { r.cx = x1; r.cy = s.y; r.k = k1; r.clamp() }; if re { r.rebuild() } else { r.syncBand() }; r.saveView() }
        if mode == .tags || still || size.width == 0 { done(true); return }
        let w = Double(max(size.width, size.height)), way = Radio.way((cx * 1024, cy * 512, w / k * 1024), (x1 * 1024, s.y * 512, w / k1 * 1024))
        flight = Flight(dur: 0.7, step: { [weak self] p in guard let r = self else { return }; let v = way(Radio.inOut(p)); r.cx = v.0 / 1024; r.cy = v.1 / 512; r.k = w / v.2 * 1024; r.clamp() }, done: done)
        ticker.start()
    }
    /* van wijk and nuij's smooth path, as d3.interpolateZoom has it */
    static func way(_ a: (Double, Double, Double), _ b: (Double, Double, Double)) -> (Double) -> (Double, Double, Double) {
        let rho = 2.0.squareRoot(), r2 = 2.0, r4 = 4.0, dx = b.0 - a.0, dy = b.1 - a.1, d2 = dx * dx + dy * dy, w0 = a.2, w1 = b.2
        if d2 < 1e-12 { let S = log(w1 / w0) / rho; return { t in (a.0 + t * dx, a.1 + t * dy, w0 * exp(rho * t * S)) } }
        let d1 = d2.squareRoot(), b0 = (w1 * w1 - w0 * w0 + r4 * d2) / (2 * w0 * r2 * d1), b1 = (w1 * w1 - w0 * w0 - r4 * d2) / (2 * w1 * r2 * d1)
        let r0 = log((b0 * b0 + 1).squareRoot() - b0), r1 = log((b1 * b1 + 1).squareRoot() - b1), S = (r1 - r0) / rho
        return { t in
            let s = t * S, c0 = cosh(r0), u = w0 / (r2 * d1) * (c0 * tanh(rho * s + r0) - sinh(r0))
            return (a.0 + u * dx, a.1 + u * dy, w0 * c0 / cosh(rho * s + r0))
        }
    }

    /* coming back: one move from the loader to your last station. a small globe fades in already turning west to east; it zooms in as it turns, the spin settling as the zoom takes over, and the controls rise in on the way down.
       touch the map or the scale and it stops where it is */
    func homeIn() {
        guard mode == .map, !still, size.width > 0 else { return }
        let x1 = cx, y1 = cy, k1 = max(k, minK), ks = minK / 2, x0 = x1 - 0.4, y0 = y1 + (0.48 - y1) * 0.6
        intro = (Geo.wrap(x1), y1, k1)
        home = true
        func at(_ p: Double) {
            let a = sin(min(1, p / 0.72) * .pi / 2), z = Radio.inOut(max(0, (p - 0.08) / 0.92))
            cx = x0 + (x1 - x0) * a; cy = y0 + (y1 - y0) * a; k = ks * pow(k1 / ks, z) // below the usual limits on purpose: no clamp
        }
        at(0)
        flight = Flight(dur: 4.2, step: { [weak self] p in at(p); if p > 0.42, self?.stage == .pre { self?.enter() } }, done: { [weak self] ok in
            guard let r = self else { return }
            r.intro = nil
            if ok { r.cx = x1; r.cy = y1; r.k = k1 }
            r.clamp()
            if r.stage == .pre { r.enter() }
            r.rebuild(); r.saveView()
            if !ok { r.autoTune() }
        })
        ticker.start()
    }

    /* from browse to the map: it fades in from a little further out and settles at the zoom you left, over the station playing. only the zoom moves, so the scale can turn meanwhile */
    func easeIn() {
        guard size.width > 0, stage == .live else { return }
        fade = 0; arrived = 0
        if !still, flight == nil { easing = k; k *= 0.6 } // below the usual limits on purpose, like the way home
        ticker.start()
    }
    private func arrive(_ now: Double, _ from: Double) {
        let t0 = from == 0 ? now : from, t = now - t0, f = min(1, t / (still ? 0.2 : 0.45)), p = min(1, t / 0.8)
        arrived = t0
        fade = 1 - (1 - f) * (1 - f)
        if let z = easing { k = z * (0.6 + 0.4 * (1 - pow(1 - p, 3))); if p >= 1 { easing = nil; k = z } }
        if f >= 1, easing == nil { arrived = nil }
    }
    func endEase() { if let z = easing { k = z; easing = nil }; fade = 1; arrived = nil }

    /* ---------- random ---------- */
    /* the dial spins to it: the station gets a bar where it falls west to east, the needle sweeps there with ticks and the chord, and the map travels along. locked, random still changes station, so it flies */
    func surprise() {
        let pool = scope.map(\.list) ?? Array(stations.prefix(1500)) // tuned to a filter: pick from it, else from the most played
        guard var s = pool.randomElement() else { return }
        while pool.count > 1, s == tuned { s = pool.randomElement()! }
        tones.click(); settings = []; halt(); cutFlight(); powerUp()
        guard mode == .map, !locked, !list.isEmpty else { fly(s, max(rest, 6 * 1024), rebuild: true); return }
        /* zoomed out, the map stops at its top and bottom edges, so a station far north or south can't come under the ring: zoom in just enough first */
        let h = Double(size.height), kk = max(rest, h / max(0.004, s.y - 0.02), h / max(0.004, 0.88 - s.y)) * 1.02
        if kk > rest * 1.02 {
            easing = nil
            let k0 = k, k1 = min(maxK, kk)
            flight = Flight(dur: still ? 0.001 : 0.35, step: { [weak self] p in self?.k = k0 * pow(k1 / k0, Radio.inOut(p)); self?.clamp() }, done: { [weak self] ok in if ok { self?.rebuild(); self?.spin(to: s) } })
            ticker.start()
        } else { spin(to: s) }
    }
    private func spin(to s: Station) {
        guard !list.isEmpty else { return }
        if !list.contains(s) {
            let c = Geo.wrap(cx), rel = { (x: Double) in x - c + Geo.near(x, c) }
            let i = list.firstIndex { scope != nil ? $0.x > s.x : rel($0.x) > rel(s.x) } ?? list.count
            list.insert(s, at: i)
            if Double(i) <= pos { pos += 1 }
        }
        lastIdx = idxAt(pos); vel = 0; target = Double(list.firstIndex(of: s)!); reband = true; kick()
    }

    /* ---------- what's tuned ---------- */
    func listing(_ kind: Scope.Kind, _ key: String) -> [Station] {
        switch kind {
        case .saved: return saved.compactMap { byId[$0.id] }.filter { on_.contains($0.id) }
        case .list: return key.split(separator: ":", maxSplits: 1).last.map { $0.split(separator: ",").compactMap { byId[String($0)] }.filter { on_.contains($0.id) } } ?? [] // as they were when tuned: nearby doesn't drift as you move
        case .pick: return stations.filter { pick.fits($0) }
        }
    }
    /* at: where to look for the first station, when not the map centre; quiet: tune without starting the sound */
    func setScope(_ kind: Scope.Kind?, key: String = "", label: String = "", pick p: Pick = Pick(), at: (x: Double, y: Double)? = nil, quiet: Bool = false) {
        pick = kind == .pick ? p : Pick()
        if let kind { let l = listing(kind, key); scope = l.isEmpty ? nil : Scope(kind, key, label, l); if l.isEmpty { pick = Pick() } } else { scope = nil }
        halt(); cutFlight(); rebuild()
        browse.tuned()
        guard let sc = scope, !list.isEmpty else { return }
        let inside = tuned.map { sc.ids.contains($0.id) } ?? false
        if mode == .tags { if inside { return }; if !quiet { powerUp() }; vel = 0; target = 0; kick(); return }
        guard at != nil || !inside else { return }
        let c = at ?? (Geo.wrap(cx), cy)
        if !quiet { powerUp() }
        vel = 0
        target = Double(list.indices.min { pow(list[$0].x - c.x, 2) + pow((list[$0].y - c.y) / 2, 2) < pow(list[$1].x - c.x, 2) + pow((list[$1].y - c.y) / 2, 2) } ?? 0)
        kick()
    }
    func clearScope() { tones.click(); setScope(nil) }
    func tune(_ o: Pick, quiet: Bool = false) { settings = []; if o.isEmpty { setScope(nil); return }; if !quiet { browse.picked = true }; setScope(.pick, key: o.key, label: o.label, pick: o, quiet: quiet); more(o, quiet: quiet) }
    func tuneSaved() { settings = []; browse.picked = true; setScope(.saved, label: "My stations") }

    /* a tuned filter starts on the stations this phone holds, then fetches the rest of its matches and slips them onto the scale. the scale shows 400 at most, so a filter that already fills it asks for nothing */
    func more(_ o: Pick, quiet: Bool) {
        let key = o.key, here = { [weak self] in self?.scope?.kind == .pick && self?.scope?.key == key }
        guard !o.isEmpty, !moreDone.contains(key), here(), (scope?.list.count ?? 400) < 400 else { return }
        moreDone.insert(key)
        Task {
            let r = await RadioBrowser.more(o)
            if !r.ok { moreDone.remove(key) } // tune it again to try again
            while here(), scaleHeld || moving || flight != nil || dragging || onb != nil { try? await Task.sleep(for: .milliseconds(200)) } // never move the scale under a finger
            guard here(), let n = scope?.list.count else { moreDone.remove(key); return }
            let seen = Set(all.flatMap { [$0.id, RadioBrowser.twin($0), RadioBrowser.namesake($0)] })
            add(RadioBrowser.uniq(RadioBrowser.settle(r.list, all, known: byId), seen: seen))
            let got = here() ? (scope?.list.count ?? n) - n : 0
            if got > 0, !quiet, mode == .map { tell("\(got.formatted()) more station\(got == 1 ? "" : "s") on the scale") }
        }
    }
    /* a station tapped in a list tunes the scale to that list, and plays, even after a pause */
    func playFrom(_ s: Station, _ kind: Scope.Kind? = nil, key: String = "", label: String = "") {
        let st = byId[s.id] ?? s
        settings = []; cutFlight(); browse.picked = true
        if let kind, !(scope?.kind == kind && scope?.key == key) { setScope(kind, key: key, label: label, at: (st.x, st.y)) }
        if let sc = scope, !sc.ids.contains(st.id) { setScope(nil) }
        halt(); paused = false; powerUp()
        fly(st, max(rest, 6 * 1024), rebuild: true)
        if deckL > 1 { setLevel(1) } // the list you picked it from is on screen, so the deck's own stays shut
    }

    /* ---------- the deck ---------- */
    var artH: CGFloat { art != nil && screenH >= 560 ? max(120, min(264, screenH * 0.4 - 96)).rounded() : 0 } // none on a short screen; the controls' stop grows by it
    var deckC: CGFloat { Radio.dc + artH }
    var stops: [CGFloat] { list.isEmpty ? [0, deckC] : [0, deckC, max(deckC, roofH - (browse.searching ? 12 : 0))] }
    var listPart: CGFloat { let c = deckC, t = stops.last ?? 0; return deckH > c && t > c ? min(1, (deckH - c) / (t - c)) : 0 } // 0 at the controls … 1 with the list all the way up
    var listH: CGFloat { max(0, (stops.last ?? 0) - Radio.dc) } // the list's height once it's all the way up
    var openPart: CGFloat { min(1, deckH / deckC) }
    var smallArt: CGFloat { art == nil ? 0 : artH > 0 ? max(1 - deckH / deckC, listPart) : 1 }

    func setLevel(_ l: Int, quiet: Bool = false) {
        touchedAt = Date()
        let s = stops, l = max(0, min(s.count - 1, l))
        if !quiet, l != deckL { tones.click() }
        deckL = l; deckHeld = false
        glide { self.deckH = s[l] }
        Store.set("deckSeen", true); Store.set("deck", l > 0)
        markRows()
    }
    func glide(_ f: () -> Void) { withAnimation(still ? .easeOut(duration: 0.15) : .welle, f) }
    func tapGrip() { setLevel(deckL >= stops.count - 1 ? 0 : deckL + 1) } // each tap opens one stop more; from the top, it closes
    func deckDrag(_ h: CGFloat) { touchedAt = Date(); deckHeld = true; deckH = max(0, min(stops.last!, h)); markRows() }
    func deckDrop(_ v: CGFloat) { // points a millisecond, down is positive. a flick goes to the next stop that way, otherwise to the nearest
        deckHeld = false
        let s = stops
        if v < -0.3 { setLevel(s.firstIndex { $0 > deckH + 4 } ?? s.count - 1) }
        else if v > 0.3 { setLevel(s.lastIndex { $0 < deckH - 4 } ?? 0) }
        else { setLevel(s.indices.min { abs(s[$0] - deckH) < abs(s[$1] - deckH) } ?? 0) }
    }
    /* the cover or the controls let go: d is how far down from where it started, v how fast. far enough or a flick goes one stop that way, otherwise back */
    func deckSlid(_ d: CGFloat, _ v: CGFloat, from l: Int) {
        let s = stops, was = min(l, s.count - 1), n = was + (d > 0 ? -1 : 1), far = abs(d), fast = d > 0 ? v : -v
        guard s.indices.contains(n) else { setLevel(was); return }
        let need = min(90, abs(s[n] - s[was]) / 2)
        let go = (far > need && fast > -0.2) || (far > 30 && fast > 0.4)
        if !go { setLevel(was) } else if n == 1, d > 0, deckH < deckC / 2 { setLevel(0) } else { setLevel(n) }
    }
    /* at the top of the deck's list, pulling on down takes the deck with it, back to the controls */
    func listPulled(_ d: CGFloat, _ v: CGFloat, _ end: Bool) {
        if !end { if deckL > 1 { deckDrag(stops.last! - d) }; return }
        guard deckHeld else { return }
        let shut = (d > 90 && v > -0.2) || (d > 30 && v > 0.4)
        setLevel(!shut ? deckL : deckH > deckC / 2 ? 1 : 0)
    }
    func artRoom() { if !deckHeld { let s = stops; glide { self.deckH = self.deckL > 0 ? s[min(self.deckL, s.count - 1)] : 0 } } }
    /* the first time something plays, the deck peeks up once to show there's more under the handle */
    func hintDeck(force: Bool = false) {
        guard deckL == 0, mode == .map, force || !Store.get("deckSeen", false), !still else { return }
        Store.set("deckSeen", true)
        Task {
            try? await Task.sleep(for: .milliseconds(500))
            guard deckL == 0, !deckHeld else { return }
            glide { self.deckH = self.deckC * 0.45 }
            try? await Task.sleep(for: .milliseconds(650))
            if deckL == 0, !deckHeld { glide { self.deckH = 0 } }
        }
    }
    /* the deck lists what's on the scale, in its order: all of what's tuned, or with nothing tuned the stations around the needle, fifty each way. those rows hold still until what's playing leaves them or gets near their end */
    func fillRows() {
        if list.isEmpty { rows = []; if deckL > 1 { setLevel(1, quiet: true) }; return }
        if scope != nil { rowsNear = false; if rows != list { rows = list } } else if deckH > 0 || deckL > 0 { nearRows() }
    }
    func markRows() { if scope == nil, deckH > 0 || deckL > 0 { nearRows() } }
    private func nearRows() {
        let i = tuned.flatMap(list.firstIndex(of:))
        if rowsNear, rows.allSatisfy({ on_.contains($0.id) }) {
            guard let t = tuned else { return }
            if let n = rows.firstIndex(of: t) {
                let m = rows.count - 1 - n
                guard let i else { return }
                if (n >= 8 || i <= n) && (m >= 8 || list.count - 1 - i <= m) { return }
            }
        }
        let c = i ?? idxAt(pos), a = max(0, c - 50)
        guard !list.isEmpty else { return }
        var v = Array(list[a..<min(list.count, c + 51)])
        if let t = tuned, i == nil { v.insert(t, at: min(v.count, c - a)) } // what's playing can be off the scale
        rows = v; rowsNear = true
    }
    func deckPick(_ s: Station) {
        tones.click(); cutFlight(); powerUp()
        guard let i = list.firstIndex(of: s) else { setTuned(s); return }
        if locked, s != tuned { setTuned(s) }
        vel = 0; target = Double(i); kick()
    }
    /* long-press in the deck's list: tune it and open its menu */
    func deckHold(_ s: Station) {
        guard let i = list.firstIndex(of: s) else { openMenu(s); return }
        halt(); powerUp(); pos = Double(i); lastIdx = i; setTuned(s); openMenu(s)
    }
}
