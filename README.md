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
<td width="50%"><img src="media/welle-filter.webp" alt="The filter panel over the map: Genre set to Jazz in orange, Mood, Era and Country at Any, and the dock reading Clear and Tune 167 stations"><br><b>Filter, then tune.</b> Narrow the scale to any genre, mood, era, language or country.</td>
</tr>
<tr>
<td><img src="media/welle-globe.webp" alt="The map zoomed out into a globe of grille dots facing the Americas, with an orange ring on a station in Mexico and the scale below"><br><b>A globe.</b> Zoom out and the map curves into a globe that spins with the dial.</td>
<td><img src="media/welle-lock.webp" alt="The open deck while locked: a padlock on the needle, Needle on Radio Swiss Jazz under Jazz Radio, and the orange lock button reading Tune with a play badge"><br><b>Lock.</b> Keep what's playing while the needle browses; Tune switches.</td>
</tr>
<tr>
<td><img src="media/welle-tags.webp" alt="The tag graph tuned to Jazz, its stations circling it in orange, with the tag menu: Play Jazz, Tune only Jazz · 167 stations, Save Jazz to My stations and Hide this tag"><br><b>Tags.</b> The same stations as a graph of what they play.</td>
<td><img src="media/welle-sync.webp" alt="My stations with four saved jazz stations, the Sync device list with a Mac and an iPhone, and the toast FIP added on your iPhone with Undo"><br><b>Sync.</b> Your stations on every device, encrypted, with no account.</td>
</tr>
</table>

On a phone:

<table>
<tr>
<td width="33%"><img src="media/phone-tour.webp" alt="The first-visit tour on a phone: the scale cut out of a dark veil and the card Tune with the scale, with Skip and Next"></td>
<td width="33%"><img src="media/phone-deck.webp" alt="The player deck on a phone: Random, previous, pause, next and Lock above Radio Transdutor in São Paulo, saved, with the toast Added to My stations · Undo"></td>
<td width="33%"><img src="media/phone-filter.webp" alt="The filter on a phone: Genre reads Electronic, Idm, Indie in orange, the other rows Any, and the dock Clear, Save, Tune 218 stations"></td>
</tr>
<tr>
<td><img src="media/phone-tags.webp" alt="The Tags view at night, zoomed into Electronic: an orange field of stations, with Ambient, Jazz and Classical around it and Retro-Ko Radio playing"></td>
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

The six shots at the top are rebuilt from the interface for the site (`demo/demo.html`), with the map, globe and tag graph taken from the running app; the rest are screenshots from the [case study](https://carlosmarch.es/playground/welle), which also has the videos, with sound.

## How it works

- **Three quick taps to start.** The very first time, before the tour, Welle asks what you like to hear (genres), how it should feel (mood or decade) and from where (language or country). Each step is a row of chips with station counts that narrow as you pick, **More…** opens the full searchable list, and **Skip** is always there. The last step sums up your filter; **Tune N stations** saves it to My stations as a saved filter and tunes the scale to it. Shown once, and not to anyone who arrives from a shared link.
- **A short tour on your first visit.** Once the stations load, a spotlight walks through the scale, the map, Map/Tags, search and filters, play and save, and the player handle. On the first two steps the scale, then the map, sways a little each way to show the move, and settles back on the station it started from. `→`/`←` step through it and `Esc` skips. The last button, **Start listening**, turns the sound on. It shows once; **Take the tour** in Settings plays it again.
- **Starts at once.** The station list stays on your device, so a return visit starts in a moment instead of downloading it again (the needle still searches for a signal for a beat first), and once a day a fresh copy loads quietly in the background for next time. If Radio Browser is down, it still starts from the list it kept.
- **The way home.** Every visit after that is one move: as the loader fades, a small globe fades in already turning west to east, zooms in to your last station as it turns, and the controls rise in on the way down. A shared link lands on its station the same way. Touch the map or the scale, or press a key, and it stops where it is. It stays quiet until you play, and it's left out with reduced motion.
- **Tune with the scale.** Every station in view is a vertical bar, ordered west to east. Drag, flick, tap a bar, scroll, or use the arrow keys. The map glides along, and the bars grow while you hold them for finer control. Let go and the name, save and play come back in turn.
- **Or drag the map.** The station closest to the centre tunes in. The map and the scale move as one: as you drag, the scale slides under the needle with a tick for each bar it passes, and when you let go both settle on the station, or on the nearest one if you stopped between stations. With a filter tuned, only its stations tune in; the faded dots are just scenery. **Tap a dot** (or click it) and the needle sweeps along the scale to it, ticking past each bar with the chord between stations, while the map glides it under the ring; with Lock on, only the needle moves.
- **Zoom out for the globe.** Pinch or scroll out and the map curves into a globe, still seen through the same grille and shaded toward its edge. Drag it to spin it, or tune the scale and it turns west to east under the needle. It has no edges: keep going east past the Pacific and you come round to the Americas. Zoom back in and it lies flat again.
- **Play sends a wave.** The button springs under your finger. When you play, two rings ripple out from the station through the map's grille and fade out close to it: the dots bunch up and swell as each crest passes, with a touch of orange, then settle back into place. When you pause, the wave draws back into the station and fades. It works on the globe and the flat map, and it's left out with reduced motion.
- **Map or Tags.** The switch in the top-right corner (or `V`) swaps the map for a graph of tags drawn over the same dot grille. Each tag is a node sized and shaded by its station count, and hairline curves join tags that share stations. The tag you're tuned to glows orange and sends out ripples, a signal flows along its links, and its stations circle it like satellites, with the one playing in orange and saved ones ringed. Drag nodes around, pinch or scroll to zoom, and hover a tag to light up its neighbours. Tapping a tag sweeps the dial to it. **Long-press a tag** for options: Play it, Tune only that tag (added to any filter you're tuned to, after which the graph regroups those stations by their other tags), Save it to My stations, or Hide it. **Tap a station dot** around the tuned tag to tune it, or long-press one for its station menu. A filter you've tuned to applies here too, and your choice is remembered.
- **Between stations** a soft synthetic chord plays instead of static and fades as you land.
- **The song.** When a station says what it's playing, the line under its name reads *Artist – Title*, and so do the mini player, the lock screen and headphones. Many stations don't send it, and slogans and ad markers are left out; then the line shows the place, as before. To read it, a small service is told which station is playing, every half minute and only while it plays. It stores and logs nothing.
- **Play / pause** sits beside the station name, always in reach.
- **Player controls.** Slide the handle at the top of the bottom panel up (or tap it, or swipe up on the station name) for **previous · play/pause · next**, plus **Random** on the left and **Lock** on the right. Random spins the dial: the needle sweeps along the scale to a station anywhere in the world, ticking with the chord between stations, while the map travels there. The first time something plays, the panel peeks up once to show it's there.
- **A list of what's tuned.** With a filter tuned, the handle has two more stops: the first tap or slide shows the controls, the second adds the filter's stations in scale order above them, and the third opens that list to full height; a tap there, or sliding back down one stop at a time, closes it. Tap a station to tune it: the panel and the filter stay, so the next station is one tap away, and the row playing is marked in orange. Long-press (or right-click) a station there to tune it and open its menu: save, share, rename or hide. Tapping a station in a list in the sheet (search results, My stations, Popular, Trending, Nearby, Near you or matching stations) does the same: it tunes the scale to that list and opens the panel on the station. Long-press (or right-click) a station in any of those lists for its menu: save, share, rename or hide it without tuning away.
- **Lock the station to browse.** With Lock on, what's playing stays put while you drag the scale or the map: a small padlock tops the needle and the line under the name says where it is (*Needle on …*). Once the needle is on another station, a small play badge appears on the lock and its label reads **Tune**: tap it (or press `L`/`Enter`, or tap the bar under the needle) to switch and unlock. `Esc` sends the needle back to what's playing. While locked, the handle turns orange. Previous, next and random always change station.
- **Save with the ⊕ beside the station name.** Once saved it turns into an orange circle with a check; tap it again to remove. The same plus/check icon marks saving everywhere else: station menus, tag menus, the filter dock and saved stations in lists.
- **Tap the station name** to pause. **Long-press it** for station options: add to My stations, share it, rename it, or hide it. When a song is showing, **Find song on Spotify** searches for it there. Hidden stations can be brought back in Settings.
- **Share** a station from its menu (or press `C`): the link opens Welle on that station, inside the filter you're tuned to. Saved filters share the same way from their menu, and Settings → Share has **Share this station** and **Share Welle** (a link to the radio itself). On phones it opens the share sheet; on desktop it copies the link. The address bar always holds the link to what you're tuned to, so the browser's own share button and reload keep the station too. A shared station opens even if it isn't among the stations your friend's Welle loaded, and a first visit from a shared link starts on the station rather than the tour. Nothing personal goes in the link: My stations and your custom names stay in your browser.
- **Keep devices in sync.** Settings → Sync → **Keep devices in sync** keeps My stations, saved filters, custom names and hidden stations and tags the same on your phone and computer, with no account. The Sync screen opens on a laptop sending a wave across the grille to a phone, whose scale lights up as it lands, and back again; once sync is on it shows your own devices, this one sending to the last one it synced with. **Turn on sync**, then scan the QR code with your other device's camera or send it the pairing link; it joins with a toast (*Synced with your iPhone · 12 stations added*) and Undo. From then on a save, removal, rename or hide on one device shows up on the others within a minute while Welle is open, or as soon as you come back to it, and a quiet toast says what came in: one change by name (*Radio X added on your iPhone*, *Hidden Jazz on your Mac*, *Renamed to Radio X on your iPhone*), several summed up (*Synced from your iPhone · 2 stations added · 1 hidden*). The Sync screen lists your devices and when each was last seen. Under ⋯ at the top, **Stop syncing on this device** keeps your stations there and leaves the rest syncing (with Undo); **Start over** makes a new code, so a lost device stops syncing and the others pair again. Everything is encrypted in the browser with a key made from the code, which only travels inside the pairing link after the `#`: the sync service stores scrambled data under a hash of the code and can't read it. Light or dark and the view stay per device. Live sync needs a sync service (see *Run it*); without one Welle offers only the one-time copy below.
- **Send a one-time copy.** Settings → Sync → **Send a one-time copy** (or **Send to another device** when live sync isn't set up) opens a screen with a QR code and a link that carry My stations, saved filters, custom names and hidden stations and tags, with a checklist below of exactly what goes. Scan the code with the other device's camera, or send the link (phones open the share sheet; desktop copies it). Stations travel as ids only, so the code stays scannable up to around fifty stations; past that, send the link. Open it on the other device and it adds what's missing without overwriting anything, with Undo. The data rides after the `#`, so it never reaches a server, and the link is cleared from the address bar once it's read. Saved stations that device didn't load are looked up so they land on the scale too. On iPhone, a scanned code opens Safari, which keeps its own storage apart from an installed Welle: send the link and open it in the app instead.
- **Tap the filter button** (the tuning-scale icon next to Map/Tags, or press `/`) for search and filters: a full-height sheet that rises from below on phones, a panel on the right on desktop. It holds one search box and one row of tabs with icons: **My stations**, then the filter's **Genre · Mood · Era · Topic · Language · Country**, then **Popular · Trending · Nearby · Near you**. The tab you're on decides what's shown below: a filter tab lists its values to tick, the others list their stations. The row scrolls sideways, and on touch screens you can swipe left or right over the list to move to the next or previous tab. The search box searches whatever is selected (on a filter tab, everything). Every screen has a title, a back arrow when you're one level in, and **Done** to close; on phones you can also swipe it down from the top to put it away. One level in, as on a Settings screen, swipe right to go back: the whole screen, title and all, slides away over the one before, as in an iPhone app. `Esc` goes back one level.
- **Search finds everything.** On a filter tab, typing "germ" offers *Germany* (country) and *German* (language) to add to the filter, followed by matching stations. A moment later **More stations** adds matches from all of Radio Browser, not just the most-played ones Welle loads (your search text goes to Radio Browser for this). They still need a country and a stream that plays here, so they can go on the map. Names, tags and places count, and a country narrows the rest, as in "jazz brazil". **Tune N stations** at the bottom tunes the scale to everything the search shows, and the count grows as more stations come in; if you tick a filter value instead, the button tunes the filter. Tap one and it joins the map; add it to My stations and it's there on every visit. Ticking one keeps the search and its results, so you can tick several; ticked ones stay listed with their check. Tapping a station plays it, even after a pause, and the sheet closes onto the radio with the deck's list shut. Tapping the search box gives the sheet over to the search: the title slides away, the box moves to the top with **Cancel** beside it, and only recent searches and results show. The × clears the text; **Cancel** (or `Esc`) clears it and slides everything back.
- **One filter, built a tab at a time.** Under the search box sits a row of tabs with icons: **Country** (and **Region** once a country is picked), **Genre, Mood, Era, Topic, Language**. Each tab lists its values right there, sorted by how many stations each would leave; tick as many as you like. Tabs you've set show a count, *Any …* at the top clears one, and the search box finds values in every tab at once.
- **A mini player in the sheet.** On phones the sheet covers the radio, so while something plays it floats at the sheet's bottom, above the dock: the station name with its light and, below it, where it's from and its genre, the ⊕ to save it to My stations, and play/pause. Tap the name to go back to the radio. It steps aside while you type in the search box.
- **Tune, save or clear from the dock.** While a filter is set, the bottom of the sheet shows **Clear · ☆ Save · Tune N stations**. Tuning turns the scale into that selection worldwide. It starts on the stations already loaded; if they don't fill the scale, the rest of the matches come in from Radio Browser a moment later, so small places and rare genres get everything there is. Stations outside it fade on the map, and a tag under the scale (`Rock · Germany · 3 ×`) takes you back. When you reopen the sheet it shows the filter you're tuned to (**Tuned · N stations**), ready to tweak. Saved filters sit in My stations, where one tap tunes them again. My stations has its own **Tune N stations** at the bottom, which turns the scale into just your saved stations (`My stations · 12 ×` under the scale), and it follows the list as you add or remove. Popular, Trending, Nearby and Near you work the same way: **Tune 100 stations** tunes the scale to the hundred the list shows, kept as they were when you tuned, so the scale doesn't drift as you move. **Nearby** lists the stations closest to the one playing, or to the map centre. **Near you** starts with **Use my location**: allow it and the list is the stations closest to you, and tuning it starts on the closest one. The chip only shows where the browser can give a location. Your location is only used in the browser to sort the list: it isn't saved, synced, shared or sent anywhere. Long-press one to tune, edit or remove it.
- **Uncheck a station in My stations** to remove it. Its row stays where it was, unchecked, so you can tick it straight back, and a toast (*Removed Radio X from My stations*, or *Removed 3 stations …*) stays up with **Undo** until you leave My stations; then the unchecked rows are gone.
- **Hide tags.** Long-press (or right-click) any value in a filter list and choose **Hide this tag**. Hidden tags and stations can be brought back in **Settings**, which also holds Appearance.
- **Trending** sits next to Popular in the quick picks: stations whose plays are rising.

Keyboard: `←` `→` tune · `space` pause · `L` lock the station · `Enter` tune to the needle while locked · `R` random station · `S` add to My stations · `C` share · `H` hide · `V` map/tags · `/` search · `T` light/dark · `Esc` close.

**Settings** (the cog) opens with who Welle is (*VEL-uh*, German for *wave*), then **Appearance** (Auto, Light or Dark; it follows your device by default), **Hidden** stations and tags (each opens its own screen with Show and Show all), **Share** (this station, or Welle itself), **Sync** (keep your devices in sync, or send a one-time copy by QR code or link), **Help** (Take the tour, and Keyboard shortcuts on desktop, where each key on screen does what it says and presses down as you type it) and **About**: the [design system](system.html), the code on GitHub and the station data from Radio Browser.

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
- **Song:** `song_find` (service: `spotify`; the station, never the song)
- **Sharing:** `share` (content_type: `station`, `filter` or `app`), `share_done` (method: `system` or `copy`), `share_open` (a shared link was opened; has_station, found, filter)
- **Search & filters:** `sheet_open`, `sheet_close` (`via: swipe` when swiped away, `mini` from the mini player's name), `sheet_back` (`via: swipe`, with the `view` left), `settings_open`, `tab_select` (`via: swipe` when swiped to), `search`, `search_clear` (the × in the search box), `search_open` (tapping into the search box), `search_cancel` (via: `button`, `esc`), `recent_search_select`, `recent_search_clear`, `catalogue_search` (a search of all of Radio Browser came back: `results`, `failed`), `select_content`, `list_station_hold`, `facet_open` (`via: swipe` too), `filter_add` / `filter_remove`, `filter_clear`, `filter_tune`, `filter_more` (the rest of a tuned filter's matches came in: `results`, `failed`), `saved_tune`, `search_tune` (everything a search shows: `count`, `tab`), `list_tune` (`list`: popular, trending or near), `location_use` (`granted`: true or false, never the location),  `tune_all`, `scope_clear`, `filter_save` / `filter_unsave`, `filter_edit`
- **Tags graph:** `graph_tag_tap`, `graph_tag_focus`, `graph_station_tap`, `menu_open` (menu: `station`, `saved_filter`, `tag`, `graph_tag` or `sync`)
- **Live sync:** `sync_on` (stations), `sync_pair_link`, `sync_join` (ok; stations added, or reason: `empty`, `gone` or `network`), `sync_off`, `sync_reset`, `sync_gone` (another device started over), `sync_fail` (reason; once per visit)
- **One-time copy:** `sync_link` (stations, filters), `sync_link_done` (method: `system` or `copy`), `sync_qr` (ok; size, or reason: `too_long` or `load`), `sync_open` (ok; how many stations, filters, hidden, tags and names were added, not_found)
- **Settings:** `settings_view` (view: `hidden`, `htags`, `keys`, `sync` or `copy`), `settings_link` (link: `design_system`, `github` or `radio_browser`), `design_system_close`
- **Onboarding:** `onboarding_start`, `onboarding_step` (step, step_name: `sound`, `mood`, `where`), `onboarding_pick` (facet, value, on), `onboarding_more` (facet), `onboarding_complete` (filter, count), `onboarding_skip` (step)
- **Tour:** `tour_start` (source: `auto` or `settings`), `tour_step`, `tour_skip`, `tour_complete`
- **App:** `stations_loaded` (count; source: device or network), `stations_load_failed`, `theme_change`, `keyboard_shortcut`, `shortcut_tap`, `install_prompt`, `app_install`
