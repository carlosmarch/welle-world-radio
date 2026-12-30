import SwiftUI

/* what's new: the latest additions, kept in settings, with every release under them. people who already know welle hear of them once, on a card (Announcement). for the next one rewrite top, add its card and raise the number, as in the web app */
enum News {
    static let number = 2
    static func media(_ f: String) -> URL? { URL(string: "https://welle-radio.netlify.app/media/" + f) }
}
@MainActor struct NewsView: View {
    @Environment(Radio.self) private var radio
    @Environment(\.colorScheme) private var scheme
    @State private var down: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            let side = geo.size.width >= 900, g: CGFloat = side ? 32 : 24, th = scheme == .dark ? "dark" : "light"
            ZStack(alignment: side ? .center : .bottom) {
                if radio.newsOpen { Color.black.opacity(0.52 * (1 - Double(down / max(1, geo.size.height)))).ignoresSafeArea().onTapGesture { radio.closeNews() }.transition(.opacity) }
                if radio.newsOpen {
                    VStack(spacing: 0) {
                        HStack {
                            Text("What’s new").font(.inter(14)).foregroundStyle(Tok.mute); Spacer()
                            Button { radio.closeNews() } label: { Icon(name: "close", size: 22, line: 2).foregroundStyle(Tok.ink).frame(width: 44, height: 44) }.buttonStyle(Fade()).accessibilityLabel("Close")
                        }
                        .padding(EdgeInsets(top: 16, leading: g, bottom: 4, trailing: 14))
                        .overlay(alignment: .top) { if !side { Capsule().fill(Tok.land).frame(width: 40, height: 4).padding(.top, 8) } }
                        .contentShape(Rectangle())
                        .gesture(DragGesture(minimumDistance: 10, coordinateSpace: .global).onChanged { v in if !side { down = max(0, v.translation.height) } }.onEnded { v in pull(max(0, v.translation.height), v.velocity.height / 1000, true, geo.size.height) })
                        GeometryReader { box in
                            ScrollView {
                                VStack(alignment: .leading, spacing: 0) {
                                    top(th, max(272, box.size.height - 52 - 112)) // but for the first line of the releases, which shows there is more below
                                    Releases(theme: th)
                                }
                                .padding(.horizontal, g).padding(.bottom, 20)
                                .background(alignment: .top) { ScrollSpy(pull: { y, v, end in if !side { pull(y, v, end, geo.size.height) } }) }
                            }
                        }
                    }
                    .background { UnevenRoundedRectangle(topLeadingRadius: 20, bottomLeadingRadius: side ? 20 : 0, bottomTrailingRadius: side ? 20 : 0, topTrailingRadius: 20).fill(Tok.bg).shadow(color: .black.opacity(0.25), radius: 25, y: 18).ignoresSafeArea(edges: side ? [] : .bottom) }
                    .frame(maxWidth: side ? 520 : .infinity).frame(height: side ? min(720, geo.size.height - 64) : geo.size.height - 48)
                    .offset(y: down).transition(radio.still || side ? .opacity : .move(edge: .bottom).combined(with: .offset(y: 40)))
                    .accessibilityAddTraits(.isModal).accessibilityAction(.escape) { radio.closeNews() }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: side ? .center : .bottom)
        }
        .onChange(of: radio.newsOpen) { _, o in if o { down = 0 } }
    }
    private func pull(_ y: CGFloat, _ v: CGFloat, _ end: Bool, _ h: CGFloat) {
        if !end { down = y; return }
        if v > 0.4 || (v > -0.4 && y > (h - 48) * 0.35) { radio.closeNews() } else { withAnimation(.welle(0.28)) { down = 0 } }
    }
    /* the clip is browse itself, scrolled and tapped once; it's silent, and a tap goes there */
    private func top(_ th: String, _ h: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Meet Browse").font(.inter(30, .semibold)).tracking(-0.6).foregroundStyle(Tok.ink).padding(.top, 4).padding(.bottom, 8).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            Text("Your stations, your filters and every kind of radio, on one page beside Map.").font(.inter(16)).lineSpacing(3).foregroundStyle(Tok.mute).padding(.bottom, 18).fixedSize(horizontal: false, vertical: true)
            Button { radio.newsGo() } label: {
                Picture(still: News.media("news-\(th).webp"), clip: News.media("news-\(th).mp4")).frame(maxWidth: .infinity).frame(height: h).clipShape(RoundedRectangle(cornerRadius: 20)).contentShape(RoundedRectangle(cornerRadius: 20))
            }.buttonStyle(.plain).accessibilityLabel("Open Browse")
        }
    }
}
/* a still, and over it the clip while it's on screen. with reduced motion the still stays */
@MainActor struct Picture: View {
    let still: URL?, clip: URL?
    @State private var seen = false
    @Environment(\.accessibilityReduceMotion) private var calm
    var body: some View {
        Color.clear.background(Tok.sunk).overlay { AsyncImage(url: still) { $0.resizable().scaledToFill() } placeholder: { Color.clear } }
            .overlay { if let clip, seen, !calm { Clip(url: clip) } }.clipped()
            .onAppear { seen = true }.onDisappear { seen = false }
    }
}
@MainActor struct Releases: View {
    @Environment(Radio.self) private var radio
    let theme: String
    var body: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(Array(Release.all.enumerated()), id: \.element.version) { i, r in
                VStack(alignment: .leading, spacing: 0) {
                    if i > 0 { Tok.line.frame(height: 1).padding(.bottom, 20) }
                    Text(r.title).font(.inter(20, .semibold)).tracking(-0.2).foregroundStyle(Tok.ink).frame(minHeight: 26, alignment: .leading).accessibilityAddTraits(.isHeader)
                    Text(r.version + " · " + r.day).font(.inter(14)).monospacedDigit().foregroundStyle(Tok.mute).padding(.top, 2)
                    if let p = r.picture {
                        let clip = p.hasPrefix("*")
                        Picture(still: News.media("new-\(r.version)-\(theme).webp"), clip: clip ? News.media("new-\(r.version)-\(theme).mp4") : nil).aspectRatio(1.3, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 20))
                            .overlay { RoundedRectangle(cornerRadius: 20).strokeBorder(Tok.line, lineWidth: 1) }.padding(.top, 14).padding(.bottom, 16).accessibilityElement().accessibilityLabel(clip ? String(p.dropFirst()) : p).accessibilityAddTraits(.isImage)
                    }
                    ForEach([("New", r.new), ("Better", r.better), ("Fixed", r.fixed)].filter { !$0.1.isEmpty }, id: \.0) { k, l in
                        HStack(alignment: .top, spacing: 8) {
                            Text(k).font(.inter(14)).foregroundStyle(Tok.mute).frame(width: 56, height: 22.4, alignment: .leading)
                            VStack(alignment: .leading, spacing: 8) { ForEach(l, id: \.self) { Text($0).font(.inter(16)).lineSpacing(3).foregroundStyle(Tok.ink).fixedSize(horizontal: false, vertical: true) } }.frame(maxWidth: .infinity, alignment: .leading)
                        }.padding(.top, 12)
                    }
                    if let a = Announcement.all.first(where: { $0.version == r.version }) {
                        Button { radio.tones.click(); radio.openAnn(a) } label: { Text("Show announcement").font(.inter(15, .medium)).foregroundStyle(Tok.ink).padding(.horizontal, 18).frame(height: 44) }.buttonStyle(Sunk(radius: 22)).padding(.top, 18)
                    }
                }.padding(.top, i > 0 ? 28 : 20)
            }
        }.accessibilityElement(children: .contain).accessibilityLabel("Every release")
    }
}
extension Release {
    var day: String {
        let p = date.split(separator: "-").compactMap { Int($0) }, m = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
        return p.count == 3 ? "\(p[2]) \(m[p[1] - 1]) \(p[0])" : date
    }
}

/* something new, on one card between two shelves of covers. one idea, one button. add the next one on top with its release in version, and keep the old ones: their releases show them again */
struct Announcement: Identifiable {
    struct Cover: Identifiable { let tag: Tag, w: CGFloat; var id: String { tag.key }; init(_ f: Facet, _ v: String, _ w: CGFloat) { tag = Tag(f: f, v: v); self.w = w } }
    let id, version, title, text, go, note: String
    let art: [[Cover]]
    let act: @MainActor (Radio) -> Void

    static let all: [Announcement] = [
        Announcement(id: "browse", version: "2.5.2", title: "Every kind of radio, on one page", text: "Meet Browse: search, your stations and every genre, mood and country, beside Map.", go: "Open Browse",
                     note: "You’ll find every release in Settings → What’s new.",
                     art: [[Cover(.mood, "chill", 84), Cover(.genre, "jazz", 90), Cover(.genre, "hip hop", 80), Cover(.genre, "rock", 96), Cover(.era, "1980s", 84)],
                           [Cover(.lang, "spanish", 88), Cover(.genre, "soul", 96), Cover(.genre, "house", 80), Cover(.genre, "folk", 88), Cover(.topic, "sports", 84)]],
                     act: { $0.newsGo() })
    ]
}
@MainActor struct AnnView: View {
    @Environment(Radio.self) private var radio
    @Environment(\.colorScheme) private var scheme
    @State private var down: CGFloat = 0
    @State private var high: CGFloat = 1
    @State private var way: Bool? // of a drag: down, or not ours

    var body: some View {
        GeometryReader { geo in
            let W = geo.size.width, H = geo.size.height, p = min(1, Double(down / max(1, H))), w = min(W >= 900 ? 420 : 360, W - 48)
            ZStack {
                if let a = radio.ann {
                    Color.black.opacity(0.8 * (1 - p)).ignoresSafeArea().onTapGesture { radio.closeAnn() }.transition(.opacity).accessibilityHidden(true)
                    VStack(spacing: 0) {
                        if H > 600 { Mark().frame(width: 44, height: 44).opacity(1 - 3 * p).allowsHitTesting(false) }
                        card(a, w, H).padding(.top, 12).padding(.bottom, 8).offset(y: down).zIndex(1)
                            .transition(radio.still ? .opacity : .asymmetric(insertion: .opacity.combined(with: .offset(y: 24)), removal: .opacity))
                        Button { radio.closeAnn() } label: { Text("Close").font(.inter(16, .semibold)).foregroundStyle(.white).padding(.horizontal, 24).frame(height: 48) }.buttonStyle(Fade()).opacity(1 - 3 * p)
                    }
                    .transition(.opacity).accessibilityElement(children: .contain).accessibilityAddTraits(.isModal).accessibilityAction(.escape) { radio.closeAnn() }
                }
            }
            .frame(width: W, height: H)
        }
        .onChange(of: radio.ann?.id) { _, a in if a != nil { down = 0; way = nil } }
    }
    private func card(_ a: Announcement, _ w: CGFloat, _ H: CGFloat) -> some View {
        VStack(spacing: 0) {
            if H > 600 { AnnShelf(covers: a.art[0], from: -56, w: w).padding(.top, 20) }
            VStack(spacing: 0) {
                Text(a.title).font(.inter(30, .semibold)).tracking(-0.6).foregroundStyle(Tok.ink).padding(.bottom, 12).accessibilityAddTraits(.isHeader)
                Text(a.text).font(.inter(16)).lineSpacing(3).foregroundStyle(Tok.ink)
                Button { radio.closeAnn(); a.act(radio) } label: { Text(a.go).font(.inter(16, .semibold)).frame(maxWidth: 264).frame(height: 52) }.buttonStyle(Go(radius: 26)).padding(.top, H > 600 ? 24 : 16).padding(.bottom, H > 600 ? 20 : 16)
                Text(a.note).font(.inter(13)).foregroundStyle(Tok.mute)
            }
            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 24).padding(.vertical, H > 600 ? 28 : 20)
            if H > 680 { AnnShelf(covers: a.art[1], from: 56, w: w).padding(.bottom, 16) }
        }
        .frame(width: w).background(Tok.bg).clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay { if scheme == .dark { RoundedRectangle(cornerRadius: 20).stroke(Tok.land, lineWidth: 1) } } // black on black needs an edge
        .background { GeometryReader { g in Color.clear.onChange(of: g.size.height, initial: true) { _, v in high = v } } }
        .shadow(color: .black.opacity(0.25), radius: 25, y: 18)
        .gesture(DragGesture(minimumDistance: 10, coordinateSpace: .global).onChanged { g in
            let y = g.translation.height
            if way == nil { way = y > abs(g.translation.width) * 1.3 }
            if way == true { down = max(0, y) }
        }.onEnded { g in
            let y = max(0, g.translation.height), v = g.velocity.height / 1000, mine = way == true
            way = nil
            guard mine else { return }
            if v > 0.4 || (v > -0.4 && y > high * 0.3) { radio.closeAnn() } else { withAnimation(.welle(0.28)) { down = 0 } }
        })
    }
    /* the logo: the scale and its needle, in white on the dark */
    @MainActor private struct Mark: View {
        var body: some View {
            Canvas { c, s in
                let k = s.width / 32
                for (x, o) in [(4.0, 0.32), (9.5, 0.6), (20.5, 0.6), (26.0, 0.32)] { c.fill(Path(roundedRect: CGRect(x: x * k, y: 19 * k, width: 2 * k, height: 6 * k), cornerRadius: k), with: .color(.white.opacity(o))) }
                c.fill(Path(roundedRect: CGRect(x: 14.25 * k, y: 5 * k, width: 3.5 * k, height: 21 * k), cornerRadius: 1.75 * k), with: .color(Tok.or))
            }.accessibilityHidden(true)
        }
    }
}
/* covers standing on a shelf. it's wider than the card, which cuts the outer ones */
@MainActor struct AnnShelf: View {
    let covers: [Announcement.Cover], from: CGFloat, w: CGFloat
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .bottom, spacing: 12) {
                ForEach(covers) { c in CoverView(of: .pick(Pick(c.tag.f, c.tag.v)), size: c.w, radius: 0).clipShape(UnevenRoundedRectangle(topLeadingRadius: 10, topTrailingRadius: 10)) }
            }
            .fixedSize().offset(x: on || still ? 0 : from).opacity(on || still ? 1 : 0).frame(width: w)
            Tok.line.frame(width: w, height: 8)
        }
        .onAppear { withAnimation(.welle(0.8)) { on = true } }.accessibilityHidden(true)
    }
}
