# Accessibility-first feedback

Power wheelchair; spouse has sensory sensitivity. I check parking, routes, restrooms, quiet zones, ASL.

## Top 5 critical friction points

### 1. Accessibility prefs are dead code
`lib/features/settings/preferences.dart:13-30` defines `textScale`, `reduceMotion`, `highContrast`, `alwaysAutoSpeak`. `appPreferencesProvider` is **never read** anywhere in `lib/` (grep returns only the definition). `lib/main.dart:42-48` clamps OS textScaler to 1.0–1.6 and ignores the in-app pref — a low-vision user who maxes iOS Dynamic Type past 160% gets capped. `settings_screen.dart:40-87` exposes zero toggles.
**Fix:** add a "Display & motion" group with switches for high contrast, reduce motion, and a 0.85–2.0 text-size slider. Read the pref in `main.dart`'s builder. High-contrast palette must meet **WCAG 2.2 SC 1.4.3** (4.5:1 body, 3:1 large/UI).

### 2. `wheelchairAccessible` is meaningless — every building is `true`
`lib/data/models/building.dart:18` defaults to `true`; `grep "wheelchair_accessible.*false" assets/data/buildings.json` returns **0 hits**. So `building_detail_sheet.dart:111-119` *always* renders the green check. I trust none of it. The real fairgrounds have gravel-yard barns, the Skyride, raised stages.
**Fix:** swap the boolean for an enum (`fullyAccessible | rampOnly | gravel | stairsOnly | notAccessible`) plus flags for `quietZone`, `serviceAnimalRelief`, `companionRestroom`. Use neutral language ("Gravel — power chairs OK with care").

### 3. Vendor pins are 30pt — below the 44pt minimum
`lib/features/map/map_pin.dart:31-32` uses 26 (compact) / 32. `map_screen.dart:602` sets vendor `Marker` width/height to **30** unless selected. **WCAG 2.5.5 AAA: 44×44; Apple HIG 44pt; Material 48dp.** With reduced fine motor control I miss and the map pans instead.
**Fix:** keep the visual disc compact, but wrap the `GestureDetector` in `map_screen.dart:654-658` and `:688-692` in a transparent `SizedBox(width: 44, height: 44)`. Bump to 48 when `MediaQuery.accessibleNavigation` is true.

### 4. No accessible-route layer, no quiet-zone overlay, no ASL marker
`lib/features/map/category_filter.dart:12-35` defines 22 categories — none for `accessible_route`, `quiet`, `companion_restroom`, `ada_parking`, `asl_event`, `mobility_rental`. The data already has `sensory-friendly-room`, `wheelchair-rental-west/north`, `nursing-mothers-pavilion` (`buildings.json:835-862`) but they bucket into generic `info` pins — invisible unless I know to search.
**Fix:** add a sticky "Accessibility" filter chip that toggles derived layers. Use a distinct **pin shape**, not color — **WCAG SC 1.4.1, don't rely on color alone**. Add an "Accessible route" polyline mode that prefers paved streets (Cosgrove, Dan Patch) over gravel lanes.

### 5. Plan screen's Accessibility section is a five-row brochure
`plan_screen.dart:819-883` lists five static rows ("ADA parking at all on-site lots", "ASL interpreters available by request") — no addresses, no hours, no "show on map", no request flow. CTA at line 236 bounces me out to Safari. Real fair process: **ASL must be requested 2 weeks ahead**; rentals are first-come-first-served. None of that surfaces. `_AccessibilityList` rows also have no `Semantics(label:)` — VoiceOver double-reads.
**Fix:** make each row tappable into a sub-sheet with address, hours, "Find on map" via the existing `mapFocusProvider` (`map_screen.dart:294`). For ASL, a `mailto:` deep-link pre-filled with date + event + deadline.

## What works well

1. **Detail sheet has the right primitives** — `_MetaRow` in `building_detail_sheet.dart:310-344` uses a positive/warning tone enum. Skeleton solid; data is the problem.
2. **Plan screen is skim-friendly** — `plan_screen.dart:182-227` transport rows are 14pt padded with big icons and pill labels.
3. **Pin Semantics labels exist** — `map_screen.dart:651, 684` set `Semantics(button: true, label: '${name}, ${cat.label}')`. Good VoiceOver baseline.
4. **Persona intent is correct** — `persona.dart:161-183` boosts `restroom/firstaid/info/transit/gate` and seeds "Wheelchair rental" + "Quiet room" hints. Wiring stops there.
5. **Text scaler respected, not crushed** — `main.dart:42-48` clamps but doesn't disable, so 160% iOS Dynamic Type still flows.

## Missing features I'd want

1. **Accessible-route polyline** that prefers paved streets; toggle on `_ControlStack` (`map_screen.dart:709`) as a fourth circle button.
2. **Sensory-rest layer** surfacing `sensory-friendly-room` + nursing rooms + low-stim seating as a persistent "Need a break?" shortcut.
3. **ASL request flow** — per-event ASL badge + "Request ASL" CTA opening a pre-filled email with the 2-week deadline ("Submit by Aug 13 for an Aug 27 show").
4. **Accessible-stall live status** — even a stale "Last reported open" timestamp on each restroom beats nothing when I'm 8 minutes away.
5. **Sensory load preview on events** — small "High noise / strobe / crowd density" annotation on `_EventRow` (`home_screen.dart:1059`) so we can skip the 2 PM parade.

Bottom line: the app *almost* respects me. Persona exists, data has the fields, prefs class is written — it just isn't plumbed through.
