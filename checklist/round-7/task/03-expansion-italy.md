# Task 03: Expansion Map 01 - Italy

## Goal
Enable and fully support the **Italy** expansion map in both `original` and `recharged` rulesets, including Italy's starting resource market, Recharged's **Italian Nuclear Power Phase-Out** rule, edition-aware setup/in-game rules notes, and explanatory action-log entries.

## Reference Documents
- `airef/game-rules/md/map-france-italy.md` (Map B: Italy)
- `airef/game-rules/md/ruleset-base-game-recharged.md`
- `airef/expansion-order.md` (#1 Italy)
- `airef/recharged-differences.md`

## Relevant Files
- `data/maps/italy.json`
- `script/instance/rules/auction_rules.gd`
- `script/instance/rules/bureaucracy_rules.gd`
- `script/instance/rules/game_engine.gd`
- `script/instance/ui/rules_reference_modal.gd`
- `testing/suites/expansion_maps_tests.gd` (new; register in `testing/run_tests.gd`)

## Implementation Checklist
- [x] Update `data/maps/italy.json`:
  - Set `enabled: true` and `editions: ["original", "recharged"]`.
  - Set `start_resources: [3, 4, 5, 14]` (Coal `3..8`, Oil `4..8`, Garbage `5..8`, Uranium `14, 16`).
  - Keep standard base-game `player_count_info` replenishment tables.
  - Set clear `rules_summary` and `rules_notes_by_edition` explaining Italy's tighter starting resources (`original`) and the Recharged Nuclear Power Phase-Out (`recharged`).
  - Add `rule_overrides` entry for Recharged Nuclear Phase-Out (e.g. `recharged_uranium_phase_out_plants: { "base_game": 37, "new_plants_2": 37, "new_plants_1": 38 }`).
- [x] Reuse the `recharged_uranium_phase_out_plants` hook introduced for Germany `#39` in Task 02 for Italy's Recharged **Italian Nuclear Power Phase-Out**:
  - Confirm `AuctionRules._complete_auction()` and `_handle_replace_plant()` match `recharged_uranium_phase_out_plants` for `state.deck_id` (`#37` on `base_game` / `new_plants_2`, `#38` on `new_plants_1`), set `state["uranium_restock_disabled"] = true`, and log `[Italy - Recharged] Nuclear Power Phase-Out triggered by Plant #N: Uranium will no longer be restocked`.
  - Confirm `BureaucracyRules._restock_resources_and_cycle_market()` skips Uranium restocking when `state.uranium_restock_disabled` is true and includes `(Italy Nuclear Phase-Out: uranium halted)` in the Phase 5 action-log detail.
- [x] Display the active Nuclear Phase-Out status in `RulesReferenceModal` when triggered during a Recharged Italy match.
- [x] Verify Italy's map graph (`data/maps/italy.json`) and generated map preview/base textures load cleanly in `SetupMapStep`, `SetupRegionsStep`, and `HostBoard`.

## Constraints & Edge Cases
- Under `original` ruleset, buying Plant `#37` or `#38` on Italy must NOT disable Uranium restocking.
- Under `recharged` ruleset, if the trigger plant is removed during setup or never purchased, Uranium restocking continues normally.
- Follow all Watt Web coding standards (no comments, no single-character variable names, no abbreviations).

## Verification & Tests
- [x] Create `testing/suites/expansion_maps_tests.gd` (registered in `testing/run_tests.gd`) with Italy tests verifying:
  - Italy is selectable under both `original` and `recharged` rulesets.
  - Starting resource market initializes to Coal `3..8` (18), Oil `4..8` (15), Garbage `5..8` (12), Uranium `14..16` (2).
  - Under `original`, buying Plant `#37` does NOT stop Uranium restock.
  - Under `recharged`, buying Plant `#37` (base deck) or `#38` (`new_plants_1`) sets `uranium_restock_disabled`, halts Phase 5 Uranium restocking, and logs the Italy Nuclear Phase-Out reason in `structured_history`.
- [x] Run `python3 testing/run_tests.py` and confirm all tests pass (exit code 0).
- [x] Run `python3 tools/validate_repo.py` and confirm validation passes (exit code 0).
- [x] Verify `script/singleton/scenes.gd` has `var FIRST_SCENE = MAIN_MENU`.

## Acceptance Criteria
- Italy is selectable and playable under both Original and Recharged rulesets with accurate starting resources, Recharged Nuclear Phase-Out behavior, setup/reference notes, and clear action-log explanations.
