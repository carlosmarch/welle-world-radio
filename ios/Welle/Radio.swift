import SwiftUI
import UIKit

/* drives the motion loop at the display's rate, only while something moves */
final class Ticker: NSObject {
    private var link: CADisplayLink?
    private let fn: (CFTimeInterval) -> Void
    init(_ fn: @escaping (CFTimeInterval) -> Void) { self.fn = fn }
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

enum Mode: String, Codable { case map, tags }
enum Theme: String, Codable, CaseIterable {
    case auto, light, dark
    var label: String { switch self { case .auto: "Auto"; case .light: "Light"; case .dark: "Dark" } }
    var scheme: ColorScheme? { switch self { case .auto: nil; case .light: .light; case .dark: .dark } }
}
struct HiddenStation: Codable, Hashable {
    let id: String, name: String, country: String
    init(id: String, name: String, country: String) { self.id = id; self.name = name; self.country = country }
    init(from d: Decoder) throws { // the first version of the app kept only the ids
        if let s = try? d.singleValueContainer().decode(String.self) { self.init(id: s, name: "", country: ""); return }
        let c = try d.container(keyedBy: CodingKeys.self)
        self.init(id: try c.decode(String.self, forKey: .id), name: try c.decode(String.self, forKey: .name), country: try c.decode(String.self, forKey: .country))
    }
}
struct HiddenTag: Codable, Hashable { let f: Facet, v: String; var tag: Tag { Tag(f: f, v: v) } }

/* what the scale is tuned to: a filter, my stations, or one of the lists as it was when tuned */
struct Scope {
    enum Kind { case pick, saved, list }
    let kind: Kind, key: String, label: String
    var list: [Station]
    var ids: Set<String>
    var pts: [Pt]
    init(_ k: Kind, _ key: String, _ label: String, _ l: [Station]) { kind = k; self.key = key; self.label = label; list = l; ids = Set(l.map(\.id)); pts = l.map(Pt.init) }
}
/* what drawing and tuning read of a station, packed close together because they go through all of them on every frame */
struct Pt { let x, y: Double, v: SIMD3<Double>; init(_ s: Station) { x = s.x; y = s.y; v = s.v } }

struct NowSong: Equatable { let id: String, t: String; var a: String, g = 0; let at: Date } // a: its cover, g: deezer's number for its genre

/* the radio: stations, the map's camera, the scale and what plays. one control: moving the scale or the map always changes the station */
@MainActor @Observable final class Radio {
    /* ---------- data ---------- */
    var all: [Station] = []        // everything loaded, the most played first
    var stations: [Station] = []   // without the ones you hid
    var pts: [Pt] = []
    var land: LandMask?
    var world = CoverWorld() { didSet { worldV += 1; if tuned != nil { describe() } } }
    var worldV = 0                 // covers drawn from an older one are drawn again
    var offline = false            // no list and no network: the loader says so
    @ObservationIgnored var byId: [String: Station] = [:]
    @ObservationIgnored var on_: Set<String> = [] // ids of the ones that show

    /* ---------- how far the start has come: only the scale, then the scale fades, then everything drops in ---------- */
    enum Stage { case booting, out, pre, live }
    var stage: Stage = .booting
    var home = false // coming back: the globe is in view ahead of everything else
    @ObservationIgnored let started = CACurrentMediaTime()

    /* ---------- the map: centre in 0…1 world coordinates (x runs on past the edges, the world repeats), k = world width in points ---------- */
    var cx = (5.0 + 180) / 360
    var cy = (90.0 - 46) / 180
    var k = 0.0
    var size: CGSize = .zero
    var sliding = false
    var dragging = false
    var wave: (t0: Date, out: Bool)?
    @ObservationIgnored var fm: (s: Station?, k: Double) = (nil, 0)

    /* ---------- the scale ---------- */
    var list: [Station] = []
    var pos = 0.0
    var focus = 0.0                // 0 at rest, 1 while the scale is held
    @ObservationIgnored var focusTo = 0.0
    @ObservationIgnored var vel = 0.0
    @ObservationIgnored var target: Double?
    @ObservationIgnored var lastIdx = -1
    @ObservationIgnored var gliding: (x: Double, y: Double)? // where the map is on its way after the scale
    @ObservationIgnored var moving = false
    @ObservationIgnored var reband = false
    var scaleHeld = false
    @ObservationIgnored var lastT = 0.0
    @ObservationIgnored var groups: [(t: String, list: [Station])] = []
    @ObservationIgnored var groupOf: [String: Int] = [:]

    /* ---------- flights ---------- */
    struct Flight { var t0 = 0.0; let dur: Double; let step: (Double) -> Void; let done: (Bool) -> Void }
    @ObservationIgnored var flight: Flight?
    @ObservationIgnored var intro: (x: Double, y: Double, k: Double)?
    @ObservationIgnored var easing: Double?  // coming from browse: the zoom the map is settling at
    @ObservationIgnored var arrived: Double? // when that began, 0 until its first frame
    var fade = 1.0                 // the map and the scale fade in with it
    @ObservationIgnored var demoHome: Station?
    @ObservationIgnored var nudge: Task<Void, Never>?
    @ObservationIgnored var nudging = false
    @ObservationIgnored var ticker: Ticker!
    @ObservationIgnored var still = false // reduce motion

    /* ---------- what plays ---------- */
    var tuned: Station?
    var peek: Station?             // locked: the station under the needle, while tuned keeps playing
    var locked = false
    var on = false
    var paused = false
    var flash: String?             // a word about the lock, in place of the line under the name
    let player = Player()
    @ObservationIgnored let tones = Tones()
    @ObservationIgnored var live: String?
    @ObservationIgnored var playTask: Task<Void, Never>?
    @ObservationIgnored var flashTask: Task<Void, Never>?
    @ObservationIgnored let thud = UIImpactFeedbackGenerator(style: .light)
    @ObservationIgnored let detent = UISelectionFeedbackGenerator()
    @ObservationIgnored var heardT: Date?
    @ObservationIgnored var heardMs = 0.0
    @ObservationIgnored var heardS: Station?
    @ObservationIgnored var heardAll = 0.0 // and what of this stretch was already counted
    @ObservationIgnored var countTask: Task<Void, Never>?
    @ObservationIgnored var countS: String?
    var pops = 0                   // the play buttons spring once for each

    /* ---------- the song ---------- */
    var song: NowSong?
    var songs: [Song] = Store.get("songs", [Song]())
    var art: UIImage? // the cover in view, and its song
    var artT = ""
    @ObservationIgnored var artSong: NowSong? // the cover's song as heard, for its star
    @ObservationIgnored private var lockArt: UIImage? // the station's cover, for the lock screen
    @ObservationIgnored private var lockKey = ""
    @ObservationIgnored private var lockTask: Task<Void, Never>?
    @ObservationIgnored var artA = ""
    @ObservationIgnored var artFor: String?
    @ObservationIgnored var artTask: Task<Void, Never>?
    @ObservationIgnored var songTask: Task<Void, Never>?
    @ObservationIgnored var keepTask: Task<Void, Never>?
    @ObservationIgnored var songID: String?
    @ObservationIgnored var fromStream = false
    @ObservationIgnored var songMem: [String: (t: String, a: String, g: Int, at: Date)] = [:]
    @ObservationIgnored var songLast: [String: Song] = [:]

    /* ---------- yours ---------- */
    var saved: [Station] = Store.get("saved", [Station]())
    var savedIDs: Set<String> = []
    var sels: [Pick] = Store.get("sels", [Pick]())
    var hidden: [HiddenStation] = Store.get("hidden", [HiddenStation]())
    var hiddenTags: [HiddenTag] = Store.get("htags", [HiddenTag]())
    var names: [String: String] = Store.get("names", [String: String]())
    var recent: [String] = Store.get("recent", [String]())
    var lately: [Pick] = Store.get("lately", [Pick]())
    var taste: Taste = Store.get("taste", Taste())
    var played: [Heard] = Store.get("played", [Heard]()) // the stations you last heard, newest first. like taste, it never leaves the phone
    var theme: Theme = Store.get("theme", Theme.auto) { didSet { Store.set("theme", theme); if tuned != nil { describe() } } }
    @ObservationIgnored var htSet: Set<Tag> = []
    @ObservationIgnored var unseeded = false
    /* right now, and when browse follows it: at once for what you do, at most every 20 s for what you hear */
    struct Stay { let s: Station, not: Set<String>; var n = 0, good = false } // the station you're on, the tags tuned then, and the minutes counted
    @ObservationIgnored var moment = Moment()
    @ObservationIgnored var momentDue = Date.distantFuture
    @ObservationIgnored var momentAt = Date.distantPast
    @ObservationIgnored var stay: Stay?
    @ObservationIgnored private var songSeen: (at: Date, genre: Bool)?
    @ObservationIgnored private var clock: Task<Void, Never>?
    @ObservationIgnored weak var finger: UITouch?
    var fingerDown: Bool { guard let p = finger?.phase else { return false }; return p == .began || p == .moved || p == .stationary }
    var active: Bool { UIApplication.shared.applicationState == .active }
    var ghosts: [Station] = []     // unchecked in my stations, kept in the list until you leave it
    @ObservationIgnored var ghostOrder: [String] = [] // the order the list had when the first one went

    /* ---------- what's tuned ---------- */
    var scope: Scope?
    var pick = Pick()              // the tags in what's tuned; empty with a list, or nothing, tuned
    @ObservationIgnored var moreDone: Set<String> = []

    /* ---------- the screen ---------- */
    var mode: Mode = Store.get("mode", Mode.map)
    let browse = Browse()
    let sync = Sync()
    var settings: [SettingsPage] = [] // empty: shut
    var menu: MenuCard?
    var toast: Toast?
    @ObservationIgnored var toastTask: Task<Void, Never>?
    var newsOpen = false
    var ann: Announcement?         // the card that tells of something new
    var onb: Int?                  // which step of onboarding, if it's open
    var tour: Int?
    var sharing: ShareItem?
    @ObservationIgnored var touchedAt = Date()

    /* the deck: how far it's up, and where it rests: closed, the player, the list */
    var deckH: CGFloat = 0
    var deckL = 0
    var deckHeld = false
    var rows: [Station] = []       // what the deck's list shows
    @ObservationIgnored var rowsNear = false
    var roofH: CGFloat = 0         // room for the deck: from the player's top to just under the header
    var screenH: CGFloat = 0
    var bottomSafe: CGFloat = 0
    static let dc: CGFloat = 106

    init() {
        ticker = Ticker { [weak self] t in MainActor.assumeIsolated { self?.frame(t) } }
        savedIDs = Set(saved.map(\.id))
        htSet = Set(hiddenTags.map(\.tag))
        for s in saved { s.call(names[s.id]) }
        if taste.t.isEmpty && taste.h.isEmpty && taste.o.isEmpty { // until something is learned it starts from what's already saved
            for o in lately { taste.like(o, 2) }
            for o in sels { taste.like(o, 5) }
            unseeded = true
        }
        browse.radio = self
        sync.radio = self
        if Store.get("deck", false), mode == .map { deckL = 1; deckH = Radio.dc }
        player.onPlay = { [weak self] in self?.remotePlay() }
        player.onPause = { [weak self] in if let r = self, r.on, !r.paused { r.togglePause() } }
        player.onToggle = { [weak self] in self?.togglePause() }
        player.onStep = { [weak self] d in self?.mediaStep(d) }
        player.onBack = { [weak self] in if let r = self, r.on, !r.paused, let t = r.tuned { r.play(t) } }
        player.onState = { [weak self] s in self?.sounded(s) }
        player.onTitle = { [weak self] t in self?.streamTitle(t) }
        clock = Task { @MainActor [weak self] in while !Task.isCancelled { try? await Task.sleep(for: .seconds(1)); self?.tick() } }
    }

    /* ---------- the start ---------- */
    func boot() async {
        guard all.isEmpty else { return }
        Task.detached(priority: .userInitiated) { let m = LandMask.load(); await MainActor.run { self.land = m; self.world = CoverWorld(self.stations, m) } }
        offline = false
        let kept = await Task.detached(priority: .userInitiated) { Kept.read() }.value
        let week = 7 * 86400.0, day = 86400.0
        if let kept, kept.age < week {
            await use(kept.list)
            if !kept.all || kept.age > day { rest(nil) } // a beat after the entrance, so it doesn't compete with it
            return
        }
        if let l = await RadioBrowser.list(geo: true, limit: 8000, wait: 20) {
            Task.detached { Kept.write(l, all: false) }
            await use(l)
            rest(l)
        } else if let kept { await use(kept.list) } // the network failed: last week's list beats none
        else { offline = true }
    }
    private func rest(_ l: [Station]?) {
        Task.detached(priority: .utility) {
            try? await Task.sleep(for: .seconds(6))
            if let r = await RadioBrowser.rest(l) { Kept.write(r, all: true) }
        }
    }
    private func use(_ l: [Station]) async {
        let hold = 1.4 - (CACurrentMediaTime() - started) // from the device the list is there at once: the loader still gets a moment, so it reads as a radio warming up, not a flicker
        if hold > 0 { try? await Task.sleep(for: .seconds(hold)) }
        withAnimation(.easeOut(duration: 0.45)) { stage = .out }
        let back = Store.get("toured", false)
        if back { homeIn() } // coming back: the globe fades in as the loader fades out
        try? await Task.sleep(for: .seconds(0.45))
        stage = .pre
        all = await Task.detached(priority: .userInitiated) { l.filter { !Txt.creed($0.orig, $0.tags.joined(separator: ",")) } }.value // a list kept from before still holds the ones left out since
        var ids = Set(l.map(\.id))
        for z in saved + played.map(\.s) where z.lat.isFinite && ids.insert(z.id).inserted { z.thin = z.bare; all.append(z) } // my stations and the last heard from outside the list stand in with what was saved, so they're on the scale at once
        applyCustom()
        autoTune()
        if tuned == nil, mode == .tags, let f = list.first { setTuned(f) }
        rebuild()
        browse.open()
        Task { try? await Task.sleep(for: .seconds(5)); let far = saved + played.map(\.s); await fetch(far.filter(\.thin).map(\.id)) }
        sync.start()
        Task { for i in all.indices { if i % 200 == 199 { try? await Task.sleep(for: .milliseconds(8)) }; if i < all.count { _ = all[i].hay } } } // so the first search doesn't wait for it
        if needOnb { openOnb(); return } // first visit: straight from the loader to onboarding; the radio makes its entrance when it closes
        if intro == nil { enter() }
        maybeTour(); maybeNews()
    }
    func enter() { if stage == .pre { stage = .live } }

    /* names, hidden stations, and everything that follows from the list */
    func applyCustom() {
        let hid = Set(hidden.map(\.id))
        for (i, s) in all.enumerated() { s.rank = i; if s.name != names[s.id] ?? s.orig { s.call(names[s.id]) } }
        stations = all.filter { !hid.contains($0.id) }
        pts = stations.map(Pt.init)
        byId = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        on_ = Set(stations.map(\.id))
        world = CoverWorld(stations, land)
        if let t = tuned, hid.contains(t.id) { tuned = nil; peek = nil }
        if let s = scope { let l = listing(s.kind, s.key); if l.isEmpty { setScope(nil) } else { scope = Scope(s.kind, s.key, s.label, l) } }
        browse.stale()
        rebuild()
    }
    /* put stations from outside this phone's list on the map. one that was only standing in gets its details */
    func add(_ l: [Station]) {
        var n = 0
        for o in l {
            if let s = byId[o.id] { if s.thin { s.fill(o); n += 1 } } else { all.append(o); byId[o.id] = o; n += 1 }
        }
        if n > 0 { applyCustom() }
    }
    /* stations this phone didn't load, looked up by id */
    @discardableResult func fetch(_ ids: [String]) async -> [Station] {
        let miss = Array(Set(ids.filter { byId[$0]?.thin ?? true }))
        if !miss.isEmpty { add(RadioBrowser.settle(await RadioBrowser.byID(miss), all, known: byId)) }
        return ids.compactMap { byId[$0] }
    }

    /* ---------- tuning ---------- */
    var anchor: Station? { if locked, let p = peek, list.contains(p) { return p }; return tuned }
    var peeking: Bool { if locked, tuned != nil, let p = peek, p != tuned { return list.contains(p) }; return false }

    /* the nearest station to a point, within reach (in points of screen) */
    func nearest(_ x: Double, _ y: Double, _ k: Double, reach: Double = .infinity) -> Station? {
        let p = scope?.pts ?? pts
        var bi = -1, bd = reach / k * reach / k
        for i in p.indices { let dx = p[i].x - x, dy = (p[i].y - y) / 2, d = dx * dx + dy * dy; if d < bd { bd = d; bi = i } }
        return bi < 0 ? nil : scope?.list[bi] ?? stations[bi]
    }
    func autoTune() {
        guard !stations.isEmpty, k > 0, !(mode == .tags && tuned != nil) else { return }
        let c = intro ?? (Geo.wrap(cx), cy, k), a = anchor
        var s = nearest(c.x, c.y, c.k, reach: demoHome != nil ? .infinity : 24) // the tour's sway never lands between stations, so nothing stops playing
        if let a, let z = s, z.x == a.x, z.y == a.y, on_.contains(a.id), scope?.ids.contains(a.id) ?? true { s = a } // many stations share one point, a city's centre: the one already under the needle stays
        if locked, tuned != nil { // the map moves the needle like the scale does, and what plays only changes on tune, next, previous or random
            if s != peek { peek = s; if let s, !list.contains(s) { rebuild() }; syncBand(); flash = nil }
            return
        }
        if dragging, on, let n = nearest(c.x, c.y, c.k) { let d = hypot((n.x - c.x) * k, (n.y - c.y) * k / 2); hiss(min(1, 0.15 + d / 40), d / 80) }
        if s != tuned { setTuned(s) }
    }
    func setTuned(_ s: Station?) {
        let same = s == tuned
        if !same { peek = s; tuned = s; flash = nil }
        syncBand()
        playTask?.cancel()
        markRows()
        guard let s else { hush(); describe(); return }
        if on, !paused, live != s.id, demoHome == nil || s == demoHome { // tuning the same station again must not reload its stream, and the tour's sway only passes through
            playTask = Task { try? await Task.sleep(for: .milliseconds(300)); if !Task.isCancelled { play(s) } }
        }
        syncArt(); describe()
    }

    /* ---------- playback ---------- */
    func play(_ s: Station) {
        playTask?.cancel()
        live = s.id
        sync.pickup.off(8)
        if heardS?.id != s.id { left() }
        songStop(); listenStop()
        player.play(s.url)
        RadioBrowser.click(s.id)
        describe()
    }
    func hush() { live = nil; sync.pickup.off(paused ? 1.5 : 8); songStop(); listenStop(); player.hush() }
    private func sounded(_ st: Player.Status) {
        switch st {
        case .playing:
            guard !paused, let s = live.flatMap({ byId[$0] }) else { return }
            if heardS != s { listenStop(); heardS = s; heardMs = 0; heardAll = 0 }
            if heardT == nil { heardT = Date() }
            songStart(s)
            sync.pickup.on(s)
            countPlay(s)
        case .loading: listenHold()
        case .failed, .lost: live = nil; sync.pickup.off(0); songStop(); listenStop()
        case .idle: listenHold()
        }
    }
    /* listening counts only while sound comes out; it feeds the suggestions, here on the phone */
    private func listenHold() { if let t = heardT { heardMs += Date().timeIntervalSince(t); heardT = nil } }
    func listenStop() { listenHold(); if let s = heardS { learn { $0.heard(s, self.heardMs) } }; heardS = nil; heardMs = 0; heardAll = 0; stay = nil }
    /* ---------- right now ---------- */
    private var heardSec: Double { heardAll + heardMs + (heardT.map { Date().timeIntervalSince($0) } ?? 0) }
    func momentGo(_ fast: Bool = false) {
        let now = Date(), next = momentAt.addingTimeInterval(20)
        momentDue = min(momentDue, fast || next < now ? now : next)
    }
    /* you moved on. passing over stations isn't leaving one, so it has to have sounded for 3 s; and the tags you tuned aren't to blame, since you're still looking among them */
    private func left() {
        let sec = heardSec
        guard let z = stay, z.s == heardS, !z.good, sec >= 3, sec < 20, !isSaved(z.s) else { return }
        moment.out.insert(z.s.id); moment.like(z.s, -2, not: z.not); momentGo(true)
    }
    private func tick() {
        if let s = heardS {
            if stay?.s != s { stay = Stay(s: s, not: Set(pick.tags.map(\.key))) }
            let sec = heardSec, n = sec < 20 ? 0 : 1 + Int(sec / 60), had = stay?.n ?? 0
            if n > had { keepPlayed(byId[s.id] ?? s); moment.like(s, Double(min(10, n - had))); stay?.n = n; momentGo() }
            if let g = song, g.id == s.id, Date().timeIntervalSince(g.at) >= 20 {
                if songSeen?.at != g.at { songSeen = (at: g.at, genre: false); momentGo() } // the card follows a song without a genre too
                if g.g > 0, songSeen?.genre == false { songSeen?.genre = true; moment.song(g.g, nil, 2); momentGo() }
            }
        }
        if Date() >= momentDue { browse.follow() }
    }
    /* from 20 s on, a station is one you heard */
    private func keepPlayed(_ s: Station) {
        guard s.lat.isFinite else { return }
        let rest = played.filter { $0.s.id != s.id }
        played = Array(([Heard(s: s, t: Date())] + rest).prefix(30))
        Store.set("played", played)
    }
    /* twenty seconds on a station is a play. one you've left by then isn't */
    private func countPlay(_ s: Station) {
        guard countS != s.id else { return }
        countTask?.cancel(); countS = s.id
        countTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(20))
            guard !Task.isCancelled, let r = self else { return }
            r.countS = nil
            if r.live == s.id, !r.paused, r.player.state == .playing { await Plays.count(s.id) }
        }
    }
    func listenFlush() { guard let s = heardS else { return }; listenHold(); if heardMs >= 20 { let m = heardMs; heardAll += m; heardMs = 0; learn { $0.heard(s, m) } }; if player.state == .playing { heardT = Date() } }

    func powerUp() {
        touchedAt = Date()
        guard !on else { return }
        on = true
        player.activate(); tones.start()
        if let t = tuned, !paused { play(t); sendWave(true) }
        describe()
    }
    func togglePause() {
        pops += 1
        if !on { powerUp(); return }
        tones.click()
        paused.toggle()
        if paused { playTask?.cancel(); hush() } else if let t = tuned { play(t) }
        sendWave(!paused)
        setTuned(tuned)
    }
    /* the round play buttons: the first tap wakes the radio, and the deck peeks up to show there's more */
    func playButton() {
        guard !on else { togglePause(); return }
        pops += 1; tones.click(); powerUp()
        if paused { paused = false; setTuned(tuned) }
        hintDeck()
    }
    private func remotePlay() { if !on { powerUp() } else if paused { togglePause() } else if let t = tuned, player.state != .playing { play(t) } }
    private func mediaStep(_ d: Int) {
        guard !list.isEmpty else { return }
        if UIApplication.shared.applicationState == .active { bandStep(d); return }
        powerUp(); halt() // in the background there are no frames to glide through: jump straight there
        let i = idxAt(Double(tuned.flatMap(list.firstIndex(of:)) ?? idxAt(pos)) + Double(d))
        pos = Double(i); lastIdx = i
        paused = false
        setTuned(list[i]); playTask?.cancel(); play(list[i])
    }
    func hiss(_ level: Double, _ frac: Double) {
        guard on, !paused else { return }
        tones.pad(Float(level), bright: Float(min(1, abs(frac) * 2) * level))
        player.volume(Float(max(0, 1 - level * 0.85)))
    }
    func hissOff() { tones.pad(0); player.volume(1) }
    func sendWave(_ out: Bool) {
        guard !still, mode == .map, !stations.isEmpty else { return }
        let t = Date()
        wave = (t, out)
        Task { try? await Task.sleep(for: .milliseconds(out ? 1650 : 950)); if wave?.t0 == t { wave = nil } }
    }

    /* the lock screen: with a song the station takes the second line, since ios shows only two */
    func describe() {
        guard let s = tuned else { player.describe(title: nil); return }
        let g = songOf(s), tag = s.tags.indices.first { !htSet.contains(Tag(f: s.kinds[$0], v: s.tags[$0])) }.map { Txt.title(s.tags[$0]) }
        let land = Facet.land(s.country), full = [s.place, land].filter { !$0.isEmpty }.joined(separator: " · "), place = full.count > 32 && !land.isEmpty ? land : full // a long region would push the country off the line
        let own = !g.isEmpty && artT == g ? art : nil
        if own == nil { lockDraw(s) }
        player.describe(title: g.isEmpty ? s.name : g, artist: g.isEmpty ? (place.isEmpty ? "Welle" : place) : s.name, album: tag ?? "Welle — world radio", art: own ?? lockArt)
    }
    /* without a song's cover it shows the station's own: the land around it. until that's drawn the last one stays, so stepping through stations never flashes the logo */
    private func lockDraw(_ s: Station) {
        guard land != nil else { return }
        let dark = theme == .dark || theme == .auto && UIScreen.main.traitCollection.userInterfaceStyle == .dark, k = "\(s.id) \(worldV) \(dark)"
        guard k != lockKey else { return }
        lockKey = k; lockTask?.cancel()
        let w = world
        lockTask = Task {
            try? await Task.sleep(for: .milliseconds(120)) // passing stations aren't worth a picture
            guard !Task.isCancelled else { return }
            let img = await Task.detached(priority: .userInitiated) { LockCover.image(Covers.draw(.spot(s), small: false, w), dark: dark) }.value
            guard !Task.isCancelled else { return }
            lockArt = img; describe()
        }
    }

    /* ---------- the line under the name ---------- */
    struct Line: Equatable { var lead = "", strong = "", rest = "" }
    var line: Line {
        if let flash { return Line(rest: flash) }
        guard let s = tuned else { return Line(rest: stations.isEmpty ? "Drag the scale to tune" : "Between stations") }
        if peeking, let p = peek { return Line(lead: "Needle on ", strong: p.name) }
        if on, !paused, live == nil || live == s.id {
            if player.state == .failed { return Line(rest: "This stream won’t play here. Try the next one.") }
            if player.state == .lost { return Line(rest: "Signal lost. This stream is offline or blocked.") }
        }
        let g = songOf(s)
        if !g.isEmpty { return Line(strong: g, rest: s.country.isEmpty ? "" : " · " + s.land) }
        if mode == .tags { return Line(rest: sub(s)) }
        return Line(rest: [s.place, s.land, s.codec.isEmpty ? "" : s.codec + (s.bitrate > 0 ? " \(s.bitrate) kbps" : ""), paused ? "paused" : ""].filter { !$0.isEmpty }.joined(separator: " · "))
    }
    /* place · country · first tag, as in every list */
    func sub(_ s: Station) -> String {
        let t = s.tags.indices.first { !htSet.contains(Tag(f: s.kinds[$0], v: s.tags[$0])) }.map { Txt.title(s.tags[$0]) } ?? ""
        return [s.place, s.land, t].filter { !$0.isEmpty }.joined(separator: " · ")
    }
    var playing: Bool { on && !paused && tuned != nil }

    /* ---------- the lock ---------- */
    func setLock(_ v: Bool) {
        guard v != locked, !(v && mode == .tags) else { return }
        if !v, peeking { // unlocking with the needle on another station tunes to it (the button reads tune)
            let s = list[idxAt(pos)]
            locked = false; commit(s); lastIdx = idxAt(pos)
            say("Station unlocked · tuned to \(s.name)")
            return
        }
        tones.click()
        if v { locked = true; peek = tuned } else if let i = tuned.flatMap(list.firstIndex(of:)) { halt(); locked = false; peek = tuned; pos = Double(i); lastIdx = i }
        else { let s = list.isEmpty ? nil : list[idxAt(pos)]; locked = false; if let s, s != tuned { setTuned(s) }; peek = tuned } // what's playing has left the scale: the needle's station takes over
        syncBand()
        say(v ? "Station locked · browse the scale freely" : "Station unlocked · the scale tunes again")
    }
    private func say(_ m: String) {
        tell(m)
        flash = m
        flashTask?.cancel()
        flashTask = Task { try? await Task.sleep(for: .seconds(1.8)); if !Task.isCancelled { flash = nil } }
    }
    func commit(_ s: Station) { powerUp(); tones.save(); if s != tuned { setTuned(s) }; peek = s }

    /* ---------- switching view ---------- */
    func setMode(_ m: Mode) {
        guard m != mode else { return }
        browse.leaveSearch(); endGhosts()
        halt(); endEase()
        mode = m; Store.set("mode", m)
        if m == .tags { // browse opens with the page in view, and lock belongs to the scale
            if deckL > 0 { setLevel(0, quiet: true) }
            if locked { locked = false; if tuned != nil { peek = tuned } }
        } else if let t = tuned { cx = t.x + Geo.near(t.x, cx); cy = t.y; clamp(); saveView() }
        rebuild()
        browse.open()
        syncArt()
        if let t = tuned { setTuned(t) }
        if m == .map { easeIn() }
    }

    func learn(_ f: (inout Taste) -> Void) { seed(); f(&taste); taste.trim(); Store.set("taste", taste) }
    func seed() { guard unseeded, !stations.isEmpty else { return }; unseeded = false; for z in saved.prefix(40) { taste.like(byId[z.id] ?? z, 5) } }
}
