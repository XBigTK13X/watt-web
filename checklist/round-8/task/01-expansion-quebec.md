# Task 01: Expansion Map - Quebec

## Goal
Enable and fully support the **Quebec** expansion map in both `original` and `recharged` rulesets, including Quebec's starting resource market, ecological plant protection during setup and Phase 5 Bureaucracy, Plants `#13`, `#18`, and `#22` stacked on top of the draw deck, Quebec's Resource Supply Table, region display names, clean-room generated map textures, structured rules summary, and explanatory action-log entries.

## Reference Documents
- `airef/physical/map/hunt/quebec/quebec-rules.pdf` (Page 1 Quebec Resource Supply Table, Page 2 Quebec rules)
- `airef/physical/map/hunt/quebec/README.md`
- `airef/physical/map/web/quebec.jpg`

## Relevant Files
- `tools/game_data/maps/quebec.json` (sync to `data/maps/quebec.json` via `tools/sync_godot_data.py`)
- `script/instance/rules/plant_market.gd`
- `script/instance/rules/bureaucracy_rules.gd`
- `script/instance/rules/map_rules_summary_builder.gd`
- `script/instance/ui/rules_reference_modal.gd`
- `testing/suites/expansion_maps_tests.gd`

## Implementation Checklist
- [ ] Update `tools/game_data/maps/quebec.json`:
  - Set `enabled: true`, `editions: ["original", "recharged"]`, and `star_rating: 2`.
  - Add geographic `display_name` values to all 6 regions (`region_1`..`region_6`) matching the Quebec board.
  - Set `start_resources: [2, 2, 7, 14]` (Coal `2..8`, Oil `2..8`, Garbage `7..8`, Uranium `14..16`).
  - Set `player_count_info` `refill` tables to match the Quebec Resource Supply Table:
    - `2` players: `[[3, 2, 1, 1], [3, 2, 2, 1], [3, 3, 3, 1]]`
    - `3` players: `[[4, 2, 1, 1], [4, 3, 2, 1], [3, 3, 3, 1]]`
    - `4` players: `[[5, 3, 2, 1], [4, 4, 3, 2], [4, 4, 4, 2]]`
    - `5` players: `[[5, 4, 3, 2], [5, 5, 3, 3], [5, 4, 5, 2]]`
    - `6` players: `[[7, 5, 3, 2], [6, 6, 5, 3], [6, 5, 6, 3]]`
  - Configure `rule_overrides`:
    - `protect_fuel_types_from_removal: ["ecological"]` (do not remove ecological plants during random setup removals in 2-4 player games).
    - `top_cards: [13, 18, 22]` (placed on top of draw deck in order: `#13` on top, then `#18`, then `#22`).
    - `skip_ecological_on_highest_tuck: true` (Phase 5 never tucks an ecological plant under the draw deck; tucks the next highest non-ecological plant instead).
  - Set clean `rules_summary` and `rules_notes_by_edition` (without Trust mode notes).
- [ ] Sync map data (`tools/.venv/bin/python tools/sync_godot_data.py`) and render clean-room map graphics (`./regenerate_assets.sh --graphics`) so `map_quebec_base.jpg`, `map_quebec_preview.jpg`, `map_quebec_overlay.png`, and `map_quebec_region_mask.png` exist and load via `VW.Assets`.
- [ ] Verify and extend `PlantMarket.setup_deck_and_market()`:
  - Confirm `protect_fuel_types_from_removal` handles `"ecological"` (checks `plant.is_ecological`) so ecological plants are never randomly removed in 2-4 player games under both `original` and `recharged`.
  - Confirm `top_cards: [13, 18, 22]` sets aside `#13`, `#18`, `#22` after the opening market and stacks them on top of the draw deck in exact order (`#13` drawn first, then `#18`, then `#22`) and logs `[Quebec] Stacked Plants #13, #18, #22 on top of draw deck; ecological plants protected from random removal`.
- [ ] Implement `skip_ecological_on_highest_tuck` in `BureaucracyRules` / `PlantMarket` Phase 5 market cycling (Steps 1-2):
  - When choosing the highest-numbered plant from the market to place beneath the draw deck, skip any ecological plant (`is_ecological == true`) and tuck the highest non-ecological plant instead.
  - If all market plants are ecological (edge case), skip tucking cleanly without crashing.
  - Log `[Quebec] Skipped ecological Plant #N when tucking highest plant; tucked Plant #M under draw deck`.
- [ ] Update `MapRulesSummaryBuilder` (`script/instance/rules/map_rules_summary_builder.gd`) and `RulesReferenceModal` (`script/instance/ui/rules_reference_modal.gd`):
  - Ensure `skip_ecological_on_highest_tuck` renders under `POWER PLANTS & AUCTIONS` (and `protect_fuel_types_from_removal` / `top_cards` render cleanly for both rulesets without Original/Recharged cross-talk).
  - Do not mention Trust mode in the map selection summary.
- [ ] Update any hardcoded enabled-map count checks in `testing/suites/expansion_maps_tests.gd` to reflect Quebec being enabled.

## Constraints & Edge Cases
- Verify Quebec's 0-cost hubs around Montreal and Quebec City remain intact in the synced map graph (`data/maps/quebec.json`).
- Under Recharged ruleset, ensure `#13`, `#18`, `#22` are excluded from the opening 8 plug cards if needed or placed cleanly at the top of the draw deck after the opening market is dealt, without duplicating card IDs.
- Follow all Watt Web coding standards (no comments, no single-character variable names, no abbreviations).

## Verification & Tests
- [ ] Add Quebec unit tests in `testing/suites/expansion_maps_tests.gd` verifying:
  - Quebec is selectable under both `original` and `recharged` rulesets with non-null base/preview/overlay/region_mask textures.
  - Starting resources initialize to Coal `2..8`, Oil `2..8`, Garbage `7..8`, Uranium `14..16`.
  - In 2-4 player games, no ecological plant is randomly removed during setup and `#13`, `#18`, `#22` sit at the top of the draw deck in order.
  - Phase 5 market cycling skips an ecological highest plant (e.g. `#44` or `#50`) and tucks the next highest non-ecological plant beneath the draw deck, logging `[Quebec]` in `structured_history`.
  - Phase 5 resource replenishment matches Quebec's supply table.
- [ ] Run `python3 testing/run_tests.py` and confirm all tests pass (exit code 0).
- [ ] Run `python3 tools/validate_repo.py` and confirm validation passes (exit code 0).
- [ ] Verify `script/singleton/scenes.gd` has `var FIRST_SCENE = MAIN_MENU`.

## Acceptance Criteria
- Quebec is rendered, selectable, and playable under both Original and Recharged rulesets with accurate starting resources, ecological protections, top-card stacking, custom supply table, canonical map summary, and explanatory action logs.
