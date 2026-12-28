import AVFoundation
import os

/* every sound welle makes itself: the calm chord between stations and the small mechanical interface sounds.
   one source node renders all of it; the main thread only changes targets under a tiny lock */
final class Tones {
    private enum Wave { case sine, square, triangle }
    private struct Blip { var f: Double; var bend: Double; var dur: Double; var g: Float; var wait: Double; var wave: Wave; var t = 0.0; var ph = 0.0 }
    private struct Voice { var f: Double; var a: Float; var rate: Double; var ph = 0.0; var lph = 0.0 }
    private struct State {
        var pad: Float = 0, gain: Float = 0, bright: Float = 0, brightNow: Float = 0
        var voices: [Voice] = []
        var blips: [Blip] = []
    }

    private let st: OSAllocatedUnfairLock<State>
    private let engine = AVAudioEngine()
    private var started = false

    init() {
        // glass chord (d major 9, spread wide); every voice is a detuned pair that swells on its own slow cycle
        var v: [Voice] = []
        for (k, f) in [146.83, 220, 277.18, 329.63, 440, 659.25].enumerated() {
            for det in [-5.0, 5.0] {
                let a = Float((k < 2 ? 0.15 : 0.1) / (1 + Double(k) * 0.15)) * (k < 2 ? 1 : 0.45)
                v.append(Voice(f: f * pow(2, (det + .random(in: -1.5...1.5)) / 1200), a: a, rate: 0.06 + Double(k) * 0.029 + .random(in: 0...0.02)))
            }
        }
        st = OSAllocatedUnfairLock(uncheckedState: State(voices: v))
        _ = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
            guard let self, self.started else { return }
            try? self.engine.start()
        }
    }

    func start() {
        guard !started else { return }
        let sr = engine.outputNode.outputFormat(forBus: 0).sampleRate
        let rate = sr > 0 ? sr : 48000
        guard let fmt = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1) else { return }
        let st = self.st
        let node = AVAudioSourceNode(format: fmt) { _, _, frames, abl -> OSStatus in
            let bufs = UnsafeMutableAudioBufferListPointer(abl)
            guard let out = bufs[0].mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            let dt = 1.0 / rate, tau = 2 * Double.pi
            st.withLockUnchecked { s in
                for i in 0..<Int(frames) {
                    s.gain += (s.pad - s.gain) * 0.0008
                    s.brightNow += (s.bright - s.brightNow) * 0.0008
                    var v: Float = 0
                    if s.gain > 0.0003 || s.pad > 0 {
                        var p: Float = 0
                        for j in s.voices.indices {
                            s.voices[j].ph += s.voices[j].f * dt; if s.voices[j].ph >= 1 { s.voices[j].ph -= 1 }
                            s.voices[j].lph += s.voices[j].rate * dt; if s.voices[j].lph >= 1 { s.voices[j].lph -= 1 }
                            let swell = 1 + 0.6 * sin(tau * s.voices[j].lph), ph = tau * s.voices[j].ph
                            p += s.voices[j].a * Float(swell * (sin(ph) + Double(s.brightNow) * 0.35 * sin(2 * ph)))
                        }
                        v = p * s.gain * 0.12
                    }
                    var k = 0
                    while k < s.blips.count {
                        if s.blips[k].wait > 0 { s.blips[k].wait -= dt; k += 1; continue }
                        let b = s.blips[k]
                        s.blips[k].ph += b.f * pow(b.bend, b.t / b.dur) * dt
                        if s.blips[k].ph >= 1 { s.blips[k].ph -= 1 }
                        let x = s.blips[k].ph
                        let w: Double
                        switch b.wave {
                        case .sine: w = sin(tau * x)
                        case .square: w = x < 0.5 ? 1 : -1
                        case .triangle: w = 4 * abs(x - 0.5) - 1
                        }
                        let env = b.t < 0.003 ? b.t / 0.003 : exp(-9.2 * (b.t - 0.003) / b.dur)
                        v += b.g * Float(env * w)
                        s.blips[k].t += dt
                        if s.blips[k].t >= b.dur { s.blips.remove(at: k) } else { k += 1 }
                    }
                    out[i] = v
                }
            }
            return noErr
        }
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: fmt)
        engine.mainMixerNode.outputVolume = 0.8
        engine.prepare()
        do { try engine.start(); started = true } catch {}
    }

    /* between stations: level 0…1, brighter the further the needle sits from a bar */
    func pad(_ level: Float, bright: Float = 0) { st.withLockUnchecked { $0.pad = level; $0.bright = bright } }

    private func blip(_ f: Double, _ dur: Double, g: Float, wave: Wave = .sine, at: Double = 0, bend: Double = 1) {
        guard started else { return }
        st.withLockUnchecked { if $0.blips.count < 16 { $0.blips.append(Blip(f: f, bend: bend, dur: dur, g: g, wait: at, wave: wave)) } }
    }

    func tick(_ t: Double = 0.5) { blip(1700 + t * 900, 0.018, g: 0.018, wave: .square) }   // detent passing a station
    func grab() { blip(180, 0.07, g: 0.09, bend: 0.6) }                                   // thumb lands on the scale
    func drop() { blip(140, 0.08, g: 0.08, bend: 0.7); blip(2600, 0.012, g: 0.012, wave: .square, at: 0.01) }
    func save() { blip(880, 0.09, g: 0.07, wave: .triangle); blip(1320, 0.14, g: 0.06, wave: .triangle, at: 0.07) }
    func unsave() { blip(1320, 0.08, g: 0.05, wave: .triangle); blip(880, 0.12, g: 0.05, wave: .triangle, at: 0.06) }
    func click() { blip(2400, 0.014, g: 0.02, wave: .square) }
}
