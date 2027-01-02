# Task 03: Expansion Map - Baden-Württemberg

## Goal
Enable and fully support the **Baden-Württemberg** expansion map in both `original` and `recharged` rulesets, including the **swapped Phase 1 (Auction) and Phase 2 (Turn Order) sequence**, removing the **2 lowest** power plants when no plant is sold in an auction round, disabling city-count plant obsolescence, restricting the **5 transregional cities** to Step 2+ (`[15, 20]` slots), custom Step 2 thresholds (`9/6/5`), Baden-Württemberg's Resource Supply Table, canonical setup summary, and explanatory action logs.

## Reference Documents
- `airef/physical/map/hunt/quebec/quebec-rules.pdf` (Page 1 Baden-Wuerttemberg Resource Supply Table, Page 2 Baden-Wuerttemberg rules)
- `airef/physical/map/web/baden-wurtenberg.jpg` (confirms the 5 transregional cities with 15/20 slots: Ludwigshafen, Nürnberg, Augsburg, Strasbourg, Basel)

## Relevant Files
- `tools/game_data/maps/baden_wurttemberg.json` (sync to `data/maps/baden_wurttemberg.json` via `tools/sync_godot_data.py`)
- `script/instance/rules/game_engine.gd`
- `script/instance/rules/auction_rules.gd`
- `script/instance/rules/bureaucracy_rules.gd`
- `script/instance/rules/robots_expansion.gd`
- `script/instance/rules/map_rules_summary_builder.gd`
- `script/instance/ui/rules_reference_modal.gd`
- `script/scene/game/host_board.gd`
- `script/instance/ui/client_dashboard_view.gd`
- `testing/suites/expansion_maps_tests.gd`

## Implementation Checklist
- [x] Update `tools/game_data/maps/baden_wurttemberg.json`:
  - Set `enabled: true`, `editions: ["original", "recharged"]`, and `star_rating: 4`.
  - Add geographic `display_name` values to all 5 regions (`region_1`..`region_5`).
  - Set `start_resources: [1, 3, 7, 14]` and `start_resources_by_edition: { "original": [1, 3, 7, 14], "recharged": [1, 3, 6, 14] }`.
  - Configure the 5 transregional cities (`ludwigshafen`, `nürnberg`, `augsburg`, `strasbourg`, `basel` — verify exact city IDs in `tools/game_data/maps/baden_wurttemberg.json`) with `slot_costs: [15, 20]` and `slot_min_steps: [2, 3]` so they stay locked in Step 1 and accept at most 2 houses (15E in Step 2, 20E in Step 3).
  - Set `player_count_info` `step_two_cities` (`9` for 2P, `6` for 3-5P, `5` for 6P) and `refill` tables to match the Baden-Wuerttemberg Resource Supply Table:
    - `2` players: `[[3, 2, 1, 1], [4, 2, 2, 1], [3, 4, 3, 1]]`
    - `3` players: `[[4, 2, 1, 1], [5, 3, 2, 1], [3, 4, 3, 1]]`
    - `4` players: `[[5, 3, 2, 1], [6, 4, 3, 2], [4, 5, 4, 2]]`
    - `5` players: `[[5, 4, 3, 2], [7, 5, 3, 3], [5, 6, 5, 2]]`
    - `6` players: `[[7, 5, 3, 2], [9, 6, 5, 3], [6, 7, 6, 3]]`
  - Configure `rule_overrides`:
    - `swap_turn_order_and_auction_phases: true`
    - `no_buy_remove_count: 2`
    - `disable_city_count_removal: true`
    - `custom_thresholds: true`
  - Set clean `rules_summary` and `rules_notes_by_edition` (without Trust mode notes).
- [x] Sync map data (`tools/.venv/bin/python tools/sync_godot_data.py`) and refresh graphics (`./regenerate_assets.sh --graphics`) so `baden_wurttemberg` textures match the updated map definition.
- [x] Implement **Swapped Phase 1 & Phase 2** (`rule_overrides.swap_turn_order_and_auction_phases: true`) in `GameEngine` and `AuctionRules`:
  - At the start of every round (including Round 1), begin with **Auction** using the current turn order (random order in Round 1; previous round's order in Round 2+) WITHOUT re-sorting turn order first.
  - Immediately after the Auction phase concludes, run **Determine Player Order** (sorting by connected cities descending, then highest power plant descending) BEFORE Phase 3 (Buying Resources), so Phase 3 and Phase 4 run in reverse of the newly determined order!
  - Log `[Baden-Württemberg] Swapped Phase 1/2: rearranged player order after power plant auctions`.
  - Verify Automa (Frida and Robots) and Host/Client phase HUD labels handle the swapped order cleanly without getting stuck or skipping turn-order updates.
- [x] Implement `no_buy_remove_count: 2` in `AuctionRules`:
  - When all players pass without buying any power plant during an auction round under `original` ruleset, remove the **2 lowest-numbered** plants from the market (drawing 2 replacements) instead of 1, and log `[Baden-Württemberg] No plants sold: removed 2 lowest plants (#N, #M) and drew 2 replacements`.
- [x] Verify `disable_city_count_removal: true` prevents city-count plant obsolescence during Phase 4 building.
- [x] Verify the 5 transregional cities reject building in Step 1 (`slot_min_steps: [2, 3]`), allow building at `15` Elektro in Step 2, allow a 2nd house at `20` Elektro in Step 3, and reject a 3rd house.
- [x] Update `MapRulesSummaryBuilder` (`script/instance/rules/map_rules_summary_builder.gd`) and `RulesReferenceModal` (`script/instance/ui/rules_reference_modal.gd`) to describe swapped Phase 1/2, 2-plant no-buy removal (Original), disabled city-count obsolescence (Original), 5 Step-2 transregional cities, and custom Step 2 thresholds (`9/6/5`) in canonical order.
- [x] Update enabled-map count assertions in `testing/suites/expansion_maps_tests.gd`.

## Constraints & Edge Cases
- Round 1 MUST rearrange the random initial player order immediately after Round 1 auctions (based on the plants just bought) before Phase 3 resource buying starts.
- In Round 2+, Phase 1 (Auction) MUST run in the order determined during the previous round BEFORE rearranging turn order for the current round's Phases 3-4.
- Ensure `UndoManager` and save/load preserve the phase transition cleanly.
- Follow all Watt Web coding standards (no comments, no single-character variable names, no abbreviations).

## Verification & Tests
- [x] Add Baden-Württemberg unit tests in `testing/suites/expansion_maps_tests.gd` verifying:
  - Baden-Württemberg is selectable in both `original` and `recharged` rulesets with non-null generated textures.
  - Round 1 starts directly in Auctions using initial order, then rearranges turn order after auctions based on bought plants before Phase 3 starts.
  - Round 2 runs Auctions using Round 1's order, then rearranges turn order after auctions based on cities + plants before Phase 3 starts.
  - All-pass auction round under `original` removes the 2 lowest plants and draws 2 replacements.
  - Building enough cities never removes lower-numbered plants from the market.
  - Transregional cities (`strasbourg`, `basel`, `ludwigshafen`, `nürnberg`, `augsburg`) are blocked in Step 1, open at `15E` in Step 2, accept a 2nd house at `20E` in Step 3, and reject a 3rd house.
  - Step 2 triggers at `9` (2P), `6` (3-5P), `5` (6P) cities; Phase 5 replenishment matches the Baden-Württemberg Resource Supply Table.
- [x] Run `python3 testing/run_tests.py` and confirm all tests pass (exit code 0).
- [x] Run `python3 tools/validate_repo.py` and confirm validation passes (exit code 0).
- [x] Verify `script/singleton/scenes.gd` has `var FIRST_SCENE = MAIN_MENU`.

## Acceptance Criteria
- Baden-Württemberg is selectable and playable under both Original and Recharged rulesets with swapped Auction/Turn Order phases, 2-plant no-buy removal, disabled obsolescence, Step 2 transregional cities, custom Step 2 thresholds, accurate supply table, canonical map summary, and clear action logs.
