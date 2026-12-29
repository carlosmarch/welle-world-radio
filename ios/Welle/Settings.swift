import SwiftUI

extension Radio {
    func openSettings() {
        endGhosts(); browse.leaveSearch(); tones.click()
        if deckL > 0 { setLevel(0, quiet: true) }
        withAnimation(still ? .easeOut(duration: 0.15) : .welle(0.34)) { settings = [.settings] }
    }
    func closeSettings() { guard !settings.isEmpty else { return }; tones.click(); withAnimation(still ? .easeOut(duration: 0.15) : .welle(0.34)) { settings = [] } }
    func push(_ p: SettingsPage) { tones.click(); withAnimation(still ? .easeOut(duration: 0.15) : .welle(0.34)) { settings.append(p) } }
    func pop() { guard settings.count > 1 else { return }; tones.click(); withAnimation(still ? .easeOut(duration: 0.15) : .welle(0.24)) { _ = settings.removeLast() } }
}

/* settings rises from behind the player and stops above it, so the one player stays at hand. on a wide screen it's a panel on the right */
@MainActor struct SettingsSheet: View {
    @Environment(Radio.self) private var radio
    let size: CGSize
    @State private var down: CGFloat = 0 // dragged down to close; the top screen dragged right to go back
    @State private var over: CGFloat = 0

    var body: some View {
        let open = !radio.settings.isEmpty, side = size.width >= 900, w = side ? 420 : size.width
        ZStack(alignment: side ? .topTrailing : .top) {
            if open { Color.black.opacity((side ? 0.08 : 0.18) * (1 - Double(down / max(1, size.height)))).ignoresSafeArea().onTapGesture { radio.closeSettings() }.transition(.opacity) }
            if open {
                ZStack {
                    ForEach(Array(radio.settings.enumerated()), id: \.element) { i, p in
                        let top = i == radio.settings.count - 1
                        SettingsScreen(page: p, before: i > 0 ? radio.settings[i - 1] : nil, pull: { y, v, end in pull(y, v, end, size.height) }, back: { x, v, end in swipe(x, v, end, w) })
                            .background(Tok.bg).shadow(color: .black.opacity(i > 0 ? 0.1 : 0), radius: 16, x: -12)
                            .offset(x: top ? over : -(1 - over / max(1, w)) * w * 0.3)
                            .transition(i > 0 ? .move(edge: .trailing) : .identity).zIndex(Double(i)).accessibilityHidden(!top).allowsHitTesting(top)
                    }
                }
                .frame(width: w).frame(maxHeight: .infinity).clipShape(RoundedRectangle(cornerRadius: side ? 20 : 0))
                .shadow(color: .black.opacity(0.18), radius: 25, y: 18).padding(side ? 12 : 0)
                .offset(y: down)
                .transition(radio.still ? .opacity : side ? .move(edge: .trailing) : .move(edge: .bottom))
                .accessibilityAddTraits(.isModal).accessibilityAction(.escape) { if radio.settings.count > 1 { radio.pop() } else { radio.closeSettings() } }
            }
        }
        .onChange(of: open) { _, o in if o { down = 0; over = 0 } }
    }
    /* one level in, swipe right to go back: the screen follows the finger */
    private func swipe(_ x: CGFloat, _ v: CGFloat, _ end: Bool, _ w: CGFloat) {
        guard radio.settings.count > 1 else { return }
        if !end { over = x; return }
        if v > 0.4 || (v > -0.4 && x > w * 0.35) { radio.pop(); withAnimation(.welle(0.24)) { over = 0 } } else { withAnimation(.welle(0.22)) { over = 0 } }
    }
    private func pull(_ y: CGFloat, _ v: CGFloat, _ end: Bool, _ h: CGFloat) {
        guard size.width < 900 else { return }
        if !end { down = y; return }
        if v > 0.4 || (v > -0.4 && y > h * 0.4) { radio.closeSettings() } else { withAnimation(.welle(0.34)) { down = 0 } }
    }
}

@MainActor struct SettingsScreen: View {
    @Environment(Radio.self) private var radio
    let page: SettingsPage, before: SettingsPage?
    let pull: (CGFloat, CGFloat, Bool) -> Void, back: (CGFloat, CGFloat, Bool) -> Void
    @State private var way: Bool? // of a drag on the header: down (true) or to the right
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                if let before { Button { radio.pop() } label: { Icon(name: "back", size: 20, line: 2.2).foregroundStyle(Tok.ink).frame(width: 40, height: 40) }.buttonStyle(Sunk()).padding(.leading, -4).accessibilityLabel("Back to \(before.title)") }
                Text(page.title).font(.inter(20, .semibold)).tracking(-0.2).foregroundStyle(Tok.ink).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader)
                if page == .sync, radio.sync.me != nil { Button { radio.sync.menu() } label: { Icon(name: "more", size: 20, line: 2.2).foregroundStyle(Tok.ink).frame(width: 40, height: 40) }.buttonStyle(Sunk()).accessibilityLabel("More: stop syncing on this device or start over") }
                Button { radio.closeSettings() } label: { Text("Done").font(.inter(15, .medium)).foregroundStyle(Tok.ink).padding(.horizontal, 16).frame(height: 40) }.buttonStyle(Sunk())
            }
            .padding(EdgeInsets(top: 8, leading: 16, bottom: 4, trailing: 16)).frame(maxWidth: 672, minHeight: 60).frame(maxWidth: .infinity).contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 10, coordinateSpace: .global).onChanged { g in
                let x = g.translation.width, y = g.translation.height
                if way == nil { if y > abs(x) { way = true } else if x > abs(y) * 1.3 { way = false } }
                if way == true { pull(max(0, y), 0, false) } else if way == false { back(max(0, x), 0, false) }
            }.onEnded { g in
                if way == true { pull(max(0, g.translation.height), g.velocity.height / 1000, true) } else if way == false { back(max(0, g.translation.width), g.velocity.width / 1000, true) }
                way = nil
            })
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    switch page {
                    case .settings: Main()
                    case .hidden: HiddenStations()
                    case .tags: HiddenTags()
                    case .sync: SyncScreen()
                    case .scan: ScanScreen()
                    }
                }
                .frame(maxWidth: 656).frame(maxWidth: .infinity).padding(EdgeInsets(top: 4, leading: 8, bottom: 24, trailing: 8))
                .background(alignment: .top) { ScrollSpy(pull: pull, back: before == nil ? nil : back) }
            }
        }
    }

    @MainActor struct Main: View {
        @Environment(Radio.self) private var radio
        @Environment(\.openURL) private var open
        var body: some View {
            HStack(spacing: 14) {
                Logo()
                VStack(alignment: .leading, spacing: 0) {
                    Text("Welle").font(.inter(18, .semibold)).tracking(-0.18).foregroundStyle(Tok.ink)
                    Text("Say \(Text("VEL-uh").foregroundColor(Tok.ink)), German for \(Text("wave").foregroundColor(Tok.ink))").font(.inter(13)).foregroundStyle(Tok.mute).padding(.top, 2)
                    Text(radio.all.isEmpty ? "World radio" : "\(radio.all.count.formatted()) live stations · world radio").font(.inter(13)).foregroundStyle(Tok.mute).padding(.top, 2)
                }
                Spacer(minLength: 0)
            }
            .padding(14).background(Tok.sunk, in: RoundedRectangle(cornerRadius: 16)).padding(EdgeInsets(top: 8, leading: 4, bottom: 4, trailing: 4)).accessibilityElement(children: .combine)

            Sec("Appearance")
            Seg(items: Theme.allCases.map { ($0, $0.label) }, on: radio.theme) { radio.theme = $0; radio.tones.click() }.padding(EdgeInsets(top: 4, leading: 8, bottom: 8, trailing: 8))

            Sec("Hidden")
            if radio.hidden.isEmpty, radio.hiddenTags.isEmpty { Hint("Stations and tags you hide show up here, so you can bring them back.") }
            if !radio.hidden.isEmpty { row("hide", "Hidden stations", n: radio.hidden.count, end: "chevron") { radio.push(.hidden) } }
            if !radio.hiddenTags.isEmpty { row("tag", "Hidden tags", n: radio.hiddenTags.count, end: "chevron") { radio.push(.tags) } }

            if !radio.taste.t.isEmpty { Sec("For you"); row("tune", "Start suggestions over", "What it learned stays on this device") { radio.forgetTaste() } }

            Sec("Share")
            if let s = radio.tuned { let o = radio.scope?.kind == .pick ? radio.pick : nil; row("share", "Share this station", [s.orig, o?.label].compactMap { $0 }.joined(separator: " · ")) { radio.share(s, o) } }
            row("share", "Share Welle", "Send someone the whole radio") { radio.share(nil, nil) }

            Sec("Sync")
            row("sync", "Keep devices in sync", radio.sync.line, end: "chevron") { radio.sync.pairing = false; radio.push(.sync) } // the pairing code shows again only when asked

            Sec("Help")
            row("news", "What’s new", "Version \(Release.all[0].version)" + (Release.all.count > 1 ? ", and every one before it" : ""), end: "chevron") { radio.tones.click(); radio.openNews() }
            row("tour", "Take the tour", "A quick look at how Welle works", end: "chevron") { radio.closeSettings(); radio.startTour() }

            row("help", "Support", "Questions, problems and stations", end: "out") { go("https://welle-radio.netlify.app/support.html") }

            Sec("About")
            row("locked", "Privacy", "What stays here, and what doesn’t", end: "out") { go("https://welle-radio.netlify.app/privacy.html") }
            row("sys", "Design system", "Brand, colour, type and components", end: "out") { go("https://welle-radio.netlify.app/system.html") }
            row("github", "Star on GitHub", "Welle is open source", end: "out") { go("https://github.com/carlosmarch/welle-world-radio") }
            row("data", "Station data", "From Radio Browser, the free open directory", end: "out") { go("https://www.radio-browser.info/") }
        }
        private func go(_ u: String) { if let u = URL(string: u) { open(u) } }
        private func row(_ icon: String, _ t: String, _ sub: String? = nil, n: Int? = nil, end: String? = nil, act: @escaping () -> Void) -> some View {
            IcoRow(icon: icon, title: t, sub: sub, n: n, end: end, act: act)
        }
    }
    @MainActor struct HiddenStations: View {
        @Environment(Radio.self) private var radio
        var body: some View {
            if radio.hidden.isEmpty { Empty("Nothing hidden. Long-press a station name to hide it.") }
            ForEach(radio.hidden, id: \.id) { h in
                let s = radio.byId[h.id], name = radio.names[h.id] ?? (h.name.isEmpty ? s?.orig ?? "Station" : h.name)
                Back(title: name, sub: h.country.isEmpty ? s?.country ?? "" : h.country) { radio.tones.click(); radio.show([h.id]); radio.tell("\(name) is back") }
            }
            if radio.hidden.count > 1 { All(n: radio.hidden.count) { let n = radio.hidden.count; radio.tones.click(); radio.show(radio.hidden.map(\.id)); radio.tell("\(n) stations are back") } }
        }
    }
    @MainActor struct HiddenTags: View {
        @Environment(Radio.self) private var radio
        var body: some View {
            if radio.hiddenTags.isEmpty { Empty("Nothing hidden. Long-press a tag in Browse to hide it.") }
            ForEach(radio.hiddenTags, id: \.self) { h in Back(title: h.f.label(h.v), sub: h.f.name) { radio.tones.click(); radio.showTags([h.tag]); radio.tell("\(h.f.label(h.v)) is back") } }
            if radio.hiddenTags.count > 1 { All(n: radio.hiddenTags.count) { let n = radio.hiddenTags.count; radio.tones.click(); radio.showTags(radio.hiddenTags.map(\.tag)); radio.tell("\(n) tags are back") } }
        }
    }
    @MainActor struct Back: View {
        let title: String, sub: String, show: () -> Void
        var body: some View {
            HStack(spacing: 12) {
                RowText(title: title, sub: sub)
                Button(action: show) { Text("Show").font(.inter(14, .medium)).foregroundStyle(Tok.ink).padding(.horizontal, 12).frame(height: 36) }.buttonStyle(Sunk(radius: 18)).padding(.vertical, 4).contentShape(Rectangle()).accessibilityLabel("Show \(title)")
            }.padding(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 8)).frame(minHeight: 56)
        }
    }
    @MainActor struct All: View { let n: Int, act: () -> Void; var body: some View { Button(action: act) { Text("Show all \(n)").font(.inter(16, .semibold)).foregroundStyle(Tok.or).rowBox() }.buttonStyle(RowPress()) } }
}

/* a row that leads with an icon. without an action it's information, not a button */
@MainActor struct IcoRow: View {
    let icon: String, title: String
    var sub: String? = nil, n: Int? = nil, end: String? = nil
    var act: (() -> Void)? = nil
    var body: some View { if let act { Button(action: act) { row }.buttonStyle(RowPress()) } else { row.accessibilityElement(children: .combine) } }
    private var row: some View {
        HStack(spacing: 12) {
            Icon(name: icon, accent: Tok.or).foregroundStyle(Tok.mute)
            RowText(title: title, sub: sub)
            if let n { Text("\(n)").font(.inter(14)).monospacedDigit().foregroundStyle(Tok.mute) }
            if let end { Icon(name: end, size: 20, line: 2).foregroundStyle(Tok.mute).padding(.trailing, -4) }
        }.rowBox()
    }
}

/* the tuning scale, reduced to a mark */
@MainActor struct Logo: View {
    var body: some View {
        Canvas { c, _ in
            for (x, a) in [(8.0, 0.25), (15, 0.5), (34.6, 0.5), (41.6, 0.25)] { c.fill(Path(roundedRect: CGRect(x: x, y: 30, width: 2.4, height: 9), cornerRadius: 1.2), with: .color(Tok.ink.opacity(a))) }
            c.fill(Path(roundedRect: CGRect(x: 23.8, y: 11, width: 4.4, height: 29), cornerRadius: 2.2), with: .color(Tok.or))
        }.frame(width: 52, height: 52).background(Tok.bg, in: RoundedRectangle(cornerRadius: 13)).accessibilityHidden(true)
    }
}
