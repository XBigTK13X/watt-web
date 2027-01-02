# Task 05: Expansion Map - Europe

## Goal
Enable and fully support the **Europe** 7-region expansion map (`49` cities) in both `original` and `recharged` rulesets, reusing the shared **9-space Resource Track** from Task 04 and adding Europe's **4 Current + 5 Future (9-card) opening plant market** that shrinks to 4 Current + 4 Future at the start of Step 2, plus Europe's starting market, Resource Supply Table, clean-room generated textures, canonical setup summary, and explanatory action logs.

## Reference Documents
- `airef/physical/map/hunt/europe/expansion-13-rules.pdf` (Page 2 Europe rules)
- `airef/physical/map/hunt/europe/replenish cards.jpg` (2-6 player Europe refill cards)
- `airef/physical/map/hunt/europe/README.md`
- `airef/physical/map/hunt/europe/cost-checks.csv`
- `airef/physical/map/web/europe.jpg`

## Relevant Files
- `tools/game_data/maps/europe.json` (sync to `data/maps/europe.json` via `tools/sync_godot_data.py`)
- `script/instance/rules/plant_market.gd`
- `script/instance/rules/game_engine.gd`
- `script/instance/rules/map_rules_summary_builder.gd`
- `script/instance/ui/plant_market_panel.gd`
- `script/instance/ui/client_dashboard_view.gd`
- `script/instance/ui/rules_reference_modal.gd`
- `testing/suites/expansion_maps_tests.gd`

## Implementation Checklist
- [x] Audit `tools/game_data/maps/europe.json` against `airef/physical/map/hunt/europe/cost-checks.csv`, then update:
  - Set `enabled: true`, `editions: ["original", "recharged"]`, and `star_rating: 3`.
  - Add geographic `display_name` values to all 7 regions (`region_1`..`region_7`).
  - Set `start_resources: [2, 3, 3, 8]` (Coal `2..9`, Oil `3..9`, Garbage `3..8`, Uranium `8..9`).
  - Set `player_count_info` `refill` tables to match `airef/physical/map/hunt/europe/replenish cards.jpg`:
    - `2` players: `[[2, 2, 2, 1], [6, 2, 3, 1], [2, 3, 5, 2]]`
    - `3` players: `[[2, 2, 2, 1], [6, 2, 3, 1], [2, 3, 5, 2]]`
    - `4` players: `[[3, 3, 3, 1], [7, 3, 4, 2], [4, 4, 5, 2]]`
    - `5` players: `[[3, 4, 3, 2], [8, 3, 5, 3], [4, 5, 7, 3]]`
    - `6` players: `[[5, 4, 4, 2], [10, 5, 6, 3], [5, 6, 8, 4]]`
  - Configure `rule_overrides`:
    - `resource_track_mode: "nine_space"`
    - `futures_market_size: 5`
    - `step_two_futures_market_size: 4`
    - `no_plug_card_on_draw_stack: true`
    - `step_two_remove_lowest_without_replacement: true`
  - Set clean `rules_summary` and `rules_notes_by_edition` (without Trust mode notes).
- [x] Sync map data (`tools/.venv/bin/python tools/sync_godot_data.py`) and render clean-room map graphics (`./regenerate_assets.sh --graphics`) so `map_europe_base.jpg`, `map_europe_preview.jpg`, `map_europe_overlay.png`, and `map_europe_region_mask.png` exist and load via `VW.Assets`.
- [x] Implement Europe's **9-Card Opening Market & Step 2 Shrink** in `PlantMarket` and `GameEngine`:
  - At setup, deal `9` plants ascending into `4` Current Market + `5` Future Market (under Recharged, draw `9` plug cards for the opening market and do NOT put a plug card on top of the draw stack; start directly with the shuffled socket stack and Step 3 underneath).
  - Throughout Step 1, market refills maintain `4` Current + `5` Future (`9` total market plants).
  - At the start of **Step 2** (once only), remove the lowest-numbered plant from the Current Market **without drawing a replacement**, shifting the market to `4` Current + `4` Future (`8` total market plants) for the remainder of Step 2, and log `[Europe] Step 2 began: removed lowest Plant #N without replacement (market reduced to 4 Current + 4 Future)`.
- [x] Verify `PlantMarketPanel` (Host) and `ClientDashboardView` (Client) render 5 Future Market cards cleanly during Step 1 without clipping or layout overflow.
- [x] Update `MapRulesSummaryBuilder` (`script/instance/rules/map_rules_summary_builder.gd`) and `RulesReferenceModal` (`script/instance/ui/rules_reference_modal.gd`) to display Europe's 7-region board, 4+5 opening market / Step 2 shrink, 9-space resource track, and starting market (`Coal 2..9, Oil 3..9, Garbage 3..8, Uranium 8..9`) in canonical order.
- [x] Update enabled-map count assertions in `testing/suites/expansion_maps_tests.gd`.

## Constraints & Edge Cases
- Do not break Step 3 transition (which still switches to a 6-plant Current Market as standard).
- Ensure Step 2 shrink runs once only and does NOT draw a replacement card when removing the lowest plant on Step 2 entry.
- Under `original` ruleset, deal 9 opening plants (`#03-#11` or standard setup adjusted to 4+5) cleanly without losing or duplicating cards.
- Follow all Watt Web coding standards (no comments, no single-character variable names, no abbreviations).

## Verification & Tests
- [x] Add Europe unit tests in `testing/suites/expansion_maps_tests.gd` verifying:
  - Europe is selectable in both `original` and `recharged` rulesets with non-null generated textures and 7 selectable regions.
  - Starting market initializes with 9-space counts: Coal `2..9` (`20`), Oil `3..9` (`16`), Garbage `3..8` (`18`), Uranium `8..9` (`4`).
  - Opening plant market has `4` Current + `5` Future plants (`9` total), and Recharged setup does not stack a plug card atop the draw deck.
  - Triggering Step 2 removes the lowest Current Market plant without drawing a replacement, reducing the market to `4` Current + `4` Future (`8` total) and logging `[Europe]`.
  - Phase 5 replenishment matches the Europe refill cards for 2-6 players.
- [x] Run `python3 testing/run_tests.py` and confirm all tests pass (exit code 0).
- [x] Run `python3 tools/validate_repo.py` and confirm validation passes (exit code 0).
- [x] Verify `script/singleton/scenes.gd` has `var FIRST_SCENE = MAIN_MENU`.

## Acceptance Criteria
- Europe is rendered, selectable, and playable under both Original and Recharged rulesets with 9-space resource track, 4+5 opening plant market with Step 2 shrink, accurate refill cards, canonical map summary, and clear action logs.
