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

/* the radio: stations, map camera, the scale and what plays. one control: moving the scale or the map always changes the station */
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
    private(set) var focus: Double = 0

    /* ---------- what plays ---------- */
    private(set) var tuned: Station?
    private(set) var paused = false
    private(set) var on = false
    private(set) var saved: [Station] = []
    let player = Player()

    /* ---------- lock: needle browses while a station keeps playing ---------- */
    private(set) var locked = false
    private(set) var lockedStation: Station?

    /* ---------- deck ---------- */
    var deckOpen = false { didSet { Store.set("deck", deckOpen) } }
    private var deckPeeked: Bool = Store.get("deckSeen", false)

    /* ---------- sheet ---------- */
    var showSheet = false

    /* ---------- filter ---------- */
    private(set) var filterGenre: String?
    private(set) var filterCountry: String?
    var filterActive: Bool { filterGenre != nil || filterCountry != nil }
    var filterDescription: String { [filterGenre, filterCountry].compactMap { $0 }.joined(separator: " · ") }

    /* ---------- personalisation ---------- */
    var hiddenIDs: Set<String> = Store.get("hidden", Set<String>()) { didSet { Store.set("hidden", hiddenIDs) } }
    var renames: [String: String] = Store.get("names", [String: String]()) { didSet { Store.set("names", renames) } }

    /* ---------- appearance ---------- */
    var theme: String = Store.get("theme", "auto") { didSet { Store.set("theme", theme) } }
    var preferredColorScheme: ColorScheme? {
        switch theme { case "light": return .light; case "dark": return .dark; default: return nil }
    }

    /* ---------- helpers ---------- */
    var displayStation: Station? { locked ? lockedStation : tuned }
    var needleCaption: String? {
        guard locked, let t = tuned, let lk = lockedStation, t != lk else { return nil }
        return "Needle on \(displayName(for: t))"
    }
    func displayName(for s: Station) -> String { renames[s.id] ?? s.name }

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
        player.onStep = { [weak self] d in self?.step(d) }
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

    func project(_ x: Double, _ y: Double) -> CGPoint {
        CGPoint(x: (x - cam.x) * k + mapSize.width / 2, y: (y - cam.y) * k / 2 + mapSize.height / 2)
    }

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
        if dragCam != nil { dragCam = CGPoint(x: cam.x + dragT.width / k, y: cam.y + dragT.height / (k / 2)) }
        autoTune(dragging: true)
    }
    func mapEnd(drag: Bool) {
        if drag { dragCam = nil; dragT = .zero } else { pinchK = nil }
        guard dragCam == nil, pinchK == nil else { return }
        setStatic(0)
        rebuildBand()
    }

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

    private func rebuildBand() {
        guard !stations.isEmpty, k > 0 else { return }
        let hw = mapSize.width / 2 / k, hh = mapSize.height / k
        var v = stations.filter {
            abs($0.x - cam.x) <= hw && abs($0.y - cam.y) <= hh
            && !hiddenIDs.contains($0.id)
            && (filterGenre == nil || $0.tags.contains(filterGenre!))
            && (filterCountry == nil || $0.country == filterCountry!)
        }
        if v.count > Self.maxList { v = Array(v.prefix(Self.maxList)) }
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

    /* ---------- filter ---------- */
    func setFilter(genre: String? = nil, country: String? = nil) {
        filterGenre = genre; filterCountry = country
        rebuildBand()
        settleTuned()
    }
    func clearFilter() { setFilter() }

    /* available genres and countries sorted by station count */
    var topGenres: [(String, Int)] {
        var c: [String: Int] = [:]
        for s in stations where !hiddenIDs.contains(s.id) { for t in s.tags { c[t, default: 0] += 1 } }
        return c.sorted { $0.value > $1.value }.prefix(60).map { ($0.key, $0.value) }
    }
    var topCountries: [(String, Int)] {
        var c: [String: Int] = [:]
        for s in stations where !hiddenIDs.contains(s.id) && !s.country.isEmpty { c[s.country, default: 0] += 1 }
        return c.sorted { $0.value > $1.value }.prefix(80).map { ($0.key, $0.value) }
    }
    var filteredCount: Int {
        stations.filter {
            !hiddenIDs.contains($0.id)
            && (filterGenre == nil || $0.tags.contains(filterGenre!))
            && (filterCountry == nil || $0.country == filterCountry!)
        }.count
    }

    /* ---------- tuning and playback ---------- */
    private func setTuned(_ s: Station?) {
        tuned = s
        playTask?.cancel()
        if locked {
            player.describe(lockedStation)
            return
        }
        player.describe(s)
        guard let s else { player.stop(); return }
        Store.set("tuned", s.id)
        guard on, !paused else { return }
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
        if let t = displayStation, !paused { player.play(t) }
        peekDeck()
    }

    func togglePause() {
        guard on else { powerUp(); return }
        tones.click()
        paused.toggle()
        let toPlay = displayStation
        if paused { playTask?.cancel(); player.stop(); player.describe(toPlay) }
        else if let t = toPlay { player.play(t) }
    }

    private func setStatic(_ level: Double, bright: Double = 0.3) {
        let l = on && !paused ? level : 0
        tones.pad(Float(l), bright: Float(bright))
        player.volume = Float(max(0, 1 - l * 0.85))
    }

    /* ---------- lock ---------- */
    func toggleLock() {
        if locked {
            locked = false; lockedStation = nil
            tones.click()
            if on, !paused, let t = tuned { player.play(t) }
        } else {
            guard tuned != nil else { return }
            locked = true; lockedStation = tuned
            tones.click(); thud.impactOccurred()
        }
    }

    /* when needle is on a different station: tap "Tune" to switch there and unlock */
    func tuneLocked() {
        guard locked, let t = tuned, t != lockedStation else { return }
        locked = false; lockedStation = nil
        tones.click()
        if on, !paused { player.play(t) }
    }

    /* return needle to the locked station (Escape behaviour) */
    func returnNeedle() {
        guard locked, let lk = lockedStation else { return }
        if let i = list.firstIndex(of: lk) { target = i; vel = 0; kick() }
        tuned = lk
        player.describe(lk)
    }

    /* ---------- saved ---------- */
    func isSaved(_ s: Station?) -> Bool { s.map { saved.contains($0) } ?? false }
    func toggleSave() {
        guard let t = tuned else { return }
        if let i = saved.firstIndex(of: t) { saved.remove(at: i); tones.unsave() }
        else { saved.insert(t, at: 0); tones.save(); thud.impactOccurred() }
        Store.set("saved", saved)
    }
    func removeSaved(_ s: Station) {
        saved.removeAll { $0 == s }
        Store.set("saved", saved)
    }
    func toggleSaved(for s: Station) {
        if let i = saved.firstIndex(of: s) { saved.remove(at: i); tones.unsave() }
        else { saved.insert(s, at: 0); tones.save(); thud.impactOccurred() }
        Store.set("saved", saved)
    }

    /* ---------- personalisation ---------- */
    func hide(_ s: Station) { hiddenIDs.insert(s.id); rebuildBand() }
    func unhide(_ id: String) { hiddenIDs.remove(id) }
    func unhideAll() { hiddenIDs.removeAll() }
    func rename(_ s: Station, to name: String) {
        if name.isEmpty || name == s.name { renames.removeValue(forKey: s.id) }
        else { renames[s.id] = name }
    }

    /* ---------- deck peek ---------- */
    private func peekDeck() {
        guard !deckPeeked else { return }
        deckPeeked = true
        Store.set("deckSeen", true)
        deckOpen = true
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard let self else { return }
            self.deckOpen = false
        }
    }

    /* ---------- tune from sheet ---------- */
    func tuneToStation(_ s: Station) {
        showSheet = false
        if locked { locked = false; lockedStation = nil }
        if paused { paused = false }
        if !list.contains(s) {
            cam = clamped(CGPoint(x: s.x, y: s.y))
            k = max(minK, min(maxK, Double(mapSize.width) * 3.94))
            rebuildBand()
        }
        if let i = list.firstIndex(of: s) {
            target = i; vel = 0
            pos = Double(i)
            setTuned(s)
            kick()
        } else {
            setTuned(s)
        }
        if on { player.play(s) }
    }

    /* ---------- the scale: drag, flick, tap ---------- */
    func spacing(_ base: Double) -> Double { base * (1 + 1.6 * focus) }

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
        vel = max(-0.08, min(0.08, -vx / spacing(base) / 1000))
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
    func step(_ d: Int) {
        guard !list.isEmpty else { return }
        powerUp()
        if locked { locked = false; lockedStation = nil }
        let base = tuned.flatMap { list.firstIndex(of: $0) } ?? idx(pos)
        vel = 0; target = idx(Double(base + d))
        if paused { paused = false }
        kick()
    }
    func randomStation() {
        guard !list.isEmpty else { return }
        powerUp()
        if locked { locked = false; lockedStation = nil }
        let i = Int.random(in: 0..<list.count)
        vel = 0; target = i
        if paused { paused = false }
        kick()
    }
    private func mediaStep(_ d: Int) {
        guard !list.isEmpty else { return }
        if UIApplication.shared.applicationState == .active { step(d); return }
        halt()
        if locked { locked = false; lockedStation = nil }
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

    private func frame(_ now: CFTimeInterval) {
        let dt = min(40, max(1, (now - lastT) * 1000)); lastT = now
        if focus != focusTo {
            focus += (focusTo - focus) * (reduceMotion ? 1 : min(1, 0.25 * dt / 16.7))
            if abs(focusTo - focus) < 0.01 { focus = focusTo }
        }
        guard !list.isEmpty else { if focus == focusTo { halt() }; return }
        if !held {
            if target == nil && abs(vel) > 0.0004 {
                pos += vel * dt; vel *= pow(0.9955, dt)
                if pos <= 0 || pos >= Double(list.count - 1) { pos = clampPos(pos); vel = 0 }
                if abs(vel) < 0.0035 { target = idx(pos + vel * 90) }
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
