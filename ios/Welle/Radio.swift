import SwiftUI
import UIKit

/* drives the motion loop at the display's rate, only while something moves */
final class Ticker: NSObject {
    private var link: CADisplayLink?
    private let fn: (CFTimeInterval) -> Void
    init(_ fn: @escaping (CFTimeInterval) -> Void) { self.fn = fn }
    var running: Bool { link != nil }
    func start() {
        guard link == nil else { return }
        let l = CADisplayLink(target: self, selector: #selector(tick))
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        l.add(to: .main, forMode: .common)
        link = l
    }
    func stop() { link?.invalidate(); link = nil }
    @objc private func tick(_ l: CADisplayLink) { fn(l.targetTimestamp) }
}

/* the radio: stations, the map camera, the scale and what plays. one control: moving the scale or the map always changes the station */
@MainActor @Observable final class Radio {
    /* ---------- data ---------- */
    private(set) var stations: [Station] = []
    private(set) var status = ""
    private(set) var land: LandMask?

    /* ---------- map camera: centre in 0…1 world coordinates, k = world width in points ---------- */
    private(set) var cam = CGPoint(x: (5.0 + 180) / 360, y: (90.0 - 46) / 180)
    private(set) var k: Double = 0
    private(set) var mapSize: CGSize = .zero
    private(set) var sliding = false

    /* ---------- the scale ---------- */
    private(set) var list: [Station] = []
    private(set) var pos: Double = 0
    private(set) var focus: Double = 0       // 0 at rest, 1 while a finger holds the scale

    /* ---------- what plays ---------- */
    private(set) var tuned: Station?
    private(set) var paused = false
    private(set) var on = false              // sound by consent: nothing plays before the first touch
    private(set) var saved: [Station] = []
    let player = Player()

    @ObservationIgnored let tones = Tones()
    @ObservationIgnored var reduceMotion = false
    @ObservationIgnored private var ticker: Ticker?
    @ObservationIgnored private var vel = 0.0
    @ObservationIgnored private var target: Int?
    @ObservationIgnored private var lastIdx = -1
    @ObservationIgnored private var lastT: CFTimeInterval = 0
    @ObservationIgnored private var held = false
    @ObservationIgnored private var focusTo = 0.0
    @ObservationIgnored private var dragCam: CGPoint?
    @ObservationIgnored private var pinchK: Double?
    @ObservationIgnored private var dragT = CGSize.zero
    @ObservationIgnored private var playTask: Task<Void, Never>?
    @ObservationIgnored private let detent = UISelectionFeedbackGenerator()
    @ObservationIgnored private let thud = UIImpactFeedbackGenerator(style: .light)

    static let tuneRadius = 24.0, maxList = 400

    init() {
        saved = Store.get("saved", [Station]())
        ticker = Ticker { [weak self] t in MainActor.assumeIsolated { self?.frame(t) } }
        player.onPlay = { [weak self] in guard let self else { return }; if !self.on { self.powerUp() } else if self.paused { self.togglePause() } }
        player.onPause = { [weak self] in guard let self else { return }; if self.on && !self.paused { self.togglePause() } }
        player.onToggle = { [weak self] in self?.togglePause() }
        player.onStep = { [weak self] d in self?.mediaStep(d) }
    }

    /* ---------- loading ---------- */
    func boot() async {
        if land == nil { land = await Task.detached(priority: .userInitiated) { LandMask.load() }.value }
        if stations.isEmpty, let cached = await Task.detached(priority: .userInitiated, operation: { Cache.read() }).value, !cached.isEmpty {
            use(cached)
        }
        if stations.isEmpty { status = "Tuning in…" }
        do {
            let fresh = try await RadioBrowser.fetch()
            use(fresh)
            Task.detached(priority: .background) { Cache.write(fresh) }
        } catch {
            if stations.isEmpty { status = "No signal. Check your connection and try again." }
        }
    }

    private func use(_ arr: [Station]) {
        stations = arr
        status = arr.count.formatted() + " stations"
        rebuildBand()
        settleTuned()
    }

    /* once there are stations and a map to put them on: back to the last station, or the one nearest the centre */
    private func settleTuned() {
        guard !list.isEmpty else { return }
        let keep = tuned?.id ?? Store.get("tuned", String?.none)
        if let keep, let i = list.firstIndex(where: { $0.id == keep }) {
            if list[i] != tuned { setTuned(list[i]) }
        } else if tuned == nil {
            autoTune(dragging: false)
            if tuned == nil { setTuned(list[idx(pos)]) }
        }
        if let t = tuned, let i = list.firstIndex(of: t) { pos = Double(i) }
        lastIdx = idx(pos)
    }

    /* ---------- the map ---------- */
    var minK: Double { max(mapSize.width / 1.05, mapSize.height * 2 / 0.86) }
    var maxK: Double { 90 * 1024 }

    func setMapSize(_ s: CGSize) {
        guard s.width > 0, s.height > 0, s != mapSize else { return }
        mapSize = s
        if k == 0 {
            let v = Store.get("view", ViewPoint?.none)
            k = max(minK, v?.k ?? Double(s.width) * 3.94)
            if let v { cam = CGPoint(x: v.x, y: v.y) }
        }
        k = min(maxK, max(minK, k))
        cam = clamped(cam)
        rebuildBand()
        settleTuned()
    }

    /* world (0…1) → screen points */
    func project(_ x: Double, _ y: Double) -> CGPoint {
        CGPoint(x: (x - cam.x) * k + mapSize.width / 2, y: (y - cam.y) * k / 2 + mapSize.height / 2)
    }

    /* the view may not leave the map (a little margin on either side, like the web app) */
    private func clamped(_ p: CGPoint) -> CGPoint {
        guard k > 0 else { return p }
        let hw = mapSize.width / 2 / k, hh = mapSize.height / k
        let x0 = -0.025 + hw, x1 = 1.025 - hw, y0 = 0.02 + hh, y1 = 0.88 - hh
        return CGPoint(x: x0 > x1 ? 0.5 : min(x1, max(x0, p.x)), y: y0 > y1 ? 0.45 : min(y1, max(y0, p.y)))
    }

    func mapDrag(_ t: CGSize) {
        guard k > 0 else { return }
        if dragCam == nil { powerUp(); halt(); dragCam = cam }
        dragT = t
        cam = clamped(CGPoint(x: dragCam!.x - t.width / k, y: dragCam!.y - t.height / (k / 2)))
        autoTune(dragging: true)
    }
    func mapPinch(_ m: CGFloat) {
        guard k > 0 else { return }
        if pinchK == nil { powerUp(); halt(); pinchK = k }
        k = min(maxK, max(minK, pinchK! * m))
        cam = clamped(cam)
        // keep a drag that runs alongside the pinch anchored to the new zoom
        if dragCam != nil { dragCam = CGPoint(x: cam.x + dragT.width / k, y: cam.y + dragT.height / (k / 2)) }
        autoTune(dragging: true)
    }
    /* a pinch can end while the drag goes on, so each gesture lets go of its own state; the scale rebuilds once both are done */
    func mapEnd(drag: Bool) {
        if drag { dragCam = nil; dragT = .zero } else { pinchK = nil }
        guard dragCam == nil, pinchK == nil else { return }
        setStatic(0)
        rebuildBand()
    }

    /* the station nearest the centre tunes in, if it sits within reach of the beam */
    private func autoTune(dragging: Bool) {
        var best: Station?, bd = Double.infinity
        for s in stations {
            let dx = (s.x - cam.x) * k, dy = (s.y - cam.y) * k / 2, d = dx * dx + dy * dy
            if d < bd { bd = d; best = s }
        }
        let dist = bd.squareRoot()
        if dragging { setStatic(min(1, 0.15 + dist / 40), bright: min(1, dist / 80)) }
        let s = dist <= Self.tuneRadius ? best : nil
        if s != tuned { setTuned(s) }
    }

    /* the scale holds the stations in view, west to east */
    private func rebuildBand() {
        guard !stations.isEmpty, k > 0 else { return }
        let hw = mapSize.width / 2 / k, hh = mapSize.height / k
        var v = stations.filter { abs($0.x - cam.x) <= hw && abs($0.y - cam.y) <= hh }
        if v.count > Self.maxList { v = Array(v.prefix(Self.maxList)) }   // stations are ranked by popularity
        list = v.sorted { $0.x != $1.x ? $0.x < $1.x : $0.y < $1.y }
        if let t = tuned, let i = list.firstIndex(of: t) { pos = Double(i) }
        else if !list.isEmpty {
            var bi = 0, bd = Double.infinity
            for (i, s) in list.enumerated() { let d = abs(s.x - cam.x); if d < bd { bd = d; bi = i } }
            pos = Double(bi)
        }
        lastIdx = list.isEmpty ? -1 : idx(pos)
        Store.set("view", ViewPoint(x: cam.x, y: cam.y, k: k))
    }

    /* ---------- tuning and playback ---------- */
    private func setTuned(_ s: Station?) {
        tuned = s
        playTask?.cancel()
        player.describe(s)
        guard let s else { player.stop(); return }
        Store.set("tuned", s.id)
        guard on, !paused else { return }
        // while the needle is moving, wait a moment before loading a stream
        playTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled, let self, self.tuned == s else { return }
            self.player.play(s)
        }
    }

    func powerUp() {
        guard !on else { return }
        on = true
        player.activate()
        tones.start()
        if let t = tuned, !paused { player.play(t) }
    }

    func togglePause() {
        guard on else { powerUp(); return }
        tones.click()
        paused.toggle()
        if paused { playTask?.cancel(); player.stop(); player.describe(tuned) }
        else if let t = tuned { player.play(t) }
    }

    private func setStatic(_ level: Double, bright: Double = 0.3) {
        let l = on && !paused ? level : 0
        tones.pad(Float(l), bright: Float(bright))
        player.volume = Float(max(0, 1 - l * 0.85))
    }

    /* ---------- saved ---------- */
    func isSaved(_ s: Station?) -> Bool { s.map { saved.contains($0) } ?? false }
    func toggleSave() {
        guard let t = tuned else { return }
        if let i = saved.firstIndex(of: t) { saved.remove(at: i); tones.unsave() }
        else { saved.insert(t, at: 0); tones.save(); thud.impactOccurred() }
        Store.set("saved", saved)
    }

    /* ---------- the scale: drag, flick, tap ---------- */
    func spacing(_ base: Double) -> Double { base * (1 + 1.6 * focus) }   // stations spread apart while held: more travel per station

    func scaleBegin() {
        powerUp(); halt()
        held = true; focusTo = 1
        tones.grab(); detent.prepare()
        kick()
    }
    func scaleDrag(by dx: Double, base: Double) {
        guard !list.isEmpty else { return }
        pos = clampPos(pos - dx / spacing(base))
        kick()
    }
    func scaleEnd(velocity vx: Double, base: Double) {
        held = false; focusTo = 0
        vel = max(-0.08, min(0.08, -vx / spacing(base) / 1000))   // points per second → stations per millisecond
        target = nil
        tones.drop()
        kick()
    }
    func scaleTap(offset: Double, base: Double) {
        guard !list.isEmpty else { return }
        powerUp(); halt()
        target = idx(pos + offset / spacing(base))
        kick()
    }
    /* previous · next: always change station */
    func step(_ d: Int) {
        guard !list.isEmpty else { return }
        powerUp()
        let base = tuned.flatMap { list.firstIndex(of: $0) } ?? idx(pos)
        vel = 0; target = idx(Double(base + d))
        if paused { paused = false }
        kick()
    }
    /* from the lock screen there are no frames to glide through: jump straight there */
    private func mediaStep(_ d: Int) {
        guard !list.isEmpty else { return }
        if UIApplication.shared.applicationState == .active { step(d); return }
        halt()
        let base = tuned.flatMap { list.firstIndex(of: $0) } ?? idx(pos), i = idx(Double(base + d))
        pos = Double(i); lastIdx = i; cam = clamped(pointAt(pos))
        paused = false
        if !on { on = true; tones.start() }
        setTuned(list[i]); playTask?.cancel(); player.play(list[i])
    }

    private func clampPos(_ p: Double) -> Double { max(0, min(Double(list.count - 1), p)) }
    private func idx(_ p: Double) -> Int { list.isEmpty ? 0 : Int(clampPos(p).rounded()) }
    private func pointAt(_ p: Double) -> CGPoint {
        let q = clampPos(p), i = Int(q.rounded(.down)), a = list[i], b = list[min(i + 1, list.count - 1)], f = q - Double(i)
        return CGPoint(x: a.x + (b.x - a.x) * f, y: a.y + (b.y - a.y) * f)
    }

    private func kick() {
        guard let ticker, !ticker.running else { return }
        sliding = true
        lastT = CACurrentMediaTime()
        ticker.start()
    }
    private func halt() {
        ticker?.stop(); sliding = false
        vel = 0; target = nil
        setStatic(0)
    }

    /* one loop drives the scale (drag, momentum, snap) and a camera that glides after it. times in milliseconds, as on the web */
    private func frame(_ now: CFTimeInterval) {
        let dt = min(40, max(1, (now - lastT) * 1000)); lastT = now
        if focus != focusTo {
            focus += (focusTo - focus) * (reduceMotion ? 1 : min(1, 0.25 * dt / 16.7))
            if abs(focusTo - focus) < 0.01 { focus = focusTo }
        }
        guard !list.isEmpty else { if focus == focusTo { halt() }; return }
        if !held {
            if target == nil && abs(vel) > 0.0004 {                                  // glide
                pos += vel * dt; vel *= pow(0.9955, dt)
                if pos <= 0 || pos >= Double(list.count - 1) { pos = clampPos(pos); vel = 0 }
                if abs(vel) < 0.0035 { target = idx(pos + vel * 90) }                   // pick a landing
            } else if target == nil { target = idx(pos) }
            if let tg = target {
                pos += (Double(tg) - pos) * (1 - exp(-dt / (reduceMotion ? 1 : 85)))
                if abs(Double(tg) - pos) < 0.002 { pos = Double(tg) }
            }
        }
        let i = idx(pos)
        if i != lastIdx {
            if lastIdx >= 0 {
                detent.selectionChanged()
                tones.tick(1 - Double(list[i].rank) / Double(max(1, stations.count)))
            }
            lastIdx = i
            if list[i] != tuned { setTuned(list[i]) }
        }
        let fr = pos - pos.rounded()
        setStatic(0.18 + 0.82 * min(1, abs(fr) * 2.4), bright: min(1, abs(fr) * 2))
        let tp = clamped(pointAt(pos))
        let gap = hypot((tp.x - cam.x) * k, (tp.y - cam.y) * k / 2)
        let e = 1 - exp(-dt / (reduceMotion ? 1 : gap > mapSize.width ? 160 : 70))
        cam = CGPoint(x: cam.x + (tp.x - cam.x) * e, y: cam.y + (tp.y - cam.y) * e)
        if !held, let tg = target, pos == Double(tg), gap < 0.4, focus == focusTo {
            cam = tp
            halt()
            Store.set("view", ViewPoint(x: cam.x, y: cam.y, k: k))
        }
    }
}
