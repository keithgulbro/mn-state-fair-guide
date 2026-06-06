# Teen feedback

opened it walking from the bus. clean but giving museum gift shop. nothing made me stop scrolling.

## Top 5 critical friction points (ranked by what makes me switch to Instagram)

### 1. Home is grey words, zero fun pics
`home_screen.dart:86-98` — first thing: "The Great Minnesota Get-Together." in serif display, countdown card, then a "Plan your visit" tile about *parking and transit*. I'm 13, I don't drive. The only above-fold photo is a Grandstand crowd. That's what my dad opens.
**Fix:** above the fold = ONE huge photo of the Giant Slide or Star Trooper at sunset with a "TONIGHT" pill. During fair, lead with "What's open on the Midway RIGHT NOW."

### 2. New foods carousel has no personality
`home_screen.dart:841-943` — every card identical: tiny pastel icon, name, vendor, "New 2026" badge, price. No photo. No "ON A STICK." No "🔥 viral." Teen persona boosts `on_a_stick`/`sweet`/`iconic` (line 813) but you can't see which is which. I'd swipe past in 1.5 sec.
**Fix:** food photos, "TikTok bait 🔥" / "WEIRDEST 🤯" badges from tags, heart button to build a hit-list.

### 3. Directory can't filter to RIDES or SCARY
`lib/features/search/quick_filters.dart:43-126` chips: On a stick, Sweet, Cheese curds, Mini donuts, Veg, GF, Free events, Concerts, Animals, Kids, Beer, Restrooms. No "Rides," no "Midway," no "Thrill." `_kCategoryTiles` 583-648 same story. Map already has `ride` + `midway` categories (`map/category_filter.dart:22-24`) — data exists, hidden from search. Hint is `"Try cheese curds or Weird Al"` (line 143).
**Fix:** add 🎢 Rides, 🎡 Midway, 😱 Thrill chips + Midway tile. Hint: "Try Tilt-a-Whirl or Sweet Martha's."

### 4. Map hides the Midway from me
`map_screen.dart:461-474` — 12 anchor IDs get labels at default zoom; `mighty-midway` is ONE pin for the whole zone. Individual rides hidden until zoom 17.5+ (line 453). `_kIconicVendorNameFragments` (1078-1091) is ALL FOOD — Sweet Martha's, Pronto Pup, bacon. Zero rides → rides never get "signature" emphasis.
**Fix:** add Tilt-a-Whirl, Star Trooper, Slingshot, Crazy Mouse to the iconic set. Cluster Midway rides into one expandable pin. Add "🎢 Midway" quick-jump in the control stack (`map_screen.dart:709-760`).

### 5. Ask suggestions are dad-prompts
`ask_screen.dart:489-507` — suggestions are cheese curds, restrooms, parking, butter sculpture, *crop art*, Princess Kay. I'm not asking about a butter statue. `popular_searches.dart:85-96` `trending` is the same list reused on home. Persona does NOTHING here. Meanwhile `Persona.teen.searchHints` (`persona.dart:111-117`) literally has "Midway rides / Tilt-a-Whirl / Loaded fries" — ignored.
**Fix:** when persona = teen, swap groups to "On the Midway" (scariest, shortest line, Slingshot), "Posting" (best photo spot, sunset Skyride), "Eats" (weirdest, on a stick).

## What works well
- Teen persona exists (`persona.dart:105-120`) and foods carousel *does* boost teen tags (`home_screen.dart:812-814`). Good bones, invisible.
- Map focus chip with walking ETA (`map_screen.dart:1110-1232`) — "~6 min walk" beats raw distance.
- "Find on map" button on every search result (`directory_screen.dart:784-795`) — clutch.
- Off-fair "X mi away" pill (`map_screen.dart:875-927`) — nice when mom drops me off.

## Missing features I'd want
- **Photo-spot layer** — 📸 filter on map (top of Skyride, Giant Slide bottom, sunset Grandstand) + shareable card.
- **Friend meetup pin** — drop pin, 4-digit code, friends paste it in, we all see each other. Midway is too loud for "where r u."
- **Queue-time estimates** — crowdsourced. Thumbs up/down after a ride feeds it.
- **Rate-this-food share card** — 1–5 corn dogs, auto-gen IG-story card with photo + rating + vendor.
- **"Scariest rides" leaderboard** — 1–10 scream score, height req, "first-timer ok" tag.

Also: home banner has "Skyride closes 30 min before park close." (`home_screen.dart:1220-1221`). Where's "Midway closes 11 PM"?
