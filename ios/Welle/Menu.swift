import SwiftUI
import UIKit

/* the bottom menu: a title, and a few things to do */
@MainActor struct MenuView: View {
    @Environment(Radio.self) private var radio
    @Environment(\.openURL) private var open
    var body: some View {
        ZStack(alignment: .bottom) {
            if radio.menu != nil { Color.black.opacity(0.18).ignoresSafeArea().onTapGesture { radio.closeMenu() }.transition(.opacity).accessibilityLabel("Close the menu").accessibilityAddTraits(.isButton) }
            if let m = radio.menu {
                VStack(alignment: .leading, spacing: 0) {
                    if let s = m.rename { Rename(s: s) } else {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(m.title).font(.inter(16, .medium)).foregroundStyle(Tok.ink)
                            if !m.sub.isEmpty { Text(m.sub).font(.inter(13)).foregroundStyle(Tok.mute).lineLimit(2).padding(.top, 2) }
                        }.lineLimit(1).padding(EdgeInsets(top: 10, leading: 12, bottom: 8, trailing: 12))
                        ForEach(m.items) { it in
                            Button {
                                if it.keep { it.act(); return }
                                radio.closeMenu()
                                if let u = it.url { open(u) } else { it.act() }
                            } label: {
                                HStack(spacing: 12) {
                                    switch it.mark {
                                    case .icon(let n): Icon(name: n)
                                    case .save(let on): SaveRing(on: on, size: 22, ring: 1.6, tint: Tok.ink)
                                    case .star(let on): StarMark(on: on, tint: Tok.ink)
                                    case .none: SwiftUI.EmptyView()
                                    }
                                    Text(it.label).font(.inter(16, .medium)).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                                    if it.url != nil { Icon(name: "out", size: 20, line: 2).foregroundStyle(Tok.mute) }
                                }.foregroundStyle(Tok.ink).padding(.horizontal, 12).frame(height: 52)
                            }.buttonStyle(RowPress(radius: 14))
                        }
                    }
                }
                .padding(8).background(Tok.bg, in: RoundedRectangle(cornerRadius: 20)).shadow(color: .black.opacity(0.25), radius: 25, y: 18)
                .frame(maxWidth: 420).padding(.horizontal, 12).padding(.bottom, 12)
                .transition(radio.still ? .opacity : .move(edge: .bottom).combined(with: .offset(y: 60)))
                .accessibilityAddTraits(.isModal).accessibilityAction(.escape) { radio.closeMenu() }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
    }
}
@MainActor struct Rename: View {
    @Environment(Radio.self) private var radio
    let s: Station
    @State private var name = ""
    @FocusState private var on: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Rename station").font(.inter(13)).foregroundStyle(Tok.mute)
            TextField("Station name", text: $name).font(.inter(16)).foregroundStyle(Tok.ink).focused($on).submitLabel(.done).onSubmit { save() }
                .padding(.horizontal, 14).frame(height: 48).background(Tok.sunk, in: RoundedRectangle(cornerRadius: 14)).overlay { if on { RoundedRectangle(cornerRadius: 15).stroke(Tok.or, lineWidth: 2).padding(-1) } }
            HStack(spacing: 8) {
                Button { radio.closeMenu(); radio.rename(s, ""); radio.tell("Name reset to \(s.orig)") } label: { Text("Reset").font(.inter(16, .medium)).foregroundStyle(Tok.ink).frame(maxWidth: .infinity, minHeight: 52) }.buttonStyle(Sunk(radius: 14))
                Button { save() } label: { Text("Save").font(.inter(16, .medium)).foregroundStyle(Tok.bg).frame(maxWidth: .infinity, minHeight: 52).background(Tok.ink, in: RoundedRectangle(cornerRadius: 14)) }.buttonStyle(Fade())
            }
        }
        .padding(8)
        .onAppear { name = s.name; on = true; DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { UIApplication.shared.sendAction(#selector(UIResponder.selectAll(_:)), to: nil, from: nil, for: nil) } }
    }
    private func save() {
        let was = s.name, own = radio.names[s.id] ?? ""
        radio.hideKeyboard(); radio.closeMenu(); radio.rename(s, name); radio.tones.save()
        if s.name != was { radio.tell("Renamed to \(s.name)") { [weak radio] in radio?.rename(s, own) } }
    }
}

/* one short line above the player, sometimes with undo */
@MainActor struct ToastView: View {
    @Environment(Radio.self) private var radio
    var body: some View {
        ZStack {
            if let t = radio.toast {
                HStack(spacing: 8) {
                    HStack(spacing: 4) {
                        Text(t.text).lineLimit(1).truncationMode(.tail)
                        if let tail = t.tail { Text(tail).lineLimit(1).fixedSize() }
                    }.font(.inter(14, .medium)).foregroundStyle(Tok.bg)
                    if t.undo != nil { Button { radio.undoToast() } label: { Text(t.act).font(.inter(14, .semibold)).foregroundStyle(Tok.or).padding(.horizontal, 10).frame(height: 40).contentShape(Rectangle()) }.buttonStyle(Fade()).fixedSize() }
                }
                .padding(.leading, 16).padding(.trailing, t.undo == nil ? 16 : 6).frame(height: 40).background(Tok.ink, in: Capsule())
                .id(t.id).transition(.opacity.combined(with: radio.still ? .identity : .offset(y: 16)))
                .onAppear { UIAccessibility.post(notification: .announcement, argument: [t.text, t.tail].compactMap { $0 }.joined(separator: " ")) }
            }
        }
        .frame(height: 40).padding(.horizontal, 16)
    }
}

/* the system's share sheet */
struct ShareSheet: UIViewControllerRepresentable {
    let item: ShareItem
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: [Text_(item)], applicationActivities: nil) }
    func updateUIViewController(_ c: UIActivityViewController, context: Context) {}
    /* the link rides inside the text, so copy keeps the name and the link; the subject is the station */
    final class Text_: NSObject, UIActivityItemSource {
        let item: ShareItem
        init(_ i: ShareItem) { item = i }
        func activityViewControllerPlaceholderItem(_ c: UIActivityViewController) -> Any { item.text }
        func activityViewController(_ c: UIActivityViewController, itemForActivityType t: UIActivity.ActivityType?) -> Any? { item.text }
        func activityViewController(_ c: UIActivityViewController, subjectForActivityType t: UIActivity.ActivityType?) -> String { item.title }
    }
}
