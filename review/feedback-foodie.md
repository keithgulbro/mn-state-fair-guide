# Foodie feedback

## Top 5 critical friction points (ranked by impact on me chasing the perfect food day)

1. **"New foods of 2026" carousel is empty — reads "Coming soon"**
   `assets/data/new_foods_2026.json:11` is `"new_foods": []`, feeding `home_screen.dart:765` `_selectFoods`. My #1 reason for opening this app in May is a dead section. You even stash a Kickoff-to-Summer preview in `_meta.kickoff_to_summer_2026_preview_vendors` that nothing renders. **Fix:** fall back to `new_foods_2025.json` with a "Last year's debut — 2026 list lands in July" eyebrow, and surface the kickoff preview as a "Sneak peek" sub-section.

2. **Foodie persona is defined but does nothing to the carousel**
   `persona.dart:69` declares `foodie` with `featuredCategories: ['food','drink']`, but `home_screen.dart:808` `switch (persona?.id)` only branches on `family / teen / livestock / accessibility` — foodie falls through to `default` and gets the same 8 generic items as a first-timer. **Fix:** add `case 'foodie'`: boost `new_2026 / new_2025 / iconic`, dedupe by `vendorId`, bump `limit` to 12.

3. **New-food cards dump me at /directory instead of the food**
   `home_screen.dart:882` `onTap: () => context.go('/directory')`. I tap "Cannoli Gelato Nachos" expecting the food detail with a "Find the vendor" button — I land on directory home, no search prefilled. **Fix:** route to `DetailScreen(payload: food)` — already exists at `detail_screen.dart:497` (`_NewFoodBody`) with a one-tap map jump.

4. **"New in 2026" chip returns zero, and menu-item tags aren't filterable**
   `quick_filters.dart:62` restricts the chip to `kinds: {SearchHitKind.newFood}` — empty list → empty state. Real `new_2025` items live as tags on menu items in `vendors.json` (Fluffy's Hot Honey Popper Donut, Sara's Cinna-Sugar Tidbits) but `search_index.dart:294` only does free-text fuzzy. **Fix:** broaden the chip to match `new_2025` tags, and add tag facets (`on_a_stick`, `new_2025`, `fried`) as first-class filters.

5. **No food-crawl planner — favorites are isolated islands**
   `map_screen.dart:555` draws ONE polyline; focus chip at `:1110` holds one target. `/today` is event-only. My 5-stop hit list (Sweet Martha's, Mouth Trap, Big Fat Bacon, Pronto Pup, Tom Thumb) becomes 5 separate "Find on map" taps — no order, no total walk, no "next stop". **Fix:** turn favorited vendors into an ordered crawl with a multi-waypoint polyline; the walking-pace math at `map_screen.dart:1108` already exists.

## What works well

- **Menu prices are real and visible.** `vendor_detail_sheet.dart:149` shows a price-range chip; `:300` renders per-item prices in red. Bucket of Cookies $19, Big Fat Bacon $9, Pronto Pup $5.
- **Cash-only flag + Signature banner.** `vendor_detail_sheet.dart:132`, `:154` — this is how I decide if a 30-min line is worth it.
- **Walking ETA is chef's kiss.** `map_screen.dart:1132` at a realistic 1.1 m/s with a dashed polyline — exactly the pace I need.
- **Iconic vendors pinned at default zoom.** `map_screen.dart:1078` keeps Big Fat Bacon / Mouth Trap / Sara's visible without pinching in.
- **Sweet Martha's franchise dedupe.** `search_index.dart:148` collapses 3 locations into one result — clean.

## Missing features I'd want

1. **Food-crawl planner.** Drag-to-reorder favorites → multi-waypoint walking route → per-stop ETA + running $ total. Hooks already exist (`favoritesProvider`, walking polyline).
2. **Spend pacing.** "$73 of $120, 4 of 12 stops, ~28 min walk left." Prices are in `MenuItem.priceCents`; budget is one field.
3. **Photo per menu item.** `NewFood.image_url` exists but is always null. A real photo lets me dud-check before standing in line.
4. **Tag facets on the directory.** "`on_a_stick` + `new_2025`" across all vendors — the tags exist per menu item; the index just doesn't expose them as filters.
5. **Share-the-bite mode.** "I'll get Big Fat Bacon, you grab Cannoli Nachos, meet at Sweet Martha's in 12 min." A shareable 2-stop link is a small extension of the crawl planner that changes how I do the fair with a friend.
