import SwiftUI

@main @MainActor
struct WelleApp: App {
    @State private var radio = Radio()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(radio)
                .tint(Tok.or)
        }
    }
}

struct ContentView: View {
    @Environment(Radio.self) private var radio
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            WorldMap()
                .overlay(alignment: .topLeading) { Brand().padding(.leading, 12).padding(.top, 10) }
            Readout()
            TuningScale()
                .frame(height: 112)
                .padding(.bottom, 6)
        }
        .background(Tok.bg.ignoresSafeArea())
        .task { await radio.boot() }
        .onChange(of: reduceMotion, initial: true) { _, v in radio.reduceMotion = v }
    }
}

/* the wordmark, and beside it on wider screens a quiet status line */
struct Brand: View {
    @Environment(Radio.self) private var radio
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text("Welle").font(.inter(20, .semibold)).tracking(-0.2).foregroundStyle(Tok.ink)
            if sizeClass == .regular, !radio.status.isEmpty {
                Text(radio.status).font(.inter(13)).foregroundStyle(Tok.mute).monospacedDigit()
            }
        }
        .padding(.vertical, 6).padding(.horizontal, 12)
        .background(Tok.bg.opacity(0.88), in: RoundedRectangle(cornerRadius: 12))
        .allowsHitTesting(false)
        .accessibilityElement(children: .combine)
    }
}
