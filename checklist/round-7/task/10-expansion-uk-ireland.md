# Task 10: Expansion Map 08 - United Kingdom & Ireland

## Goal
Enable and fully support the **United Kingdom & Ireland** expansion map in both `original` and `recharged` rulesets by reusing the regional Nuclear ban (Republic of Ireland banned; Great Britain + Northern Ireland allowed) and introducing **empty starting resource support** (`0` Uranium), **early `Step 3` placement** (2 cards underneath), **two-island region contiguity validation**, and **dual-island networks with a `20 Elektro` sea crossing** (including Robots support, setup/in-game rules notes, and action-log entries).

## Reference Documents
- `airef/game-rules/md/map-northern-europe-united-kingdom.md` (Map B: United Kingdom & Ireland)
- `airef/game-rules/md/ruleset-base-game-recharged.md`
- `airef/expansion-order.md` (#8 UK & Ireland)
- `airef/recharged-differences.md`

## Relevant Files
- `data/maps/uk_ireland.json`
- `script/instance/data/map_definition.gd`
- `script/instance/rules/resource_market.gd`
- `script/instance/rules/plant_market.gd`
- `script/instance/rules/match_setup_rules.gd`
- `script/instance/rules/map_graph.gd`
- `script/instance/rules/game_engine.gd`
- `script/instance/rules/robots_expansion.gd`
- `script/instance/ui/setup_regions_step.gd`
- `script/instance/ui/rules_reference_modal.gd`
- `testing/suites/expansion_maps_tests.gd`

## Implementation Checklist
- [ ] Update `ResourceMarket.create_market(start_resources)` to treat `<= 0` (e.g. `0` or `-1`) as an empty starting track (`0` tokens placed on the board; all tokens start in supply).
- [ ] Extend `PlantMarket.setup_deck_and_market()` with `rule_overrides.step_three_cards_underneath` (integer, e.g. `2`): insert the `Step 3` card (`0`) `N` positions above the bottom of `draw_pile` so 2 power plants sit underneath it (and verify `draw_replacement()` shuffles those 2 cards together with cycled high plants when `Step 3` is drawn, logging `[UK & Ireland] Early Step 3 card placed with 2 plants underneath`).
- [ ] Inspect `data/maps/uk_ireland.json` regions and tag each region with `island_id` (`"great_britain"` for Scotland, North England, South England, Wales; `"ireland"` for Northern Ireland, Republic of Ireland) and identify the exact Republic of Ireland `region_id` for `nuclear_allowed_regions`.
- [ ] Implement **Two-Island Region Contiguity** (`rule_overrides.contiguous_per_island: true`):
  - Update `MatchSetupRules.are_regions_connected()` and `is_region_adjacent_to_any()` plus `SetupRegionsStep` (`_select_active_regions` / `auto_select_regions` / region button validation) so players may pick regions on both islands provided all chosen regions on the same island form a single connected component (e.g., `Republic of Ireland + Wales + North England` is valid; `Republic of Ireland + Wales + Scotland` is invalid).
- [ ] Implement **Dual-Island Networks (`20 Elektro` Sea Crossing)** (`rule_overrides.second_network_crossing_cost: 20`):
  - In `MapGraph.shortest_connection_path()`, `city_build_cost()`, and `calculate_staged_cart()`, when a player owns >=1 city on one island (`island_id`) and `0` cities on the target city's island, compute `connection_cost = 20` (virtual sea crossing) with path `[target_city_id]` and flag `sea_crossing = true`. Once the player owns >=1 city on both islands, normal Dijkstra traces paths within each island independently.
  - Update `GameEngine._build_single_city_step()` to log `[UK & Ireland] Paid 20E sea crossing to start second island network` whenever a player establishes their first city on the opposite island.
  - Update `RobotsExpansion._city_cost_for_robot()` so Robots evaluate `20 + slot_cost` for starting a second network on the opposite island and choose it when it is the cheapest legal move.
- [ ] Update `data/maps/uk_ireland.json`:
  - Set `enabled: true` and `editions: ["original", "recharged"]`.
  - Set `start_resources: [1, 3, 5, 0]` (Coal `1..8`, Oil `3..8`, Garbage `5..8`, Uranium empty `0`).
  - Populate UK & Ireland's exact replenishment table from `airef/game-rules/md/map-northern-europe-united-kingdom.md`:
    - 2P: `[3,2,1,1]`, `[4,3,2,1]`, `[3,3,2,1]`
    - 3P: `[3,2,1,1]`, `[5,4,2,2]`, `[3,2,2,1]`
    - 4P: `[4,3,2,1]`, `[6,5,3,3]`, `[4,3,3,1]`
    - 5P: `[5,4,3,2]`, `[7,6,3,4]`, `[5,4,5,2]`
    - 6P: `[6,5,3,2]`, `[8,7,5,4]`, `[6,5,5,3]`
  - Configure `rule_overrides` (`nuclear_allowed_regions`, `nuclear_ban_reason`, `step_three_cards_underneath: 2`, `contiguous_per_island: true`, `second_network_crossing_cost: 20`) and clear `rules_summary` / `rules_notes_by_edition`.

## Constraints & Edge Cases
- A player may only use the `20 Elektro` sea crossing once (when they have `0` cities on the other island); once they own a city on that island, all subsequent cities on that island must trace normal printed paths from their existing cities on that island.
- Ensure staged multi-city carts in `MapGraph.calculate_staged_cart()` handle buying a city on the opposite island (`20E`) AND a second connected city on that same island in a single Phase 4 commit accurately.
- Follow all Watt Web coding standards (no comments, no single-character variable names, no abbreviations).

## Verification & Tests
- [ ] Add UK & Ireland unit tests to `testing/suites/expansion_maps_tests.gd` verifying:
  - Starting Uranium stock is `0` (all 12 in supply), and Phase 5 restocks Uranium onto space `16` downward.
  - `draw_pile` places `Step 3` (`0`) at index `draw_pile.size() - 3` (2 cards underneath).
  - Region contiguity accepts `Ireland + Wales + North England` and rejects `Ireland + Wales + Scotland`.
  - Republic-of-Ireland-only player cannot buy Nuclear plants; owning a city in Northern Ireland or Great Britain unlocks Nuclear plants.
  - Building first city on opposite island charges `20 + slot_cost` and logs the sea crossing; building a second city on that island uses normal printed edge costs.
  - Multi-city staged cart across the sea crossing computes exact total cost.
  - Robots evaluate the `20 + slot_cost` sea crossing properly.
- [ ] Run `python3 testing/run_tests.py` and confirm all tests pass (exit code 0).
- [ ] Run `python3 tools/validate_repo.py` and confirm validation passes (exit code 0).
- [ ] Verify `script/singleton/scenes.gd` has `var FIRST_SCENE = MAIN_MENU`.

## Acceptance Criteria
- United Kingdom & Ireland is selectable and playable in Original and Recharged modes with empty starting Uranium, early Step 3, two-island region selection, dual-island `20E` sea crossings, Nuclear ban, rules notes, and explanatory action logs.
