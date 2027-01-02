# Task 06: Expansion Map - Middle East

## Goal
Enable and fully support the **Middle East** expansion map in both `original` and `recharged` rulesets, implementing its peak-oil economy: **Natural Gas** (Coal) alias, `21` Garbage / `11` Uranium pool caps with `2` Elektro minimum price, **unlimited Space 1 Oil** with Phase 5 **Oil relocation from most expensive spaces to 1 Elektro**, **Step 1 Garbage & Nuclear Current Market removal** (plug cards out of game, larger cards under stack), **Step 2 triggered by the 1st Step 3 card draw** (reshuffling Step 3 back under the deck and removing the 2 lowest Current Market plants one by one), **Step 2 two-largest Future Market tucking**, and **Step 3 triggered by the 2nd Step 3 card draw**, plus clean-room generated textures, canonical setup summary, and explanatory action logs.

## Reference Documents
- `airef/physical/map/hunt/middle_east/expansion-12-rules.pdf` (Page 2 Middle East rules)
- `airef/physical/map/hunt/middle_east/PG_Middle_East_South_Africa_Resource_Supply_Table.pdf` (Middle East Resource Supply Table)
- `airef/physical/map/hunt/middle_east/README.md`
- `airef/physical/map/web/middle-east.jpg` (confirms Space 1 unlimited Oil barrel, no Space 1 Garbage/Uranium, and starting stars)

## Relevant Files
- `tools/game_data/maps/middle_east.json` (sync to `data/maps/middle_east.json` via `tools/sync_godot_data.py`)
- `script/instance/rules/middle_east_rules.gd` (new modular helper for Middle East overrides)
- `script/instance/rules/plant_market.gd`
- `script/instance/rules/resource_market.gd`
- `script/instance/rules/bureaucracy_rules.gd`
- `script/instance/rules/game_engine.gd`
- `script/instance/rules/map_rules_summary_builder.gd`
- `script/instance/ui/resource_track_grid.gd`
- `script/instance/ui/resource_market_panel.gd`
- `script/instance/ui/rules_reference_modal.gd`
- `testing/suites/expansion_maps_tests.gd`

## Implementation Checklist
- [ ] Update `tools/game_data/maps/middle_east.json`:
  - Set `enabled: true`, `editions: ["original", "recharged"]`, and `star_rating: 5`.
  - Add geographic `display_name` values to all 6 regions (`region_1`..`region_6`).
  - Set `start_resources: [2, 2, 8, 12]` (Coal/Natural Gas `2..8`, Oil `2..8`, Garbage `8`, Uranium `12..16`).
  - Set `player_count_info` `refill` tables to match the Middle East Resource Supply Table:
    - `2` players: `[[2, 5, 1, 0], [1, 3, 3, 2], [1, 2, 4, 2]]`
    - `3` players: `[[2, 5, 1, 0], [1, 3, 3, 2], [1, 2, 4, 2]]`
    - `4` players: `[[3, 6, 1, 0], [2, 3, 4, 3], [2, 2, 6, 3]]`
    - `5` players: `[[4, 8, 1, 0], [3, 4, 4, 3], [2, 3, 8, 4]]`
    - `6` players: `[[5, 9, 1, 0], [4, 5, 6, 4], [3, 4, 9, 5]]`
  - Configure `rule_overrides`:
    - `resource_labels: { "coal": "Natural Gas" }`
    - `resource_pool_limits: { "coal": 24, "oil": 24, "garbage": 21, "uranium": 11 }`
    - `resource_min_price: { "garbage": 2, "uranium": 2 }`
    - `unlimited_space_one_resources: ["oil"]`
    - `oil_relocate_to_space_one_on_shortage: true`
    - `step_one_ban_current_market_fuels: ["garbage", "uranium"]`
    - `step_two_on_first_step_three_draw: true`
    - `step_two_tuck_two_largest: true`
  - Set clean `rules_summary` and `rules_notes_by_edition` (without Trust mode notes).
- [ ] Sync map data (`tools/.venv/bin/python tools/sync_godot_data.py`) and render clean-room map graphics (`./regenerate_assets.sh --graphics`) so `map_middle_east_base.jpg`, `map_middle_east_preview.jpg`, `map_middle_east_overlay.png`, and `map_middle_east_region_mask.png` exist and load via `VW.Assets`.
- [ ] Create `script/instance/rules/middle_east_rules.gd` to keep Middle East mechanics clean and modular:
  - **Step 1 Garbage & Nuclear Current Market Filter:**
    - During setup and throughout Step 1, Garbage and Nuclear plants stay untouched in the Future Market.
    - Whenever any Garbage or Nuclear plant (pure Garbage, Hybrid Oil/Garbage, or Uranium/Nuclear) enters the Current Market (at setup or during Step 1 market refills), immediately remove it and draw a replacement (repeating until Current Market holds no Garbage/Nuclear plants or draw stack empties).
    - Plug-back plants (`number <= 15`, i.e., `#06`, `#11`, `#14`) are removed from the game; larger plants (`number >= 16`) are placed face down beneath the draw stack.
    - Log `[Middle East] Step 1 filter removed <fuel> Plant #N (<out of game / under draw stack>)`.
  - **Resource Track Overrides (`resource_min_price` & Unlimited Space 1 Oil):**
    - Garbage and Uranium spaces start at price `2` (`capacity 0` on Space 1; max 21 Garbage across spaces `2..8` and max 11 Uranium across `2..8, 10, 12, 14, 16`).
    - Oil Space 1 has unlimited token capacity (`ResourceMarket` and `ResourceTrackGrid` display the count cleanly, e.g. showing all tokens or a badge when > 3).
    - During Phase 5 Oil resupply, place available supply Oil tokens from highest empty space downward as usual; if supply runs out before placing the full refill count, relocate remaining needed Oil tokens one by one from the **most expensive occupied Oil space (`8..2`)** directly onto **Space 1 (`1` Elektro)** and log `[Middle East] Relocated N Oil token(s) to 1E space`.
  - **Step 2 on 1st Step 3 Card Draw / Step 3 on 2nd Draw:**
    - Disable city-count Step 2 trigger (`step_two_cities` does NOT trigger Step 2 on Middle East).
    - Track `state["step_three_card_draws"]` (persisted in save/load and undo).
    - On the **1st** draw of the Step 3 card: queue Step 2 to begin at the start of the next phase, reshuffle the remaining draw stack and place the Step 3 card face down beneath the stack again, and draw a replacement if needed to finish the current phase.
    - When Step 2 starts (once only): remove the **2 lowest-numbered** plants from the Current Market one after the other (remove 1st -> draw replacement -> remove 2nd -> draw replacement), and log `[Middle East] 1st Step 3 draw triggered Step 2: reshuffled Step 3 under deck and removed 2 lowest plants (#N, #M)`.
    - On the **2nd** draw of the Step 3 card: trigger Step 3 normally at the start of the next phase and log `[Middle East] 2nd Step 3 draw triggered Step 3`.
  - **Step 2 Phase 5 Market Cycling (`step_two_tuck_two_largest: true`):**
    - During Step 2 Phase 5, tuck the **2 largest** Future Market plants beneath the draw stack **one after the other** (tuck 1st largest -> draw replacement -> tuck 2nd largest -> draw replacement), logging `[Middle East] Step 2 Phase 5 tucked 2 largest plants (#N, #M) under draw stack`.
- [ ] Update `MapRulesSummaryBuilder` (`script/instance/rules/map_rules_summary_builder.gd`) and `RulesReferenceModal` (`script/instance/ui/rules_reference_modal.gd`) to display Middle East's rules in canonical order (and live Step 3 card draw counter in `RulesReferenceModal`).
- [ ] Update enabled-map count assertions in `testing/suites/expansion_maps_tests.gd`.

## Constraints & Edge Cases
- When relocating Oil from spaces `8..2` to Space `1`, stop if all Oil tokens on the board are already on Space `1` (do not create Oil tokens out of thin air!).
- If the 1st Step 3 card is drawn while replacing a filtered Step 1 Garbage/Nuclear plant, handle the transition cleanly without infinite recursion.
- Ensure `step_three_card_draws` and unlimited Space 1 Oil count round-trip cleanly through save/load, `UndoManager`, and Host-to-Client `state_sync`.
- Follow all Watt Web coding standards (no comments, no single-character variable names, no abbreviations).

## Verification & Tests
- [ ] Add Middle East unit tests in `testing/suites/expansion_maps_tests.gd` verifying:
  - Middle East is selectable in both `original` and `recharged` rulesets with non-null generated textures and `Natural Gas` label for Coal.
  - Pool limits cap Garbage at `21` and Uranium at `11`; Space 1 accepts `0` Garbage and `0` Uranium; starting resources initialize to `[2, 2, 8, 12]`.
  - Step 1 filter keeps Garbage/Nuclear plants in Future Market, removes plug-back plants (`#06`, `#11`, `#14`) from the game when reaching Current Market, and tucks larger Garbage/Nuclear plants under the draw stack.
  - Phase 5 Oil refill relocates Oil from expensive spaces (`8..2`) onto Space `1` when supply runs short, allowing > 3 Oil tokens on Space `1`.
  - Connecting 7+ cities does NOT trigger Step 2; 1st Step 3 draw triggers Step 2 at start of next phase, puts Step 3 back under the shuffled draw stack, and removes the 2 lowest plants one by one with replacements.
  - Step 2 Phase 5 tucks 2 largest plants sequentially with a draw between them; 2nd Step 3 draw triggers Step 3.
  - Phase 5 replenishment matches the Middle East Resource Supply Table.
- [ ] Run `python3 testing/run_tests.py` and confirm all tests pass (exit code 0).
- [ ] Run `python3 tools/validate_repo.py` and confirm validation passes (exit code 0).
- [ ] Verify `script/singleton/scenes.gd` has `var FIRST_SCENE = MAIN_MENU`.

## Acceptance Criteria
- Middle East is rendered, selectable, and playable under both Original and Recharged rulesets with Natural Gas labels, capped pools, Space 1 unlimited Oil + relocation, Step 1 Garbage/Nuclear Current Market filter, Step 3-card-driven Step 2/Step 3 transitions, Step 2 dual-tuck cycling, canonical map summary, and clear action logs.
