# Task 01: Ruleset Selection (Original vs. Recharged) & Map Filtering

## Goal
Add a **Ruleset** selection step (`Original` vs. `Recharged`) to the New Match Setup wizard immediately after selecting player seats and before picking a map. Filter selectable maps in the Map step by the chosen ruleset, persist the selected ruleset into match state and settings, and surface ruleset + map-specific rules notes in both setup confirmation and the in-game Rules Reference modal.

## Reference Documents
- `airef/game-rules/md/ruleset-base-game-v1.md`
- `airef/game-rules/md/ruleset-base-game-recharged.md`
- `airef/recharged-differences.md`
- `airef/expansion-order.md`

## Relevant Files
- `script/instance/data/map_definition.gd`
- `script/singleton/database.gd`
- `script/scene/game/match_setup.gd`
- `script/instance/ui/setup_ruleset_step.gd` (new)
- `script/instance/ui/setup_map_step.gd`
- `script/instance/ui/setup_confirm_step.gd`
- `script/instance/ui/rules_reference_modal.gd`
- `script/instance/rules/match_setup_rules.gd`
- `data/maps/*.json` (verify `editions` field on base maps `germany.json`, `united_states.json`, and `sample_map.json`)
- `testing/suites/match_setup_tests.gd`

## Implementation Checklist
- [x] Update `script/instance/data/map_definition.gd` to load `editions` (defaulting to `["original", "recharged"]`), optional `rules_notes_by_edition` (Dictionary keyed by `"original"` / `"recharged"`), and add helper `supports_ruleset(ruleset_id)` plus `get_rules_summary_for_ruleset(ruleset_id)`.
- [x] Update `script/singleton/database.gd` so `list_maps(include_dev = false, include_disabled = false, ruleset = "")` optionally filters maps to those where `map_definition.supports_ruleset(ruleset)` is true when `ruleset != ""`.
- [x] Create `script/instance/ui/setup_ruleset_step.gd` presenting two selectable cards (`Original` and `Recharged`) with concise, player-facing summaries of each ruleset's core differences (from `airef/game-rules/md/ruleset-base-game-recharged.md` and `airef/recharged-differences.md`, including plug/socket setup, `"1"` discount token, Germany `#39` Nuclear Phase-Out / USA `8E` coal storage, and 2P "Against the Trust"), keyboard/gamepad focus support (`VW.Chrome.attach_focus_ring`, double-click activation), responsive layout, and `VW.Settings` persistence under `"match_setup" / "ruleset"` (defaulting to `"original"`).
- [x] Update `script/scene/game/match_setup.gd` to insert `STEP_RULESET` immediately after `STEP_SEATS` and before `STEP_MAP` (`1. Seats`, `2. Ruleset`, `3. Map`, `4. Deck`, `5. Regions`, `6. Confirm`). When entering `STEP_MAP`, call `_map_step.configure_for_ruleset(_ruleset_step.get_selected_ruleset())` so only compatible enabled maps are displayed and selectable, preserving selection when valid or falling back cleanly.
- [x] Update `script/instance/ui/setup_map_step.gd` to dynamically rebuild visible map cards for the active `ruleset` (filtering via `VW.Database.list_maps(false, false, ruleset)`), displaying edition-aware rules summary text on each card and clearing/updating `selected_map_id` cleanly when switching rulesets.
- [x] Update `script/instance/ui/setup_confirm_step.gd` and `script/scene/game/match_setup.gd` (`build_pending_match_config`) to include `ruleset` in `match_config` and display the selected Ruleset alongside the map's edition-aware rules notes.
- [x] Update `script/instance/rules/match_setup_rules.gd` (`create_match`) to store `ruleset = str(config.get("ruleset", "original"))` in game state (defaulting to `"original"` for backward compatibility with existing tests and saved matches).
- [x] Update `script/instance/ui/rules_reference_modal.gd` (`_refresh_rules_summary`) to display the match's active `Ruleset` (`Original` or `Recharged`) and the map's rules summary / edition-specific rules notes so players can inspect active map rules at any point in a match.
- [x] Record a match-start system entry in `GameEngine.create_match` (or `MatchSetupRules.create_match`) noting the chosen map and ruleset in the action log if helpful without breaking existing history/undo tests.

## Constraints & Edge Cases
- Follow Watt Web coding rules: no comments in new/edited code, no single-character variable or loop names (use `index` or `ii`), no abbreviated identifiers (use `texture`, `definition`, `summary`), keep files modular under ~400 lines.
- Ensure saved games created before this change (missing `state.ruleset`) safely default to `"original"`.
- Ensure `MatchSetup` gamepad focus, responsive portrait/landscape layout, and `ui_cancel` back navigation work across all 6 steps.
- Ensure `script/singleton/scenes.gd` keeps `var FIRST_SCENE = MAIN_MENU`.

## Verification & Tests
- [x] Update `testing/suites/match_setup_tests.gd` to verify the 6-step setup flow (`Seats -> Ruleset -> Map -> Deck -> Regions -> Confirm`), verify switching between `Original` and `Recharged` filters displayed map cards using `editions`, and verify `build_pending_match_config().ruleset` matches the chosen ruleset.
- [x] Add assertions confirming `RulesReferenceModal` displays the selected ruleset and map rules summary for both `original` and `recharged` matches.
- [x] Run `python3 testing/run_tests.py` and confirm all tests pass (exit code 0).
- [x] Run `python3 tools/validate_repo.py` and confirm validation passes (exit code 0).
- [x] Verify `script/singleton/scenes.gd` has `var FIRST_SCENE = MAIN_MENU`.

## Acceptance Criteria
- New Match Setup prompts for Ruleset (`Original` or `Recharged`) after Seats and before Map.
- Map Step only displays enabled maps compatible with the chosen ruleset and shows edition-appropriate rules notes.
- Match state persists `ruleset`, Confirm Step and Rules Reference display it, and the full automated test suite and repo validator pass cleanly.
