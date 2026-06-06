# Livestock + 4-H feedback

Walking the app as a southern-Minnesota farm aunt. Nephew shows his Hereford steer Wednesday.

## Top 5 critical friction points

1. **`assets/data/livestock.json` is dead weight.**
   That file has everything — breeds (Hereford, Holstein, Angus…), per-show `judging_schedule` dates, fun facts — and *nothing in `lib/` loads it*. `fair_repository.dart:38-71` only reads buildings, vendors, events, new_foods, fair_info. Search "Hereford" in Directory: zero hits. Tap Cattle Barn: no breeds. The richest livestock content is invisible.
   *Fix:* add a livestock loader to `FairRepository.load()`, expose on `FairData`, join into Building detail + search index.

2. **Home digest is concerts and corn dogs. I scroll past everything.**
   `home_screen.dart:128` ("New foods of 2026") is the first content section regardless of persona. The "Coming up" list at `home_screen.dart:1036-1056` respects `persona.featuredCategories` for ranking the first 3 events — but there's no "Today at the Cattle Barn" tile, no Miracle of Birth Center hours, no nephew's-show countdown. Persona `searchHints` (`persona.dart:128-135`) are never rendered as quick-actions.
   *Fix:* swap the "New foods" sliver for "What's showing in the barns today" when persona == livestock, and render `searchHints` as tappable chips.

3. **Today/events has no filter. I can't isolate just judging.**
   `today_screen.dart:62-162` shows ALL events in one flat sorted list — Bonnie Raitt next to the 4-H Sheep Show. No category chips, no "livestock only" toggle, no breed selector. I'd eyeball 30 items daily to find Wednesday's Hereford ring.
   *Fix:* add a chip row above the events sliver at `today_screen.dart:135`, with first-class livestock/judging chips.

4. **Cattle Barn detail shows "Nearby vendors" instead of "What's happening here today".**
   `building_detail_sheet.dart:39-43` computes `_nearestVendors` and renders at line 156-171. Useless when I want to know if 4-H Beef is in the ring now. Events already have `location_building_id` (events.json:354 = `"cattle-barn"`) but the sheet never queries `data.events` for that building.
   *Fix:* add "Today at this building" filtering `data.events.where((e) => e.buildingId == building.id && sameDay(e.start, now))`, sorted by time, with "next up" highlight.

5. **Persona picker is invisible. Can't actually pick "Livestock + 4-H".**
   `persona.dart:122` defines the persona beautifully, and Home reads `personaProvider` (home_screen.dart:802-838, 1036) — but no picker anywhere. The header (line 54-69) and Shortcuts grid (line 549-578) are hardcoded. Without a picker the whole system runs on null and I get the default explorer view.
   *Fix:* surface a persona picker in the header or /settings and persist it.

## What works well

- Map filter sheet (`category_filter.dart:359-365`) lets me toggle off Food/Drink/Midway and just see Livestock — finally a quiet map.
- Building data is solid: Cattle Barn, Horse Barn, Sheep & Poultry, Christensen Pavilion, Warner Coliseum, Compeer Arena, Miracle of Birth Center, 4-H Building all in `buildings.json` with correct IDs and descriptions.
- `cattle-barn` is in `_anchorBuildingIds` (`map_screen.dart:461-474`) so it's labeled at default zoom — I spot it without zooming.
- Directory has a "Livestock" tile (`directory_screen.dart:592-599`) that pre-fills "livestock barn animals".
- Walking-ETA focus chip (`map_screen.dart:1110-1232`) is exactly what I want when telling my sister "I'm 8 minutes from the Coliseum."

## Missing features I'd want

- **Breed-specific judging schedule** — "when are Herefords in the ring?" Join `livestock.json` breeds + judging_schedule to events.
- **"What's happening at the Cattle Barn right now"** — live "in the ring / next up at 2:30 PM" panel inside `BuildingDetailSheet`.
- **4-H / FFA exhibitor lookup** — search "Gulbro" returns ribbon/class/ring/time. Not in data today.
- **"Path of the barns" walking route** — canned tour Cattle → Horse → Sheep & Poultry → Christensen → Miracle of Birth → 4-H. Map already has polyline (`map_screen.dart:556-567`); needs multi-stop.
- **Miracle of Birth babies-born-today ticker** — freshens visits and pulls families in.
