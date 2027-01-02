import SwiftUI
import CoreLocation

/* a place by the time it is there. a land with several hours is held to one of them by its longitudes or a state. the same places as DAWN in the web app */
struct Dawn: Hashable {
    let land: String, zone: String, city: String
    var lons: ClosedRange<Double>? = nil
    var state: String? = nil

    static let all: [Dawn] = [
        Dawn(land: "New Zealand", zone: "Pacific/Auckland", city: "Auckland", lons: 165...180),
        Dawn(land: "Australia", zone: "Australia/Sydney", city: "Sydney", lons: 145...154),
        Dawn(land: "Japan", zone: "Asia/Tokyo", city: "Tokyo"),
        Dawn(land: "Philippines", zone: "Asia/Manila", city: "Manila"),
        Dawn(land: "Thailand", zone: "Asia/Bangkok", city: "Bangkok"),
        Dawn(land: "India", zone: "Asia/Kolkata", city: "Mumbai"),
        Dawn(land: "United Arab Emirates", zone: "Asia/Dubai", city: "Dubai"),
        Dawn(land: "Turkey", zone: "Europe/Istanbul", city: "Istanbul"),
        Dawn(land: "Türkiye", zone: "Europe/Istanbul", city: "Istanbul"),
        Dawn(land: "Greece", zone: "Europe/Athens", city: "Athens"),
        Dawn(land: "South Africa", zone: "Africa/Johannesburg", city: "Johannesburg"),
        Dawn(land: "Italy", zone: "Europe/Rome", city: "Rome"),
        Dawn(land: "France", zone: "Europe/Paris", city: "Paris", lons: (-5)...10),
        Dawn(land: "Germany", zone: "Europe/Berlin", city: "Berlin"),
        Dawn(land: "Spain", zone: "Europe/Madrid", city: "Madrid", lons: (-10)...5),
        Dawn(land: "United Kingdom", zone: "Europe/London", city: "London"),
        Dawn(land: "Portugal", zone: "Europe/Lisbon", city: "Lisbon", lons: (-18)...(-6)),
        Dawn(land: "Senegal", zone: "Africa/Dakar", city: "Dakar"),
        Dawn(land: "Brazil", zone: "America/Sao_Paulo", city: "São Paulo", lons: (-53)...(-34)),
        Dawn(land: "Argentina", zone: "America/Argentina/Buenos_Aires", city: "Buenos Aires"),
        Dawn(land: "Chile", zone: "America/Santiago", city: "Santiago", lons: (-76)...(-66)),
        Dawn(land: "United States", zone: "America/New_York", city: "New York City", state: "New York"),
        Dawn(land: "Colombia", zone: "America/Bogota", city: "Bogotá"),
        Dawn(land: "Peru", zone: "America/Lima", city: "Lima"),
        Dawn(land: "Mexico", zone: "America/Mexico_City", city: "Mexico City", lons: (-104)...(-90)),
        Dawn(land: "United States", zone: "America/Los_Angeles", city: "Los Angeles", state: "California"),
        Dawn(land: "United States", zone: "Pacific/Honolulu", city: "Honolulu", state: "Hawaii"),
    ]
    /* minutes into its day */
    func minutes(_ now: Date = Date()) -> Int? {
        guard let z = TimeZone(identifier: zone) else { return nil }
        var c = Calendar(identifier: .gregorian)
        c.timeZone = z
        let d = c.dateComponents([.hour, .minute], from: now)
        return (d.hour ?? 0) * 60 + (d.minute ?? 0)
    }
    func hour(_ now: Date) -> Int { (minutes(now) ?? 0) / 60 }
    func clock(_ now: Date) -> String {
        let f = DateFormatter()
        f.timeZone = TimeZone(identifier: zone)
        f.dateStyle = .none; f.timeStyle = .short
        return f.string(from: now)
    }
    func title(_ now: Date = Date()) -> String {
        let h = hour(now)
        let part = h < 5 || h >= 22 ? "Night" : h < 12 ? "Morning" : h < 18 ? "Afternoon" : "Evening"
        let the = land.hasPrefix("United") || land.hasPrefix("Phil") ? "the " : ""
        return part + " in " + (state ?? the + land)
    }
    func has(_ s: Station) -> Bool {
        guard s.land == land else { return false }
        if let state { return s.state == state }
        if let lons { return !s.approx && lons.contains(s.lon) }
        return true
    }
}

/* browse: what there is to hear, on one page. your lists, the search and a shelf for each kind of tag. a tap turns the scale into that tag, worldwide.
   the page is drawn when it opens and then stays put: a tap only draws the shelves of tags around it again, and tuning only moves the orange disc from cover to cover. four blocks follow what you do (follow) */
@MainActor @Observable final class Browse {
    enum Tab: String, Codable, CaseIterable {
        case all, mine, songs, stations, genre, mood, era, topic, lang, country, region
        var name: String {
            switch self {
            case .all: "All"; case .mine: "My stations"; case .songs: "Songs"; case .stations: "Stations"; case .genre: "Genres"; case .mood: "Moods"
            case .era: "Decades"; case .topic: "Topics"; case .lang: "Languages"; case .country: "Countries"; case .region: "Regions"
            }
        }
        var facet: Facet? { Facet(rawValue: rawValue) }
    }
    enum Lists: String {
        case popular, trending, near, me, you, mine, songs, played, dawn, rising
        var name: String {
            switch self {
            case .popular: "Popular"; case .trending: "Trending"; case .near: "Nearby"; case .me: "Near you"; case .you: "For you"; case .mine: "My stations"; case .songs: "Songs"; case .played: "Last heard"; case .dawn: "Morning"; case .rising: "Trending by genre"
            }
        }
    }
    enum Place { case ask, asking, on, denied }

    struct Card: Identifiable { let pick: Pick; var count: Int; var name: String?; var pic: Pick?; var id: String { pick.key } }
    struct Section { let f: Facet; var total = 0; var cards: [Card] = [] }
    struct Page { var tiles: [CoverOf] = [], played: [Station] = [], you: [Station] = [], dawn: [Station] = [], like = "", feat: Card?, lands = "", kin: [Card] = [], popular: [Station] = [], trending: [Station] = [], rising = 0, heard: Song?, alike: [Station] = [], land = "", air: [Card] = [], mixes: [Mix] = [], theme: Theme?, themed: [Card] = [], up: [Rising] = [], order: [Facet] = [] }
    struct Found { var tags: [(tag: Tag, count: Int)] = [], stations: [Station] = [], far: [Station] = [], state: Far = .none; enum Far { case none, asking, done, failed } }

    @ObservationIgnored weak var radio: Radio!
    var tab: Tab = { let t = Store.get("tagTab", Tab.all); return t == .region ? .all : t }()
    var st: Lists = .popular       // which list the stations chip shows
    var starOnly = false           // Songs shows only the starred ones
    var page = Page()
    var secs: [Facet: Section] = [:]
    var found = Found()
    var searching = false
    var pulling = false            // a finger is on it
    var leaving = false            // the sheet is on its way out
    var pull: CGFloat = 0          // the results pulled down from their top, to put the search away like a sheet
    var picked = false             // something plays from this search: Cancel reads Done, as there's nothing left to cancel but the music
    var query = ""
    var typed = false              // since the box was tapped: until then every recent search shows
    var geo: Place = .ask
    /* a swipe from one chip to the next: a still of the page you leave, and beside it the next one, drawn for real. both follow the finger */
    struct Turn { let was: Tab, dir: CGFloat, y: CGFloat, w: CGFloat, pic: UIView? }
    var turn: Turn?
    var turnX: CGFloat = 0
    var turned = false             // let go far enough: it's on its way in
    @ObservationIgnored private var turnN = 0
    var opened = 0                 // the page comes in afresh once for each
    private var rarePool: [Rare]?  // asked for once a visit, when the card comes near
    var dawn: Dawn?                // the place Morning in … shows, kept for the visit
    var riseG = ""                 // the genre chosen under Trending by genre, kept for the visit
    var rareAt = ""                // the one the card shows
    @ObservationIgnored private var rareBusy = false
    @ObservationIgnored var here: (x: Double, y: Double)?
    @ObservationIgnored let where_ = Whereabouts()
    @ObservationIgnored var sig = ""
    @ObservationIgnored var homeN = 0
    @ObservationIgnored var farHits: [String: [Station]] = [:]
    @ObservationIgnored var farTask: Task<Void, Never>?
    @ObservationIgnored var findTask: Task<Void, Never>?
    @ObservationIgnored var moreTask: Task<Void, Never>?
    @ObservationIgnored var lateTask: Task<Void, Never>?
    @ObservationIgnored var tapped: Facet?   // the shelf under the finger
    @ObservationIgnored var scroll = ScrollGrip()
    @ObservationIgnored var sheet = ScrollGrip() // the results have a page of their own
    @ObservationIgnored private var mixed = false // a tag was tuned from the search: the shelves behind it wait
    @ObservationIgnored private var leaveN = 0
    static let shelfH: CGFloat = 26 + 36 + 10 + 4 + 148 + 8 + 20 + 18 + 4

    var term: String { Txt.norm(query.trimmingCharacters(in: .whitespacesAndNewlines)) }
    var seg: Lists? { switch tab { case .stations: st; case .mine: .mine; case .songs: .songs; default: nil } }
    var isList: Bool { searching || seg != nil }

    /* ---------- when to draw ---------- */
    func open() { turnStop(); sig = ""; refresh(); if radio.mode == .tags { scroll.top(); opened += 1 } } // always from the top
    func stale() { sig = ""; refresh() }
    /* drawn again only when the tags themselves change, never for the few stations a tuned filter fetches */
    func refresh() {
        guard radio.mode == .tags, !radio.stations.isEmpty else { return }
        if searching { find(); return }
        home()
    }
    @discardableResult private func home() -> Bool {
        if seg != nil { return false } // lists are read straight from the radio
        let n = radio.stations.count
        if abs(Double(n - homeN)) > Double(homeN) * 0.3 { homeN = n }
        let s = "\(tab.rawValue)|\(homeN)|\(radio.hiddenTags.count)|\(radio.tuned != nil)"
        if s == sig { return false }
        sig = s
        draw()
        return true
    }
    private func draw() {
        let r = radio!, S = r.stations
        if let f = tab.facet { fill([f]); return }
        let by = Tags.counts(S, hidden: r.htSet)
        func vals(_ f: Facet) -> [(v: String, c: Int)] { by[f]!.ranked.filter { $0.c > 1 && !Words.generic.contains($0.v) } }
        var p = Page(), seen = Set<String>()
        func add(_ o: Pick) { if p.tiles.count < 6, !seen.contains(o.key), S.contains(where: { o.fits($0) }) { seen.insert(o.key); p.tiles.append(.pick(o)) } }
        if !r.listing(.saved, "").isEmpty { p.tiles.append(.mine) }
        r.lately.prefix(3).forEach(add)
        r.sels.prefix(2).forEach(add)
        r.seed()
        let kinds: [Facet] = [.genre, .mood, .country, .era, .lang, .topic], my = Dictionary(uniqueKeysWithValues: kinds.map { ($0, r.taste.tops($0, by[$0]!, S.count)) })
        var likes: [(t: Tag, n: Double, i: Int)] = []
        for f in kinds { for v in my[f]!.prefix(3) { let t = Tag(f: f, v: v); likes.append((t: t, n: r.taste.liked(t.key), i: likes.count)) } }
        let mine: [Tag] = likes.sorted { a, b in a.n != b.n ? a.n > b.n : a.i < b.i }.map { $0.t }
        for t in mine { add(Pick(t.f, t.v)) } // what you like, most first
        for i in 0..<3 { for f in [Facet.genre, .country, .mood] { let v = vals(f); if i < v.count { add(Pick(f, v[i].v)) } } } // a first visit starts on the biggest ones
        p.played = lastHeard()
        p.you = forYou(by)
        var with: [(t: Tag, n: Double, i: Int)] = []
        for f in [Facet.mood, .era, .country] { for v in my[f]!.prefix(3) { let t = Tag(f: f, v: v); with.append((t: t, n: r.taste.liked(t.key), i: with.count)) } }
        with.sort { a, b in a.n != b.n ? a.n > b.n : a.i < b.i }
        var partners: [Tag] = with.map { $0.t } // the ones you like, then the biggest
        for f in [Facet.mood, .era] { for z in vals(f).prefix(4) { partners.append(Tag(f: f, v: z.v)) } }
        p.mixes = Tags.mixes(S, genres: Array(my[.genre]!.prefix(5)), partners: partners)
        if let z = Tags.theme(day: Int(Date().timeIntervalSince1970 / 86400), by) {
            p.theme = z.at
            p.themed = z.on.map { Card(pick: Pick($0.t.f, $0.t.v), count: $0.c) }
        }
        nearKin(&p, by)
        if dawn.map({ stations(in: $0).count < 2 }) ?? true { dawn = morning() }
        p.dawn = dawn.map { stations(in: $0) } ?? []
        p.popular = Array(pool(.popular).prefix(16))
        let up = trend
        p.trending = Array(up.prefix(14)); p.rising = min(100, up.count)
        p.up = Tags.rising(up, mine: my[.genre]!, hidden: r.htSet)
        if !p.up.contains(where: { $0.g == riseG }) { riseG = p.up.first?.g ?? "" }
        lastSong(&p)
        p.land = r.tuned?.country ?? ""
        p.air = onAir(p.land)
        let fav = Set(r.taste.o), kindsInOrder: [Facet] = [.mood, .genre, .era, .country, .region, .lang, .topic]
        func liked(_ f: Facet) -> Bool { fav.contains(f == .region ? .country : f) }
        p.order = kindsInOrder.filter(liked) + kindsInOrder.filter { !liked($0) } // the kinds you picked in onboarding come first
        page = p
        fill(p.order)
        recount()
        r.momentDue = .distantFuture; r.momentAt = Date()
    }

    /* ---------- morning in …: a place where it's morning as you look, and its most played stations ---------- */
    private func stations(in d: Dawn) -> [Station] { Array(radio.stations.lazy.filter { d.has($0) }.prefix(100)) }
    private func enough(_ d: Dawn) -> Bool { stations(in: d).count >= 4 }
    /* one where it's 6:00 to 10:30, at random, else the closest to eight */
    private func morning() -> Dawn? {
        var l: [(d: Dawn, m: Int)] = []
        for d in Dawn.all { if let m = d.minutes() { l.append((d: d, m: m)) } }
        let now = l.filter { $0.m >= 360 && $0.m < 630 }.shuffled()
        if let z = now.first(where: { enough($0.d) }) { return z.d }
        let near = l.sorted { abs($0.m - 480) < abs($1.m - 480) }
        return near.first { enough($0.d) }?.d
    }
    /* another goes on east, to where the day is at least an hour and a half further */
    func nextDawn() {
        guard let here = dawn, let at = here.minutes() else { return }
        var l: [(d: Dawn, on: Int)] = []
        for d in Dawn.all {
            guard let m = d.minutes() else { continue }
            let on = (m - at + 1440) % 1440
            if on >= 90 { l.append((d: d, on: on)) }
        }
        l.sort { $0.on < $1.on }
        guard let z = l.first(where: { enough($0.d) }) else { return }
        radio.tones.tick(); radio.touchedAt = Date()
        withAnimation(.easeOut(duration: radio.still ? 0.2 : 0.5)) { dawn = z.d; page.dawn = stations(in: z.d) }
    }

    /* ---------- the four blocks that follow what you do ---------- */
    enum Live { case played, you, song, kin }
    /* saved ones are in my stations already */
    private func lastHeard() -> [Station] {
        let r = radio!, l = r.played.compactMap { r.byId[$0.s.id] }
        return l.filter { r.on_.contains($0.id) && !r.savedIDs.contains($0.id) }
    }
    private func forYou(_ by: [Facet: Tally]) -> [Station] {
        let r = radio!, n = r.stations.count
        func some(_ f: Facet) -> Bool { !r.taste.tops(f, by[f]!, n).isEmpty }
        let tagged = [Facet.genre, .mood, .era, .topic].contains(where: some), mine = tagged || some(.country) || some(.lang)
        let here = r.scope?.key.hasPrefix("you:") == true ? nil : r.tuned
        return r.taste.forYou(r.stations, saved: r.savedIDs, hidden: r.htSet, mine: mine, tagged: tagged, moment: r.moment, here: here)
    }
    /* the genre picked, else the strongest right now, else one of your top three by day, else the one playing, else the biggest */
    private func nearKin(_ p: inout Page, _ by: [Facet: Tally]) {
        let r = radio!, S = r.stations, g = r.taste.tops(.genre, by[.genre]!, S.count), day = Int(Date().timeIntervalSince1970 / 86400)
        let now = r.moment.top(by[.genre]!, S.count, hidden: r.htSet)
        let mine: String? = g.isEmpty ? nil : g[day % min(3, g.count)]
        let playing: String? = r.tuned.flatMap { r.groupOf[$0.id] }.map { r.groups[$0].t }.flatMap { $0.isEmpty ? nil : $0 }
        let big: String? = by[.genre]!.ranked.first { $0.c > 1 && !Words.generic.contains($0.v) }?.v
        guard let g0 = r.pick[.genre].first ?? now ?? mine ?? playing ?? big else { return }
        let k = Tags.kin(g0, S, hidden: r.htSet).prefix(13).map { Card(pick: Pick(Facet.kind($0.v), $0.v), count: $0.c) }
        if k.count > 2 { p.like = Txt.title(g0); p.feat = k[0]; p.lands = lands(k[0].pick); p.kin = Array(k.dropFirst()) }
    }
    /* the last song you kept that leads somewhere. one you just starred leads until a newer song comes on */
    private func lastSong(_ p: inout Page) {
        let r = radio!
        var l = Array(r.songs.prefix(20))
        if let z = r.moment.star, let x = r.songs.first(where: { $0.key == z.key }), x.f == 1 {
            let newer = l.first.map { $0.key != x.key && $0.t > z.at } ?? false
            if !newer { l.insert(x, at: 0) }
        }
        for x in l {
            let a = Tags.like(x, src: r.byId[x.s], r.stations, saved: r.savedIDs, hidden: r.htSet)
            if a.count > 2 { p.heard = x; p.alike = a; return }
        }
    }
    @ObservationIgnored private var lastTap: (at: Live, t: Date)?
    /* drawn again while you look, one card fading into the next where it stands. nothing moves under the finger: they wait while you touch or scroll, and one you just tapped in waits 10 s.
       a block that wasn't there comes in the next time the page is drawn, so nothing is pushed down. false: it's still due */
    func follow() {
        let r = radio!, now = Date()
        guard r.mode == .tags, r.stage == .live, r.active, !isList, tab == .all, turn == nil, !leaving, !sig.isEmpty, !r.stations.isEmpty else { return }
        guard r.menu == nil, r.settings.isEmpty, r.sharing == nil, !r.fingerDown, now.timeIntervalSince(r.touchedAt) > 1.2 else { return }
        func waits(_ b: Live) -> Bool { if let z = lastTap, z.at == b { return now.timeIntervalSince(z.t) < 10 }; return false }
        let by = Tags.counts(r.stations, hidden: r.htSet)
        var p = page
        if !p.played.isEmpty, !waits(.played) {
            var l = lastHeard()
            if let t = r.tuned, l.contains(t), let i = p.played.prefix(14).firstIndex(of: t) { l.removeAll { $0 == t }; l.insert(t, at: min(i, l.count)) } // the one playing keeps its place until the page is drawn again
            p.played = l
        }
        if p.you.count > 4, !waits(.you) {
            var l = forYou(by)
            if l.count > 4 {
                if let t = r.tuned, let i = p.you.prefix(14).firstIndex(of: t) { l.removeAll { $0 == t }; l.insert(t, at: min(i, l.count)) } // the one playing keeps its place
                p.you = Array(l.prefix(100))
            }
        }
        if p.heard != nil, !waits(.song) { lastSong(&p) }
        if p.feat != nil, !waits(.kin) { nearKin(&p, by) }
        withAnimation(.easeOut(duration: r.still ? 0.2 : 0.5)) { page = p; recount() }
        r.momentAt = now
        let later = waits(.played) || waits(.you) || waits(.song) || waits(.kin)
        r.momentDue = later ? now.addingTimeInterval(2) : .distantFuture
    }
    /* the genres of the tuned station's country. it follows the needle to another country */
    private func onAir(_ c: String) -> [Card] {
        guard !c.isEmpty else { return [] }
        return Tags.counts(radio.stations, Pick(.country, c), hidden: radio.htSet)[.genre]!.ranked.filter { $0.c > 1 && !Words.generic.contains($0.v) }.prefix(12)
            .map { Card(pick: Pick([.genre: [$0.v], .country: [c]]), count: $0.c, name: Txt.title($0.v), pic: Pick(.genre, $0.v)) }
    }
    func landNow() {
        guard radio.mode == .tags, !sig.isEmpty, tab == .all, let c = radio.tuned?.country, c != page.land else { return }
        page.land = c; page.air = onAir(c)
    }
    private func lands(_ o: Pick) -> String {
        var m = Tally()
        for s in radio.stations where !s.country.isEmpty && o.fits(s) { m.add(s.country) }
        return m.ranked.prefix(3).map { Facet.land($0.v) }.joined(separator: ", ")
    }

    /* a kind of tag, in the tuned mix: the picked one first, then the ones you like, then what would leave something. a shelf on the all page, a grid on its own */
    private func fill(_ fs: [Facet]) {
        let r = radio!, some = !r.pick.isEmpty, all = tab == .all, by = Tags.counts(r.stations, r.pick, hidden: r.htSet), wide = all ? some ? Tags.counts(r.stations, hidden: r.htSet) : by : [:]
        for f in fs {
            if f == .region, r.pick[.country].isEmpty { secs[f] = nil; continue }
            var vs = by[f]!.ranked.filter { $0.c > (some ? 0 : 1) && !Words.generic.contains($0.v) }
            let lit = r.pick[f]
            for v in lit.reversed() { let i = vs.firstIndex { $0.v == v }; let z = i.map { vs.remove(at: $0) } ?? (v: v, c: 0); vs.insert(z, at: 0) }
            if all {
                let t = r.taste.tops(f, wide[f]!, r.stations.count).filter { !lit.contains($0) }.prefix(4).compactMap { v in vs.first { $0.v == v } }
                vs.removeAll { z in t.contains { $0.v == z.v } }
                vs.insert(contentsOf: t, at: lit.count)
            }
            secs[f] = Section(f: f, total: vs.count, cards: vs.prefix(all ? 14 : 120).map { Card(pick: Pick(f, $0.v), count: $0.c) })
        }
    }
    /* what each tag would leave, on every cover and row. one that would leave nothing shows its own count, because a tap starts over with it */
    private func recount() {
        let r = radio!, m = Tags.counts(r.stations, r.pick, hidden: r.htSet), a = r.pick.isEmpty ? m : Tags.counts(r.stations, hidden: r.htSet)
        func n(_ t: Tag) -> Int { let c = m[t.f]![t.v] ?? 0; return c > 0 ? c : a[t.f]![t.v] ?? 0 }
        func again(_ c: Card) -> Card { var c = c; let t = c.pick.tags; if t.count == 1 { c.count = n(t[0]) }; return c }
        for f in secs.keys { secs[f]!.cards = secs[f]!.cards.map(again) }
        page.kin = page.kin.map(again)
        page.themed = page.themed.map(again)
        found.tags = found.tags.map { ($0.tag, n($0.tag)) }
    }
    /* the mix changed: the shelf under the finger stays as it is, the others are drawn again around it, and what you tapped doesn't move */
    func tuned() {
        guard radio.mode == .tags, !radio.stations.isEmpty else { return }
        defer { tapped = nil }
        if searching { mixed = true; recount(); return } // the page waits behind the results (behind)
        if isList { recount(); return }
        if tab == .region, radio.pick[.country].isEmpty { go(.country, quiet: true); return }
        let fs = tab == .all ? page.order : tab.facet.map { [$0] } ?? [], keep = tapped, above = keep.flatMap(fs.firstIndex(of:)).map { Array(fs[..<$0]) } ?? []
        func up() -> Int { above.filter { !(secs[$0]?.cards.isEmpty ?? true) }.count }
        let was = up()
        fill(fs.filter { $0 != keep })
        recount()
        if up() != was { scroll.shift(CGFloat(up() - was) * Browse.shelfH) }
    }

    /* ---------- chips ---------- */
    var tabs: [Tab] { Tab.allCases.filter { $0 != .region || !radio.pick[.country].isEmpty } }
    func go(_ t: Tab, quiet: Bool = false) {
        turnStop()
        guard t != tab else { return }
        if !quiet { radio.tones.click(); radio.touchedAt = Date() }
        radio.endGhosts()
        tab = t; starOnly = false
        if t != .region { Store.set("tagTab", t) }
        sig = ""; scroll.top()
        radio.halt(); refresh(); opened += 1
        if t == .stations, st == .me, geo == .ask, where_.allowed { locate(quiet: true) }
    }
    /* the chip that's lit: while a swipe is under way, still the one it began on */
    var chip: Tab { if let t = turn, !turned { return t.was }; return tab }
    var aside: CGFloat { turn.map { turnX + $0.dir * $0.w } ?? 0 } // where the page that comes in is
    /* let go short of a third and it slides back, just as it was */
    func swiped(_ s: Swipe, _ x: CGFloat, _ v: CGFloat, _ w: CGFloat) {
        switch s {
        case .began:
            turnStop() // still sliding: it lands, and this one starts from there
            let d = x < 0 ? 1 : -1, all = tabs
            guard !searching, radio.mode == .tags, !radio.stations.isEmpty, let i = all.firstIndex(of: tab), all.indices.contains(i + d) else { return }
            let y = scroll.y
            turn = Turn(was: tab, dir: CGFloat(d), y: y, w: w, pic: scroll.still)
            turnX = 0; turned = false; radio.touchedAt = Date()
            tab = all[i + d]; sig = ""
            scroll.place(min(52, y)) // the header holds still: a page that was scrolled gets one that starts under the chips
            refresh()
        case .moved:
            guard let t = turn, !turned else { return }
            turnX = t.dir > 0 ? max(-t.w, min(0, x)) : min(t.w, max(0, x))
        case .ended, .cancelled:
            guard let t = turn, !turned else { return }
            let far = -turnX * t.dir, fast = -v * t.dir
            turned = s == .ended && (fast > 0.4 || (fast > -0.4 && far > t.w * 0.35))
            if turned {
                scroll.free(); radio.tones.click(); radio.endGhosts(); starOnly = false
                if tab != .region { Store.set("tagTab", tab) }
                if tab == .stations, st == .me, geo == .ask, where_.allowed { locate(quiet: true) }
            }
            if radio.still { turnDone(); return }
            withAnimation(.welle(0.26)) { turnX = turned ? -t.dir * t.w : 0 }
            let n = turnN
            Task { try? await Task.sleep(for: .milliseconds(280)); if n == turnN { turnDone() } }
        }
    }
    private func turnDone() {
        guard turn != nil else { return }
        if turned { turnStop(); return }
        turnBack()
        turnN += 1; let n = turnN
        Task { try? await Task.sleep(for: .milliseconds(100)); if n == turnN { turnStop() } } // the still covers the page while it's drawn again
    }
    private func turnBack() {
        guard let t = turn, !turned, tab != t.was else { return }
        tab = t.was; sig = ""; scroll.place(t.y); refresh()
    }
    /* at once, without the slide */
    func turnStop() {
        guard turn != nil else { return }
        turnBack(); turnN += 1
        turn = nil; turned = false; turnX = 0; scroll.free()
    }
    func show(_ l: Lists) {
        guard l != st || tab != .stations else { return }
        st = l
        if tab != .stations { go(.stations) } else { radio.tones.click(); scroll.top() }
        if l == .me, geo == .ask, where_.allowed { locate(quiet: true) } // allowed before: find you without asking again
    }

    func showStarred(_ on: Bool) {
        guard on != starOnly else { return }
        starOnly = on; radio.tones.click(); scroll.top()
    }

    /* ---------- one rule for every cover ----------
       a tag of another kind narrows what's tuned, one of the same kind takes its place, and a lit one goes. a mix nothing plays starts over with the tag you tapped */
    func tap(_ t: Tag, shelf: Facet? = nil) {
        let r = radio!, lit = r.pick.has(t), was = r.paused
        var o = r.pick
        if lit { o[t.f] = o[t.f].filter { $0 != t.v } } else { o[t.f] = [t.v] }
        if t.f == .country, !o[.region].isEmpty { // a region belongs to its country
            let c = Set(o[.country]), ok = Set(r.stations.filter { c.contains($0.country) }.map(\.state))
            o[.region] = c.isEmpty ? [] : o[.region].filter(ok.contains)
        }
        if !lit, !r.stations.contains(where: { o.fits($0) }) { o = Pick(t.f, t.v) }
        if !lit { picked = true; r.moment.like(t.f, t.v, 4); r.momentGo(true) }
        if shelf == nil, let f = page.feat, f.pick.has(t) || page.kin.contains(where: { $0.pick.has(t) }) { lastTap = (at: .kin, t: Date()) }
        r.tones.click(); r.touchedAt = Date()
        tapped = shelf
        if o.isEmpty { r.setScope(nil) } else { r.setScope(.pick, key: o.key, label: o.label, pick: o) }
        moreTask?.cancel(); lateTask?.cancel()
        if !o.isEmpty {
            moreTask = Task { try? await Task.sleep(for: .milliseconds(700)); if !Task.isCancelled { r.more(o, quiet: true) } } // the rest of its stations once the tapping pauses
            lateTask = Task { try? await Task.sleep(for: .seconds(4)); if !Task.isCancelled, r.scope?.kind == .pick, r.pick.key == o.key { keep(o) } } // lately keeps only what you stay with
        }
        if !lit { wake(was) }
    }
    private func wake(_ was: Bool) { if !radio.on { radio.powerUp() } else if was, radio.paused { radio.togglePause() } }
    private func keep(_ o: Pick) {
        radio.lately = Array(([o] + radio.lately.filter { $0.key != o.key }).prefix(8)); Store.set("lately", radio.lately)
        radio.learn { $0.like(o, 4) }
    }
    func isNow(_ c: CoverOf) -> Bool {
        switch c {
        case .mine: return radio.scope?.kind == .saved
        case .spot(let s): return radio.tuned == s
        case .pick(let o): let t = o.tags; return t.count == 1 ? radio.pick.has(t[0]) : radio.scope?.kind == .pick && radio.pick.key == o.key
        }
    }
    /* my stations and ready-made mixes tune as they are; lit, a tap lets go of them */
    func tuneCard(_ c: CoverOf) {
        let r = radio!, was = r.paused
        r.tones.click()
        switch c {
        case .mine: if isNow(c) { r.setScope(nil); return }; r.tuneSaved()
        case .pick(let o): if r.scope?.kind == .pick, r.pick.key == o.key { r.setScope(nil); return }; r.moment.like(o, 4); r.momentGo(true); keep(o); r.tune(o)
        case .spot: return
        }
        wake(was)
    }
    func tapCard(_ c: CoverOf, shelf: Facet? = nil) {
        if case .pick(let o) = c, o.tags.count == 1 { tap(o.tags[0], shelf: shelf) } else { tuneCard(c) }
    }
    func holdCard(_ c: CoverOf) { if case .pick(let o) = c { radio.cardMenu(o) } }
    /* a station's card: a tap tunes the scale to its list, as from the list itself; on the one playing it pauses */
    func tapStation(_ s: Station, _ l: Lists) {
        if l == .you { lastTap = (at: .you, t: Date()) }
        if l == .played { lastTap = (at: .played, t: Date()) }
        if radio.tuned == s { radio.togglePause(); return }
        radio.tones.click()
        let p = pool(l), label = l == .dawn ? dawn?.title() ?? l.name : l == .rising ? "Trending " + Txt.title(riseG) : l.name
        radio.playFrom(s, .list, key: l.rawValue + ":" + p.map(\.id).joined(separator: ","), label: label)
    }

    /* a chip under Trending by genre changes its rows and nothing else */
    func showRise(_ g: String) {
        guard g != riseG else { return }
        radio.tones.click(); radio.touchedAt = Date()
        withAnimation(.easeOut(duration: radio.still ? 0.2 : 0.3)) { riseG = g }
    }

    /* because you heard: its song was removed, here or on another device */
    func heardGone() { if let x = page.heard, !radio.songs.contains(where: { $0.key == x.key }) { stale() } }
    func tapAlike(_ s: Station) {
        guard let x = page.heard else { return }
        lastTap = (at: .song, t: Date())
        if radio.tuned == s { radio.togglePause(); return }
        radio.tones.click()
        radio.playFrom(s, .list, key: "song:" + page.alike.map(\.id).joined(separator: ","), label: "Like \(x.b)")
    }

    /* ---------- rarely heard: one at a time, from the rest of radio browser. they join the map only once you play one ---------- */
    var rares: [Rare]? { rarePool.map { l in let no = Set(radio.hidden.map(\.id)); return l.filter { !no.contains($0.s.id) } } } // nil: not here yet
    var rare: Rare? { let l = rares ?? []; return l.first { $0.s.id == rareAt } ?? l.first }
    func fetchRare() {
        guard rarePool == nil, !rareBusy else { return }
        rareBusy = true
        Task {
            let l = await RadioBrowser.rare(), mine = radio.savedIDs
            rarePool = l.filter { !mine.contains($0.s.id) }.shuffled()
            rareAt = rare?.s.id ?? ""; rareBusy = false
        }
    }
    func tapRare() {
        guard let z = rare else { return }
        if radio.tuned == z.s { radio.togglePause(); return }
        radio.tones.click(); playRare(z.s)
    }
    /* while one plays, the next one plays too, like a turn of the dial */
    func nextRare() {
        guard let l = rares, let z = rare, let i = l.firstIndex(where: { $0.s.id == z.s.id }) else { return }
        let n = l[(i + 1) % l.count].s, sounds = radio.tuned == z.s && radio.playing
        radio.tones.tick(); radio.touchedAt = Date()
        rareAt = n.id
        if sounds { playRare(n) }
    }
    func holdRare() { if let z = rare { radio.add([z.s]); radio.openMenu(radio.byId[z.s.id] ?? z.s) } }
    private func playRare(_ s: Station) {
        let l = (rares ?? []).map(\.s)
        radio.add(l)
        radio.playFrom(s, .list, key: "rare:" + l.map(\.id).joined(separator: ","), label: "Rarely heard")
    }
    /* the card follows the scale along its list, so it always shows the one playing */
    func followRare() { if let t = radio.tuned, t.id != rareAt, let sc = radio.scope, sc.kind == .list, sc.key.hasPrefix("rare:"), sc.ids.contains(t.id) { rareAt = t.id } }

    /* ---------- lists ---------- */
    /* what a list shows is what tunes */
    func pool(_ l: Lists) -> [Station] {
        switch l {
        case .popular: return Array(radio.stations.prefix(100))
        case .trending: return Array(trend.prefix(100))
        case .near: let c = radio.tuned.map { ($0.x, $0.y) } ?? (Geo.wrap(radio.cx), radio.cy); return near(c.0, c.1)
        case .me: return here.map { near($0.x, $0.y) } ?? []
        case .you: return page.you
        case .mine: return radio.listing(.saved, "")
        case .songs: return []
        case .played: return page.played
        case .dawn: return page.dawn
        case .rising: return page.up.first { $0.g == riseG }?.list ?? []
        }
    }
    private var trend: [Station] { radio.stations.enumerated().filter { $0.element.clicktrend > 0 }.sorted { $0.element.clicktrend != $1.element.clicktrend ? $0.element.clicktrend > $1.element.clicktrend : $0.offset < $1.offset }.map(\.element) }
    private func near(_ x: Double, _ y: Double) -> [Station] {
        let l = cos((90 - y * 180) * .pi / 180), cl = l == 0 ? 1 : l
        return radio.stations.filter { !$0.approx }.map { s -> (Double, Station) in let dx = (s.x - x) * cl, dy = (s.y - y) / 2; return (dx * dx + dy * dy, s) }.sorted { $0.0 < $1.0 }.prefix(100).map(\.1)
    }
    var listOn: Bool { guard let sc = radio.scope, let seg else { return false }; return seg == .mine ? sc.kind == .saved : sc.kind == .list && sc.key.hasPrefix(seg.rawValue + ":") }
    func playList() {
        guard let l = seg else { return }
        if listOn { radio.togglePause(); return }
        let was = radio.paused
        if l == .mine { radio.tuneSaved() } else {
            let p = pool(l)
            radio.setScope(.list, key: l.rawValue + ":" + p.map(\.id).joined(separator: ","), label: l.name, at: l == .me ? here : nil) // near you: start on the closest
        }
        wake(was)
    }
    /* a list narrowed by what you typed. tapping one tunes the whole list, or just the matches when the search reaches past it */
    func rows(_ l: Lists, _ ws: [String]) -> [Station] {
        if ws.isEmpty { return pool(l) }
        let all = l == .popular ? radio.stations : l == .trending ? trend : pool(l)
        return Array(all.lazy.filter { Browse.hit($0.hay, ws) }.prefix(100))
    }
    func pickRow(_ s: Station, _ l: Lists, _ shown: [Station]) {
        let p = pool(l)
        radio.playFrom(s, .list, key: l.rawValue + ":" + (p.contains(s) ? p : shown).map(\.id).joined(separator: ","), label: l.name)
    }
    func head(_ l: Lists) -> String { switch l { case .popular: "Most played first"; case .trending: "Rising now"; case .me: "Closest to you"; default: radio.tuned != nil ? "Closest to this station" : "Closest to the map centre" } }

    func locate(quiet: Bool = false) {
        guard geo != .asking else { return }
        geo = .asking
        where_.find { [weak self] a in
            guard let self else { return }
            switch a {
            case .at(let c): here = ((c.longitude + 180) / 360, (90 - c.latitude) / 180); geo = .on
            case .denied: geo = .denied; if !quiet { radio.tell("Location is off for Welle · Nearby still lists stations near this one") }
            case .failed: geo = .ask; if !quiet { radio.tell("Couldn’t find your location · try again") }
            }
        }
    }

    /* ---------- search ---------- */
    var words: [String] { term.split(separator: " ").map(String.init) }
    nonisolated static func hit(_ hay: String, _ ws: [String]) -> Bool { ws.allSatisfy { w in has(hay, w) } }
    /* byte by byte: thousands of names go by on every keystroke */
    nonisolated static func has(_ hay: String, _ w: String) -> Bool {
        var h = hay, n = w
        return h.withUTF8 { a in n.withUTF8 { b in
            if b.isEmpty { return true }
            if a.count < b.count { return false }
            let f = b[0]
            outer: for i in 0...(a.count - b.count) where a[i] == f { for j in 1..<max(1, b.count) where a[i + j] != b[j] { continue outer }; return true }
            return false
        } }
    }
    func enterSearch() {
        typed = false
        if leaving { still(); return } // tapped again on its way out: it stays
        guard !searching else { return }
        turnStop()
        searching = true; picked = false; mixed = false; found = Found(); scroll.top()
    }
    func leaveSearch() {
        guard searching else { return }
        behind(); still()
        searching = false; query = ""; farTask?.cancel(); radio.hideKeyboard(); refresh()
    }
    private func still() { leaveN += 1; leaving = false; pulling = false; pull = 0 }
    /* the results are a sheet over the page. the first 50 points bring the box and the header back to their places, then the sheet follows the finger alone */
    var lift: CGFloat { searching ? min(50, pull) - 50 : 0 }
    var sink: CGFloat { searching ? max(0, pull - 50) : 0 }
    var glide: Animation? { pulling || radio.still ? nil : .welle }
    func pulled(_ d: CGFloat, _ v: CGFloat, _ end: Bool) {
        guard searching, !leaving else { return }
        if !end { if !pulling { behind(); pulling = true }; pull = d; return }
        if (d > 90 && v > -0.2) || (d > 30 && v > 0.4) { radio.tones.click(); closeSearch() } else { pulling = false; pull = 0 }
    }
    /* the way out: the sheet slides off the page, and only then is the search over */
    func closeSearch() {
        guard searching, !leaving else { return }
        guard radio.mode == .tags, !radio.still else { leaveSearch(); return }
        radio.hideKeyboard(); behind()
        leaveN += 1; let n = leaveN
        leaving = true; pulling = false; pull = radio.roofH + 60
        Task { try? await Task.sleep(for: .milliseconds(320)); if n == leaveN { leaveSearch() } }
    }
    /* what you tuned from the search changed the shelves: put them right before the page shows */
    private func behind() {
        guard radio.mode == .tags, !radio.stations.isEmpty else { return }
        if tab == .region, radio.pick[.country].isEmpty { tab = .country; sig = "" }
        if !home(), mixed, seg == nil { fill(tab == .all ? page.order : tab.facet.map { [$0] } ?? []); recount() }
        mixed = false
    }
    func typing() {
        if !query.isEmpty { typed = true; if !searching { searching = true; picked = false } }
        findTask?.cancel()
        findTask = Task { try? await Task.sleep(for: .milliseconds(80)); if !Task.isCancelled { find(); sheet.top() } }
    }
    func find() {
        let t = term
        guard searching, seg == nil, !t.isEmpty else { found = Found(); farTask?.cancel(); return }
        let r = radio!, ws = words, all = Tags.counts(r.stations, hidden: r.htSet), m = r.pick.isEmpty ? all : Tags.counts(r.stations, r.pick, hidden: r.htSet)
        var f = Found(), hits: [(Tag, Int, Int)] = []
        for k in Facet.allCases {
            for (v, c) in all[k]!.ranked where c > 0 {
                let l = Txt.norm(k.label(v))
                if Browse.has(l, t) || (k == .country && Browse.has(Txt.norm(v), t)) { // a country is found by its formal name too
                    let n = m[k]![v] ?? 0
                    hits.append((Tag(f: k, v: v), n > 0 ? n : c, l.hasPrefix(t) ? 0 : 1)) // the count is what a tap leaves
                }
            }
        }
        f.tags = hits.enumerated().sorted { let a = $0.element, b = $1.element; return a.2 != b.2 ? a.2 < b.2 : a.1 != b.1 ? a.1 > b.1 : $0.offset < $1.offset }.prefix(5).map { ($0.element.0, $0.element.1) }
        f.stations = Array(r.stations.lazy.filter { Browse.hit($0.hay, ws) }.prefix(100))
        found = f
        /* the rest of radio browser: this phone holds only the most played, so a search also asks the whole catalogue and adds what it finds below. a station found there joins the map once you pick it */
        farTask?.cancel()
        guard t.count > 1 else { return }
        if let h = farHits[t] { land(h, ok: true); return }
        found.state = .asking
        let raw = query.trimmingCharacters(in: .whitespacesAndNewlines)
        farTask = Task {
            try? await Task.sleep(for: .milliseconds(400)) // wait for a pause in the typing
            guard !Task.isCancelled else { return }
            let a = await RadioBrowser.far(raw, countries: Array(Set(r.all.map(\.country))))
            guard !Task.isCancelled, term == t else { return }
            let l = RadioBrowser.uniq(RadioBrowser.settle(a.list, r.all, known: r.byId))
            if a.ok { farHits[t] = l }
            land(l, ok: a.ok)
        }
    }
    private func land(_ l: [Station], ok: Bool) {
        let no = Set(found.stations.map(\.id) + radio.hidden.map(\.id)), keys = Set(found.stations.flatMap { [RadioBrowser.twin($0), RadioBrowser.namesake($0)] })
        found.far = Array(l.filter { !no.contains($0.id) && !keys.contains(RadioBrowser.twin($0)) }.prefix(100))
        for s in found.far { s.call(radio.names[s.id]) }
        found.state = ok || !found.far.isEmpty ? .done : .failed
    }
    /* the scale tunes to everything the search shows. a station picked from a search counts, and so do the words that led to it when they name a tag */
    func pickFound(_ s: Station) {
        let shown = found.stations + found.far, q = query.trimmingCharacters(in: .whitespacesAndNewlines), t = term, ws = Set([t] + words)
        remember()
        radio.add(shown)
        let named = Tags.counts(radio.stations, hidden: radio.htSet).flatMap { f, l in l.items.filter { ws.contains(Txt.norm(f.label($0.v))) }.map { Tag(f: f, v: $0.v) } }
        radio.learn { x in for n in named { x.like(n.f, n.v, 4) }; x.like(radio.byId[s.id] ?? s, 3) }
        radio.playFrom(s, .list, key: "search:" + shown.map(\.id).joined(separator: ","), label: "“\(q)”")
    }
    func holdFound(_ s: Station) { radio.add([s]); radio.openMenu(radio.byId[s.id] ?? s) }
    func remember() {
        let t = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard t.count > 1, seg != .songs else { return }
        radio.recent = Array(([t] + radio.recent.filter { Txt.norm($0) != Txt.norm(t) }).prefix(8)); Store.set("recent", radio.recent)
    }
    /* on focus all of them; while typing the few that match */
    var recents: [String] {
        guard searching, seg != .songs else { return [] }
        let t = term
        return t.isEmpty || !typed ? radio.recent.filter { Txt.norm($0) != t } : Array(radio.recent.filter { let n = Txt.norm($0); return n != t && n.contains(t) }.prefix(3))
    }
    func setRecent(_ l: [String]) { radio.recent = l; Store.set("recent", l) }
}
