import AVFoundation
import MediaPlayer
import UIKit

/* the stream: avplayer, the audio session, lock screen and headphone controls, and the song title many stations send */
@MainActor @Observable final class Player {
    enum Status { case idle, loading, playing, failed }
    private(set) var state: Status = .idle
    private(set) var songTitle: String?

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
    }

    func stop() {
        av.pause()
        av.replaceCurrentItem(with: nil)
        songTitle = nil
        state = .idle
        nowPlaying()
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
