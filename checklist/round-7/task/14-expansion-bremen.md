# Task 14: Expansion Map 12 - Bremen

## Goal
Create and enable the **Bremen** expansion map (`data/maps/bremen.json` + clean-room generated map graphics) by reusing custom per-city slots (`[8, 14, 20]` standard districts, `[8, 14]` 2-slot small districts) and fixed plant removals (`no Nuclear`), adding **reduced global resource pool limits** (`22` Coal/Oil/Garbage, `0` Uranium) and **flat district-cost pathfinding** (`connection_cost_mode: "district_cost"`), configuring Bremen's custom Step 2 (`5`/`4`) and end-game (`13`/`12`/`11`) thresholds, and providing rules notes and detailed district-cost action logs.

## Reference Documents
- `airef/game-rules/md/map-bremen-manhattan.md` (Map A: Bremen)
- `airef/game-rules/md/ruleset-base-game-recharged.md`
- `airef/expansion-order.md` (#12 Bremen)
- `airef/recharged-differences.md`

## Relevant Files
- `data/maps/bremen.json` (new)
- `tools/build_assets.py` (verify map graphic generator picks up `bremen.json` cleanly)
- `script/instance/data/map_definition.gd`
- `script/instance/rules/resource_market.gd`
- `script/instance/rules/map_graph.gd`
- `script/instance/rules/game_engine.gd`
- `script/instance/rules/plant_market.gd`
- `script/instance/rules/robots_expansion.gd`
- `script/instance/ui/map_canvas_view.gd`
- `script/instance/ui/client_map_view.gd`
- `script/instance/ui/rules_reference_modal.gd`
- `testing/suites/expansion_maps_tests.gd`

## Implementation Checklist
- [x] Author clean-room `data/maps/bremen.json` matching Bremen's 5 regions, districts, coordinates, district adjacencies (including zero-cost dotted river crossings across Weser and Lesum), per-district `district_cost`, standard `slot_costs: [8, 14, 20]` (`slot_min_steps: [1, 2, 3]`), small 2-slot districts (`slot_costs: [8, 14]`, `slot_min_steps: [1, 2]`, e.g. Findorff), `start_resources: [1, 3, 3, 0]`, custom `step_two_cities` (`5` for 2-5P, `4` for 6P), custom `end_game_cities` (`13` for 2-4P, `12` for 5P, `11` for 6P), `regions` (`3, 3, 4, 5, 5` for 2-6P), `removed_plants: 0`, and Bremen's replenishment table. Set `editions: ["original", "recharged"]` (noting in `rules_notes_by_edition` that Bremen is a 2024 Recharged release adaptable to Original rules) and `enabled: true`.
- [x] Run `./regenerate_assets.sh --graphics` so clean-room `map_bremen_base.jpg`, `map_bremen_preview.jpg`, `map_bremen_overlay.png`, and `map_bremen_region_mask.png` are generated and imported in `asset/generated/graphics/map/`.
- [x] Implement **Reduced Global Resource Pool Limits** (`rule_overrides.resource_pool_limits`, e.g. `{ "coal": 22, "oil": 22, "garbage": 22, "uranium": 0 }`):
  - Update `ResourceMarket.restock()` and `BureaucracyRules._restock_resources_and_cycle_market()` to read per-resource `max_supply` from `rule_overrides.resource_pool_limits` (defaulting to `24` for Coal/Oil/Garbage and `12` for Uranium).
  - Verify `start_resources` initializes Coal `1..8` (note: with 22 Coal max supply, verify whether spaces `1..8` cap at 22 tokens total or remove 2 from supply before placing; document exact behavior cleanly in code & tests).
- [x] Support player-count-conditional fixed plant removals in `PlantMarket.setup_deck_and_market()`:
  - Remove `[11, 17, 23, 28, 34, 36, 38, 39, 46]` for all player counts (all Nuclear plants removed), plus `[31, 50]` for 2-4 players, with **zero** additional random removals.
  - Log `[Bremen] Removed N power plants (no Nuclear) and 2 tokens each of Coal/Oil/Garbage + all Uranium`.
- [x] Implement **Flat District-Cost Pathfinding** (`rule_overrides.connection_cost_mode: "district_cost"`):
  - Load `district_cost` on city/district entries in `MapDefinition.from_dictionary()`.
  - In `MapGraph.shortest_connection_path()`, when `connection_cost_mode == "district_cost"`, moving from `current_city` to adjacent `neighbor_id` adds `neighbor_city.district_cost` (so total path cost equals the sum of printed district costs for all traversed intermediate districts + the destination district, excluding the origin district already in the player's network).
  - Update `GameEngine._build_single_city_step()` action log to report district path costs clearly (e.g. `[Bremen] District costs 17E (Hafen 9E + Gröpelingen 8E) + 8E slot = 25E`).
  - Update `MapCanvasView` and `ClientMapView` to render each district's flat `district_cost` badge clearly and suppress classic edge-cost numbers when `connection_cost_mode == "district_cost"`.
- [x] In `script/instance/rules/recharged_trust.gd`, implement Bremen's 2P Recharged Trust addendum (`map-bremen-manhattan.md`): Trust starts with `12` houses (plus 1 order house), `4` placed on `8E` spaces of `4` adjacent districts at setup, and whenever a human connects an empty small (2-slot) district while Trust has supply houses, immediately block the second slot with a Trust house (`[Bremen - Trust] Blocked small district <District>`).

## Constraints & Edge Cases
- Verify the PDF worked example directly in unit tests: owning `Seehausen` (cost `14`) and connecting to `Gröpelingen` (cost `8`) via `Hafen` (cost `9`) in Step 1 must cost exactly `9 + 8 = 17` district cost + `8` slot cost = `25 Elektro` (NOT charging Seehausen's `14`).
- Small districts (2 slots) must remain capped at 2 houses even in Step 3.
- Do not reference any file inside `airef/physical/` from `data/`, `script/`, `scene/`, or `asset/` (clean-room boundary checked by `tools/validate_repo.py`).
- Follow all Watt Web coding standards (no comments, no single-character variable names, no abbreviations).

## Verification & Tests
- [x] Add Bremen unit tests to `testing/suites/expansion_maps_tests.gd` verifying:
  - Fixed plant removals remove all 9 plants (`11, 17, 23, 28, 34, 36, 38, 39, 46`) for 5-6P and 11 plants (adding `31, 50`) for 2-4P with no extra random removals.
  - Global resource pool caps Coal/Oil/Garbage at `22` and Uranium at `0` (Phase 5 never adds Uranium or exceeds `22` tokens of Coal/Oil/Garbage across market + player storage).
  - Flat district-cost pathfinding reproduces the worked example (`Seehausen -> Hafen (9) -> Gröpelingen (8)` + `8E` slot = `25E`), including zero extra cost for river crossings.
  - Small district allows 2 houses (`8E`, `14E`) and rejects a 3rd house in Step 3.
  - Step 2 triggers at `5` (2-5P) / `4` (6P) districts and end-game triggers at `13` (2-4P) / `12` (5P) / `11` (6P).
  - Generated map preview texture for `bremen` loads non-null in `VW.Assets.get_map_preview_texture("bremen")`.
- [x] Run `python3 testing/run_tests.py` and confirm all tests pass (exit code 0).
- [x] Run `python3 tools/validate_repo.py` and confirm validation passes (exit code 0).
- [x] Verify `script/singleton/scenes.gd` has `var FIRST_SCENE = MAIN_MENU`.

## Acceptance Criteria
- Bremen is extracted with clean-room graphics, selectable and playable with flat district costs, `8/14/20` and 2-slot small districts, reduced resource pools, no Nuclear plants, custom thresholds, rules notes, and explanatory action logs.
