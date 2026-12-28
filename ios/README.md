# Welle for iOS

A native SwiftUI version of Welle: the same map, the same tuning scale, the same one orange needle. It's an early first pass, written without a Mac, so expect a round of small fixes the first time it builds.

## Open and run

You need a Mac with **Xcode 16 or later**. A free Apple ID is enough to run it in the Simulator and on your own iPhone.

1. Open `ios/Welle.xcodeproj` in Xcode.
2. Select the **Welle** target → **Signing & Capabilities**:
   - **Team:** choose your Apple ID (Xcode → Settings → Accounts to add one).
   - **Bundle Identifier:** change `radio.welle.app` to something only you use, such as `com.yourname.welle`. A free account can't sign an identifier someone else already registered.
3. Pick an iPhone simulator, or your iPhone connected with a cable, and press **Run** (⌘R).
4. On a real iPhone, the first time: Settings → General → VPN & Device Management → trust your developer certificate. On iOS 16 and later, also turn on Settings → Privacy & Security → Developer Mode.

With a free account, an app installed on your phone stops opening after 7 days. Run it from Xcode again to reinstall it.

## What's in this first version

- About 8,000 live stations from Radio Browser, cached so the scale is ready at once, even offline.
- The map: land as grille dots (Natural Earth coastline, bundled), station dots, saved stations ringed in orange, the tuned station in orange. Drag to tune the station nearest the centre, pinch to zoom.
- The scale: one bar per station in view, west to east. Drag, flick with momentum, or tap a bar. Bars spread apart while held, the name rides on the needle, and each station that passes the needle gives a haptic detent and a quiet tick.
- The soft chord between stations instead of static, and the interface sounds, ported from the web app.
- Playback in the background, with the station (and the song title, when a station sends one) on the lock screen and in Control Center. Next and previous on headphones or the lock screen move along the scale.
- Plain `http` streams play too (the web app on HTTPS can only use `https` ones), so more stations work.
- Save to My stations with ⊕ or a long press on the name.
- Light and dark follow the system. Reduce Motion and VoiceOver are supported; with VoiceOver, swipe up or down on the scale to change station.

## Not yet

The deck (previous · play · next, Random, Lock), the sheet (search, filters, My stations list, Settings), the tag view, rename and hide, the tour, sample stations with generated sound, and analytics.

## Behind the web app

- Tag covers: since 3.0.0 the web app draws each tag as a close-up of a knot of tubes, orange when tuned. Not here yet.

## Files

| File | Purpose |
| --- | --- |
| `Welle.xcodeproj` | The Xcode project. It uses a synchronised folder, so any file added to `Welle/` is part of the app with no project edits. |
| `Info.plist` | Background audio, plain-`http` media streams, the bundled font |
| `Welle/WelleApp.swift` | App entry, layout and the wordmark |
| `Welle/Radio.swift` | The core: stations, map camera, scale physics and what plays |
| `Welle/Player.swift` | `AVPlayer`, the audio session, lock screen and headphone controls, song titles |
| `Welle/Tones.swift` | The chord between stations and the interface sounds (`AVAudioEngine`) |
| `Welle/WorldMap.swift`, `TuningScale.swift`, `Readout.swift` | The three parts of the screen |
| `Welle/Station.swift` | The station model and the Radio Browser client |
| `Welle/LandMask.swift` | Turns the coastline into the grille |
| `Welle/Store.swift` | Saved state (`UserDefaults`, keys prefixed `welle.`) and the station cache |
| `Welle/Theme.swift` | Colour tokens, type and easing from `AGENTS.md` |
| `Welle/Resources` | Inter Tight (SIL Open Font License, see `OFL.txt`) and the Natural Earth coastline |

The web app's `AGENTS.md` is the spec for both apps: brand, copy rules, interaction model and design tokens apply here too.
