import AVFoundation
import MediaPlayer
import UIKit

/* the stream: avplayer, the audio session, lock screen and headphone controls, and the song title many stations send */
@MainActor @Observable final class Player {
    enum Status { case idle, loading, playing, failed }
    private(set) var state: Status = .idle
    private(set) var songTitle: String?
    private(set) var songArtURL: URL?   // Deezer CDN cover, fetched from NOW_API

    @ObservationIgnored var onPlay: (() -> Void)?
    @ObservationIgnored var onPause: (() -> Void)?
    @ObservationIgnored var onToggle: (() -> Void)?
    @ObservationIgnored var onStep: ((Int) -> Void)?

    @ObservationIgnored private let av = AVPlayer()
    @ObservationIgnored private var station: Station?
    @ObservationIgnored private var statusObs: NSKeyValueObservation?
    @ObservationIgnored private var itemObs: NSKeyValueObservation?
    @ObservationIgnored private let meta = MetadataReader()
    @ObservationIgnored private var activated = false
    @ObservationIgnored private var nowTask: Task<Void, Never>?
    @ObservationIgnored private var nowStationID: String?
    // 3-minute cache: stations refuse now and then, so a song outlives a missed read
    @ObservationIgnored private var songMem: [String: (title: String, art: String, at: Date)] = [:]
    private static let nowAPI = "https://welle-now.carlosmarchinfo.workers.dev"
    private static let artBase = "https://cdn-images.dzcdn.net/images/cover"

    init() {
        av.automaticallyWaitsToMinimizeStalling = true
        statusObs = av.observe(\.timeControlStatus) { [weak self] _, _ in
            guard let self else { return }
            Task { @MainActor in self.syncState() }
        }
        meta.onTitle = { [weak self] t in self?.songTitle = t; self?.nowPlaying() }
        remote()
        NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] n in
            guard let self else { return }
            let raw = n.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            let ended = (n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt) == AVAudioSession.InterruptionType.ended.rawValue
            if ended && AVAudioSession.InterruptionOptions(rawValue: raw).contains(.shouldResume) {
                Task { @MainActor in self.av.play() }
            }
        }
    }

    /* sound by consent: the session only becomes active after the first play */
    func activate() {
        guard !activated else { return }
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
            activated = true
        } catch {}
    }

    var volume: Float {
        get { av.volume }
        set { av.volume = newValue }
    }

    func play(_ s: Station) {
        activate()
        station = s
        songTitle = nil
        songArtURL = nil
        guard let u = URL(string: s.url) else { state = .failed; return }
        let item = AVPlayerItem(url: u)
        meta.attach(to: item)
        itemObs = item.observe(\.status) { [weak self] it, _ in
            guard let self, it.status == .failed else { return }
            Task { @MainActor in self.state = .failed }
        }
        av.replaceCurrentItem(with: item)
        av.play()
        state = .loading
        nowPlaying()
        startNow(s)
    }

    func stop() {
        av.pause()
        av.replaceCurrentItem(with: nil)
        songTitle = nil
        songArtURL = nil
        state = .idle
        stopNow()
        nowPlaying()
    }

    // MARK: – NOW_API: poll for song title + Deezer cover

    private func startNow(_ s: Station) {
        stopNow()
        // station IDs are UUIDs; skip sample/non-UUID IDs
        guard s.id.count == 36, s.id.contains("-") else { return }
        nowStationID = s.id
        nowTask = Task { [weak self] in
            // brief delay so skipping along the scale asks nothing
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            await self?.pollNow(stationID: s.id)
        }
    }

    private func stopNow() {
        nowTask?.cancel(); nowTask = nil; nowStationID = nil
    }

    private func pollNow(stationID: String) async {
        var misses = 0, fails = 0
        while !Task.isCancelled, nowStationID == stationID {
            let delay: UInt64
            if state == .idle {
                delay = 5_000_000_000; try? await Task.sleep(nanoseconds: delay); continue
            }
            // check cache (3 min)
            let cached = songMem[stationID]
            let age = cached.map { Date().timeIntervalSince($0.at) } ?? 999
            if age < 180, let c = cached {
                await setSong(title: c.title, artHash: c.art, forID: stationID)
            }
            var r: [String: Any]? = nil
            if let url = URL(string: "\(Self.nowAPI)/v1/\(stationID)") {
                do {
                    let (data, resp) = try await URLSession.shared.data(for: URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 12))
                    if (resp as? HTTPURLResponse)?.statusCode == 200 {
                        r = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
                    }
                } catch {}
            }
            guard !Task.isCancelled, nowStationID == stationID else { return }
            if r == nil { fails += 1; if fails >= 3 { await setSong(title: "", artHash: "", forID: stationID); return }; delay = 60_000_000_000 }
            else if r?["miss"] as? Bool == true {
                misses += 1; if age > 180 { await setSong(title: "", artHash: "", forID: stationID) }
                delay = misses == 1 && songTitle == nil ? 10_000_000_000 : (misses > 3 ? 120_000_000_000 : 30_000_000_000)
            } else if r?["no"] as? Bool == true {
                delay = 180_000_000_000
            } else {
                fails = 0
                let raw = r?["t"] as? String ?? ""
                let artHash = (r?["a"] as? String ?? "").count == 32 ? (r?["a"] as? String ?? "") : (songMem[stationID]?.art ?? "")
                let title = tidySong(raw, stationName: station?.name ?? "")
                if !title.isEmpty { songMem[stationID] = (title: title, art: artHash, at: Date()) }
                await setSong(title: title, artHash: artHash, forID: stationID)
                misses = title.isEmpty ? misses + 1 : 0
                delay = misses > 3 ? 120_000_000_000 : 30_000_000_000
            }
            try? await Task.sleep(nanoseconds: delay)
        }
    }

    @MainActor private func setSong(title: String, artHash: String, forID: String) async {
        guard nowStationID == forID || (title.isEmpty && songTitle != nil) else { return }
        songTitle = title.isEmpty ? nil : title
        let hash = artHash.isEmpty ? nil : artHash
        songArtURL = hash.map { URL(string: "\(Self.artBase)/\($0)/500x500-000000-80-0-0.jpg") ?? nil } ?? nil
        nowPlaying()
    }

    // strips common junk (station name in title, missing separator, etc.) — mirrors web's tidySong
    private func tidySong(_ raw: String, stationName: String) -> String {
        let t = raw.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty, t != "-" else { return "" }
        let sep = " – "   // en-dash, as the web uses
        guard t.contains(sep) else { return "" }
        let parts = t.components(separatedBy: sep)
        guard parts.count >= 2 else { return "" }
        let a = parts[0].trimmingCharacters(in: .whitespaces)
        let b = parts[1].trimmingCharacters(in: .whitespaces)
        guard !a.isEmpty, !b.isEmpty else { return "" }
        // skip if either part looks like noise
        let noise = ["unknown", "untitled", "undefined", "null", "n/a", "advert", "ads", "commercial", "werbung", "jingle", "station id", "on air"]
        let aLow = a.lowercased(), bLow = b.lowercased()
        if noise.contains(where: { aLow.hasPrefix($0) || bLow.hasPrefix($0) }) { return "" }
        // skip if station name is in both parts
        let me = stationName.lowercased()
        if aLow.contains(me) && bLow.contains(me) { return "" }
        return t
    }

    /* shown before anything plays, so the lock screen is right from the start */
    func describe(_ s: Station?) { station = s; songTitle = nil; nowPlaying() }

    private func syncState() {
        guard state != .failed else { return }
        switch av.timeControlStatus {
        case .playing: state = .playing
        case .waitingToPlayAtSpecifiedRate: state = .loading
        default: state = av.currentItem == nil ? .idle : state
        }
        nowPlaying()
    }

    private func nowPlaying() {
        let c = MPNowPlayingInfoCenter.default()
        guard let s = station else { c.nowPlayingInfo = nil; return }
        let place = [s.state != s.country ? s.state : "", s.country].filter { !$0.isEmpty }.joined(separator: ", ")
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: songTitle ?? s.name,
            MPMediaItemPropertyArtist: songTitle == nil ? (place.isEmpty ? "Welle" : place) : s.name,
            MPMediaItemPropertyAlbumTitle: "Welle — world radio",
            MPNowPlayingInfoPropertyIsLiveStream: true,
            MPNowPlayingInfoPropertyPlaybackRate: state == .playing ? 1.0 : 0.0,
        ]
        if let img = UIImage(named: "Mark") {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: img.size) { _ in img }
        }
        c.nowPlayingInfo = info
        c.playbackState = state == .playing || state == .loading ? .playing : .paused
    }

    /* lock screen, control centre, headphones: next and previous move along the scale */
    private func remote() {
        let r = MPRemoteCommandCenter.shared()
        r.playCommand.addTarget { [weak self] _ in self?.onPlay?(); return .success }
        r.pauseCommand.addTarget { [weak self] _ in self?.onPause?(); return .success }
        r.stopCommand.addTarget { [weak self] _ in self?.onPause?(); return .success }
        r.togglePlayPauseCommand.addTarget { [weak self] _ in self?.onToggle?(); return .success }
        r.nextTrackCommand.addTarget { [weak self] _ in self?.onStep?(1); return .success }
        r.previousTrackCommand.addTarget { [weak self] _ in self?.onStep?(-1); return .success }
        for c in [r.seekForwardCommand, r.seekBackwardCommand, r.skipForwardCommand, r.skipBackwardCommand, r.changePlaybackPositionCommand] as [MPRemoteCommand] {
            c.isEnabled = false
        }
    }
}

/* icy StreamTitle and friends arrive as timed metadata */
final class MetadataReader: NSObject, AVPlayerItemMetadataOutputPushDelegate {
    var onTitle: ((String?) -> Void)?

    func attach(to item: AVPlayerItem) {
        let out = AVPlayerItemMetadataOutput(identifiers: nil)
        out.setDelegate(self, queue: .main)
        item.add(out)
    }

    func metadataOutput(_ output: AVPlayerItemMetadataOutput, didOutputTimedMetadataGroups groups: [AVTimedMetadataGroup], from track: AVPlayerItemTrack?) {
        guard let item = groups.first?.items.first(where: { $0.commonKey == .commonKeyTitle || ($0.identifier?.rawValue ?? "").contains("StreamTitle") }) ?? groups.first?.items.first
        else { return }
        Task { @MainActor in
            let raw = (try? await item.load(.stringValue)) ?? nil
            let t = raw?.trimmingCharacters(in: .whitespacesAndNewlines)
            // many stations send an empty title or " - " between songs
            let clean = (t?.isEmpty == false && t != "-") ? t : nil
            self.onTitle?(clean)
        }
    }
}
