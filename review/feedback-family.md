# Family with kids feedback

Two kids, one stroller, one meltdown brewing. I opened the app needing a
bathroom with a changing table in under 90 seconds. Here's what hurt.

## Top 5 critical friction points

### 1. "Nearest restroom / nursing room" is not one tap from anywhere
`map_screen.dart:380-406` — control stack is Center-on-me, Center-on-fair,
Filter. No "nearest bathroom". To get one: tap Filter, scroll past 14
categories (`category_filter.dart:12-35` — restroom is the 16th chip), tap
"None", tap "Restrooms", tap Done, then eyeball pins. Six taps with a 4yo
doing the pee dance. Data is rich — two real nursing rooms at
`buildings.json:793` and `:804` with `nursing_room: true` — but no shortcut.
**Fix:** FAB triad (restroom, first aid, nursing room) that auto-routes to
the closest of each.

### 2. Ask has no "changing table / nursing room" intent
`lib/services/intent_engine.dart` covers baby animals, lost kids, generic
restrooms — but `grep -i "nursing\|changing\|stroller"` returns zero. So
"where's the closest changing table" falls to unknown. The data literally
says "changing table" at `buildings.json:796,807`.
**Fix:** add a `nursing_changing` intent ranking `nursingRoom: true`
buildings by haversine.

### 3. Family persona is invisible on Home — and barely helps when picked
`home_screen.dart` reads `personaProvider` but renders no switcher (picker
lives at a separate route). When family IS selected, the only effects are
filtering alcohol foods (`:809-811`) and reordering events (`:1036-1056`).
The Shortcuts grid (`:549-577`) stays "Find food / Map / What's on / Ask"
— never kid-shortcuts.
**Fix:** persona should swap the 2×2 quick-actions grid.

### 4. No stroller / shade / "strollers prohibited" data
`lib/data/models/building.dart` has `wheelchairAccessible` and `nursingRoom`
— nothing for `strollerFriendly`, `strollersProhibited`, or `shaded`. The
Building sheet (`building_detail_sheet.dart:111-130`) will cheerfully say
"wheelchair accessible" while I'm about to be turned away with my Bob
jogger. `category_filter.dart` has no `family` aggregate either — I have to
mentally OR kidway + midway + livestock.
**Fix:** add `strollerAllowed`/`shaded` fields + a "Family essentials"
composite chip.

### 5. Today dumps everything; no "kid-energy by time" view
`today_screen.dart:81-89` sorts every event by time. With 57 entries
(12 daily parades + 11 Grandstand concerts + judging), I cannot filter to
"kid shows in the next 90 min". Family persona
(`persona.dart:101`) features `kidway, midway, livestock, entertainment` —
Today ignores persona entirely.
**Fix:** persona-aware Today + a "Next up for kids" rail.

## What works well

- **Nursing-room badge** (`building_detail_sheet.dart:120-125`) — exactly
  the right language and color. I just can't find the building first.
- **Lost-child intent** (`intent_engine.dart:439-459`) shouts "tell any
  uniformed staffer right away" in bold. Calm, correct, doesn't bury the
  lede. The one place the app nails a stressed parent.
- **Walking ETA** (`map_screen.dart:1108`) uses a stroller-realistic
  1.1 m/s pace — finally an app that doesn't promise 3 minutes.
- **Kidway is an always-on anchor pin** (`map_screen.dart:467`) so my kid
  can point and say "I want THAT" at default zoom.

## Missing features I'd want

1. **"Closest restroom / nursing room / first aid" FAB triad** on the map.
2. **Stroller-rental locator** (real fair: Lulu's). Zero mentions of
   "stroller" or "Lulu" in `lib/` or `assets/`.
3. **"Quiet break" finder** — shaded picnic spot or A/C building near me.
   Model has no `shaded` field; my overheated 4yo cares.
4. **Lost-child action accessible without typing** — long-press app icon
   or persistent Home banner when family persona is active.
5. **Persona-aware Shortcuts grid** — Family picks should swap the 2×2 to
   Kidway / Nearest restroom / Nursing rooms / Lost child.
