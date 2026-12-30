# Welle for iOS

A native SwiftUI version of Welle: the same map, the same tuning scale, the same one orange needle. It follows the web app as of **2.1.5**. It was written without a Mac: the code is type-checked and its logic compared with the web app's, but it hasn't been built in Xcode or run on a phone yet, so expect a round of small fixes the first time.

## Open and run

You need a Mac with **Xcode 16 or later**. A free Apple ID is enough to run it in the Simulator and on your own iPhone.

1. Open `ios/Welle.xcodeproj` in Xcode.
2. Select the **Welle** target → **Signing & Capabilities**:
   - **Team:** choose your Apple ID (Xcode → Settings → Accounts to add one).
   - **Bundle Identifier:** change `radio.welle.app` to something only you use, such as `com.yourname.welle`. A free account can't sign an identifier someone else already registered.
3. Pick an iPhone simulator, or your iPhone connected with a cable, and press **Run** (⌘R).
4. On a real iPhone, the first time: Settings → General → VPN & Device Management → trust your developer certificate. On iOS 16 and later, also turn on Settings → Privacy & Security → Developer Mode.

With a free account, an app installed on your phone stops opening after 7 days. Run it from Xcode again to reinstall it.

## What's in it

- **The map**, which curves into a globe as you zoom out and wraps west to east. Drag to tune the station nearest the centre, tap a dot, pinch to zoom. Play sends a wave out through the grille, and pause draws one back in.
- **The scale:** one bar per station, west to east. Drag, flick or tap. The needle, the ticks, the haptic detents and the chord between stations are the web app's.
- **The deck** under the handle: Lock or Random, previous, play, next and the list of stations on the scale, with the song's cover above.
- **Browse:** search (the whole Radio Browser catalogue too), My stations, Songs, the station lists, and tags as covers you can mix. It learns what you like, on this device only.
- **Keep devices in sync** (Settings → Sync): My stations, songs heard, saved filters, names and hidden items stay the same on this phone, your other devices with the app and the web app, encrypted and with no account. Turn it on here and add another device with the code it shows, or join one that already has it: **Scan its code** or **Paste its pairing link**.
- **Pick up on another device:** while another synced device plays, a toast offers its station with **Play here**, and Settings → Sync shows what each one plays. The other device pauses once this one sounds. The app says what it plays with the screen locked too.
- **Settings:** appearance, hidden stations and tags, sync, share, What's new with every release, the tour, and About.
- **First run:** the scale searching for a signal, onboarding, then the tour. Later visits start from the globe and land where you left off.
- **Songs heard**, with links to find them on Spotify or Deezer.
- Playback in the background, with the station and the song on the lock screen and in Control Center, under the song's cover or, without one, a map of where the station is. Next and previous move along the scale.
- Plain `http` streams play too (the web app on HTTPS can only use `https` ones), so more stations work.
- Light, dark or as the system. Reduce Motion and VoiceOver are supported; with VoiceOver, swipe up or down on the scale to change station.

## Different from the web app

- **Not yet:** the one-time copy, opening shared links in the app (it can share them), sample stations when there's no network (it shows a message with *Try again* instead), analytics, and keyboard shortcuts.
- **Song titles** come from the stream itself, **covers** from the song service. It only answers the origins in `ALLOW_ORIGIN` (`now/wrangler.toml`), and the app calls itself `app://radio.welle.app` there, whatever its bundle identifier.
- **Joining a sync group** happens inside the app, with its own scanner or a pasted link, both always in Settings → Sync. One that already syncs moves to the group it scans and leaves the old one. The phone's Camera app opens the pairing link in Safari, which pairs the web app there instead; opening links in the app needs a paid developer account. The device list calls the app *Welle app*.
- **Synced stations that only play over `http`** play here but not in the web app, which lists them in My stations all the same.
- **What's new** loads its pictures and clips from the website.
- **Counting plays** (`plays/`) isn’t in the app yet; the worker already lets it in.
- **Everyday country names** (web 2.8.1): the app uses them on tags and covers, but station lines still show Radio Browser's formal ones, and its list (`Words.lands`) is shorter.
- **Rarely heard** and **Because you heard** (web 2.8.0) aren’t in the app yet, and it doesn’t keep a song’s genre.
- **The Trending band** (web 2.7.0) isn’t in the app yet: there Trending is still a shelf like the others.
- **The player beside the map** (web 2.2.0) is for wide browser windows; the app keeps the bottom panel. Browse filling the width there (web 2.2.3) is too: the app’s search box stops at 640 points, which only shows on an iPad.
- **Show all** in Browse stays at the right edge, as on the web on phones; right after the title is for wide windows only (web 2.2.5). The play button that covers show under a mouse there (web 2.2.4) isn't in the app.
- **Orange in Browse** (web 2.5.1): the chip you're on, the picked tags and the dot on station covers are orange on the web, still grey and graphite in the app.
- **Tapping the chip you're on** in Browse goes back to All on the web (2.7.1); in the app it does nothing yet.
- **The announcement card** (web 2.5.2), a card between two shelves of covers, is only on the web so far, with the button that shows it again from its release (web 2.6.0); the app still opens What's new by itself.
- **Room in Settings** (web 2.6.0): on the web the player is the slim bar while Settings is open on a phone, and What's new has no *Open Browse* button under it. The app still keeps the whole player and the button.
- The design system opens in Safari.
- **Pick up on another device:** the offer stays 10 seconds; the web app's waits until someone moves or taps. A station that only plays over `http` can be picked up in the app but isn't offered in the web app.
- **The lock screen** shows the station's own cover when there's no song cover, and only the country when the region is long. The web app shows the Welle icon and the full place there.
- Stations whose coordinates can't be real, such as a latitude of 100.5, count as having none.
- **Not type-checked yet:** syncing songs (web 2.3.0) and picking up on another device (web 2.4.0) were added without a Swift compiler at hand.

## Files

`Welle.xcodeproj` lists every file by name, so add new ones to the target in Xcode. `Info.plist` holds background audio, plain-`http` media streams, the bundled font and why the app asks for your location (*Near you*) and the camera (reading a pairing code).

In `Welle/`:

| File | Purpose |
| --- | --- |
| `WelleApp.swift` | App entry, layout, header |
| `Radio.swift`, `Motion.swift`, `Mine.swift` | The core: what's loaded and playing; the camera, the scale's physics, what's tuned and the deck; and what's yours (saved, hidden, renamed, shared, songs, the tour) |
| `Station.swift`, `Tags.swift`, `Words.swift`, `Song.swift` | The station model and the Radio Browser client, the kinds of tag, the word lists, song titles. They mirror the web app's functions |
| `Player.swift`, `Tones.swift` | `AVPlayer`, the audio session and the lock screen; the chord and the interface sounds |
| `WorldMap.swift`, `LandMask.swift` | The map, and the coastline turned into its grille |
| `Readout.swift`, `TuningScale.swift`, `Deck.swift` | The bottom panel |
| `Browse.swift`, `BrowseView.swift` | Browse: what it shows, and how |
| `Covers.swift`, `Glyphs.swift` | The tag covers |
| `Settings.swift`, `Menu.swift`, `News.swift`, `Releases.swift` | Settings, menus and toasts, What's new and the list of releases |
| `Sync.swift`, `SyncDoc.swift`, `SyncView.swift` | Live sync: when it runs and what it does to your lists; the merge, the encryption and the service, which must match the web app's `live sync` section to the letter; and its screens |
| `Onboarding.swift`, `Tour.swift` | The first run |
| `Parts.swift`, `Icons.swift`, `SVGPath.swift`, `Theme.swift` | Shared pieces, icons, and the tokens from `AGENTS.md` |
| `Store.swift` | Saved state (`UserDefaults`, keys prefixed `welle.`) and the station cache |
| `Resources` | Inter Tight (SIL Open Font License, see `OFL.txt`) and the Natural Earth coastline |

`Releases.swift` is a copy of `RELEASES` in `index.html`: when a release is added there, add it here.

The web app's `AGENTS.md` is the spec for both apps: brand, copy rules, interaction model and design tokens apply here too.
