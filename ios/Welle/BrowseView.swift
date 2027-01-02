import SwiftUI

/* clips like clipped(), but leaves room below */
struct Deeper: Shape {
    let by: CGFloat
    func path(in r: CGRect) -> Path { Path(CGRect(x: r.minX, y: r.minY, width: r.width, height: r.height + by)) }
}

/* browse: the search box, the chips, and under them the page of covers or one list */
@MainActor struct BrowseView: View {
    @Environment(Radio.self) private var radio
    @FocusState private var typing: Bool
    @State private var cw: CGFloat = 52 // how wide the word cancel is
    @State private var off: CGFloat = 0 // how far the page is scrolled: the box leaves with it, the chips stay
    let w: CGFloat
    private var g: CGFloat { w >= 900 ? 24 : 16 }

    var body: some View {
        @Bindable var b = radio.browse
        let list = b.seg != nil, side = list ? g - 12 : g
        ZStack(alignment: .top) {
            ScrollView {
                Group { if list { ListPage(under: true) } else { HomePage(w: w - 2 * g, g: g) } }
                    .frame(maxWidth: list ? 664 : .infinity, alignment: .leading).frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, side).padding(.top, 112).padding(.bottom, 40 + radio.deckH)
                    .background(alignment: .top) { ScrollSpy(grip: b.scroll, moved: { y in radio.touchedAt = Date(); let v = min(52, max(0, y)); if v != off, b.turn == nil { off = v } }, turn: { s, x, v in b.swiped(s, x, v, w) }) }
            }
            .scrollIndicators(.hidden)
            .offset(x: b.aside)
            .overlay { if let p = b.turn?.pic { Still(view: p).id(ObjectIdentifier(p)).offset(x: b.turnX).allowsHitTesting(false).accessibilityHidden(true) } } // the page a swipe slides away
            .mask(VStack(spacing: 0) { Color.black; LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 36) })
            .allowsHitTesting(!b.searching).accessibilityHidden(b.searching)
            Chips(g: g).allowsHitTesting(!b.searching).accessibilityHidden(b.searching)
                .padding(.top, 52).background(Tok.bg)
                .overlay(alignment: .bottom) { LinearGradient(colors: [Tok.bg, Tok.bg.opacity(0)], startPoint: .top, endPoint: .bottom).frame(height: 10).offset(y: 10).allowsHitTesting(false) }
                .offset(y: b.searching ? 0 : -off)
            if b.searching { results(b).transition(.identity) }
            box($b.query, b).padding(.horizontal, g).padding(.top, 4).background(Tok.bg) // on top of the results, so they can never cover it
                .offset(y: b.searching ? 0 : -off)
        }
        .clipShape(Deeper(by: 50))
        .geometryGroup() // the results come in while the box is on its way up: without this they'd start where it ends
        .onChange(of: typing) { _, on in
            if on { b.enterSearch() } // scrolling puts the keyboard away, but the search stays until cancel or done
        }
        .onChange(of: b.searching) { _, on in if !on { typing = false } }
        .onChange(of: radio.tuned) { b.landNow() }
        .onChange(of: b.turn == nil) { _, done in
            let v = min(52, max(0, b.scroll.y))
            if done, v != off { withAnimation(radio.still ? nil : .welle) { off = v } } // too short to scroll: the search box comes back
        }
    }

    /* what the search shows, on a sheet that starts under the box and covers the page until it's pulled down */
    private func results(_ b: Browse) -> some View {
        let round: CGFloat = min(20, b.pull), down = b.sink, shade: Double = down > 0 ? 0.06 : 0 // worked out first: xcode 15 can't in one expression
        return ScrollView {
            ListPage(under: false)
                .frame(maxWidth: 664, alignment: .leading).frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, g - 12).padding(.top, 4).padding(.bottom, 40 + radio.deckH)
                .background(alignment: .top) { ScrollSpy(grip: b.sheet, moved: { _ in radio.touchedAt = Date() }, pull: { d, v, end in b.pulled(d, v, end) }) }
        }
        .scrollIndicators(.hidden).scrollDismissesKeyboard(.immediately)
        .background(Tok.bg)
        .overlay(alignment: .top) { LinearGradient(colors: [Tok.bg, Tok.bg.opacity(0)], startPoint: .top, endPoint: .bottom).frame(height: 10).allowsHitTesting(false) }
        .overlay(alignment: .bottom) { LinearGradient(colors: [Tok.bg.opacity(0), Tok.bg], startPoint: .top, endPoint: .bottom).frame(height: 36).allowsHitTesting(false) }
        .animation(b.glide) { // square while it lies still, or the chips would show at its corners
            $0.clipShape(UnevenRoundedRectangle(topLeadingRadius: round, bottomLeadingRadius: 0, bottomTrailingRadius: 0, topTrailingRadius: round))
                .shadow(color: .black.opacity(shade), radius: 12, y: -10).offset(y: down)
        }
        .padding(.top, 60).padding(.bottom, -50) // the search moves the whole view up by 50: this much longer, its fade still meets the player as the page's does
        .allowsHitTesting(!b.leaving)
    }

    private func box(_ q: Binding<String>, _ b: Browse) -> some View {
        let c: CGFloat = b.searching ? -b.lift / 50 : 0 // how much of cancel shows: it gives its room back to the box as the search goes
        return HStack(spacing: 0) {
            TextField("", text: q, prompt: Text(b.chip == .mine || b.chip == .songs ? "Search \(b.chip.name.lowercased())" : "What do you want to listen to?").foregroundStyle(Tok.mute))
                .font(.inter(16)).foregroundStyle(Tok.ink).focused($typing).submitLabel(.search).autocorrectionDisabled().textInputAutocapitalization(.never)
                .onSubmit { if b.term.isEmpty { b.closeSearch() } else { b.remember(); b.typing() } }
                .onChange(of: b.query) { b.typing() }
                .padding(.leading, 44).padding(.trailing, b.query.isEmpty ? 12 : 48).frame(height: 48)
                .overlay(alignment: .leading) { Icon(name: "search", size: 20, line: 2).foregroundStyle(Tok.mute).padding(.leading, 14).allowsHitTesting(false) }
                .background(Tok.sunk, in: RoundedRectangle(cornerRadius: 14))
                .overlay { if typing { RoundedRectangle(cornerRadius: 15).stroke(Tok.or, lineWidth: 2).padding(-1) } }
                .contentShape(Rectangle()).onTapGesture { typing = true }
                .overlay(alignment: .trailing) {
                    if !b.query.isEmpty {
                        Button { radio.tones.click(); b.query = ""; typing = true } label: { Icon(name: "cross", size: 20, line: 2.2).foregroundStyle(Tok.sunk).background { Circle().fill(Tok.mute).frame(width: 17, height: 17) }.frame(width: 44, height: 44) }
                            .buttonStyle(Fade()).padding(.trailing, 2).accessibilityLabel("Clear the search")
                    }
                }
                .accessibilityLabel("Search stations and tags")
            Button { radio.tones.click(); b.closeSearch() } label: {
                Text("Cancel").hidden().overlay(alignment: .trailing) { Text(b.picked ? "Done" : "Cancel") } // one width for both, so the box holds still
                    .font(.inter(16, .medium)).foregroundStyle(Tok.ink).fixedSize().frame(height: 44)
                    .background { GeometryReader { g in Color.clear.onChange(of: g.size.width, initial: true) { _, w in cw = w } } } // not onGeometryChange: xcode 15 has none
            }
            .buttonStyle(Fade()).accessibilityLabel(b.picked ? "Done" : "Cancel")
            .frame(width: (cw + 12) * c, alignment: .trailing).clipped().opacity(c)
            .allowsHitTesting(b.searching && !b.leaving).accessibilityHidden(!b.searching)
        }
        .frame(maxWidth: 640).frame(maxWidth: .infinity, alignment: .leading).frame(height: 48).animation(b.glide, value: c)
    }
}

/* what you've picked comes first, each with its ×, and one ⊕ that saves the mix; then the kinds of tag. a tap on the one you're on goes back to all */
@MainActor struct Chips: View {
    @Environment(Radio.self) private var radio
    let g: CGFloat
    var body: some View {
        let b = radio.browse, listed = [.mine, .songs, .stations].contains(b.chip), picked = listed ? [] : radio.pick.tags
        ScrollViewReader { at in
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(picked, id: \.self) { t in
                        let n = Pick(t.f, t.v).label
                        Button { b.tap(t) } label: { HStack(spacing: 6) { Text(n).font(.inter(14, .medium)); Text("×").font(.inter(17)) }.foregroundStyle(Tok.or).padding(.leading, 14).padding(.trailing, 11).frame(height: 36).background(Tok.chosen, in: Capsule()) }
                            .buttonStyle(Fade()).accessibilityLabel("Remove \(n)").id("pick" + t.key)
                    }
                    if !picked.isEmpty {
                        let on = radio.isSaved(radio.pick), l = radio.pick.label
                        SaveButton(on: on, label: on ? "Remove \(l) from My stations" : "Save \(l) to My stations") { radio.toggleSel(radio.pick) }.padding(EdgeInsets(top: -4, leading: -8, bottom: -4, trailing: 4))
                    }
                    ForEach(b.tabs, id: \.self) { t in
                        let on = t == b.chip
                        Button { b.go(on ? .all : t) } label: { Text(t.name).font(.inter(14, .medium)).foregroundStyle(on ? .white : Tok.ink).padding(.horizontal, 14).frame(height: 36).background(on ? Tok.or : Tok.bg, in: Capsule()).overlay { Capsule().strokeBorder(on ? Tok.or : Tok.rim, lineWidth: 1) }.padding(.vertical, 5).contentShape(Rectangle()).padding(.vertical, -5) }
                            .buttonStyle(Fade()).accessibilityAddTraits(on ? .isSelected : []).id(t.rawValue)
                    }
                }
                .padding(.horizontal, g).padding(.vertical, 8).fixedSize(horizontal: false, vertical: true)
            }
            .scrollIndicators(.hidden).frame(height: 52)
            .onAppear { at.scrollTo(b.chip.rawValue) }
            .onChange(of: b.chip) { _, t in withAnimation(radio.still ? nil : .welle) { at.scrollTo(t.rawValue) } }
            .onChange(of: radio.pick) { _, p in if let t = p.tags.first { withAnimation(.welle) { at.scrollTo("pick" + t.key, anchor: .leading) } } }
        }
        .accessibilityElement(children: .contain).accessibilityLabel("Show")
    }
}

/* ---------- the page of covers ---------- */
@MainActor struct HomePage: View {
    @Environment(Radio.self) private var radio
    @Environment(\.accessibilityReduceMotion) private var still
    let w: CGFloat, g: CGFloat
    var body: some View {
        let b = radio.browse, p = b.page
        VStack(alignment: .leading, spacing: 0) {
            if b.tab == .all {
                Group {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: w >= 852 ? 3 : 2), spacing: 8) { ForEach(p.tiles, id: \.self) { Tile(of: $0) } }.modifier(Enter(i: 0, go: b.opened))
                    if !p.played.isEmpty { stations("Last heard", p.played, .played, all: nil).modifier(Enter(i: 1, go: b.opened)) }
                    if p.you.count > 4 { stations("For you", p.you, .you, all: nil).modifier(Enter(i: 1, go: b.opened)) }
                    if p.mixes.count > 1 { mixed(p.mixes).modifier(Enter(i: 2, go: b.opened)) }
                    if let x = p.heard, p.alike.count > 2 { Swap(id: HeardID(song: x, l: p.alike.prefix(3).map(\.id))) { HeardCard(song: x, alike: p.alike) }.modifier(Enter(i: 2, go: b.opened)) }
                    if let d = b.dawn, p.dawn.count > 1 { DawnBand(at: d, list: p.dawn, g: g, size: w >= 852 ? 168 : 148).modifier(Enter(i: 3, go: b.opened)) }
                    kinds(Array(p.order.prefix(1)), b) // one shelf of tags this high up, so they aren't all at the end
                    if let z = p.theme { ThemeCard(at: z, cards: p.themed, w: min(w, 560)).modifier(Enter(i: 4, go: b.opened)) }
                }
                Group {
                    if let f = p.feat {
                        let id = p.like + "|" + f.id
                        Swap(id: p.like) { Head("More like " + p.like) }.modifier(Enter(i: 2, go: b.opened))
                        Swap(id: id) { Feature(card: f, lands: p.lands).frame(maxWidth: w >= 852 ? 560 : .infinity, alignment: .leading) }.modifier(Enter(i: 3, go: b.opened))
                        Swap(id: id) { shelf(p.kin) }.padding(.top, 14).modifier(Enter(i: 4, go: b.opened))
                    }
                    if p.popular.count > 7 { QuickPicks(list: p.popular, g: g, wide: w + 2 * g).modifier(Enter(i: 5, go: b.opened)) }
                    if p.trending.count > 1 { RiseBand(top: p.trending, all: p.rising, g: g, size: w >= 852 ? 256 : 216).modifier(Enter(i: 6, go: b.opened)) }
                    if !p.up.isEmpty { RiseGenres(all: p.up, g: g, wide: w + 2 * g).modifier(Enter(i: 7, go: b.opened)) }
                    if b.rares?.isEmpty != true { RareCard().modifier(Enter(i: 7, go: b.opened)) }
                    if p.air.count > 1 { VStack(alignment: .leading, spacing: 0) { Head(Facet.land(p.land) + " on the air"); shelf(p.air) }.modifier(Enter(i: 8, go: b.opened)) }
                    kinds(Array(p.order.dropFirst()), b)
                }
            } else if let f = b.tab.facet, let s = b.secs[f] {
                Head(s.total > 0 ? "\(s.total.formatted()) \(s.total == 1 ? f.name.lowercased() : b.tab.name.lowercased())" : b.tab.name, above: 4).modifier(Enter(i: 0, go: b.opened))
                if s.cards.isEmpty { Text("No \(b.tab.name.lowercased()) on these stations.").font(.inter(15)).foregroundStyle(Tok.mute).padding(.vertical, 12) }
                else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: w >= 852 ? 168 : 148), spacing: 14, alignment: .top)], spacing: 20) { ForEach(s.cards) { TagCard(card: $0, shelf: f, size: nil) } }.modifier(Enter(i: 1, go: b.opened))
                    if s.total > 120 { Hint("Showing the 120 biggest. Search to find the rest.") }
                }
            }
        }
    }
    private func kinds(_ fs: [Facet], _ b: Browse) -> some View {
        ForEach(fs, id: \.self) { f in
            if let s = b.secs[f], !s.cards.isEmpty {
                let t = Browse.Tab(rawValue: f.rawValue)!
                VStack(alignment: .leading, spacing: 0) { Head(t.name, all: s.total > 14 ? { b.go(t) } : nil); shelf(s.cards, f) }.modifier(Enter(i: 8, go: b.opened))
            }
        }
    }
    private func shelf(_ c: [Browse.Card], _ f: Facet? = nil) -> some View { Shelf(g: g) { ForEach(c) { TagCard(card: $0, shelf: f, size: w >= 852 ? 168 : 148) } } }
    private func mixed(_ l: [Mix]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Head("Mixed for you")
            Shelf(g: g) { ForEach(l) { MixCard(mix: $0, size: w >= 852 ? 200 : 168) } }
        }
    }
    /* when you heard it, then where it is: the land can be cut short, the time can't */
    private func heardAt(_ s: Station) -> String {
        if radio.playing, radio.tuned == s { return "now · " + s.land }
        guard let z = radio.played.first(where: { $0.s.id == s.id }) else { return s.land }
        return Sync.ago(z.t) + " · " + s.land
    }
    private func stations(_ t: String, _ l: [Station], _ k: Browse.Lists, all: (() -> Void)?) -> some View {
        let l = Array(l.prefix(14)), size: CGFloat = w >= 852 ? 168 : 148
        return VStack(alignment: .leading, spacing: 0) {
            Head(t, all: all)
            Shelf(g: g) { ForEach(l.indices, id: \.self) { i in if i < l.count { Swap(id: l[i].id) { StationCard(s: l[i], list: k, size: size, sub: k == .played ? heardAt(l[i]) : nil) } } } } // by place, not by station: a new one fades in where the old one was
        }
    }
}
/* popular, four rows at a time, so more names fit a screen than covers would. the next four show at the edge */
@MainActor struct QuickPicks: View {
    @Environment(Radio.self) private var radio
    let list: [Station], g: CGFloat, wide: CGFloat
    var body: some View {
        let b = radio.browse, size: CGFloat = min(322, wide * 0.82)
        VStack(alignment: .leading, spacing: 0) {
            Head("Popular stations") { b.show(.popular) }
            Shelf(g: g, inset: 12, gap: 8) { // a row has 12 of its own on each side
                ForEach(0..<(list.count / 4), id: \.self) { i in column(i).frame(width: size) }
            }
        }
    }
    private func column(_ i: Int) -> some View {
        let l = Array(list.dropFirst(i * 4).prefix(4))
        return VStack(spacing: 0) {
            ForEach(l) { s in StationRow(s: s, cover: true, go: { radio.browse.tapStation(s, .popular) }) }
        }
    }
}
/* two tags you like in one picture, their names on a strip across its foot and three of their stations under it */
@MainActor struct MixCard: View {
    @Environment(Radio.self) private var radio
    let mix: Mix, size: CGFloat
    var body: some View {
        let b = radio.browse, of = CoverOf.pick(mix.pick), now = b.isNow(of)
        VStack(alignment: .leading, spacing: 8) {
            CoverView(of: of, size: size, now: now, high: true).overlay(alignment: .bottom) { name(now) }
            Text(mix.names.joined(separator: ", ")).font(.inter(13)).foregroundStyle(Tok.mute).lineLimit(2).multilineTextAlignment(.leading)
        }
        .frame(width: size, alignment: .topLeading)
        .tapHold(shrink: true, { b.tapCard(of) }, hold: { b.holdCard(of) })
        .accessibilityAddTraits(now ? .isSelected : [])
    }
    private func name(_ now: Bool) -> some View {
        Text(mix.pick.label).font(.inter(14, .semibold)).foregroundStyle(now ? Tok.or : Tok.ink).lineLimit(1)
            .padding(.horizontal, 10).frame(maxWidth: .infinity, minHeight: 30, alignment: .leading)
            .background(Tok.bg, in: RoundedRectangle(cornerRadius: 8)).padding(8)
    }
}
/* the day's theme: a tall picture standing a little over its card, beside a title, a line and a few covers */
@MainActor struct ThemeCard: View {
    let at: Theme, cards: [Browse.Card], w: CGFloat
    var body: some View {
        let art: CGFloat = (w * 0.29).rounded()
        words
            .padding(EdgeInsets(top: 22, leading: 18, bottom: 16, trailing: 16))
            .frame(width: max(0, w - art), alignment: .leading).padding(.leading, art)
            .background(Tok.sunk, in: RoundedRectangle(cornerRadius: 20))
            .overlay(alignment: .leading) {
                TallArt(tag: Tag(f: Facet.kind(at.art), v: at.art)).frame(width: art)
                    .clipShape(UnevenRoundedRectangle(topLeadingRadius: 20, bottomLeadingRadius: 20, bottomTrailingRadius: 12, topTrailingRadius: 12))
                    .padding(.top, -14)
            }
            .padding(.top, 44)
            .accessibilityElement(children: .contain).accessibilityLabel(at.title)
    }
    private var words: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(at.title).font(.inter(26, .semibold)).tracking(-0.39).foregroundStyle(Tok.ink).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            Text(at.line).font(.inter(15)).lineSpacing(3).foregroundStyle(Tok.mute).fixedSize(horizontal: false, vertical: true).padding(.top, 6).padding(.bottom, 8)
            Shelf(g: 16) { ForEach(cards) { TagCard(card: $0, shelf: nil, size: 124, ground: Tok.sunk2) } } // the covers run on to the card's edge
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
/* the stations gaining plays in one genre, three rows to a swipe. a chip changes the rows and nothing else, so the chosen one is ink: orange is for what's tuned */
@MainActor struct RiseGenres: View {
    @Environment(Radio.self) private var radio
    let all: [Rising], g: CGFloat, wide: CGFloat
    var body: some View {
        let at = radio.browse.riseG, l: [Station] = Array((all.first { $0.g == at }?.list ?? []).prefix(12)), size: CGFloat = min(322, wide * 0.82)
        VStack(alignment: .leading, spacing: 0) {
            Head("Trending by genre")
            chips(at)
            Swap(id: at) { // another genre starts from its first station
                Shelf(g: g, inset: 12, gap: 8) { ForEach(0..<(l.count / 3), id: \.self) { i in column(Array(l.dropFirst(i * 3).prefix(3))).frame(width: size) } }
            }
        }
        .accessibilityElement(children: .contain).accessibilityLabel("Trending by genre")
    }
    private func chips(_ at: String) -> some View {
        ScrollViewReader { to in
            ScrollView(.horizontal) {
                HStack(spacing: 8) { ForEach(all) { z in chip(z.g, z.g == at) } }.padding(.horizontal, g).padding(.vertical, 4)
            }
            .scrollIndicators(.hidden).frame(height: 44).padding(.horizontal, -g).padding(.bottom, 4)
            .onChange(of: at) { _, x in withAnimation(radio.still ? nil : .welle) { to.scrollTo(x) } }
        }
    }
    private func chip(_ t: String, _ on: Bool) -> some View {
        Button { radio.browse.showRise(t) } label: {
            Text(Txt.title(t)).font(.inter(14, .medium)).foregroundStyle(on ? Tok.bg : Tok.ink).padding(.horizontal, 14).frame(height: 36)
                .background(on ? Tok.ink : Tok.bg, in: Capsule()).overlay { Capsule().strokeBorder(on ? Tok.ink : Tok.rim, lineWidth: 1) }
                .padding(.vertical, 4).contentShape(Rectangle()).padding(.vertical, -4)
        }
        .buttonStyle(Fade()).accessibilityAddTraits(on ? .isSelected : []).id(t)
    }
    private func column(_ l: [Station]) -> some View {
        VStack(spacing: 0) {
            ForEach(l) { s in StationRow(s: s, sub: gained(s), cover: true, go: { radio.browse.tapStation(s, .rising) }) }
        }
    }
    private func gained(_ s: Station) -> String { "+" + s.clicktrend.formatted() + (s.clicktrend == 1 ? " play · " : " plays · ") + s.land }
}
/* a place by the time it is there: its clock, its day in 24 bars and its most played stations. it wears the trending band's surface */
@MainActor struct DawnBand: View {
    @Environment(Radio.self) private var radio
    let at: Dawn, list: [Station], g: CGFloat, size: CGFloat
    var body: some View {
        let l = Array(list.prefix(14))
        VStack(alignment: .leading, spacing: 0) {
            TimelineView(.everyMinute) { t in top(t.date) } // the hour can turn a morning into an afternoon while you look
            Swap(id: at) { Shelf(g: g) { ForEach(l) { s in card(s) } } } // another place starts from its first station
        }
        .padding(.horizontal, g).padding(.top, 22).padding(.bottom, 20).background(Tok.sunk).padding(.horizontal, -g).padding(.top, 28)
        .accessibilityElement(children: .contain).accessibilityLabel(at.title())
    }
    private func top(_ now: Date) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Text(at.title(now)).font(.inter(26, .semibold)).tracking(-0.39).foregroundStyle(Tok.ink).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader)
                Button { radio.browse.nextDawn() } label: {
                    Text("Another").font(.inter(15, .medium)).foregroundStyle(Tok.ink).padding(.horizontal, 18).frame(height: 44).background(Tok.sunk2, in: Capsule()).contentShape(Capsule())
                }
                .buttonStyle(Give()).accessibilityLabel("Another place, further east")
            }
            HStack(spacing: 16) {
                HStack(spacing: 4) {
                    Text(at.clock(now)).font(.inter(14, .medium)).foregroundStyle(Tok.ink)
                    Text("in " + at.city).font(.inter(14)).foregroundStyle(Tok.mute)
                }
                .monospacedDigit().lineLimit(1).frame(maxWidth: .infinity, alignment: .leading).accessibilityElement(children: .combine)
                DayBars(hour: at.hour(now))
            }
        }
        .padding(.bottom, 8)
    }
    private func card(_ s: Station) -> some View {
        let parts = radio.sub(s).components(separatedBy: " · ").filter { $0 != s.land }
        return CardFace(of: .spot(s), name: s.name, sub: parts.isEmpty ? s.land : parts.joined(separator: " · "), now: radio.tuned == s, size: size, ground: Tok.sunk2)
            .tapHold(shrink: true, { radio.browse.tapStation(s, .dawn) }, hold: { radio.openMenu(radio.byId[s.id] ?? s) })
    }
}
/* a day in 24 bars, tall by daylight. the hour is ink, never orange: it's a clock, and nothing here is playing */
@MainActor struct DayBars: View {
    let hour: Int
    var body: some View {
        HStack(alignment: .bottom, spacing: 4) {
            ForEach(0..<24, id: \.self) { h in
                Capsule().fill(h == hour ? Tok.ink : Tok.land).frame(width: h == hour ? 3 : 2, height: tall(h))
            }
        }
        .frame(height: 24, alignment: .bottom).fixedSize().accessibilityHidden(true)
    }
    private func tall(_ h: Int) -> CGFloat {
        let sun = h > 5 && h < 19 ? sin(Double(h - 5) / 14 * Double.pi) : 0
        let t = 6 + 15 * sun
        return CGFloat(h == hour ? max(13, t) : t)
    }
}
/* one thing gives way to another in the same place */
@MainActor struct Swap<I: Hashable, C: View>: View {
    let id: I
    @ViewBuilder let content: C
    var body: some View { ZStack(alignment: .topLeading) { content.id(id).transition(.opacity) } }
}
struct HeardID: Hashable { let song: Song, l: [String] }
/* the page comes in from a little below, one part after another */
@MainActor struct Enter: ViewModifier {
    let i: Int, go: Int
    @Environment(Radio.self) private var radio
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var still
    func body(content: Content) -> some View {
        let beside = radio.browse.turn != nil // swiped in from the side: it's there already
        return content.opacity(on || beside ? 1 : 0).offset(y: on || still || beside ? 0 : 14)
            .onChange(of: go, initial: true) { if beside { on = true; return }; on = false; DispatchQueue.main.async { withAnimation(still ? .easeOut(duration: 0.2) : .welle(0.5).delay(min(Double(i) * 0.04, 0.32))) { on = true } } }
    }
}
@MainActor struct Head: View {
    @Environment(Radio.self) private var radio
    let t: String
    var above: CGFloat = 26, all: (() -> Void)?
    init(_ t: String, above: CGFloat = 26, all: (() -> Void)? = nil) { self.t = t; self.above = above; self.all = all }
    var body: some View {
        HStack(spacing: 4) {
            Text(t).font(.inter(20, .semibold)).tracking(-0.2).foregroundStyle(Tok.ink).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader)
            if let all { Button(action: all) { Text("Show all").font(.inter(14, .medium)).foregroundStyle(Tok.mute).padding(.horizontal, 8).frame(height: 44) }.buttonStyle(Fade()).padding(EdgeInsets(top: -4, leading: 0, bottom: -4, trailing: -8)).accessibilityLabel("Show all: \(t)") }
        }
        .frame(minHeight: 36).padding(.top, above).padding(.bottom, 10)
    }
}
@MainActor struct Shelf<C: View>: View {
    let g: CGFloat
    var inset: CGFloat = 0, gap: CGFloat = 14
    @ViewBuilder let cards: C
    var body: some View {
        ScrollView(.horizontal) { LazyHStack(alignment: .top, spacing: gap) { cards }.scrollTargetLayout().padding(.vertical, 4) }
            .contentMargins(.horizontal, g - inset, for: .scrollContent).scrollTargetBehavior(.viewAligned(limitBehavior: .never)).scrollIndicators(.hidden)
            .padding(.horizontal, -g).fixedSize(horizontal: false, vertical: true)
    }
}
@MainActor struct Tile: View {
    @Environment(Radio.self) private var radio
    let of: CoverOf
    var body: some View {
        let b = radio.browse, now = b.isNow(of), name: String = { if case .pick(let o) = of { return o.label }; return "My stations" }()
        HStack(spacing: 12) {
            CoverView(of: of, size: 56, radius: 0, ground: Tok.sunk2, now: now)
            Text(name).font(.inter(14, .medium)).foregroundStyle(now ? Tok.or : Tok.ink).lineLimit(2).padding(.trailing, 10).frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(height: 56).background(Tok.sunk).clipShape(RoundedRectangle(cornerRadius: 12))
        .tapHold(shrink: true, { b.tapCard(of) }, hold: { b.holdCard(of) }).accessibilityAddTraits(now ? .isSelected : [])
    }
}
@MainActor struct CardFace: View {
    let of: CoverOf, name: String, sub: String, now: Bool, size: CGFloat?
    var wide = false, ground = Tok.sunk
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            CoverView(of: of, size: size, ground: ground, now: now, wide: wide)
            Text(name).font(.inter(15, .medium)).foregroundStyle(now ? Tok.or : Tok.ink).frame(height: 20).padding(.top, 8)
            Text(sub).font(.inter(13)).monospacedDigit().foregroundStyle(Tok.mute).frame(height: 18)
        }
        .lineLimit(1).truncationMode(.tail).frame(width: size, alignment: .leading).accessibilityAddTraits(now ? .isSelected : [])
    }
}
@MainActor struct TagCard: View {
    @Environment(Radio.self) private var radio
    let card: Browse.Card, shelf: Facet?, size: CGFloat?
    var ground = Tok.sunk
    var body: some View {
        let b = radio.browse, of = CoverOf.pick(card.pick)
        CardFace(of: .pick(card.pic ?? card.pick), name: card.name ?? card.pick.label, sub: count(card.count), now: b.isNow(of), size: size, ground: ground)
            .tapHold(shrink: true, { b.tapCard(of, shelf: shelf) }, hold: { b.holdCard(of) })
    }
}
@MainActor struct StationCard: View {
    @Environment(Radio.self) private var radio
    let s: Station, list: Browse.Lists, size: CGFloat
    var sub: String? = nil
    var body: some View {
        CardFace(of: .spot(s), name: s.name, sub: sub ?? radio.sub(s), now: radio.tuned == s, size: size)
            .tapHold(shrink: true, { radio.browse.tapStation(s, list) }, hold: { radio.openMenu(radio.byId[s.id] ?? s) })
    }
}
/* the stations rising fastest, on a band across the page: each one's plays of the day before struck out beside the latest */
@MainActor struct RiseBand: View {
    @Environment(Radio.self) private var radio
    let top: [Station], all: Int, g: CGFloat, size: CGFloat
    var body: some View {
        let b = radio.browse
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                Text("Trending").font(.inter(26, .semibold)).tracking(-0.39).foregroundStyle(Tok.ink).frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader)
                Button { b.show(.trending) } label: { Icon(name: "go", size: 22, line: 2).foregroundStyle(Tok.bg).frame(width: 44, height: 44).background(Tok.ink, in: Circle()).contentShape(Circle()) }.buttonStyle(Give()).accessibilityLabel("Show all: Trending stations")
            }
            Text("Played more than the day before").font(.inter(18, .semibold)).tracking(-0.18).foregroundStyle(Tok.ink).padding(.top, 10)
            Text(all > top.count ? "The first \(top.count) of \(all) stations on the rise." : "Stations on the rise.").font(.inter(14)).monospacedDigit().foregroundStyle(Tok.mute).padding(.top, 2).padding(.bottom, 8)
            Shelf(g: g) { ForEach(top) { RiseCard(s: $0, size: size) } }
        }
        .padding(.horizontal, g).padding(.top, 22).padding(.bottom, 20).background(Tok.sunk).padding(.horizontal, -g).padding(.top, 28)
        .accessibilityElement(children: .contain).accessibilityLabel("Trending stations")
    }
}
@MainActor struct RiseCard: View {
    @Environment(Radio.self) private var radio
    let s: Station, size: CGFloat
    var body: some View {
        let was = max(0, s.clicks - s.clicktrend).formatted(), plays = s.clicks.formatted() + " plays"
        VStack(alignment: .leading, spacing: 2) {
            CardFace(of: .spot(s), name: s.name, sub: radio.sub(s), now: radio.tuned == s, size: size, wide: true, ground: Tok.sunk2)
            if s.clicks > 0 {
                HStack(alignment: .firstTextBaseline, spacing: 6) { Text(was).font(.inter(13)).strikethrough().foregroundStyle(Tok.mute); Text(plays).font(.inter(15, .semibold)).foregroundStyle(Tok.ink) }
                    .monospacedDigit().lineLimit(1).accessibilityElement(children: .ignore).accessibilityLabel("\(plays), up from \(was)")
            }
        }
        .tapHold(shrink: true, { radio.browse.tapStation(s, .trending) }, hold: { radio.openMenu(radio.byId[s.id] ?? s) })
    }
}

/* the last song you kept that leads somewhere, over three stations like it. the song opens its menu, a station tunes the scale to all of them */
@MainActor struct HeardCard: View {
    @Environment(Radio.self) private var radio
    let song: Song, alike: [Station]
    private var why: String { song.f == 1 ? "Because you starred" : "Because you heard" }
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                SongCover(id: song.c, size: 84, radius: 10, ground: Tok.sunk2)
                VStack(alignment: .leading, spacing: 2) {
                    Text(why).font(.inter(13)).foregroundStyle(Tok.mute)
                    Text(song.b).font(.inter(18, .semibold)).tracking(-0.18).foregroundStyle(Tok.ink)
                    Text(song.a).font(.inter(13)).foregroundStyle(Tok.mute)
                }.lineLimit(1).truncationMode(.tail).frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(EdgeInsets(top: 8, leading: 12, bottom: 12, trailing: 12)).tapHold({ radio.songMenu(song) }, hold: { radio.songMenu(song) })
            ForEach(alike.prefix(3)) { s in
                StationRow(s: s, cover: true, ground: Tok.sunk2, go: { radio.browse.tapAlike(s) })
            }
        }
        .padding(EdgeInsets(top: 8, leading: 4, bottom: 6, trailing: 4)).background(Tok.sunk, in: RoundedRectangle(cornerRadius: 20)).frame(maxWidth: 560, alignment: .leading).padding(.top, 28)
        .accessibilityElement(children: .contain).accessibilityLabel(why + " " + song.b)
    }
}

/* one little-played station at a time, with another a tap away. they're asked for when the card comes near */
@MainActor struct RareCard: View {
    @Environment(Radio.self) private var radio
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        let b = radio.browse, z = b.rare, now = z != nil && radio.tuned == z?.s, on = now && radio.playing, name = z.map { radio.names[$0.s.id] ?? $0.s.orig } ?? ""
        VStack(alignment: .leading, spacing: 0) {
            Text("Rarely heard").font(.inter(20, .semibold)).tracking(-0.2).foregroundStyle(Tok.ink).accessibilityAddTraits(.isHeader)
            Text("One at a time, from the stations few people play.").font(.inter(14)).foregroundStyle(Tok.mute).padding(.top, 3).padding(.bottom, 10)
            ZStack {
                if let z { face(z, name, now).id(z.s.id).transition(.asymmetric(insertion: still ? .opacity : .opacity.combined(with: .offset(x: 12)), removal: .identity)) }
                else { VStack(spacing: 0) { RoundedRectangle(cornerRadius: 16).fill(Tok.sunk).aspectRatio(16 / 9, contentMode: .fit); Color.clear.frame(height: 74) } } // its room, so nothing moves when it comes
            }
            .animation(still ? .easeOut(duration: 0.2) : .welle(0.34), value: z?.s.id)
            .overlay(alignment: .bottomTrailing) {
                if z != nil {
                    HStack(spacing: 10) {
                        Button { b.nextRare() } label: { Text("Another").font(.inter(15, .medium)).foregroundStyle(Tok.ink).padding(.horizontal, 18).frame(height: 44) }.buttonStyle(Sunk(radius: 22)).accessibilityLabel("Another rarely heard station")
                        PlayButton(playing: on, label: (on ? "Pause " : "Play ") + name) { b.tapRare() }
                    }.padding(.bottom, 8)
                }
            }
            .frame(maxWidth: 560, alignment: .leading)
        }
        .padding(.top, 28)
        .background { GeometryReader { at in let near = at.frame(in: .global).minY < radio.screenH + 600; Color.clear.onChange(of: near, initial: true) { _, n in if n { b.fetchRare() } } } }
        .onChange(of: radio.tuned) { b.followRare() }
    }
    private func face(_ z: Rare, _ name: String, _ now: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            CoverView(of: .spot(z.s), radius: 16, now: now, wide: true)
            VStack(alignment: .leading, spacing: 0) {
                Text(name).font(.inter(18, .semibold)).tracking(-0.18).foregroundStyle(now ? Tok.or : Tok.ink).frame(height: 23)
                Text(radio.sub(z.s)).frame(height: 18).padding(.top, 2)
                Text("Last heard " + z.ago()).frame(height: 18)
            }
            .font(.inter(13)).foregroundStyle(Tok.mute).lineLimit(1).truncationMode(.tail).frame(height: 62, alignment: .top).padding(.top, 12).padding(.trailing, 172)
        }
        .frame(maxWidth: .infinity, alignment: .leading).tapHold({ radio.browse.tapRare() }, hold: { radio.browse.holdRare() }).accessibilityAddTraits(now ? .isSelected : [])
    }
}

/* the big card: the tag closest to what you like, with save and play */
@MainActor struct Feature: View {
    @Environment(Radio.self) private var radio
    let card: Browse.Card, lands: String
    var body: some View {
        let b = radio.browse, o = card.pick, of = CoverOf.pick(o), now = b.isNow(of), saved = radio.isSaved(o), l = o.label, on = now && radio.playing
        VStack(spacing: 14) {
            HStack(spacing: 16) {
                CoverView(of: of, size: 112, ground: Tok.sunk2, now: now)
                VStack(alignment: .leading, spacing: 2) {
                    Text(l).font(.inter(18, .semibold)).tracking(-0.18).foregroundStyle(now ? Tok.or : Tok.ink)
                    Group { Text(o.tags.first?.f.name ?? ""); Text(count(radio.countOf(o))).monospacedDigit() }.font(.inter(13)).foregroundStyle(Tok.mute)
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
            .tapHold({ b.tapCard(of) }, hold: { b.holdCard(of) })
            HStack(spacing: 8) {
                Text("Mostly " + lands).font(.inter(13)).foregroundStyle(Tok.mute).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                SaveButton(on: saved, label: saved ? "Remove \(l) from My stations" : "Save \(l) to My stations") { radio.toggleSel(o) }
                PlayButton(playing: on, label: on ? "Pause" : "Play \(l)") { if now { radio.togglePause() } else { b.tapCard(of) } }
            }
        }
        .padding(16).background { RoundedRectangle(cornerRadius: 20).fill(Tok.sunk).onTapGesture { b.tapCard(of) } }
    }
}

/* ---------- the lists and the search: rows, under a heading that plays the whole list ---------- */
@MainActor struct ListPage: View {
    @Environment(Radio.self) private var radio
    let under: Bool // the page behind a search: the whole list, whatever is typed
    private func term(_ b: Browse) -> String { under ? "" : b.term }
    private func words(_ b: Browse) -> [String] { under ? [] : b.words }
    var body: some View {
        let b = radio.browse
        LazyVStack(alignment: .leading, spacing: 0) {
            if under { heading(b) } else { recents(b) }
            if !under, b.term.isEmpty {
                if b.seg == .songs { Hint("Search songs, artists and stations.") }
                else if radio.recent.isEmpty { Hint(b.tab == .mine ? "Search my stations." : b.seg.map { "Search \($0.name.lowercased())." } ?? "Search stations, genres, moods, languages and countries.") }
            } else {
                switch b.seg {
                case .songs: songs(b)
                case .mine: mine(b)
                case .some(let l): stations(b, l)
                case nil: results(b)
                }
            }
        }
    }

    @ViewBuilder private func heading(_ b: Browse) -> some View {
        if let l = b.seg {
            HStack(spacing: 8) {
                Text(l.name).font(.inter(20, .semibold)).tracking(-0.2).foregroundStyle(Tok.ink).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader)
                if l == .songs {
                    if !radio.songs.isEmpty { Button { radio.songsMenu() } label: { Icon(name: "more", size: 20, line: 2.2).foregroundStyle(Tok.ink).frame(width: 40, height: 40) }.buttonStyle(Sunk()).accessibilityLabel("More: copy all songs or clear them") }
                } else if !b.pool(l).isEmpty { let on = b.listOn && radio.playing; PlayButton(playing: on, label: on ? "Pause" : "Play \(l.name)") { b.playList() } }
            }
            .frame(minHeight: 44).padding(.top, 4).padding(.horizontal, 12)
            if l == .songs, !radio.songs.isEmpty { Seg(items: [(false, "All"), (true, "Starred")], on: b.starOnly) { b.showStarred($0) }.padding(.top, 8).padding(.horizontal, 12) }
            if b.tab == .stations { Seg(items: [Browse.Lists.popular, .trending, .near, .me].map { ($0, $0.name) }, on: b.st) { b.show($0) }.padding(.top, 8).padding(.horizontal, 12) }
        }
    }
    @ViewBuilder private func recents(_ b: Browse) -> some View {
        let l = b.recents
        if !l.isEmpty {
            HStack {
                Text("Recent searches").font(.inter(13)).foregroundStyle(Tok.mute); Spacer()
                if b.term.isEmpty || !b.typed { Button { radio.tones.click(); b.setRecent([]) } label: { Text("Clear").font(.inter(13, .medium)).foregroundStyle(Tok.mute).padding(.leading, 8).frame(height: 44) }.buttonStyle(Fade()).padding(.vertical, -12) }
            }.padding(EdgeInsets(top: 20, leading: 12, bottom: 6, trailing: 12))
            ForEach(l, id: \.self) { r in
                HStack(spacing: 4) {
                    Button { radio.tones.click(); b.query = r; b.typed = true; b.remember() } label: { HStack(spacing: 12) { RowText(title: r); Icon(name: "fill", size: 20, line: 2).foregroundStyle(Tok.mute) }.rowBox() }.buttonStyle(RowPress())
                    Button { b.setRecent(radio.recent.filter { $0 != r }) } label: { Text("×").font(.inter(18)).foregroundStyle(Tok.ink).frame(width: 36, height: 36).background(Tok.sunk, in: Circle()).padding(4).contentShape(Circle()) }.buttonStyle(Fade()).padding(.trailing, 4).accessibilityLabel("Remove \(r)")
                }
            }
        }
    }
    @ViewBuilder private func mine(_ b: Browse) -> some View {
        let ws = words(b), sf = radio.sels.filter { o in let l = Txt.norm(o.label); return ws.allSatisfy(l.contains) }, st = radio.mine.filter { Browse.hit($0.hay, ws) }
        if !sf.isEmpty {
            Sec("Saved filters · \(sf.count)")
            ForEach(sf, id: \.key) { o in
                let now = radio.scope?.kind == .pick && radio.pick.key == o.key
                HStack(spacing: 12) { CoverView(of: .pick(o), size: 44, radius: 8, now: now); RowText(title: o.label, sub: "Saved filter · " + count(radio.countOf(o)), on: now) }.rowBox()
                    .tapHold({ radio.tones.click(); radio.tune(o) }, hold: { radio.selMenu(o) })
            }
        }
        if !st.isEmpty {
            Sec("Stations · \(st.filter { radio.savedIDs.contains($0.id) }.count)")
            ForEach(st) { s in
                let on = radio.savedIDs.contains(s.id)
                HStack(spacing: 4) {
                    StationRow(s: s, mark: false, dim: !on, cover: true) { radio.playFrom(s, .saved, label: "My stations") }
                    Button { radio.toggleCheck(s) } label: { SaveRing(on: on, size: 22, ring: 1.6).frame(width: 44, height: 44).contentShape(Circle()) }.buttonStyle(Fade()).padding(.trailing, 4)
                        .accessibilityLabel(on ? "Remove \(s.name) from My stations" : "Add \(s.name) back to My stations")
                }
            }
        }
        if sf.isEmpty, st.isEmpty { Empty(ws.isEmpty ? "Nothing here yet. Long-press a station’s name to add it, or save a filter." : "No matches.") }
    }
    @ViewBuilder private func stations(_ b: Browse, _ l: Browse.Lists) -> some View {
        if l == .me, b.here == nil || b.geo != .on {
            if term(b).isEmpty {
                Button { radio.tones.click(); b.locate() } label: { HStack(spacing: 12) { Icon(name: "pin").foregroundStyle(Tok.mute); RowText(title: "Use my location", sub: b.geo == .asking ? "Finding you…" : b.geo == .denied ? "Location is off for Welle on this device" : "Your location stays on this device") }.rowBox() }
                    .buttonStyle(RowPress()).disabled(b.geo == .asking)
            }
        } else {
            let st = b.rows(l, words(b))
            Sec(st.isEmpty ? "No stations match" : term(b).isEmpty ? b.head(l) : (st.count >= 100 ? "100+" : "\(st.count)") + " results")
            ForEach(st) { s in StationRow(s: s, cover: true, go: { b.pickRow(s, l, st) }) }
        }
    }
    @ViewBuilder private func results(_ b: Browse) -> some View {
        let f = b.found
        if !f.tags.isEmpty {
            Sec("Tags")
            ForEach(f.tags, id: \.tag) { t, n in
                let of = CoverOf.pick(Pick(t.f, t.v)), now = b.isNow(of)
                HStack(spacing: 12) { CoverView(of: of, size: 44, radius: 8, now: now); RowText(title: Pick(t.f, t.v).label, sub: t.f.name, on: now); Text(n.formatted()).font(.inter(14)).monospacedDigit().foregroundStyle(Tok.mute) }
                    .rowBox().tapHold({ b.remember(); b.tapCard(of) }, hold: { b.holdCard(of) }).accessibilityAddTraits(now ? .isSelected : [])
            }
        }
        if !f.stations.isEmpty { Sec("Stations · " + (f.stations.count >= 100 ? "100+" : "\(f.stations.count)")); ForEach(f.stations) { s in StationRow(s: s, cover: true, go: { b.pickFound(s) }) } }
        else if f.state == .none { Sec("No stations match") }
        switch f.state {
        case .asking: Sec("Searching all of Radio Browser…")
        case .failed: Sec("Couldn’t search all of Radio Browser. Try again in a moment")
        case .done where !f.far.isEmpty: Sec("More stations · " + (f.far.count >= 100 ? "100+" : "\(f.far.count)")); ForEach(f.far) { s in StationRow(s: s, cover: true, go: { b.pickFound(s) }, hold: { b.holdFound(s) }) }
        case .done where f.stations.isEmpty: Sec("No stations match")
        default: EmptyView()
        }
    }

    /* what you've heard, by day, with the one playing on top. a tap opens the song's menu, since a song isn't a station to tune */
    private struct Line: Identifiable { let song: Song?, day: String, now: Bool; var id: String { song.map { $0.s + String($0.t.timeIntervalSince1970) } ?? "day" + day } }
    private func starred(_ b: Browse) -> Bool { b.starOnly && term(b).isEmpty } // a search looks through them all
    private func lines(_ b: Browse) -> [Line] {
        let ws = words(b), only = starred(b)
        let hit = { (x: Song) -> Bool in if only, x.f != 1 { return false }; let h = Txt.norm(x.a + " " + x.b + " " + (radio.names[x.s] ?? x.n)); return ws.allSatisfy(h.contains) }
        var out: [Line] = [], day = "", cur: Song?
        if let s = radio.tuned, let g = radio.song, !radio.songOf(s).isEmpty {
            cur = radio.songRec(s, g)
            if hit(cur!) { out += [Line(song: nil, day: "Now", now: false), Line(song: cur, day: "", now: true)] }
        }
        for x in radio.songs where x != cur && hit(x) { let d = Songs.day(x.t); if d != day { day = d; out.append(Line(song: nil, day: d, now: false)) }; out.append(Line(song: x, day: "", now: false)) }
        return out
    }
    @ViewBuilder private func songs(_ b: Browse) -> some View {
        let l = lines(b)
        ForEach(l) { z in
            if let x = z.song {
                HStack(spacing: 4) {
                    HStack(spacing: 12) { SongCover(id: x.c); RowText(title: x.b, sub: x.a + " · " + (radio.names[x.s] ?? x.n), on: z.now); Text(x.t.formatted(date: .omitted, time: .shortened)).font(.inter(14)).monospacedDigit().foregroundStyle(Tok.mute) }
                        .rowBox().tapHold({ radio.songMenu(x) }, hold: { radio.songMenu(x) })
                    Button { radio.star(x) } label: { StarMark(on: x.f == 1).frame(width: 44, height: 44).contentShape(Circle()) }.buttonStyle(Fade()).padding(.trailing, 4)
                        .accessibilityLabel("Star \(x.b)").accessibilityAddTraits(x.f == 1 ? .isSelected : [])
                }
            } else { Sec(z.day) }
        }
        if l.isEmpty { Empty(starred(b) ? "No starred songs yet. Tap the star beside a song to keep it here." : term(b).isEmpty ? "No songs yet. Songs you hear are kept here, when the station says what’s playing." : "No matches.") }
    }
}
