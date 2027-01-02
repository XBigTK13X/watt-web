# Task 07: Round 8 Audit, Rules Summaries, Sync & Full 24-Map E2E Verification

## Goal
Perform a final audit across all **24 enabled maps** (2 base maps + 16 Round 7 expansions + 6 Round 8 expansions: Quebec, South Africa, Baden-Württemberg, North America, Europe, Middle East) to verify map selection layout, star ratings, ruleset-specific canonical summaries, in-game Rules Reference, Action Log attribution, Host/Client network sync, save/load & undo persistence, and full E2E playability.

## Reference Documents
- `checklist/round-8/task/01-expansion-quebec.md` through `06-expansion-middle-east.md`
- `airef/map-progress.md`

## Relevant Files
- `tools/game_data/maps/*.json` & `data/maps/*.json` (all 24 enabled maps)
- `script/instance/rules/map_rules_summary_builder.gd`
- `script/instance/ui/setup_map_step.gd`
- `script/instance/ui/setup_map_detail_panel.gd`
- `script/instance/ui/rules_reference_modal.gd`
- `script/singleton/network.gd`
- `script/singleton/game_library.gd`
- `script/instance/rules/undo_manager.gd`
- `testing/suites/expansion_maps_tests.gd`
- `testing/suites/match_setup_tests.gd`
- `airef/map-progress.md`

## Implementation Checklist
- [ ] Audit all 24 enabled maps (`australia`, `baden_wurttemberg`, `benelux`, `brazil`, `bremen`, `central_europe`, `china`, `europe`, `france`, `germany`, `india`, `italy`, `japan`, `korea`, `manhattan`, `middle_east`, `north_america`, `northern_europe`, `quebec`, `russia`, `south_africa`, `spain_portugal`, `uk_ireland`, `united_states`):
  - Verify `enabled: true`, accurate `editions`, valid `star_rating` (`1..5`), non-null region `display_name` on every region, and non-null base/preview/overlay/region_mask textures in `VW.Assets`.
  - Confirm `SetupMapStep` lists `23` maps under `Original` (all except `manhattan`) and all `24` maps under `Recharged`, sorted alphabetically by `display_name`.
- [ ] Verify Step 3 map picker card layout in `SetupMapStep` fits all 24 maps comfortably on one screen (e.g., 6 columns x 4 rows on desktop viewports) without awkward clipping or crowding.
- [ ] Audit `MapRulesSummaryBuilder` and `SetupMapDetailPanel` across all 24 maps in both `original` and `recharged`:
  - Zero mentions of `"trust"` in any map's setup detail text.
  - Zero mentions of `"original"` or `"recharged"` cross-talk in any map's setup detail text.
  - All sections strictly follow the canonical order (`SETUP & REGIONS`, `POWER PLANTS & AUCTIONS`, `RESOURCES`, `CITY BUILDING`, `BUREAUCRACY & STEPS`).
- [ ] Audit `RulesReferenceModal`, `ActionLogModal`, `Network` `state_sync`, `GameLibrary` save/load, and `UndoManager` snapshots for all new Round 8 state fields (9-space resource track, Middle East `step_three_card_draws` and Space 1 Oil count, South Africa Coal Storage, Baden-Württemberg swapped Phase 1/2 state).
- [ ] Extend the cross-map E2E smoke test in `testing/suites/expansion_maps_tests.gd` so all 24 enabled maps execute a full turn cycle, JSON save/load round-trip, `RulesReferenceModal` check, and `structured_history` audit.
- [ ] Update `airef/map-progress.md` to check off `[x] Rules` for `Baden-Württemberg`, `Europe`, `Middle East`, `North America`, `Quebec`, and `South Africa`.

## Constraints & Edge Cases
- Keep the full automated test suite fast (well under 30 seconds).
- Do not leave stray temporary files or debug overrides behind.
- Follow all Watt Web coding standards (no comments, no single-character variable names, no abbreviations).

## Verification & Tests
- [ ] Run `python3 testing/run_tests.py` and confirm 100% of test suites pass (exit code 0).
- [ ] Run `python3 tools/validate_repo.py` and confirm validation passes across all files (exit code 0).
- [ ] Verify `script/singleton/scenes.gd` has `var FIRST_SCENE = MAIN_MENU`.

## Acceptance Criteria
- All 24 maps (2 base + 22 expansions) are enabled, rendered with clean-room graphics, selectable under their supported rulesets, playable on Host and Client, accurately summarized in canonical order, persisted across save/load/undo, and verified by automated tests.
