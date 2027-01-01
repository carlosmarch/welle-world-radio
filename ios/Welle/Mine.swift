import SwiftUI
import UIKit
import CoreLocation

/* a short line at the bottom, sometimes with undo. stay: it waits until it's told to go. tail: its last words, which stay whole when the rest is cut. act: the button, when it isn't undo */
struct Toast: Identifiable { let id = UUID(); let text: String; var undo: (() -> Void)?; var stay = false, tail: String?, act = "Undo" }

/* the bottom menu, for stations, tags, filters, songs and covers */
struct MenuCard: Identifiable { let id = UUID(); let title: String, sub: String; var items: [MenuItem]; var rename: Station? }
struct MenuItem: Identifiable {
    enum Mark { case none, icon(String), save(Bool), star(Bool) }
    let id = UUID(); let label: String
    var mark: Mark = .none, warn = false, url: URL?, keep = false // keep: the menu stays up (rename)
    let act: () -> Void
}
struct ShareItem: Identifiable { let id = UUID(); let title: String, text: String }
enum SettingsPage: Hashable { case settings, hidden, tags, sync, scan; var title: String { switch self { case .settings: "Settings"; case .hidden: "Hidden stations"; case .tags: "Hidden tags"; case .sync: "Sync"; case .scan: "Scan the code" } } }

func count(_ n: Int, _ one: String = "station") -> String { "\(n.formatted()) \(one)\(n == 1 ? "" : "s")" }

extension Radio {
    /* ---------- toasts ---------- */
    func tell(_ t: String, tail: String? = nil, stay: Bool = false, act: String = "Undo", undo: (() -> Void)? = nil) {
        toastTask?.cancel()
        withAnimation(.easeOut(duration: 0.2)) { toast = Toast(text: t, undo: undo, stay: stay, tail: tail, act: act) }
        guard !stay else { return }
        toastTask = Task {
            try? await Task.sleep(for: .seconds(4.5))
            guard !Task.isCancelled else { return }
            hideToast()
            if !ghosts.isEmpty { try? await Task.sleep(for: .milliseconds(300)); ghostToast() } // a passing toast gives the my stations one its place back
        }
    }
    func hideToast() { toastTask?.cancel(); withAnimation(.easeOut(duration: 0.2)) { toast = nil } }
    func undoToast() { guard let u = toast?.undo else { return }; tones.click(); toast = nil; toastTask?.cancel(); u() }

    /* ---------- my stations ---------- */
    func isSaved(_ s: Station?) -> Bool { s.map { savedIDs.contains($0.id) } ?? false }
    private func keepSaved() { savedIDs = Set(saved.map(\.id)); Store.set("saved", saved) }
    /* tuned to my stations: the scale follows the list as it changes */
    private func savedScope() {
        guard let sc = scope, sc.kind == .saved else { return }
        let l = listing(.saved, "")
        if l.isEmpty { setScope(nil) } else { scope = Scope(.saved, "", sc.label, l); rebuild() }
    }
    func toggleSave(_ s: Station? = nil) {
        guard let s = s ?? tuned else { return }
        let was = isSaved(s)
        if was { saved.removeAll { $0.id == s.id }; tones.unsave() } else { saved.insert(s, at: 0); tones.save() }
        learn { $0.like(s, was ? -10 : 10) }
        if !was, stay?.s == s { stay?.good = true }
        moment.gift(s.id, !was) { $0.like(s, $1) }
        momentGo(true)
        keepSaved(); thud.impactOccurred(); savedScope(); browse.refresh()
        tell(was ? "Removed from My stations" : "Added to My stations") { [weak self] in if self?.isSaved(s) == !was { self?.toggleSave(s) } }
    }
    /* the check in the list unsaves in place: the row stays, unchecked, until you leave the list, and the toast stays with it */
    private func backAt(_ id: String) -> Int { let p = ghostOrder.firstIndex(of: id) ?? -1; return saved.filter { (ghostOrder.firstIndex(of: $0.id) ?? -1) < p }.count }
    func toggleCheck(_ s: Station) {
        if let i = saved.firstIndex(where: { $0.id == s.id }) {
            if ghosts.isEmpty { ghostOrder = saved.map(\.id) }
            ghosts.append(saved.remove(at: i)); tones.unsave(); thud.impactOccurred()
        } else if let g = ghosts.firstIndex(where: { $0.id == s.id }) {
            let z = ghosts.remove(at: g)
            saved.insert(z, at: backAt(z.id)); tones.save()
        } else { return }
        keepSaved(); savedScope(); browse.refresh(); ghostToast()
    }
    func ghostToast() {
        guard let f = ghosts.first else { hideToast(); return }
        tell(ghosts.count == 1 ? "Removed \(f.name) from My stations" : "Removed \(count(ghosts.count)) from My stations", stay: true) { [weak self] in
            guard let r = self else { return }
            let gs = r.ghosts
            r.ghosts = []
            for z in gs where !r.isSaved(z) { r.saved.insert(z, at: r.backAt(z.id)); r.savedIDs.insert(z.id) }
            r.keepSaved(); r.savedScope(); r.browse.refresh()
        }
    }
    func endGhosts() { guard !ghosts.isEmpty else { return }; ghosts = []; ghostOrder = []; hideToast() }
    /* my stations as the list shows them, unchecked rows in the place they had */
    var mine: [Station] {
        let now = saved.map { byId[$0.id] ?? $0 }
        guard !ghosts.isEmpty else { return now }
        let m = Dictionary((now + ghosts).map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a }), o = Set(ghostOrder)
        return now.filter { !o.contains($0.id) } + ghostOrder.compactMap { m[$0] }
    }

    /* saved filters: a filter kept in my stations, tuned in one tap */
    func isSaved(_ o: Pick) -> Bool { let k = o.key; return sels.contains { $0.key == k } }
    func toggleSel(_ o: Pick) {
        let k = o.key, l = o.label
        if let i = sels.firstIndex(where: { $0.key == k }) {
            let z = sels.remove(at: i)
            Store.set("sels", sels); tones.unsave(); browse.refresh()
            tell("Removed \(l) from My stations") { [weak self] in guard let r = self else { return }; r.sels.insert(z, at: min(i, r.sels.count)); Store.set("sels", r.sels); r.browse.refresh() }
        } else {
            sels.insert(o, at: 0); Store.set("sels", sels)
            learn { $0.like(o, 6) }
            tones.save(); browse.refresh(); tell("Saved \(l) to My stations")
        }
    }

    /* ---------- hide and rename ---------- */
    func hide(_ s: Station) {
        hidden.insert(HiddenStation(id: s.id, name: s.orig, country: s.country), at: 0); Store.set("hidden", hidden)
        tones.unsave()
        let at = saved.firstIndex { $0.id == s.id }, z = at.map { saved.remove(at: $0) }
        if z != nil { keepSaved() }
        let was = tuned == s
        halt(); cutFlight(); applyCustom(); refind(was)
        tell("Hidden \(s.name)") { [weak self] in
            guard let r = self else { return }
            r.hidden.removeAll { $0.id == s.id }; Store.set("hidden", r.hidden)
            if let z, let at { r.saved.insert(z, at: min(at, r.saved.count)); r.keepSaved() }
            r.applyCustom()
            if was { r.fly(s, max(r.rest, 6 * 1024), rebuild: true) }
        }
    }
    /* what was tuned has been hidden: the needle finds another */
    private func refind(_ was: Bool) {
        if was { hush(); autoTune() }
        guard tuned == nil, !list.isEmpty else { return }
        if mode == .tags { vel = 0; target = Double(idxAt(pos)); kick() }
        else if let n = nearest(Geo.wrap(cx), cy, k), let i = list.firstIndex(of: n) { vel = 0; target = Double(i); kick() }
    }
    func show(_ ids: [String]) { hidden.removeAll { ids.contains($0.id) }; Store.set("hidden", hidden); applyCustom() }
    func rename(_ s: Station, _ v: String) {
        let t = String(v.split(whereSeparator: \.isWhitespace).joined(separator: " ").prefix(60))
        names[s.id] = t.isEmpty || t == s.orig ? nil : t
        Store.set("names", names)
        for z in saved where z.id == s.id { z.call(names[s.id]) }
        applyCustom(); setTuned(tuned)
    }
    func hideTag(_ t: Tag) {
        hiddenTags.insert(HiddenTag(f: t.f, v: t.v), at: 0); syncTags(); tones.unsave()
        tell("Hidden \(t.f.label(t.v))") { [weak self] in self?.showTags([t]) }
    }
    func showTags(_ t: [Tag]) { hiddenTags.removeAll { t.contains($0.tag) }; syncTags() }
    private func syncTags() { htSet = Set(hiddenTags.map(\.tag)); Store.set("htags", hiddenTags); if mode == .tags { rebuild() }; browse.stale() }
    /* ---------- sync: what came from your other devices goes straight into this phone's lists ---------- */
    var yours: Yours { Yours(saved: saved, sels: sels, hidden: hidden, tags: hiddenTags, names: names, songs: songs) }
    func adopt(_ y: Yours) {
        /* songs come in every few minutes while another device plays: they join the list, and nothing else moves */
        if songs != y.songs { setSongs(y.songs) }
        if y == yours { return }
        let was = tuned != nil
        ghosts.removeAll { y.saved.contains($0) }
        names = y.names; Store.set("names", names)
        saved = y.saved
        for s in saved { s.call(names[s.id]) }
        keepSaved()
        sels = y.sels; Store.set("sels", sels)
        hidden = y.hidden; Store.set("hidden", hidden)
        if hiddenTags != y.tags { hiddenTags = y.tags; syncTags() }
        let far = saved.filter { byId[$0.id] == nil } // saved somewhere else, outside this phone's most-played list
        for s in far { s.thin = s.bare }
        if far.isEmpty { applyCustom() } else { add(far) }
        if was, tuned == nil { halt(); cutFlight(); refind(true) } else { setTuned(tuned) }
        let ids = saved.map(\.id) + hidden.map(\.id)
        Task { await fetch(ids) }
    }
    func forgetTaste() {
        let was = taste, now = moment, had = played
        tones.unsave(); unseeded = false; taste = Taste(); moment = Moment(); played = []; Store.set("taste", taste); Store.set("played", played); browse.stale()
        tell("Suggestions start over") { [weak self] in
            self?.taste = was; self?.moment = now; self?.played = had
            Store.set("taste", was); Store.set("played", had); self?.browse.stale()
        }
    }

    /* ---------- menus ---------- */
    func open(_ m: MenuCard) { tones.click(); thud.impactOccurred(); hideKeyboard(); withAnimation(still ? .easeOut(duration: 0.15) : .timingCurve(0.2, 0.8, 0.2, 1, duration: 0.28)) { menu = m } }
    func closeMenu() { withAnimation(still ? .easeOut(duration: 0.15) : .timingCurve(0.2, 0.8, 0.2, 1, duration: 0.28)) { menu = nil } }
    func hideKeyboard() { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) }

    func songLinks(_ t: String) -> [MenuItem] {
        Songs.services.compactMap { k, n, u in Songs.url(t, u).map { MenuItem(label: "Find song on \(n)", mark: .icon(k), url: $0) {} } }
    }
    func openMenu(_ st: Station? = nil) {
        guard let s = st ?? tuned else { return }
        let g = songOf(s), my = isSaved(s)
        var it = [MenuItem(label: my ? "Remove from My stations" : "Add to My stations", mark: .save(my)) { self.toggleSave(s) }]
        if !g.isEmpty { it += songLinks(g) }
        if s == tuned, !g.isEmpty || !songs.isEmpty { it.append(MenuItem(label: "Songs heard", mark: .icon("songs")) { self.openSongs() }) }
        it.append(MenuItem(label: "Share", mark: .icon("share")) { self.share(s, s == self.tuned && self.scope?.kind == .pick ? self.pick : nil) })
        if let t = s.site, !t.isEmpty, let u = URL(string: t) { it.append(MenuItem(label: "Visit website", mark: .icon("site"), url: u) {}) } // in the browser: the radio plays on behind it
        it.append(MenuItem(label: "Rename", mark: .icon("edit"), keep: true) { self.menu?.rename = s })
        it.append(MenuItem(label: "Hide this station", mark: .icon("hide"), warn: true) { self.hide(s) })
        open(MenuCard(title: s.name, sub: g.isEmpty ? [s.place, s.land, s.approx ? "approximate place" : ""].filter { !$0.isEmpty }.joined(separator: " · ") : g, items: it))
    }
    /* tap the small cover: the deck opens on the big one. a short screen has none, so there it's the menu at once */
    func artOpen() { if artH > 0 { setLevel(1) } else { artMenu() } }
    /* tap the big cover, or hold either one: what you can do with the song. it works while paused too, so it goes by the cover's song */
    func artMenu() {
        guard let s = tuned, !artT.isEmpty else { return }
        let p = Songs.parts(artT)
        var it = songLinks(artT)
        if let g = artSong, g.id == s.id, g.t == artT {
            let x = songRec(s, g), starred = x.f == 1
            it.append(MenuItem(label: starred ? "Remove star" : "Star song", mark: .star(starred)) { self.tell(starred ? "Star removed" : "Song starred"); self.star(x) }) // no star in view here, so a toast says it
        }
        it.append(MenuItem(label: "Songs heard", mark: .icon("songs")) { self.openSongs() })
        open(MenuCard(title: p.b, sub: p.a + " · " + s.name, items: it))
    }
    func cardMenu(_ o: Pick) {
        let y = isSaved(o), l = o.label, t = o.tags
        var it = [MenuItem(label: "Tune \(l)", mark: .icon("tune")) { if self.scope?.kind != .pick || self.pick.key != o.key { self.browse.tuneCard(.pick(o)) } },
                  MenuItem(label: y ? "Remove from My stations" : "Save to My stations", mark: .save(y)) { self.toggleSel(o) },
                  MenuItem(label: "Share", mark: .icon("share")) { self.share(nil, o) }]
        if t.count == 1 { it.append(MenuItem(label: "Hide this tag", mark: .icon("hide"), warn: true) { self.hideTag(t[0]) }) }
        open(MenuCard(title: l, sub: (t.count == 1 ? t[0].f.name + " · " : "") + count(countOf(o)), items: it))
    }
    func selMenu(_ o: Pick) {
        let n = countOf(o)
        open(MenuCard(title: o.label, sub: "Saved filter · " + count(n), items: [
            MenuItem(label: "Tune \(count(n))", mark: .icon("tune")) { self.tune(o) },
            MenuItem(label: "Share", mark: .icon("share")) { self.share(nil, o) },
            MenuItem(label: "Remove from My stations", mark: .save(true), warn: true) { self.toggleSel(o) }]))
    }
    func songMenu(_ x: Song) {
        let here = tuned?.id == x.s && on && !paused, name = names[x.s] ?? x.n
        var it = songLinks(x.line)
        if !here, !hidden.contains(where: { $0.id == x.s }) { it.append(MenuItem(label: "Tune \(name)", mark: .icon("tune")) { self.tuneSong(x) }) }
        let starred = songAt(x)?.f == 1
        it.append(MenuItem(label: starred ? "Remove star" : "Star song", mark: .star(starred)) { self.star(x) })
        it.append(MenuItem(label: "Copy song", mark: .icon("copy")) { UIPasteboard.general.string = x.line; self.tell("Song copied") })
        if songs.contains(x) {
            it.append(MenuItem(label: "Remove from Songs", mark: .icon("minus"), warn: true) {
                self.tones.unsave(); self.setSongs(self.songs.filter { $0.key != x.key })
                self.tell("Removed from Songs") { [weak self] in guard let r = self else { return }; r.setSongs(r.songs + [x]) }
            })
        }
        open(MenuCard(title: x.b, sub: [x.a, name, x.t.formatted(date: .omitted, time: .shortened)].joined(separator: " · "), items: it))
    }
    /* a star is on the song you heard then, not on every time it played. the one playing isn't kept until 20 s in: a star keeps it at once */
    private func songAt(_ x: Song) -> Song? { songs.first { $0.key == x.key } }
    /* the one playing as the list has it, or as it would be kept */
    func songRec(_ s: Station, _ g: NowSong) -> Song {
        if let k = songs.first(where: { $0.s == s.id && $0.line == g.t && g.at.timeIntervalSince($0.t) < 3600 }) { return k }
        let p = Songs.parts(g.t)
        return Song(a: p.a, b: p.b, s: s.id, n: s.orig, t: g.at, c: g.a.isEmpty ? nil : g.a, g: g.g > 0 ? g.g : nil)
    }
    func star(_ x: Song) {
        let was = songAt(x), on = was?.f != 1
        var y = was ?? x
        if was == nil { y.t = Date(timeIntervalSince1970: y.ms / 1000) } // whole milliseconds, as sync keeps them
        y.f = on ? 1 : nil
        if was == nil { songLast[y.s] = y }
        if on { tones.save() } else { tones.unsave() }
        thud.impactOccurred()
        let src = byId[y.s]
        if on, stay?.s.id == y.s { stay?.good = true }
        moment.star = on ? (key: y.key, at: Date()) : nil
        moment.gift(y.key, on) { $0.song(y.g, src, $1) }
        setSongs(songs.filter { $0.key != y.key } + [y])
        momentGo(true)
        guard !on, browse.tab == .songs, browse.starOnly, !browse.searching else { return }
        tell("Star removed") { [weak self] in guard let r = self, r.songAt(y)?.f != 1 else { return }; r.star(y) } // among the starred its row goes, so it needs a way back
    }
    func songsMenu() {
        let shared = sync.me != nil, starred = songs.filter { $0.f == 1 }
        let some = !starred.isEmpty && starred.count < songs.count // then clearing leaves them
        let copy = { (l: [Song]) in UIPasteboard.general.string = l.map(\.line).joined(separator: "\n"); self.tell(count(l.count, "song") + " copied") }
        var it = [MenuItem(label: "Copy all songs", mark: .icon("copy")) { copy(self.songs) }]
        if some { it.append(MenuItem(label: "Copy starred songs", mark: .star(false)) { copy(starred) }) }
        it.append(MenuItem(label: (some ? "Clear all but starred" : "Clear songs") + (shared ? " on all your devices" : ""), mark: .icon("minus"), warn: true) {
            let gone = some ? self.songs.filter { $0.f != 1 } : self.songs
            self.tones.unsave(); self.setSongs(some ? self.songs.filter { $0.f == 1 } : [])
            self.tell(count(gone.count, "song") + " cleared") { [weak self] in guard let r = self else { return }; r.setSongs(r.songs + gone) }
        })
        open(MenuCard(title: "Songs", sub: count(songs.count, "song") + (shared ? " · the same on all your devices" : " · only on this device"), items: it))
    }
    func openSongs() { settings = []; setMode(.tags); browse.leaveSearch(); browse.go(.songs) }
    private func tuneSong(_ x: Song) {
        Task {
            var s = byId[x.s]
            if s == nil { s = await fetch([x.s]).first } // heard on a station this phone didn't load
            if let s { playFrom(s) } else { tell("Couldn’t find \(names[x.s] ?? x.n). Try again later") }
        }
    }
    func countOf(_ o: Pick) -> Int { stations.reduce(0) { $0 + (o.fits($1) ? 1 : 0) } }

    /* ---------- share: a link that opens welle on the station, inside the filter you're tuned to. nothing personal travels: my stations and your own names stay here ---------- */
    static func link(_ s: Station?, _ o: Pick?) -> String {
        var c = URLComponents(string: "https://welleradio.app/")!
        var q: [URLQueryItem] = s.map { [URLQueryItem(name: "station", value: $0.id)] } ?? []
        q += o?.tags.map { URLQueryItem(name: $0.f.rawValue, value: $0.v) } ?? []
        if !q.isEmpty { c.queryItems = q }
        c.percentEncodedQuery = c.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B").replacingOccurrences(of: "%20", with: "+")
        return c.string ?? "https://welleradio.app/"
    }
    static func shareText(_ s: Station?, _ o: Pick?) -> (title: String, text: String) {
        let o = o?.isEmpty == false ? o : nil, what = [s?.orig, o?.label].compactMap { $0 }.joined(separator: " · ")
        return what.isEmpty ? ("Welle — world radio", "Thousands of live radio stations from around the world on one dial\n" + link(nil, nil)) : (what + " · Welle", what + " on Welle\n" + link(s, o))
    }
    func share(_ s: Station?, _ o: Pick?) { tones.click(); let t = Radio.shareText(s, o); sharing = ShareItem(title: t.title, text: t.text) }

    /* ---------- the song playing ---------- */
    func songOf(_ s: Station?) -> String { if let g = song, let s, g.id == s.id, on, !paused { return g.t }; return "" }
    func songStop() { songTask?.cancel(); keepTask?.cancel(); songID = nil; song = nil; fromStream = false }
    /* the stream often carries its own titles; the reader is asked too, for stations that hide them and for the cover. it's only told the station's id, and only while something plays */
    func songStart(_ s: Station) {
        guard songID != s.id else { return }
        let early = songID == nil && fromStream ? song : nil
        songStop(); songID = s.id
        if let m = songMem[s.id], Date().timeIntervalSince(m.at) < Songs.keep { setSong(s, m.t, m.a, m.g) }
        if let early { fromStream = true; setSong(s, early.t, early.a, early.g) }
        guard Songs.isID(s.id) else { return }
        songTask = Task { [weak self] in
            var miss = 0, fail = 0, wait = 1.5 // a moment first, so skipping along the scale asks nothing
            while true {
                try? await Task.sleep(for: .seconds(wait))
                guard let r = self, !Task.isCancelled, r.songID == s.id else { return }
                if r.player.state != .playing { wait = 5; continue }
                let a = await Songs.ask(s.id)
                guard !Task.isCancelled, r.songID == s.id else { return }
                let age = r.songMem[s.id].map { Date().timeIntervalSince($0.at) } ?? .infinity
                guard let a else { fail += 1; if fail < 3 { wait = 60; continue }; if !r.fromStream { r.setSong(s, "") }; return } // the reader is down: leave it until the next station
                fail = 0
                if a.miss != nil { // it couldn't be read, which isn't the same as no song
                    miss += 1
                    if age > Songs.keep, !r.fromStream { r.setSong(s, "") }
                    wait = miss == 1 && r.song == nil ? 10 : miss > 3 ? 120 : 30
                    continue
                }
                if a.no == true { if !r.fromStream { try? await Task.sleep(for: .seconds(max(0, Songs.keep - min(age, Songs.keep)))); if !Task.isCancelled, r.songID == s.id, !r.fromStream { r.setSong(s, "") } }; return }
                let t = Songs.tidy(a.t, s)
                if r.fromStream { if t == r.song?.t, let c = a.a, Songs.isArt(c) { r.keepRead(s, t, c, a.g ?? 0) } } // the stream itself is never behind
                else { r.keepRead(s, t, a.a ?? "", a.g ?? 0) }
                miss = t.isEmpty ? miss + 1 : 0
                wait = miss > 3 ? 120 : 30
            }
        }
    }
    private func keepRead(_ s: Station, _ t: String, _ c: String, _ n: Int = 0) {
        let m = songMem[s.id], same = !t.isEmpty && m?.t == t, a = t.isEmpty ? "" : Songs.isArt(c) ? c : same ? m!.a : "", g = t.isEmpty ? 0 : n > 0 ? n : same ? m!.g : 0
        songMem[s.id] = t.isEmpty ? nil : (t, a, g, Date())
        setSong(s, t, a, g)
    }
    func streamTitle(_ raw: String) {
        guard let id = live, let s = byId[id] else { return }
        let t = Songs.tidy(raw, s)
        if t.isEmpty { if fromStream { setSong(s, "") }; return } // slogans and ads: between songs
        fromStream = true
        keepRead(s, t, "")
    }
    private func setSong(_ s: Station, _ t: String, _ a: String = "", _ g: Int = 0) {
        if (song?.t ?? "") == t {
            guard let was = song, (!a.isEmpty && was.a != a) || (g > 0 && was.g != g) else { return }
            if !a.isEmpty { song!.a = a } // same song, its cover came later
            if g > 0 { song!.g = g }
            if Date().timeIntervalSince(song!.at) > 20 { keepSong(s, song!) }
        } else {
            keepTask?.cancel()
            song = t.isEmpty ? nil : NowSong(id: s.id, t: t, a: a, g: g, at: Date())
            if !t.isEmpty { keepTask = Task { [weak self] in try? await Task.sleep(for: .seconds(20)); if !Task.isCancelled, let r = self, let g = r.song { r.keepSong(s, g) } } }
        }
        if tuned == s { syncArt(); describe() }
    }
    /* the songs you've heard, newest first, on this phone and, with sync, on your other devices. one counts after 20 s, so skipping along the scale keeps nothing */
    private func keepSong(_ s: Station, _ g: NowSong) {
        let mine = songs.first { $0.s == s.id }, was = songLast[s.id] // the list's own wins: another device may have added to it
        if let l = [mine, was].compactMap({ $0 }).max(by: { $0.t < $1.t }), l.line == g.t, g.at.timeIntervalSince(l.t) < 3600 {
            let art = !g.a.isEmpty && l.c == nil, kind = g.g > 0 && l.g == nil
            if art || kind, let i = songs.firstIndex(where: { $0.key == l.key }) {
                if art { songs[i].c = g.a }
                if kind { songs[i].g = g.g }
                songLast[s.id] = songs[i]; Store.set("songs", songs)
            }
            return
        }
        let p = Songs.parts(g.t), x = Song(a: p.a, b: p.b, s: s.id, n: s.orig, t: Date(timeIntervalSince1970: (g.at.timeIntervalSince1970 * 1000).rounded() / 1000), c: g.a.isEmpty ? nil : g.a, g: g.g > 0 ? g.g : nil) // whole milliseconds, as sync keeps them
        songLast[s.id] = x
        setSongs([x] + songs)
    }
    func setSongs(_ l: [Song]) { songs = Songs.tidy(l); if songs.isEmpty, browse.starOnly { browse.starOnly = false }; Store.set("songs", songs); browse.heardGone() }

    /* its cover. kept while paused, so the panel doesn't jump under the finger; it goes with the station or the song. the last one stays until the next has loaded */
    func syncArt() {
        let g = songOf(tuned), a = !g.isEmpty ? song?.a ?? "" : paused && tuned != nil && artFor == tuned?.id ? artA : ""
        if !g.isEmpty { artSong = song }
        if a == artA { artFor = tuned?.id; if !g.isEmpty, !a.isEmpty { artT = g }; return }
        artA = a; artFor = tuned?.id
        artTask?.cancel()
        guard !a.isEmpty, let u = Songs.art(a, 800) else { if art != nil { glide { self.art = nil }; artRoom() }; return }
        artTask = Task {
            let d = try? await URLSession.shared.data(from: u).0
            guard !Task.isCancelled, artA == a else { return }
            let had = art != nil
            if let img = d.flatMap(UIImage.init(data:)) { artT = g; if had { art = img } else { glide { self.art = img } } } else { glide { self.art = nil } }
            describe(); artRoom()
        }
    }

    /* ---------- first run and news ---------- */
    var needOnb: Bool { !Store.get("onboarded", false) && !Store.get("toured", false) && !stations.isEmpty }
    func openOnb() { Store.set("onboarded", true); settings = []; menu = nil; onb = 0 }
    func endOnb(_ o: Pick, done: Bool) {
        guard onb != nil else { return }
        tones.click()
        if !o.isEmpty { learn { $0.like(o, 12); $0.o = o.facets }; browse.stale() } // skipped halfway, what you picked still counts
        withAnimation(.easeOut(duration: still ? 0.15 : 0.35)) { onb = nil }
        let ent = stage == .pre
        enter() // the radio drops in as onboarding fades
        Task {
            try? await Task.sleep(for: .seconds((still ? 0 : 0.35) + 0.01))
            if done, !o.isEmpty {
                if !isSaved(o) { sels.insert(o, at: 0); Store.set("sels", sels) }
                tune(o, quiet: true); tones.save(); tell("Saved \(o.label) to My stations")
            }
            try? await Task.sleep(for: .seconds((done && !o.isEmpty ? 0.9 : 0.3) + (ent ? 1.1 : 0)))
            if !Store.get("toured", false) { startTour() }
        }
    }
    func maybeTour() {
        guard !Store.get("toured", false) else { return }
        Task { try? await Task.sleep(for: .seconds(1.5)); while !settings.isEmpty || menu != nil { try? await Task.sleep(for: .seconds(0.8)) }; if !Store.get("toured", false), onb == nil { startTour() } }
    }
    func startTour() { guard tour == nil else { return }; settings = []; menu = nil; setMode(.map); if deckL > 0 { setLevel(0, quiet: true) }; Store.set("toured", true); Store.set("news", News.number); withAnimation(.easeOut(duration: 0.25)) { tour = 0 }; sway(0) }
    func tourStep(_ i: Int) { tones.click(); withAnimation(still ? .easeOut(duration: 0.2) : .timingCurve(0.2, 0.8, 0.2, 1, duration: 0.4)) { tour = i }; sway(i) }
    func endTour(_ done: Bool) {
        guard tour != nil else { return }
        withAnimation(.easeOut(duration: 0.25)) { tour = nil }
        sway(-1); tones.click()
        if done { powerUp(); hintDeck(force: true) } // the last tap is a real gesture, so it can start the sound; the deck peeks because the tour ends on its handle
    }
    /* steps 1 and 2 show the move: the scale, then the map, sways a little one way and the other and settles back on the station it started from */
    func sway(_ step: Int) {
        nudge?.cancel(); cutFlight()
        nudge = Task {
            @MainActor func wait(_ ms: Int) async -> Bool { try? await Task.sleep(for: .milliseconds(ms)); return !Task.isCancelled }
            @MainActor func back() async {
                nudging = false
                guard let h = demoHome else { return }
                if !list.contains(h) { rebuild(also: h) }
                if let i = list.firstIndex(of: h) { vel = 0; target = Double(i); kick() }
                if await wait(900) { demoHome = nil }
            }
            guard step == 0 || step == 1, !still, !list.isEmpty else { await back(); return }
            if demoHome == nil { demoHome = anchor }
            guard let h = demoHome, let i = list.firstIndex(of: h) else { demoHome = nil; return }
            guard await wait(500) else { return }
            if step == 0 {
                for (d, ms) in [(2.0, 700), (-2.0, 800)] { vel = 0; target = Double(idxAt(Double(i) + d)); kick(); if !(await wait(ms)) { return } }
            } else {
                let d = min(Double(size.width) * 0.08, 70)
                for (dx, ms) in [(-d, 800), (2 * d, 800)] {
                    let x0 = cx, x1 = cx - dx / k
                    halt(); fm = (nil, rest); nudging = true
                    flight = Flight(dur: 0.65, step: { [weak self] p in guard let r = self else { return }; r.cx = x0 + (x1 - x0) * Radio.inOut(p); r.followMap(); r.autoTune() }, done: { _ in })
                    ticker.start()
                    if !(await wait(ms)) { return }
                }
            }
            await back()
        }
    }
    func maybeNews() {
        guard Store.get("news", 0) < News.number, Store.get("toured", false) else { return }
        Task {
            try? await Task.sleep(for: .seconds(4.2))
            while !settings.isEmpty || menu != nil || tour != nil || onb != nil || flight != nil || newsOpen || ann != nil || toast != nil || browse.searching || sharing != nil || Date().timeIntervalSince(touchedAt) < 4 { try? await Task.sleep(for: .seconds(1)) } // when nothing else is open and nobody has touched anything for a while
            if Store.get("news", 0) < News.number { Store.set("news", News.number); openAnn(Announcement.all[0]) }
        }
    }
    func openAnn(_ a: Announcement) { hideKeyboard(); withAnimation(still ? .easeOut(duration: 0.2) : .welle(0.34)) { ann = a } }
    func closeAnn() { guard ann != nil else { return }; tones.click(); withAnimation(.easeOut(duration: 0.28)) { ann = nil } }
    /* open browse, from the card and from the clip: the page itself, with nothing over it */
    func newsGo() {
        closeNews(); closeAnn()
        settings = []
        if mode != .tags { setMode(.tags) } else if deckL > 0 { setLevel(0, quiet: true) }
        browse.leaveSearch(); browse.go(.all, quiet: true); browse.scroll.top()
    }
    func openNews() { Store.set("news", News.number); hideKeyboard(); withAnimation(still ? .easeOut(duration: 0.2) : .timingCurve(0.2, 0.8, 0.2, 1, duration: 0.34)) { newsOpen = true } }
    func closeNews() { guard newsOpen else { return }; tones.click(); withAnimation(still ? .easeOut(duration: 0.2) : .timingCurve(0.2, 0.8, 0.2, 1, duration: 0.28)) { newsOpen = false } }
}

/* near you: once you allow it. the place stays in memory: never stored, shared or sent */
final class Whereabouts: NSObject, CLLocationManagerDelegate {
    enum Answer { case at(CLLocationCoordinate2D), denied, failed }
    private let m = CLLocationManager()
    private var then: (@MainActor (Answer) -> Void)?
    var allowed: Bool { m.authorizationStatus == .authorizedWhenInUse || m.authorizationStatus == .authorizedAlways }
    var denied: Bool { m.authorizationStatus == .denied || m.authorizationStatus == .restricted }
    func find(_ f: @escaping @MainActor (Answer) -> Void) {
        then = f
        m.delegate = self; m.desiredAccuracy = kCLLocationAccuracyKilometer
        if denied { finish(.denied) } else if allowed { m.requestLocation() } else { m.requestWhenInUseAuthorization() }
    }
    private func finish(_ a: Answer) { guard let f = then else { return }; then = nil; Task { @MainActor in f(a) } }
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) { guard then != nil else { return }; if denied { finish(.denied) } else if allowed { m.requestLocation() } }
    func locationManager(_ manager: CLLocationManager, didUpdateLocations l: [CLLocation]) { if let c = l.last?.coordinate { finish(.at(c)) } }
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) { finish(.failed) }
}
