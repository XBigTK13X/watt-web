# Task 17: Expansion Map 15 - Australia

## Goal
Enable and fully support the **Australia** expansion map in both `original` and `recharged` rulesets by implementing **non-adjacent 5-region selection**, **Nuclear power plants reworked as Uranium Mines** (unlimited ownership outside `max_plants`, 0 cities powered, still counted for Phase 1 tiebreakers, ignored by Robots), the **separate 12-space Uranium Export Market** with a **Phase 5 reverse-order Uranium Sales sub-phase** (including end-game final sales and negative foreign-demand removals), **Step 3 CO2 Tax 10-space resource track shift** (`1..2` disabled, 6 cheapest tokens moved to `9..10`), and the **global `20 Elektro` connection cost cap** (with Robots random-region/city rule), plus Host & Client UI, rules notes, and action-log entries.

## Reference Documents
- `airef/game-rules/md/map-australia-india.md` (Map A: Australia)
- `airef/game-rules/md/ruleset-base-game-recharged.md`
- `airef/expansion-order.md` (#15 Australia)
- `airef/recharged-differences.md`

## Relevant Files
- `data/maps/australia.json`
- `script/instance/rules/australia_rules.gd` (new modular helper)
- `script/instance/rules/match_setup_rules.gd`
- `script/instance/rules/resource_market.gd`
- `script/instance/rules/auction_rules.gd`
- `script/instance/rules/map_graph.gd`
- `script/instance/rules/bureaucracy_rules.gd`
- `script/instance/rules/game_engine.gd`
- `script/instance/rules/robots_expansion.gd`
- `script/instance/rules/automa_controller.gd`
- `script/instance/network/protocol.gd`
- `script/singleton/network.gd`
- `script/instance/ui/setup_regions_step.gd`
- `script/instance/ui/resource_track_grid.gd`
- `script/instance/ui/resource_market_panel.gd`
- `script/instance/ui/bureaucracy_panel.gd`
- `script/instance/ui/player_summary_strip.gd`
- `script/instance/ui/client_dashboard_view.gd`
- `script/instance/ui/rules_reference_modal.gd`
- `testing/suites/expansion_maps_tests.gd` (or `india_australia_tests.gd`)

## Implementation Checklist
- [x] Implement **Non-Adjacent Region Selection** (`rule_overrides.allow_non_adjacent_regions: true`):
  - Update `MatchSetupRules.are_regions_connected()`, `SetupRegionsStep` validation, and `player_count_info.regions` (`2, 3, 4, 5, 5` for 2-6P across Australia's 5 regions) so any `required_region_count` regions can be chosen regardless of adjacency.
- [x] Implement **Nuclear Power Plants as Uranium Mines** (`rule_overrides.nuclear_plants_are_uranium_mines: true`):
  - Track owned Uranium Mines separately on player state (`player.uranium_mines = []`) OR filter Nuclear plants out of regular `max_plants` checks so players can own up to `max_plants` regular plants PLUS unlimited Uranium Mines.
  - Ensure `GameEngine._highest_plant()` includes Uranium Mines for Phase 1 turn-order tiebreakers.
  - Ensure Uranium Mines power `0` cities, store `0` fuel, never trigger plant replacement when bought, and Robots never bid on or buy Uranium Mines (`robots_expansion.gd`).
  - Log `[Australia] Acquired Uranium Mine #N (does not count toward plant limit)` on auction win.
- [x] Implement **Separate 12-Space Uranium Export Market & Phase 5 Uranium Sales Sub-Phase**:
  - Initialize `state.uranium_export_market` (12 spaces `1..12`, 1 token max per space, starts with 1 token on all 12 spaces; standard `resource_market.uranium` stays empty and unbuyable in Phase 3).
  - Add `NetworkProtocol.ACTION_SELL_URANIUM` (parameters `{ sell = true/false }`) and sub-phase state `state.uranium_sales_active` after city powering in Phase 5 (and also once as a final tiebreaker step after end-game city powering when `state.end_game_triggered` is true!).
  - Iterate seats owning >=1 Uranium Mine in **reverse turn order** (skip seats with 0 mines automatically):
    - If selling (all-or-nothing): compute `units = sum(mine.cities_powered for mine in player.uranium_mines)`, multiply by `highest_available_export_space` (the highest-numbered space on the 12-space track that is currently empty, per `map-australia-india.md`: "highest available space number on the Uranium market track"), and after collecting Elektro, place `1` Uranium token per owned Uranium Mine onto the highest available spaces, lowering the export price for subsequent sellers.
    - Log `[Australia] Sold X Uranium units at YE/unit = +ZE (placed M token(s) on Uranium export track)`.
  - After all mine owners act, remove `abs(uranium_rate)` tokens from the **cheapest** occupied spaces of `uranium_export_market` per Australia's replenishment table (`-1/-2/-3` for 2-3P, `-2/-2/-4` for 4P, `-2/-3/-5` for 5P, `-3/-3/-6` for 6P), logging `[Australia] Foreign Uranium demand removed K token(s) from cheapest export spaces`.
- [x] Implement **Step 3 CO2 Tax Track Shift** (`rule_overrides.step_three_co2_tax: true`):
  - Configure Australia's Coal, Oil, and Garbage markets with 10 spaces (`1..10`, capacity 3 each) where spaces `9` and `10` start disabled (`active = false`) in Steps 1-2.
  - On Step 3 activation (both immediate and deferred in `PlantMarket`), disable spaces `1` and `2`, enable spaces `9` and `10`, and immediately shift the up to 6 cheapest tokens of each resource (`Coal`, `Oil`, `Garbage`) from spaces `1..2` onto spaces `9..10`. Log `[Australia] Step 3 CO2 Tax: disabled spaces 1-2, unlocked spaces 9-10, shifted cheapest tokens`.
  - Update `ResourceMarket` buying/restocking and `ResourceTrackGrid` UI to respect disabled/active bins cleanly.
- [x] Implement **Global `20 Elektro` Connection Cap** (`rule_overrides.global_connection_cost_cap: 20`):
  - In `MapGraph.shortest_connection_path()`, `city_build_cost()`, and `calculate_staged_cart()`, cap connection cost for any active-region city at `min(printed_path_cost, 20)` (treating a `20E` direct jump as valid even when no printed path exists or printed path exceeds `20E`), logging `[Australia] Used 20E global connection cap to reach <City>` when the cap applies.
  - Implement the Robots `20E` global connection rule (random active region + random available city when no printed path `< 20`).
- [x] Update Host and Client UI (`ResourceMarketPanel`, `ResourceTrackGrid`, `BureaucracyPanel`, `PlayerSummaryStrip`, `ClientDashboardView`, `Network.gd` state sync) to render:
  - 10-space CO2-tax resource track (showing disabled `1..2` in Step 3 and locked `9..10` in Steps 1-2).
  - Separate 12-space Uranium Export Market track and current export price.
  - Player's owned Uranium Mines badge/list and interactive Sell/Hold Uranium prompt during Phase 5 sales sub-phase.
- [x] Update `data/maps/australia.json`:
  - Set `enabled: true` and `editions: ["original", "recharged"]`.
  - Set `start_resources: [1, 3, 4, 0]` (Coal `1..8`, Oil `3..8`, Garbage `4..8`, Uranium not in standard market).
  - Populate Australia's exact replenishment table from `airef/game-rules/md/map-australia-india.md`:
    - 2P: `[3,2,1,-1]`, `[4,3,2,-2]`, `[3,4,3,-3]`
    - 3P: `[4,2,1,-1]`, `[5,3,2,-2]`, `[4,4,3,-3]`
    - 4P: `[5,3,2,-2]`, `[6,5,3,-2]`, `[4,6,4,-4]`
    - 5P: `[7,3,3,-2]`, `[9,5,5,-3]`, `[6,6,6,-5]`
    - 6P: `[7,3,3,-3]`, `[10,5,5,-3]`, `[7,6,6,-6]`
  - Verify split nodes (`melbourne a/b`, `sydney a/b`), configure `rule_overrides` (`remove_plants: [17]`, `allow_non_adjacent_regions: true`, `nuclear_plants_are_uranium_mines: true`, `step_three_co2_tax: true`, `global_connection_cost_cap: 20`), and write clear `rules_summary` / `rules_notes_by_edition`.

## Constraints & Edge Cases
- Keep core engine scripts modular by isolating Australia-specific export market, mine accounting, and CO2 tax shift logic inside `script/instance/rules/australia_rules.gd`.
- When all 12 spaces of the Uranium Export Market are full (at setup before foreign demand removes any), verify that export price is `0` / no empty space exists (or players cannot profit until foreign demand frees high spaces); double check against `map-australia-india.md` so no out-of-bounds index occurs.
- Ensure `UndoManager` and save/load preserve `uranium_export_market`, `uranium_sales_active`, and `player.uranium_mines`.
- Follow all Watt Web coding standards (no comments, no single-character variable names, no abbreviations).

## Verification & Tests
- [x] Add Australia unit/E2E tests verifying:
  - Non-adjacent region selection passes validation for 2P (2 regions), 3P (3), 4P (4), and 5-6P (5); Plant `#17` is removed.
  - Buying a Nuclear plant adds it as a Uranium Mine without counting toward `max_plants`, still counts for Phase 1 tiebreaker, generates `0` electricity, and Robots skip it.
  - Phase 5 reverse-order Uranium sales pay `sum(cities_powered) * highest_available_space`, place 1 token per owned mine (NOT per unit produced) lowering price for later sellers, and foreign demand removes tokens from cheapest spaces.
  - End-game executes one final reverse-order Uranium sale adding Elektro to final tiebreaker money.
  - Step 3 CO2 Tax disables spaces `1..2`, enables `9..10`, and shifts the 6 cheapest tokens of Coal, Oil, and Garbage onto `9..10`.
  - Building to any city caps connection cost at `20 Elektro` and logs `[Australia]` explanations for cap, mine sale, and CO2 tax.
- [x] Run `python3 testing/run_tests.py` and confirm all tests pass (exit code 0).
- [x] Run `python3 tools/validate_repo.py` and confirm validation passes (exit code 0).
- [x] Verify `script/singleton/scenes.gd` has `var FIRST_SCENE = MAIN_MENU`.

## Acceptance Criteria
- Australia is selectable and playable in Original and Recharged modes on Host and Client with Uranium Mines, separate export market & Phase 5/end-game sales, Step 3 CO2 tax shift, `20E` global cap, non-adjacent regions, rules notes, and explanatory action logs.
