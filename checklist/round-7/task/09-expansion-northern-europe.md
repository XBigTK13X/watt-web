# Task 09: Expansion Map 07 - Northern Europe

## Goal
Enable and fully support the **Northern Europe** expansion map in both `original` and `recharged` rulesets by reusing the regional Nuclear ban (Sweden North/South, Finland, Baltic States allowed; Denmark/Norway banned), implementing **region-specific power plant card substitutions** (12 replacement cards, 2 per region, including Nuclear `#10`), and adding Northern Europe's **full-map Step 2 trigger** and **dynamic 2-player end-game threshold**, with rules notes and action-log entries.

## Reference Documents
- `airef/game-rules/md/map-northern-europe-united-kingdom.md` (Map A: Northern Europe)
- `airef/game-rules/md/ruleset-base-game-recharged.md`
- `airef/game-rules/pdf/Power Grid - Expansion - Northern Europe & United Kingdom + Ireland.pdf` (for exact stats of the 12 Northern Europe replacement power plants)
- `airef/expansion-order.md` (#7 Northern Europe)
- `airef/recharged-differences.md`

## Relevant Files
- `data/maps/northern_europe.json`
- `data/decks/` (or map-scoped `replacement_plants` inside `data/maps/northern_europe.json`)
- `script/singleton/database.gd`
- `script/instance/data/plant_definition.gd`
- `script/instance/rules/match_setup_rules.gd`
- `script/instance/rules/plant_market.gd`
- `script/instance/rules/bureaucracy_rules.gd`
- `script/instance/rules/game_engine.gd`
- `script/instance/rules/resource_market.gd`
- `script/instance/rules/auction_rules.gd`
- `script/instance/ui/owned_plant_card.gd`
- `script/instance/ui/plant_market_panel.gd`
- `script/instance/ui/client_dashboard_view.gd`
- `script/instance/ui/rules_reference_modal.gd`
- `testing/suites/expansion_maps_tests.gd`

## Implementation Checklist
- [x] Inspect `airef/game-rules/pdf/Power Grid - Expansion - Northern Europe & United Kingdom + Ireland.pdf` and `data/maps/northern_europe.json` to verify:
  - Exact `region_id` mapping for all 6 regions (`Denmark`, `Norway`, `Sweden (South)`, `Sweden (North)`, `Finland`, `Baltic States`).
  - Exact card stats (`number`, `fuel_type`, `accepted_fuels`, `fuel_cost`, `cities_powered`, `is_ecological`, `is_hybrid`) for all 12 Northern Europe replacement plants:
    - Denmark: `#19`, `#26`
    - Norway: `#07`, `#39`
    - Sweden (South): `#10` (Nuclear), `#25`
    - Sweden (North): `#21`, `#44`
    - Finland: `#32`, `#46`
    - Baltic States: `#18`, `#22`
- [x] Implement match-scoped **Region Power Plant Substitutions**:
  - Store the 12 replacement plant definitions in `data/maps/northern_europe.json` (`rule_overrides.region_plant_substitutions`).
  - In `MatchSetupRules.create_match()`, collect the replacement definitions for every region present in `active_regions` and persist them in `state.plant_overrides` (keyed by string plant number, synced to remote clients via public state).
  - Add a unified lookup helper `GameEngine.get_plant(state, plant_number)` (or `Database.get_plant_for_state(state, plant_number)`) that checks `state.plant_overrides` first and falls back to `Database.get_plant(state.deck_id, plant_number)`. Route auction nuclear-ban checks, resource storage, bureaucracy powering, market sorting (ecological check), Automa evaluation, and UI plant cards through this state-aware lookup so substituted plants (especially Nuclear `#10` when Sweden South is active) behave accurately everywhere.
  - Record a setup action-log entry listing which regional replacement plants were swapped in for the chosen regions (`[Northern Europe] Substituted regional power plants for active regions: ...`).
- [x] Implement **All-Cities-Occupied Step 2 Trigger** (`rule_overrides.step_two_when_all_cities_occupied: true`):
  - In `BureaucracyRules._finalize_phase_four()`, trigger Step 2 if `max_cities >= step_two_cities` **OR** every city in `state.active_regions` has at least `1` occupant, logging the expansion reason when triggered by full occupancy.
- [x] Implement **Dynamic 2-Player End-Game Threshold** (`rule_overrides.two_player_end_game_all_cities: true`):
  - Add helper `GameEngine.end_game_city_threshold(state, map_definition)` returning total city count in `state.active_regions` (`18..22`) for 2-player Northern Europe matches instead of a fixed `21`, and display that resolved threshold in `SetupConfirmStep` and `RulesReferenceModal`.
- [x] Update `data/maps/northern_europe.json`:
  - Set `enabled: true` and `editions: ["original", "recharged"]`.
  - Set `start_resources: [3, 3, 5, 7]` (Coal `3..8`, Oil `3..8`, Garbage `5..8`, Uranium `7..16` = 6 tokens).
  - Populate Northern Europe's exact replenishment table from `airef/game-rules/md/map-northern-europe-united-kingdom.md`:
    - 2P: `[3,2,1,2]`, `[4,3,2,2]`, `[2,1,3,1]`
    - 3P: `[4,2,1,1]`, `[3,2,2,2]`, `[4,3,3,2]`
    - 4P: `[4,3,2,2]`, `[5,3,3,3]`, `[5,4,4,2]`
    - 5P: `[4,3,3,2]`, `[5,4,3,4]`, `[6,5,5,3]`
    - 6P: `[6,4,3,2]`, `[8,6,5,4]`, `[5,5,6,4]`
  - Configure `rule_overrides` (`nuclear_allowed_regions`, `nuclear_ban_reason`, `region_plant_substitutions`, `step_two_when_all_cities_occupied`, `two_player_end_game_all_cities`) and clear `rules_summary` / `rules_notes_by_edition`.

## Constraints & Edge Cases
- When `Sweden (South)` is active, expansion Nuclear Plant `#10` starts in the initial Future Market (`Original`) or plug pool (`Recharged`) and MUST obey the Scandinavian Nuclear ban (Denmark/Norway-only players cannot buy `#10`).
- Ensure plant cards rendered in `PlantMarketPanel`, `OwnedPlantCard`, and `ClientDashboardView` visually reflect the substituted fuel icon, fuel cost, and cities powered from `state.plant_overrides`.
- Follow all Watt Web coding standards (no comments, no single-character variable names, no abbreviations).

## Verification & Tests
- [x] Add Northern Europe unit tests to `testing/suites/expansion_maps_tests.gd` verifying:
  - Starting resources match `[3, 3, 5, 7]` (Coal 18, Oil 18, Garbage 12, Uranium 6).
  - Selecting `Sweden (South)` activates replacement Nuclear Plant `#10` in `state.plant_overrides`, resolves its Nuclear fuel type via state-aware lookup, and enforces the Scandinavian Nuclear ban against Denmark/Norway-only players.
  - Deselecting `Sweden (South)` leaves base Plant `#10` unchanged.
  - Filling every city across active regions with 1 house triggers Step 2 even when `max_cities < step_two_cities`, and logs the Northern Europe full-map Step 2 reason.
  - In a 2-player match, end-game triggers when a player reaches the exact active-region city count (`18..22`) rather than fixed `21`.
- [x] Run `python3 testing/run_tests.py` and confirm all tests pass (exit code 0).
- [x] Run `python3 tools/validate_repo.py` and confirm validation passes (exit code 0).
- [x] Verify `script/singleton/scenes.gd` has `var FIRST_SCENE = MAIN_MENU`.

## Acceptance Criteria
- Northern Europe is selectable and playable in Original and Recharged modes with accurate regional plant substitutions, Nuclear ban, full-map Step 2, dynamic 2P end-game threshold, rules notes, and explanatory action logs.
