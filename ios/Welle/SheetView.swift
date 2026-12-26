import SwiftUI

/* the full-height panel: search, filters, My stations and Settings.
   drops from the top on iPhone, matching the web app's behaviour */
struct SheetView: View {
    @Environment(Radio.self) private var radio
    @State private var chip: Chip = .all
    @State private var query = ""
    @FocusState private var searchFocused: Bool

    enum Chip: String, CaseIterable, Identifiable {
        case all = "All", saved = "My stations"
        var id: String { rawValue }
    }

    enum Dest: Hashable {
        case settings, genre, country, hidden
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                header
                Divider().background(Tok.line)
                content
            }
            .background(Tok.bg.ignoresSafeArea())
            .navigationDestination(for: Dest.self) { dest in
                destination(dest)
            }
        }
        .tint(Tok.or)
    }

    // MARK: header

    @MainActor private var header: some View {
        VStack(spacing: 10) {
            HStack {
                Text("Welle").font(.inter(20, .semibold)).tracking(-0.2).foregroundStyle(Tok.ink)
                Spacer()
                NavigationLink(value: Dest.settings) {
                    Image(systemName: "gearshape")
                        .font(.system(size: 18))
                        .foregroundStyle(Tok.mute)
                        .frame(width: 36, height: 36)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Settings")
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { radio.showSheet = false }
                } label: {
                    Text("Done").font(.inter(16, .medium)).foregroundStyle(Tok.or)
                }
                .padding(.leading, 4)
            }

            // search box
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 15))
                    .foregroundStyle(Tok.mute)
                TextField("Search stations", text: $query)
                    .font(.inter(16))
                    .foregroundStyle(Tok.ink)
                    .autocorrectionDisabled()
                    .focused($searchFocused)
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(Tok.mute)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 10)
            .background(Tok.sunk, in: RoundedRectangle(cornerRadius: 12))

            // chips (hidden while typing)
            if query.isEmpty {
                HStack(spacing: 8) {
                    ForEach(Chip.allCases) { c in
                        ChipButton(label: c.rawValue, selected: chip == c) { chip = c }
                    }
                    Spacer()
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 10)
    }

    // MARK: content

    @MainActor @ViewBuilder private var content: some View {
        if !query.isEmpty {
            searchResults
        } else if chip == .saved {
            myStations
        } else {
            allView
        }
    }

    // MARK: search results

    @MainActor private var searchResults: some View {
        let results = radio.stations.filter {
            !radio.hiddenIDs.contains($0.id) && matchesQuery($0)
        }.prefix(120)
        return List(Array(results)) { s in
            StationRow(s: s)
                .listRowBackground(Tok.bg)
                .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))
        }
        .listStyle(.plain)
        .scrollDismissesKeyboard(.interactively)
    }

    @MainActor private func matchesQuery(_ s: Station) -> Bool {
        let q = query.lowercased()
        return radio.displayName(for: s).lowercased().contains(q)
            || s.country.lowercased().contains(q)
            || s.state.lowercased().contains(q)
            || s.tags.contains { $0.lowercased().contains(q) }
    }

    // MARK: all view

    @MainActor private var allView: some View {
        List {
            if radio.filterActive {
                Section {
                    HStack {
                        Text(radio.filterDescription).font(.inter(15, .medium)).foregroundStyle(Tok.or)
                        Text("· \(radio.filteredCount) stations").font(.inter(14)).foregroundStyle(Tok.mute)
                        Spacer()
                        Button { radio.clearFilter() } label: {
                            Text("Clear").font(.inter(14, .medium)).foregroundStyle(Tok.or)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.vertical, 2)
                }
                .listRowBackground(Tok.or.opacity(0.08))
            }

            Section("Filters") {
                NavigationLink(value: Dest.genre) {
                    FilterRow(label: "Genre", value: radio.filterGenre?.capitalized)
                }
                .listRowBackground(Tok.bg)
                NavigationLink(value: Dest.country) {
                    FilterRow(label: "Country", value: radio.filterCountry)
                }
                .listRowBackground(Tok.bg)
            }
            .listSectionSeparator(.hidden)

            if !radio.list.isEmpty {
                Section("In view · \(radio.list.count)") {
                    ForEach(radio.list) { s in
                        StationRow(s: s)
                            .listRowBackground(Tok.bg)
                            .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Tok.bg)
    }

    // MARK: my stations

    @MainActor @ViewBuilder private var myStations: some View {
        if radio.saved.isEmpty {
            VStack(spacing: 12) {
                Spacer()
                Text("No saved stations yet.")
                    .font(.inter(16)).foregroundStyle(Tok.mute)
                Text("Tap ⊕ on any station to save it.")
                    .font(.inter(14)).foregroundStyle(Tok.mute)
                Spacer()
            }
        } else {
            List {
                ForEach(radio.saved) { s in
                    StationRow(s: s)
                        .listRowBackground(Tok.bg)
                        .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) { radio.removeSaved(s) } label: {
                                Label("Remove", systemImage: "heart.slash")
                            }
                        }
                }
            }
            .listStyle(.plain)
        }
    }

    // MARK: sub-destinations

    @MainActor @ViewBuilder private func destination(_ d: Dest) -> some View {
        switch d {
        case .settings: SettingsScreen()
        case .genre:
            FilterPicker(title: "Genre", items: radio.topGenres, current: radio.filterGenre) { v in
                radio.setFilter(genre: v, country: radio.filterCountry)
            }
        case .country:
            FilterPicker(title: "Country", items: radio.topCountries, current: radio.filterCountry) { v in
                radio.setFilter(genre: radio.filterGenre, country: v)
            }
        case .hidden: HiddenScreen()
        }
    }
}

// MARK: - Chip button

private struct ChipButton: View {
    let label: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.inter(14, selected ? .medium : .regular))
                .foregroundStyle(selected ? Tok.or : Tok.mute)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(selected ? Tok.or.opacity(0.1) : Tok.sunk, in: Capsule())
        }
        .buttonStyle(.plain)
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
                // playing indicator
                if radio.displayStation == s {
                    Image(systemName: "waveform")
                        .font(.system(size: 13))
                        .foregroundStyle(Tok.or)
                        .frame(width: 16)
                } else {
                    Spacer().frame(width: 16)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(radio.displayName(for: s))
                        .font(.inter(16, .medium)).foregroundStyle(Tok.ink).lineLimit(1)
                    Text(s.meta)
                        .font(.inter(13)).foregroundStyle(Tok.mute).lineLimit(1)
                }
                Spacer()
                if radio.isSaved(s) {
                    Circle().fill(Tok.or).frame(width: 7, height: 7)
                }
            }
            .padding(.vertical, 10)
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
    var body: some View {
        HStack {
            Text(label).font(.inter(16)).foregroundStyle(Tok.ink)
            Spacer()
            Text(value ?? "Any")
                .font(.inter(15))
                .foregroundStyle(value == nil ? Tok.mute : Tok.or)
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Filter picker

private struct FilterPicker: View {
    @Environment(Radio.self) private var radio
    let title: String
    let items: [(String, Int)]
    let current: String?
    let onSelect: (String?) -> Void
    @State private var query = ""
    @Environment(\.dismiss) private var dismiss

    @MainActor private var filtered: [(String, Int)] {
        query.isEmpty ? items : items.filter { $0.0.lowercased().contains(query.lowercased()) }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(Tok.mute).font(.system(size: 14))
                TextField("Search", text: $query).font(.inter(15)).autocorrectionDisabled()
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(Tok.sunk, in: RoundedRectangle(cornerRadius: 10))
            .padding(.horizontal, 16).padding(.vertical, 10)
            Divider().background(Tok.line)
            List {
                Button {
                    onSelect(nil); dismiss()
                } label: {
                    HStack {
                        Text("Any").font(.inter(16)).foregroundStyle(current == nil ? Tok.or : Tok.ink)
                        Spacer()
                        if current == nil { Image(systemName: "checkmark").foregroundStyle(Tok.or) }
                    }
                    .padding(.vertical, 2)
                }
                .buttonStyle(.plain).listRowBackground(Tok.bg)
                ForEach(filtered, id: \.0) { item, count in
                    Button {
                        onSelect(item); dismiss()
                    } label: {
                        HStack {
                            Text(title == "Genre" ? item.capitalized : item)
                                .font(.inter(16))
                                .foregroundStyle(current == item ? Tok.or : Tok.ink)
                            Spacer()
                            Text("\(count)").font(.inter(14)).foregroundStyle(Tok.mute).monospacedDigit()
                            if current == item {
                                Image(systemName: "checkmark").foregroundStyle(Tok.or).padding(.leading, 4)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    .buttonStyle(.plain).listRowBackground(Tok.bg)
                }
            }
            .listStyle(.plain).scrollContentBackground(.hidden).background(Tok.bg)
        }
        .background(Tok.bg.ignoresSafeArea())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Settings screen

private struct SettingsScreen: View {
    @Environment(Radio.self) private var radio

    var body: some View {
        List {
            Section("Appearance") {
                Picker("Theme", selection: Binding(get: { radio.theme }, set: { radio.theme = $0 })) {
                    Text("System").tag("auto")
                    Text("Light").tag("light")
                    Text("Dark").tag("dark")
                }
                .pickerStyle(.segmented)
                .listRowBackground(Tok.bg)
            }
            Section("My stations") {
                HStack {
                    Text("Saved"); Spacer()
                    Text("\(radio.saved.count)").foregroundStyle(Tok.mute).monospacedDigit()
                }
                .font(.inter(16)).listRowBackground(Tok.bg)
            }
            Section("Hidden") {
                NavigationLink("Hidden stations (\(radio.hiddenIDs.count))") {
                    HiddenScreen()
                }
                .font(.inter(16)).listRowBackground(Tok.bg)
                .disabled(radio.hiddenIDs.isEmpty)
                .foregroundStyle(radio.hiddenIDs.isEmpty ? Tok.mute : Tok.ink)
            }
            Section("About") {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Welle — world radio").font(.inter(16, .medium)).foregroundStyle(Tok.ink)
                    Text("Version 0.1").font(.inter(13)).foregroundStyle(Tok.mute)
                }
                .listRowBackground(Tok.bg)
                HStack {
                    Text("Stations from"); Spacer(); Text("Radio Browser").foregroundStyle(Tok.mute)
                }
                .font(.inter(15)).listRowBackground(Tok.bg)
                HStack {
                    Text("Stations"); Spacer()
                    Text("\(radio.stations.count)").foregroundStyle(Tok.mute).monospacedDigit()
                }
                .font(.inter(15)).listRowBackground(Tok.bg)
            }
        }
        .listStyle(.insetGrouped)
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
