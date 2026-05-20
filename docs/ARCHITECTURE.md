# Architecture

A deeper tour for engineers working in this repo. The README covers what the
app does and how to run it; this document covers how it's wired together.

## App entry

`lib/main.dart` is small on purpose. It:

1. Calls `WidgetsFlutterBinding.ensureInitialized()` and sets a transparent
   status bar via `SystemChrome.setSystemUIOverlayStyle`.
2. Wraps the app in a `ProviderScope` (Riverpod root).
3. Configures `MaterialApp.router` with `FairTheme.light()` / `FairTheme.dark()`
   and `themeMode: ThemeMode.system`.
4. Installs a `MediaQuery` builder that clamps `textScaler` to `1.0`–`1.6`.
   This is the single source of truth for the text-scale ceiling — layouts
   are tested up to 1.6× and that's what the clamp enforces.

Themes are built in `lib/core/theme/fair_theme.dart`. The `ColorScheme` is
constructed by hand (not `ColorScheme.fromSeed`) so light and dark both pull
from the same Minnesota palette in `lib/core/theme/fair_colors.dart`.

## Routing

`lib/routing/app_router.dart` exposes `appRouterProvider`, a Riverpod
`Provider<GoRouter>`. There's a single `ShellRoute` wrapping eight top-level
destinations; the shell (`lib/routing/fair_shell.dart`) renders a Material 3
`NavigationBar` with five visible tabs and three sibling routes reachable via
in-screen navigation.

| Path        | Name      | Screen                                      |
|-------------|-----------|---------------------------------------------|
| `/`         | home      | `lib/features/home/home_screen.dart`        |
| `/map`      | map       | `lib/features/map/map_screen.dart`          |
| `/directory`| directory | `lib/features/directory/directory_screen.dart` |
| `/ask`      | ask       | `lib/features/ai_assistant/ask_screen.dart` |
| `/today`    | today     | `lib/features/today/today_screen.dart`      |
| `/news`     | news      | `lib/features/news/news_screen.dart`        |
| `/persona`  | persona   | `lib/features/personas/persona_picker_screen.dart` |
| `/settings` | settings  | `lib/features/settings/settings_screen.dart` |

The shell's selected-tab logic uses prefix matching so `/directory/<id>`
still highlights the Find tab.

## State

Riverpod (`flutter_riverpod ^2.5`) is the only state management library.
Conventions:

- Providers are declared next to the thing they expose, never in a central
  `providers.dart`.
- `Provider<T>` for pure singletons (services, controllers).
- `FutureProvider<T>` for one-shot async hydration (fair data, intent engine).
- `StreamProvider<T>` for the position stream.
- `StateNotifierProvider<N, S>` for mutable user state (persona, voice).

Key providers and where they live:

| Provider                      | Location                                            |
|-------------------------------|-----------------------------------------------------|
| `appRouterProvider`           | `lib/routing/app_router.dart`                       |
| `fairRepositoryProvider`      | `lib/data/repositories/fair_repository.dart`        |
| `fairDataProvider`            | `lib/data/repositories/fair_repository.dart`        |
| `searchIndexProvider`         | `lib/features/search/search_index.dart`             |
| `intentEngineProvider`        | `lib/services/intent_engine.dart`                   |
| `voiceServiceProvider`        | `lib/services/voice_service.dart`                   |
| `voiceStateProvider`          | `lib/services/voice_service.dart`                   |
| `locationServiceProvider`     | `lib/services/location_service.dart`                |
| `currentPositionProvider`     | `lib/services/location_service.dart`                |
| `locationPermissionProvider`  | `lib/services/location_service.dart`                |
| `newsServiceProvider`         | `lib/services/news_service.dart`                    |
| `newsFeedProvider`            | `lib/services/news_service.dart`                    |
| `personaProvider`             | `lib/features/personas/persona_notifier.dart`       |
| `sharedPreferencesProvider`   | `lib/features/personas/persona_notifier.dart`       |

Scoping rules: all providers live in the root `ProviderScope`. We do not use
nested scopes — tests override providers via `ProviderScope(overrides: […])`.

## Data layer

`FairRepository` (`lib/data/repositories/fair_repository.dart`) loads the
bundled JSON exactly once and caches it in `FairData`. The repository is
defensive:

- A missing file → empty list, screen renders an empty state.
- A malformed row inside an otherwise good file → that row is dropped, the
  rest of the list loads.
- The list key can be top-level (`[…]`) or wrapped (`{ "buildings": […] }`)
  — both shapes are accepted. The leading `_meta` block is stripped.
- `new_foods_2026.json` falls back to `new_foods_2025.json` when this year's
  list hasn't been published.

`FairData` constructs `buildingById` and `vendorById` lookups at construction
so feature code can do O(1) joins (e.g. event → building).

JSON schemas are not formally specified — point at the files themselves:

```
assets/data/buildings.json           assets/data/events.json
assets/data/vendors.json             assets/data/new_foods_2026.json
assets/data/fair_info.json           assets/data/news_seed.json
assets/data/gates_and_parking.json   assets/data/livestock.json
assets/data/rides_attractions.json
```

## Map

`lib/features/map/map_screen.dart` is a `flutter_map ^7.0` canvas centered
on `FairConstants.fairCenter` (44.9806°N, -93.1697°W) and bounded by
`fairSouthWest` / `fairNorthEast`. Tiles come from the OpenStreetMap
standard tileset; attribution is rendered as a layer above the tiles.

Rendering layers, bottom to top:

1. OSM raster tile layer.
2. Cream-wash overlay (`_polygonFillFor` neutralizer so the fair shape pops).
3. Building polygons — each colored by `Building.category`.
4. Building pins (always shown above zoom 14.5).
5. Vendor pins — only "signature" vendors at low zoom; all vendors at zoom ≥ 17.
6. `flutter_map_location_marker` "you are here" dot (when permission granted).
7. Polygon labels (only at zoom ≥ 17 to avoid clutter).

Cluster / declutter rules live as constants in `_MapState`:

```
_labelZoomThreshold     = 17.0   // reveal building labels
_allVendorsZoomThreshold = 17.0  // show every vendor, not just signatures
```

Camera moves go through a hand-rolled `AnimationController` tween in `_flyTo`
because `flutter_map` 7 has no built-in `animateTo`.

`LocationService` (`lib/services/location_service.dart`) wraps `geolocator`
and reduces `LocationPermission` to a five-value enum (`granted`, `denied`,
`deniedForever`, `serviceDisabled`, `unavailable`) so the UI never has to
care about the iOS/Android permission delta. The position stream yields a
`getLastKnownPosition` value first for instant blue-dot, then switches to
live updates with a 3-meter distance filter.

## Search

`lib/features/search/search_index.dart` builds a unified index over
buildings + vendors + menu items + events + new foods. Each document keeps a
normalized lowercase haystack and a token set.

Scoring uses `fuzzywuzzy` ratios:

- `partialRatio(query, haystack) * 0.55` — substring tolerance for typos.
- `tokenSetRatio(query, haystack) * 0.45` — word-order and stopword
  independence.
- **Strict AND** filter: every whitespace token in the query must hit the
  haystack at partial-ratio ≥ 80 (or as a literal substring). This stops
  "sweet cookies" from returning random "sweet potato" stalls.
- **Title-word boost**: +5 per token that appears literally in the title,
  capped at +20.
- **Exact title match**: +20.
- **Signature item boost**: +8 for menu items flagged as a vendor's
  signature.
- **Building edge**: +2 so buildings outrank menu-item hits on ties.

Hit kinds are `building`, `vendor`, `event`, `newFood`, `menuItem`. Dedupe
groups every result from the same vendor (or `franchiseId`) into one
"family" and caps that family at 2 entries in the top-N, so a vendor with
12 menu items doesn't dominate the page.

## AI assistant

The Ask screen pairs two services:

**`VoiceService`** (`lib/services/voice_service.dart`) is a thin wrapper
around `speech_to_text` and `flutter_tts`. It publishes a sealed
`VoiceState` union (`VoiceIdle`, `VoiceListening`, `VoiceProcessing`,
`VoiceSpeaking`, `VoiceError`) through `voiceStateProvider` so any widget
can subscribe to "mic state" without owning the plugins. On unsupported
platforms (desktop, web, headless tests) it throws `VoiceUnavailable`
synchronously so the UI can present typed input without waiting on a
swallowed Future.

**`IntentEngine`** (`lib/services/intent_engine.dart`) is a deterministic,
on-device NLU. It pattern-matches the utterance against keyword regexes and
then queries the already-loaded `FairData`. The intent kinds are:

```
findVendor   findBuilding   findFood       whatsHappening
whensTheConcert   bathroomNearby   firstAidNearby
newFoods   askFairHours   smalltalk   unknown
```

Intent detection is ordered — specific kinds (concerts, first aid) are
checked before generic ones. Each resolver returns an `IntentResult` with a
spoken answer, a rich Markdown answer, and a list of `AssistantAction`
side-effects (`show_on_map`, `open_directions`, `open_url`, `open_menu`,
`search_instead`). The shape `String → IntentResult` is deliberately
LLM-friendly: when we eventually want to swap in a remote model, the call
sites don't change.

`ConversationNotifier`
(`lib/features/ai_assistant/conversation_notifier.dart`) keeps the last few
turns in memory so the screen can re-render history; nothing is persisted.

## News service

`NewsService` (`lib/services/news_service.dart`) aggregates four curated RSS
feeds (MN State Fair official, MPR News, Star Tribune, Bring Me The News),
merges them with `assets/data/news_seed.json`, deduplicates by URL (falling
back to lowercased title), and caches the result in `SharedPreferences`
under `news_cache_v1` with a 2-hour TTL.

Failure modes:

- Any single feed failing → skip it, others continue.
- All feeds failing → seed-only list is still returned.
- Cache stale → refetch; cache fresh → serve from disk.

The RSS parser is regex-based on purpose: feeds are well-formed enough for
tag extraction and the dependency cost of a full XML library wasn't worth
it.

## Theming

The Minnesota palette is hand-built in `lib/core/theme/fair_colors.dart` —
barn red, corn yellow, lake blue, pine green, butter, midway pink, dirt
brown, plus night/cream surface neutrals. Each branded color has light /
default / dark variants so we can place text on any of them with adequate
contrast.

`FairTheme._build(brightness)` constructs a Material 3 `ColorScheme`
explicitly (not via `fromSeed`) so the dark theme is a curated pair of the
light theme rather than an automatic re-tint. Typography is configured in
`lib/core/theme/fair_typography.dart` (Fraunces for display, Inter for
body, both via `google_fonts`).

## Personas

Seven personas are defined in `lib/features/personas/persona.dart` as `const`
static fields on `Persona`:

```
explorer  foodie  family  teen  livestock  music  accessibility
```

Each persona carries `searchHints`, `featuredCategories`, and
`skipsByDefault`. The home digest uses `featuredCategories` to bias which
sections show up; the directory screen uses `searchHints` to populate quick
prompts; the intent engine uses persona context as a tie-breaker when
scores are close.

`PersonaNotifier` persists the selection in `SharedPreferences` under
`persona_v1`. During first-frame hydration a `_DummyPrefs` stand-in lets
the UI render the "pick a persona" state immediately rather than waiting on
disk.

## Testing

The suite is in `test/` and currently contains 27 tests across these files:

```
test/data/repository_test.dart
test/features/ai_assistant/ask_screen_test.dart
test/features/directory/directory_screen_test.dart
test/features/map/map_screen_test.dart
test/features/search/search_index_test.dart
test/services/intent_engine_test.dart
test/widget_test.dart
test/widgets/category_chip_test.dart
test/widgets/fair_button_test.dart
test/widgets/search_bar_field_test.dart
```

Covered well: the repository's tolerance to shape variants, the intent
engine's category routing and scoring, the search index's strict-AND
filtering and dedupe, and the basic shape of the directory and map screens.

Not covered: real device flows for voice and location (both depend on
platform channels), full polygon-label rendering on the map, and the news
service's RSS parser against live feeds.

Known noise: the map screen tests log "400" errors for tile fetches.
Flutter's test binding mocks `HttpClient` in a way that 400s any external
GET, including OSM tile requests. This is expected and does not indicate a
test failure.

Run the suite with:

```bash
flutter test
```

## Build + ship

Standard Flutter release flow. Detailed steps are in the upstream docs and
not duplicated here; the project-specific notes are:

- **Android signing** — the upload keystore is not in the repo. Drop your
  `key.properties` next to `android/gradle.properties` and point
  `android/app/build.gradle.kts` at it. Then `flutter build appbundle`.
  Permissions required at install: `INTERNET`, `ACCESS_FINE_LOCATION`,
  `RECORD_AUDIO`.
- **iOS provisioning** — open `ios/Runner.xcworkspace`, set your team in
  Signing & Capabilities, then `flutter build ipa`. The mic and location
  usage strings already live in `ios/Runner/Info.plist`.
- **Web** — builds with `flutter build web`, but the voice + location paths
  degrade gracefully (see `VoiceService._defaultPlatformSupported`).

Upstream references:

- Android release: https://docs.flutter.dev/deployment/android
- iOS release: https://docs.flutter.dev/deployment/ios
