# Task 04: 9-Space Resource Track & Expansion Map - North America

## Goal
Implement the shared **9-space Deluxe/Expansion-13 Resource Track** (`resource_track_mode: "nine_space"`) across rules and Host/Client UI, and enable the **North America** 7-region expansion map (`49` cities, New York and Mexico City 0-Elektro twin metropolises, North America starting market and Resource Supply Table, clean-room generated textures, canonical setup summary, and explanatory action logs).

## Reference Documents
- `airef/physical/map/hunt/europe/expansion-13-rules.pdf` (Page 2 North America rules)
- `airef/physical/map/hunt/north_america/replenish-cards.jpg` (2-6 player North America refill cards)
- `airef/physical/map/hunt/north_america/README.md`
- `airef/physical/map/hunt/north_america/cost-checks.csv`
- `airef/physical/map/web/north-america.jpg` (confirms exact 9-space track capacities)

## Relevant Files
- `tools/game_data/maps/north_america.json` (sync to `data/maps/north_america.json` via `tools/sync_godot_data.py`)
- `script/instance/rules/resource_market.gd`
- `script/instance/rules/bureaucracy_rules.gd`
- `script/instance/rules/purchase_rules.gd`
- `script/instance/rules/map_rules_summary_builder.gd`
- `script/instance/ui/resource_track_grid.gd`
- `script/instance/ui/resource_market_panel.gd`
- `script/instance/ui/client_dashboard_view.gd`
- `script/instance/ui/rules_reference_modal.gd`
- `testing/suites/expansion_maps_tests.gd`

## Implementation Checklist
- [x] Implement the reusable **9-Space Resource Market Track** (`rule_overrides.resource_track_mode: "nine_space"`) in `ResourceMarket`:
  - Price spaces are `1..9` (indices `0..8`) for all 4 resources (no separate `10, 12, 14, 16` Uranium slots).
  - Exact per-space slot capacities (verified from the Expansion 13 board):
    - `coal`: `[4, 4, 4, 2, 2, 2, 2, 2, 2]` (24 market slots)
    - `oil`: `[2, 2, 2, 2, 2, 2, 2, 2, 4]` (20 market slots; pool stays 24 so excess remains in supply)
    - `garbage`: `[3, 3, 3, 3, 3, 3, 3, 3, 0]` (24 market slots across spaces `1..8`, space `9` holds `0` Garbage)
    - `uranium`: `[1, 1, 1, 1, 1, 1, 2, 2, 2]` (12 market slots across spaces `1..9`)
  - Starting fill from `start_resources = [coal_start, oil_start, garbage_start, uranium_start]`: fill every space from `start` through the resource's highest non-zero space (`9` for Coal/Oil/Uranium, `8` for Garbage) up to that space's slot capacity.
  - Buying purchases from the cheapest occupied space (`1..9`); Phase 5 restocking fills from the most expensive space with open capacity downward (`9..1` for Coal/Oil/Uranium, `8..1` for Garbage), respecting both slot capacity and global supply pool (`24/24/24/12`).
- [x] Update Host (`ResourceTrackGrid`, `ResourceMarketPanel`) and Client (`ClientDashboardView`) resource market UI to render the 9-space track (`1..9`) cleanly with accurate per-space slot indicators and prices for Coal, Oil, Garbage, and Uranium.
- [x] Audit `tools/game_data/maps/north_america.json` against `airef/physical/map/hunt/north_america/cost-checks.csv` and `README.md` (including the 11-cost Pittsburgh -> New York endpoint check), then update:
  - Set `enabled: true`, `editions: ["original", "recharged"]`, and `star_rating: 2`.
  - Add geographic `display_name` values to all 7 regions (`region_1`..`region_7`).
  - Verify `start_resources: [2, 4, 3, 9]` (Coal `2..9`, Oil `4..9`, Garbage `3..8`, Uranium `9`).
  - Verify New York (`new york a` / `new york b`) and Mexico City (`mexico city a` / `mexico city b`) each have `0` Elektro internal connection.
  - Set `player_count_info` `refill` tables to match `airef/physical/map/hunt/north_america/replenish-cards.jpg`:
    - `2` players: `[[2, 3, 2, 2], [5, 1, 2, 1], [2, 3, 4, 2]]`
    - `3` players: `[[2, 3, 2, 2], [5, 1, 2, 1], [2, 3, 4, 2]]`
    - `4` players: `[[3, 3, 3, 2], [6, 2, 3, 1], [3, 4, 5, 2]]`
    - `5` players: `[[4, 4, 3, 3], [7, 2, 3, 2], [4, 5, 6, 3]]`
    - `6` players: `[[5, 5, 4, 3], [8, 3, 4, 2], [5, 6, 7, 4]]`
  - Configure `rule_overrides`:
    - `resource_track_mode: "nine_space"`
  - Set clean `rules_summary` and `rules_notes_by_edition` (without Trust mode notes).
- [x] Sync map data (`tools/.venv/bin/python tools/sync_godot_data.py`) and render clean-room map graphics (`./regenerate_assets.sh --graphics`) so `map_north_america_base.jpg`, `map_north_america_preview.jpg`, `map_north_america_overlay.png`, and `map_north_america_region_mask.png` exist and load via `VW.Assets`.
- [x] Verify 7-region region picker (`SetupRegionsStep`) handles 7 regions cleanly for 2-6 players (selecting 3/3/4/5/5 contiguous regions out of 7).
- [x] Update `MapRulesSummaryBuilder` (`script/instance/rules/map_rules_summary_builder.gd`) and `RulesReferenceModal` (`script/instance/ui/rules_reference_modal.gd`) to display North America's 7-region board, 9-space resource track, starting market (`Coal 2..9, Oil 4..9, Garbage 3..8, Uranium 9`), and New York / Mexico City 0E metropolises in canonical order.
- [x] Update enabled-map count assertions in `testing/suites/expansion_maps_tests.gd`.

## Constraints & Edge Cases
- On the 9-space track, Uranium MUST price from `1..9` (never `10/12/14/16`), with spaces `7`, `8`, and `9` holding 2 tokens each (`12` total).
- On the 9-space track, Oil space `9` holds `4` tokens (`20` max on track); ensure Phase 5 refill caps cleanly at track capacity without losing or overflowing tokens.
- Verify save/load and client `state_sync` preserve 9-space market state cleanly without corrupting slot arrays.
- Follow all Watt Web coding standards (no comments, no single-character variable names, no abbreviations).

## Verification & Tests
- [x] Add North America and 9-space track unit tests in `testing/suites/expansion_maps_tests.gd` verifying:
  - North America is selectable in both `original` and `recharged` rulesets with non-null generated textures and 7 selectable regions.
  - Starting market initializes with exact 9-space counts: Coal `2..9` (`20` tokens: 4 on 2-3, 2 on 4-9), Oil `4..9` (`14` tokens: 2 on 4-8, 4 on 9), Garbage `3..8` (`18` tokens: 3 on 3-8, 0 on 9), Uranium `9` (`2` tokens on space 9).
  - Buying Uranium from space `9` costs `9` Elektro (and restocking fills space `9` then `8` then `7` with 2 tokens each, then `6..1` with 1 token each).
  - Buying Oil and Coal respects variable per-space capacities (`4` on Coal 1-3, `4` on Oil 9).
  - `ResourceTrackGrid` renders 9 spaces without errors.
  - Phase 5 replenishment matches the North America refill cards for 2-6 players.
- [x] Run `python3 testing/run_tests.py` and confirm all tests pass (exit code 0).
- [x] Run `python3 tools/validate_repo.py` and confirm validation passes (exit code 0).
- [x] Verify `script/singleton/scenes.gd` has `var FIRST_SCENE = MAIN_MENU`.

## Acceptance Criteria
- The 9-space resource track works end-to-end across engine, Host UI, Client UI, and save/load, and North America is rendered, selectable, and playable under both rulesets with accurate setup, refill cards, twin metropolises, and canonical map summary.
