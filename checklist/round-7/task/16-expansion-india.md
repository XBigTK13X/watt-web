# Task 16: Expansion Map 14 - Indian Subcontinent (India)

## Goal
Enable and fully support the **Indian Subcontinent (India)** expansion map in both `original` and `recharged` rulesets by reusing `remove_plants: [11]` and `resource_pool_limits.uranium = 8`, and implementing **Step-gated resource market prices** (`1..3` Step 1, `1..5` Step 2, `1..16` Step 3), **round-robin single-token Phase 3 purchasing**, **low-efficiency Garbage plants (`cost + 1` to fire, `2 * cost` storage unchanged)**, **Phase 4 Grid Overload / Power Outage tracking (`> 2 * player_count` new cities)**, **Phase 5 mandatory maximum powering validation**, **`-3 Elektro` per city outage penalty**, and the **final-round outage Bureaucracy exception**, with UI indicators, rules notes, and explanatory action logs.

## Reference Documents
- `airef/game-rules/md/map-australia-india.md` (Map B: Indian Subcontinent)
- `airef/game-rules/md/ruleset-base-game-recharged.md`
- `airef/expansion-order.md` (#14 Indian Subcontinent)
- `airef/recharged-differences.md`

## Relevant Files
- `data/maps/india.json`
- `script/instance/rules/resource_market.gd`
- `script/instance/rules/game_engine.gd`
- `script/instance/rules/purchase_rules.gd`
- `script/instance/rules/bureaucracy_rules.gd`
- `script/instance/rules/automa_controller.gd`
- `script/instance/rules/robots_expansion.gd`
- `script/instance/ui/resource_market_panel.gd`
- `script/instance/ui/resource_track_grid.gd`
- `script/instance/ui/bureaucracy_panel.gd`
- `script/instance/ui/client_dashboard_view.gd`
- `script/instance/ui/rules_reference_modal.gd`
- `testing/suites/expansion_maps_tests.gd`

## Implementation Checklist
- [ ] Implement **Step-Gated Resource Market Access** (`rule_overrides.step_max_resource_price: [3, 5, 16]`):
  - In `ResourceMarket.next_unit_price()` / `buy_one()` (with optional `max_price` parameter), `GameEngine._handle_buy_resource()`, and `PurchaseRules._unaffordable_minimum()`, reject purchasing any token whose space price exceeds the current Step's maximum (`3` in Step 1, `5` in Step 2, `16` in Step 3).
  - Phase 5 `restock()` still fills all spaces from highest downward, including currently locked spaces.
  - Visually mark locked price spaces in `ResourceTrackGrid` (Host and Client) with a clear Step-locked indicator.
- [ ] Implement **Round-Robin Single-Token Phase 3** (`rule_overrides.round_robin_single_token_buy: true`):
  - Track `state.phase_three_passed_seats` (reset at start of Phase 3).
  - Reject multi-token purchase requests in `_handle_buy_resource()` when `round_robin_single_token_buy` is true (max 1 token per turn); after buying 1 token, immediately advance reverse-order to the next non-passed seat.
  - When a seat passes Phase 3, add it to `phase_three_passed_seats` (cannot buy again this round); Phase 3 finishes when all seats are in `phase_three_passed_seats`.
  - Update `ResourceMarketPanel`, `ClientDashboardView`, and `AutomaController` / `RobotsExpansion` to operate cleanly in single-token round-robin turns on India.
- [ ] Implement **Low-Efficiency Garbage Plants** (`rule_overrides.garbage_extra_firing_cost: 1`):
  - In `BureaucracyRules._resolve_plant_fuel()`, `_resolve_plant_fuel_from_tokens()`, `preview_power_plants()`, and Automa fuel planning, require `plant.fuel_cost + 1` Garbage tokens to fire any pure Garbage plant while keeping `ResourceMarket.plant_storage_capacity()` unchanged at `2 * plant.fuel_cost`.
  - Display the modified Garbage firing cost (`+1` India efficiency rule) on `OwnedPlantCard` / `BureaucracyPanel` and log it when firing Garbage plants.
- [ ] Implement **Phase 4 Grid Overload & Power Outage Trigger** (`rule_overrides.grid_outage_enabled: true`):
  - Track `state.round_new_cities_built` across all players in Phase 4 (reset to `0` at start of Phase 4; increment on every built city).
  - In `BureaucracyRules._finalize_phase_four()`, set `state.grid_outage_active = (round_new_cities_built > 2 * state.players.size())` (`>= 5/7/9/11/13` for `2/3/4/5/6` players). When triggered, log `[India] Grid Power Outage triggered (X new cities built > 2 * N players): all players lose 3E per connected city in Phase 5`.
  - Display live Phase 4 build counter / outage warning banner in Host & Client HUDs.
- [ ] Implement **Phase 5 Mandatory Maximum Powering, Outage Penalty & Final-Round Outage Exception**:
  - Add a deterministic helper `BureaucracyRules.max_powerable_cities(player, state)` evaluating all legal subsets of owned plants with optimal fuel allocation (respecting free redistribution and India's Garbage `cost + 1` rule).
  - Reject `_handle_power_plants()` and `_handle_pass_bureaucracy()` when `rule_overrides.mandatory_max_powering` is true if the submission powers fewer than `min(built_cities, max_powerable_cities)`, returning an explicit error explaining the mandatory full-powering rule.
  - When `state.grid_outage_active` is true, subtract `3 * built_cities` Elektro (floored at `0`) from each player's Phase 5 payout and log `[India] Grid Power Outage penalty: -XE (3E x Y cities)`.
  - **Final-Round Outage Exception:** If `state.end_game_triggered` AND `state.grid_outage_active` occur in the same Phase 4, execute one normal cash-paying Phase 5 Bureaucracy (with the `-3E * built_cities` penalty applied to player cash for tiebreakers) before finalizing end-game standings, logging `[India] Final-round Grid Power Outage triggered: resolving cash Bureaucracy with penalty before final standings`.
- [ ] Update `data/maps/india.json`:
  - Set `enabled: true` and `editions: ["original", "recharged"]`.
  - Set `start_resources: [1, 2, 2, 6]` (Coal `1..8`, Oil `2..8`, Garbage `2..8`, Uranium `6, 7, 8, 10, 12, 14, 16` = 7 tokens on board, 1 in supply with `resource_pool_limits.uranium: 8`).
  - Populate India's exact replenishment table from `airef/game-rules/md/map-australia-india.md`:
    - 2P: `[4,1,1,1]`, `[5,2,3,1]`, `[4,2,4,1]`
    - 3P: `[4,2,1,1]`, `[5,2,3,1]`, `[4,3,4,1]`
    - 4P: `[5,2,3,1]`, `[6,3,4,2]`, `[5,4,6,1]`
    - 5P: `[6,3,4,2]`, `[7,4,5,2]`, `[6,5,7,2]`
    - 6P: `[7,4,4,2]`, `[8,5,7,3]`, `[7,6,9,2]`
  - Verify split cities (`bangalore a/b`, `mumbai a/b`, `delhi a/b`), configure `rule_overrides` (`remove_plants: [11]`, `resource_pool_limits: { "uranium": 8 }`, `step_max_resource_price: [3, 5, 16]`, `round_robin_single_token_buy: true`, `garbage_extra_firing_cost: 1`, `grid_outage_enabled: true`, `mandatory_max_powering: true`), and write clear `rules_summary` / `rules_notes_by_edition`.

## Constraints & Edge Cases
- Keep `bureaucracy_rules.gd` modular: extract India's mandatory-powering solver and outage helpers into a dedicated helper script (e.g. `script/instance/rules/india_rules.gd`) so `bureaucracy_rules.gd` stays concise and maintainable.
- Verify Uranium starting market has 7 tokens on `6..16` and only 1 left in supply (`8` total cap), so restock never exceeds `8` Uranium across board + players.
- Ensure `BureaucracyPanel` pre-selects a valid maximum-powering set on India so players are not frustrated by rejections.
- Follow all Watt Web coding standards (no comments, no single-character variable names, no abbreviations).

## Verification & Tests
- [ ] Add India unit tests to `testing/suites/expansion_maps_tests.gd` (or a new `india_australia_tests.gd` suite registered in `testing/run_tests.gd`) verifying:
  - Setup removes Plant `#11`, caps Uranium supply at `8`, and initializes `[1, 2, 2, 6]`.
  - Step 1 blocks buying tokens on spaces `> 3`; Step 2 blocks spaces `> 5`; Step 3 unlocks all spaces `1..16`.
  - Round-robin Phase 3 allows at most 1 token per turn, rotates reverse turn order until all seats pass, and prevents passed seats from buying again that round.
  - Garbage plant `#24` (cost 2, capacity 4) requires 3 Garbage to fire on India while still storing max 4.
  - Building `> 2 * player_count` cities in Phase 4 sets `grid_outage_active`, applies `-3E * built_cities` (floored at `0`), and logs `[India]` outage details; building `<= 2 * player_count` does NOT trigger outage.
  - Mandatory powering rejects under-powering when resources permit powering more connected cities.
  - Final-round outage exception pays out cash (minus `-3E/city` penalty) before ending the game.
- [ ] Run `python3 testing/run_tests.py` and confirm all tests pass (exit code 0).
- [ ] Run `python3 tools/validate_repo.py` and confirm validation passes (exit code 0).
- [ ] Verify `script/singleton/scenes.gd` has `var FIRST_SCENE = MAIN_MENU`.

## Acceptance Criteria
- Indian Subcontinent is selectable and playable in Original and Recharged modes with Step-gated market prices, round-robin Phase 3, low-efficiency Garbage plants, mandatory max powering, Grid Power Outage & final-round exception, rules notes, and explanatory action logs.
