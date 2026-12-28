import SwiftUI

/* first-visit onboarding: 3 steps to pick a starting filter. matches web openOnb / OSTEPS */
@MainActor
struct OnboardingView: View {
    @Environment(Radio.self) private var radio
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // picks across all three steps
    @State private var genre: [String] = []
    @State private var topic: [String] = []
    @State private var mood: [String] = []
    @State private var era: [String] = []
    @State private var language: [String] = []
    @State private var country: [String] = []

    @State private var step = 0
    @State private var slideDir = 1  // 1 = forward, -1 = backward

    private let steps: [(title: String, sub: String, name: String)] = [
        ("What do you like to hear?", "Pick any. Browse starts from these.", "sound"),
        ("How should it feel?", "A mood, a decade, or neither.", "mood"),
        ("From where?", "A language, a country, or anywhere.", "where"),
    ]

    private var hasAnyPick: Bool {
        !genre.isEmpty || !topic.isEmpty || !mood.isEmpty || !era.isEmpty || !language.isEmpty || !country.isEmpty
    }

    private var pickCount: Int {
        radio.stations.filter { matchesAllPicks($0) }.count
    }

    private func matchesAllPicks(_ s: Station) -> Bool {
        (genre.isEmpty    || s.tags.contains { genre.contains($0) }) &&
        (topic.isEmpty    || s.tags.contains { topic.contains($0) }) &&
        (mood.isEmpty     || s.tags.contains { mood.contains($0) }) &&
        (era.isEmpty      || s.tags.contains { era.contains($0) }) &&
        (language.isEmpty || s.langs.contains { language.contains($0) }) &&
        (country.isEmpty  || country.contains(s.country))
    }

    var body: some View {
        ZStack {
            // dark veil — matches web onboarding overlay
            Color.black.opacity(0.52).ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer()
                card
            }
            .ignoresSafeArea(edges: .bottom)
        }
        .transition(.opacity)
        .animation(.easeOut(duration: 0.3), value: step)
    }

    // MARK: main card

    private var card: some View {
        VStack(spacing: 0) {
            // step pills (dots)
            HStack(spacing: 6) {
                ForEach(0..<steps.count, id: \.self) { i in
                    Capsule()
                        .fill(i == step ? Tok.or : Tok.land)
                        .frame(width: i == step ? 16 : 6, height: 6)
                        .animation(.easeOut(duration: 0.2), value: step)
                }
                Spacer()
                // skip button (hidden on last step)
                if step < steps.count - 1 {
                    Button("Skip") { endOnboarding(done: false) }
                        .font(.inter(15, .medium))
                        .foregroundStyle(Tok.mute)
                        .padding(.horizontal, 8)
                        .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 16)

            // title + subtitle
            VStack(alignment: .leading, spacing: 4) {
                Text(steps[step].title)
                    .font(.inter(20, .semibold)).tracking(-0.2).foregroundStyle(Tok.ink)
                Text(steps[step].sub)
                    .font(.inter(15)).foregroundStyle(Tok.mute)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.bottom, 16)

            // facet chips
            ScrollView {
                facetContent
                    .padding(.horizontal, 20)
                    .padding(.bottom, 8)
            }
            .frame(maxHeight: 280)

            Divider().background(Tok.line).padding(.top, 8)

            // footer: back + next
            HStack(spacing: 8) {
                if step > 0 {
                    Button {
                        withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .spring(response: 0.3, dampingFraction: 0.8)) {
                            slideDir = -1; step -= 1
                        }
                    } label: {
                        Text("Back")
                            .font(.inter(15, .medium)).foregroundStyle(Tok.ink)
                            .frame(height: 48).padding(.horizontal, 16)
                            .background(Tok.sunk, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
                Button { advance() } label: {
                    nextLabel
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
        }
        .background(Tok.bg, in: UnevenRoundedRectangle(topLeadingRadius: 24, bottomLeadingRadius: 0, bottomTrailingRadius: 0, topTrailingRadius: 24))
        .shadow(color: .black.opacity(0.18), radius: 50, x: 0, y: -18)
    }

    private var nextLabel: some View {
        let isLast = step == steps.count - 1
        let n = pickCount
        let label: String = {
            if isLast {
                return hasAnyPick ? "Tune \(n.formatted()) stations" : "Show all \(radio.stations.count.formatted())"
            } else {
                return hasAnyPick ? "Next · \(n.formatted())" : "Next"
            }
        }()
        return Text(label)
            .font(.inter(15, .semibold)).foregroundStyle(.white)
            .frame(height: 48).padding(.horizontal, 20)
            .background(Tok.or, in: Capsule())
    }

    // MARK: facet chips per step

    @ViewBuilder private var facetContent: some View {
        switch step {
        case 0:
            // first group has no label (single dominant category)
            facetGroup(label: "Genre", facet: .genre, values: Array(radio.topGenres.prefix(11)), selected: $genre, showLabel: false)
            facetGroup(label: "Topic", facet: .topic, values: Array(radio.topTopics.prefix(3)), selected: $topic)
        case 1:
            facetGroup(label: "Mood", facet: .mood, values: Array(radio.topMoods.prefix(8)), selected: $mood, showLabel: false)
            facetGroup(label: "Era", facet: .era, values: Array(radio.topEras.prefix(6)), selected: $era)
        case 2:
            facetGroup(label: "Language", facet: .language, values: Array(radio.topLanguages.prefix(6)), selected: $language, showLabel: false)
            facetGroup(label: "Country", facet: .country, values: Array(radio.topCountries.prefix(8)), selected: $country)
        default:
            EmptyView()
        }
    }

    @ViewBuilder private func facetGroup(label: String, facet: Facet, values: [(String, Int)], selected: Binding<[String]>, showLabel: Bool = true) -> some View {
        if !values.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                if showLabel {
                    Text(label)
                        .font(.inter(13)).foregroundStyle(Tok.mute)
                        .padding(.top, 8)
                }
                OnbChips(values: values, selected: selected, capitalize: facet != .country && facet != .language)
            }
        }
    }

    // MARK: actions

    private func advance() {
        if step < steps.count - 1 {
            withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .spring(response: 0.3, dampingFraction: 0.8)) {
                slideDir = 1; step += 1
            }
        } else {
            endOnboarding(done: true)
        }
    }

    private func endOnboarding(done: Bool) {
        if done {
            radio.finishOnboarding(genre: genre, topic: topic, mood: mood, era: era, language: language, country: country)
        } else {
            radio.skipOnboarding()
        }
    }
}

// MARK: – wrapping chip grid

private struct OnbChips: View {
    let values: [(String, Int)]
    @Binding var selected: [String]
    var capitalize: Bool = true

    var body: some View {
        // manual wrapping row layout
        FlowLayout(spacing: 8) {
            ForEach(values, id: \.0) { value, count in
                OnbPill(label: capitalize ? titleCase(value) : value,
                        count: count,
                        on: selected.contains(value)) {
                    if selected.contains(value) {
                        selected.removeAll { $0 == value }
                    } else {
                        selected.append(value)
                    }
                }
            }
        }
    }
}

private struct OnbPill: View {
    let label: String
    let count: Int
    let on: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text(label)
                    .font(.inter(14, .medium))
                if !on {
                    Text(count >= 1000 ? "\(String(format: "%.1f", Double(count)/1000))k" : "\(count)")
                        .font(.inter(12))
                        .foregroundStyle(Tok.mute)
                }
            }
            .foregroundStyle(on ? Tok.bg : Tok.ink)
            .padding(.horizontal, 14).frame(height: 36)
            .background(on ? Tok.ink : .clear, in: Capsule())
            .overlay(Capsule().stroke(on ? Tok.ink : Tok.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .animation(.easeOut(duration: 0.15), value: on)
    }
}

// MARK: – flow layout for wrapping chips

private struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let maxW = proposal.width ?? UIScreen.main.bounds.width - 40
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0
        for sub in subviews {
            let s = sub.sizeThatFits(.unspecified)
            if x + s.width > maxW && x > 0 { x = 0; y += rowH + spacing; rowH = 0 }
            rowH = max(rowH, s.height); x += s.width + spacing
        }
        return CGSize(width: maxW, height: y + rowH)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        let maxW = bounds.width
        var x = bounds.minX, y = bounds.minY, rowH: CGFloat = 0
        for sub in subviews {
            let s = sub.sizeThatFits(.unspecified)
            if x + s.width > bounds.maxX && x > bounds.minX { x = bounds.minX; y += rowH + spacing; rowH = 0 }
            sub.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
            rowH = max(rowH, s.height); x += s.width + spacing
        }
    }
}

// reuse titleCase from SheetView (duplicated to avoid cross-file access since it's private there)
private func titleCase(_ s: String) -> String {
    s.split(separator: " ", omittingEmptySubsequences: false)
        .map { w in w.first.map { String($0).uppercased() + w.dropFirst() } ?? "" }
        .joined(separator: " ")
}
