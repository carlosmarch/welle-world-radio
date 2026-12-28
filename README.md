# Welle — world radio

A minimal web radio built on a map. Thousands of live stations, one control: a tuning scale in the spirit of Braun radios.

*Welle* (German for "wave", pronounced **VEL-uh**) is a Braun radio reduced to its tuning scale. You see the world through its speaker grille: a dotted map of stations, one long scale of bars and a single orange needle. It has no accounts or ads. It's one static page, and what you save stays in your browser, unless you turn on sync, which keeps it encrypted so only your devices can read it.

**[Listen at welle-radio.netlify.app](https://welle-radio.netlify.app/)** · [Case study](https://carlosmarch.es/playground/welle) · [Design system](https://welle-radio.netlify.app/system.html)

![The Welle brand: the app icon, a short orange needle over a row of ticks that fade towards the edges; the favicon on a light and a dark tab; five colours (Body #FFFFFF, Land #CFCDC7, Ink #1D1D1B, Night #161616 and Signal #EF5A1F); Inter Tight in four sizes; and the readout and scale in light and dark](media/brand.webp)

> **Working on Welle, or an AI agent?** Read [`AGENTS.md`](AGENTS.md) first. It covers the product, brand, language, interaction model, design system and engineering rules.

## A look around

<table>
<tr>
<td width="50%"><img src="media/welle-hero.webp" alt="Jazz Radio in Lyon on the map of Europe, with its name, a saved check, pause and the tuning scale with its orange needle"><br><b>One dial.</b> Every station is a bar on the scale, west to east, and the map moves with it.</td>
<td width="50%"><img src="media/welle-filter.webp" alt="Browse with Rock and Germany picked: both sit first in the chips with a × each, their covers carry the orange needle, and every other cover says how many stations it would leave"><br><b>Mix tags by tapping.</b> Rock, then Germany: rock from Germany.</td>
</tr>
<tr>
<td><img src="media/welle-globe.webp" alt="The map zoomed out into a globe of grille dots facing the Americas, with an orange ring on a station in Mexico and the scale below"><br><b>A globe.</b> Zoom out and the map curves into a globe that spins with the dial.</td>
<td><img src="media/welle-lock.webp" alt="The open deck while locked: a padlock on the needle, Needle on Radio Swiss Jazz under Jazz Radio, and the orange lock button reading Tune with a play badge"><br><b>Lock.</b> Keep what's playing while the needle browses; Tune switches.</td>
</tr>
<tr>
<td><img src="media/welle-tags.webp" alt="Browse: tiles, a card for more music like what is playing, and shelves of covers drawn in the speaker grille"><br><b>Browse.</b> The same stations by what they play, each tag with its own cover.</td>
<td><img src="media/welle-sync.webp" alt="My stations with four saved jazz stations, the Sync device list with a Mac and an iPhone, and the toast FIP added on your iPhone with Undo"><br><b>Sync.</b> Your stations on every device, encrypted, with no account.</td>
</tr>
</table>

On a phone:

<table>
<tr>
<td width="33%"><img src="media/phone-tour.webp" alt="The first-visit tour on a phone: the scale cut out of a dark veil and the card Tune with the scale, with Skip and Next"></td>
<td width="33%"><img src="media/phone-deck.webp" alt="The player deck on a phone: Random, previous, pause, next and Lock above Radio Transdutor in São Paulo, saved, with the toast Added to My stations · Undo"></td>
<td width="33%"><img src="media/phone-filter.webp" alt="Rock and Germany picked on a phone: both first in the chips, the needle on Germany among the countries, and one slim bar with the station playing"></td>
</tr>
<tr>
<td><img src="media/phone-tags.webp" alt="Browse at night: tiles and shelves of covers drawn in the speaker grille"></td>
<td><img src="media/phone-share.webp" alt="The station menu for SOUND UP STATION NFRS in Osaka: Add to My stations, Share, Rename and Hide this station"></td>
<td><img src="media/phone-sync-devices.webp" alt="The Sync screen on an iPhone: Devices · 2, iPhone (this device) and Mac, then Add a device, Stop syncing on this device and Start over"></td>
</tr>
</table>

On a laptop, and on the lock screen:

<table>
<tr>
<td width="72%"><img src="media/desktop-globe.webp" alt="Welle on a laptop zoomed out to the globe, Europe in the middle, Studio Uno Abruzzo in Italy playing and the long tuning scale below"></td>
<td width="28%"><img src="media/phone-lockscreen.webp" alt="An iPhone lock screen with Welle's player: the icon, KEXP in Washington, pause, previous and next"></td>
</tr>
</table>

The shots at the top are rebuilt from the interface for the site (`demo/demo.html`), with the map and globe taken from the running app, except Tags, which is a screenshot; the rest are screenshots from the [case study](https://carlosmarch.es/playground/welle), which also has the videos, with sound.

## How it works

- **Three quick taps to start.** The very first time, before the tour, Welle asks what you like to hear (genres), how it should feel (mood or decade) and from where (language or country). Each step is a row of chips with station counts that narrow as you pick, **More…** opens the full searchable list, and **Skip** is always there. The last step sums up your filter; **Tune N stations** saves it to My stations as a saved filter and tunes the scale to it. Shown once, and not to anyone who arrives from a shared link.
- **A short tour on your first visit.** Once the stations load, a spotlight walks through the scale, the map, Map/Browse, play and save, and the player handle. On the first two steps the scale, then the map, sways a little each way to show the move, and settles back on the station it started from. `→`/`←` step through it and `Esc` skips. The last button, **Start listening**, turns the sound on. It shows once; **Take the tour** in Settings plays it again.
- **Starts at once.** The station list stays on your device, so a return visit starts in a moment instead of downloading it again (the needle still searches for a signal for a beat first), and once a day a fresh copy loads quietly in the background for next time. If Radio Browser is down, it still starts from the list it kept.
- **The way home.** Every visit after that is one move: as the loader fades, a small globe fades in already turning west to east, zooms in to your last station as it turns, and the controls rise in on the way down. A shared link lands on its station the same way. Touch the map or the scale, or press a key, and it stops where it is. It stays quiet until you play, and it's left out with reduced motion.
- **What's new.** After an update worth knowing about, a sheet rises almost to the top of the screen, once, when you're back on your station. It shows how it works with Welle's own covers and real station counts. **Open Browse** takes you there; **Not now**, ×, `Esc`, a tap outside or a swipe down puts it away. It waits while you're tuning, and leaves out first visits and shared links. **What's new** in Settings opens it again.
- **Tune with the scale.** Every station in view is a vertical bar, ordered west to east. Drag, flick, tap a bar, scroll, or use the arrow keys. The map glides along, and the bars grow while you hold them for finer control. Let go and the name, save and play come back in turn.
- **Or drag the map.** The station closest to the centre tunes in. The map and the scale move as one: as you drag, the scale slides under the needle with a tick for each bar it passes, and when you let go both settle on the station, or on the nearest one if you stopped between stations. With a filter tuned, only its stations tune in; the faded dots are just scenery. **Tap a dot** (or click it) and the needle sweeps along the scale to it, ticking past each bar with the chord between stations, while the map glides it under the ring; with Lock on, only the needle moves.
- **Zoom out for the globe.** Pinch or scroll out and the map curves into a globe, still seen through the same grille and shaded toward its edge. Drag it to spin it, or tune the scale and it turns west to east under the needle. It has no edges: keep going east past the Pacific and you come round to the Americas. Zoom back in and it lies flat again.
- **Play sends a wave.** The button springs under your finger. When you play, two rings ripple out from the station through the map's grille and fade out close to it: the dots bunch up and swell as each crest passes, with a touch of orange, then settle back into place. When you pause, the wave draws back into the station and fades. It works on the globe and the flat map, and it's left out with reduced motion.
- **Map or Browse.** The switch in the top-right corner (or `V`) swaps the map for a page to browse. Search is on top: it finds tags and stations, here and in all of Radio Browser, and a tap on a tag tunes the scale to it. The chips below it open **My stations**, **Songs** and **Stations** (Popular, Trending, Nearby and Near you) as lists, each with a button that plays the whole list, and one kind of tag in full. On **All**, quick tiles hold My stations, what you tuned lately and your saved filters; below them come one suggestion (*More like Jazz*), the popular and the trending stations, each on a cover that shows where it is, what's on the air in the country you're hearing, and a shelf each for moods, genres, decades, countries, languages and topics. Every cover is drawn in the speaker grille from what the tag is: a country is its own map with its stations lit, a decade its numerals, a language one of its letters, a mood a slow or a fast wave. Tap a cover to tune to it, worldwide, and the orange needle stands on it; tap it again to let it go. Long-press (or right-click) to save, share or hide it. At the bottom, one slim bar shows what's playing, with ⊕ and play; tap the name to go back to the map. The scale, the player controls and Lock live on the map.
- **Between stations** a soft synthetic chord plays instead of static and fades as you land.
- **The song.** When a station says what it's playing, the line under its name reads *Artist – Title*, and so do the mini player, the lock screen and headphones. Many stations don't send it, and slogans and ad markers are left out; then the line shows the place, as before. To read it, a small service is told which station is playing, every half minute and only while it plays. It stores and logs nothing.
- **Covers.** When the song's cover can be found, it shows above the controls when you slide the handle up, beside the song in **Songs**, and on the lock screen. The song service looks it up on Deezer by artist and title, without saying who or which station is asking; your device then loads the picture from Deezer's image server. No match, no cover. Tap the cover above the controls to find the song on Spotify or Deezer, or see the songs you've heard.
- **Browse learns what you like.** What you listen to, save, tap and pick from a search shapes the page. **For you** suggests stations that share those tags and that you haven't saved or heard much, the quick tiles fill up with your tags, *More like …* turns daily between your top genres, and each shelf starts with your favourites. Newer habits count for more: the weight of old ones halves every month. It's worked out in the browser and stays there: not synced, not in links, not in analytics. **Start suggestions over** in Settings clears it.
- **Songs you've heard.** The **Songs** chip beside My stations in Browse keeps every song you hear for 20 seconds or more, by day, with the one playing on top. Tap one to find it on Spotify or Deezer, tune its station, copy it or remove it; ⋯ copies or clears the lot, and the search box looks through songs, artists and stations. **Songs heard** in the station menu opens it. It holds the last 500, only on this device: they aren't synced or sent to analytics. Stations that don't say what they play leave gaps.
- **Play / pause** sits beside the station name, always in reach.
- **Player controls.** Slide the handle at the top of the bottom panel up (or tap it, or swipe up on the station name) for **previous · play/pause · next**, plus **Random** on the left and **Lock** on the right. Random spins the dial: the needle sweeps along the scale to a station anywhere in the world, ticking with the chord between stations, while the map travels there. The first time something plays, the panel peeks up once to show it's there.
- **A list of what's tuned.** With a filter tuned, the handle has two more stops: the first tap or slide shows the controls, the second adds the filter's stations in scale order above them, and the third opens that list to full height; a tap there, or sliding back down one stop at a time, closes it. Tap a station to tune it: the panel and the filter stay, so the next station is one tap away, and the row playing is marked in orange. Long-press (or right-click) a station there to tune it and open its menu: save, share, rename or hide.
- **Lock the station to browse.** With Lock on, what's playing stays put while you drag the scale or the map: a small padlock tops the needle and the line under the name says where it is (*Needle on …*). Once the needle is on another station, a small play badge appears on the lock and its label reads **Tune**: tap it (or press `L`/`Enter`, or tap the bar under the needle) to switch and unlock. `Esc` sends the needle back to what's playing. While locked, the handle turns orange. Previous, next and random always change station.
- **Save with the ⊕ beside the station name.** Once saved it turns into an orange circle with a check; tap it again to remove. The same plus/check icon marks saving everywhere else: station menus, tag menus, the chips in Browse and saved stations in lists.
- **Tap the station name** to pause. **Long-press it** for station options: add to My stations, share it, rename it, or hide it. When a song is showing, **Find song on Spotify** and **Find song on Deezer** search for it there. Hidden stations can be brought back in Settings.
- **Share** a station from its menu (or press `C`): the link opens Welle on that station, inside the filter you're tuned to. Saved filters share the same way from their menu, and Settings → Share has **Share this station** and **Share Welle** (a link to the radio itself). On phones it opens the share sheet; on desktop it copies the link. The address bar always holds the link to what you're tuned to, so the browser's own share button and reload keep the station too. A shared station opens even if it isn't among the stations your friend's Welle loaded, and a first visit from a shared link starts on the station rather than the tour. Nothing personal goes in the link: My stations and your custom names stay in your browser.
- **Keep devices in sync.** Settings → Sync → **Keep devices in sync** keeps My stations, saved filters, custom names and hidden stations and tags the same on your phone and computer, with no account. The Sync screen opens on a laptop sending a wave across the grille to a phone, whose scale lights up as it lands, and back again; once sync is on it shows your own devices, this one sending to the last one it synced with. **Turn on sync**, then scan the QR code with your other device's camera or send it the pairing link; it joins with a toast (*Synced with your iPhone · 12 stations added*) and Undo. From then on a save, removal, rename or hide on one device shows up on the others within a minute while Welle is open, or as soon as you come back to it, and a quiet toast says what came in: one change by name (*Radio X added on your iPhone*, *Hidden Jazz on your Mac*, *Renamed to Radio X on your iPhone*), several summed up (*Synced from your iPhone · 2 stations added · 1 hidden*). The Sync screen lists your devices and when each was last seen. Under ⋯ at the top, **Stop syncing on this device** keeps your stations there and leaves the rest syncing (with Undo); **Start over** makes a new code, so a lost device stops syncing and the others pair again. Everything is encrypted in the browser with a key made from the code, which only travels inside the pairing link after the `#`: the sync service stores scrambled data under a hash of the code and can't read it. Light or dark and the view stay per device. Live sync needs a sync service (see *Run it*); without one Welle offers only the one-time copy below.
- **Send a one-time copy.** Settings → Sync → **Send a one-time copy** (or **Send to another device** when live sync isn't set up) opens a screen with a QR code and a link that carry My stations, saved filters, custom names and hidden stations and tags, with a checklist below of exactly what goes. Scan the code with the other device's camera, or send the link (phones open the share sheet; desktop copies it). Stations travel as ids only, so the code stays scannable up to around fifty stations; past that, send the link. Open it on the other device and it adds what's missing without overwriting anything, with Undo. The data rides after the `#`, so it never reaches a server, and the link is cleared from the address bar once it's read. Saved stations that device didn't load are looked up so they land on the scale too. On iPhone, a scanned code opens Safari, which keeps its own storage apart from an installed Welle: send the link and open it in the app instead.
- **Mix tags by tapping.** In Browse, tap *Rock* and it plays; tap *Germany* and you hear rock from Germany. A tag of another kind narrows what's tuned, one of the same kind takes its place (*Jazz* swaps *Rock*), and tapping a lit cover takes it out. If nothing plays the mix, Welle starts over with the tag you tapped. What you picked comes first in the chips, each with its **×**, and one **⊕** there saves the mix to My stations. Every cover says how many stations you'd get, and once you've picked a country its regions show up too. On the map the mix sits in a pill under the scale, `Rock · Germany · 67 ×`; tap it to clear.
- **All of its stations.** A tag starts on the stations already loaded; if they don't fill the scale, the rest of its matches come in from Radio Browser a moment later, so small places and rare genres get everything there is. Stations outside it fade on the map.
- **Search finds everything.** The search box sits at the top of Browse; `/` takes you there from anywhere. Typing "germ" offers *Germany* (country) and *German* (language), followed by matching stations. A moment later **More stations** adds matches from all of Radio Browser, not just the most-played ones Welle loads (your search text goes to Radio Browser for this). They still need a country and a stream that plays here, so they can go on the map. Names, tags and places count, and a country narrows the rest, as in "jazz brazil". Tap a tag to tune it, or a station to play it, even after a pause; the scale tunes to everything the search shows. Tap a station from further away and it joins the map; add it to My stations and it's there on every visit. While you're adding tags, the search finds tags to add. An empty box shows your recent searches. The × clears the text; **Cancel** (or `Esc`) leaves the search.
- **Lists you can play.** My stations, and Popular, Trending, Nearby and Near you under **Stations**, each have a play button that turns the scale into that list. My stations follows as you add or remove; the others hold the hundred stations the list showed, so the scale doesn't drift as you move. **Nearby** lists the stations closest to the one playing, or to the map centre. **Near you** starts with **Use my location**: allow it and the list is the stations closest to you. It only shows where the browser can give a location, which is only used in the browser to sort the list: it isn't saved, synced, shared or sent anywhere. Saved filters sit at the top of My stations: tap one to tune it, long-press it to share, edit or remove it. Long-press (or right-click) a station in any list for its menu: save, share, rename or hide it without tuning away.
- **Settings** opens from the cog: a full-height sheet that rises from below on phones, a panel on the right on desktop. On phones you can swipe it down to put it away, and one level in, swipe right to go back, as in an iPhone app. Because it covers the radio there, what's playing floats at its foot with ⊕ and play/pause; tap the name to go back to the radio. `Esc` goes back one level.
- **Uncheck a station in My stations** to remove it. Its row stays where it was, unchecked, so you can tick it straight back, and a toast (*Removed Radio X from My stations*, or *Removed 3 stations …*) stays up with **Undo** until you leave My stations; then the unchecked rows are gone.
- **Hide tags.** Long-press (or right-click) any cover in Browse and choose **Hide this tag**. Hidden tags and stations can be brought back in **Settings**, which also holds Appearance.
- **Trending** sits next to Popular under **Stations** in Browse: stations whose plays are rising.

Keyboard: `←` `→` tune · `space` pause · `L` lock the station · `Enter` tune to the needle while locked · `R` random station · `S` add to My stations · `C` share · `H` hide · `V` map/browse · `/` search · `T` light/dark · `Esc` close.

**Settings** (the cog) opens with who Welle is (*VEL-uh*, German for *wave*), then **Appearance** (Auto, Light or Dark; it follows your device by default), **Hidden** stations and tags (each opens its own screen with Show and Show all), **For you** (start the suggestions over), **Share** (this station, or Welle itself), **Sync** (keep your devices in sync, or send a one-time copy by QR code or link), **Help** (What's new, Take the tour, and Keyboard shortcuts on desktop, where each key on screen does what it says and presses down as you type it) and **About**: the [design system](system.html), the code on GitHub and the station data from Radio Browser.

## Data

Stations come from the free, open [Radio Browser](https://www.radio-browser.info/) directory (the ~8,000 most played stations with a location, plus up to 6,000 popular ones without). Stations without coordinates are placed near other stations in their state or country, their menu says *approximate place*, and Nearby and Near you leave them out. They load in the background, so they appear from your second visit. Christian stations are left out; one you had already added to My stations stays there. When a station has no tags, Welle reads them from its name where the name says what it plays (*Naxi Dance Radio*, *Baladas del Recuerdo*), so the filters and Tags find it too. Coastlines come from [Natural Earth](https://www.naturalearthdata.com/).

When hosted over HTTPS, only `https` streams are kept, because browsers block plain `http` audio on secure pages. Some streams may still be offline or refuse to play in a browser.

If the directory can't be reached, the app falls back to built-in sample stations with generated sound. Add `#demo` to the URL to force sample mode.

## Run it

It's a single static page with no build step.

- **Locally:** open `index.html` in a browser.
- **Deploy:** drag the folder onto [Netlify Drop](https://app.netlify.com/drop), or serve it from any static host (GitHub Pages works too).
- **Sync service (optional):** live sync needs the small Cloudflare Worker in `sync/`. From that folder run `npx wrangler deploy` (a free Cloudflare account is enough), then set `window.SYNC_API` near the top of `index.html` to the address it prints, such as `https://welle-sync.you.workers.dev`. Set `ALLOW_ORIGIN` in `sync/wrangler.toml` to your site's origin if you want to keep other sites off it. The live one runs at `https://welle-sync.carlosmarchinfo.workers.dev` and only answers `https://welle-radio.netlify.app`. To test locally, run `npx wrangler dev --var ALLOW_ORIGIN:*` in `sync/` and point `window.SYNC_API` at `http://127.0.0.1:8787`.
- **Song service (optional):** the song line needs the Cloudflare Worker in `now/`. Deploy it the same way from that folder, set `window.NOW_API` to its address and `ALLOW_ORIGIN` in `now/wrangler.toml` to your site. An empty `NOW_API` turns the song line off.

## Files

| File | Purpose |
| --- | --- |
| `index.html` | The whole app: markup, styles and script |
| `AGENTS.md` | Guide for agents and contributors: brand, copy, interaction, design system, rules |
| `CLAUDE.md` | Points Claude Code to `AGENTS.md` |
| `system.html` | Design-system page: brand, tokens and live components (Settings → About → Design system) |
| `favicon.svg`, `favicon-32.png` | Browser tab icon |
| `apple-touch-icon.png` | iPhone home-screen icon |
| `icon.svg`, `icon-192.png`, `icon-512.png` | App icons for installing |
| `og-image.png` | Link preview image (1200×630) for social sharing |
| `sync/worker.js`, `sync/wrangler.toml` | The optional sync service: a Cloudflare Worker that keeps one encrypted blob per sync group |
| `now/worker.js`, `now/wrangler.toml` | The optional song service: a Cloudflare Worker that reads the title inside a station's stream |
| `manifest.webmanifest` | Name, colours and icons for "Add to Home Screen" |
| `media/` | Images for this README: the brand sheet, rebuilt feature shots and screenshots |
| `demo/` | The page that builds the feature shots (`demo.html`, `stage.css`) and what it lifts from the app (`lift.json`, `lifted/`); `welle-demo.html` is a self-contained copy |

Built with [d3](https://d3js.org/) for the map, and the Web Audio API for the interface sounds.

## Analytics

Google Analytics 4 (`G-7MLNNQN18K`, set in `window.GA_ID` near the top of `index.html`). Events sent besides page views:

- **Listening:** `power_on`, `station_play` (sent once sound actually starts; source: `scale`, `map`, `map_tap`, `skip`, `random`, `list`, `tags`, `media_key`, `lock_tune`, `shared_link`, `resume` or `start`; load_ms, locked), `station_listen` (seconds of sound actually heard, so buffering and stalls don't count; listen_end: `change`, `pause`, `stop`, `error`, `background`, `close` or `ongoing`. Time heard so far is sent whenever the page is hidden and every 15 min, so add up listen_seconds for the total), `pause`, `resume`, `skip`, `needle_tune`, `stream_error` (reason, including `timeout` for a stream that hangs for 15 s), `media_key`
- **Station params:** station_id, station_name (always the station's own name, never a custom one), country, station_tag (its first tag). In sample mode every event also carries station_source: `sample`.
- **Map:** `globe_open` (zooming out until the map becomes a globe; zoom), `map_station_tap` (a station dot tapped on the map; station, locked)
- **Player:** `deck_open` / `deck_close`, `deck_resize` (size: controls, list, full), `deck_list_tap`, `deck_list_hold`, `scale_lock` / `scale_unlock`, `surprise_me`, `view_mode`
- **Saving & hiding:** `station_save` / `station_unsave` (with `via: my_stations` when it's the check in My stations, `mini` from the mini player), `station_rename`, `station_rename_reset`, `station_hide` / `station_show`, `tag_hide` / `tag_show`, `undo`
- **Song:** `song_find` (service: `spotify` or `deezer`), `song_tune`, `song_copy` (count), `song_remove`, `songs_clear` (count). They carry the station, never the song, and searches in Songs aren't sent
- **Sharing:** `share` (content_type: `station`, `filter` or `app`), `share_done` (method: `system` or `copy`), `share_open` (a shared link was opened; has_station, found, filter)
- **Search & filters:** `sheet_close` (Settings closed; `via: swipe` when swiped away, `mini` from the mini player's name), `sheet_back` (`via: swipe`, with the `view` left), `settings_open`, `tab_select` (tab: `popular`, `trending`, `near` or `me`, under Stations), `search`, `search_clear` (the × in the search box), `search_open` (tapping into the search box), `search_cancel` (via: `button`, `esc`), `recent_search_select`, `recent_search_clear`, `catalogue_search` (a search of all of Radio Browser came back: `results`, `failed`), `select_content`, `list_station_hold`, `filter_add` / `filter_remove` (a cover, chip or search result with one tag; facet, value, shelf: as in `tag_card_tap`, or `chip`), `filter_tune`, `filter_more` (the rest of a tuned filter's matches came in: `results`, `failed`), `saved_tune`, `list_tune` (`list`: popular, trending or near), `location_use` (`granted`: true or false, never the location), `scope_clear`, `filter_save` / `filter_unsave`
- **Tags:** `tag_card_tap` (My stations or a ready-made mix, or Tune in a tag's menu; tag; shelf: `tiles`, `feature`, `more_like`, `country_genres`, `search`, `menu` or the kind of tag), `tag_tab` (tab: `all`, `mine`, `songs`, `stations`, `genre`, `mood`, `era`, `topic`, `lang`, `country` or `region`), `menu_open` (menu: `station`, `saved_filter`, `tag_card`, `sync`, `song`, `songs` or `cover`)
- **Live sync:** `sync_on` (stations), `sync_pair_link`, `sync_join` (ok; stations added, or reason: `empty`, `gone` or `network`), `sync_off`, `sync_reset`, `sync_gone` (another device started over), `sync_fail` (reason; once per visit)
- **One-time copy:** `sync_link` (stations, filters), `sync_link_done` (method: `system` or `copy`), `sync_qr` (ok; size, or reason: `too_long` or `load`), `sync_open` (ok; how many stations, filters, hidden, tags and names were added, not_found)
- **Settings:** `settings_view` (view: `hidden`, `htags`, `keys`, `sync` or `copy`), `settings_link` (link: `design_system`, `github` or `radio_browser`), `design_system_close`, `taste_reset` (only that it happened, never what was learned)
- **What's new:** `news_open` (source: `auto` or `settings`), `news_close` (source; via: `browse`, `not_now`, `close`, `veil`, `swipe` or `esc`)
- **Onboarding:** `onboarding_start`, `onboarding_step` (step, step_name: `sound`, `mood`, `where`), `onboarding_pick` (facet, value, on), `onboarding_more` (facet), `onboarding_complete` (filter, count), `onboarding_skip` (step)
- **Tour:** `tour_start` (source: `auto` or `settings`), `tour_step`, `tour_skip`, `tour_complete`
- **App:** `stations_loaded` (count; source: device or network), `stations_load_failed`, `theme_change`, `keyboard_shortcut`, `shortcut_tap`, `install_prompt`, `app_install`
