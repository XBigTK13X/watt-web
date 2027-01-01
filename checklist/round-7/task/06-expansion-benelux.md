# Task 06: Expansion Map 04 - Benelux

## Goal
Enable and fully support the **Benelux** expansion map in both `original` and `recharged` rulesets by implementing dynamic ecological Actual Market expansion (5 Actual / 3 Future in Steps 1-2 whenever the lowest Future Market plant is Ecological) and accelerated Step 1-2 Phase 5 market cycling (remove lowest plant from game instead of cycling highest to bottom), with clear action-log entries and UI support for 5 Actual Market cards.

## Reference Documents
- `airef/game-rules/md/map-benelux-central-europe.md` (Map B: Benelux)
- `airef/game-rules/md/ruleset-base-game-recharged.md`
- `airef/expansion-order.md` (#4 Benelux)
- `airef/recharged-differences.md`

## Relevant Files
- `data/maps/benelux.json`
- `script/instance/rules/plant_market.gd`
- `script/instance/ui/plant_market_panel.gd`
- `script/instance/ui/client_dashboard_view.gd`
- `script/instance/ui/rules_reference_modal.gd`
- `testing/suites/expansion_maps_tests.gd`

## Implementation Checklist
- [ ] Update `PlantMarket.sort_market(state, engine = null)` to check `rule_overrides.promote_lowest_future_ecological`:
  - In Steps 1 and 2, after sorting all market cards ascending, if `combined.size() >= 5` and `VW.Database.get_plant(state.deck_id, combined[4]).is_ecological` is true, set `actual_limit = 5` (promoting that ecological plant into `actual_market`, leaving 3 in `futures_market`).
  - Re-evaluate after every card draw and re-sort; when a newly promoted ecological card enters `actual_market` from slot 5, log `[Benelux] Promoted Ecological Plant #N from Future Market into Actual Market (5 plants available)` (avoid duplicate logs on re-sorts where the same card was already promoted).
- [ ] Update `PlantMarket.cycle_bureaucracy_market(state, engine = null)` to check `rule_overrides.remove_lowest_in_all_steps`:
  - When enabled, in Steps 1 and 2 remove the **lowest-numbered** power plant from the game (`out of play`) and draw 1 replacement from `draw_pile` instead of moving the highest-numbered plant to the bottom.
  - Record an explicit action-log entry explaining the expansion rule: `[Benelux] Removed lowest Plant #N from game (Benelux Step 1/2 accelerated cycling)`.
- [ ] Verify `PlantMarketPanel` and `ClientDashboardView` cleanly display 5 cards in the Actual Market row and 3 in the Future Market row (including gamepad focus navigation and card sizing in landscape and portrait layouts).
- [ ] Update `data/maps/benelux.json`:
  - Set `enabled: true` and `editions: ["original", "recharged"]`.
  - Set `start_resources: [3, 1, 7, 14]` (Coal `3..8`, Oil `1..8`, Garbage `7..8`, Uranium `14, 16`).
  - Populate Benelux's exact replenishment table from `airef/game-rules/md/map-benelux-central-europe.md` for 2P-6P across Steps 1-3:
    - 2P: `[2,3,1,1]`, `[2,4,2,1]`, `[4,3,3,1]`
    - 3P: `[2,4,1,1]`, `[3,5,2,1]`, `[4,3,3,1]`
    - 4P: `[3,5,2,1]`, `[4,6,3,2]`, `[5,4,4,2]`
    - 5P: `[4,5,3,2]`, `[5,7,3,2]`, `[6,5,5,3]`
    - 6P: `[5,7,3,2]`, `[6,9,5,3]`, `[7,6,6,3]`
  - Verify 5 regions (South Belgium + Luxembourg combined) and `player_count_info.regions` match 5-region scaling (`3, 3, 4, 5, 5`).
  - Set `rule_overrides`: `promote_lowest_future_ecological: true`, `remove_lowest_in_all_steps: true`.
  - Write clear `rules_summary` and `rules_notes_by_edition`.

## Constraints & Edge Cases
- Only the single lowest Future Market plant (index 4) is promoted; if index 5 is also ecological, it stays in the Future Market until index 4 leaves the market.
- Ensure `PlantMarket.compute_market_minimum_costs()` and `AuctionRules` allow nominating/bidding on the promoted 5th Actual Market plant, and ensure Frida/Robots Automa handle a 5-card Actual Market without index errors.
- Follow all Watt Web coding standards (no comments, no single-character variable names, no abbreviations).

## Verification & Tests
- [ ] Add Benelux unit tests to `testing/suites/expansion_maps_tests.gd` verifying:
  - Starting market has Coal 18, Oil 24, Garbage 6, Uranium 2.
  - Placing Ecological Plant `#13` at sorted index 4 in Step 1/2 yields `actual_market.size() == 5` and `futures_market.size() == 3`, allows nominating `#13` for auction, and logs the Benelux promotion explanation.
  - Placing a non-ecological plant at index 4 keeps `actual_market.size() == 4`.
  - Phase 5 Bureaucracy cycling in Step 1 and Step 2 removes the lowest plant from the game (rather than tucking the highest under `draw_pile`) and logs the Benelux accelerated cycling reason.
  - Phase 5 resource refill matches Benelux's table (e.g. 6P Step 2 adds 9 Oil).
- [ ] Run `python3 testing/run_tests.py` and confirm all tests pass (exit code 0).
- [ ] Run `python3 tools/validate_repo.py` and confirm validation passes (exit code 0).
- [ ] Verify `script/singleton/scenes.gd` has `var FIRST_SCENE = MAIN_MENU`.

## Acceptance Criteria
- Benelux is selectable and playable in Original and Recharged modes with 5-card ecological Actual Market promotion, accelerated Step 1-2 cycling, accurate replenishment rates, clear rules notes, and explanatory action logs.
