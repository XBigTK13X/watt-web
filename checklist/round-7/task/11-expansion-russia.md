# Task 11: Expansion Map 09 - Russia

## Goal
Enable and fully support the **Russia** expansion map in both `original` and `recharged` rulesets by implementing configurable market sizes (`3` Actual / `3` Future in Steps 1-2, `4` in Step 3), Russia's deck setup (`#06` and `#14` removed; plug/socket stack with `6/8/4/0` removals in Recharged and `8/8/4/0` in Original), Round 2+ first-pass smallest-plant removal (disabling Original city-count obsolescence, Original all-pass removal, and Recharged discount token), Russia's starting resources (`0` Garbage), replenishment table, UI market-size adaptation, rules notes, and action-log entries.

## Reference Documents
- `airef/game-rules/md/map-russia-japan.md` (Map A: Russia)
- `airef/game-rules/md/ruleset-base-game-recharged.md`
- `airef/expansion-order.md` (#9 Russia)
- `airef/recharged-differences.md`

## Relevant Files
- `data/maps/russia.json`
- `script/instance/rules/plant_market.gd`
- `script/instance/rules/auction_rules.gd`
- `script/instance/rules/match_setup_rules.gd`
- `script/instance/rules/automa_controller.gd`
- `script/instance/ui/plant_market_panel.gd`
- `script/instance/ui/client_dashboard_view.gd`
- `script/instance/ui/rules_reference_modal.gd`
- `testing/suites/expansion_maps_tests.gd`

## Implementation Checklist
- [x] Parameterize market sizes in `PlantMarket` via `rule_overrides` (`actual_market_size: 3`, `futures_market_size: 3`, `step_three_market_size: 4`, defaulting to `4 / 4 / 6`):
  - Update `sort_market()`, `draw_replacement()`, `finalize_step_three_if_pending()`, `remove_plants_at_or_below()`, and `setup_deck_and_market()` to honor configured market sizes (total `6` cards in Steps 1-2, `4` cards in Step 3 after removing lowest + `Step 3`).
  - Update `PlantMarketPanel` and `ClientDashboardView` to render 3+3 and 4-card markets cleanly without empty placeholder gaps or broken focus links.
- [x] Implement Russia deck setup in `PlantMarket.setup_deck_and_market()`:
  - Remove `#06` and `#14` (`remove_plants: [6, 14]`).
  - In `recharged` (`deck_mode: "plug_socket"`): shuffle remaining plug-back cards (`03..15` minus `06, 14` = 11 cards), shuffle socket-back cards (`16..50`) and remove `6 / 8 / 4 / 0 / 0` for `2 / 3 / 4 / 5 / 6` players, stack plug cards atop socket cards, put `Step 3` on bottom, deal top 6 ascending (`3` Actual / `3` Future).
  - In `original`: remove `06, 14` and deal 6 opening cards (`3` Actual / `3` Future) with `8 / 8 / 4 / 0 / 0` removals and `Step 3` on bottom.
- [x] Implement Russia Phase 2 market-churn rules:
  - Disable discount token (`disable_discount_token: true`) in Recharged.
  - Disable immediate city-count obsolescence (`disable_city_count_removal: true`) and end-of-Phase-2 all-pass removal (`disable_no_buy_removal: true`) in Original.
  - Implement `remove_smallest_on_first_pass: true` in `AuctionRules.pass_nomination()`: starting in `round_number >= 2`, the first time in a round a player chooses to pass instead of offering a plant for auction, immediately remove the smallest plant in `actual_market` from the game, draw 1 replacement from `draw_pile`, re-sort, and log `[Russia] First pass in Round N removed lowest Plant #X and drew a replacement`.
- [x] Update `data/maps/russia.json`:
  - Set `enabled: true` and `editions: ["original", "recharged"]`.
  - Set `start_resources: [3, 1, 0, 6]` (Coal `3..8`, Oil `1..8`, Garbage empty `0`, Uranium `6..16`).
  - Source and populate Russia's official per-player-count replenishment table (verify against official Power Grid Russia refill table since the 2022 Recharged PDF defers to physical refill summary cards; update `airef/game-rules/md/map-russia-japan.md` if verified from official print).
  - Configure `rule_overrides`, `rules_summary`, and `rules_notes_by_edition`.

## Constraints & Edge Cases
- Verify `remove_smallest_on_first_pass` triggers in `round_number >= 2` (NOT Round 1 where passing is illegal anyway) and check whether it triggers once per round or on each player's first pass per the exact PDF wording (`when a player does not offer a new power plant for auction the first time in a game turn and instead passes, remove the smallest power plant in the current market and replace it with a new power plant from the stack`) so passing players in a turn trigger it accurately and log why.
- Ensure Frida/Robots Automa seats handle 3-card Actual Market and 4-card Step 3 market cleanly.
- Follow all Watt Web coding standards (no comments, no single-character variable names, no abbreviations).

## Verification & Tests
- [x] Add Russia unit tests to `testing/suites/expansion_maps_tests.gd` verifying:
  - Starting market has 3 Actual and 3 Future plants, `#06` and `#14` are absent, and starting Garbage stock is `0` (Coal 18, Oil 24, Garbage 0, Uranium 7).
  - Discount token is NOT placed in Recharged Russia matches; city-count obsolescence does NOT trigger in Original Russia matches.
  - In Round 2+, passing nomination immediately removes the lowest plant from `actual_market`, draws a replacement, and writes a `[Russia]` explanation in `structured_history`.
  - Transitioning to Step 3 removes the lowest plant and `Step 3` card, leaving `4` plants in `actual_market`.
- [x] Run `python3 testing/run_tests.py` and confirm all tests pass (exit code 0).
- [x] Run `python3 tools/validate_repo.py` and confirm validation passes (exit code 0).
- [x] Verify `script/singleton/scenes.gd` has `var FIRST_SCENE = MAIN_MENU`.

## Acceptance Criteria
- Russia is selectable and playable in Original and Recharged modes with 3+3/4 market sizes, `#06/#14` removals, Round 2+ pass-triggered smallest removal, `0` starting Garbage, rules notes, and explanatory action logs.
