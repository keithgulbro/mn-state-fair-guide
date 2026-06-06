# First-time fairgoer feedback

Standing in the Snelling lot at 9:15 AM with my in-laws, never been here, looking at this app cold. Here's what I felt.

## Top 5 critical friction points (ranked by impact on me as a first-time visitor)

### 1. The app never asks who I am — so it never knows I'm a first-timer
`lib/features/personas/persona_notifier.dart:12` and `lib/routing/app_router.dart:18` —
A "First-time fairgoer" persona is fully defined (`Persona.explorer` at `lib/features/personas/persona.dart:48`, complete with "Show me the must-dos" tagline) but is only reachable from Settings (`lib/features/settings/settings_screen.dart:153`). On first launch the HomeScreen renders for `persona == null` and silently treats me like a regular. All the persona-biased ranking (`_selectFoods` at `lib/features/home/home_screen.dart:802`, `_selectEvents` at line 1036) is dead-code for me until I find Settings.
**Fix:** On first launch, route to `/persona` before `/` (gate the ShellRoute on `personaProvider == null`), or surface a dismissible "Tell us who's going" card in the home hero before the new-foods carousel.

### 2. "Plan your visit" is all about getting *to* the fair, none of it about what to do *first* once inside
`lib/features/plan/plan_screen.dart:144-247` —
I tapped this card from the parking lot expecting "Here's your day-one playbook." Instead I got tickets, parking, transit, and accessibility — which I already used to get here. There is zero guidance on: which gate is closest to the icons (Grandstand vs Giant Slide vs Dairy), a suggested loop, or "in your first hour, hit X, Y, Z."
**Fix:** Add a "Your first hour" section above Admission with 3 anchored cards (e.g. "Start at the Dairy Building for a malt & butter sculpture → walk Machinery Hill → ride the Skyride to the Grandstand end") that link into the map and directory.

### 3. No "Start here" affordance on the map — every pin looks equally important
`lib/features/map/map_screen.dart:461-474` —
The anchor-building list is solid (Grandstand, Cattle Barn, Giant Slide, Dairy, etc.) but at default zoom they all render with identical pin treatment. As a first-timer I can't tell which ones are "you must see this" vs "this is a building." There's no numbered route, no "Top 5 today" overlay, and the empty map has no "Welcome — tap a pin or open the legend" coach mark.
**Fix:** Add a one-time "Top 5 first-timer must-sees" overlay (numbered 1-5 on the anchor pins) the first time `/map` opens for the explorer persona, dismissable, persisted via SharedPreferences.

### 4. Ask screen's suggestion groups have no "I'm new, where do I begin?" prompt
`lib/features/ai_assistant/ask_screen.dart:488-508` —
The three suggestion groups are "Most asked / Where's the… / Bucket list." All useful, none speaks to a first-timer's actual first question. The empty-state copy ("Try saying 'where's the closest cookies?'") presumes I know cookies are a thing (Sweet Martha's). The `Persona.explorer.searchHints` includes "Where to start" (`lib/features/personas/persona.dart:58`) but nothing on this screen consumes it.
**Fix:** Wire the persona's `searchHints` into a fourth, top-of-list "First time? Try…" group; include "Make me a 4-hour first-timer plan" as the headline chip.

### 5. Inconsistent hours + missing day-of-week guidance
`lib/features/home/home_screen.dart:1217` says **"Open today, 9 AM – 10 PM"** but `lib/features/plan/plan_screen.dart:405` says **"Daily 7 AM – 9 PM · Labor Day closes 7 PM"**. Real MN State Fair hours are 6 AM – midnight (grounds) / 9 AM – 9 PM (most buildings). Two screens, two different answers, neither correct. As a first-timer this destroys trust on the screen I use to plan around.
**Fix:** Move hours into `FairConstants` as the single source of truth; show both "Grounds open" and "Buildings open" so visitors don't show up at 7 AM to a closed Dairy Building.

## What works well

- **`_PlanYourVisitCard` (home_screen.dart:246)** — full-bleed photo hero with a clear CTA. I tapped it instantly. Best discovery affordance in the app.
- **`_FocusChip` (map_screen.dart:1110)** — walking ETA + distance using a realistic 1.1 m/s "crowded fair" pace (line 1108) is genuinely thoughtful. The dashed walking polyline is reassuring.
- **`_AdvanceBuyBanner` saving $3 (plan_screen.dart:506)** — concrete dollar savings shown before the price table. Made me pull out my phone to buy in advance.
- **Directory's `Signature: <item>` card on every vendor (detail_screen.dart:253)** with "Order this if it's your first time" — perfect copy for me.
- **The `_OffFairBanner` (map_screen.dart:875)** showing "X mi away" when I'm not there yet. Quiet, useful, not annoying.

## Missing features I'd want

- **A 3-step "Start Here" onboarding card** on home screen for first-time users: (1) Pick your persona, (2) Buy advance ticket, (3) Pin 3 must-dos to "My Day." Dismissible permanently.
- **Suggested itineraries by length** ("I have 3 hours / a half-day / a full day") that pre-populate `favoritesProvider` (`detail_screen.dart:79` already supports a starred "my day" list — it has no seed content).
- **A "Closest gate to my parking lot" mini-tool** in Plan — tell it I parked at Snelling Main and it tells me Gate 1, walking time, what's just inside.
- **Cash-only warning surfacing on home/map** — `vendor.cashOnly` is tracked (`detail_screen.dart:244`) but only shown on the detail screen. A first-timer needs to see "70% of vendors are cash, hit an ATM at Gate X" before they're in line.
- **A bottom-nav "Plan" tab** — `fair_shell.dart:17` has 5 tabs (Home, Map, Find, Ask, Today) but no Plan. Once I leave the home screen, the only screen that answers my logistical questions is gone unless I navigate back.

---

Word count: ~580.
