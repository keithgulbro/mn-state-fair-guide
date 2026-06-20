# Developer Onboarding — First Day

A 10-minute checklist for getting productive on this codebase. If you finish
this and can answer "how does Ask reach the map?" you're ramped up.

## 0. Before you clone

- Install **Flutter 3.44+** (`flutter --version` → Dart `3.12+`).
- Install Xcode 15+ and run `sudo xcode-select --install` for the CLI tools.
- Install Android Studio (for the SDK + emulator) or just the Android SDK
  command-line tools.
- Optional: an iOS simulator and an Android emulator already booted, so
  `flutter run` picks one without prompting.

## 1. Clone, install, run

```bash
git clone <repo-url> MN-State-Fair
cd MN-State-Fair
flutter pub get
flutter run            # picks whatever simulator/emulator is running
```

On iOS you'll see warnings about `flutter_tts` and `flutter_compass` not
supporting Swift Package Manager. That's expected — both install via
CocoaPods through `ios/Podfile`. Do not delete the Podfile.

If the app boots and you see the home digest with a "Pick a persona" soft
banner, you're good.

## 2. Run the tests

```bash
flutter test
```

You should see all suites pass. Map tests will log "400" tile-fetch errors —
that's Flutter's test `HttpClient` mock, not a real failure.

## 3. Where to read, in what order

Spend ~30 minutes here. Open each file, skim it, then move on.

1. **`README.md`** — what the app is and how it's wired. The "Architecture at a
   glance" and "Feature map" sections are the orientation.
2. **`docs/ARCHITECTURE.md`** — deeper tour: providers, scoping rules, search
   scoring math, intent engine, news service.
3. **`lib/main.dart`** — entry point. Notice the `MediaQuery` text-scale clamp
   (1.0×–1.6×) and the explicit light/dark themes.
4. **`lib/routing/app_router.dart` + `lib/routing/fair_shell.dart`** —
   `go_router` ShellRoute with nine destinations and a Material 3 NavigationBar.
5. **`lib/core/constants/fair_constants.dart`** — fair dates, center coord,
   bounds, zoom thresholds. Cheap to read, load-bearing.
6. **`lib/data/repositories/fair_repository.dart`** — the only thing that
   loads bundled JSON. Reads the shape tolerance + fallback logic.
7. **`lib/features/personas/persona.dart`** — seven personas, each with
   `searchHints`, `featuredCategories`, `skipsByDefault`. This is the framing
   most other screens defer to.
8. **`lib/features/map/map_screen.dart`** — densest file in the app. Pair it
   with `lib/features/map/map_focus.dart` to understand the cross-screen
   focus handoff.
9. **`lib/services/intent_engine.dart`** — deterministic on-device NLU. Read
   the intent kinds list and one or two resolvers.
10. **`lib/features/search/search_index.dart`** — unified fuzzy index. The
    strict-AND filter + dedupe rules are subtle.
11. **`lib/core/widgets/widgets.dart`** — barrel export for the design system.
    Always import from here, never reach into individual widget files.

## 4. Find your way around

```
lib/
  main.dart                       entry, theme bootstrap, text-scale clamp
  routing/                        go_router + ShellRoute + NavigationBar shell
  core/
    constants/fair_constants.dart fair center, bounds, dates, zoom thresholds
    theme/                        FairColors, FairTheme, FairTypography
    widgets/                      design system (import via widgets.dart)
  data/
    models/                       Building, Vendor, FairEvent, NewFood, FairInfo, LivestockExhibit
    repositories/                 FairRepository — the only JSON loader
  services/
    intent_engine.dart            on-device NLU
    voice_service.dart            speech_to_text + flutter_tts wrapper, sealed VoiceState
    news_service.dart             RSS aggregator + 2h cache + seed fallback
    location_service.dart         geolocator wrapper, 5-value permission enum
  features/
    home/, map/, directory/, ai_assistant/, today/, plan/, news/,
    settings/, personas/, search/
assets/data/                      bundled JSON (each leads with a _meta block)
test/                             mirrors lib/ layout
docs/                             ARCHITECTURE.md, ONBOARDING_DEV.md (this file)
```

## 5. Conventions you'll see everywhere

- **Riverpod 2.x only.** No `provider` package, no `bloc`. Providers are
  declared next to the thing they expose.
- **`Persona?` is nullable on purpose.** The app is usable without picking
  one. Default to "no persona = show everything" branches.
- **Empty states, not crashes.** If a JSON file is missing, the repository
  returns an empty list; the affected screen renders its empty state. Match
  this pattern when you add new data.
- **`FairCard` + `FairAppBar` + `FairButton`** are the standard chrome. Don't
  hand-roll Material widgets when one of these will do.
- **Tap targets ≥ 48dp.** The voice button is 72dp. Don't shrink them.
- **Plain-English copy** at ~5th-grade reading level. Avoid jargon in user-
  facing strings.

## 6. Common gotchas

- **Don't `cd` into `lib/` and grep for "API_URL".** There isn't one. The
  only network calls are RSS in `news_service.dart` and OSM tiles in the map.
- **`new_foods_2026.json` is intentionally empty** (placeholder until the
  official list publishes). The repository falls back to
  `new_foods_2025.json`. Don't "fix" the empty file.
- **Map tile 400s in tests** are Flutter's HTTP mock, not a real failure.
- **iOS pod warnings** for `flutter_tts` and `flutter_compass` are expected.
- **Persona picker is a soft prompt**, not a hard onboarding gate. The home
  screen banner (around `home_screen.dart:554`) is the entire flow.
- **Map handoff goes through `mapFocusProvider`.** If you want to deep-link a
  pin from anywhere, call `ref.read(mapFocusProvider.notifier).focusVendor(v)`
  then `context.go('/map')`. Don't try to pass it through go_router state.
- **JSON shape tolerance is deliberate.** `FairRepository._loadList` accepts
  both `[…]` and `{ "<key>": […] }`. If you add a new JSON file, follow the
  wrapped-object pattern with a `_meta` header.
- **Voice on desktop/web is a no-op.** `VoiceService` throws
  `VoiceUnavailable` synchronously on unsupported platforms so the UI can
  fall back to typed input without awaiting.
- **Never overwrite `_meta.scrape_date`** when editing a JSON file by hand —
  bump it to today's date so the next scraper knows what it's looking at.

## 7. Making your first change

A safe first PR:

1. Pick a persona that's missing a `searchHint` you'd actually use.
2. Add it to `lib/features/personas/persona.dart`.
3. Update `test/features/personas/persona_test.dart` if needed.
4. `flutter test` and `flutter run` to confirm the chip shows up on Ask.

A more interesting first PR:

1. Add a new field to `assets/data/buildings.json` (e.g. `phone_number`).
2. Plumb it through `lib/data/models/building.dart` and `building_detail_sheet.dart`.
3. Add a row to the test fixture in `test/data/repository_test.dart`.

## 8. Where to ask for help

- Architecture or "how does X reach Y" → read `docs/ARCHITECTURE.md` first.
- Riverpod conventions → look at any existing `*_notifier.dart` for the pattern.
- Design system → `lib/core/widgets/widgets.dart` is the menu.
- Data shape → the JSON files in `assets/data/` are authoritative; the models
  in `lib/data/models/` mirror them.

Welcome aboard.
