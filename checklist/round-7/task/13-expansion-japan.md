# Task 13: Expansion Map 11 - Japan

## Goal
Enable and fully support the **Japan** expansion map in both `original` and `recharged` rulesets by introducing **per-city custom slot definitions** (`slot_costs`, `slot_min_steps`, `is_starting_city`) across `MapDefinition`, `MapGraph`, `GameEngine`, Automa, and map rendering UI, implementing Japan's **dual separate networks**, **6 designated starting cities with dual `10 Elektro` Step 1 slots**, **Round 1 starting-city build restrictions**, and **2-slot small cities** (`10/15` and Step 2 `15/20`), with rules notes and action-log entries.

## Reference Documents
- `airef/game-rules/md/map-russia-japan.md` (Map B: Japan)
- `airef/game-rules/md/ruleset-base-game-recharged.md`
- `airef/expansion-order.md` (#11 Japan)
- `airef/recharged-differences.md`

## Relevant Files
- `data/maps/japan.json`
- `script/instance/data/map_definition.gd`
- `script/instance/rules/map_graph.gd`
- `script/instance/rules/game_engine.gd`
- `script/instance/rules/purchase_rules.gd`
- `script/instance/rules/robots_expansion.gd`
- `script/instance/rules/automa_controller.gd`
- `script/instance/ui/map_canvas_view.gd`
- `script/instance/ui/client_map_view.gd`
- `script/instance/ui/rules_reference_modal.gd`
- `testing/suites/expansion_maps_tests.gd`

## Implementation Checklist
- [ ] Extend `MapDefinition` city entries with optional custom slot metadata (defaulting to standard `slot_costs: [10, 15, 20]`, `slot_min_steps: [1, 2, 3]`, `is_starting_city: false`):
  - Add helper methods on `MapDefinition` or `MapGraph`: `get_city_slot_costs(map_definition, city_id)`, `get_city_slot_min_steps(map_definition, city_id)`, `get_next_open_slot_cost(map_definition, city_id, occupants_count, current_step)` (returns `-1` if city is full or next slot's `min_step > current_step`).
  - Refactor `MapGraph.city_build_cost()`, `next_staged_city_cost()`, `calculate_staged_cart()`, `GameEngine._build_single_city_step()`, and `RobotsExpansion` to use `get_next_open_slot_cost()` instead of hardcoded `10 + occupants.size() * 5` and `occupants.size() >= step`.
- [ ] Implement Japan's **Dual Networks & Restricted Starting Cities** (`rule_overrides.restricted_starting_cities: true`, `max_separate_networks: 2`):
  - Track `player.network_starts` (array of starting city IDs, max length `2`).
  - **Round 1 rule:** Players may build `0`, `1`, or `2` houses, and ONLY in designated starting cities (`is_starting_city == true`). A player may build 2 houses in Round 1 ONLY by starting 2 separate networks (2 different starting cities, never expanding along edges in Round 1).
  - **Round 2+ rule:** Players may expand along edges from any built city (paying printed connection cost + open slot cost, including entering another starting city via connection) OR start their 1st or 2nd network (if `player.network_starts.size() < 2`) directly in any designated starting city with an open slot (`10E` slots in Step 1-3, or `20E` 3rd slot in Step 3) at `0` connection cost. If all slots of all available starting cities are occupied, a player cannot start a 2nd network.
  - Record explicit action-log notes when starting Network #1 or Network #2 in a starting city (`[Japan] Started Network #2 in Tokyo (10E starting slot)`).
- [ ] Update `MapCanvasView` and `ClientMapView` to render custom per-city slot counts (`2` vs `3` circles/slots), custom slot costs (`10/10/20`, `10/15`, `15/20`), locked Step 2 small-city indicators, and visual highlight badges for the 6 designated starting cities.
- [ ] Inspect `data/maps/japan.json` (cross-referencing `airef/physical/map/web/japan.jpg` via Python script if needed to confirm which cities are 2-slot `10/15` vs Step 2 `15/20`) and update `data/maps/japan.json`:
  - Annotate the 6 starting cities (`Fukuoka`, `Kobe`, `Osaka`, `Sapporo`, `Tokyo`, `Yokohama`) with `is_starting_city: true`, `slot_costs: [10, 10, 20]`, `slot_min_steps: [1, 1, 3]`.
  - Annotate all 2-slot early (`[10, 15]`, `[1, 2]`) and Step 2 (`[15, 20]`, `[2, 3]`) small cities.
  - Set `start_resources: [2, 4, 6, 12]`, source and populate Japan's official replenishment table, configure `rule_overrides`, `rules_summary`, `rules_notes_by_edition`, and set `enabled: true`, `editions: ["original", "recharged"]`.
- [ ] In `script/instance/rules/recharged_trust.gd`, implement Japan's 2P Recharged Trust addendum (`map-russia-japan.md`): the Trust's 6 setup houses may span 2 separate networks with at most 2 houses in starting cities, and when a human player places their first house in a starting city, do NOT place a Trust `15E` house there.

## Constraints & Edge Cases
- Two different players can occupy the two `10 Elektro` slots of the same starting city in Step 1, but a single player can NEVER own 2 houses in the same city.
- Step 2 small cities (`[15, 20]`) must be unbuildable in Step 1 (`get_next_open_slot_cost` returns `-1`), unlock at `15E` in Step 2, and allow a 2nd house at `20E` in Step 3 (max 2 houses total).
- Ensure `MapGraph.calculate_staged_cart()` properly validates Round 1 builds (at most 2 starting cities, no non-starting cities) and Round 2+ mixed builds (e.g. starting Network #2 + expanding Network #1 in one turn).
- Follow all Watt Web coding standards (no comments, no single-character variable names, no abbreviations).

## Verification & Tests
- [ ] Add Japan unit tests to `testing/suites/expansion_maps_tests.gd` verifying:
  - Starting resources match `[2, 4, 6, 12]` (Coal 21, Oil 15, Garbage 9, Uranium 3).
  - In Round 1, building in a non-starting city is rejected; building in 2 different starting cities succeeds (each costing `10E` with `0` connection cost) and logs Network #1 and Network #2 starts; two different players can both occupy a starting city's `10E` slots in Step 1.
  - In Round 2+, a player with 1 network can expand normally OR start a 2nd network in an open starting city; once all starting cities are full, a 2nd network cannot be started.
  - Early 2-slot small city allows 1st house at `10E` (Step 1), 2nd at `15E` (Step 2), and rejects a 3rd house in Step 3.
  - Step 2 small city rejects building in Step 1, allows `15E` in Step 2 and `20E` in Step 3, and rejects a 3rd house.
- [ ] Run `python3 testing/run_tests.py` and confirm all tests pass (exit code 0).
- [ ] Run `python3 tools/validate_repo.py` and confirm validation passes (exit code 0).
- [ ] Verify `script/singleton/scenes.gd` has `var FIRST_SCENE = MAIN_MENU`.

## Acceptance Criteria
- Japan is selectable and playable in Original and Recharged modes with per-city custom slots, dual networks, 6 starting cities, 2-slot small cities, updated map visuals, rules notes, and explanatory action logs.
