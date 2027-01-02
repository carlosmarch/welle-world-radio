import AVFoundation
import MediaPlayer
import SwiftUI
import UIKit

/* the stream: avplayer, the audio session, the lock screen and headphone controls, and the titles a stream carries */
@MainActor @Observable final class Player {
    enum Status { case idle, loading, playing, failed, lost } // failed: never sounded. lost: it did, then stopped
    private(set) var state: Status = .idle

    @ObservationIgnored var onPlay: (() -> Void)?
    @ObservationIgnored var onPause: (() -> Void)?
    @ObservationIgnored var onToggle: (() -> Void)?
    @ObservationIgnored var onStep: ((Int) -> Void)?
    @ObservationIgnored var onState: ((Status) -> Void)?
    @ObservationIgnored var onTitle: ((String) -> Void)?
    @ObservationIgnored var onBack: (() -> Void)? // a call or another app has finished with the sound

    @ObservationIgnored private let av = AVPlayer()
    @ObservationIgnored private var statusObs: NSKeyValueObservation?
    @ObservationIgnored private var itemObs: NSKeyValueObservation?
    @ObservationIgnored private let meta = TitleReader()
    @ObservationIgnored private var active = false
    @ObservationIgnored private var sounded = false
    @ObservationIgnored private var info: [String: Any]?

    init() {
        statusObs = av.observe(\.timeControlStatus) { [weak self] _, _ in Task { @MainActor [weak self] in self?.sync() } }
        meta.onTitle = { [weak self] t in self?.onTitle?(t) }
        remote()
        let c = NotificationCenter.default
        _ = c.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] n in
            let raw = n.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            let ended = (n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt) == AVAudioSession.InterruptionType.ended.rawValue
            if ended && AVAudioSession.InterruptionOptions(rawValue: raw).contains(.shouldResume) { Task { @MainActor [weak self] in self?.onBack?() } }
        }
        _ = c.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] n in // headphones pulled out: pause, don't blare
            guard (n.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt) == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue else { return }
            Task { @MainActor [weak self] in self?.onPause?() }
        }
        _ = c.addObserver(forName: .AVPlayerItemFailedToPlayToEndTime, object: nil, queue: .main) { [weak self] _ in Task { @MainActor [weak self] in self?.fail() } }
        _ = c.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: nil, queue: .main) { [weak self] _ in Task { @MainActor [weak self] in self?.fail() } }
    }

    /* sound by consent: the session only becomes active after the first play */
    func activate() {
        guard !active else { return }
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
            active = true
        } catch {}
    }
    var silent: Bool { av.timeControlStatus == .paused }
    func volume(_ v: Float) { av.volume = v }

    func play(_ url: String) {
        activate()
        sounded = false
        guard let u = URL(string: url) else { set(.failed); return }
        let item = AVPlayerItem(url: u)
        meta.attach(to: item)
        itemObs = item.observe(\.status) { [weak self] it, _ in
            if it.status == .failed { Task { @MainActor [weak self] in self?.fail(it) } }
        }
        av.replaceCurrentItem(with: item)
        av.play()
        set(.loading)
    }
    /* a live stream has nothing to resume: playing again loads it afresh */
    func hush() {
        itemObs = nil
        av.pause()
        av.replaceCurrentItem(with: nil)
        set(.idle)
    }

    private func set(_ s: Status) { guard s != state else { return }; state = s; push(); onState?(s) }
    private func fail(_ it: AVPlayerItem? = nil) {
        guard av.currentItem != nil, it == nil || it === av.currentItem else { return }
        set(sounded ? .lost : .failed)
    }
    private func sync() {
        guard state != .failed, state != .lost, av.currentItem != nil else { return }
        switch av.timeControlStatus {
        case .playing: sounded = true; set(.playing)
        case .waitingToPlayAtSpecifiedRate: set(.loading)
        default: push()
        }
    }

    /* ---------- lock screen, control centre, headphones ---------- */
    func describe(title: String?, artist: String = "", album: String = "", art: UIImage? = nil) {
        guard let title else { info = nil; push(); return }
        var i: [String: Any] = [MPMediaItemPropertyTitle: title, MPMediaItemPropertyArtist: artist, MPMediaItemPropertyAlbumTitle: album, MPNowPlayingInfoPropertyIsLiveStream: true]
        if let img = art ?? UIImage(named: "Mark") { i[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: img.size) { _ in img } }
        info = i
        push()
    }
    private func push() {
        let c = MPNowPlayingInfoCenter.default(), live = state == .playing || state == .loading
        guard var i = info else { c.nowPlayingInfo = nil; return }
        i[MPNowPlayingInfoPropertyPlaybackRate] = live ? 1.0 : 0.0
        c.nowPlayingInfo = i
        c.playbackState = live ? .playing : .paused
    }
    /* next and previous move along the scale */
    private func remote() {
        let r = MPRemoteCommandCenter.shared()
        func on(_ c: MPRemoteCommand, _ f: @escaping @MainActor (Player) -> Void) {
            c.addTarget { [weak self] _ in Task { @MainActor in if let self { f(self) } }; return .success }
        }
        on(r.playCommand) { $0.onPlay?() }
        on(r.pauseCommand) { $0.onPause?() }
        on(r.stopCommand) { $0.onPause?() }
        on(r.togglePlayPauseCommand) { $0.onToggle?() }
        on(r.nextTrackCommand) { $0.onStep?(1) }
        on(r.previousTrackCommand) { $0.onStep?(-1) }
        for c in [r.seekForwardCommand, r.seekBackwardCommand, r.skipForwardCommand, r.skipBackwardCommand, r.changePlaybackPositionCommand] as [MPRemoteCommand] { c.isEnabled = false }
    }
}

/* a station's cover as a picture, since the lock screen can't draw one. its dot is orange: it's the one playing */
enum LockCover {
    static func image(_ a: CoverArt, dark: Bool, side: CGFloat = 1024) -> UIImage {
        let f = UIGraphicsImageRendererFormat(), look = UITraitCollection(userInterfaceStyle: dark ? .dark : .light)
        f.scale = 1; f.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: f).image { x in
            let c = x.cgContext
            func dots(_ l: [CoverArt.Dot], _ col: Color) {
                c.setFillColor(UIColor(col).resolvedColor(with: look).cgColor)
                for d in l { let r = CGFloat(d.r) * side; c.fillEllipse(in: CGRect(x: CGFloat(d.x) * side - r, y: CGFloat(d.y) * side - r, width: 2 * r, height: 2 * r)) }
            }
            c.setFillColor(UIColor(Tok.sunk).resolvedColor(with: look).cgColor)
            c.fill(CGRect(x: 0, y: 0, width: side, height: side))
            for q in a.squares { // a station's shape is a circle
                let r = CGFloat(q.r) * side, face = CGRect(x: CGFloat(q.cx) * side - r, y: CGFloat(q.cy) * side - r, width: 2 * r, height: 2 * r)
                c.setFillColor(UIColor(Tok.bg).resolvedColor(with: look).cgColor)
                c.fillEllipse(in: face)
                c.addEllipse(in: face); c.clip()
                dots(q.quiet, Tok.land); dots(q.on, Tok.or)
            }
        }
    }
}

/* icy StreamTitle and friends arrive as timed metadata: the phone can read what the web app has to ask a worker for */
final class TitleReader: NSObject, AVPlayerItemMetadataOutputPushDelegate {
    private struct Carried: @unchecked Sendable { let item: AVMetadataItem } // into the task: it's only read there
    var onTitle: (@MainActor (String) -> Void)?
    func attach(to item: AVPlayerItem) {
        let out = AVPlayerItemMetadataOutput(identifiers: nil)
        out.setDelegate(self, queue: .main)
        item.add(out)
    }
    func metadataOutput(_ output: AVPlayerItemMetadataOutput, didOutputTimedMetadataGroups groups: [AVTimedMetadataGroup], from track: AVPlayerItemTrack?) {
        let all = groups.flatMap(\.items)
        guard let item = all.first(where: { ($0.identifier?.rawValue ?? "").contains("StreamTitle") }) ?? all.first(where: { $0.commonKey == .commonKeyTitle }) else { return }
        let tell = onTitle, c = Carried(item: item)
        Task { @MainActor in
            let raw = (try? await c.item.load(.stringValue)) ?? nil
            tell?(raw ?? "")
        }
    }
}
