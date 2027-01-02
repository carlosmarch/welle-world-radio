# AGENTS.md — Welle

Guide for AI coding agents (Claude Code, Codex, Cursor, Copilot and others) and for people working on this repository. Read it before you change anything. `README.md` is the user-facing feature tour; this file covers the product, brand, language, interaction model, design system and engineering rules.

---

## 1. The project

**Welle** ([ˈvɛlə], "VEL-uh") is German for *wave*, as in a radio wave or a band (*Kurzwelle*, shortwave). It is a minimal web radio built on a map: thousands of live stations worldwide, controlled by one tuning scale in the spirit of a Braun radio (Dieter Rams, "less but better").

- **One-line pitch:** Thousands of live radio stations from around the world on one dial. Tune west to east across a map.
- **The idea:** a Braun radio reduced to its tuning scale. You see the world through its speaker grille.
- **The picture:** a world map made of grille dots with station dots on it and a fixed orange ring in the centre. Zoomed out, the same grille shows a globe instead; it blends into the flat map as you zoom in (`globeAmt()`), and both wrap west to east without an edge. Below it is a long scale of vertical bars, one per station, with a single orange needle.
- **Who it's for:** anyone who wants to wander the world's radio by place, genre or mood without accounts, ads or clutter.
- **What it is not:** it isn't a podcast app, a social product or a catalogue with endless menus. It has no logins. All personal state lives in the browser; the sync server is an optional, blind mailbox that only ever holds encrypted data (§4 *Live sync*). A second optional service reads song titles: it is told the playing station's id and keeps nothing (§4 *The song*). A third counts plays: a station, a day and a number, never who (§4 *Plays*).

### Stack and shape

| | |
| --- | --- |
| App | **One static file**, `index.html`: markup, `<style>` and `<script>` inline. No build step, no framework, no package manager. |
| Libraries | [d3 7.9.0](https://d3js.org/) from cdnjs for the map projection and zoom. [qrcode-generator 1.4.4](https://cdnjs.com/libraries/qrcode-generator), also from cdnjs, loads only when the sync screen opens. |
| Font | **Inter Tight** 400/500/600 from Google Fonts, falling back to Helvetica and Arial. |
| Data | [Radio Browser](https://www.radio-browser.info/) API (mirrors `de1`, `fi1`, `de2`): about 8,000 of the most-played stations that have coordinates, plus up to 6,000 popular ones that don't (`approx`, placed by `settle()`). Christian and Islamic stations are left out everywhere (`creed()`, called from `fromApi()` and on kept lists), by the owner's choice; ones already in My stations stay. Stations without tags get up to four from their name (`tell()`, the `TELL` table; `told` marks them). Before adding a word there, check it against stations that have tags, and leave it out if under about two in three agree. Coastlines come from Natural Earth `ne_110m_land` via jsDelivr. |
| Audio | `<audio>` for streams. The Web Audio API handles interface sounds, the between-stations chord and the generated sound of demo stations. |
| Fallbacks | If the API fails, the app uses built-in fictional sample stations with generated sound (force it with `#demo`). If the coastline fails, rough hand-drawn continents (`LANDLITE`) are used. |
| Storage | `localStorage`, every key prefixed `welle.` (see §7), and the station list in Cache Storage. |
| PWA | `manifest.webmanifest` plus icons. It installs as a standalone app, and iOS safe areas are handled. |
| Analytics | GA4 (`window.GA_ID`) through `track(name, params)` (see §8). |
| Hosting | Cloudflare, as static files (`wrangler.toml`, §10), at `https://welleradio.app`. Any static host works, and so does opening the file directly. |
| Sync service | `sync/` is a Cloudflare Worker with one Durable Object per sync group, live at `https://welle-sync.carlosmarchinfo.workers.dev` (§10). The app finds it through `window.SYNC_API` in `<head>`; empty hides live sync. |
| Song service | `now/` is a Cloudflare Worker, `https://welle-now.carlosmarchinfo.workers.dev` (§4 *The song*, §10). The app finds it through `window.NOW_API` in `<head>`; empty turns the song line off. |
| Play counter | `plays/` is a Cloudflare Worker with one Durable Object, `https://welle-plays.carlosmarchinfo.workers.dev` (§4 *Plays*, §10). The app finds it through `window.PLAYS_API` in `<head>`; empty turns counting off. |

### Files

| File | Purpose |
| --- | --- |
| `index.html` | The whole app |
| `README.md` | User-facing feature tour, keyboard shortcuts and the analytics event list |
| `AGENTS.md` | This guide |
| `CLAUDE.md` | Points Claude Code to this file |
| `docs/browse.md` | Browse, block by block: what fills each part, when it shows and what a tap does. Update it when the page changes |
| `system.html` | **Design-system page** (`/system.html`): brand, language, colour, type, form, icons, live components, interaction, motion and sound. Linked from Settings → About → Design system, where it opens in an iframe layer over the app; its back button and `Esc` post `welle:closeSys` to close it. It loads the app's real `<style>` from `index.html`, so its components are always current. |
| `manifest.webmanifest` | Install name, colours and icons |
| `favicon.svg`, `favicon-32.png`, `apple-touch-icon.png`, `icon.svg`, `icon-192.png`, `icon-512.png` | Icons (see §2) |
| `og-image.png` | 1200×630 link preview |
| `wrangler.toml`, `.assetsignore` | How Cloudflare serves the site, and what it leaves out |
| `sync/worker.js`, `sync/wrangler.toml` | The sync service (§4 *Live sync*). Keep it as small and as blind as it is |
| `now/worker.js`, `now/wrangler.toml` | The song service (§4 *The song*) |
| `plays/worker.js`, `plays/wrangler.toml` | The play counter (§4 *Plays*). The three workers are the only code outside `index.html` |
| `media/` | README images: the brand sheet, the rebuilt feature shots, screenshots from the case study and the technical diagram (`how-it-works-light.webp` and `-dark.webp`; redo both when a service or a data flow changes) |
| `demo/` | The page that rebuilds the feature shots in `media/` (`demo.html` with `stage.css`, `lift.json` and `lifted/` from the running app; `welle-demo.html` is a self-contained copy). `demo/news/` is the scene behind the *What's new* clip, and `shots.js`, which takes the releases' pictures. Rerun it when the look changes |
| `desk0–5.png`, `phone0–5.png` | Reference screenshots of the tour at desktop (1280×800) and phone (390×800) sizes. Use them as visual ground truth. |
| `ios/` | **Native iOS app** in SwiftUI (iOS 17+, must build on Xcode 15.2, see §9), in step with web 2.17.1. A separate app that shares this guide as its spec; `ios/README.md` lists what still differs. |

### Map of `index.html`

The script is split into sections marked with `/* ---------- name ---------- */` comments. Search for them rather than relying on line numbers:

`sample data` → `sound` (between-stations chord, demo audio) → `interface sounds` (`sfx`) → `colours` (reads CSS tokens into `C`) → `map` → `tuning & playback` → `the song` → `the tuning scale` (band canvas, motion loop) → `the deck` (prev · play · next, lock) → `saved` → `the sheet` (search, filters, My stations, settings) → `discovery` (facets: genre, mood, era, topic, language, country, region) → `tag view` (groups on the scale) → `the tags home` (tiles, shelves, covers) → `data` → `customize` (rename and hide, share links, the one-time sync copy) → `live sync` (pairing, encryption, merge, the Sync screen) → `onboarding` → `the tour` → `what's new`.

The GA bootstrap and keyboard tracking sit in a separate `<script>` in `<head>`.

---

## 2. Brand

- **Name:** always **Welle**, with a capital W and no article. The long form is **"Welle — world radio"** (em dash, lowercase "world radio"), used in `<title>`, the manifest and OG tags.
- **Voice:** quiet, functional, "less but better". Welle sounds like a well-made object, not a startup.
- **Mark:** a row of short graphite bars that fade toward the edges, with one tall orange needle in the middle. It's the tuning scale reduced to an icon (`icon.svg`, `favicon.svg`). The favicon switches to light-on-dark bars with `prefers-color-scheme`. Keep the needle orange `#ef5a1f` in every version.
- **Wordmark:** "Welle" set in Inter Tight 600, 20px, letter-spacing −0.01em, top-left over the map. On wider screens a muted 13px status line sits beside it (station count, or "Sample stations · generated sound").
- **Colour story:** off-white body, graphite ink and **one orange accent**. At night it becomes a "black edition". Orange is the only colour in the product.
- **Imagery:** there are no photos or illustrations. The only pictures are the dot grille (tag covers are drawn in it, §4 *Browse*), bars, rings and dots, and the cover of the song playing.

---

## 3. Language and copy

The interface is in English. Write every string to these rules:

1. **Sentence case everywhere**: "My stations", "Start listening", "Take the tour". Never Title Case or ALL CAPS.
2. **Short, plain and concrete.** Name the object and the action: "Added to My stations", "Hidden Jazz", "Renamed to Radio X", "Station locked".
3. **Say what will happen, using the verb on the button.** Buttons are verbs or destinations: Tune, Clear, Save, Done, Skip, Next, Back, Play, Hide. Show counts in the action when they help: "Tune 312 stations".
4. **Use radio vocabulary**, not app vocabulary: *tune*, *scale*, *needle*, *station*, *lock*. Say "tune", not "apply filter"; "My stations", not "Favourites" or "Library"; "the scale", not "the slider".
5. **Use the middle dot `·` as the separator** in metadata and compound messages: `Auvergne-Rhône-Alpes · France · AAC 64 kbps`, `Rock · Germany · 3 ×`, `Tuned to X · still locked`.
6. **Use the multiplication sign `×` to clear or close** and the ellipsis character `…` (not `...`). Write "Sample stations · generated sound", not "Demo mode!".
7. **No exclamation marks, emoji, jargon or blame.** For errors, state the fact and the way forward.
8. **Toasts** are a single short line, sometimes with one orange text button (usually **Undo**), and dismiss themselves after 4.5 s. Two exceptions: unchecking in My stations keeps its toast until you leave the list (`toast(msg, undo, true)`, `hideToast()`), and the offer to carry on from another device stays until someone moves, taps or types, then 10 s more, and goes when that device stops (`npOffer()`, `npDrop()`; of a message in two parts, the first is cut when space is tight).
9. **Accessibility text is real copy.** Every icon button has an `aria-label` that says what it does ("Lock the station: browse the scale without changing what plays"). Add the keyboard shortcut in `title` where there is one ("Random station (R)").
10. **Tag values are title-cased for display** ("Deep House"), except regions, which are shown as written, and countries, which go by their everyday name (`PLAIN`, `landName()`: *United States*). Only what people read changes: stations, filters, links and the `country` sent to analytics keep Radio Browser's name. Show a country through `landName()` or `valLabel()`, never raw.
11. **Code comments follow the same voice:** lowercase, explain *why* in a sentence, e.g. `/* an app, not a page: a long press never selects text … */`. Keep them.

When you add a feature, update the feature list in `README.md` in the same voice.

---

## 4. Interaction model

### Principles

- **One control.** The tuning scale is the instrument, and everything else supports it. Changing the scale or map always changes the station. Nothing needs a confirm dialog.
- **Direct manipulation, with physics.** You drag, flick, pinch and long-press. Motion has momentum and settles with a snap, and there are detent ticks as bars pass the needle.
- **Every gesture has a keyboard twin and a visible twin.** A long-press also works as a right-click. A swipe on the handle also works as a tap. Every gesture also has a keyboard shortcut.
- **Reversible, not confirmed.** Destructive actions such as hide, remove or rename happen at once and offer **Undo** in a toast. Hidden items come back from Settings.
- **Sound by consent.** Audio starts only after a user gesture on the instrument: "Start listening", a play button, or the first touch of the scale or the map (choosing a station anywhere also plays it). Opening the filter, settings or the deck stays quiet. Between stations a soft synthetic chord plays instead of static and fades as the needle lands.
- **Nothing is selectable or calloutable** except inputs. This is an app, not a document.

### Core flows

| Element | Tap / click | Drag / swipe | Long-press / right-click | Keys |
| --- | --- | --- | --- | --- |
| **Scale** (`#band`) | Tune to that bar | Tune; flick for momentum; bars grow while held | — | `←` `→` |
| **Map** (`#map`) | Tune to that dot (with Lock on, move the needle there) | The station nearest the centre tunes in, and the scale slides along in sync (ticks as bars pass; letting go settles both on the station); pinch or scroll to zoom (out far enough, it becomes a globe you spin) | — | — |
| **Station name** (`#readout`) | Pause / resume | Swipe up to open the deck | Station menu: save, find song on Spotify or Deezer (while one shows), songs heard, share, visit its website (`siteOf()`, when Radio Browser lists one), rename, hide | `space` |
| **⊕ save** (`#saveBtn`) | Toggle My stations (orange burst and chime) | — | — | `S` |
| **Play** (`#qplay`) | Play / pause | — | — | `space` |
| **Handle** (`#dgrip`) | Open the deck one stop more (the player, then the list up to the header, `deckStops()`); from the top, close it | Slide up or down a stop at a time | — | — |
| **Column's edge** (`#cgrip`, wide screens) | Double-click: back to 380px | Make the player wider or narrower | — | `←` `→`, `Home`, `End` while focused |
| **Deck list** (`#dlist`: what's tuned, or with nothing tuned the 50 stations each side of what's playing, `nearList()`) | Tune that station; the deck and the filter stay | Scroll; from its top, pull on down to close it: the deck follows the finger, back to the controls | Tune it and open the station menu: save, share, website, rename, hide (`stationHold()`) | `Tab` then `Enter` |
| **Deck** | Lock (on the map) or Random (in Browse) · previous · play/pause · next · List (opens and closes the deck list) | — | — | `R`, `←`/`→`, `L`, `Enter` |
| **Cover** (`.dart`, above the deck's controls; `.sart`, beside the name whenever the big one isn't showing) | The small one opens the deck on the big one (`artOpen()`; on a short screen, which has no big one, the menu). The big one opens the song's menu: find on Spotify or Deezer, star, songs heard (`artMenu()`), while paused too | Slide the deck, as the controls do: down a stop closes it, up a stop opens the list | The song's menu, on either | `Tab` then `Enter` |
| **Map / Browse** | Switch view (remembered, so the next visit opens on it; Browse always opens at its top) | — | — | `V` |
| **What's tuned** (`#scope`, under the scale on the map) | Clear it | — | — | `Esc` |
| **Browse's bar** (`.device.slim`: the same panel without scale, pill and Lock) | The name pauses and resumes, as on the map; ⊕ saves; play plays or pauses; the handle opens the deck | Swipe up or down on the name or the handle: the deck, as on the map | Station menu | `V`, `S`, `space` |
| **Picked chip** (`.pk`, first in Browse's chips) | Take that tag out; the ⊕ after them (`.psv`) saves the mix | Scroll | — | `Tab` then `Enter` |
| **Tag cover** (Browse: tile, card or the big card) | Another kind narrows what's tuned, the same kind takes its place, a lit one goes (`tapTag()`). My stations and ready-made mixes tune as they are; lit, they clear (`tuneCard()`). The big card's play button pauses | Scroll the shelf or the page | Tune only this · Save · Share · Hide (`cardMenu()`) | `Tab` then `Enter` |
| **Tag chips** (`#hchips`) | Show one kind of tag in full (`setTagTab()`, remembered); the chip you're on goes back to All | Scroll | — | `Tab` then `Enter` |
| **Browse's page** (`#hbody`) | — | Swipe left or right for the next chip or the one before (`turnOpen()`, `turnX()`, `turnEnd()`): the page follows the finger with its neighbour, drawn for real, beside it; a flick or a release past a third goes. A shelf that scrolls keeps its own swipes, a browser keeps the screen's edges, and it's off while searching | — | `Tab` to the chips, then `Enter` |
| **List rows** (Browse's lists and search) | A station tunes the scale to its list and plays, even after a pause; the deck's list stays shut (`playFrom()`). A tag follows the covers' rule (`tagRow()`) | Scroll | On a station, the station menu: save, share, website, rename, hide (`row()`, `openMenu(s)`); on a tag, its menu; on a saved filter, tune, share, remove (`selMenu()`) | `Tab` then `Enter` |
| **Song row** (Songs chip) | The song's menu: find on Spotify or Deezer, tune its station, star, copy, remove | Scroll | The same menu | `Tab` then `Enter` |
| **Star in Songs** (`.star`) | Star the song or take the star off (`starSong()`); under Starred the row goes, with Undo | — | — | `Tab` then `Space` |
| **Check in My stations** (`.sck`) | Remove from or add back to My stations; the row stays, unchecked, and a toast with Undo stays up until you leave the list (`srow()`, `ghosts`) | — | — | `Tab` then `Space` |
| **Keycap in Keyboard shortcuts** (`button.kbd`, `KACT`) | Does what that key does | — | — | The real key presses the cap down and does the same, even with the sheet open |
| **Sheet** (phones) | — | Swipe down from the header, or from the list at its top, to close; it follows the finger | — | `Esc` |
| **Sheet, one level in** (a screen inside Settings) | Back arrow | Swipe right to go back, as on iOS: the whole screen, header included, follows the finger over the screen behind, which comes in from a little to the left; a flick or a release past a third goes back (`pageOpen()`, `pageX()`, `pageEnd()`, `.spage`) | — | `Esc` |
| **Anything open** | — | — | — | `Esc` goes back one level, then closes |

Other keys: `H` hides the station, `C` shares it and `T` cycles light and dark.

### Browse

Browse is the one place to find things: search, My stations, Songs, the station lists and the tags, alone or combined. The map finds by place, Browse by everything else; don't add a third. In the code it's still mode `tags`, so saved state keeps working.

The sheet (Settings) and Browse share the row builders. `results` is where rows go: `useHost()` points it at the sheet's list while that's open and at `#hbody` otherwise (`browsing()`: Browse is showing and the sheet is shut). `seg` is the list Browse shows (`all` means covers); `nav` is the sheet's stack of screens. `renderResults()` hands over to `drawList()` when a list chip or a search is showing (`inList()`), and to `renderHome()` otherwise. The search also asks the whole Radio Browser catalogue after a 0.4 s pause in the typing (`vFar()`, `farSearch()`: name, tag and state, with a country in the words narrowing the rest) and lists what this device didn't load under *More stations*. Answers are kept in memory for the visit; tapping a result adds everything the search shows to the map (`addStations()`) and tunes the scale to it, and a long-press adds just that one. The search text goes to Radio Browser and nowhere new. An empty box shows only recent searches. `listHead()` draws a list's heading with its play button (`#hplay`), which tunes the scale to the whole list. The search box scrolls away with the page and the chips stay (`htopY()`); while searching it's the other way round, and the box takes the header's place at the top of the screen (`.thome.searching`) until **Cancel**, which reads **Done** once something is picked (`searchDone()`), so it can't be taken for stopping the music. Dragging the results puts the keyboard away without leaving the search (`stowed`). Pulling down from the top of the results closes it like a sheet, and so do Cancel and `Esc`: the results move onto a layer (`slayOpen()`, `.slay`) with the page drawn behind it before anything moves, and a pull let go too soon puts them back (`slayBack()`). The box, Cancel and the header move together (`glide()` in, `pullTo()` out), so nothing overlaps or jumps. The page from before the search is kept and put back (`kept`) rather than drawn again, which would stutter; anything that empties `homeSig` empties it too. `/` goes to the box; `Esc` or **Cancel** leaves it.

**Lists.** The play button on My stations keeps the scale in step with it (`setScope('saved')`, `savedScope()`); it never goes into a shared link. Popular, Trending, Nearby and Near you tune the hundred stations each shows (`tuneList()`, `setScope('list', '<list>:<ids>')`), kept as ids so Nearby doesn't drift; a search does the same (`search:<ids>`). Nearby is near the station playing or the map centre; Near you (`me`) is near you once you tap *Use my location* (`locate()`, `here`). The location lives only in memory: never store, sync, share or track it.

### Taste: how Browse learns

Browse shapes itself by what you do. Everything is worked out in the browser and kept in `welle.taste`; never sync, share or track it. The code sits after `keepLately()`: `like()`, `likeSt()`, `likePick()`, `likeFound()`, `heardFor()`, `liked()`, `tops()`, `forYou()`.

**Points** go to tags (`facet|value`), never to people or searches as such:

| What you do | Points | Where |
| --- | --- | --- |
| Save a station | +10 (removing it: −10) | `toggleSave()` |
| Pick a tag in onboarding, whether you finish or skip | +12 to each | `endOnb()` |
| Save a filter | +6 to each of its tags (removing it takes nothing back) | `toggleSel()` |
| Stay on a mix for 4 s, or tune a ready-made one | +4 to each of its tags | `keepLately()` |
| Pick a station from a search | +4 to each tag the search names, in full or by one word; +3 for the station | `likeFound()` |
| Listen | +1 a minute for the station, from 20 s, at most 20 at a time | `heardFor()`, called by `listenFlush()` |

- **A station's points are shared out** (`likeSt()`): each of its *n* tags gets points ÷ √n, so a station with 20 tags doesn't skew everything. Its country and each language get half the points. `GENERIC` tags (*radio*, *fm* …) get none.
- **Points halve every 30 days** (`THALF`): `liked()` works out what's left when it's read. Under 0.05 a tag is dropped, and at most 300 tags and 300 stations are kept (`TMAX`).
- **The start:** with nothing learned yet, it's seeded from what's there: +5 for each of the first 40 saved stations (`seedTaste()`, once the list has loaded, because saved stations are kept without tags), +5 for saved filters, +2 for `lately`.

**Your tags** (`tops(facet)`) have at least 3 points, aren't hidden, aren't just a number (*1930*) and are on more than one in 700 stations. They're ordered by points × ln(stations with the tag), so a tag that leads somewhere beats a rare one.

**Right now** (`nowT`, `nowLike()`, `nowSt()`, `nowSong()`) is a second set of points beside these, for the last minutes. It halves every 10 minutes (`NHALF`) and lives only in memory, so each visit starts from what you like over time.

| What you do | Points now | Where |
| --- | --- | --- |
| Star a song | +10 to its genre and +3 to its station, or +10 to the station when the genre isn't known | `starSong()` |
| Save a station | +10 | `toggleSave()` |
| Tap a tag or a ready-made mix | +4 to each tag | `tapTag()`, `tuneCard()` |
| Hear a song for 20 s | +2 to its genre | the 1 s clock after `nowGo()` |
| Stay on a station | +1 at 20 s, then every minute | the same clock |
| Leave a station that sounded for 3 to 20 s | −2, but not to the tags you have tuned, and it leaves *For you* for the visit | `nowLeft()` |

Station and genre points are shared out as above, and a tag never goes under −4. Undo takes back what a star or a save gave (`nowGift()`). Passing over stations, pausing and a stream that fails aren't skips. A star gives nothing over time yet.

**What they shape**, each time the page is drawn:

- **Tiles:** My stations, the last 3 of `lately`, 2 saved filters, then your tags (up to 3 of each kind but region) by points, then the biggest tags, up to 6.
- ***More like …*:** the genre picked, else the strongest right now (`nowGenre()`; another has to be clearly ahead to take over), else one of your top 3 genres, by day, else the one playing.
- **Shelves of tags:** the kinds you picked from in onboarding come first (`taste.o`), so the order holds still from visit to visit. In each: what's picked, then up to 4 of yours, then the rest by size.
- **For you** (`forYou()`, `rankYou()`): of the 14, the first 7 follow right now and the rest what you like over time. With nothing learned right now, all follow the latter. It shows once you have a tag and at least 5 stations fit. It leaves out saved stations, ones heard for 5 minutes or more, and names over 60 characters (stuffed with search words). Every other station with a tag you like scores:

  `(Σ √points × ln(all stations ÷ stations with the tag)) ÷ √(number of tags) + 0.6 × √(country points) + 0.6 × √(best language's points)`

  A tag's rarity stops counting below one station in 60, and the score falls by up to half towards the least played, so of two alike the better known comes first. When all you have is a country or a language, stations that match those are enough. At most 4 of every 14 lean on the same tag. The shelf shows 14; tapping one tunes the scale to all 100.

**The live blocks** (`NOWB`: *Last heard*, *For you*, the song you heard, *More like …*) are also drawn again while you look (`nowDraw()`): within a second or so of a star, a save, a tap or a skip, and at most every 20 s for what you hear. Nothing moves under the finger: a block waits while the page is touched or scrolled, while it's pointed at, and for 10 s after a tap in it. New cards fade in where the old ones were (`nowPut()`, `.fresh`), the station playing keeps its place, and a block that wasn't there comes in only out of view.

*Start suggestions over* in Settings (`forgetTaste()`) clears both and *Last heard*, with Undo. To tune the feel, change the points here and in the code together.

### Browse: mixing, layout and covers

**Mixing tags** (`tapTag()`, `mixNow()`, `fillSec()`). There's no mode and nothing to confirm: `pick` is simply the tags in what's tuned, kept by `setScope()`. A tap on another kind narrows, on the same kind swaps, on a lit one takes it out, and a mix with no stations starts over with the tapped tag. Picked tags come first in the chips with a ×, then one ⊕ for the mix (`homeChips()`), except on the list chips. Filters with several values of a kind (saved before, shared, or from onboarding) still tune; Browse just doesn't make new ones. The rest of the matches are fetched 0.7 s after the last tap (`pickMore()`), and a mix joins `lately` only after 4 s. Counts say what a tap would leave (`addCounts()`), or the tag's own count when that's nothing. They come from `facetCounts(f, pick)`, which leaves out the tag's own kind, so the shelf under the finger stays as it is while the others (`.asec`) are drawn again around it, with the scroll position corrected: nothing moves under the finger. *Regions* shows once a country is picked.

**The bar.** In Browse the bottom panel is one slim bar (`.device.slim`, set by `slimNow()`): the scale, the pill and Lock are the map's. The handle and the deck work as on the map, stops and list included (`setLevel()`), and the page gets room to scroll clear of it (`--dk`). Going to Browse closes the deck, so the page is in view, and turns Lock off, since it's about the scale. `setMode()` also measures the map again and keeps its centre, because the panel changes height.

On the **All** chip, `renderHome()` lays out `#hbody` under the chips (`HTABS`): six tiles (My stations, `lately`, saved filters, then your tags, then the biggest), *Last heard*, *For you*, *Mixed for you*, *Because you heard* and *Morning in …* (below), the first shelf of tags, a theme (below), *More like …* (`kin()`: tags on the same stations, weighed against how common they are; the first is the big card, `featCard()`), the popular stations (below), the *Trending* band (`riseBand()`: the 14 rising fastest on wide covers, each with the plays of the day before struck out beside the latest, from Radio Browser's `clickcount` and `clicktrend`; its round arrow opens the full list), *Trending by genre* and *Rarely heard* (below), the genres of the tuned station's country (`fillLand()`, which follows the needle to another country, `landNow()`), and a shelf for each other kind of tag (`shelfOf()`, `card()`). A card is a filter, tuned through `setScope('pick', …)`, so the scope pill, the deck's list, sharing and saving all work the same everywhere. The page is drawn when the view opens and when the tags change, and three blocks follow what you do (§4 *Taste*, *The live blocks*); a tap only redraws the shelves of tags around it (`mixNow()`), and `homeNow()` moves the needle.

**Two by two.** From 900px (`side`) *Because you heard*, the theme, *More like …* and *Rarely heard* show a pair side by side (`.two`): two songs by different artists over different stations, two themes, two genres each with its big card and shelf, two rare stations. Both halves are always drawn and the second is hidden by CSS below that, so a phone keeps the first; one alone takes the full width.

**Last heard** (`playedPool()`, `keepPlayed()`) brings back stations you heard for 20 s or more and didn't save, from `welle.played`. It's one of the live blocks. Saved ones are kept in the list but not shown, since My stations has them.

**Morning in …** (`dawnCard()`, `dawnPick()`, `dawnFill()`, `dawnNow()`) shows a place by the time it is there, which is its one claim to a page that otherwise leaves places to the map. `DAWN` lists the places: land, time zone, the city whose clock it is, and for a land with several hours the longitudes or state that share that one. A visit starts on one where it's 6:00 to 10:30, at random; *Another* goes east. It wears the Trending band's surface. Its 24 bars are the place's day, tall by daylight, with the hour in ink, never orange: nothing there is live. They're a clock, not a control.

**Mixed for you** (`mixedYou()`, `.mix`) pairs each of your top genres with a mood, a decade or a country, as long as five stations have both. Each is a plain filter on the one picture `drawCover()` makes of two tags, so tuning, saving and sharing work as everywhere. The name sits on a strip across the cover's foot, with three of its stations under it, the one shelf that says who's in it instead of how many.

**A theme** (`EDITS`, `editCards()`, `.edit`) is a title, a line and up to six covers, chosen by hand; they take turns by the day. Its picture is the right half of one big pattern (`drawTall()`), light dots on `--key` in both themes, standing 14px over its card. Never a photo or an object. A new one goes in `EDITS`; its tags need stations (at least three of them on two or more).

**Popular stations** are quick picks (`quickPicks()`): `crow()` rows, four to a column (`pickCols()`).

**Trending by genre** (`riseGenres()`, `.gch`) uses the same rows, three to a column, from `trendPool()`, with the plays gained in place of the region. Its chips change the rows and nothing else, so the chosen one is ink, as in onboarding: orange is for what's tuned. A row tunes the scale to up to a hundred (`rising:<ids>`).

**Rarely heard** (`rareCard()`, `rareBox()`, `fetchRare()`, `rareShow()`, `rareNow()`) shows a little-played station on a wide cover, with *Another* and play. The list a device loads is the most played, so these come from the rest of Radio Browser: 300 at random, asked for once a visit when the card comes near, less the ones that failed their last check, have more than 3 plays in a day, were never played or were played in the last 6 hours. `RCREED` leaves out church and mosque stations with a wider net than `creed()`, since untagged ones are common there. Playing one adds them all to the map and tunes the scale to them (`rare:<ids>`), and the card last played follows the scale (`rareC`), the two never showing the same station (`rareAt`); *Another* plays the next only if one is playing. Without an answer, or with sample stations, there's no card.

**Because you heard** (`songCard()`, `songBox()`, `likeSong()`) takes the song you just starred, until a newer one comes on, or else the last song kept that leads to at least three stations (a starred one reads *Because you starred*), and shows its cover over three of them, from three countries when it can; a tap tunes the scale to up to a hundred (`song:<ids>`, *Like <title>*). The genre comes with the song (`g`, `SGEN` turns Deezer's numbers into tags here); without one, the genres of the station that played it stand in. The song opens its menu. It's worked out on the device, and the title never goes to analytics or into a link. Removing the song takes the card away (`heardGone()`).

**Covers** (`drawCover()`) are a shape holding the speaker grille, its dots sized to draw the tag, on canvas. **The shape says what it is** (`SHAPE`, `shapeOf()`): a station is always a circle, without an outline, and a tag never is, so the two can't be mixed up even at 44px. Keep it quiet: the shape is only the page's colour on the sunk surface, its outlines hairlines in `--land`, and the graphite dots do the drawing. Each kind of tag has its own shape, and a genre the one of its family (`GSHAPE`): rock two leaning slabs, house three decks, jazz three steps, pop two pills and a spark, folk domes. Moods are four shifted bands, decades two arches (one a numeral), languages a speech bubble, topics a leaf of paper, places and My stations a clover. A station's circle stands alone in the middle, so lists of them stay quiet. A tag's outline repeats behind its shape in one of eight directions, the tag's own, until it leaves the cover (`drawShape()`): a wave going out. Parts of a shape must overlap and turn the same way, because they're stroked first and filled over, which leaves the outline of the whole. The same tag always gets the same cover: `hseed()` turns its name into the numbers that vary it, and puts about one in four on ink instead of the sunk surface.

| Kind | Drawn as | Where |
| --- | --- | --- |
| Genre | The pattern of its family, found by the words in its name, so *Classic Rock* and *Hard Rock* both lean like rock and only differ in pace and direction. The first line that fits wins. A name no line knows gets a pattern by its hash | `GFAM`, `famOf()`, `FIELD` |
| Mood | One to three waves: calm is slow, a party is fast and runs alone | `MSPEED`, `FIELD.wave` |
| Decade | Its two numerals; *Oldies* is a record | `glyphGrid()`, `FIELD.disc` |
| Topic | A pattern in the shape of the thing, never a picture of it: news runs from headline to small print, talk is two voices taking turns, sports the lanes of a track | `TFIELD`, `FIELD` |
| Language | A letter of its own, found by word too, so *Español - Latinoamerica* gets its ñ | `GLYPH`, `GWORD`, `glyphOf()` |
| Country, region | Its map with its stations lit | `placeGrid()` |
| Station | A circle with the land around it and one big orange dot | `spotGrid()` |
| My stations | A map with your stations lit, on ink | `placeGrid()` |
| A genre and one other tag but a topic | One picture: the other tag, with the genre's pattern in grey around it. On a country only that genre's stations are lit | `under` in `drawCover()` |
| Any other mix | Up to four covers in a square | `paintCover()` |

The rows in Browse carry them too: a station its own, in My stations, Stations and search (`crow()`, `srow()`), a saved filter its mix (`selRow()`). Unchecked in My stations, a cover fades by half. The deck’s list has them too (`dlRow()`, `dlFill()`), each made only when its row comes near (`dlIO`), because a tuned filter can list thousands. The rows are put in place for the height the list opens to, before the deck moves, so they rise with it.

They're graphite only, but for the orange dot that marks a station's place. On top sits one disc (`.cst`, `CST`), in the corner of a cover and in the middle of a small one. On the tuned one it's orange with four bars of the scale (`.eq`), which move while it plays (`.live` on `#hbody`) and stand still while paused. Under a mouse pointer the others show play, a tuned tag × (a tap lets go of it) and the station playing pause; one just tapped keeps its bars until the pointer leaves (`lit()`, `.jn`). The grille has 15 dots a side for patterns and 21–23 for figures (9 and 13 on small covers), so keep a pattern's waves at least four dots long, or they turn to noise. Suggest, don't illustrate: no icons, faces or objects. No bars of different heights either: they belong to the scale and to the sign on the tuned cover. A new genre word goes in `GFAM` (a new family also needs its shape in `GSHAPE`), a new topic in `TFIELD`. Only covers near the screen hold a picture (`coverIO`), and `paintCovers()` redraws them on a change of theme.

### Share

Share (station menu, saved-filter menu, `C`, and Settings → Share, which also offers *Share Welle*: the bare app link) builds a link: `?station=<id>` plus one parameter per filter value (`genre`, `mood`, `era`, `topic`, `lang`, `country`, `region`, repeatable). On touch screens it opens the system share sheet; elsewhere it copies the link and says so in a toast. Opening such a link tunes the filter and places the map on the station without flying (`openShared()`). Each visitor loads their own most-played list, so a station that isn't in it is fetched on its own from Radio Browser (`fetchStation()`, using `fromApi()` like the main load). A first visit from a shared link skips the automatic tour, so the station is the first thing seen; the tour comes on the next visit. The address bar always carries the same link for what's tuned (`syncUrl()`, debounced `replaceState`), so the browser's own share button, copy link and reload all keep the station. The share sheet's title is the station (`Name · Filter · Welle`), and the link goes inside the text (`Name · Filter on Welle` + newline + link) rather than in `url`: given both, iOS Copy keeps only the text. Link previews (iMessage, WhatsApp) come from the static OG tags, so they show Welle, not the station: per-station previews would need a server. OG image and URL are absolute (`https://welleradio.app/`), because scrapers ignore relative ones. Sound still waits for a gesture. Only public data goes in a link: never My stations, custom names or hidden items.

### Sync

Two ways to move personal state between a person's own devices, both on Settings → Sync.

**Live sync** (*Keep devices in sync*, the `sync` screen drawn by `vSync()`, the `live sync` section of the script) needs `window.SYNC_API` and `crypto.subtle`; without them Settings shows only the one-time copy. Turning it on makes a random 16-byte code (`welle.sync`, with a random device id). From the code come the group id the server sees (SHA-256 of `welle.sync.id:` + code) and an AES-GCM key it never sees (SHA-256 of `welle.sync.key:` + code); `seal()`/`unseal()` deflate and encrypt the whole doc. The code travels only in the pairing link, after `#pair=` (QR code and an orange *Send/Copy pairing link* button through `sharePair()`). The doc is `{v:1, s: saved, f: sels (picks), h: hidden, t: htags, n: names, g: songs, e: the song list's mark, d: devices, by: last writer}`; whole saved and hidden entries travel, so no lookups are needed except for stations outside this device's list (`fetchStations()`). `syncNow()` is a three-way merge: what changed here since `welle.syncBase` (the last doc this device saw) is replayed onto the server's doc (`merge()`, `mlist()`, `mmap()`), so removals propagate; then a compare-and-swap POST with the version it read, retrying on 409. Local changes reach it through `store.hook` (any `store.set` of `saved`, `sels`, `hidden`, `htags`, `names` or `songs`, debounced 1.5 s); it also runs on load, on becoming visible, on `online` and every minute while visible. Incoming changes go through `applyDoc()` and a quiet toast from `said()`, which covers every kind of change but songs: one is named (*Radio X added on your iPhone*, *Hidden Jazz on your Mac*), several are summed up (*Synced from your iPhone · 2 stations added · 1 hidden*); hiding a saved station counts once. Opening a pairing link (`openPair()`, also on `hashchange`) clears the hash, checks the group exists, merges, and holds the first write for 5 s so **Undo** can leave before anything is sent. *Paste its pairing link* on the Sync screen (`pastePair()`) does the same from inside (`joinPair()`), for installed apps, which never get the link itself; where the clipboard can't be read, a field takes it (`pairField()`). A device that moves from another group is taken off its list once Undo has passed (`leaveOld()`). Songs (`g`) go by station and time (`songKey()`), newest first, at most 500 and 500 starred (`songSet()`), and arrive without a toast or a redraw of anything but the open list (`applySongs()`), since one comes in every few minutes while another device plays. Versions before 2.3.0 write the doc without them, so the list has a mark (`e`): whoever puts a missing list back gives it a new one, and a device that sees a mark other than its base's adds the two lists up instead of reading the gap as songs removed. *Stop syncing on this device* and *Start over* sit behind ⋯ in the sheet header (`syncMenu()`, `.hbtn.more`), shown on the Sync screen while sync is on. *Stop syncing on this device* removes it from the device list and offers Undo; *Start over* moves to a new code and DELETEs the old group, which then answers `{gone:true}`, so every other device turns sync off with a toast (`syncGone()`). The iOS app joins the same groups (`ios/Welle/SyncDoc.swift`), so a change to the doc, the hashes or the encryption goes into both apps. The worker (`sync/worker.js`) only stores `{v, d}` per id and never sees anything readable: keep it that way. Bump the doc's `v` if its shape changes, and keep reading the old one.

**Pick up here** (`npSync()`, in the `live sync` section) says which device plays what. It has a mailbox of its own on the same worker, `welle.sync.now:` + code hashed, with the same key, never the synced doc: `merge()` drops fields it doesn't know, so older versions would erase it. The doc is `{v:1, p:{<device>: {n, k, i: this stretch of listening, t, s: savedOf(station)}}}`. A device writes only while sound comes out (`npOn()` from `playing`, after 5 s on a station; `npOff()` when it stops), and only when the group has two devices or more. While it plays, it looks or renews every 30 s by turns; an entry older than 2.5 min (`NPOLD`) no longer counts, so a closed tab goes away by itself. Others look on opening, on coming back (`focus` too) and every 30 s while in view. `npOffer()` shows the toast when nothing plays here, once per stretch, and again on coming back after 2 min, and waits its turn behind the way home, the tour and other toasts. `playHere()` starts the sound inside the tap from what the entry holds, and once it sounds leaves `{x: that stretch, n, t}` in the other device's place, which then pauses (`npYield()`). Playing on two devices without *Play here* stops neither. The iOS app does the same (`Pickup` in `ios/Welle/Sync.swift`), so a change to the doc goes into both apps. Keep the audio out of it: each device opens the stream itself.

**The one-time copy** (*Send a one-time copy*, or *Send to another device* when live sync is off; the `copy` screen drawn by `vCopy()`: a QR code, an orange Copy/Send link button through `shareSync()` and a checklist of what goes), which moves personal state between a person's own devices without a backend. The QR code comes from [qrcode-generator 1.4.4](https://cdnjs.com/libraries/qrcode-generator), loaded from cdnjs only when that screen opens (`loadQR()`), and is drawn dark on white in both themes because not every camera reads an inverted code. The payload (`v:2`) holds saved and hidden stations as ids only, to keep the code scannable; the receiving device looks them up with `fetchStations()` (Radio Browser `byuuid`, a hundred per request). It packs saved ids, `sels` (picks only), `names`, hidden ids and `htags` as JSON, deflates it (`CompressionStream`, plain JSON where missing) and puts it base64url-encoded after `#sync=`, so it never reaches a server or GA. Opening it (`openSync()`, also on `hashchange`) clears the hash at once, merges by id or key without overwriting local values, offers **Undo**, skips the automatic tour, and fetches saved stations missing from this device's list. Bump `v` in the payload if its shape changes, and keep reading older versions (`unpackSync()` still reads `v:1`, which carried whole stations).

### The song

`<audio>` hides the titles inside a stream (ICY metadata), so `now/worker.js` reads them: `GET /v1/<station id>` looks the stream up on Radio Browser, reads up to the first title and hangs up. It answers `{t, a, g}` (`a` and `g` only with a cover: its id and Deezer's number for its genre), `{}` (the station says there's none right now), `{miss:why}` (it couldn't be read this time: SomaFM, for one, answers some requests with 403) or `{no:true}` (this station never sends one, or plays an ad to each new connection, which asking would set off again and again). It takes only station ids, never an address, so it can't be used as a proxy, and it stores and logs nothing: keep both true, and keep it apart from the sync worker, which must stay blind.

The app (`the song` section) asks 1.5 s after a station sounds, then every 30 s while it plays (every 2 min after four answers without a song), never while paused, and stops after `no` or three failures in a row. A `miss` isn't "no song": the last one read stays up to 3 min (`songMem`, `SONGKEEP`), and shows at once when you come back to its station within that time. `tidySong()` lets through only what is shaped like *Artist - Title*: no web addresses, ad markers or the station's own name; iHeart's own format is unpacked. `songOf(s)` is the song or an empty string, and feeds `refreshMeta()` (the song in ink, then the country) and the Media Session (the song on the first line, the station on the second). While there is a song, the station menu shows it under the station's name and offers *Find song on Spotify* and *Find song on Deezer* (`FIND`, `songUrl()`, `songLinks()`): plain links to a search there, so phones can open the app. Their icons are each service's own mark, solid and in ink rather than green: orange stays the only colour. Titles never go to GA. With no song, everything reads as it did.

**In the column** (§4 *The column*) the big one always shows and the small one never does; with no cover, `.pcover` takes its place.

**Covers.** With `t` the worker sends `a`, the cover's id on Deezer's image server (`cover()`): it searches Deezer by artist and title and answers only when both match, because a wrong cover is worse than none. One more lookup, of the album, gives its genre (`genre()`), as a number because Deezer translates the names. The app never sends a title anywhere; it only loads the picture (`artUrl()`, `artImg()`, no referrer). `song.a` shows beside the station's name (`.sart`) or, while the deck's controls are open, big above them (`.dart`, `syncArt()`); in the Songs rows (`.cov`, with a note icon when there's none; `c` in `welle.songs`), and as the Media Session's artwork, where the app icon is the fallback. The rule is that a known cover is always in view, once: small with the deck closed, on the map and in Browse, big with the controls open, small again with the list (`--sp` for the small one, `--ds` for the big one, set in `placeDeck()`). One gives way to the other under the finger; with reduced motion they fade. The controls' stop grows by `artH()` (`deckC()`), none under 560px of height, where the small one stays throughout. It stays while paused, and appears only once loaded.

**Songs** (the chip after My stations in Browse, `seg='songs'`, `vSongs()`) lists what you've heard: `welle.songs`, newest first, at most 500 (`SONGMAX`), and up to 500 starred ones counted apart, so newer songs never push them out. `keepSong()` adds a song once it has been showing for 20 s, and not again within the hour if it was the last one kept from that station (`songLast`). The song playing sits under *Now* even before it's kept. Rows open a menu (`songMenu()`) rather than tune, because a song isn't a station. The star at the end of a row (`starRow()`, `starSong()`, `f: 1` on the song) keeps it, and one still under its 20 s is kept at once; *Starred* beside *All* shows those alone (`starOnly`, back to All when you leave the chip). ⋯ (`songsMenu()`) copies them all or the starred, and clears all but the starred, or everything once nothing else is left. The list goes into live sync, where removing or clearing reaches every device (the menu says so), but never into the one-time copy or GA. That's also why the undo toast doesn't name the song (undo sends its words) and searches there aren't kept or tracked.

### Plays

`plays/worker.js` counts plays in Welle alone, since Radio Browser's `clickcount` covers every app that uses it. `countPlay()` sends `POST /v1/<station id>` after 20 s on a station, at most once a day (UTC) for each station on a device (`welle.counted`), so passing over stations doesn't count and nobody can lift one alone. The worker stores a day, a station and a number for 35 days. Keep it that way: no listener, address, time or log. An address only passes through Cloudflare's rate limit (20 a minute).

`GET /v1/top` gives the last whole day against the one before, risers first, and today's totals so far. **Nothing in the app reads it yet:** *Trending* stays on Radio Browser's numbers until enough stations have about 20 plays a day, because small counts would look empty and be easy to tip. To see where it stands: `curl -s -H 'origin: https://welleradio.app' https://welle-plays.carlosmarchinfo.workers.dev/v1/top`.

### The column

From 1100px wide and 560px tall (`wide`) the player is a column on the right instead of a bottom panel: `setCol()` sets `body.pcol`, moves the scale and the pill into `.dial` under the map, and puts the name, the controls and the list in reading order. It's the same markup, never a second player. Everything in it is open, so there's no handle, no stops and no List button (`setLevel()` and `placeDeck()` do nothing), and Random takes List's spot in both views. On top is the song's cover or, without one, the station's cover from Browse (`.pcover`, `paintPlace()`), so the column never jumps. With nothing tuned the list follows the scale once the map settles (`freshNear()`). In Browse the column stays and `.dial` and Lock go; there's no slim bar. Settings slides out from behind it, menus open over it, and toasts sit in the middle of the map. The scale doesn't rise over the map while held. Its left edge drags (`#cgrip`, `setCw()`), from 380px to 720px, always leaving 640px for the map; the cover grows with it, up to 44% of the height, and the map keeps its centre. `--cwu` is the width chosen (`welle.colw`), `--cw` what fits: position things by `--cw`. Below that size everything is as described above.

### Lock

When Lock is on, what's playing stays put while the needle browses, by the scale or by dragging the map. A padlock tops the needle, the handle turns orange, and the line under the name says *Needle on …*. When the needle is on another station the lock button gets a play badge and its label reads **Tune**. Tapping it (or `L`/`Enter`) switches and unlocks. `Esc` returns the needle to what's playing. Previous, next and Random always change station.

### The sheet (Settings)

- It holds Settings and nothing else. On phones it rises from behind the player and stops above it (`--pan`, the player's height), so the one player stays at hand; never make a second one for it. While it's open the player is the slim bar from Browse, on the map too (`slimNow()`, `syncSlim()`: the panel slides between its two heights and the map keeps its centre), and the scale comes back when it closes. Opening it closes the deck, and the handle can open it again over Settings. Under 480px of height it covers the player. At **≥ 900px** it slides in from the right as a 420px panel.
- The navigation is a stack (`nav`). Every screen has a title, a back arrow when you're one level in, and **Done**. `Esc` pops one level.
- **Settings** opens from the cog. In order: an about card (logo, *VEL-uh*, the station count), Appearance, Hidden (rows that open *Hidden stations* and *Hidden tags*, each with Show and Show all), For you (*Start suggestions over*, once something is learned), Share (*Share this station* when one is tuned, *Share Welle*), Sync (*Keep devices in sync* when live sync is available, otherwise *Send to another device*), Help (What's new; Take the tour; Keyboard shortcuts with pointer devices only) and About (Design system, which opens as a full-screen layer over the radio (`openSys()`), and GitHub and Radio Browser, external links that open in a new tab; either way the radio keeps playing). Its screens are listed in `SETV`. Rows there lead with a 22px stroke icon from `ICO`, so add new settings with `icoRow()`/`linkRow()`. Menu items (`.mitem`) lead with the same icons: pass an `ICO` key as the fourth item of a `showMenu()` entry (`true`/`false` there draws the save ring instead), so Share, Rename and Hide look the same in a menu and in Settings.

### Feedback layers

| Layer | Use |
| --- | --- |
| **Interface sounds** (`sfx`) | Quiet and mechanical, using Web Audio oscillators only: `tick` (detent), `grab`, `drop`, `save`/`unsave` (rising/falling triangle pair), `click`. Keep them tiny (gain ≈ 0.02–0.09, under 150 ms). |
| **Haptics** | `navigator.vibrate(8–12)` on save and when a menu opens, wrapped in `try`. |
| **LED** (`.led`) | Grey when idle, blinking orange while loading (1 s), steady orange with a glow while playing, with thin rings spreading from it (one every 1.2 s). No blink or rings with reduced motion. |
| **Toasts** | Confirmations and Undo. `role="status"`, `aria-live="polite"`. |
| **Media Session** | Lock screen, Control Center and headphones show the station, and next/previous move along the scale. Pausing (`hush()`) keeps the stream on `<audio>`, because iOS drops the lock screen's player without one; playing loads it again, so it's live. Interface sounds stay off while the page is hidden. |

### First run

1. **Boot:** only the scale is shown, centred, with the needle drifting as if searching for a signal. It stays for at least 1.4 s from the start (`seekT0`), so a list kept on the device doesn't make it flash by.
2. When stations arrive the scale fades. The map and header drop in from above and the readout and scale rise from below (staggered by 0.08 s and 0.16 s; `enterApp()`). On a first visit that gets onboarding, the loader hands straight over to it with the radio still hidden (`pre`), and the entrance plays as onboarding fades out.
3. **Onboarding** (`openOnb()`, the `onboarding` section of the script): a full-screen layer (`.onb`) with three steps of chips, *What do you like to hear?* (genre, topic), *How should it feel?* (mood, era) and *From where?* (language, country), using the tour's dots and buttons. Counts come from `facetCounts(f, oPick)`, so they narrow as you pick; **More…** lists a facet in full with a search box. The last step sums up the filter, and **Tune N stations** saves it to `sels` (unless it's already there) and tunes it (`tunePick()`); with nothing picked it reads *Show all N stations*. **Skip**, `Esc` on the first step, or finishing all lead into the tour. Whatever was picked also shapes Browse from the first visit (§4 *Taste*), even when it's skipped halfway. It's shown once (`welle.onboarded`), never to someone who has toured, and never from a shared, sync or pairing link. It doesn't start the sound: the tour's *Start listening* still does.
4. **Tour:** a spotlight cut into a 52% black veil with a 2px orange ring, and a 340px card. It plays on the map (`startTour()` switches to it) and has five steps: scale, map, view switch, play and save, handle. On the scale and map steps the scale, then the map, sways a little each way and settles back on the station it started from (`tourNudge()`); the stations it passes don't play, and reduced motion skips it. It's shown once (`welle.toured`) and can be replayed from Settings. The last button reads **Start listening**, which turns the sound on. In the column the last two steps point at the name and the controls instead (`t`, `x` and `el` can be functions).
5. **Every visit after the tour** (`welle.toured`, not from a sync or pairing link) is one move from the loader to the last station (`homeIn()`, `intro`), 4.2 s in all, each part starting before the last ends. As the loader fades, a small globe (half the zoomed-out size) fades in on `#map` alone (`body.home`), already turning west to east; the spin runs over the first 72% (easing out) and the zoom from 8% to the end (easing in and out), so the spin has settled before the map lies flat; at 42% the controls rise in (`enterApp()`). It runs under `flying` so nothing retunes on the way, `autoTune()` aims at where it will land (`intro.c`, `intro.k`), and `welle.view` isn't written until it does. A shared link moves the landing to its station (`intro.to()`). A touch of the map, the scale or a key stops it where it is and brings the controls in. Reduced motion skips it. A visit that opens on Browse has its own entrance instead: the page is drawn once (`homeWait`), its covers are painted while it's still hidden, and its parts rise in one after another (`.hbody.in`, held back by `.pre`), as in the iOS app. The address bar carries `?station=` for what's tuned, so a reload on the station you left counts as a return, not a shared link (`own` in `openShared()`).
6. **The announcement** (`ANNS`, `openAnn()`, `closeAnn()`, `.ann`, in the `what's new` section) tells people who already know Welle about the latest addition, since there are no accounts to write to. It's one card over a black veil at .8, so *Close* under it reads over anything: the mark, a shelf of tag covers, a title, a line, one orange button and a line of small print, and a second shelf (`.ashelf`). It takes any news as an object: `{id, v, title, text, go, note, act, art}`, where `art` is two shelves of `[facet, value, width]`, drawn by `paintCover()` in both themes, so there's no picture to make. The middle three covers of a shelf show whole on phones; the outer ones are cut by the card. Give each shelf a cover or two on ink (`hseed(value + '~') > .72`), on opposite sides, and leave out countries: at this size a map is only a few dots. In the dark a hairline in `--land` marks the card's edge. It closes with *Close*, `Esc`, a tap outside or a swipe down (`annPull()`), the card following the finger while the rest fades. Short screens drop the lower shelf, then both and the mark. `maybeNews()` opens it by itself once per announcement, after the way home, when nothing else is open and nobody has touched anything for 4 s. First visits are marked as having seen it, shared links put it off to the next visit, and sample mode leaves it out. For the next one, add it to the top of `ANNS` with its release in `v`, rewrite `vNews()` and its line in Settings, and raise `NEWS`. Keep the old ones: each release in What's new that has one ends in a *Show announcement* button (`.nann`), which opens the card over the sheet. Keep it to one idea and one button. It interrupts, so keep it for changes people need to know about.
   **What's new** (`openNews()`, `vNews()`), opened from Settings, tells the same at length. It's a sheet almost as tall as the screen (`.news`, 48px of map left above it; a 520px card at ≥ 900px), without a button of its own. The clip (`.nclip`, `media/news-light-clip.webp` and `news-dark-clip.webp`, each with a `.webp` still and an `.mp4`) is silent and comes from `demo/news/browse.html`, made with the owner's `ui-micro-interaction` skill: the page in it is the app's own, lifted into `lifted.js` before and after a tap on Hip Hop. It loads only when the sheet opens; with reduced motion, or where it can't play, the still shows. A tap on the clip opens Browse (`newsGo()`). Never put a recording of music in the repo. Keep its top (`.ntop`) to one idea, one line and its picture. Below it, with its first line peeking in, is **every release** (`RELEASES`, `relList()`), newest first: a title, version and date, a picture or, for the big ones, a silent clip (`relPic()`), and what's *New*, *Better* or *Fixed*. A clip is an animated WebP over its still (`clipOn()`, `clipOff()`), never a `<video>`: iPhones crashed when a playing video was shut down, by scrolling on or closing. One moves at a time, the nearest the middle once scrolling rests (`clipSoon()`, `clipPick()`); reduced motion keeps the still. Pictures more than a screen or so away are let go (`relIO`, `picOn()`, `picOff()`, held in memory because the browser keeps what it loads by address): all of them at once take hundreds of MB. The `.mp4` of each clip stays for the iOS app, which plays it from here.
7. The first time something plays, the deck peeks up once (`welle.deckSeen`). Finishing the tour always peeks it, a replay from Settings included, since its last step is the handle.

---

## 5. Design system

All tokens are CSS custom properties on `:root` and use `light-dark()`. The theme is set by `color-scheme` and can be forced with `data-theme="light|dark"` on `<html>`. JS reads tokens back through a probe element (`readColors()` → `C.*`) for canvas drawing. **Never hard-code a colour in JS. Add or read a token instead.**

### Colour

| Token | Light | Dark | Role |
| --- | --- | --- | --- |
| `--bg` / `--body` | `#ffffff` | `#161616` | Page, sheet and panel background |
| `--ink` | `#1d1d1b` | `#ecebe6` | Text, primary icons, the primary filled button |
| `--mute` | `#7c7a74` | `#8d8b85` | Secondary text, captions, inactive icons |
| `--land` | `#cfcdc7` | `#3d3d3b` | Grille dots, idle LED, inactive tour dots |
| `--dot` | `#262624` | `#d8d6d0` | Station dots, the dots of tag covers |
| `--sunk` | `#f2f1ed` | `#242424` | Recessed surfaces: inputs, secondary buttons, segmented controls |
| `--line` | `#cfccc4` | `#2e2e2c` | Hairline dividers |
| `--key` / `--keyhi` | `#2a2a28` / `#4a4a47` | `#3a3a38` / `#565653` | Physical "key" buttons (radial gradient) |
| `--or` | `#ef5a1f` | `#ef5a1f` | **The accent.** The needle, the playing state, the selected value, saved, focus, the primary action |

Derived values used inline: hover `light-dark(#e9e7e1,#2c2c2c)` on sunk buttons and `light-dark(#f4f3ef,#222)` on rows; selected row `light-dark(#fdf1ea,#2a201b)`; pressed orange `#e0501a`; text on orange is always `#fff`.

**The orange rule:** orange means *the one thing that's live or chosen right now*: the needle, the playing station or tag, a set filter value (in Browse, the chip you're on, filled, and the picked tags, tinted), a saved check, the focus ring, the single primary call to action (Next/Start listening, the sync buttons). Never use it for decoration, and never show two competing orange calls to action on one screen. Two exceptions: the dot on a station's cover is orange, as the station in the ring is on the map, and so is the *New* tag on Browse (`.vnew`), until Browse is opened once.

### Typography

Use Inter Tight only, with `-webkit-font-smoothing: antialiased`. Sizes are few and deliberate:

| Use | Size / weight | Notes |
| --- | --- | --- |
| Station name | 26px / 500 (21px under 640px) | line-height 1.15, tracking −0.015em, ellipsis |
| Wordmark, sheet titles | 20px / 600 | tracking −0.01em |
| Tour title | 18px / 600 | |
| Body, rows, inputs | 16px / 400–500 | inputs stay at 16px so iOS doesn't zoom |
| Buttons | 14–15px / 500 (primary 600) | |
| Meta, captions, section labels | 13–14px | `--mute` |

Use `font-variant-numeric: tabular-nums` for counts.

### Shape, spacing and elevation

- **Radii:** fully round for circular buttons and pills (`border-radius: 50%` or half the height). Inputs and segmented items 12–14px, rows 12px, menus/sheets/cards/deck 20px, tour spotlight 16px.
- **Hit targets:** at least 44px (`.qplay`, `.sbtn` are 44, `.pbtn` 48, main play 60, rows ≥ 56, menu items 52, primary buttons 48). Header buttons are 36–40px but sit in padded groups.
- **Content width:** player `max-width: 960px`, sheet content ≈ 640px, Browse the full width of its area (search, headings and lists alike). Gutters are `max(4vw,16px)` and never under 16px.
- **Elevation:** almost flat. Use shadows only for things that float. Sheets and menus use `0 18px 50px rgba(0,0,0,.18–.25)`, the deck `0 -10px 24px rgba(0,0,0,.06)`, segmented "on" items `0 1px 3px rgba(0,0,0,.12)`. Scrims are `rgba(0,0,0,.18)` (`.08` on desktop), the tour veil is `.52`, and an announcement's `.8`.
- **Scrollbars:** none of the browser's. With a mouse or trackpad, one 4px mark in `--mute` (`.sbar`, `showBar()`) lies over the edge of whatever is being scrolled and fades 0.7 s after it stops. It takes no room, and lists that move by themselves don't show it. A new scrolling area goes in the rule under `.sbar`. The design-system page keeps a thin bar of its own.
- **Icons:** inline SVG, 24×24 viewBox, `stroke: currentColor`, stroke width 2, round caps and joins, mostly unfilled. **Save** is always a plus in a ring that turns into an orange disc with a white check when saved. **Star** is only for songs: an outline that fills with orange. The *tune* icon is a row of bars with one tall needle, the same idea as the logo. A row's trailing arrow is an icon too, from `chev()`: a chevron to go deeper, an up-right arrow for links that open outside. Never use a text arrow (`›`, `↗`), which some phones draw as an emoji.

### Components (class → role)

`.views` segmented Map/Browse, with `.vnew` the *New* tag · `.fbtn` round-square header button · `.readout` name + meta · `.led` status light · `.sbtn`/`.sv` save · `.qplay` play beside the name · `.band` tuning-scale canvas (`role="slider"`) · `.scope` what's tuned, a pill under the scale that clears on a tap · `.pill.pk` a picked tag, orange on the selected row's tint, with its × · `.device.slim` the panel in Browse, and under Settings on phones: the readout, save and play in one bar under the handle (96px on phones, with 28px below it to clear the home gesture; 84px wider) · `.dgrip` handle · `.pcol` on the body, the player as a column (`--cw`, 380px or wider), with `.cgrip` its edge to drag, `.dial` the scale's place under the map and `.pcover` the station's cover · `.dart` the song's cover above the deck's controls, and `.sart` the small one beside the name whenever the big one isn't showing · `.deck`/`.pbtn` player controls (`.main`; `.lock` on the map and `.rand` in Browse share the left spot; `.list` on the right, grey while open so orange stays with the lock), and `.dlist`, the deck's last stop (`deckStops()`, `setLevel()`): the scale's stations as `.row`s in scale order (west to east on the map, by genre in Browse with nothing tuned), above the controls and up to the header (`deckList()`, `nearList()`, `markDeckList()`, `deckPick()`). With nothing tuned the rows hold still while the map moves · `.sheet` (`.shead`, `.htitle`, `.hbtn`, `.results`, `.row`, `.frow`, `.sec`, `.hint`, `.empty`, `.seg`) · `.pill` a chip · `.tune.sbig` the sheet's big orange button · `.sxfer` the Sync intro: a laptop sends a wave across grille dots to a phone, whose scale lights up as it lands, then the phone sends it back (`sxferArt()`); once sync is on it draws this device sending to the one it last synced with (`sxferPair()`), above the QR code while pairing · `.menu`/`.mitem` bottom action menu · `.toast` · `.onb` first-run onboarding (`.otop`, `.obody`, `.ogrp`, `.chips` of 44px `.pill`s with `aria-pressed`, `.osum`, `.ofoot`) · `.tour` (`.tspot`, `.tcard`, `.tdots`, `.tbtn`, `.go`, `.sk`) · `.ann` an announcement (`.amark` the mark, `.acard`, two `.ashelf`s of covers around `.atext`, `.ax` Close under the card) · `.news` what's new (`.nveil`, `.ncard`, `.nhead`, `.nbody`, `.ntop` the announcement, `.nclip` the clip, `.nrel` the releases, an `article` each with its `.nshot` picture and a `.nkind` row for new, better and fixed) · `.thome` Browse (`.htop` holding a `.qbox` with its `.qi` search icon, `#bq`, its `#bx` × and `#bc` Cancel, and `.hchips` of `.pill`s, `.hbody`, `.tiles`/`.tile`, `.hsec` heading, `.shelf` or `.hgrid` of `.hcard`s, `.feat` the big card, `.rise` the Trending band across the page on the sunk surface (`.rtop` title and `.rgo` round ink arrow, `.rsub` the line under it, `.plays` a count beside the one before; one band a page, or none stands out), `.two` a pair side by side on wide screens, `.rare` a little-played station (`.rhd` around it with the heading, `.fbar` with `.rnext` *Another* and play), `.msg` the song you heard over rows of stations like it, `.mix` a card with its name on a strip across the cover, `.edit` a theme (`.ebody` its words and covers), `.gch` chips over a list they change, `.cvr` a cover with its `.cst` disc, `.now` the tuned one; in a heading, `.hall` *Show all* follows the title with the arrows on the right, and under 900px, without arrows, it sits at the right edge).

**Reuse these before adding new ones.** Everything in the sheet is a `.row`. A new list should be built from rows, not new markup.

### Motion

- **Standard easing:** `cubic-bezier(.2,.8,.2,1)` (fast out, soft settle). For a pop or overshoot use `cubic-bezier(.2,.8,.2,1.4)`.
- **Durations:** micro 0.15–0.2 s · panels, menus and deck 0.28–0.34 s · tour moves 0.4 s · entrances 0.7–0.9 s.
- **Signature moments:** the station name rises in letter by letter (staggered `chIn`); when the line under it is cut off, it slides to its end and back, once for each text (`slip()`, `.mclip`, skipped with reduced motion); saving bursts orange dots out of the button; orange bars pop up on the cover of the tag you tune and move while it plays; play sends two rings out through the map grille from the station, measured on screen so they stay round and fading within about half the screen's reach, and pause draws one back in: while it runs the grille is drawn dot by dot (`waveDots()`), so dots bunch up at each crest, swell and take a hint of orange, then settle. Each ripple eases in and out so the grille never jumps, and on touch screens every other ocean dot fades out for the duration (`sendWave()`, skipped with reduced motion); on the Sync screen a wave of orange dots runs from a laptop to a phone and back, each lighting up its scale as it lands (`.sxfer`); the play button gives and springs back when pressed, while its icon just swaps (`playPop()`, skipped with reduced motion); the settings cog turns 120°; the scale rises under the pointer; while it's held the name sinks out of its way and save and play shrink into their own centres, and on letting go they come back one after the other, the buttons with a small pop (`.inner.held`, `.inner.resurf`, `setFocus()`); the play button beside the name shrinks away as the deck comes up, following the finger, and save slides into its place (`--dp`); a return visit fades in a small globe that turns to where you left off as it zooms in, with the controls rising in on the way (`homeIn()`); going from Browse to the map, it fades in from a little further out and settles at the zoom you left (`arriveMap()`, only a short fade with reduced motion).
- **`prefers-reduced-motion: reduce` must be honoured** for every new animation. Remove the movement and keep at most a short fade. Each existing animation has its own `@media` block, so follow that pattern.

### Layout and platform

- Breakpoints: **≤ 460px** hides the brand status line; **≤ 640px** uses a smaller name, a shorter scale and a deeper `--foot` (44px) so swipes clear the home gesture, with the `.scope` pill sitting inside it; **≥ 900px** turns the sheet into a right-hand panel; **≥ 1100px** (and 560px tall) turns the player into a column (§4 *The column*).
- Use `100dvh` with a `100vh` fallback, and `env(safe-area-inset-*)` at the top and bottom.
- The theme is set in `<head>`, before the first paint (`applyTheme()`), because an installed iOS app draws its own status bar as the page starts, and that bar follows the phone rather than the page. A dark Welle adds `apple-mobile-web-app-status-bar-style: black`; a light one has no such tag. Keep `theme_color` out of the manifest: it can't follow the theme.
- iOS: the `.edge` strip and the `gone` (removed from layout) state of the closed sheet and scrim exist to stop the status-bar blur and haze. **Don't remove them**, and don't add other fixed elements at the top of the page.

---

## 6. Accessibility

- `<html lang="en">`. Focus rings are `outline: 2px solid var(--or); outline-offset: 3px` (`:focus-visible` only).
- The scale is `role="slider"` with a live `aria-valuetext`. The readout is `aria-live="polite"`. Dialogs (`.sheet`, tour card) use `role="dialog"` and toggle `aria-hidden`/`aria-expanded`. Toggles use `aria-pressed`.
- Decorative SVGs get `aria-hidden="true"`. The animated station name keeps a screen-reader copy (`.sr`).
- Every action reachable by a gesture must also be reachable by keyboard and by a visible control.

---

## 7. State (`localStorage`, prefix `welle.`)

Read and write only through `store.get(key, default)` and `store.set(key, value)`. Both use JSON and are wrapped in `try`, so the app must still work when storage is unavailable.

| Key | Holds |
| --- | --- |
| `saved` | My stations |
| `sels` | Saved filters |
| `hidden` | Hidden stations |
| `htags` | Hidden tags |
| `names` | Custom station names |
| `songs` | Songs heard, newest first: `{a: artist, b: title, s: station id, n: station name, t: time, c: cover id, g: Deezer's genre number, if known, f: 1 when starred}`. In live sync, not in the one-time copy |
| `recent` | Recent searches |
| `colw` | The width chosen for the player's column, in px. Never synced |
| `tagTab` | The chip chosen in Browse |
| `lately` | The last 8 tags tuned from Browse, newest first. Never synced |
| `taste` | What Browse has learned: `{t: {'facet\|value': [points, when]}, h: {station id: minutes heard}, o: [kinds picked in onboarding]}`, at most 300 of each. Never synced |
| `played` | The last 30 stations heard for 20 s or more, newest first: what `savedOf()` keeps, and `t`, when. Cleared with `taste` by *Start suggestions over*. Never synced |
| `theme` | `auto` / `light` / `dark` |
| `mode`, `view` | Map (`map`) or Browse (`tags`), and the last view |
| `browsed` | Whether Browse has been opened since the *New* tag came; it hides the tag. Never synced |
| `deck`, `deckSeen` | Deck state and whether it has peeked once |
| `toured` | Whether the tour has been shown |
| `news` | The number of the last announcement seen |
| `onboarded` | Whether onboarding has been shown (it's also skipped when `toured` is set, so people from before it never see it) |
| `sync` | Live sync: `{code, dev}`, or `null` when off. The code is the key to the group: it never goes to GA or a server |
| `counted` | The stations already counted today: `{d: day, s: [station ids]}`. Never synced |
| `moved` | The move from Netlify (§10): on the old address this device's id, on the new one the id whose things it has taken in |
| `syncBase`, `syncVer` | Live sync: the last doc this device saw (the base of the three-way merge) and its server version |

When you add a key, keep the prefix and add it to this table. Never break the shape of an existing key without migrating it, because users' saved stations live there.

**The station list** is kept apart, in Cache Storage (cache `welle`, entry `stations-v2`: `{t, all, list}`, the stations as `fromApi()` and `settle()` make them, about 5 MB), because it's too big for `localStorage`. `loadStations()` starts from it when it's under a week old (`SAGE`) and, when it's over a day old (`FRESH`) or incomplete (`all` is false), fetches a fresh copy 6 s later for the next visit (`fetchRest()`, `keepStations()`). A first visit starts on the stations with coordinates (`fetchAll()`) and fetches the rest in the background, because they are 7 MB more. Stations without coordinates settle near a place that already has a station, in their state or else their country (the id picks which, so they don't pile up in the middle), and keep their place from one list to the next; they're left out of Nearby and Near you, since their distance isn't real; older or missing, it waits for the network, and if the network fails it still uses the kept list before falling back to sample stations. `stations_loaded` says which (`source: device|network`). If `fromApi()`'s shape changes, bump the entry's name so old lists aren't read. Saved stations missing from the list stand in with what `welle.saved` holds (`thin`) and get their tags from `fetchStations()` 5 s later; other stations found by a catalogue search last until the page closes.

---

## 8. Analytics

- Use `track(name, params)` only (it no-ops safely). `stP(station)` gives standard station params. Listening time goes through `listenStart`/`listenStop`.
- Event names are `snake_case` with object first and verb second: `station_save`, `filter_tune`, `tour_step`.
- **Every new user-facing interaction gets an event**, and `README.md` → *Analytics* must list it.
- Send no personal data. IP anonymisation is on. Don't add other trackers.

---

## 9. Engineering rules for agents

1. **Keep it a single static file.** No bundlers, frameworks, TypeScript, npm or new files for code. The one exception is the optional workers in `sync/`, `now/` and `plays/`, each a single dependency-free file. A new third-party script needs a strong reason, must be pinned to an exact version and must load from cdnjs or jsDelivr.
   The iOS app in `ios/` is the other exception: it is native Swift with no third-party packages. Keep its tokens, copy and interaction in step with this guide, and when you change one app's behaviour, note in `ios/README.md` whether the other still needs the change.

   **The iOS app must build on Xcode 15.2** (Swift 5.9, the iOS 17.2 SDK), the version it's installed on a phone with. Newer Xcodes accept code that this one refuses, so:
   - Mark every `View`, `ViewModifier` and `App` struct `@MainActor`: only the newer SDKs do it for you.
   - Use nothing that arrived with Xcode 15.3 or later, even if it runs on iOS 17: no `onGeometryChange` (put a `GeometryReader` in the background), `@Entry`, `@Previewable` or `nonisolated(unsafe)`. `#available` doesn't help, since the SDK doesn't know the names.
   - In a `Task` inside a `[weak self]` callback, capture it again: `Task { @MainActor [weak self] in … }`.
   - Keep expressions short. Split long `map`/`filter`/`sorted` chains of tuples, and sums that mix `CGFloat` and `Double`, into steps with their own `let`.
   - Keep `compatibilityVersion = "Xcode 15.0"` and `objectVersion = 60` in `project.pbxproj`. Without the first, Xcode 15.2 crashes when the project's settings open.
2. **Match the existing code style:** compact ES2020+, short names, `$()` for `getElementById`, terse one-line functions, sections marked with `/* ---------- name ---------- */`. Use the same terse style in CSS. Don't reformat or prettify the file, because that makes diffs useless.
3. **Respect HTTPS rules:** when hosted over HTTPS only `https` streams are kept. Streams can fail, so handle `stream_error` gracefully and never block the UI.
4. **Keep fallbacks working:** `#demo` mode, `LANDLITE`, missing storage and missing Web Audio must all still run.
5. **Test on both sizes and both themes.** Serve the folder (`python3 -m http.server`) and check at 390×800 (phone) and 1280×800 (desktop), light and dark, plus `#demo`. Playwright and Chromium work well for screenshots, and `desk*.png`/`phone*.png` show the expected look. Open `/system.html` to see every token and component in both themes at once.
6. **Check before you finish:** no console errors; keyboard shortcuts still work; reduced motion is honoured; tap targets are ≥ 44px; there is no horizontal scroll on phones; the iOS top-edge fix is intact.
7. **Docs travel with code:** user-visible changes update `README.md` (features, keys, analytics). Changes to tokens, components, copy rules, storage keys or architecture update this file **and `system.html`**. That page's components use the app's CSS automatically, but its markup, its token list (`TOKENS`), its `sfx` copy and its fallback `:root` tokens are hand-kept copies. Keep the Settings link to it working.
8. **Commits** are short, sentence-case and describe the user-visible outcome, as in the existing history: "Show a toast when the scale locks: browse while listening".

### Before adding a feature, ask

- Does it serve the one control, or compete with it?
- Can it be a row in the sheet, an item in an existing menu, or a toast, rather than new UI?
- Does it work by touch, mouse and keyboard, in light and dark, with reduced motion?
- Is it reversible without a confirm dialog?
- Is orange still only used for the one live or chosen thing?

---

### Releases

Versions follow semantic versioning, as semantic-release does it, but by hand, since there's no build step. Every merged PR that people can notice is a release: add it to the top of `RELEASES` in `index.html` in the same PR.

- **Something new** raises the minor number (2.1.0 → 2.2.0).
- **Better or fixed only** raises the patch number (2.1.0 → 2.1.1).
- **Replacing or removing something people know** raises the major number (2.1.0 → 3.0.0).
- Docs, tests, analytics and the workers' insides aren't releases, and neither are fixes to What's new itself: several in a row read as noise, so fold them into the entry that's there.

Write for listeners, by §3: a short title for the release and one short line per change, not the PR's title. Every release gets a picture: a scene in `SCENE` (`demo/news/shots.js`), then `node demo/news/shots.js media <version>` writes `media/new-<version>-<light|dark>.webp` at 780×600, and for a clip `-clip.webp` and `.mp4`. Make it a still that shows the change at its best moment. Clips are only for the big releases (a new part of Welle, not a refinement), six or so in the whole list, because a page full of them crashed on phones: mark one with `*` before its description in `RELEASES`, and only then does the recorder write a clip. All share the look of the Browse clip: a soft backdrop, the piece of the interface that matters on top as a card, the arrow with its ring, and a zoom where it helps to see. Show one thing in each, and only as much of the screen as it needs. It films the real app first and puts it on that stage after (`scene()`, `camera()`), with analytics blocked and made-up record covers (`sleeve()`); keep real ones and pairing codes out of the pictures. Adding a release doesn't raise `NEWS`, so it interrupts nobody. Versions up to 2.0.1 were put together from the PRs, a day at a time.

---

## 10. Deployment and operations

- **The site** is `https://welleradio.app`: the `welle-world-radio` worker on Cloudflare, static files only, set up in `wrangler.toml`. Cloudflare deploys `main` on its own with `npx wrangler deploy`; the build command in its settings must stay empty, since there's no `package.json`. To confirm, fetch the page and look for your change, e.g. `curl -s https://welleradio.app/ | grep SYNC_API`. Its `workers.dev` copy and preview addresses are off, because stations are kept per address. If a merge doesn't show up, look for Cloudflare's check on the commit: without one, its GitHub app has lost the repo, and the build has to be started by hand. `/system.html` answers with a redirect to `/system`.
- **The old address**, `https://welle-radio.netlify.app`, still deploys `main` from Netlify, and has to: `localStorage` belongs to an address, so a redirect rule there would leave everyone's stations behind. Instead the first script in `<head>` sends people on with everything under `welle.` after `#move=`, and the new address adds it to what it has, once per device (`welle.moved`), and only when the referrer is the old address. Apps installed from Netlify stay there, though the links they make point at the new address (`SITE`), so keep it running and keep it in every `ALLOW_ORIGIN`.
- **The sync worker** is `welle-sync` on the owner's Cloudflare account (free plan), at `https://welle-sync.carlosmarchinfo.workers.dev`. `ALLOW_ORIGIN` in `sync/wrangler.toml` lets only `https://welleradio.app` and the old address call it. It uses no zone or custom domain.
- **Merging doesn't deploy the worker.** After changing `sync/`, run `npx wrangler deploy` in `sync/` yourself. Deploy the worker before merging app code that depends on it, and keep its API (`GET`/`POST`/`DELETE /v1/<id>`, `{v,d}`, `{gone:true}`) backward compatible: installed apps keep running old code.
- **The song worker** is `welle-now` on the same account, deployed the same way from `now/`, with the same `ALLOW_ORIGIN` rule, plus `app://radio.welle.app` for the iOS app. All three workers share the free plan's 100,000 requests a day; one listener asks about 120 times an hour. To try it locally, run `npx wrangler dev --var ALLOW_ORIGIN:*` in `now/` and set `window.NOW_API` before the page loads.
- **The play counter** is `welle-plays` on the same account, deployed the same way from `plays/`, with the same `ALLOW_ORIGIN` as the song worker. Tests against the live site add real plays, so set `window.PLAYS_API=''` or block it in them.
- **Cloudflare access from a cloud session:** the API token is a network secret on the session's environment for `api.cloudflare.com`, and the proxy adds it to every request. Wrangler still wants a variable, so run it with a placeholder: `CLOUDFLARE_API_TOKEN=proxy-injected npx wrangler deploy`. Check access first with `curl -s https://api.cloudflare.com/client/v4/user/tokens/verify`. The token comes from the *Edit Cloudflare Workers* template with the zone policy removed. Never put a token in the repo or the chat.
- **Testing sync locally:** the live worker refuses other origins, so run `npx wrangler dev --var ALLOW_ORIGIN:*` in `sync/` and set `window.SYNC_API='http://127.0.0.1:8787'` before the page loads (a Playwright `addInitScript`). Its local state lives in `sync/.wrangler/`, which is ignored.
- **Testing against the live worker:** open `https://welleradio.app/` in Playwright and answer its requests from the local files with `context.route()`, so the page has the real origin and CORS behaves as in production. Use two contexts (one with an iPhone user agent) to pair, then check that adds, removals, simultaneous edits, Start over and Stop syncing reach the other device.
- **Driving a sync test:** the app's script sits in a block, so its functions aren't on `window`; drive it like a person. Arrow keys tune, `S` saves and `H` hides; pair with `#pair=<code>` read from `welle.sync` in `localStorage`. Wait past the 1.5 s write debounce (and the 5 s hold after joining), then make the other device pull now by dispatching `visibilitychange` on `document`. Read the result from `welle.saved` and the toast text (`#toast.show`). Each incoming change should show one toast saying what came in (`said()`).
- **Git:** work on a branch, open a PR and squash-merge it. Don't force-push; if a branch was already squash-merged, merge its old history in with `git merge -s ours` instead.
