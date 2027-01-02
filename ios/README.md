# Welle for iOS

A native SwiftUI version of Welle: the same map, the same tuning scale, the same one orange needle. It follows the web app as of **2.17.0**, but for what's listed under [Different from the web app](#different-from-the-web-app). It was written without a Mac: what decides things (tags, covers, suggestions, stations) is compiled and compared with the web app's, and the screens are checked against hand-written stand-ins for Apple's frameworks, which catch typos and wrong types but not everything Xcode does. It builds with Xcode 15.2 and runs on a phone, but changes are still made without either, so expect a small fix now and then.

## Open and run

You need a Mac with **Xcode 15.2 or later**. A free Apple ID is enough to run it in the Simulator and on your own iPhone.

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
- **Browse:** search (the whole Radio Browser catalogue too), My stations, Songs, the station lists, and tags as covers you can mix. Swipe the page left or right for the next chip or the one before. It learns what you like, on this device only, and *For you*, *Because you heard* and *More like …* follow what you do within seconds. *Because you heard* leads from a song to stations like it, *Trending* shows each station's plays beside the day before, *Rarely heard* brings up one little-played station at a time, *Last heard* goes back to stations you didn't save, *Morning in …* finds a place where the day is starting, *Mixed for you* pairs your genres with a mood, a decade or a place, a theme a day brings a few covers to start from, and *Trending by genre* lists who gained most plays in the genre you pick.
- **Keep devices in sync** (Settings → Sync): My stations, songs heard, saved filters, names and hidden items stay the same on this phone, your other devices with the app and the web app, encrypted and with no account. Turn it on here and add another device with the code it shows, or join one that already has it: **Scan its code** or **Paste its pairing link**.
- **Pick up on another device:** while another synced device plays, a toast offers its station with **Play here** and waits until you touch the screen, and Settings → Sync shows what each one plays. The other device pauses once this one sounds. The app says what it plays with the screen locked too.
- **Counting plays:** 20 seconds on a station counts as one play, at most once a day for each station on this phone. The counter is told the station and nothing else.
- **Settings:** appearance, hidden stations and tags, sync, share, What's new with every release, the tour, and About. On a phone the player is one slim bar while it's open. Something new is announced once, on a card.
- **First run:** the scale searching for a signal, onboarding, then the tour. Later visits start from the globe and land where you left off.
- **Songs heard**, with links to find them on Spotify or Deezer, and a star to keep the ones you like.
- **Visit website** in the station menu, when Radio Browser lists one. The radio plays on behind the browser.
- Playback in the background, with the station and the song on the lock screen and in Control Center, under the song's cover or, without one, a map of where the station is. Next and previous move along the scale.
- Plain `http` streams play too (the web app on HTTPS can only use `https` ones), so more stations work.
- Light, dark or as the system. Reduce Motion and VoiceOver are supported; with VoiceOver, swipe up or down on the scale to change station.

## Different from the web app

- **Not yet:** the one-time copy, opening shared links in the app (it can share them), sample stations when there's no network (it shows a message with *Try again* instead), analytics, and keyboard shortcuts.
- **Visit website** opens the phone's browser; the web app opens a new tab.
- **Song titles** come from the stream itself, **covers** from the song service. It only answers the origins in `ALLOW_ORIGIN` (`now/wrangler.toml`), and the app calls itself `app://radio.welle.app` there, whatever its bundle identifier.
- **Joining a sync group** happens inside the app, with its own scanner or a pasted link, both always in Settings → Sync. One that already syncs moves to the group it scans and leaves the old one. The phone's Camera app opens the pairing link in Safari, which pairs the web app there instead; opening links in the app needs a paid developer account. The device list calls the app *Welle app*.
- **Synced stations that only play over `http`** play here but not in the web app, which lists them in My stations all the same.
- **What's new** loads its pictures and clips from the website.
- **The player beside the map** (web 2.2.0) is for wide browser windows; the app keeps the bottom panel. Browse filling the width there (web 2.2.3) is too: the app’s search box stops at 640 points, which only shows on an iPad.
- **Show all** in Browse stays at the right edge, as on the web on phones; right after the title is for wide windows only (web 2.2.5). The play button that covers show under a mouse there (web 2.2.4) isn't in the app.
- **What follows the moment** in Browse (web 2.14.0) works as on the web, except that a block that wasn’t there yet comes in the next time the page is drawn, not while it’s out of view.
- **Not yet: the shapes of covers.** On the web a tag's cover is a shape with its outline repeated behind it, and a station's a plain circle; the app still fills the square with the grille.
- **Not yet: the New tag on Browse** in the view switch (web 2.15.2).
- **The player's width** (web 2.15.0) is for the column in wide browser windows, which the app doesn't have.
- **Two by two** in Browse (web 2.8.2) is for wide windows; the app shows one song, one theme, one genre and one rare station at a time, on an iPad too.
- The design system opens in Safari.
- **Pick up on another device:** a station that only plays over `http` can be picked up in the app but isn't offered in the web app.
- **The lock screen** shows the station's own cover when there's no song cover, and only the country when the region is long. The web app shows the Welle icon and the full place there.
- Stations whose coordinates can't be real, such as a latitude of 100.5, count as having none.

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
| `Settings.swift`, `Menu.swift`, `News.swift`, `Releases.swift` | Settings, menus and toasts, What's new, the announcement card and the list of releases |
| `Sync.swift`, `SyncDoc.swift`, `SyncView.swift` | Live sync: when it runs and what it does to your lists; the merge, the encryption and the service, which must match the web app's `live sync` section to the letter; and its screens |
| `Onboarding.swift`, `Tour.swift` | The first run |
| `Parts.swift`, `Icons.swift`, `SVGPath.swift`, `Theme.swift` | Shared pieces, icons, and the tokens from `AGENTS.md` |
| `Store.swift` | Saved state (`UserDefaults`, keys prefixed `welle.`) and the station cache |
| `Resources` | Inter Tight (SIL Open Font License, see `OFL.txt`) and the Natural Earth coastline |

`Releases.swift` is a copy of `RELEASES` in `index.html`: when a release is added there, add it here.

The web app's `AGENTS.md` is the spec for both apps: brand, copy rules, interaction model and design tokens apply here too.
