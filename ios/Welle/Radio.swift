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

/* the seven filter dimensions, mirroring web FACETS */
enum Facet { case genre, mood, era, topic, language, country, region }

/* matches web .toast: ink background pill, fades after 4.5s, optional undo action */
struct Toast {
    let text: String
    var undo: (() -> Void)?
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
    var deckOpen: Bool = Store.get("deck", false) { didSet { Store.set("deck", deckOpen); if !deckOpen { deckListOpen = false } } }
    var deckListOpen: Bool = false
    private var deckPeeked: Bool = Store.get("deckSeen", false)

    /* ---------- onboarding: shown once before the tour, matches web needOnb / openOnb ---------- */
    var showOnboarding: Bool = false
    @ObservationIgnored private var onboarded: Bool = Store.get("onboarded", false)

    func maybeOnboarding() {
        guard !onboarded, !tourSeen, !stations.isEmpty else { return }
        showOnboarding = true
    }

    func finishOnboarding(genre: [String], topic: [String], mood: [String], era: [String], language: [String], country: [String]) {
        onboarded = true
        Store.set("onboarded", true)
        showOnboarding = false
        // apply picks as filter + save to My stations, then tune
        let f = SavedFilter(genre: genre, mood: mood, era: era, topic: topic, language: language, country: country)
        let hasAny = !genre.isEmpty || !mood.isEmpty || !era.isEmpty || !topic.isEmpty || !language.isEmpty || !country.isEmpty
        if hasAny {
            if !savedFilters.contains(where: { $0 == f }) {
                savedFilters.insert(f, at: 0)
                Store.set("sels", savedFilters)
            }
            applyFilter(f)
        }
        // start tour after a brief delay (matches web: startTour('auto') after onboarding closes)
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            guard !self.tourSeen else { return }
            self.showTour = true
        }
    }

    func skipOnboarding() {
        onboarded = true
        Store.set("onboarded", true)
        showOnboarding = false
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 500_000_000)
            guard !self.tourSeen else { return }
            self.showTour = true
        }
    }

    /* ---------- tour: matches web maybeTour / store.get('toured') ---------- */
    var showTour: Bool = false
    @ObservationIgnored private var tourSeen: Bool = Store.get("toured", false)

    func maybeTour() {
        guard !tourSeen, !showOnboarding else { return }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard !self.tourSeen && !self.showSheet && !self.showOnboarding else { return }
            self.showTour = true
        }
    }

    func dismissTour() {
        tourSeen = true
        Store.set("toured", true)
        showTour = false
    }

    func retakeTour() {
        tourSeen = false
        showTour = true
    }

    /* ---------- what's new: shown once per release to returning users (matches web maybeNews / NEWS) ---------- */
    private static let NEWS_VERSION: Int = 1
    var showNews: Bool = false

    func maybeNews() {
        guard tourSeen, !showOnboarding else { return }
        guard Store.get("news", 0) < Self.NEWS_VERSION else { return }
        Store.set("news", Self.NEWS_VERSION)
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            guard self.tourSeen && !self.showSheet && !self.showOnboarding && !self.showTour else { return }
            self.showNews = true
        }
    }

    func dismissNews() { showNews = false }

    /* ---------- view mode ---------- */
    var tagMode: Bool = Store.get("mode", false) { didSet { Store.set("mode", tagMode) } }

    /* ---------- sheet ---------- */
    var showSheet = false { didSet { if showSheet { deckListOpen = false } } }
    var openToSettings = false

    /* ---------- toast ---------- */
    private(set) var toast: Toast?
    @ObservationIgnored private var toastTask: Task<Void, Never>?

    /* ---------- filter (multi-select per facet, matches web pick[f] = string[]) ---------- */
    private(set) var filterGenre: [String] = []
    private(set) var filterMood: [String] = []
    private(set) var filterEra: [String] = []
    private(set) var filterTopic: [String] = []
    private(set) var filterLanguage: [String] = []
    private(set) var filterCountry: [String] = []
    private(set) var filterRegion: [String] = []

    /* saved filters: a filter combo kept in My stations (matches web sels[]) */
    struct SavedFilter: Codable, Equatable {
        var genre: [String] = []; var mood: [String] = []; var era: [String] = []
        var topic: [String] = []; var language: [String] = []; var country: [String] = []
        var region: [String] = []
    }
    private(set) var savedFilters: [SavedFilter] = Store.get("sels", [SavedFilter]())

    var filterActive: Bool {
        !filterGenre.isEmpty || !filterMood.isEmpty || !filterEra.isEmpty || !filterTopic.isEmpty
        || !filterLanguage.isEmpty || !filterCountry.isEmpty || !filterRegion.isEmpty
    }

    var currentSavedFilter: SavedFilter {
        SavedFilter(genre: filterGenre, mood: filterMood, era: filterEra, topic: filterTopic,
                    language: filterLanguage, country: filterCountry, region: filterRegion)
    }
    var isCurrentFilterSaved: Bool {
        let cur = currentSavedFilter; return savedFilters.contains { $0 == cur }
    }

    var filterDescription: String { Self.describeFilter(currentSavedFilter) }

    static func describeFilter(_ f: SavedFilter) -> String {
        func facetLabel(_ vals: [String], _ name: String, capitalize: Bool) -> String? {
            guard !vals.isEmpty else { return nil }
            if vals.count == 1 { return capitalize ? vals[0].capitalized : vals[0] }
            return "\(vals.count) \(name.lowercased())s"
        }
        let parts: [String?] = [
            facetLabel(f.genre, "Genre", capitalize: true),
            facetLabel(f.mood, "Mood", capitalize: true),
            facetLabel(f.era, "Era", capitalize: true),
            facetLabel(f.topic, "Topic", capitalize: true),
            facetLabel(f.language, "Language", capitalize: true),
            facetLabel(f.country, "Country", capitalize: false),
            facetLabel(f.region, "Region", capitalize: false),
        ]
        return parts.compactMap { $0 }.joined(separator: " · ")
    }

    /* ---------- recent searches ---------- */
    private(set) var recentSearches: [String] = Store.get("recent", [String]())

    func addRecentSearch(_ term: String) {
        let t = term.trimmingCharacters(in: .whitespaces)
        guard t.count >= 2 else { return }
        let norm = t.lowercased()
        recentSearches = [t] + recentSearches.filter { $0.lowercased() != norm }
        if recentSearches.count > 8 { recentSearches = Array(recentSearches.prefix(8)) }
        Store.set("recent", recentSearches)
    }

    func removeRecentSearch(_ term: String) {
        recentSearches.removeAll { $0 == term }
        Store.set("recent", recentSearches)
    }

    func clearRecentSearches() {
        recentSearches = []
        Store.set("recent", recentSearches)
    }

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
        let firstLoad = stations.isEmpty
        stations = arr
        status = arr.count.formatted() + " stations"
        rebuildBand()
        settleTuned()
        if firstLoad {
            maybeOnboarding()
            if onboarded { maybeTour() }
            if !tourSeen { Store.set("news", Self.NEWS_VERSION) } // pre-mark new users so they won't see old news
            maybeNews()
        }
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
        var s = dist <= Self.tuneRadius ? best : nil
        // many stations share one point (a city's centre): keep the one already under the needle
        if let found = s, let cur = tuned, found.x == cur.x, found.y == cur.y, stations.contains(cur) { s = cur }
        if s != tuned { setTuned(s) }
    }

    private func rebuildBand() {
        guard !stations.isEmpty, k > 0 else { return }
        let hw = mapSize.width / 2 / k, hh = mapSize.height / k
        var v = stations.filter {
            abs($0.x - cam.x) <= hw && abs($0.y - cam.y) <= hh && matchesAllFilters($0)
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
    /* toggle one value: add if absent, remove if present (matches web setPick) */
    func toggleFilter(_ facet: Facet, value: String) {
        switch facet {
        case .genre:
            if filterGenre.contains(value) { filterGenre.removeAll { $0 == value } }
            else { filterGenre.append(value) }
        case .mood:
            if filterMood.contains(value) { filterMood.removeAll { $0 == value } }
            else { filterMood.append(value) }
        case .era:
            if filterEra.contains(value) { filterEra.removeAll { $0 == value } }
            else { filterEra.append(value) }
        case .topic:
            if filterTopic.contains(value) { filterTopic.removeAll { $0 == value } }
            else { filterTopic.append(value) }
        case .language:
            if filterLanguage.contains(value) { filterLanguage.removeAll { $0 == value } }
            else { filterLanguage.append(value) }
        case .country:
            if filterCountry.contains(value) { filterCountry.removeAll { $0 == value }; filterRegion = [] }
            else { filterCountry = [value]; filterRegion = [] }
        case .region:
            if filterRegion.contains(value) { filterRegion.removeAll { $0 == value } }
            else { filterRegion.append(value) }
        }
        rebuildBand(); settleTuned()
    }

    /* set exactly one value for a facet (matches web tapTag from tiles — exclusive select) */
    func setFacetValue(_ facet: Facet, value: String) {
        switch facet {
        case .genre:    filterGenre = filterGenre.contains(value) ? [] : [value]
        case .mood:     filterMood = filterMood.contains(value) ? [] : [value]
        case .era:      filterEra = filterEra.contains(value) ? [] : [value]
        case .topic:    filterTopic = filterTopic.contains(value) ? [] : [value]
        case .language: filterLanguage = filterLanguage.contains(value) ? [] : [value]
        case .country:  filterCountry = filterCountry.contains(value) ? [] : [value]; filterRegion = []
        case .region:   filterRegion = filterRegion.contains(value) ? [] : [value]
        }
        rebuildBand(); settleTuned()
    }

    /* clear one facet (matches web setPick(f, null)) */
    func clearFacet(_ facet: Facet) {
        switch facet {
        case .genre:    filterGenre = []
        case .mood:     filterMood = []
        case .era:      filterEra = []
        case .topic:    filterTopic = []
        case .language: filterLanguage = []
        case .country:  filterCountry = []; filterRegion = []
        case .region:   filterRegion = []
        }
        rebuildBand(); settleTuned()
    }

    /* set a single value (used from search results) */
    func setFilter(_ facet: Facet, to value: String?) {
        guard let value else { clearFacet(facet); return }
        switch facet {
        case .genre:    filterGenre = [value]
        case .mood:     filterMood = [value]
        case .era:      filterEra = [value]
        case .topic:    filterTopic = [value]
        case .language: filterLanguage = [value]
        case .country:  filterCountry = [value]; filterRegion = []
        case .region:   filterRegion = [value]
        }
        rebuildBand(); settleTuned()
    }

    func clearFilter() {
        filterGenre = []; filterMood = []; filterEra = []; filterTopic = []
        filterLanguage = []; filterCountry = []; filterRegion = []
        rebuildBand(); settleTuned()
    }

    /* apply a saved filter — matches web tunePick */
    func applyFilter(_ f: SavedFilter) {
        filterGenre = f.genre; filterMood = f.mood; filterEra = f.era; filterTopic = f.topic
        filterLanguage = f.language; filterCountry = f.country; filterRegion = f.region
        rebuildBand(); settleTuned()
    }

    func toggleSavedFilter() {
        let cur = currentSavedFilter
        let label = filterDescription
        if let i = savedFilters.firstIndex(where: { $0 == cur }) {
            let removed = savedFilters.remove(at: i)
            Store.set("sels", savedFilters)
            showToast("Removed \(label) from My stations") { [weak self] in
                self?.savedFilters.insert(removed, at: i)
                Store.set("sels", self?.savedFilters ?? [])
            }
        } else {
            savedFilters.insert(cur, at: 0)
            Store.set("sels", savedFilters)
            showToast("Saved \(label) to My stations")
        }
    }

    func removeSavedFilter(_ f: SavedFilter) {
        savedFilters.removeAll { $0 == f }
        Store.set("sels", savedFilters)
    }

    func matchesSavedFilter(_ s: Station, f: SavedFilter) -> Bool {
        !hiddenIDs.contains(s.id)
        && (f.genre.isEmpty || s.tags.contains { f.genre.contains($0) })
        && (f.mood.isEmpty || s.tags.contains { f.mood.contains($0) })
        && (f.era.isEmpty || s.tags.contains { f.era.contains($0) })
        && (f.topic.isEmpty || s.tags.contains { f.topic.contains($0) })
        && (f.language.isEmpty || s.langs.contains { f.language.contains($0) })
        && (f.country.isEmpty || f.country.contains(s.country))
        && (f.region.isEmpty || f.region.contains(s.state))
    }

    private func matchesAllFilters(_ s: Station) -> Bool {
        !hiddenIDs.contains(s.id)
        && (filterGenre.isEmpty || s.tags.contains { filterGenre.contains($0) })
        && (filterMood.isEmpty || s.tags.contains { filterMood.contains($0) })
        && (filterEra.isEmpty || s.tags.contains { filterEra.contains($0) })
        && (filterTopic.isEmpty || s.tags.contains { filterTopic.contains($0) })
        && (filterLanguage.isEmpty || s.langs.contains { filterLanguage.contains($0) })
        && (filterCountry.isEmpty || filterCountry.contains(s.country))
        && (filterRegion.isEmpty || filterRegion.contains(s.state))
    }

    /* available values per facet, cross-filtered (matches web facetCounts):
       counts stations matching all OTHER filters, so each count shows how many would remain */
    private func matchesExcluding(_ s: Station, facet: Facet) -> Bool {
        guard !hiddenIDs.contains(s.id) else { return false }
        if facet != .genre    && !filterGenre.isEmpty    && !s.tags.contains(where: { filterGenre.contains($0) })    { return false }
        if facet != .mood     && !filterMood.isEmpty     && !s.tags.contains(where: { filterMood.contains($0) })     { return false }
        if facet != .era      && !filterEra.isEmpty      && !s.tags.contains(where: { filterEra.contains($0) })      { return false }
        if facet != .topic    && !filterTopic.isEmpty    && !s.tags.contains(where: { filterTopic.contains($0) })    { return false }
        if facet != .language && !filterLanguage.isEmpty && !s.langs.contains(where: { filterLanguage.contains($0) }) { return false }
        if facet != .country  && !filterCountry.isEmpty  && !filterCountry.contains(s.country)  { return false }
        if facet != .region   && !filterRegion.isEmpty   && !filterRegion.contains(s.state)      { return false }
        return true
    }

    var topGenres: [(String, Int)] {
        var c: [String: Int] = [:]
        for s in stations where matchesExcluding(s, facet: .genre) {
            for t in s.tags where Station.kindOf(t) == "genre" { c[t, default: 0] += 1 }
        }
        for v in filterGenre where c[v] == nil { c[v] = 0 }
        return c.sorted { $0.value > $1.value }.prefix(60).map { ($0.key, $0.value) }
    }
    var topMoods: [(String, Int)] {
        var c: [String: Int] = [:]
        for s in stations where matchesExcluding(s, facet: .mood) {
            for t in s.tags where Station.kindOf(t) == "mood" { c[t, default: 0] += 1 }
        }
        for v in filterMood where c[v] == nil { c[v] = 0 }
        return c.sorted { $0.value > $1.value }.prefix(40).map { ($0.key, $0.value) }
    }
    var topEras: [(String, Int)] {
        var c: [String: Int] = [:]
        for s in stations where matchesExcluding(s, facet: .era) {
            for t in s.tags where Station.kindOf(t) == "era" { c[t, default: 0] += 1 }
        }
        for v in filterEra where c[v] == nil { c[v] = 0 }
        return c.sorted { $0.value > $1.value }.prefix(20).map { ($0.key, $0.value) }
    }
    var topTopics: [(String, Int)] {
        var c: [String: Int] = [:]
        for s in stations where matchesExcluding(s, facet: .topic) {
            for t in s.tags where Station.kindOf(t) == "topic" { c[t, default: 0] += 1 }
        }
        for v in filterTopic where c[v] == nil { c[v] = 0 }
        return c.sorted { $0.value > $1.value }.prefix(40).map { ($0.key, $0.value) }
    }
    var topLanguages: [(String, Int)] {
        var c: [String: Int] = [:]
        for s in stations where matchesExcluding(s, facet: .language) {
            for l in s.langs where !l.isEmpty { c[l, default: 0] += 1 }
        }
        for v in filterLanguage where c[v] == nil { c[v] = 0 }
        return c.sorted { $0.value > $1.value }.prefix(60).map { ($0.key, $0.value) }
    }
    var topCountries: [(String, Int)] {
        var c: [String: Int] = [:]
        for s in stations where matchesExcluding(s, facet: .country) && !s.country.isEmpty { c[s.country, default: 0] += 1 }
        for v in filterCountry where c[v] == nil { c[v] = 0 }
        return c.sorted { $0.value > $1.value }.prefix(80).map { ($0.key, $0.value) }
    }
    var topRegions: [(String, Int)] {
        var c: [String: Int] = [:]
        for s in stations where matchesExcluding(s, facet: .region) && !s.state.isEmpty && s.state != s.country {
            if !filterCountry.isEmpty && !filterCountry.contains(s.country) { continue }
            c[s.state, default: 0] += 1
        }
        for v in filterRegion where c[v] == nil { c[v] = 0 }
        return c.sorted { $0.value > $1.value }.prefix(60).map { ($0.key, $0.value) }
    }
    var filteredCount: Int { stations.filter { matchesAllFilters($0) }.count }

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
            showToast("Station unlocked")
            if on, !paused, let t = tuned { player.play(t) }
        } else {
            guard tuned != nil else { return }
            locked = true; lockedStation = tuned
            tones.click(); thud.impactOccurred()
            showToast("Station locked · drag the scale to browse")
        }
    }

    /* when needle is on a different station: tap "Tune" to switch there and unlock */
    func tuneLocked() {
        guard locked, let t = tuned, t != lockedStation else { return }
        locked = false; lockedStation = nil
        tones.click()
        showToast("Tuned to \(displayName(for: t))")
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
        if let i = saved.firstIndex(of: t) {
            saved.remove(at: i); tones.unsave()
            Store.set("saved", saved)
            showToast("Removed from My stations") { [weak self] in
                guard let self else { return }
                self.saved.insert(t, at: min(i, self.saved.count))
                Store.set("saved", self.saved)
            }
        } else {
            saved.insert(t, at: 0); tones.save(); thud.impactOccurred()
            Store.set("saved", saved)
            showToast("Added to My stations") { [weak self] in
                guard let self else { return }
                self.saved.removeAll { $0 == t }
                Store.set("saved", self.saved)
            }
        }
    }
    func removeSaved(_ s: Station) {
        saved.removeAll { $0 == s }
        Store.set("saved", saved)
    }
    func toggleSaved(for s: Station) {
        if let i = saved.firstIndex(of: s) {
            saved.remove(at: i); tones.unsave()
            Store.set("saved", saved)
            showToast("Removed from My stations") { [weak self] in
                guard let self else { return }
                self.saved.insert(s, at: min(i, self.saved.count))
                Store.set("saved", self.saved)
            }
        } else {
            saved.insert(s, at: 0); tones.save(); thud.impactOccurred()
            Store.set("saved", saved)
            showToast("Added to My stations") { [weak self] in
                guard let self else { return }
                self.saved.removeAll { $0 == s }
                Store.set("saved", self.saved)
            }
        }
    }

    /* ---------- personalisation ---------- */
    func hide(_ s: Station) {
        let id = s.id
        hiddenIDs.insert(id); rebuildBand()
        showToast("Hidden \(displayName(for: s))") { [weak self] in
            self?.hiddenIDs.remove(id)
            self?.rebuildBand()
        }
    }
    func unhide(_ id: String) { hiddenIDs.remove(id) }
    func unhideAll() { hiddenIDs.removeAll() }
    func rename(_ s: Station, to name: String) {
        let old = renames[s.id]
        let id = s.id
        if name.isEmpty || name == s.name {
            renames.removeValue(forKey: id)
        } else {
            renames[id] = name
            showToast("Renamed to \(name)") { [weak self] in
                guard let self else { return }
                if let old { self.renames[id] = old } else { self.renames.removeValue(forKey: id) }
            }
        }
    }

    /* ---------- toast ---------- */
    func showToast(_ text: String, undo: (() -> Void)? = nil) {
        toastTask?.cancel()
        toast = Toast(text: text, undo: undo)
        toastTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(4.5))
            guard !Task.isCancelled else { return }
            self?.toast = nil
        }
    }
    func dismissToast() { toastTask?.cancel(); toastTask = nil; toast = nil }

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
        let i = idx(pos + offset / spacing(base))
        target = i; kick()
        // web: locked tap tunes the station under the needle while staying locked
        if locked, i < list.count {
            let s = list[i]
            if s != lockedStation {
                tuned = s; lockedStation = s
                if on, !paused { player.play(s) }
                showToast("Tuned to \(displayName(for: s)) · still locked")
            } else {
                showToast("\(displayName(for: s)) is playing · drag the scale to browse")
            }
        }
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
