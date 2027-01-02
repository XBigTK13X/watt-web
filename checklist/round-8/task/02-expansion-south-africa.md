# Task 02: Expansion Map - South Africa

## Goal
Enable and fully support the **South Africa** expansion map in both `original` and `recharged` rulesets, including Plant `#07` removal, South Africa's starting resource market and Resource Supply Table, the **8 Elektro Coal Storage Space** in both rulesets, 4 zero-cost twin metropolises, and the **6 flat 30 Elektro single-player international flag connections**, plus clean-room map graphics, canonical setup summary, and explanatory action logs.

## Reference Documents
- `airef/physical/map/hunt/south_africa/expansion-12-rules.pdf` (Page 2 South Africa rules)
- `airef/physical/map/hunt/south_africa/PG_Middle_East_South_Africa_Resource_Supply_Table.pdf` (South Africa Resource Supply Table)
- `airef/physical/map/hunt/south_africa/README.md`
- `airef/physical/map/web/south-africa.jpg`

## Relevant Files
- `tools/game_data/maps/south_africa.json` (sync to `data/maps/south_africa.json` via `tools/sync_godot_data.py`)
- `script/instance/rules/recharged_rules.gd`
- `script/instance/rules/purchase_rules.gd`
- `script/instance/rules/bureaucracy_rules.gd`
- `script/instance/rules/game_engine.gd`
- `script/instance/rules/map_rules_summary_builder.gd`
- `script/instance/ui/resource_market_panel.gd`
- `script/instance/ui/client_dashboard_view.gd`
- `script/instance/ui/rules_reference_modal.gd`
- `testing/suites/expansion_maps_tests.gd`

## Implementation Checklist
- [ ] Update `tools/game_data/maps/south_africa.json`:
  - Set `enabled: true`, `editions: ["original", "recharged"]`, and `star_rating: 3`.
  - Add geographic `display_name` values to all 5 regions (`region_1`..`region_5`).
  - Set `start_resources: [1, 4, 5, 12]` (Coal `1..8`, Oil `4..8`, Garbage `5..8`, Uranium `12..16`).
  - Set `player_count_info` `refill` tables to match the South Africa Resource Supply Table:
    - `2` players: `[[4, 1, 1, 1], [7, 2, 3, 1], [5, 1, 3, 2]]`
    - `3` players: `[[4, 1, 1, 1], [7, 2, 3, 1], [5, 1, 3, 2]]`
    - `4` players: `[[5, 2, 2, 2], [8, 3, 4, 2], [6, 2, 4, 3]]`
    - `5` players: `[[6, 2, 3, 2], [9, 4, 4, 3], [7, 3, 5, 3]]`
    - `6` players: `[[7, 4, 3, 2], [10, 5, 6, 3], [8, 4, 6, 4]]`
  - Configure the 6 international flag cities (`zimbabwe`, `mozambique`, `botswana`, `namibia`, `eswatini`, `lesotho`) with single-player flat-cost slots: `slot_costs: [0]`, `slot_min_steps: [1]`, `max_connections: 1` (each has a 30 Elektro connection edge already in `connections`, making the complete cost 30 Elektro with zero extra building cost and strictly 1 player per flag across all Steps).
  - Verify the 4 twin metropolises (`cape town a/b`, `durban a/b`, `johannesburg a/b`, `pretoria a/b`) keep their `0` Elektro internal connections.
  - Configure `rule_overrides`:
    - `remove_plants: [7]`
    - `coal_storage_enabled: true`
    - `international_flag_cities: ["zimbabwe", "mozambique", "botswana", "namibia", "eswatini", "lesotho"]`
  - Set clean `rules_summary` and `rules_notes_by_edition` (without Trust mode notes).
- [ ] Sync map data (`tools/.venv/bin/python tools/sync_godot_data.py`) and render clean-room map graphics (`./regenerate_assets.sh --graphics`) so `map_south_africa_base.jpg`, `map_south_africa_preview.jpg`, `map_south_africa_overlay.png`, and `map_south_africa_region_mask.png` exist and load via `VW.Assets`.
- [ ] Generalize the existing **8 Elektro Coal Storage Space** hook (currently scoped to Recharged USA) so it activates whenever `rule_overrides.coal_storage_enabled == true` (in both `original` and `recharged` rulesets) OR on Recharged USA:
  - Starts empty at setup (`0` tokens, since all 24 Coal start on spaces `1..8`).
  - Burned Coal in Phase 5 moves into the Coal Storage Space; Phase 5 Coal resupply draws from the Coal Storage Space.
  - In Phase 3, whenever Coal spaces `1..8` are depleted (or available in storage per rules), players can buy Coal from storage for `8` Elektro on both Host (`ResourceMarketPanel`) and Client (`ClientDashboardView`), logging `[South Africa] Bought Coal from Coal Storage Space for 8 Elektro`.
- [ ] Verify international flag city building in `GameEngine` and `MapGraph`:
  - Players can connect to an international flag from Step 1 onward for `30` Elektro total (no extra slot cost) if connected from their network, or `30` Elektro if adjacent (`0` slot cost + `30` edge cost = `30` Elektro).
  - Prevent starting a player's very first house on an international flag city (`0` building cost without paying the `30` Elektro border connection) — require international flags to be built by paying the `30` Elektro connection from an existing city in the player's network (or verify first-house restriction explicitly!).
  - Strictly cap each international flag at 1 house total across Steps 1, 2, and 3, and immediately increment the player's connected city count on the scoring track.
  - Log `[South Africa] Built international connection to <Country> (30E flat total)`.
- [ ] Update `MapRulesSummaryBuilder` (`script/instance/rules/map_rules_summary_builder.gd`) and `RulesReferenceModal` (`script/instance/ui/rules_reference_modal.gd`) to display South Africa's `#07` removal, starting market, 8E Coal Storage, 4 twin metropolises, and 6 flat-30E international flags in canonical order (with zero Trust or Original/Recharged cross-talk).
- [ ] Update enabled-map count assertions in `testing/suites/expansion_maps_tests.gd`.

## Constraints & Edge Cases
- A player must NOT be able to place their very first city for `0` Elektro on an international flag; international flags can only be claimed via the `30` Elektro connection.
- A second player cannot build on an already-claimed international flag even in Step 2 or Step 3.
- Do not break Recharged USA's existing Coal Storage behavior when generalizing the hook.
- Follow all Watt Web coding standards (no comments, no single-character variable names, no abbreviations).

## Verification & Tests
- [ ] Add South Africa unit tests in `testing/suites/expansion_maps_tests.gd` verifying:
  - South Africa is selectable in both `original` and `recharged` rulesets with non-null generated textures.
  - Plant `#07` is removed from deck/market at setup; starting resources match `[1, 4, 5, 12]`.
  - Coal Storage Space activates in BOTH `original` and `recharged` on South Africa: burned Coal enters storage, resupply draws from storage, and depleted market allows buying from storage at `8` Elektro.
  - Building an international flag (e.g. `musina -> zimbabwe`) costs exactly `30` Elektro total in Step 1, increments city count by 1, rejects a 2nd player even in Step 3, and rejects placing a player's first house on a flag city.
  - Phase 5 replenishment matches the South Africa Resource Supply Table.
- [ ] Run `python3 testing/run_tests.py` and confirm all tests pass (exit code 0).
- [ ] Run `python3 tools/validate_repo.py` and confirm validation passes (exit code 0).
- [ ] Verify `script/singleton/scenes.gd` has `var FIRST_SCENE = MAIN_MENU`.

## Acceptance Criteria
- South Africa is rendered, selectable, and playable under both Original and Recharged rulesets with Plant `#07` removed, 8E Coal Storage, 4 twin metropolises, 6 single-player 30E international connections, accurate supply table, canonical map summary, and clear action logs.
