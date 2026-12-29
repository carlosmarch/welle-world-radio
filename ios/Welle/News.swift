import SwiftUI

/* what's new: the latest additions, shown once to people who already know welle, and kept in settings, with every release under them. for the next one rewrite top and raise the number, as in the web app */
enum News {
    static let number = 1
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
                        Button { go() } label: { Text("Open Browse").font(.inter(16, .semibold)).frame(maxWidth: .infinity, minHeight: 48) }.buttonStyle(Go(radius: 24))
                            .padding(EdgeInsets(top: 12, leading: g, bottom: 16, trailing: g))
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
    private func go() { radio.closeNews(); radio.settings = []; radio.setMode(.tags); radio.browse.leaveSearch(); radio.browse.go(.all, quiet: true) }
    /* the clip is browse itself, scrolled and tapped once; it's silent, and a tap goes there */
    private func top(_ th: String, _ h: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Meet Browse").font(.inter(30, .semibold)).tracking(-0.6).foregroundStyle(Tok.ink).padding(.top, 4).padding(.bottom, 8).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            Text("Your stations, your filters and every kind of radio, on one page beside Map.").font(.inter(16)).lineSpacing(3).foregroundStyle(Tok.mute).padding(.bottom, 18).fixedSize(horizontal: false, vertical: true)
            Button { go() } label: {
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
    let theme: String
    var body: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(Array(Release.all.enumerated()), id: \.element.version) { i, r in
                VStack(alignment: .leading, spacing: 0) {
                    if i > 0 { Tok.line.frame(height: 1).padding(.bottom, 20) }
                    Text(r.title).font(.inter(20, .semibold)).tracking(-0.2).foregroundStyle(Tok.ink).frame(minHeight: 26, alignment: .leading).accessibilityAddTraits(.isHeader)
                    Text(r.date.isEmpty ? r.version : r.version + " · " + r.day).font(.inter(14)).monospacedDigit().foregroundStyle(Tok.mute).padding(.top, 2)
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
