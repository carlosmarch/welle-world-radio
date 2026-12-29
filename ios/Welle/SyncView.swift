import SwiftUI
import UIKit
import AVFoundation
import CoreImage.CIFilterBuiltins

/* settings → sync: off, what it does; on, your devices, with the code that adds another */
@MainActor struct SyncScreen: View {
    @Environment(Radio.self) private var radio
    var body: some View {
        let sync = radio.sync, devs = sync.devices
        if let me = sync.me {
            let mine = devs.first { $0.id == me.dev }?.k ?? Sync.kind, other = devs.first { $0.id != me.dev }?.k ?? (mine == "phone" ? "laptop" : "phone")
            let art = Transfer(from: mine, to: other) // this device sends to the one it last synced with
            if sync.pairing || devs.count < 2 {
                VStack(spacing: 12) {
                    art
                    PairCode(link: SyncBox.link(me.code))
                    Text("Scan with the camera on your other device to add it").font(.inter(13)).foregroundStyle(Tok.mute).multilineTextAlignment(.center)
                }.padding(20).frame(maxWidth: .infinity).background(Tok.sunk, in: RoundedRectangle(cornerRadius: 20)).padding(EdgeInsets(top: 8, leading: 4, bottom: 4, trailing: 4))
                Big(icon: "share", label: "Send pairing link") { sync.share() }
                Hint("To add another iPhone or iPad with this app, scan the code from its own Settings → Sync.")
            } else {
                art.padding(EdgeInsets(top: 22, leading: 20, bottom: 20, trailing: 20)).frame(maxWidth: .infinity).background(Tok.sunk, in: RoundedRectangle(cornerRadius: 20)).padding(EdgeInsets(top: 8, leading: 4, bottom: 4, trailing: 4))
            }
            Sec(devs.isEmpty ? "Devices" : "Devices · \(devs.count)").task { await sync.pickup.look() } // the list says what each one plays
            if devs.isEmpty { Hint(sync.failed ? "Can’t reach sync right now. It tries again on its own." : "Syncing…") }
            ForEach(devs) { d in
                let here = d.id == me.dev, seen = !here ? "seen " + Sync.ago(d.t) : sync.failed ? "can’t reach sync" : sync.at.map { "synced " + Sync.ago($0) } ?? "syncing…"
                let icon = d.k == "phone" ? "phone" : "laptop"
                if let o = sync.pickup.others.first(where: { $0.id == d.id }) {
                    let name = sync.pickup.name(o)
                    HStack(spacing: 0) {
                        IcoRow(icon: icon, title: d.n, sub: "Playing " + name)
                        Button { radio.tones.click(); sync.pickup.play(o) } label: { Text(Pickup.act).font(.inter(14, .medium)).foregroundStyle(Tok.ink).padding(.horizontal, 12).frame(height: 36) }
                            .buttonStyle(Sunk(radius: 18)).fixedSize().accessibilityLabel("Play \(name) here").padding(.trailing, 12)
                    }
                } else { IcoRow(icon: icon, title: d.n + (here ? " · this device" : ""), sub: [d.b, seen].filter { !$0.isEmpty }.joined(separator: " · ")) }
            }
            if devs.count > 1, !sync.pairing { IcoRow(icon: "plus", title: "Add a device", sub: "Show the pairing code again", end: "chevron") { radio.tones.click(); sync.pairing = true } }
            Joining(on: devs.count > 1)
            Hint("While one device plays, the others can see its station and carry on with Play here. Lost a device? Start over from ⋯ on one you still have, and the lost one stops syncing.")
        } else {
            VStack(spacing: 14) {
                Transfer(from: "laptop", to: "phone")
                VStack(spacing: 4) {
                    Text("Save on one, find it on all").font(.inter(18, .semibold)).tracking(-0.18).foregroundStyle(Tok.ink)
                    Text("My stations, songs heard, saved filters, names and hidden items follow you between your phone and computer. No account.").font(.inter(13)).foregroundStyle(Tok.mute).frame(maxWidth: 270).fixedSize(horizontal: false, vertical: true)
                }.multilineTextAlignment(.center)
            }.padding(EdgeInsets(top: 22, leading: 20, bottom: 20, trailing: 20)).frame(maxWidth: .infinity).background(Tok.sunk, in: RoundedRectangle(cornerRadius: 20)).padding(EdgeInsets(top: 8, leading: 4, bottom: 4, trailing: 4))
            Big(icon: "sync", label: "Turn on sync") { sync.turnOn() }
            Hint("Locked on this device before it leaves: the sync service keeps only scrambled data it can’t read. Light or dark and the view stay per device.")
            Joining()
        }
    }
    /* sync is on somewhere else: this phone joins it. the camera app would open the link in safari, so the app reads the code itself */
    @MainActor struct Joining: View {
        var on = false // already syncing with others: this phone would move over
        @Environment(Radio.self) private var radio
        var body: some View {
            Sec(on ? "Join another device" : "Already on another device")
            IcoRow(icon: "scan", title: "Scan its code", sub: "From Settings → Sync there", end: "chevron") { radio.push(.scan) }
            IcoRow(icon: "copy", title: "Paste its pairing link") { radio.sync.paste() }
            if on { Hint("This device moves to that one’s sync and brings its stations along. To keep the devices above together, add the new one with the code here instead.") }
        }
    }
    @MainActor struct Big: View {
        let icon: String, label: String, act: () -> Void
        var body: some View {
            Button(action: act) { HStack(spacing: 8) { Icon(name: icon, size: 20, line: 2); Text(label).font(.inter(16, .semibold)) }.frame(maxWidth: .infinity, minHeight: 48) }
                .buttonStyle(Go(radius: 24)).padding(EdgeInsets(top: 12, leading: 4, bottom: 4, trailing: 4))
        }
    }
}

/* the pairing link as a qr code. always dark on white, in both themes: not every camera reads an inverted code */
@MainActor struct PairCode: View {
    let link: String
    @State private var img: UIImage?
    var body: some View {
        ZStack { if let img { Image(uiImage: img).interpolation(.none).resizable().padding(20) } }
            .frame(width: 240, height: 240).background(.white, in: RoundedRectangle(cornerRadius: 12))
            .accessibilityElement().accessibilityLabel("QR code with your pairing link").accessibilityAddTraits(.isImage)
            .task(id: link) { img = PairCode.draw(link) }
    }
    private static func draw(_ t: String) -> UIImage? {
        let f = CIFilter.qrCodeGenerator()
        f.message = Data(t.utf8); f.correctionLevel = "M"
        guard let o = f.outputImage, let c = CIContext().createCGImage(o, from: o.extent) else { return nil }
        return UIImage(cgImage: c)
    }
}

/* one device sends a wave across the grille to the other, whose scale lights up as it lands, and then it comes back */
@MainActor struct Transfer: View {
    let from: String, to: String
    @Environment(\.accessibilityReduceMotion) private var still
    private static let turn = 4.8
    private static let ease = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.2, y: 0.8), endControlPoint: UnitPoint(x: 0.2, y: 1))
    private func wide(_ k: String) -> CGFloat { k == "phone" ? 34 : 82 }
    /* a value between keyframes (when, what) */
    private static func at(_ p: Double, _ keys: [(Double, Double)], _ e: (Double) -> Double) -> Double {
        guard let i = keys.lastIndex(where: { $0.0 <= p }), i + 1 < keys.count else { return keys.last!.1 }
        let a = keys[i], b = keys[i + 1]
        return a.1 + (b.1 - a.1) * e((p - a.0) / (b.0 - a.0))
    }
    private var x: CGFloat { 6 + wide(from) + 10 } // where the dots start
    private var w: CGFloat { x + 80 + wide(to) + 6 }
    var body: some View {
        TimelineView(.animation(paused: still)) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: Self.turn)
            Canvas { c, s in draw(&c, s, t) }
        }
        .aspectRatio(w / 80, contentMode: .fit).frame(maxWidth: w * 1.08).accessibilityHidden(true)
    }
    private func draw(_ c: inout GraphicsContext, _ s: CGSize, _ t: Double) {
        let p = t / Self.turn, soft = { (e: Double) in e * e * (3 - 2 * e) }, out = { (e: Double) in Self.ease.value(at: e) }
        c.scaleBy(x: s.width / w, y: s.width / w)
        device(c, from, 6, still ? 1 : Self.at(p, [(0, 1), (0.08, 1), (0.18, 0.25), (0.69, 0.25), (0.74, 1), (1, 1)], soft))
        device(c, to, x + 80, still ? 1 : Self.at(p, [(0, 0.25), (0.19, 0.25), (0.24, 1), (0.58, 1), (0.68, 0.25), (1, 0.25)], soft))
        for i in 0..<11 {
            let m = CGPoint(x: x + CGFloat(i) * 7, y: 42)
            dot(c, m, 1.8, Tok.land)
            if still { continue }
            for late in [Double(i) * 0.08, 2.4 + Double(10 - i) * 0.08] {
                let q = (t - late + Self.turn).truncatingRemainder(dividingBy: Self.turn) / Self.turn
                let a = Self.at(q, [(0, 0), (0.05, 1), (0.14, 0), (1, 0)], out), z = Self.at(q, [(0, 1), (0.05, 1.9), (0.14, 1), (1, 1)], out)
                if a > 0 { dot(c, m, 1.8 * z, Tok.or.opacity(a)) }
            }
        }
    }
    private func dot(_ c: GraphicsContext, _ m: CGPoint, _ r: CGFloat, _ col: Color) { c.fill(Path(ellipseIn: CGRect(x: m.x - r, y: m.y - r, width: 2 * r, height: 2 * r)), with: .color(col)) }
    private func device(_ c: GraphicsContext, _ k: String, _ x: CGFloat, _ lit: Double) {
        var p = Path()
        if k == "phone" { p.addRoundedRect(in: CGRect(x: x, y: 10, width: 34, height: 60), cornerSize: CGSize(width: 7, height: 7)); p.move(to: CGPoint(x: x + 13, y: 63)); p.addLine(to: CGPoint(x: x + 21, y: 63)) }
        else { p.addRoundedRect(in: CGRect(x: x + 10, y: 18, width: 62, height: 40), cornerSize: CGSize(width: 4, height: 4)); p.move(to: CGPoint(x: x, y: 64)); p.addLine(to: CGPoint(x: x + 82, y: 64)) }
        c.stroke(p, with: .color(Tok.ink), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
        let from = x + (k == "phone" ? 5 : 29)
        for (i, h) in [CGFloat(4), 6, 9, 7, 3].enumerated() {
            var b = Path()
            b.move(to: CGPoint(x: from + CGFloat(i) * 6, y: 46 - h)); b.addLine(to: CGPoint(x: from + CGFloat(i) * 6, y: 46))
            c.stroke(b, with: .color((i == 2 ? Tok.or : Tok.mute).opacity(lit)), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
        }
    }
}

/* ---------- reading the code on another device ---------- */
@MainActor struct ScanScreen: View {
    @Environment(Radio.self) private var radio
    @Environment(\.openURL) private var open
    private enum Eye { case waiting, on, denied, none }
    @State private var eye = Eye.waiting
    @State private var done = false
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20).fill(Tok.sunk)
            if eye == .on { CodeScanner { found($0) }.clipShape(RoundedRectangle(cornerRadius: 20)).accessibilityElement().accessibilityLabel("Camera, looking for a pairing code") }
        }
        .frame(maxWidth: 420).aspectRatio(1, contentMode: .fit).frame(maxWidth: .infinity).padding(EdgeInsets(top: 8, leading: 4, bottom: 4, trailing: 4))
        .task {
            if AVCaptureDevice.default(for: .video) == nil { eye = .none } else { eye = await AVCaptureDevice.requestAccess(for: .video) ? .on : .denied }
        }
        switch eye {
        case .waiting, .on: Hint("Point it at the code on your other device: Settings → Sync, and Add a device if the code isn’t showing.")
        case .denied: Hint("Welle can’t use the camera. Allow it in iOS Settings, or paste the pairing link instead.")
        case .none: Hint("There’s no camera here. Paste the pairing link instead.")
        }
        if eye == .denied { IcoRow(icon: "cog", title: "Open iOS Settings", end: "out") { if let u = URL(string: UIApplication.openSettingsURLString) { open(u) } } }
        IcoRow(icon: "copy", title: "Paste its pairing link") { radio.sync.paste() }
    }
    private func found(_ t: String) {
        guard !done, let c = SyncBox.code(in: t) else { return }
        done = true
        radio.thud.impactOccurred(); radio.pop()
        Task { await radio.sync.join(c) }
    }
}
struct CodeScanner: UIViewRepresentable {
    let found: @MainActor (String) -> Void
    func makeUIView(context: Context) -> Lens { let v = Lens(); v.found = found; v.start(); return v }
    func updateUIView(_ v: Lens, context: Context) { v.found = found }
    static func dismantleUIView(_ v: Lens, coordinator: ()) { v.stop() }

    final class Lens: UIView, AVCaptureMetadataOutputObjectsDelegate {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var found: (@MainActor (String) -> Void)?
        private let session = AVCaptureSession(), queue = DispatchQueue(label: "radio.welle.scan") // starting a camera blocks, so never on the main thread
        func start() {
            let l = layer as! AVCaptureVideoPreviewLayer, s = session
            l.session = s; l.videoGravity = .resizeAspectFill
            s.automaticallyConfiguresApplicationAudioSession = false // the radio keeps playing
            queue.async { [weak self] in
                guard let cam = AVCaptureDevice.default(for: .video), let i = try? AVCaptureDeviceInput(device: cam), s.canAddInput(i) else { return }
                let o = AVCaptureMetadataOutput()
                s.beginConfiguration()
                s.addInput(i)
                if s.canAddOutput(o) {
                    s.addOutput(o)
                    o.setMetadataObjectsDelegate(self, queue: .main)
                    if o.availableMetadataObjectTypes.contains(.qr) { o.metadataObjectTypes = [.qr] }
                }
                s.commitConfiguration()
                s.startRunning()
            }
        }
        func stop() { let s = session; queue.async { s.stopRunning() } }
        /* on an ipad the picture turns with the screen */
        override func layoutSubviews() {
            super.layoutSubviews()
            let a: CGFloat = switch window?.windowScene?.interfaceOrientation { case .landscapeRight: 0; case .landscapeLeft: 180; case .portraitUpsideDown: 270; default: 90 }
            if let c = (layer as! AVCaptureVideoPreviewLayer).connection, c.isVideoRotationAngleSupported(a) { c.videoRotationAngle = a }
        }
        nonisolated func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput objects: [AVMetadataObject], from connection: AVCaptureConnection) {
            guard let t = objects.lazy.compactMap({ ($0 as? AVMetadataMachineReadableCodeObject)?.stringValue }).first else { return }
            MainActor.assumeIsolated { found?(t) }
        }
    }
}
