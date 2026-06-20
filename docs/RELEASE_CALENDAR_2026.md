# MN State Fair 2026 — Public Data Release Calendar & Outreach Timing

Purpose: know exactly **when** the Fair publishes each dataset (especially new foods + **new vendors**) so business-development outreach lands at the right time, and so the app can ingest data as it drops. Researched 2026-06-14; every date tied to a source. Today the 2026 fair runs **Aug 27 – Mon Sep 7**.

## ⭐ The outreach-critical drop: New Foods + New Food Vendors (announced together)
The new-foods list and the new food **vendors** are released in the **same press release**, in the **second week of July** — earlier than most people assume.

| Year | Announced | What dropped |
|------|-----------|--------------|
| 2025 | **Wed Jul 9, 2025** | 33 new foods + 8 new vendors |
| 2024 | **Tue Jul 9, 2024** | 33 new foods + 6 new vendors |
| 2023 | **Tue Jul 11, 2023** | 34 new foods + 7 new vendors |

→ **Expected 2026 drop: ~Tue–Wed, July 7–9, 2026.** **Do outreach BEFORE ~July 7.** Sources: CBS Minnesota (2025-07-09), MPR (2025/07/09, 2023/07/11), Star Tribune (2024-07-09).

## Full 2026 release timeline
| Item | Expected 2026 | Status now (Jun 14) | Source / notes |
|------|---------------|---------------------|----------------|
| Grandstand concert lineup | (done) | ✅ published & on sale | Announced Nov 17 2025; all 12 nights in our data |
| Free entertainment / Bandshell lineup | (done) | ✅ published (~May 14) | "900 shows, 100+ acts"; in our data |
| Daily/interactive schedule (574+ events) | (live) | ✅ live at /schedule (JS-rendered, no JSON/ICS export) | Full ingest needs scrape or data partnership; we carry curated highlights + link out |
| **New foods + new food vendors** | **~Jul 7–9** | ⏳ placeholder ("check back this summer") | /new/food/ — **THE outreach trigger** |
| New drinks ("Specialty Sips") | mid-Jul – early Aug | ⏳ pending | 2025: Jul 17 · 2024: Aug 5. /new/sips/ |
| New attractions & merchants | rolls out across summer | ⏳ placeholder | /new/at-the-fair/ ; date not pinned historically |
| Fair Finder vendor/shop list (full searchable) | ~early Jul (with the new-foods drop) | ⏳ not yet 2026 | /fair-finder/food, /fair-finder/shops ; go-live date not press-confirmed |
| Competition show dates | partial | registration deadlines published; few show dates | /competitions/* |
| Livestock show schedule | partial→live | ✅ dated show blocks published | /competitions/livestock-exhibitors (e.g., sheep show Aug 30; beef Sep 5) |
| Park & Ride lot list (33 lots) | ~Aug | ⏳ not yet (sample lots only) | /get-here/free-park-and-ride ; we bundle a provisional sample + link out |
| 2026 hours | (done) | ✅ finalized | 7a–9p admission / 7a–11p grounds (Labor Day 7a–7p / 7a–9p) |

## How to get notified the moment it drops
1. **Fair email list** — sign-up promoted on /new/food/ ("…receive announcements including the list of new foods"). Primary trigger.
2. **Media list (best for BD)** — email **media@mnstatefair.org** to be added; you get press releases on announcement day. Media room: /get-involved/media/.
3. **/updates** page — official "what's new" posts throughout summer.
4. **Social** — Facebook, Instagram, Threads, X, TikTok. (No public RSS feed found.)
5. **This repo's automated monitor** — see `docs/release-monitor` routine (checks /new/food, /new/sips, /new/at-the-fair, Fair Finder daily and alerts when a placeholder flips to a real list).

## Where each dataset lands in the app when released
- New foods → `assets/data/new_foods_2026.json` (set `_meta.status` to published, fill `new_foods` + `new_vendors_2026`; app already falls back to 2025 until then).
- New vendors → `assets/data/vendors.json` (and the new-vendor list in new_foods_2026.json).
- New drinks → vendors' menus / a sips section.
- New attractions → `rides_attractions.json` / `buildings.json`.
- Full schedule → `events.json` (curated) or a future scraped feed.
- Each new public announcement → add a `news_seed.json` item.

**Do not fabricate** any of the pending data — wait for the official drop (the data files carry this rule).
