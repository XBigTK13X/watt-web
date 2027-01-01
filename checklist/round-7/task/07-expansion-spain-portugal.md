# Task 07: Expansion Map 05 - Spain & Portugal

## Goal
Enable and fully support the **Spain & Portugal** expansion map in both `original` and `recharged` rulesets by implementing the reusable **region-based Nuclear ban** (reused later by Central Europe, Northern Europe, and UK & Ireland) and **Step 2 reserve wind-plant injection** (`#18, #22, #27`), along with Spain & Portugal's starting resources, replenishment table (`0` Step 1 Uranium), setup/in-game rules notes, and action-log explanations.

## Reference Documents
- `airef/game-rules/md/map-brazil-spain-portugal.md` (Map B: Spain & Portugal)
- `airef/game-rules/md/ruleset-base-game-recharged.md`
- `airef/expansion-order.md` (#5 Spain & Portugal)
- `airef/recharged-differences.md`

## Relevant Files
- `data/maps/spain_portugal.json`
- `script/instance/rules/plant_market.gd`
- `script/instance/rules/auction_rules.gd`
- `script/instance/rules/purchase_rules.gd`
- `script/instance/rules/bureaucracy_rules.gd`
- `script/instance/rules/match_setup_rules.gd`
- `script/instance/rules/automa_controller.gd`
- `script/instance/rules/robots_expansion.gd`
- `script/instance/ui/plant_market_panel.gd`
- `script/instance/ui/client_dashboard_view.gd`
- `script/instance/ui/rules_reference_modal.gd`
- `testing/suites/expansion_maps_tests.gd`

## Implementation Checklist
- [ ] Inspect `data/maps/spain_portugal.json` region IDs to identify exactly which `region_id` corresponds to **Portugal** vs. **Spain** regions, and add clean `display_name` metadata on regions if helpful.
- [ ] Implement reusable **Region-Based Nuclear Ban** via `rule_overrides.nuclear_allowed_regions` (array of region IDs where a player must own at least 1 city to nominate, bid on, or buy any Nuclear plant):
  - Add helper `AuctionRules.can_player_buy_plant(state, seat_index, plant_number)` returning `{ allowed, reason }`: if `plant.fuel_type == "uranium"` and `nuclear_allowed_regions` is non-empty, require the player to own at least 1 built city whose `region_id` is in `nuclear_allowed_regions`.
  - Enforce in `AuctionRules._handle_select_plant()` and `AuctionRules._handle_place_bid()` with a descriptive error message (e.g., `"Nuclear plants require at least 1 city in Spain"`).
  - Exclude disallowed Nuclear plants in `PurchaseRules._unaffordable_minimum()` so a player with only disallowed plants unaffordable/ineligible auto-passes cleanly instead of getting stuck.
  - Enforce in `AutomaController` and `RobotsExpansion` so Frida/Robots never nominate or bid on banned Nuclear plants (and auto-pass if a Nuclear auction starts that they cannot legally join).
  - In `PlantMarketPanel` and `ClientDashboardView`, visually mark/disable restricted Nuclear plants for the active player with a short tooltip/badge explaining the regional Nuclear ban.
- [ ] Implement reusable **Step 2 Reserve Deck Injection** (`rule_overrides.step_two_reserve_plants: [18, 22, 27]`):
  - In `PlantMarket.setup_deck_and_market()`, remove listed reserve plants before shuffling/removals and return them so `MatchSetupRules.create_match()` stores `state.step_two_reserve_plants`.
  - In `BureaucracyRules._finalize_phase_four()`, immediately when Step 2 triggers and **before** removing the lowest plant and calling `draw_replacement()`, prepend `state.step_two_reserve_plants` onto `state.draw_pile` in ascending order (`[18, 22, 27]`), clear `state.step_two_reserve_plants`, and record an action-log entry: `[Spain & Portugal] Step 2 Wind Power Reserve injected Plants #18, #22, #27 on top of draw deck`.
- [ ] Update `data/maps/spain_portugal.json`:
  - Set `enabled: true` and `editions: ["original", "recharged"]`.
  - Set `start_resources: [1, 3, 6, 5]` (Coal `1..8`, Oil `3..8`, Garbage `6..8`, Uranium `5..16` = 8 tokens).
  - Populate Spain & Portugal's exact replenishment table from `airef/game-rules/md/map-brazil-spain-portugal.md` (note `0` Uranium in Step 1 across all player counts):
    - 2P: `[3,2,1,0]`, `[4,3,2,2]`, `[2,5,3,1]`
    - 3P: `[4,2,1,0]`, `[7,3,3,2]`, `[3,5,3,1]`
    - 4P: `[4,3,2,0]`, `[6,4,3,4]`, `[3,6,4,1]`
    - 5P: `[5,4,2,0]`, `[7,5,3,5]`, `[4,7,5,1]`
    - 6P: `[6,5,3,0]`, `[8,7,5,5]`, `[4,9,6,2]`
  - Configure `rule_overrides` (`nuclear_allowed_regions`, `nuclear_ban_reason`, `step_two_reserve_plants: [18, 22, 27]`) and clear `rules_summary` / `rules_notes_by_edition`.

## Constraints & Edge Cases
- When a player opens an auction on a Nuclear plant, any other seat ineligible due to the Nuclear ban should be automatically excluded from `awaiting_response_seats` (or auto-passed with an explanatory log entry `[Spain & Portugal] Auto-passed Nuclear auction (no city in Spain)`) so bidding never stalls.
- Ensure Plant `#18` is the first card drawn when Step 2 triggers and removes the lowest market plant, followed by `#22` and `#27` on the next two draws.
- Follow all Watt Web coding standards (no comments, no single-character variable names, no abbreviations).

## Verification & Tests
- [ ] Add Spain & Portugal unit tests to `testing/suites/expansion_maps_tests.gd` verifying:
  - Starting resources match `[1, 3, 6, 5]` (Coal 24, Oil 18, Garbage 9, Uranium 8).
  - Plants `#18, #22, #27` are absent from the initial market and `draw_pile` at setup, stored in `state.step_two_reserve_plants`.
  - Player with `0` cities or cities only in Portugal is rejected from nominating or bidding on a Nuclear plant (`#11`), while a player with >=1 city in Spain succeeds; ineligible opponents are cleanly skipped in Nuclear bidding with an action-log explanation.
  - Triggering Step 2 injects `#18, #22, #27` at the top of `draw_pile` BEFORE the Step 2 lowest-plant replacement draw, bringing `#18` directly into the market and logging the Spain & Portugal wind-power injection.
  - Step 1 Phase 5 refill adds `0` Uranium, and Step 2 refills Uranium per table.
- [ ] Run `python3 testing/run_tests.py` and confirm all tests pass (exit code 0).
- [ ] Run `python3 tools/validate_repo.py` and confirm validation passes (exit code 0).
- [ ] Verify `script/singleton/scenes.gd` has `var FIRST_SCENE = MAIN_MENU`.

## Acceptance Criteria
- Spain & Portugal is selectable and playable in Original and Recharged modes with reusable regional Nuclear bans, Step 2 wind-plant deck injection, accurate replenishment, rules notes, and explanatory action logs.
