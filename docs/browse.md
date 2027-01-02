# Browse, block by block

What each part of the Browse page shows, where it comes from and what a tap does. The rules and the reasons behind them are in [`AGENTS.md`](../AGENTS.md) §4 (*Browse*, *Taste*, *Rarely heard*, *Because you heard*); this is the walk through the page. If the two disagree, the code wins, then `AGENTS.md`.

Written from the code and a look at the running page at 2.17.0, January 2027. Function names are in `index.html`: search for them.

Browse finds stations by everything except place, which is the map's job. In the code it's mode `tags`. It always opens at the top; Welle starts here when you left it here.

## Around the page

| Block | How it works | Code |
| --- | --- | --- |
| **Search** | Tags first (at most 5), then stations on this device (at most 100). After a 0.4 s pause it asks all of Radio Browser and lists what's new under *More stations*. Picking a station tunes the scale to everything the search shows. An empty box shows recent searches. It scrolls away with the page; while searching it sits at the top of the screen, in the header's place, until *Cancel* (*Done* once something is picked), and dragging the results puts the keyboard away, and pulling them down from the top closes the search | `enterSearch()`, `vSearch()`, `vFar()`, `farSearch()`, `htopY()` |
| **Chips** | Picked tags first, each with a ×, then one ⊕ that saves the mix, then the kinds: All, My stations, Songs, Stations, Genres, Moods, Decades, Topics, Languages, Countries, Regions (only with a country picked). The chip you're on goes back to All. By touch, swiping the page left or right goes to the next chip or the one before; a shelf that scrolls keeps its own swipes | `HTABS`, `homeChips()`, `setTagTab()`, `turnOpen()`, `turnEnd()` |
| **Bar** | What's playing, with save and play; the handle opens the deck. From 1100px wide the player is a column instead | `slimNow()`, `setCol()` |

*My stations*, *Songs* and *Stations* are lists of rows (`drawList()`). *Stations* has Popular, Trending, Nearby and Near you, a hundred each. *Songs* has All and Starred (`starOnly`), with a star on every row (`starRow()`). The other chips show one kind of tag as a grid of up to 120 covers (`fillSec()`).

## The All page, top to bottom

Drawn by `renderHome()`, in this order. From 900px wide, blocks 5, 8, 9 and 13 show two side by side (`.two`): a second song by someone else, tomorrow's theme, a second genre, a second rare station. Below that only the first shows.

| # | Block | What fills it | Shown when | Code |
| --- | --- | --- | --- | --- |
| 1 | **Tiles** | Up to 6: My stations, the last 3 mixes, 2 saved filters, your top tags, then the biggest genres, countries and moods | Always | `renderHome()` |
| 2 | **Last heard** | The last 14 stations you heard for 20 s or more and haven't saved, newest first, with when. The one playing keeps its place until the page is drawn again | You've heard one | `playedPool()`, `keepPlayed()`, `playedAgo()` |
| 3 | **For you** | 14 of up to 100 stations: 7 that fit the last minutes, then 7 that share tags you like over time. Leaves out saved ones, ones you just left and ones heard for 5 minutes or more | You have a liked tag and at least 5 stations fit | `forYou()`, `rankYou()` |
| 4 | **Mixed for you** | Up to 8 mixes: your top 5 genres in turn, each with a mood, decade or country, yours first and then the biggest, no partner more than twice. Under each, three of its most played stations | You have a liked genre and at least 2 mixes have 5 stations or more | `mixedYou()` |
| 5 | **Because you heard** | The song you just starred, else the latest of your last 20 that leads somewhere (*Because you starred* when it has a star), over 3 stations like it, from three countries when it can | A song leads to at least 3 stations; not with sample stations | `songCard()`, `likeSong()` |
| 6 | **Morning in …** | A band with a place where it's between 6:00 and 10:30 now, its clock, its day in 24 bars and its 14 most played stations. *Another* goes east, to a day at least an hour and a half further on. The title follows the hour: Morning, Afternoon, Evening, Night | A place in `DAWN` has at least 4 stations | `dawnCard()`, `dawnPick()`, `dawnFill()`, `dawnNow()` |
| 7 | **First shelf of tags** | Moods, or the first kind picked from in onboarding | Always | `fillSec()`, `shelfOf()` |
| 8 | **A theme** | A title, a line, a tall picture from the grille and up to 6 covers, from seven themes (`EDITS`) that take turns by the day | At least 3 of its tags are on two stations or more | `editCards()`, `drawTall()` |
| 9 | **More like …** | A big card and a shelf of tags found on the same stations as one genre: the one picked, else the strongest right now, else one of your top 3 by day, else the one playing, else the biggest | At least 3 related tags | `kinCards()`, `kin()`, `featCard()` |
| 10 | **Popular stations** | The 16 most played, as rows, four to a swipe | At least 8 | `quickPicks()` |
| 11 | **Trending** | The 14 that gained most plays on the day before, with that day's count struck out | At least 2 are rising | `riseBand()`, `trendPool()` |
| 12 | **Trending by genre** | The 12 that gained most plays in one genre, three rows to a swipe, with how many more. The chips hold your top 4 genres, then well-known ones (`RGEN`), at most 12; a chip only changes the rows, and the one chosen holds for the visit | At least 2 genres have 3 stations on the rise | `riseGenres()`, `pickCols()` |
| 13 | **Rarely heard** | One little-played station at a time, from 300 random ones, asked for when the card comes near. *Another* moves on | Radio Browser answers; not with sample stations | `rareCard()`, `fetchRare()` |
| 14 | **[Country] on the air** | Up to 12 genres in the tuned station's country. A tap tunes genre and country together | A station is tuned and at least 2 genres are there. Follows the needle to another country | `fillLand()`, `landNow()` |
| 15 | **The other shelves of tags** | Moods, Genres, Decades, Countries, Regions, Languages, Topics, 14 covers each. Kinds picked from in onboarding come first. In each: what's picked, up to 4 you like, then the biggest | Regions needs a country | `fillSec()`, `shelfOf()` |

## What a tap does

| On | Tap | Long-press |
| --- | --- | --- |
| **A tag** | Another kind narrows the mix, the same kind swaps, a lit one goes. A mix with no stations starts over with the tapped tag (`tapTag()`) | Tune, save, share, hide |
| **My stations, or a mix** | Tunes as it is; lit, it clears (`tuneCard()`) | Tune, save or remove, share (nothing on My stations) |
| **A station** | Plays, and the scale becomes that shelf's list; the one playing pauses (`playFrom()`) | The station menu |
| **A song** | Opens its menu | The same |

After a tag tap, the shelf under the finger stays as it is while the others are drawn again around it (`mixNow()`), and every count says what a tap would leave (`addCounts()`). The rest of the matches are fetched after 0.7 s (`pickMore()`), and the mix counts as recent after 4 s (`keepLately()`).

## What it learns from

Saving, listening, picking from a search, staying on a mix and onboarding all give points to tags. Points halve every 30 days, and a tag counts as yours from 3. They shape the tiles, *For you*, *More like …* and the front of each shelf of tags. They never leave the device. A second set of points, for the last minutes, halves every 10 minutes and is gone when Welle closes. The points are listed in `AGENTS.md` §4 *Taste*.

## Covers

Drawn in code from the tag's name, so a tag always looks the same (`drawCover()`): genres and topics are patterns, moods waves, decades numerals, languages letters, places maps. Each kind sits in a shape of its own (`SHAPE`, `shapeOf()`), whose outline repeats behind it off the edge. A station is a plain circle without the repeats, and nothing else is: the land around it with one orange dot. Only covers near the screen hold a picture (`coverIO`).

## When it's drawn again

The page is drawn when you come to Browse or change chip, when hidden tags change, or when the station list grows or shrinks by about a third (`sigNow()`). Leaving a search puts back the page as it was (`kept`). Otherwise a tap only updates the tag shelves, the counts and the lit covers, and *[Country] on the air* when the country changes (`homeNow()`).

Blocks 2, 3, 5 and 9 also change while you look (`NOWB`, `nowDraw()`): at once after a star, a save, a tap or a skip, and at most every 20 s for what you hear. They wait while you touch, scroll or point at them.

## Worth a look

1. **A block that isn't there yet waits.** *Because you heard* comes in only when its place is out of view, or the next time the page is drawn, so nothing is pushed down while you look.
2. **Most tags start far down.** One shelf comes seventh; the others follow the station blocks, though the chips are a shortcut.
