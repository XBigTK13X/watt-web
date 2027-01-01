# Task 04: Expansion Map 02 - France

## Goal
Enable and fully support the **France** expansion map in both `original` and `recharged` rulesets by introducing reusable `rule_overrides` deck-setup hooks (`remove_plants`, `top_card_number`, and Recharged `initial_market_plants`), configuring France's starting Uranium market (`5..16`), verifying Paris's 3-node zero-cost metropolis, and logging France's deck-setup rules in the match action log and rules notes.

## Reference Documents
- `airef/game-rules/md/map-france-italy.md` (Map A: France)
- `airef/game-rules/md/ruleset-base-game-recharged.md`
- `airef/expansion-order.md` (#2 France)
- `airef/recharged-differences.md`

## Relevant Files
- `data/maps/france.json`
- `script/instance/rules/match_setup_rules.gd`
- `script/instance/rules/plant_market.gd`
- `script/instance/ui/rules_reference_modal.gd`
- `testing/suites/expansion_maps_tests.gd`

## Implementation Checklist
- [ ] Update `MatchSetupRules.create_match()` to pass `map_definition.rule_overrides` and `ruleset` into `PlantMarket.setup_deck_and_market()`.
- [ ] Extend `PlantMarket.setup_deck_and_market()` to support reusable deck setup overrides:
  - `remove_plants` (array of plant numbers removed completely before market/deck construction; also support edition-specific `remove_plants_by_edition` if needed).
  - `top_card_number` (in Original mode, hold out the specified plant number instead of `#13` from random removal and place it at index `0` of `draw_pile`).
  - `initial_market_plants` (in Recharged mode, guarantee specified plant numbers such as `[11]` are placed directly into the opening 8-card market alongside shuffled remaining plug-back cards, sorted ascending).
- [ ] Update `data/maps/france.json`:
  - Set `enabled: true` and `editions: ["original", "recharged"]`.
  - Set `start_resources: [1, 3, 7, 5]` (Uranium starts at `5 Elektro`: spaces `5, 6, 7, 8, 10, 12, 14, 16`, 8 tokens total).
  - Keep standard base-game replenishment table.
  - Add `rule_overrides`: remove `#13`, set Original `top_card_number: 11`, set Recharged `initial_market_plants: [11]`.
  - Write clear `rules_summary` and `rules_notes_by_edition` describing Paris's 3-node zero-cost metropolis, Uranium starting at `5E`, Plant `#13` removed, and Plant `#11` placement difference between Original (top of draw pile) and Recharged (opening market).
- [ ] Record a setup system action-log entry on France explaining why Plant `#13` was removed and why Plant `#11` was placed on top of the draw pile (Original) or in the opening market (Recharged).
- [ ] Verify Paris's three nodes (`paris a`, `paris b`, `paris c`) in `data/maps/france.json` allow a player to build up to 1 house in each node with `0 Elektro` connection cost between them and standard Step occupancy limits.

## Constraints & Edge Cases
- Ensure `#11` is NEVER randomly removed for 2, 3, or 4 player France matches.
- Handle non-base decks (`new_plants_1`, `new_plants_2`) gracefully if a specified plant number is absent from a deck (skip cleanly without crashing).
- Follow all Watt Web coding standards (no comments, no single-character variable names, no abbreviations).

## Verification & Tests
- [ ] Add France unit tests to `testing/suites/expansion_maps_tests.gd` verifying:
  - Starting Uranium stock is 8 tokens (`5, 6, 7, 8, 10, 12, 14, 16`).
  - Under `original`, Plant `#13` is absent from market and deck, and `draw_pile[0] == 11` across 2P, 3P, 4P, and 5P matches.
  - Under `recharged`, Plant `#13` is absent and Plant `#11` appears in the initial 8-card market (`actual_market + futures_market`).
  - Building across `paris a` -> `paris b` -> `paris c` charges `0` connection cost plus normal slot cost.
  - Setup action log explains the France expansion deck modification.
- [ ] Run `python3 testing/run_tests.py` and confirm all tests pass (exit code 0).
- [ ] Run `python3 tools/validate_repo.py` and confirm validation passes (exit code 0).
- [ ] Verify `script/singleton/scenes.gd` has `var FIRST_SCENE = MAIN_MENU`.

## Acceptance Criteria
- France is selectable and playable under both Original and Recharged rulesets with accurate deck setup, Uranium market, Paris 3-node connections, rules notes, and action-log messages.
