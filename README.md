# Welle — world radio

A minimal web radio built on a map. Thousands of live stations, one control: a tuning scale in the spirit of Braun radios.

## How it works

- **Tune with the scale.** Every station in view is a vertical bar, ordered west to east. Drag, flick, tap a bar, scroll, or use the arrow keys. The map glides along, and the bars grow while you hold them for finer control.
- **Or drag the map.** The station closest to the centre tunes in.
- **Between stations** a soft synthetic chord plays instead of static and fades as you land.
- **Tap the station name** to pause. **Long-press it** for station options: add to My stations, rename it, or hide it. Hidden stations can be brought back at the bottom of the pull-down sheet.
- **Pull down from the top** for search, My stations, quick picks (Popular, Nearby, Surprise me), and discovery by genre and country.
- **Filter, then tune.** In the pull-down sheet, filter by **Genre, Mood, Era, Topic, Language, Country** and **Region** (once a country is picked). Each card shows how many stations it leaves; picking a genre moves you on to Country, then Region. **Tune N stations** turns the scale into that selection worldwide; stations outside it fade on the map and a tag under the scale (`Rock · Germany · 3 ×`) takes you back.
- **Tune or save from the bottom.** Once a filter is picked, a bar at the bottom of the sheet shows **Tune N stations** and **☆ Save**. Saving puts the combination (say `Rock · Germany`) under **Saved filters** in My stations, where one tap tunes it again. Long-press a saved filter to tune, edit or remove it. A list you're already tuned to can be saved from the sheet too.
- **Hide tags.** Long-press (or right-click) any card, whether genre, mood, era, topic, language, country or region, and choose **Hide this tag**. It stops showing in the cards and under station names. Hidden tags can be brought back at the bottom of the sheet.
- **Trending** sits next to Popular in the quick picks: stations whose plays are rising.

Keyboard: `←` `→` tune · `space` pause · `S` add to My stations · `H` hide · `/` search · `T` light/dark · `Esc` close.

Appearance follows your device by default; choose Auto, Light or Dark at the bottom of the pull-down sheet.

## Data

Stations come from the free, open [Radio Browser](https://www.radio-browser.info/) directory (the ~8,000 most played stations with a location). Coastlines come from [Natural Earth](https://www.naturalearthdata.com/).

When hosted over HTTPS, only `https` streams are kept, because browsers block plain `http` audio on secure pages. Some streams may still be offline or refuse to play in a browser.

If the directory can't be reached, the app falls back to built-in sample stations with generated sound. Add `#demo` to the URL to force sample mode.

## Run it

It's a single static page with no build step.

- **Locally:** open `index.html` in a browser.
- **Deploy:** drag the folder onto [Netlify Drop](https://app.netlify.com/drop), or serve it from any static host (GitHub Pages works too).

## Files

| File | Purpose |
| --- | --- |
| `index.html` | The whole app: markup, styles and script |
| `favicon.svg`, `favicon-32.png` | Browser tab icon |
| `apple-touch-icon.png` | iPhone home-screen icon |
| `icon.svg`, `icon-192.png`, `icon-512.png` | App icons for installing |
| `manifest.webmanifest` | Name, colours and icons for "Add to Home Screen" |

Built with [d3](https://d3js.org/) for the map, and the Web Audio API for the interface sounds.
