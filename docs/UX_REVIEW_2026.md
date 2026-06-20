# MN State Fair App — UX Review & Agreed Plan (2026-06-13)

Produced by a 112-agent deliberation: 20 fairgoer personas + 10 expert lenses critiqued independently (208 raw issues), clustered into 29 canonical proposals, the top 16 went through a contentious 4-way debate (proponent vs. skeptic vs. accessibility guardian vs. pragmatist) + an impartial judge, then converged with explicit dissents.

## Executive summary
The app is structurally healthy and content-rich but shows one consistent pattern: **capabilities are built then hidden, and confidence is asserted beyond what the data supports.** The throughline of this plan is *finish and surface what already exists, honestly.* Three repeating failure modes:
1. **Built-but-unwired** — favorites is write-only with no view; the `dismissedStartHere` onboarding card renders nowhere; the rest-break/quiet-space resolver was gated behind a regex that missed every distress word; hearing-loop data sits as unsearchable prose; the persona engine never touches the Today screen.
2. **Dishonest confidence** — a "Save for offline — coming soon" tile that will never ship; an "accessible" badge `true` on 65 of 67 tagged buildings (so it can never warn); TTS that auto-speaks and diverges from the card it renders; walk-distances computed internally then withheld.
3. **Accessibility dead-ends** — the Map is a non-visual dead-end tab; Home status pills were tappable with no button role; section headers weren't marked as headers.

The agreed work is overwhelmingly **P1, S/M effort, reusing existing primitives** — wiring and honest copy, not new infrastructure. Every change carries binding accessibility gates. Where the app lacks verified data, it links out to the authoritative official source rather than fabricating.

## North-star principles (endorsed by all voices)
1. **Honesty over reassurance** — never assert confidence the data can't back. Unknown renders as a neutral, sourced fallback ("call Guest Services 651-288-4555 / official guide"), never a green default and never a scary red.
2. **Accessibility is a merge gate, not a phase** — every visual signal carries a real text label + Semantics (no color-only/icon-only), reflows at 1.6× text scale, honors reduce-motion + high-contrast; the Directory/list path is the canonical accessible spine at parity with the map. No accessibility regression ships.
3. **Reuse existing primitives over new infrastructure** — favorites, map focus/crawl polyline, directory live-region, InfoPill, `_walkingEta`, intent resolvers, persona scoring all already exist.
4. **Offline-first for on-grounds reality** — decision-grade content renders fully offline from bundled JSON; network (OSM tiles, photos, RSS, transit) is enhancement that degrades gracefully.
5. **Unofficial but trustworthy** — link out to authoritative sources for anything live/unverified; never impersonate the official app.
6. **Voice is additive, never a tax** — no need should *require* typing/speaking when a tap/filter/pin can answer it (helps Deaf/HoH, ESL, blind users).
7. **Time/distance phrased as honest advice** — walk times use "~4 min walk" (never bare meters); crowd guidance uses "typically/usually"; from-fair-center origins disclosed in text *and* spoken label.

## Agreed changes (ranked; consensus = unanimous/strong)
| # | Change | Pri | Effort | Serves |
|---|--------|-----|--------|--------|
| 1 | **Finish the quiet-space lifeline** — expand restBreak triggers to distress/sensory/ESL phrasing → existing resolver; Home "Find a quiet space" tile; "show nearest gate (gates are exits)" framing (never "fastest exit") | P1 | S | autistic, anxious, sensory, ESL, elderly, pregnant |
| 2 | **Honest accessibility data** — audit the 65/67 blanket `wheelchair_accessible:true`; keep `true` only when sourced, else neutral "not verified — call Guest Services"; add `accessibilityNotes` (sourced only); scooter pre-book/sell-out guidance | P1 | M | mobility/power-chair, blind, ESL, caregivers |
| 3 | **Deaf/HoH + TTS fixes** — TTS off by default + one-time opt-in; caption must render the *exact spoken string* (spoken/rendered diverge today); haptics on mic; `hearingLoop` attribute (Grandstand/Bandshell) searchable + map chip; ASL-request Ask intent (mailto + phone) | P1 | M | Deaf/HoH, blind (no TTS/screen-reader collision), all |
| 4 | **Crowd/timing guidance** — Ask intent + Plan card built only from official hours + calendar ("mornings usually quietest", "Midway peaks after 5 PM", weekends/Labor Day busiest); links to /faq + /schedule. *No* per-entity fabricated gauge | P1 | S | autistic/sensory, pregnant, mobility, family, elderly, ESL |
| 5 | **Walk-time pills everywhere** — surface "~N min walk" on directory rows + amenity pin sheets (reuse `_haversine`/`_walkingEta`); honest uncertainty marker; disclose from-center origin; one-shot location (no default continuous polling) | P1 | S | pregnant, elderly, anxious, blind, Deaf/HoH, ESL |
| 6 | **Group meeting points** — starrable meeting points (favorites namespace, verified coords only); "Meeting points" card; map highlight; nearest-meeting-point Ask intent; printable/shareable text export. Replaces the dead offline tile. Defer cross-device coordination to backend | P1 | S | families/groups, low-vision/sensory/cognitive, Deaf, ESL, dead-battery |
| 7 | **Screen-reader pass (scoped)** — Home status pills get button role (✅ done); detail-sheet focus-first; announce settled map filter count; richer pin labels; announce only settled voice transcript | P1 | S | blind/low-vision, switch/keyboard, ESL |
| 8 | **Map "List view" toggle → Directory** — accessible spine; default screen-reader users to list (not locked); fix `/map?focus=<id>` to move list focus instead of stranding on a silent canvas | P1 | S | blind/severe-low-vision, glare/tremor/one-handed, offline |
| 9 | **"Family & rest" map layer + Directory chips** — verified facets only (nursing rooms, quiet/sensory, wheelchair badge); Directory filter path at parity; provenance caveat. Reject fabricated facets (changing-table, AC, etc.) | P1 | S | nursing parents, families, Deaf, ESL, blind, sensory, mobility, elderly |
| 10 | **Transit trip support** — last-bus countdown (11:30 PM / 9:30 PM Labor Day from bundled data), closing-time banner, Gate 16 return section, official Park&Ride + Metro Transit deep-links; persona/toggle-gated. Reject in-app finder over 10-of-33 sample lots | P1 | S | car-free riders, esp. blind/elderly/sensory/ESL/lower-income |
| 11 | **Onboarding** — wire the built-but-hidden "Start Here" card (persisted dismiss) + persistent persona chip on Home; keep picker skippable (no forced modal) | P1 | S | first-timers, low-vision/ESL/elderly |
| 12 | **Surface Plan** — promote Plan into Home's quick-action grid + contextual "How to get there" deep-links; reject a 6th nav tab (shrinks targets/truncates labels at 1.6×) | P1 | S | first-time families, budget, disability personas (pre-arrival ADA/parking) |
| 13 | **Offline honesty + caching** — replace "coming soon" tile with a truthful "What works offline" list; photo timeout + `cached_network_image`; runtime OSM tile cache + branded solid fallback. Reject bundled tileset / "Download" toggle (OSM TOS) | P1 | S | all on-grounds dead-zone users |
| 14 | **Persona reaches Today** — extend persona biasing to Today (zero today); one labeled section header (`Semantics(header:true)` ✅ done on the widget); persona quick-actions/Ask suggestions for driver+transit. Reject fabricated kid-height/price-tier shortcuts | P2 | M | all personas; screen-reader/ESL (fewer swipes) |
| 15 | **"My Day" itinerary** — read-back view over the write-only favorites; chronological events + grouped vendors; favorites-only map layer; straight-line distance (hedged); text export. Defer multi-stop route (no path graph) | P1 | M | ESL/cognitive/sensory + all planners |

## Contested (resolved toward lower-risk option)
- **Plan in Home grid vs. a 6th nav tab** → keep it in the grid + Start Here card. A 6th tab on the flat nav shrinks daily touch targets and truncates labels at 1.6× — itself an a11y regression for the users the promotion claims to serve.
- **Spanish localization scope** → ship Phase-1 bilingual *chrome* (nav, filters, Plan headers, Ask prompts, Settings) via `.arb` + a language selector, with an honest "guide content is in English" disclosure. Defer translating the intent-engine keyword corpora (a Spanish match still returns English data — near-zero leverage vs. permanent multi-language maintenance). Overrules both "icons-only" and "full localization" (no-fabrication forbids unverified machine translation of allergen/accessibility strings).

## Rejected (and why)
- **Bundled offline OSM tileset / "Download for offline" toggle / TTL machinery** — OSM TOS hazard; build-pipeline + app-size cost; a runtime cache needs only an eviction cap. Deferred behind a licensed/self-generated tileset.
- **Per-entity crowd gauge** — no source/telemetry; a static label that never moves is fabrication. Crowd-sourcing deferred to the Firebase backend phase.
- **Structured accessibility matrix** (entrance/bathroom/slope/curb-cut fields) — requires a 322-acre physical survey; would ship 90% null or guessed. Granular-but-wrong is more dangerous than coarse-but-honest. Sourced facts go into the prose `accessibilityNotes` field.
- **Per-event captioned/interpreter badges** — the fair doesn't publish this; a stale "captioned" badge strands the exact Deaf user it targets. The ASL-request intent covers the real need.
- **In-app Park & Ride finder over the 10 sample lots** — file disowns the list as approximate/incomplete (~33 real lots); a finder over 10 looks authoritative while stranding riders. Deep-link the official finder.
- **Group check-in toggle / shareable URL / QR in v1** — single-device state is coordination theater; a URL with no server resolves to nothing; QR is invisible to blind users. Plain text + native share covers the backup. Deferred to backend.
- **Multi-stop walking route planner** — no walkable path graph (points + straight-line only); a polyline would cross buildings/fences with fabricated per-leg ETAs and mislead wheelchair/stroller users. Deferred behind a real path graph.
- Plus: map viewport spatial-scoping query, a 10th "wellbeing" persona, reduce-motion carousel rework (already respects it), and forced-onboarding/live-previews — all rejected as redundant, fabrication-prone, or regression-risk.

## Already implemented in this pass (verified against source + tests green)
- **#7** Home status pills now expose a real button role with descriptive labels (`home_screen.dart`) — fixes the unanimous WCAG 4.1.2 dead-end.
- **#14 precondition** `SectionHeader` title now `Semantics(header: true)` (`section_header.dart`) — screen-reader heading navigation.
- **#1 core** restBreak regex expanded to distress/sensory/ESL phrasing (`intent_engine.dart`) so the already-built quiet-space resolver is actually reachable; added a regression test in `test/services/intent_engine_test.dart`.

All 177 tests pass; `flutter analyze` clean on changed files.
