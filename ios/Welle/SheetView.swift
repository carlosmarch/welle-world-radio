import SwiftUI

/* the full-height panel: search, filters, My stations and Settings.
   drops from the top on iPhone, matching the web app's behaviour */
struct SheetView: View {
    @Environment(Radio.self) private var radio
    @State private var chip: Chip = .all
    @State private var query = ""
    @State private var navPath: [Dest] = []
    @FocusState private var searchFocused: Bool

    // matches web SEGS: ['all','All'],['mine','My stations'],['popular','Popular'],['trending','Trending'],['near','Nearby']
    enum Chip: String, CaseIterable, Identifiable {
        case all = "All", mine = "My stations", popular = "Popular", trending = "Trending", near = "Nearby"
        var id: String { rawValue }
    }

    enum Dest: Hashable {
        case settings, genre, mood, era, topic, language, country, region, hidden
    }

    // mini player is shown while something plays, same as web .mini
    @MainActor private var showMini: Bool { radio.on && !radio.paused && radio.tuned != nil && navPath.isEmpty }


    // saved count badge for My stations chip — matches web nMine
    @MainActor private var mineCount: Int { radio.saved.count + radio.savedFilters.count }

    var body: some View {
        NavigationStack(path: $navPath) {
            ZStack(alignment: .bottom) {
                VStack(spacing: 0) {
                    header
                    content
                    // dock — matches web .dock: shown while any filter is set, sticky at bottom
                    if radio.filterActive && chip == .all && query.isEmpty && navPath.isEmpty {
                        filterDock
                    }
                    // bottom padding when mini player is showing (web .sheet.hasmini .results{padding-bottom:96px})
                    if showMini { Color.clear.frame(height: 80) }
                }
                // .mpill — floating mini player bar
                if showMini {
                    miniPlayer
                        .padding(.horizontal, 16)
                        .padding(.bottom, 10)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: showMini)
                }
            }
            .background(Tok.bg.ignoresSafeArea())
            .navigationDestination(for: Dest.self) { dest in
                destination(dest)
            }
        }
        .tint(Tok.or)
        .onAppear {
            if radio.openToSettings {
                radio.openToSettings = false
                navPath.append(.settings)
            }
        }
    }

    // MARK: mini player — matches web .mpill

    @MainActor private var miniPlayer: some View {
        let s = radio.displayStation
        let saved = radio.isSaved(s)
        let artURL = radio.player.songArtURL
        let song = radio.player.songTitle
        return HStack(spacing: 12) {
            // tap name area → close sheet and return to radio
            Button {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { radio.showSheet = false }
            } label: {
                HStack(spacing: 12) {
                    // .mart: 44×44 art, hidden when no art (web .mart[hidden]{display:none})
                    if let url = artURL {
                        AsyncImage(url: url) { phase in
                            if let img = phase.image { img.resizable().scaledToFill() }
                            else { RoundedRectangle(cornerRadius: 10).fill(Tok.sunk) }
                        }
                        .frame(width: 44, height: 44)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                    // .mt: led + name on top line, song/place below — matches web .mt layout
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 6) {
                            Led(state: radio.player.state == .playing ? .on : .wait)
                            Text(s.map { radio.displayName(for: $0) } ?? "")
                                .font(.system(size: 17, weight: .medium)).tracking(-0.17)
                                .foregroundStyle(Tok.ink).lineLimit(1)
                        }
                        if let sg = song {
                            // song: bold title on muted sub, like web small b
                            HStack(spacing: 0) {
                                Text(sg).font(.inter(13, .medium)).foregroundStyle(Tok.ink).lineLimit(1)
                                if let country = s?.country, !country.isEmpty {
                                    Text(" · \(country)").font(.inter(13)).foregroundStyle(Tok.mute).lineLimit(1)
                                }
                            }
                        } else if let place = s.map({ [$0.state != $0.country ? $0.state : "", $0.country].filter { !$0.isEmpty }.joined(separator: " · ") }) {
                            Text(place).font(.inter(13)).foregroundStyle(Tok.mute).lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .buttonStyle(.plain)
            // save button
            if let s {
                Button { radio.toggleSaved(for: s) } label: { SaveMark(on: saved) }
                    .buttonStyle(.plain).frame(width: 44, height: 44)
                    .accessibilityLabel(saved ? "Saved. Tap to remove" : "Add to My stations")
            }
            // play button
            Button { radio.togglePause() } label: {
                ZStack {
                    Circle().fill(Tok.ink)
                    Glyph(kind: radio.on && !radio.paused ? .pause : .play)
                        .fill(Tok.bg).frame(width: 16, height: 16)
                }
                .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(radio.on && !radio.paused ? "Pause" : "Play")
        }
        .padding(.horizontal, 10)
        .frame(height: 64)
        .background {
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(uiColor: .systemBackground))
                .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.black.opacity(0.05), lineWidth: 1))
                .shadow(color: .black.opacity(0.04), radius: 1, y: 1)
                .shadow(color: .black.opacity(0.06), radius: 8, y: 6)
                .shadow(color: .black.opacity(0.10), radius: 22, y: 18)
        }
    }

    // MARK: dock

    @MainActor private var filterDock: some View {
        let isSaved = radio.isCurrentFilterSaved
        return VStack(spacing: 0) {
            Divider().background(Tok.line)
            HStack(spacing: 8) {
                // web .clr: muted "Clear" text button
                Button { radio.clearFilter() } label: {
                    Text("Clear")
                        .font(.inter(15, .medium))
                        .foregroundStyle(Tok.mute)
                        .frame(height: 48)
                        .padding(.horizontal, 8)
                }
                .buttonStyle(.plain)

                // web .keep: "☆ Save" / "✓ Saved" toggle button
                Button { radio.toggleSavedFilter() } label: {
                    HStack(spacing: 6) {
                        SaveMark(on: isSaved)
                        Text(isSaved ? "Saved" : "Save")
                            .font(.inter(15, .medium))
                    }
                    .foregroundStyle(isSaved ? Tok.or : Tok.ink)
                    .frame(height: 48)
                    .padding(.horizontal, 12)
                    .background(Tok.sunk, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isSaved ? "Saved. Tap to remove" : "Save this filter to My stations")
                .animation(.easeOut(duration: 0.2), value: isSaved)

                // web .tune: orange full-width pill "Tune N stations"
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { radio.showSheet = false }
                } label: {
                    Text("Tune \(radio.filteredCount.formatted()) stations")
                        .font(.inter(16, .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(radio.filteredCount > 0 ? Tok.or : Tok.mute, in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(radio.filteredCount == 0)
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 14)
        }
        .background(Tok.bg)
        .transition(.move(edge: .bottom).combined(with: .opacity))
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: radio.filterActive)
    }

    // MARK: header

    @MainActor private var header: some View {
        VStack(spacing: 12) {
            // matches web .shead: [h2.htitle "Find stations"] [Done]
            HStack(spacing: 10) {
                // h2.htitle — matches web .htitle{flex:1;font-size:20px;font-weight:600} left-aligned
                Text("Find stations")
                    .font(.inter(20, .semibold)).tracking(-0.2)
                    .foregroundStyle(Tok.ink)
                    .lineLimit(1)
                Spacer()
                // Done — matches web .hbtn{height:40px;padding:0 16px;border-radius:20px}
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { radio.showSheet = false }
                } label: {
                    Text("Done")
                        .font(.inter(15, .medium))
                        .foregroundStyle(Tok.ink)
                        .padding(.horizontal, 16)
                        .frame(height: 40)
                        .background(Tok.sunk, in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .frame(minHeight: 44)   // matches web .shead{min-height:60px} minus top/bottom padding

            // search box
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 15))
                    .foregroundStyle(Tok.mute)
                TextField("Search stations, genres, countries", text: $query)
                    .font(.inter(16))
                    .foregroundStyle(Tok.ink)
                    .autocorrectionDisabled()
                    .focused($searchFocused)
                    .onSubmit { radio.addRecentSearch(query) }
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(Tok.mute)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 14)
            .background(Tok.sunk, in: RoundedRectangle(cornerRadius: 14))

            // chips (hidden while typing) — horizontally scrollable, matches web HTABS
            if query.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Chip.allCases) { c in
                            ChipButton(
                                label: c.rawValue,
                                selected: chip == c,
                                count: c == .mine && mineCount > 0 ? mineCount : nil
                            ) { chip = c }
                        }
                    }
                    .padding(.trailing, 4)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)   // matches web .shead{padding:8px var(--g) 4px}
        .padding(.bottom, 4)
    }

    // MARK: content

    @MainActor @ViewBuilder private var content: some View {
        if !query.isEmpty {
            searchResults
        } else {
            switch chip {
            case .all:      allView
            case .mine:     myStations
            case .popular:  stationList(stations: Array(radio.stations.prefix(200)), header: "Most played first")
            case .trending: stationList(stations: Array(radio.stations.sorted { $0.clicktrend > $1.clicktrend }.prefix(200)), header: "Rising now")
            case .near:     nearbyStationList
            }
        }
    }

    // MARK: search results

    private struct FilterMatch: Identifiable {
        let id: String; let facet: Facet; let facetLabel: String
        let value: String; let display: String; let count: Int
    }

    @MainActor private var filterMatches: [FilterMatch] {
        let q = query.lowercased()
        var out: [FilterMatch] = []
        let facets: [(Facet, String, [(String, Int)], Bool)] = [
            (.genre, "Genre", radio.topGenres, true),
            (.mood, "Mood", radio.topMoods, true),
            (.era, "Era", radio.topEras, true),
            (.topic, "Topic", radio.topTopics, true),
            (.language, "Language", radio.topLanguages, true),
            (.country, "Country", radio.topCountries, false),
        ]
        for (facet, label, items, cap) in facets {
            for (value, count) in items {
                if value.lowercased().contains(q) {
                    out.append(FilterMatch(id: "\(label):\(value)", facet: facet, facetLabel: label,
                                          value: value, display: cap ? titleCase(value) : value, count: count))
                }
            }
        }
        return Array(out.sorted { $0.count > $1.count }.prefix(5))
    }

    @MainActor private var searchResults: some View {
        let matches = filterMatches
        let stations = Array(radio.stations.filter {
            !radio.hiddenIDs.contains($0.id) && matchesQuery($0)
        }.prefix(100))
        let q = query.lowercased()
        let matchingRecents = radio.recentSearches.filter { $0.lowercased() != q && $0.lowercased().contains(q) }.prefix(3)
        return List {
            if !matchingRecents.isEmpty {
                Section {
                    ForEach(Array(matchingRecents), id: \.self) { r in
                        Button {
                            query = r
                            radio.addRecentSearch(r)
                        } label: {
                            HStack {
                                Image(systemName: "clock.arrow.circlepath")
                                    .font(.system(size: 14))
                                    .foregroundStyle(Tok.mute)
                                Text(r).font(.inter(16)).foregroundStyle(Tok.ink)
                                Spacer()
                            }
                            .frame(minHeight: 48)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(Tok.bg)
                        .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20))
                        .listRowSeparator(.hidden)
                    }
                } header: {
                    Text("Recent searches")
                        .font(.inter(13)).foregroundStyle(Tok.mute).textCase(nil)
                        .padding(.top, 8).padding(.bottom, 6)
                }
                .listSectionSeparator(.hidden)
            }
            if !matches.isEmpty {
                Section {
                    ForEach(matches) { m in
                        Button {
                            radio.setFilter(m.facet, to: m.value)
                            query = ""
                            searchFocused = false
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(m.display).font(.inter(16, .medium)).foregroundStyle(Tok.ink)
                                    Text(m.facetLabel).font(.inter(13)).foregroundStyle(Tok.mute)
                                }
                                Spacer()
                                Text("\(m.count)").font(.inter(14)).foregroundStyle(Tok.mute).monospacedDigit()
                            }
                            .frame(minHeight: 56)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(Tok.bg)
                        .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20))
                        .listRowSeparator(.hidden)
                    }
                } header: {
                    Text("Use in filter")
                        .font(.inter(13)).foregroundStyle(Tok.mute).textCase(nil)
                        .padding(.top, 8).padding(.bottom, 6)
                }
                .listSectionSeparator(.hidden)
            }
            Section {
                ForEach(stations) { s in
                    StationRow(s: s)
                        .simultaneousGesture(TapGesture().onEnded { radio.addRecentSearch(query) })
                        .listRowBackground(Tok.bg)
                        .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20))
                        .listRowSeparator(.hidden)
                }
            } header: {
                let n = stations.count
                Text(n == 0 ? "No stations match" : "Stations · \(n >= 100 ? "100+" : "\(n)")")
                    .font(.inter(13)).foregroundStyle(Tok.mute).textCase(nil)
                    .padding(.top, (matchingRecents.isEmpty && matches.isEmpty) ? 8 : 20).padding(.bottom, 6)
            }
            .listSectionSeparator(.hidden)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Tok.bg)
        .scrollDismissesKeyboard(.interactively)
    }

    @MainActor private func matchesQuery(_ s: Station) -> Bool {
        let q = query.lowercased()
        return radio.displayName(for: s).lowercased().contains(q)
            || s.country.lowercased().contains(q)
            || s.state.lowercased().contains(q)
            || s.tags.contains { $0.lowercased().contains(q) }
    }

    // MARK: filter helpers

    private func previewText(_ items: [(String, Int)], capitalize: Bool) -> String? {
        guard !items.isEmpty else { return nil }
        let top3 = items.prefix(3).map { capitalize ? titleCase($0.0) : $0.0 }.joined(separator: ", ")
        return top3 + (items.count > 3 ? "…" : "")
    }

    // MARK: all view — matches web vHome(term): filter rows + Surprise me

    @MainActor private var allView: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if searchFocused && !radio.recentSearches.isEmpty {
                    recentSearchesSection
                }

                // filter rows — matches web sec('Filter') + frow() for each FACET
                filterSection

                // "browse matching stations" when filter active — matches web navRow
                if radio.filterActive {
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { radio.showSheet = false }
                    } label: {
                        HStack {
                            Text("Browse matching stations")
                                .font(.inter(16, .medium)).foregroundStyle(Tok.ink)
                            Spacer()
                            Text("›").font(.system(size: 22)).foregroundStyle(Tok.mute)
                        }
                        .frame(minHeight: 56).padding(.horizontal, 12).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }

                // "More" section header + "Surprise me" — matches web sec('More') + navRow('Surprise me',...)
                Text("More").font(.inter(13)).foregroundStyle(Tok.mute)
                    .padding(.horizontal, 12).padding(.top, 20).padding(.bottom, 6)
                Button {
                    radio.randomStation()
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { radio.showSheet = false }
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Surprise me").font(.inter(16, .medium)).foregroundStyle(Tok.ink)
                            Text("Jump to a random station").font(.inter(13)).foregroundStyle(Tok.mute)
                        }
                        Spacer()
                        Text("›").font(.system(size: 22)).foregroundStyle(Tok.mute)
                    }
                    .frame(minHeight: 56).padding(.horizontal, 12).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Color.clear.frame(height: 20)
            }
            .padding(.horizontal, 8)   // matches web .results{padding:4px 8px 24px}
        }
        .background(Tok.bg)
        .scrollDismissesKeyboard(.interactively)
    }

    // MARK: filter rows section (all view bottom)

    @MainActor private var filterSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Filter").font(.inter(13)).foregroundStyle(Tok.mute)
                .padding(.horizontal, 12).padding(.top, 20).padding(.bottom, 6)
            facetFilterRow(.genre, label: "Genre", values: radio.filterGenre,
                           preview: radio.filterGenre.isEmpty ? previewText(radio.topGenres, capitalize: true) : nil)
            facetFilterRow(.mood, label: "Mood", values: radio.filterMood,
                           preview: radio.filterMood.isEmpty ? previewText(radio.topMoods, capitalize: true) : nil)
            facetFilterRow(.era, label: "Era", values: radio.filterEra,
                           preview: radio.filterEra.isEmpty ? previewText(radio.topEras, capitalize: true) : nil)
            facetFilterRow(.topic, label: "Topic", values: radio.filterTopic,
                           preview: radio.filterTopic.isEmpty ? previewText(radio.topTopics, capitalize: true) : nil)
            facetFilterRow(.language, label: "Language", values: radio.filterLanguage,
                           preview: radio.filterLanguage.isEmpty ? previewText(radio.topLanguages, capitalize: false) : nil)
            facetFilterRow(.country, label: "Country", values: radio.filterCountry,
                           preview: radio.filterCountry.isEmpty ? previewText(radio.topCountries, capitalize: false) : nil)
            if !radio.filterCountry.isEmpty {
                facetFilterRow(.region, label: "Region", values: radio.filterRegion,
                               preview: radio.filterRegion.isEmpty ? previewText(radio.topRegions, capitalize: false) : nil)
            }
        }
    }

    @MainActor @ViewBuilder private func facetFilterRow(_ facet: Facet, label: String, values: [String], preview: String?) -> some View {
        let valueLabel: String? = {
            guard !values.isEmpty else { return nil }
            if values.count == 1 { return titleCase(values[0]) }
            return "\(values.count) \(label.lowercased())s"
        }()
        HStack(spacing: 4) {
            Button { navPath.append(facetToDest(facet)) } label: {
                FilterRow(label: label, value: valueLabel, preview: preview)
            }
            .buttonStyle(.plain)
            if !values.isEmpty {
                Button { radio.clearFacet(facet) } label: {
                    Text("×").font(.system(size: 18, weight: .medium)).foregroundStyle(Tok.ink)
                        .frame(width: 36, height: 36).background(Tok.sunk, in: Circle())
                }
                .buttonStyle(.plain).padding(.trailing, 8).accessibilityLabel("Clear \(label)")
            }
        }
    }

    private func facetToDest(_ f: Facet) -> Dest {
        switch f {
        case .genre: return .genre; case .mood: return .mood; case .era: return .era
        case .topic: return .topic; case .language: return .language
        case .country: return .country; case .region: return .region
        }
    }

    // MARK: recent searches section

    @MainActor private var recentSearchesSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Recent searches").font(.inter(13)).foregroundStyle(Tok.mute)
                Spacer()
                Button { radio.clearRecentSearches() } label: {
                    Text("Clear").font(.inter(13)).foregroundStyle(Tok.or)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12).padding(.top, 20).padding(.bottom, 6)
            ForEach(radio.recentSearches, id: \.self) { r in
                HStack(spacing: 4) {
                    Button { query = r; searchFocused = true } label: {
                        HStack {
                            Image(systemName: "clock.arrow.circlepath")
                                .font(.system(size: 14)).foregroundStyle(Tok.mute)
                            Text(r).font(.inter(16, .medium)).foregroundStyle(Tok.ink)
                            Spacer()
                        }
                        .frame(minHeight: 56).padding(.horizontal, 12).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Button { radio.removeRecentSearch(r) } label: {
                        Text("×").font(.system(size: 18, weight: .medium)).foregroundStyle(Tok.ink)
                            .frame(width: 36, height: 36).background(Tok.sunk, in: Circle())
                    }
                    .buttonStyle(.plain).padding(.trailing, 8)
                }
            }
        }
    }

    // MARK: station list — used by Popular, Trending, Nearby chips (matches web vList)

    @MainActor @ViewBuilder private func stationList(stations: [Station], header: String) -> some View {
        List {
            Section {
                ForEach(stations) { s in
                    StationRow(s: s).listRowBackground(Tok.bg)
                        .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20)).listRowSeparator(.hidden)
                }
            } header: {
                Text(header).font(.inter(13)).foregroundStyle(Tok.mute).textCase(nil)
                    .padding(.top, 12).padding(.bottom, 6)
            }
            .listSectionSeparator(.hidden)
        }
        .listStyle(.plain).scrollContentBackground(.hidden).background(Tok.bg)
    }

    @MainActor private var nearbyStationList: some View {
        let cx = radio.cam.x, cy = radio.cam.y
        let top = Array(radio.stations
            .filter { !radio.hiddenIDs.contains($0.id) }
            .sorted {
                let dx0 = $0.x - cx, dy0 = $0.y - cy
                let dx1 = $1.x - cx, dy1 = $1.y - cy
                return dx0*dx0 + dy0*dy0 < dx1*dx1 + dy1*dy1
            }.prefix(100))
        return stationList(stations: top, header: "Closest first")
    }

    // MARK: my stations

    @MainActor @ViewBuilder private var myStations: some View {
        let hasSaved = !radio.saved.isEmpty
        let hasSels = !radio.savedFilters.isEmpty
        if !hasSaved && !hasSels {
            VStack(spacing: 8) {
                Spacer()
                Text("Nothing here yet.")
                    .font(.inter(15)).foregroundStyle(Tok.mute)
                Text("Long-press a station or save a filter to add it.")
                    .font(.inter(13)).foregroundStyle(Tok.mute)
                Spacer()
            }
            .padding(.horizontal, 16)
        } else {
            List {
                // saved filters (sels) — matches web selRow() shown at top of mine tab
                if hasSels {
                    Section {
                        ForEach(Array(radio.savedFilters.enumerated()), id: \.offset) { i, f in
                            SavedFilterRow(filter: f) {
                                radio.applyFilter(f)
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { radio.showSheet = false }
                            } onRemove: {
                                radio.removeSavedFilter(f)
                            }
                            .listRowBackground(Tok.bg)
                            .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20))
                            .listRowSeparator(.hidden)
                        }
                    } header: {
                        Text("Saved filters · \(radio.savedFilters.count)")
                            .font(.inter(13)).foregroundStyle(Tok.mute).textCase(nil)
                            .padding(.top, 20).padding(.bottom, 6)
                    }
                    .listSectionSeparator(.hidden)
                }
                // saved stations
                if hasSaved {
                    Section {
                        ForEach(radio.saved) { s in
                            StationRow(s: s)
                                .listRowBackground(Tok.bg)
                                .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20))
                                .listRowSeparator(.hidden)
                                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                    Button(role: .destructive) { radio.removeSaved(s) } label: {
                                        Label("Remove", systemImage: "heart.slash")
                                    }
                                }
                        }
                    } header: {
                        Text("Stations · \(radio.saved.count)")
                            .font(.inter(13)).foregroundStyle(Tok.mute).textCase(nil)
                            .padding(.top, hasSels ? 16 : 20).padding(.bottom, 6)
                    }
                    .listSectionSeparator(.hidden)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Tok.bg)
        }
    }

    // MARK: sub-destinations

    @MainActor @ViewBuilder private func destination(_ d: Dest) -> some View {
        switch d {
        case .settings: SettingsScreen()
        case .hidden: HiddenScreen()
        // All 7 facet dests open the same tab-based filter view, starting on the tapped facet
        case .genre:    FilterTabView(starting: .genre)
        case .mood:     FilterTabView(starting: .mood)
        case .era:      FilterTabView(starting: .era)
        case .topic:    FilterTabView(starting: .topic)
        case .language: FilterTabView(starting: .language)
        case .country:  FilterTabView(starting: .country)
        case .region:   FilterTabView(starting: .region)
        }
    }
}

// MARK: - Saved filter row (matches web selRow)

private struct SavedFilterRow: View {
    @Environment(Radio.self) private var radio
    let filter: Radio.SavedFilter
    let onTune: () -> Void
    let onRemove: () -> Void

    var body: some View {
        let isNow = radio.currentSavedFilter == filter
        Button(action: onTune) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    // web .row.sf b::before — orange dot before name
                    HStack(spacing: 8) {
                        Circle().fill(Tok.or).frame(width: 6, height: 6)
                        Text(Radio.describeFilter(filter))
                            .font(.inter(16, .medium))
                            .foregroundStyle(isNow ? Tok.or : Tok.ink)
                            .lineLimit(1)
                    }
                    let n = radio.stations.filter { radio.matchesSavedFilter($0, f: filter) }.count
                    Text("Saved filter · \(n.formatted()) stations")
                        .font(.inter(13)).foregroundStyle(Tok.mute).lineLimit(1)
                }
                Spacer()
            }
            .frame(minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive, action: onRemove) {
                Label("Remove", systemImage: "minus.circle")
            }
        }
        .contextMenu {
            Button("Remove from My stations", systemImage: "minus.circle", role: .destructive) { onRemove() }
        }
    }
}

// web title(): capitalize first letter of each space-separated word, avoiding Swift's
// capitalized which treats digit→letter as a word boundary ("1980s" → "1980S")
private func titleCase(_ s: String) -> String {
    s.split(separator: " ", omittingEmptySubsequences: false)
        .map { w in w.first.map { String($0).uppercased() + w.dropFirst() } ?? "" }
        .joined(separator: " ")
}

// MARK: - Chip button

private struct ChipButton: View {
    let label: String
    let selected: Bool
    var count: Int? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(label)
                // web .pill em{opacity:.6;margin-left:6px} — count badge when saved > 0
                if let n = count {
                    Text("\(n)")
                        .monospacedDigit()
                        .opacity(0.6)
                }
            }
            .font(.inter(14, .medium))
            .lineLimit(1)
            .foregroundStyle(selected ? Tok.bg : Tok.ink)
            .padding(.horizontal, 14)
            .frame(height: 36)
            .background(selected ? Tok.ink : .clear, in: Capsule())
            .overlay(Capsule().stroke(selected ? Tok.ink : Tok.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .fixedSize()
        .animation(.easeOut(duration: 0.15), value: selected)
    }
}

// MARK: - Station row

struct StationRow: View {
    @Environment(Radio.self) private var radio
    let s: Station
    @State private var showRename = false
    @State private var renameText = ""

    var body: some View {
        Button { radio.tuneToStation(s) } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    // name turns orange when playing — matches web .row.now b{color:var(--or)}
                    Text(radio.displayName(for: s))
                        .font(.inter(16, .medium))
                        .foregroundStyle(radio.displayStation == s ? Tok.or : Tok.ink)
                        .lineLimit(1)
                    Text(s.rowMeta)
                        .font(.inter(13)).foregroundStyle(Tok.mute).lineLimit(1)
                }
                Spacer()
                // saved indicator — matches web .row .sv.on (20px orange disc + white check)
                if radio.isSaved(s) {
                    ZStack {
                        Circle().fill(Tok.or)
                        Glyph(kind: .check)
                            .stroke(Color.white, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    }
                    .frame(width: 20, height: 20)
                }
            }
            .frame(minHeight: 56)   // matches web .row{min-height:56px}
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            let saved = radio.isSaved(s)
            Button(saved ? "Remove from My stations" : "Add to My stations",
                   systemImage: saved ? "minus.circle" : "plus.circle") {
                radio.toggleSaved(for: s)
            }
            Button("Rename", systemImage: "pencil") {
                renameText = radio.displayName(for: s)
                showRename = true
            }
            Button("Hide station", systemImage: "eye.slash", role: .destructive) {
                radio.hide(s)
            }
        }
        .alert("Rename station", isPresented: $showRename) {
            TextField("Name", text: $renameText).autocorrectionDisabled()
            Button("Save") { radio.rename(s, to: renameText) }
            Button("Cancel", role: .cancel) {}
        }
    }
}

// MARK: - Filter row

private struct FilterRow: View {
    let label: String
    let value: String?
    var preview: String? = nil
    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                // web .row b{font-weight:500;font-size:16px}
                Text(label).font(.inter(16, .medium)).foregroundStyle(Tok.ink)
                // web: small sub-text shows top-3 values when no filter set
                if let p = preview, !p.isEmpty {
                    Text(p).font(.inter(13)).foregroundStyle(Tok.mute).lineLimit(1)
                }
            }
            Spacer()
            // web .fv: "Any" (muted) or current value (orange semibold), font-size:15px
            Text(value ?? "Any")
                .font(.inter(15, value == nil ? .regular : .semibold))
                .foregroundStyle(value == nil ? Tok.mute : Tok.or)
                .lineLimit(1)
            // web: .row .chev{font-size:22px} shown only when no filter set
            if value == nil {
                Text("›")
                    .font(.system(size: 22)).foregroundStyle(Tok.mute)
                    .padding(.leading, 2)
            }
        }
        .padding(.horizontal, 12)   // web .row{padding:8px 12px} — 12px horizontal
        .frame(minHeight: 56)   // web .row{min-height:56px} inside .frow
    }
}

// MARK: - Nav row (matches web navRow: label + optional sub + › chevron)

private struct NavRow: View {
    let label: String
    var sub: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(label).font(.inter(16, .medium)).foregroundStyle(Tok.ink)
                    if let s = sub {
                        Text(s).font(.inter(13)).foregroundStyle(Tok.mute)
                    }
                }
                Spacer()
                Text("›").font(.system(size: 22)).foregroundStyle(Tok.mute)
            }
            .frame(minHeight: 56, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Tab-based filter view (all 7 facets in one screen, switch via chips at top)

private struct FilterTabView: View {
    @Environment(Radio.self) private var radio
    @State private var selectedFacet: Facet
    @State private var query = ""
    @FocusState private var searchFocused: Bool

    private static let facets: [(Facet, String, Bool)] = [
        (.genre, "Genre", true), (.mood, "Mood", true), (.era, "Era", true),
        (.topic, "Topic", true), (.language, "Language", true),
        (.country, "Country", false), (.region, "Region", false),
    ]

    init(starting: Facet) { _selectedFacet = State(initialValue: starting) }

    @MainActor private func items(for f: Facet) -> [(String, Int)] {
        switch f {
        case .genre:    return radio.topGenres
        case .mood:     return radio.topMoods
        case .era:      return radio.topEras
        case .topic:    return radio.topTopics
        case .language: return radio.topLanguages
        case .country:  return radio.topCountries
        case .region:   return radio.topRegions
        }
    }

    @MainActor private func selected(for f: Facet) -> [String] {
        switch f {
        case .genre:    return radio.filterGenre
        case .mood:     return radio.filterMood
        case .era:      return radio.filterEra
        case .topic:    return radio.filterTopic
        case .language: return radio.filterLanguage
        case .country:  return radio.filterCountry
        case .region:   return radio.filterRegion
        }
    }
    @MainActor private func isSelected(_ value: String, for f: Facet) -> Bool { selected(for: f).contains(value) }

    private func capitalize(for f: Facet) -> Bool { f != .country && f != .region }

    @MainActor private var visibleFacets: [(Facet, String, Bool)] {
        Self.facets.filter { f, _, _ in f != .region || !radio.filterCountry.isEmpty }
    }

    @MainActor private var filteredItems: [(String, Int)] {
        let all = items(for: selectedFacet)
        let base = query.isEmpty ? all : all.filter { $0.0.lowercased().contains(query.lowercased()) }
        guard query.isEmpty else { return base }
        // selected values first
        let sel = selected(for: selectedFacet)
        return base.filter { sel.contains($0.0) } + base.filter { !sel.contains($0.0) }
    }

    private var placeholder: String {
        let name = Self.facets.first { $0.0 == selectedFacet }?.1.lowercased() ?? "values"
        return "Search \(name)"
    }

    var body: some View {
        VStack(spacing: 0) {
            // Facet tab chips — horizontally scrollable, same pill style as main chips
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(visibleFacets, id: \.0) { facet, label, _ in
                        let isActive = !selected(for: facet).isEmpty
                        Button {
                            selectedFacet = facet
                            query = ""
                        } label: {
                            HStack(spacing: 4) {
                                Text(label).font(.inter(14, .medium)).lineLimit(1)
                                if isActive {
                                    Circle().fill(selectedFacet == facet ? Tok.bg : Tok.or)
                                        .frame(width: 6, height: 6)
                                }
                            }
                            .foregroundStyle(selectedFacet == facet ? Tok.bg : Tok.ink)
                            .padding(.horizontal, 14).frame(height: 36)
                            .background(selectedFacet == facet ? Tok.ink : .clear, in: Capsule())
                            .overlay(Capsule().stroke(selectedFacet == facet ? Tok.ink : Tok.line, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .animation(.easeOut(duration: 0.15), value: selectedFacet)
                    }
                }
                .padding(.horizontal, 16)
            }
            .padding(.vertical, 12)

            // Search box
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(Tok.mute).font(.system(size: 14))
                TextField(placeholder, text: $query)
                    .font(.inter(15)).autocorrectionDisabled().focused($searchFocused)
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(Tok.mute)
                    }.buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(Tok.sunk, in: RoundedRectangle(cornerRadius: 10))
            .padding(.horizontal, 16).padding(.bottom, 10)

            Divider().background(Tok.line)

            // Values list (multi-select: tap toggles; "Any" clears the facet)
            let sel = selected(for: selectedFacet)
            let cap = capitalize(for: selectedFacet)
            let facetName = Self.facets.first { $0.0 == selectedFacet }?.1.lowercased() ?? ""
            let all = filteredItems
            let nAll = items(for: selectedFacet).count
            List {
                if query.isEmpty {
                    // "Any [facet]" row — matches web valRow(f,null,`Any ${FNAME[f].toLowerCase()}`,...)
                    Button { radio.clearFacet(selectedFacet) } label: {
                        HStack {
                            Text("Any \(facetName)").font(.inter(16))
                                .foregroundStyle(sel.isEmpty ? Tok.or : Tok.ink)
                            Spacer()
                            ZStack {
                                if sel.isEmpty {
                                    Circle().fill(Tok.or)
                                    Circle().fill(Tok.bg).frame(width: 14, height: 14)
                                } else {
                                    Circle().strokeBorder(Tok.line, lineWidth: 2)
                                }
                            }
                            .frame(width: 22, height: 22)
                        }
                        .frame(minHeight: 56)
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(Tok.bg)
                    .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20))
                    .listRowSeparator(.hidden)
                }

                let header: String = {
                    if !query.isEmpty {
                        return all.isEmpty ? "No matches" : "\(all.count) \(all.count == 1 ? "match" : "matches")"
                    }
                    let selCount = sel.count
                    let pick = selCount > 0 ? "\(selCount) selected · " : ""
                    return "\(nAll.formatted()) \(facetName)s · \(pick)pick any"
                }()
                Section {
                    ForEach(all, id: \.0) { item, count in
                        let on = sel.contains(item)
                        Button { radio.toggleFilter(selectedFacet, value: item) } label: {
                            HStack {
                                Text(cap ? titleCase(item) : item)
                                    .font(.inter(16)).foregroundStyle(on ? Tok.or : Tok.ink)
                                Spacer()
                                Text("\(count)").font(.inter(14)).foregroundStyle(Tok.mute).monospacedDigit()
                                ZStack {
                                    if on {
                                        RoundedRectangle(cornerRadius: 7).fill(Tok.or)
                                        Text("✓").font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                                    } else {
                                        RoundedRectangle(cornerRadius: 7).strokeBorder(Tok.line, lineWidth: 2)
                                    }
                                }
                                .frame(width: 22, height: 22)
                            }
                            .frame(minHeight: 56)
                        }
                        // web .row.on{background:#fdf1ea} — orange tint when selected
                        .buttonStyle(.plain)
                        .listRowBackground(on ? Tok.or.opacity(0.08) : Tok.bg)
                        .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20))
                        .listRowSeparator(.hidden)
                    }
                } header: {
                    Text(header).font(.inter(13)).foregroundStyle(Tok.mute).textCase(nil)
                        .padding(.top, 8).padding(.bottom, 4)
                }
                .listSectionSeparator(.hidden)
            }
            .listStyle(.plain).scrollContentBackground(.hidden).background(Tok.bg)
            .scrollDismissesKeyboard(.interactively)
        }
        .background(Tok.bg.ignoresSafeArea())
        .navigationTitle("Filter")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: selectedFacet) { _, _ in searchFocused = false }
    }
}

// MARK: - Settings screen

private struct SettingsScreen: View {
    @Environment(Radio.self) private var radio

    var body: some View {
        List {
            // about card — matches web .about{padding:14px;border-radius:16px;background:var(--sunk)}
            Section {
                HStack(spacing: 14) {
                    // logo: web .about svg{width:52px;height:52px;border-radius:13px;background:var(--bg)}
                    // bars: 4 short (height 9, opacities .25/.5) + orange needle (height 29)
                    HStack(spacing: 3) {
                        ForEach([0.25, 0.5, 1.0, 0.5, 0.25], id: \.self) { h in
                            if h == 1.0 {
                                RoundedRectangle(cornerRadius: 2.2).fill(Tok.or).frame(width: 4, height: 25)
                            } else {
                                RoundedRectangle(cornerRadius: 1.2).fill(Tok.ink.opacity(h)).frame(width: 2.4, height: 8)
                            }
                        }
                    }
                    .frame(width: 44, height: 44, alignment: .bottom)
                    .background(Tok.bg, in: RoundedRectangle(cornerRadius: 10))
                    VStack(alignment: .leading, spacing: 2) {
                        // web .about b{font-size:18px;font-weight:600}
                        Text("Welle").font(.inter(18, .semibold)).tracking(-0.1).foregroundStyle(Tok.ink)
                        // web .about small i{color:var(--ink)} — "VEL-uh" and "wave" in ink, rest muted
                        (Text("Say ").foregroundColor(Tok.mute) + Text("VEL-uh").foregroundColor(Tok.ink) + Text(", German for ").foregroundColor(Tok.mute) + Text("wave").foregroundColor(Tok.ink))
                            .font(.inter(13))
                        let n = radio.stations.count
                        Text(n > 0 ? "\(n.formatted()) live stations · world radio" : "World radio")
                            .font(.inter(13)).foregroundStyle(Tok.mute).monospacedDigit()
                    }
                }
                .padding(14)
                .background(Tok.sunk, in: RoundedRectangle(cornerRadius: 16))
                .listRowBackground(Tok.bg)
                .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 4, trailing: 12))
                .listRowSeparator(.hidden)
            }
            .listSectionSeparator(.hidden)

            // Appearance — matches web .seg segmented control after sec('Appearance')
            Section {
                Picker("Theme", selection: Binding(get: { radio.theme }, set: { radio.theme = $0 })) {
                    Text("System").tag("auto")
                    Text("Light").tag("light")
                    Text("Dark").tag("dark")
                }
                .pickerStyle(.segmented)
                .listRowBackground(Tok.bg)
                .listRowInsets(EdgeInsets(top: 4, leading: 12, bottom: 8, trailing: 12))
                .listRowSeparator(.hidden)
            } header: {
                Text("Appearance").font(.inter(13)).foregroundStyle(Tok.mute).textCase(nil)
            }
            .listSectionSeparator(.hidden)

            // Hidden — matches web sec('Hidden')
            Section {
                if radio.hiddenIDs.isEmpty {
                    Text("Stations and tags you hide show up here, so you can bring them back.")
                        .font(.inter(13)).foregroundStyle(Tok.mute)
                        .listRowBackground(Tok.bg)
                        .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20))
                        .listRowSeparator(.hidden)
                } else {
                    NavigationLink {
                        HiddenScreen()
                    } label: {
                        HStack {
                            Text("Hidden stations").font(.inter(16)).foregroundStyle(Tok.ink)
                            Spacer()
                            Text("\(radio.hiddenIDs.count)").font(.inter(14)).foregroundStyle(Tok.mute).monospacedDigit()
                        }
                        .frame(minHeight: 44)
                    }
                    .listRowBackground(Tok.bg)
                    .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20))
                    .listRowSeparator(.hidden)
                }
            } header: {
                Text("Hidden").font(.inter(13)).foregroundStyle(Tok.mute).textCase(nil)
            }
            .listSectionSeparator(.hidden)

            // Share (iOS-specific — no web equivalent; native share sheet)
            Section {
                if let s = radio.displayStation {
                    let stationURL = URL(string: "https://welle.radio/?station=\(s.id)")!
                    ShareLink(item: stationURL, message: Text(radio.displayName(for: s) + " on Welle")) {
                        HStack {
                            Text("Share this station").font(.inter(16)).foregroundStyle(Tok.ink)
                            Spacer()
                            Image(systemName: "square.and.arrow.up").font(.system(size: 15)).foregroundStyle(Tok.mute)
                        }
                        .frame(minHeight: 44)
                    }
                    .listRowBackground(Tok.bg)
                    .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20))
                    .listRowSeparator(.hidden)
                }
                let welleURL = URL(string: "https://welle.radio/")!
                ShareLink(item: welleURL, message: Text("Thousands of live radio stations from around the world on one dial.")) {
                    HStack {
                        Text("Share Welle").font(.inter(16)).foregroundStyle(Tok.ink)
                        Spacer()
                        Image(systemName: "square.and.arrow.up").font(.system(size: 15)).foregroundStyle(Tok.mute)
                    }
                    .frame(minHeight: 44)
                }
                .listRowBackground(Tok.bg)
                .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20))
                .listRowSeparator(.hidden)
            } header: {
                Text("Share").font(.inter(13)).foregroundStyle(Tok.mute).textCase(nil)
            }
            .listSectionSeparator(.hidden)

            // Help — matches web sec('Help')
            Section {
                NavigationLink(destination: WhatsNewView()) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("What's new").font(.inter(16)).foregroundStyle(Tok.ink)
                        Text("Version \(RELEASES[0].version), and every one before it")
                            .font(.inter(13)).foregroundStyle(Tok.mute)
                    }
                    .frame(minHeight: 56, alignment: .leading)
                }
                .listRowBackground(Tok.bg)
                .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20))
                .listRowSeparator(.hidden)
                Button {
                    radio.retakeTour()
                    radio.showSheet = false
                } label: {
                    HStack {
                        Text("Take the tour").font(.inter(16)).foregroundStyle(Tok.ink)
                        Spacer()
                        Text("›").font(.system(size: 22)).foregroundStyle(Tok.mute)
                    }
                    .frame(minHeight: 56)
                }
                .buttonStyle(.plain)
                .listRowBackground(Tok.bg)
                .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20))
                .listRowSeparator(.hidden)
            } header: {
                Text("Help").font(.inter(13)).foregroundStyle(Tok.mute).textCase(nil)
            }
            .listSectionSeparator(.hidden)

            // About — matches web sec('About') with 3 external links
            Section {
                Link(destination: URL(string: "https://welle.radio/system.html")!) {
                    HStack {
                        Text("Design system").font(.inter(16)).foregroundStyle(Tok.ink)
                        Spacer()
                        Text("↗").foregroundStyle(Tok.mute)
                    }
                    .frame(minHeight: 56)
                }
                .listRowBackground(Tok.bg)
                .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20))
                .listRowSeparator(.hidden)
                Link(destination: URL(string: "https://github.com/carlosmarch/welle-world-radio")!) {
                    HStack {
                        Text("Star on GitHub").font(.inter(16)).foregroundStyle(Tok.ink)
                        Spacer()
                        Text("↗").foregroundStyle(Tok.mute)
                    }
                    .frame(minHeight: 56)
                }
                .listRowBackground(Tok.bg)
                .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20))
                .listRowSeparator(.hidden)
                Link(destination: URL(string: "https://www.radio-browser.info/")!) {
                    HStack {
                        Text("Station data").font(.inter(16)).foregroundStyle(Tok.ink)
                        Spacer()
                        Text("↗").foregroundStyle(Tok.mute)
                    }
                    .frame(minHeight: 56)
                }
                .listRowBackground(Tok.bg)
                .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20))
                .listRowSeparator(.hidden)
            } header: {
                Text("About").font(.inter(13)).foregroundStyle(Tok.mute).textCase(nil)
            }
            .listSectionSeparator(.hidden)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Tok.bg.ignoresSafeArea())
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Hidden stations screen

private struct HiddenScreen: View {
    @Environment(Radio.self) private var radio

    var body: some View {
        let hidden = radio.stations.filter { radio.hiddenIDs.contains($0.id) }
        List {
            if hidden.isEmpty {
                Text("No hidden stations.").font(.inter(15)).foregroundStyle(Tok.mute).listRowBackground(Tok.bg)
            } else {
                ForEach(hidden) { s in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(radio.displayName(for: s)).font(.inter(16)).foregroundStyle(Tok.ink)
                            Text(s.country).font(.inter(13)).foregroundStyle(Tok.mute)
                        }
                        Spacer()
                        Button("Show") { radio.unhide(s.id) }
                            .font(.inter(14, .medium)).foregroundStyle(Tok.or).buttonStyle(.plain)
                    }
                    .listRowBackground(Tok.bg)
                }
                Button("Show all") { radio.unhideAll() }
                    .font(.inter(15, .medium)).foregroundStyle(Tok.or).listRowBackground(Tok.bg)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Tok.bg.ignoresSafeArea())
        .navigationTitle("Hidden stations")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - What's new

struct Release {
    let version: String
    let date: String
    let title: String
    let new: [String]
    let better: [String]
    let fixed: [String]
}

// mirrors web RELEASES[], newest first
let RELEASES: [Release] = [
    Release(version: "2.1.4", date: "2026-12-28", title: "The cover stays in view", new: [], better: ["A song's cover sits beside the station's name, and grows when you open the player", "The mini player in Settings shows it too, and looks like the player in Browse"], fixed: []),
    Release(version: "2.1.3", date: "2026-12-28", title: "The right station", new: [], better: [], fixed: ["Links and return visits open the station itself, not another one from the same place"]),
    Release(version: "2.1.2", date: "2026-12-28", title: "Quieter topics", new: [], better: ["Topics have patterns for covers, like genres, in place of small pictures"], fixed: []),
    Release(version: "2.1.1", date: "2026-12-28", title: "Straight to Browse", new: [], better: ["The clip in What's new shows the new covers"], fixed: ["Open Browse closes the player's list, so the page is in view"]),
    Release(version: "2.1.0", date: "2026-12-28", title: "Every release in one place", new: ["What's new lists every version of Welle, with pictures"], better: [], fixed: []),
    Release(version: "2.0.1", date: "2026-12-28", title: "Clearer covers", new: [], better: ["Covers say what they are: a pattern for each family of genres", "A genre mixed with a country shows that country in the genre's pattern"], fixed: []),
    Release(version: "2.0.0", date: "2026-12-28", title: "Browse", new: ["Browse, in place of Tags and the filters: search, your stations and every kind of radio on one page", "Tap tags to mix them", "Suggestions that learn from what you save and play, only on this device", "A List button in the player"], better: ["The player slides from closed to controls to list, in Browse too", "Lock sits in the player on the map, Random in Browse"], fixed: []),
    Release(version: "1.13.0", date: "2026-12-28", title: "The song playing", new: ["The song playing, under the station's name", "Song covers in the player and on the lock screen", "Find a song on Spotify or Deezer", "Songs: a list of what you've heard"], better: [], fixed: ["Play works again from the iPhone lock screen after a pause"]),
    Release(version: "1.12.0", date: "2026-12-27", title: "Rings while it plays", new: ["Rings spread from the orange dot while a station plays"], better: ["The name, save and play come back in turn when you let go of the scale", "The play button springs when pressed"], fixed: []),
    Release(version: "1.11.0", date: "2026-12-26", title: "All of Radio Browser", new: ["Search all of Radio Browser, not just the stations on this device", "Thousands more popular stations, placed by state or country"], better: ["Stations without tags get them from their name", "Tuning a filter fetches the rest of its stations"], fixed: []),
    Release(version: "1.10.0", date: "2026-12-21", title: "Back to where you left off", new: ["Come back on a globe that turns to your last station"], better: ["Return visits start at once: the station list stays on the device"], fixed: []),
    Release(version: "1.9.0", date: "2026-12-15", title: "Swipe to go back", new: ["Swipe right to go back in Settings"], better: ["The first visit stays quiet until you touch the scale, the map or play"], fixed: []),
    Release(version: "1.8.1", date: "2026-12-14", title: "Steadier loading", new: [], better: [], fixed: ["Stations load from live Radio Browser servers only"]),
    Release(version: "1.8.0", date: "2026-12-13", title: "Start with what you like", new: ["Pick what you like to hear on the first visit"], better: ["Search moves to the top, with Cancel and an × to clear"], fixed: []),
    Release(version: "1.7.0", date: "2026-12-08", title: "Mini player", new: ["What's playing stays at hand in Settings on phones, with save"], better: ["Settings rises from below on phones"], fixed: []),
    Release(version: "1.6.0", date: "2026-12-05", title: "Long-press any station", new: ["The menu to save, share, rename or hide opens from every list"], better: [], fixed: []),
    Release(version: "1.5.0", date: "2026-12-04", title: "The list in the player", new: ["The player lists the stations you've tuned", "Long-press one to save, share, rename or hide it"], better: [], fixed: []),
    Release(version: "1.4.0", date: "2026-12-03", title: "Lists on the scale", new: ["Tune the scale to My stations, Popular, Trending or Nearby", "Near you, once you allow your location"], better: [], fixed: []),
    Release(version: "1.3.0", date: "2026-12-02", title: "Sync and share", new: ["Keep devices in sync: encrypted, no account", "Send your stations to another device with a QR code or link", "Share a station or a filter as a link", "Tap a dot on the map to tune it"], better: ["The map and the scale move as one", "Random sweeps the needle to the station", "Press the keys in Keyboard shortcuts to use them"], fixed: ["A quick double tap no longer zooms the page", "Dragging the map always lands on a station"]),
    Release(version: "1.2.0", date: "2026-12-01", title: "Waves through the map", new: ["Play sends a wave through the map, and pause draws it back"], better: ["With Lock on, dragging the map moves the needle, not what plays", "The design system opens over the radio, which keeps playing"], fixed: []),
    Release(version: "1.1.0", date: "2026-11-30", title: "The globe and the tour", new: ["Zoom out and the map becomes a globe", "A short tour of how Welle works", "Play and pause beside the station's name"], better: ["Station names rise in letter by letter", "Random keeps to what's tuned", "More room under the scale on phones"], fixed: ["Saving a station no longer stops it", "No more blur or haze at the top of iPhone screens"]),
    Release(version: "1.0.0", date: "2026-11-29", title: "The first Welle", new: ["A world map and one tuning scale, in light and dark", "My stations, and filters by genre, mood, era, language and country", "Rename or hide any station", "A player behind the handle, with Lock to browse while you listen"], better: [], fixed: []),
]

struct WhatsNewView: View {
    var body: some View {
        List {
            ForEach(Array(RELEASES.enumerated()), id: \.offset) { i, r in
                Section {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(r.title)
                            .font(.inter(20, .semibold)).tracking(-0.2).foregroundStyle(Tok.ink)
                            .padding(.bottom, 2)
                        Text("\(r.version) · \(formattedDate(r.date))")
                            .font(.inter(14)).foregroundStyle(Tok.mute).monospacedDigit()
                        if !r.new.isEmpty {
                            kindRows(label: "New", items: r.new)
                        }
                        if !r.better.isEmpty {
                            kindRows(label: "Better", items: r.better)
                        }
                        if !r.fixed.isEmpty {
                            kindRows(label: "Fixed", items: r.fixed)
                        }
                    }
                    .padding(.vertical, 8)
                    .listRowBackground(Tok.bg)
                    .listRowSeparator(.hidden)
                }
                .listSectionSeparator(i == 0 ? .hidden : .visible)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Tok.bg.ignoresSafeArea())
        .navigationTitle("What's new")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder private func kindRows(label: String, items: [String]) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(label)
                .font(.inter(14)).foregroundStyle(Tok.mute)
                .frame(width: 48, alignment: .leading)
                .padding(.top, 12)
            VStack(alignment: .leading, spacing: 6) {
                ForEach(items, id: \.self) { item in
                    Text(item).font(.inter(16)).foregroundStyle(Tok.ink)
                }
            }
            .padding(.top, 12)
        }
    }

    private func formattedDate(_ s: String) -> String {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_GB")
        guard let d = f.date(from: s) else { return s }
        let out = DateFormatter(); out.dateStyle = .long; out.locale = Locale(identifier: "en_GB")
        return out.string(from: d)
    }
}

