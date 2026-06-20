# Minnesota State Fair

A Flutter app for iOS and Android that turns the Great Minnesota Get-Together
into something you can actually navigate. It ships with a custom design system,
an offline-first data layer, an in-app map of the fairgrounds, and a voice-
driven AI guide that answers things like "where's the closest cheese curds?"
without making a single network call.

The app supports light + dark mode, works without a signal once data is
hydrated, and is built around AAA-contrast colors, oversized tap targets, and
plain-English copy so it's usable by a kid, a grandparent, or a fairgoer
holding three corn dogs.

## What it does

- **Home digest** — a glanceable feed of "what's happening right now", biased by your chosen persona.
- **Map** — full-bleed OpenStreetMap canvas with building polygons, vendor pins, restrooms, first aid, and a you-are-here dot.
- **Find** — fuzzy search across buildings, vendors, menu items, events, and new foods, with quick-filter chips.
- **Ask** — voice or text questions answered by an on-device intent engine ("when's the concert tonight?", "where's the nearest restroom?").
- **Today** — the day's schedule of concerts, judgings, demos, and special days.
- **News** — aggregated stories from official + Minnesota outlets, cached for offline.
- **Personas** — pick one of nine lenses (first-time fairgoer, foodie, family with kids, teen, livestock + 4-H, music lover, accessibility-first, driving here, taking transit) that bias the home digest and search.
- **Settings** — switch persona, manage favorites, jump to accessibility info, see credits.

## Quick start

Requires Flutter 3.12+ (Dart 3.x). The pinned constraint lives in `pubspec.yaml`.

```bash
flutter pub get
flutter run                # auto-picks the running simulator/emulator
flutter run -d ios         # explicit iOS
flutter run -d android     # explicit Android
flutter test               # run the suite
```

Platform notes:

- **iOS** — microphone and location usage strings already live in `ios/Runner/Info.plist`. First launch will prompt for both.
- **Android** — `android/app/src/main/AndroidManifest.xml` declares `INTERNET`, `ACCESS_FINE_LOCATION`, and `RECORD_AUDIO`.
- **Desktop / Web** — the app builds, but the voice service is a no-op (the Ask screen falls back to typed input) and `geolocator` won't return a position.

## Project layout

```
lib/
  main.dart                  # entry point, theme bootstrap, text-scale clamp
  routing/                   # ShellRoute + go_router config
  core/
    constants/               # fair center, bounds, zoom thresholds, brand strings
    theme/                   # FairColors palette + Material 3 ColorScheme
    widgets/                 # shared design system (see table below)
  data/
    models/                  # Building, Vendor, FairEvent, NewFood, FairInfo
    repositories/            # FairRepository — loads assets/data/*.json once
    sources/                 # (reserved for live data sources)
  services/
    intent_engine.dart       # on-device NLU for the AI assistant
    voice_service.dart       # speech_to_text + flutter_tts wrapper
    news_service.dart        # RSS aggregator + cache + seed fallback
    location_service.dart    # geolocator wrapper, permission-state mapping
  features/
    home/                    # /     digest screen
    map/                     # /map  polygons, pins, sheets
    directory/               # /directory  fuzzy search + favorites
    ai_assistant/            # /ask  voice + text Q&A
    today/                   # /today schedule
    news/                    # /news RSS feed
    personas/                # /persona  picker + persona model
    settings/                # /settings  preferences + help
    search/                  # SearchIndex (used by directory + home)
    onboarding/              # first-run state
    events/, foods/          # supporting feature folders
assets/
  data/                      # JSON seed data (buildings, vendors, events, …)
  images/, icons/, map/      # static art
```

## Design system

All shared widgets are re-exported from `lib/core/widgets/widgets.dart`. Import
the barrel rather than reaching into individual files.

| Widget                  | What it's for                                              |
|-------------------------|------------------------------------------------------------|
| `FairAppBar`            | SliverAppBar with red→yellow gradient, used on hero screens |
| `FairButton`            | 56dp pill button, four variants (primary/secondary/ghost/danger) |
| `FairCard`              | Workhorse card with optional accent stripe + category color |
| `CategoryChip`          | Color-coded chip for filter rows and inline tags           |
| `InfoPill`              | Compact icon + label fact ("5 min walk", "$8", "New 2026") |
| `SearchBarField`        | 24dp-rounded input with leading search icon + trailing mic |
| `AccessibleVoiceButton` | 72dp circular mic button with listening pulse              |
| `AnnouncementBanner`    | Butter-yellow "heads up" bar for the top of a screen       |
| `SectionHeader`         | Section title + optional subtitle + "See all →"            |
| `PersonaQuickAction`    | Oversized 2-up tile for home-screen intents                |
| `LoadingSkeleton`       | Shimmer rounded-block primitive for loading states         |
| `EmptyState`            | Friendly empty list + optional CTA                         |
| `MnMotif`               | CustomPainter loon / pine / lake hairline accents          |

## Data

All bundled fair data lives under `assets/data/` as plain JSON. The repository
is `lib/data/repositories/fair_repository.dart` — it loads each file once and
caches the result. If a file is missing or empty, the affected screens render
their empty state rather than crashing.

```
assets/data/buildings.json          buildings + polygons + categories
assets/data/vendors.json            food / drink / merch vendors + menus
assets/data/events.json             schedule, concerts, judgings, parades
assets/data/new_foods_2026.json     this year's new foods (falls back to 2025)
assets/data/new_foods_2025.json     prior year as a fallback
assets/data/fair_info.json          dates, hours, gates, tagline
assets/data/gates_and_parking.json  gate locations, parking lots, shuttles
assets/data/livestock.json          species, judging schedule
assets/data/rides_attractions.json  Midway, Kidway, Skyride, Giant Slide
assets/data/news_seed.json          curated stories for offline fallback
```

To refresh data, edit the JSON in place — no codegen, no migrations. Each
file's `_meta` block records the source URL and scrape date; keep that
honest. The repository tolerates both `[…]` and `{ "items": [...] }` shapes.

**Coordinate accuracy.** Every georeferenced item (buildings, vendors, rides,
gates) is verified to ~10 ft against OpenStreetMap building-footprint centroids
and the official fairgrounds map; building polygons are recentered on their
points (points are authoritative — never recenter a point on its placeholder
polygon). Parking lots and portable Midway/Kidway rides are inherently
approximate (the rides relocate yearly) and are flagged rather than given false
precision. When the current year's data isn't published yet (e.g. the 2026 new
foods), the app falls back to the prior year and labels it as such — it never
presents last year's list as this year's.

## Accessibility

What's already in place:

- **Tap targets** ≥ 48dp everywhere; the voice button is 72dp.
- **AAA contrast** on body text in both light and dark themes (palette in `lib/core/theme/fair_colors.dart`).
- **Text scaling** clamped 1.0×–1.6× in `main.dart` so layouts don't shatter at the system maximum.
- **Voice in + out** via `speech_to_text` and `flutter_tts` — the Ask screen always offers a typed fallback when the mic is denied or unavailable.
- **Plain-English copy** at roughly a 5th-grade reading level.
- **Semantic labels** on every icon-only button (mic, dismiss, "show on map").
- **Persona: Accessibility-first** biases the home digest toward restrooms, first aid, accessible parking, quiet rooms, and wheelchair rental.

Still TODO:

- VoiceOver / TalkBack pass-through of map polygon labels.
- Reduced-motion variants of the home gradient and the listening pulse.
- High-contrast theme toggle separate from system dark mode.

## License + credits

- Map tiles via [OpenStreetMap](https://www.openstreetmap.org/copyright). Attribution is rendered on the `/map` screen.
- Fair information sourced from [mnstatefair.org](https://www.mnstatefair.org/). Each JSON file's `_meta.source_urls` records its provenance.
- "The Great Minnesota Get-Together" is a registered trademark of the Minnesota State Agricultural Society; used here descriptively.
