# Task 19: Cross-Expansion Rules Notes, Action Log Polish, Network/Save Sync & Full E2E Verification

## Goal
Perform a comprehensive final audit and polish across all 18 playable maps (2 base maps + all 16 expansion maps) in both `original` and `recharged` rulesets to ensure every map is selectable under its valid ruleset(s), displays complete player-facing rules-change notes during setup and in-game Rules Reference, records clear expansion-attributed entries in the Action Log, syncs all new state fields cleanly to remote clients, persists cleanly across save/load round-trips, and passes the complete automated test and validation suites.

## Reference Documents
- `airef/game-rules/md/ruleset-base-game-v1.md`
- `airef/game-rules/md/ruleset-base-game-recharged.md`
- `airef/recharged-differences.md`
- `airef/expansion-order.md`
- `airef/game-rules/md/map-*.md`

## Relevant Files
- `data/maps/*.json` (all 18 enabled maps)
- `script/instance/ui/setup_map_step.gd`
- `script/instance/ui/setup_confirm_step.gd`
- `script/instance/ui/rules_reference_modal.gd`
- `script/instance/ui/action_log_modal.gd`
- `script/singleton/network.gd`
- `script/singleton/game_library.gd`
- `script/instance/rules/undo_manager.gd`
- `testing/suites/expansion_maps_tests.gd`
- `testing/suites/network_tests.gd`
- `testing/suites/logging_tests.gd`

## Implementation Checklist
- [ ] Audit all 18 maps (`germany`, `united_states`, `italy`, `france`, `brazil`, `benelux`, `spain_portugal`, `central_europe`, `northern_europe`, `uk_ireland`, `russia`, `china`, `japan`, `bremen`, `korea`, `india`, `australia`, `manhattan`):
  - Verify every map has `enabled: true`, accurate `editions`, non-empty `rules_summary`, edition-specific `rules_notes_by_edition` wherever Original vs. Recharged differs, and a non-null preview/base texture in `VW.Assets`.
  - Confirm `SetupMapStep` displays 17 maps under `Original` (all except `manhattan`) and all 18 maps under `Recharged`.
- [ ] Audit `RulesReferenceModal` (`script/instance/ui/rules_reference_modal.gd`) to verify it displays:
  - Active ruleset (`Original` or `Recharged`) and core Recharged base notes when in Recharged mode.
  - Full map-specific rule changes for the active map and ruleset.
  - Live expansion status indicators where applicable (e.g. Italy Nuclear Phase-Out active, Spain wind reserve remaining, Northern Europe substituted plants, India grid outage status & Phase 4 build counter, Australia Uranium Export price, Manhattan deck depletion stage).
- [ ] Audit `ActionLogModal` and `GameEngine.record_history()` entries across all 16 expansions to ensure every expansion-driven rule modification logs a clear, human-readable explanation of **why** it occurred (e.g. `[Italy - Recharged]`, `[France]`, `[Brazil]`, `[Benelux]`, `[Spain & Portugal]`, `[Central Europe]`, `[Northern Europe]`, `[UK & Ireland]`, `[Russia]`, `[China]`, `[Japan]`, `[Bremen]`, `[Korea]`, `[India]`, `[Australia]`, `[Manhattan]`).
- [ ] Audit `script/singleton/network.gd` state sync and `script/singleton/game_library.gd` + `UndoManager` persistence to verify all new expansion and Recharged state keys (`ruleset`, `discount_token`, `usa_coal_storage`, `trust`, `uranium_restock_disabled`, `step_two_reserve_plants`, `plant_overrides`, `resource_markets`, `round_resource_market`, `phase_three_passed_seats`, `round_new_cities_built`, `grid_outage_active`, `uranium_export_market`, `uranium_sales_active`, `uranium_mines`, `blocked_cities`, `plant_discard_pile`, `deck_depletion_count`, `all_market_buyable`) round-trip through JSON save/load, undo snapshots, and host-to-client `state_sync` without type corruption or missing fields.
- [ ] Add a cross-map E2E smoke test in `testing/suites/expansion_maps_tests.gd` that creates a match for every enabled map in each of its supported editions, plays at least one valid Phase 2/3/4/5 turn cycle (including Automa seats where supported), verifies save/load JSON round-trip, verifies `RulesReferenceModal` renders non-empty rules notes, and verifies `structured_history` contains non-empty readable entries.

## Constraints & Edge Cases
- Keep the cross-map E2E smoke test fast (well under 30 seconds; remember the 5-minute test runtime limit).
- Do not leave any temporary debug files or stray scene overrides behind.
- Follow all Watt Web coding standards (no comments, no single-character variable names, no abbreviations).

## Verification & Tests
- [ ] Run `python3 testing/run_tests.py` and confirm 100% of test suites pass (exit code 0).
- [ ] Run `python3 tools/validate_repo.py` and confirm clean-room boundaries and GDScript naming rules pass across all files (exit code 0).
- [ ] Verify `script/singleton/scenes.gd` has `var FIRST_SCENE = MAIN_MENU` for human verification.
- [ ] Update `airef/map-progress.md` to check off `[x] Rules` for all completed expansion maps.

## Acceptance Criteria
- Every documented expansion map is selectable under its compatible ruleset(s), playable on Host and Client, shows complete rules-change notes in setup and in-game reference, logs clear expansion reasons in the Action Log, persists cleanly across save/load, and passes all automated tests and repo checks.
