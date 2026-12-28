import SwiftUI

/* three quick taps, shown once before the tour. what you pick is saved to my stations as a filter and tuned */
@MainActor struct Onboarding: View {
    @Environment(Radio.self) private var radio
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var o = Pick()
    @State private var more: Facet?
    @State private var find = ""
    @State private var back = false
    @FocusState private var typing: Bool
    private struct Step { let t: String, x: String, fs: [(Facet, Int)] }
    private static let steps = [Step(t: "What do you like to hear?", x: "Pick any. Browse starts from these.", fs: [(.genre, 11), (.topic, 3)]),
                                Step(t: "How should it feel?", x: "A mood, a decade, or neither.", fs: [(.mood, 8), (.era, 6)]),
                                Step(t: "From where?", x: "A language, a country, or anywhere.", fs: [(.lang, 6), (.country, 8)])]

    var body: some View {
        let i = radio.onb ?? 0, st = Self.steps[i], last = i == Self.steps.count - 1, m = Tags.counts(radio.stations, o, hidden: radio.htSet), n = radio.countOf(o)
        GeometryReader { geo in
            let g = max(24, geo.size.width / 2 - 260)
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Dots(n: Self.steps.count, on: i)
                    if more == nil { Button { radio.endOnb(o, done: false) } label: { Text("Skip").font(.inter(15, .medium)).foregroundStyle(Tok.mute).padding(.horizontal, 8).frame(height: 44) }.buttonStyle(Fade()) }
                }.padding(.horizontal, g).padding(.top, 8).frame(minHeight: 60)
                ScrollView {
                    Group { if let f = more { list(f, m[f]!) } else { step(st, m, last, n) } }
                        .id("\(i)\(more?.rawValue ?? "")").transition(still ? .opacity : .asymmetric(insertion: .opacity.combined(with: .offset(x: back ? -24 : 24)), removal: .identity))
                        .padding(EdgeInsets(top: 12, leading: g, bottom: 24, trailing: g))
                }.scrollDismissesKeyboard(.interactively)
                HStack(spacing: 8) {
                    if i > 0 || more != nil { Button { radio.tones.click(); if more != nil { move(true) { more = nil } } else { move(true) { radio.onb = i - 1 } } } label: { Text("Back").font(.inter(15, .medium)).foregroundStyle(Tok.ink).padding(.horizontal, 20).frame(height: 48) }.buttonStyle(Sunk(radius: 24)) }
                    let off = more == nil && n == 0
                    Button {
                        if more != nil { radio.tones.click(); move(true) { more = nil } } else if last { radio.endOnb(o, done: true) } else { radio.tones.click(); move(false) { radio.onb = i + 1 } }
                    } label: {
                        Text(more != nil ? "Done" : last ? (o.isEmpty ? "Show all \(count(n))" : "Tune \(count(n))") : o.isEmpty ? "Next" : "Next · \(count(n))").font(.inter(16, .semibold)).monospacedDigit().lineLimit(1).frame(maxWidth: .infinity, minHeight: 48)
                    }.buttonStyle(Go(radius: 24)).disabled(off).opacity(off ? 0.4 : 1)
                }.padding(EdgeInsets(top: 10, leading: g, bottom: 20, trailing: g))
            }
        }
        .background(Tok.bg.ignoresSafeArea())
        .accessibilityAddTraits(.isModal)
    }
    private func move(_ b: Bool, _ f: () -> Void) { back = b; find = ""; withAnimation(still ? .easeOut(duration: 0.2) : .welle(0.34), f) }
    private func toggle(_ t: Tag) { radio.tones.click(); o[t.f] = o.has(t) ? o[t.f].filter { $0 != t.v } : o[t.f] + [t.v] }

    private func step(_ st: Step, _ m: [Facet: Tally], _ last: Bool, _ n: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(st.t).font(.inter(30, .semibold)).tracking(-0.6).foregroundStyle(Tok.ink).padding(.top, 20).padding(.bottom, 8).accessibilityAddTraits(.isHeader)
            Text(st.x).font(.inter(16)).foregroundStyle(Tok.mute).padding(.bottom, 22)
            ForEach(st.fs, id: \.0) { f, k in
                let vs = m[f]!.ranked.filter { $0.c > 0 || o.has(Tag(f: f, v: $0.v)) }, top = Array(vs.prefix(k)), extra = o[f].filter { v in !top.contains { $0.v == v } } // a value picked from more stays in view
                if !vs.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(f.name).font(.inter(13)).foregroundStyle(Tok.mute)
                        Flow {
                            ForEach(top, id: \.v) { v, c in chip(Tag(f: f, v: v), c) }
                            ForEach(extra, id: \.self) { chip(Tag(f: f, v: $0), nil) }
                            if vs.count > k { Button { radio.tones.click(); move(false) { more = f } } label: { Text("More…").font(.inter(15, .medium)).foregroundStyle(Tok.mute).padding(.horizontal, 16).frame(height: 44).overlay { Capsule().strokeBorder(Tok.rim, lineWidth: 1) } }.buttonStyle(Fade()).accessibilityLabel("More \(f.plural)") }
                        }
                    }.padding(.bottom, 20)
                }
            }
            if last {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Your filter").font(.inter(13)).foregroundStyle(Tok.mute)
                    Text(o.isEmpty ? "Any station" : o.label).font(.inter(17, .medium)).foregroundStyle(Tok.ink).padding(.top, 4).padding(.bottom, 2)
                    Text(o.isEmpty ? "All " + count(n) : count(n) + " · saved to My stations").font(.inter(13)).foregroundStyle(Tok.mute)
                }.padding(16).frame(maxWidth: .infinity, alignment: .leading).background(Tok.sunk, in: RoundedRectangle(cornerRadius: 16)).padding(.top, 8)
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
    private func chip(_ t: Tag, _ c: Int?) -> some View {
        let on = o.has(t)
        return Button { toggle(t) } label: {
            HStack(spacing: 6) {
                Text(t.f.label(t.v)).lineLimit(1)
                if let c, !on { Text(short(c)).monospacedDigit().opacity(0.6) }
            }.font(.inter(15, .medium)).foregroundStyle(on ? Tok.bg : Tok.ink).padding(.horizontal, 16).frame(height: 44).background(on ? Tok.ink : .clear, in: Capsule()).overlay { Capsule().strokeBorder(on ? Tok.ink : Tok.rim, lineWidth: 1) }.contentShape(Capsule())
        }.buttonStyle(Fade()).accessibilityAddTraits(on ? .isSelected : [])
    }
    private func short(_ c: Int) -> String {
        if c < 1000 { return "\(c)" }
        let s = String(format: "%.1f", Double(c) / 1000)
        return (s.hasSuffix(".0") ? String(s.dropLast(2)) : s) + "k"
    }
    private func list(_ f: Facet, _ l: Tally) -> some View {
        let t = Txt.norm(find.trimmingCharacters(in: .whitespaces)), vs = Array(l.ranked.filter { t.isEmpty || Txt.norm(f.label($0.v)).contains(t) }.prefix(300))
        return VStack(alignment: .leading, spacing: 0) {
            Text(f.name).font(.inter(30, .semibold)).tracking(-0.6).foregroundStyle(Tok.ink).padding(.top, 20).padding(.bottom, 8).accessibilityAddTraits(.isHeader)
            TextField("", text: $find, prompt: Text("Search \(f.plural)").foregroundStyle(Tok.mute)).font(.inter(16)).foregroundStyle(Tok.ink).focused($typing).autocorrectionDisabled().textInputAutocapitalization(.never).submitLabel(.search)
                .padding(.horizontal, 16).frame(height: 48).background(Tok.sunk, in: RoundedRectangle(cornerRadius: 14)).overlay { if typing { RoundedRectangle(cornerRadius: 15).stroke(Tok.or, lineWidth: 2).padding(-1) } }.padding(.bottom, 8)
            LazyVStack(spacing: 0) {
                ForEach(vs, id: \.v) { v, c in
                    let on = o.has(Tag(f: f, v: v))
                    Button { toggle(Tag(f: f, v: v)) } label: {
                        HStack(spacing: 12) {
                            RowText(title: f.label(v), on: on)
                            Text(c.formatted()).font(.inter(14)).monospacedDigit().foregroundStyle(Tok.mute)
                            RoundedRectangle(cornerRadius: 7).fill(on ? Tok.or : .clear).overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(on ? Tok.or : Color.pair(0xcfccc4, 0x4a4a4a), lineWidth: 2) }
                                .overlay { if on { Path { p in p.move(to: CGPoint(x: 6, y: 11.5)); p.addLine(to: CGPoint(x: 9.5, y: 15)); p.addLine(to: CGPoint(x: 16, y: 7.5)) }.stroke(.white, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)) } }.frame(width: 22, height: 22)
                        }.rowBox().background(on ? Tok.chosen : .clear, in: RoundedRectangle(cornerRadius: 12))
                    }.buttonStyle(RowPress()).accessibilityAddTraits(on ? .isSelected : [])
                }
                if vs.isEmpty { Empty("No matches.") }
            }.padding(.horizontal, -12)
        }
    }
}
