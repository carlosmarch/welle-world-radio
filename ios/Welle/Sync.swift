import SwiftUI
import UIKit

/* what's yours and travels between your devices */
struct Yours: Equatable { var saved: [Station], sels: [Pick], hidden: [HiddenStation], tags: [HiddenTag], names: [String: String], songs: [Song] }

/* keep devices in sync: a random code instead of an account, the same group the web app joins. the server gets a hash of the code and data it can't read.
   each sync is a three-way merge: what changed here since the last one (against welle.syncBase) goes on top of what the server has, so a removal here removes it everywhere,
   and writes are compare-and-swap, so two devices never overwrite each other */
@MainActor @Observable final class Sync {
    struct Me: Codable, Equatable { let code, dev: String }
    private(set) var me: Me? = Store.get("sync", nil as Me?)
    private(set) var doc: SyncDoc?     // the last one seen
    private(set) var failed = false
    private(set) var at: Date?         // when it last worked
    var pairing = false                // the code shows until another device is in
    @ObservationIgnored weak var radio: Radio!
    @ObservationIgnored var api = SyncBox.api
    @ObservationIgnored private var box: SyncBox?
    /* the stations are in · a round is running, and another should follow · a change waits to go out · what arrives isn't a change of ours · joining or starting over */
    @ObservationIgnored private var ready = false
    @ObservationIgnored private var busy = false
    @ObservationIgnored private var again = false
    @ObservationIgnored private var due = false
    @ObservationIgnored private var mute = false
    @ObservationIgnored private var joining = false
    @ObservationIgnored private var carry: SyncDoc? // from the group before this one, for what can't be read here
    @ObservationIgnored private var hold: Date?     // nothing leaves this phone before it
    @ObservationIgnored private var timer: Task<Void, Never>?
    @ObservationIgnored private var poll: Task<Void, Never>?
    private static let keys: Set<String> = ["saved", "sels", "hidden", "htags", "names", "songs"]

    init() {
        Store.hook = { [weak self] k in
            guard Sync.keys.contains(k) else { return }
            MainActor.assumeIsolated { if let s = self, s.me != nil, !s.mute { s.due = true; s.soon(1.5) } }
        }
    }

    /* ---------- when ---------- */
    func start() { ready = true; active(true) } // the stations are in
    /* while it's open, changes from other devices arrive within a minute */
    func active(_ on: Bool) {
        poll?.cancel(); poll = nil
        guard on, ready else { return }
        soon(0.2)
        poll = Task { [weak self] in while true { try? await Task.sleep(for: .seconds(60)); guard !Task.isCancelled, let s = self else { return }; s.soon(0) } }
    }
    /* leaving right after a change: ios gives it a moment to go out */
    func leave() {
        guard me != nil, due || busy else { return }
        let app = UIApplication.shared
        var id = UIBackgroundTaskIdentifier.invalid
        func end() { if id != .invalid { app.endBackgroundTask(id); id = .invalid } }
        id = app.beginBackgroundTask { end() }
        Task { await idle(); if due { await now() }; end() }
    }
    private func soon(_ s: Double) {
        guard me != nil else { return }
        timer?.cancel()
        timer = Task { [weak self] in
            if s > 0 { try? await Task.sleep(for: .seconds(s)) }
            if !Task.isCancelled { Task { await self?.now() } } // on its own, so the next change can't cut a request short
        }
    }
    private func idle() async { while busy { try? await Task.sleep(for: .milliseconds(50)) } }

    /* ---------- one round ---------- */
    @discardableResult func now(quiet: Bool = false) async -> Bool {
        guard let me, ready else { return false }
        if busy { again = true; return false }
        busy = true; due = false
        var said = "", ok = false
        do {
            let box = self.box ?? SyncBox(me.code, api: api)
            self.box = box
            for _ in 0..<5 {
                let got = try await box.get()
                guard self.me == me else { break } // turned off, or another code, in the meantime
                let remote = try got.map { try box.open($0.d) }, base = Store.get("syncBase", nil as SyncDoc?), local = pack(doc ?? base ?? carry)
                var m = remote.map { SyncDoc.merge(base, local, $0) } ?? local
                if m.e == nil { m.e = SyncBox.random(9) } // the first list of songs in this group
                touch(&m, me.dev)
                if remote != nil {
                    let y = unpack(m)
                    if y != radio.yours { said = SyncDoc.news(local, m) { self.radio.byId[$0]?.orig }; take(y) }
                }
                if pairing, let doc, m.d.count > doc.d.count { pairing = false } // the new device is in: the code can go
                doc = m
                if let got, let remote, m.same(remote) { keep(m, got.v); ok = true; break }
                if let h = hold, h > Date() { due = true; if !joining { soon(h.timeIntervalSinceNow + 0.05) }; ok = true; break } // just joined: undo gets its chance first
                m.by = me.dev
                let v = try await box.put(got?.v ?? 0, box.seal(m))
                guard self.me == me else { break }
                if let v { keep(m, v); ok = true; break }
            }
            if self.me == me { if ok { failed = false; at = Date() } else { due = true; again = true }; if !said.isEmpty, !quiet { radio.tell(said) } }
        } catch SyncBox.Trouble.gone { if self.me == me { set(nil); radio.tell("Sync started over. Pair again in Settings") } }
        catch { if self.me == me { failed = true; due = true } }
        busy = false
        if again { again = false; soon(0.3) }
        return ok
    }
    private func keep(_ m: SyncDoc, _ v: Int) { Store.set("syncBase", m); Store.set("syncVer", v) }
    private func set(_ on: Me?) {
        timer?.cancel()
        carry = on == nil ? nil : doc ?? carry
        me = on; Store.set("sync", on); Store.set("syncBase", nil as SyncDoc?)
        box = nil; doc = nil; at = nil; failed = false; hold = nil; again = false; due = false
        if on == nil { pairing = false }
    }
    private func take(_ y: Yours) { mute = true; radio.adopt(y); mute = false }

    /* ---------- between this phone's lists and the doc. what came from elsewhere goes back out as it came, and what can't be read here stays in ---------- */
    private func pack(_ raw: SyncDoc?) -> SyncDoc {
        let raw = raw ?? SyncDoc(), y = radio.yours
        func by(_ a: [JSON], _ key: (JSON) -> String) -> [String: JSON] { Dictionary(a.map { (key($0), $0) }, uniquingKeysWith: { _, z in z }) }
        let S = by(raw.s, SyncDoc.id), H = by(raw.h, SyncDoc.id), F = by(raw.f, SyncDoc.filter), T = by(raw.t, SyncDoc.tag)
        var m = SyncDoc()
        m.s = y.saved.map { s in
            var o = S[s.id]?.map ?? ["id": .str(s.id), "country": .str(s.country), "state": .str(s.state), "url": .str(s.url), "x": .num(s.x * 1024), "y": .num(s.y * 512), "lat": .num(s.lat), "lon": .num(s.lon)]
            if S[s.id] == nil || raw.n[s.id]?.text != y.names[s.id] { o["name"] = .str(y.names[s.id] ?? radio.byId[s.id]?.orig ?? s.orig) } // a rename here shows in the entry too, as on the web
            return .obj(o)
        }
        m.f = y.sels.map { p in
            let e = JSON.obj(["pick": .obj(Dictionary(uniqueKeysWithValues: p.facets.map { f in (f.rawValue, .arr(p[f].map(JSON.str))) }))])
            return F[SyncDoc.filter(e)] ?? e
        }
        m.h = y.hidden.map { h in H[h.id] ?? .obj(["id": .str(h.id), "name": .str(h.name.isEmpty ? radio.byId[h.id]?.orig ?? "Station" : h.name), "country": .str(h.country)]) }
        m.t = y.tags.map { t in let e = JSON.obj(["f": .str(t.f.rawValue), "v": .str(t.v)]); return T[SyncDoc.tag(e)] ?? e }
        m.n = y.names.mapValues(JSON.str)
        let G = by(raw.g ?? [], SyncDoc.song)
        let heard = y.songs.map { x -> JSON in
            let new: [String: JSON] = ["a": .str(x.a), "b": .str(x.b), "s": .str(x.s), "n": .str(x.n), "t": .num(x.ms)]
            var o = (G[SyncDoc.song(.obj(new))]?.map ?? [:]).merging(new) { _, z in z }
            if let c = x.c { o["c"] = .str(c) }
            return .obj(o)
        }
        m.g = heard + (raw.g ?? []).filter { song($0) == nil }
        m.s += raw.s.filter { station($0) == nil }; m.f += raw.f.filter { SyncDoc.pick($0).isEmpty }; m.h += raw.h.filter { hid($0) == nil }; m.t += raw.t.filter { tag($0) == nil }
        for (k, v) in raw.n where v.text == nil { m.n[k] = v }
        return m
    }
    private func unpack(_ m: SyncDoc) -> Yours {
        Yours(saved: m.s.compactMap(station), sels: m.f.map(SyncDoc.pick).filter { !$0.isEmpty }, hidden: m.h.compactMap(hid), tags: m.t.compactMap(tag), names: m.n.compactMapValues(\.text), songs: Songs.tidy((m.g ?? []).compactMap(song)))
    }
    private func station(_ x: JSON) -> Station? {
        let id = SyncDoc.id(x)
        guard !id.isEmpty, let la = x["lat"]?.number, let lo = x["lon"]?.number, let u = x["url"]?.text, !u.isEmpty else { return nil }
        return radio.byId[id] ?? radio.saved.first { $0.id == id } ?? Station(id: id, name: x["name"]?.text ?? "Station", url: u, lat: la, lon: lo, country: x["country"]?.text ?? "", state: x["state"]?.text ?? "")
    }
    private func song(_ x: JSON) -> Song? {
        guard let a = x["a"]?.text, let b = x["b"]?.text, let s = x["s"]?.text, let t = x["t"]?.number else { return nil }
        return Song(a: a, b: b, s: s, n: x["n"]?.text ?? "Station", t: Date(timeIntervalSince1970: t / 1000), c: x["c"]?.text)
    }
    private func hid(_ x: JSON) -> HiddenStation? { let id = SyncDoc.id(x); return id.isEmpty ? nil : HiddenStation(id: id, name: x["name"]?.text ?? "", country: x["country"]?.text ?? "") }
    private func tag(_ x: JSON) -> HiddenTag? { if let f = x["f"]?.text.flatMap(Facet.init(rawValue:)), let v = x["v"]?.text { return HiddenTag(f: f, v: v) }; return nil }

    /* ---------- the devices ---------- */
    struct Device: Identifiable { let id: String, n, b, k: String, t: Date }
    var devices: [Device] {
        (doc?.d ?? [:]).map { id, d in Device(id: id, n: d["n"]?.text ?? "Device", b: d["b"]?.text ?? "", k: d["k"]?.text ?? "laptop", t: Date(timeIntervalSince1970: (d["t"]?.number ?? 0) / 1000)) }
            .sorted { ($0.id == me?.dev) != ($1.id == me?.dev) ? $0.id == me?.dev : $0.t != $1.t ? $0.t > $1.t : $0.id < $1.id }
    }
    static var kind: String { UIDevice.current.userInterfaceIdiom == .phone ? "phone" : "laptop" }
    private func touch(_ m: inout SyncDoc, _ dev: String) {
        let n = ProcessInfo.processInfo.isiOSAppOnMac ? "Mac" : UIDevice.current.userInterfaceIdiom == .phone ? "iPhone" : "iPad", b = "Welle app", t = Date().timeIntervalSince1970 * 1000, was = m.d[dev]
        if was?["n"]?.text == n, was?["b"]?.text == b, let w = was?["t"]?.number, t - w <= 18e5 { return }
        m.d[dev] = .obj(["n": .str(n), "b": .str(b), "k": .str(Sync.kind), "t": .num(t.rounded())])
    }
    static func ago(_ t: Date) -> String {
        let m = Int((Date().timeIntervalSince(t) / 60).rounded())
        return m < 1 ? "just now" : m < 60 ? "\(m) min ago" : m < 1440 ? "\(Int((Double(m) / 60).rounded())) h ago" : t.formatted(.dateTime.day().month(.abbreviated))
    }
    var line: String {
        if me == nil { return "Off · keep My stations on all your devices" }
        if failed { return "On · can’t reach sync, will try again" }
        return at.map { "On · \(count(doc?.d.count ?? 1, "device")) · synced \(Sync.ago($0))" } ?? "On · syncing…"
    }

    /* ---------- on, off, over ---------- */
    func turnOn() { radio.tones.click(); set(Me(code: SyncBox.random(16), dev: SyncBox.random(9))); pairing = true; soon(0) }
    func turnOff() {
        guard let was = me else { return }
        radio.tones.click()
        if let box, var m = doc, (hold ?? .distantPast) < Date() { // leave the device list tidy, if we can
            m.d[was.dev] = nil; m.by = was.dev
            let v = Store.get("syncVer", 0)
            Task { _ = try? await box.put(v, box.seal(m)) }
        }
        set(nil)
        radio.tell("Sync off on this device") { [weak self] in if let s = self, s.me == nil { s.set(was); s.soon(0) } }
    }
    /* a new code: a lost device stops syncing, and the others pair again */
    func startOver() {
        guard let was = me, !joining else { return }
        radio.tones.click(); joining = true
        Task {
            set(Me(code: SyncBox.random(16), dev: was.dev)); pairing = true
            await idle()
            if await now(quiet: true) {
                let old = SyncBox(was.code, api: api)
                Task { try? await old.delete() }
                radio.tell("New sync code · pair your other devices again")
            } else { set(was); pairing = false; soon(1); radio.tell("Couldn’t start over. Try again") }
            joining = false
        }
    }
    func menu() {
        radio.open(MenuCard(title: "This device", sub: "Your stations and songs stay here either way", items: [
            MenuItem(label: "Stop syncing on this device", mark: .icon("off")) { self.turnOff() },
            MenuItem(label: "Start over", mark: .icon("sync")) { self.startOver() }]))
    }
    func share() { guard let me else { return }; radio.tones.click(); radio.sharing = ShareItem(title: "Welle sync", text: "Open on your other device to keep Welle in sync\n" + SyncBox.link(me.code)) }

    /* ---------- joining: everything merges both ways, and undo leaves again before anything is sent ---------- */
    func paste() {
        radio.tones.click()
        if let c = UIPasteboard.general.string.flatMap(SyncBox.code) {
            if radio.settings.last == .scan { radio.pop() }
            Task { await join(c) }
        } else { radio.tell("Copy the pairing link first, then paste it") }
    }
    func join(_ code: String) async {
        guard !joining else { return }
        if me?.code == code { radio.tell("Already in sync"); return }
        joining = true
        defer { joining = false }
        do { guard try await SyncBox(code, api: api).get() != nil else { throw SyncBox.Trouble.gone } }
        catch SyncBox.Trouble.gone { radio.tell("That code no longer works. Show a new one"); return }
        catch { radio.tell("Couldn’t reach sync. Try again"); return }
        await idle()
        let prev = me, before = radio.yours
        set(Me(code: code, dev: prev?.dev ?? SyncBox.random(9)))
        pairing = false; hold = .distantFuture
        guard await now(quiet: true) else { set(prev); soon(0); radio.tell("Couldn’t reach sync. Try again"); return }
        hold = Date().addingTimeInterval(5); soon(5.05) // longer than the toast with undo stays
        if let prev { // once undo has passed, the group it left stops listing it
            let old = SyncBox(prev.code, api: api)
            Task {
                try? await Task.sleep(for: .seconds(5.5))
                guard me?.code == code, let r = try? await old.get(), var m = try? old.open(r.d) else { return }
                m.d[prev.dev] = nil; m.by = prev.dev
                _ = try? await old.put(r.v, old.seal(m))
            }
        }
        let had = Set(before.saved.map(\.id)), add = radio.saved.filter { !had.contains($0.id) }.count, other = devices.filter { $0.id != me?.dev }.first
        radio.tones.save()
        radio.tell("Synced with your \(other?.n ?? "other device")" + (add > 0 ? " · \(count(add)) added" : "")) { [weak self] in
            guard let s = self, s.me?.code == code else { return }
            s.set(prev); s.take(before); s.soon(0)
        }
    }
}
