# Task 05: Expansion Map 03 - Brazil

## Goal
Enable and fully support the **Brazil** expansion map in both `original` and `recharged` rulesets by extending `PlantMarket.setup_deck_and_market()` with fuel-type removal protection (`protect_fuel_types_from_removal`) and ordered `top_cards` injection, applying Brazil's custom replenishment table, supporting edition-specific starting Biogas resources (`7` Original vs. `6` Recharged), adding the thematic **Biogas** label alias for Garbage in UI and action logs, and documenting the expansion rules in setup and Rules Reference.

## Reference Documents
- `airef/game-rules/md/map-brazil-spain-portugal.md` (Map A: Brazil)
- `airef/game-rules/md/ruleset-base-game-recharged.md`
- `airef/expansion-order.md` (#3 Brazil)
- `airef/recharged-differences.md`

## Relevant Files
- `data/maps/brazil.json`
- `script/instance/data/map_definition.gd`
- `script/instance/rules/match_setup_rules.gd`
- `script/instance/rules/plant_market.gd`
- `script/instance/rules/game_engine.gd`
- `script/instance/rules/bureaucracy_rules.gd`
- `script/instance/ui/resource_market_panel.gd`
- `script/instance/ui/owned_plant_card.gd`
- `script/instance/ui/rules_reference_modal.gd`
- `testing/suites/expansion_maps_tests.gd`

## Implementation Checklist
- [x] Extend `PlantMarket.setup_deck_and_market()` to support:
  - `top_cards` (ordered array of plant numbers placed at the top of `draw_pile` in exact order, e.g. `[13, 14]`, superseding single `top_card_number` while keeping backward compatibility).
  - `protect_fuel_types_from_removal` (e.g. `["garbage"]`): set aside all plants whose `fuel_type` matches any listed type before random face-down removal, then shuffle those set-aside plants back into the draw pool after removals so no Biogas/Garbage plants are ever randomly removed.
- [x] Support edition-specific `start_resources_by_edition` in `MapDefinition` / `MatchSetupRules.create_match()` (falling back to `start_resources`) so Brazil initializes Biogas (Garbage) at `7 Elektro` in `original` and `6 Elektro` in `recharged`.
- [x] Add reusable thematic resource-label aliasing via `rule_overrides.resource_labels` (e.g. `{ "garbage": "Biogas" }`) and display `"Biogas"` in `ResourceMarketPanel`, `OwnedPlantCard`, `RulesReferenceModal`, and resource-buy / refill / burn action-log strings when playing on Brazil (while keeping internal resource ID `"garbage"` intact for engine/storage/network compatibility).
- [x] Update `data/maps/brazil.json`:
  - Set `enabled: true` and `editions: ["original", "recharged"]`.
  - Populate Brazil's exact replenishment table from `airef/game-rules/md/map-brazil-spain-portugal.md` for 2P-6P across Steps 1-3:
    - 2P: `[1,3,2,1]`, `[2,4,3,1]`, `[3,5,4,1]`
    - 3P: `[1,3,2,1]`, `[2,4,4,1]`, `[3,5,2,1]`
    - 4P: `[2,4,3,1]`, `[3,5,4,2]`, `[4,6,5,2]`
    - 5P: `[3,5,4,2]`, `[3,7,5,2]`, `[5,5,6,3]`
    - 6P: `[3,7,5,2]`, `[5,9,6,3]`, `[6,6,7,3]`
  - Configure `rule_overrides`: `protect_fuel_types_from_removal: ["garbage"]`, Original `top_cards: [13, 14]`, Recharged `initial_market_plants: [6, 14]`, `resource_labels: { "garbage": "Biogas" }`.
  - Add clear `rules_summary` and `rules_notes_by_edition`.
- [x] Log a setup system action-log entry on Brazil noting that all Biogas (Garbage) plants were protected from random removal and explaining the initial `#13/#14` (Original) or `#06/#14` (Recharged) setup.

## Constraints & Edge Cases
- Internal engine keys remain `"garbage"` so save/load, network sync, and asset textures work unchanged; only display strings use the `"Biogas"` alias.
- Ensure Brazil's 2P/3P/4P random removal never trims a Garbage/Biogas plant even across multiple randomized runs.
- Follow all Watt Web coding standards (no comments, no single-character variable names, no abbreviations).

## Verification & Tests
- [x] Add Brazil unit tests to `testing/suites/expansion_maps_tests.gd` verifying:
  - Under `original`, `draw_pile[0] == 13`, `draw_pile[1] == 14`, Garbage starts at `7..8` (6 tokens), and zero Garbage plants are removed across 2P, 3P, and 4P matches.
  - Under `recharged`, `#06` and `#14` are in the opening 8-card market, Garbage starts at `6..8` (9 tokens), and zero Garbage plants are removed.
  - Phase 5 refills match Brazil's replenishment table (e.g. 3P Step 3 adds 2 Biogas, 5P Step 2 adds 7 Oil).
  - Action-log text uses `"Biogas"` on Brazil and explains the Brazil Biogas deck setup.
- [x] Run `python3 testing/run_tests.py` and confirm all tests pass (exit code 0).
- [x] Run `python3 tools/validate_repo.py` and confirm validation passes (exit code 0).
- [x] Verify `script/singleton/scenes.gd` has `var FIRST_SCENE = MAIN_MENU`.

## Acceptance Criteria
- Brazil is selectable and playable in Original and Recharged modes with protected Biogas deck setup, accurate replenishment rates, Biogas UI/log labels, rules notes, and passing tests.
