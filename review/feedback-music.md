# Music lover feedback

100+ outdoor shows under my belt. The Grandstand is *the* reason I'm here tonight — I bought Bonnie Raitt tickets the morning they dropped. Here's where this app helps, and where it leaves me texting friends.

## Top 5 critical friction points

1. **Tonight's show is buried under cookies and parking copy.**
   `lib/features/home/home_screen.dart:128-145` — Home leads with "New foods of 2026," then generic "Coming up." The Grandstand headliner — the single most time-sensitive thing in my day — isn't called out. The "Plan your visit" hero (line 246) uses a Grandstand crowd photo but routes to parking copy, not tonight's show.
   **Fix:** On show nights, swap the status card for "Tonight at the Grandstand": artist, set time, opener, ticket pill, Tickets + Show-on-map.

2. **No filter on Today — concerts mixed with crop-art judging.**
   `lib/features/today/today_screen.dart:83-95` builds one flat list with zero category chips. I scroll past horse shows to find what time the music starts.
   **Fix:** Chip row at top of Today — Concerts · Free music · Parades · Animals — and a Music view showing Grandstand + every stage.

3. **Set times are headliner-only — no doors, no opener time.**
   `assets/data/events.json:14-26` lists Bonnie Raitt 19:00–22:30 with the opener (Jon Cleary) in prose. `lib/data/models/event.dart` has no `doors_open`, `opener_start`, or `headliner_start`. I can't tell if Cleary takes the stage at 7 or 7:30, or whether to grab dinner first.
   **Fix:** Add those fields. Render a mini-timeline: Doors 6:00 · Cleary 7:00 · Raitt 8:15.

4. **No "closest gate to the Grandstand" guidance anywhere.**
   `lib/features/plan/plan_screen.dart:181-217` lumps Grandstand-goers in with generic "Drive & park" copy. Gate 5 (Snelling Main) is a half-mile from the Grandstand; the West End Gate would dump me at the back door. Nothing surfaces this. `lib/features/map/category_filter.dart:33` has a 'gate' category but no "nearest gate to X" workflow.
   **Fix:** Grandstand building sheet lists the 2 closest gates with walking ETA + rideshare lot.

5. **Zero weather/rain plan, despite open-air venues.**
   Repo-wide grep for "rain|weather" hits nothing in `lib/`. Both free-music venues (`assets/data/buildings.json:339-355`) are outdoor; Grandstand is open-roof. Home banner (`home_screen.dart:1221`) reminds me about the Skyride — not thunderstorms at 7:45.
   **Fix:** NWS forecast for venue lat/lng; chip on the event card ("80% chance 8–10 PM · show goes on"). Link to rain policy.

## What works well

- **Ask intent for "tonight's concert" nails it.** `lib/services/intent_engine.dart:697-711` parses "tonight," returns name + time + Tickets + Show-on-map. Best surface in the app.
- **Music persona biases concerts up.** `lib/features/personas/persona.dart:144-159` — featured `concert/entertainment`, skips livestock, hints include Bonnie Raitt by name.
- **Map separates `concert` and `stage` categories.** `category_filter.dart:20-21` — I can filter to just music venues.
- **Grandstand is an always-labeled anchor on the map.** `map_screen.dart:461-474`.
- **Ticket ranges + URL surface in the concert reply.** `intent_engine.dart:202, 735-740`. I know it's $46–$99 before tapping.

## Missing features I'd want

1. **Grandstand-only ticket explainer.** Clear "You need a SEPARATE ticket on top of fair admission" callout — and the inverse: "Talent Contest Finals (Sep 6) is FREE with admission."
2. **Set-time timeline on every show card.** Doors, opener, headliner, expected end. Push notification 30 min before doors.
3. **Free music aggregator with "now playing" view.** Bandshell, Schilling, North End, Dan Patch Stage in one feed. `events.json` currently has ONE bandshell event (talent prelims) — the daily free-music lineup isn't seeded at all.
4. **Weather radar + venue-specific rain policy** before sound check.
5. **"After the show" still-open list.** Show ends 10:30, fair closes 10. Which food stands stay open late on concert nights? Fastest rideshare-pickup walk from the Grandstand at 11 PM?
