# Task 18: Expansion Map 16 - Manhattan

## Goal
Create and enable the **Manhattan** expansion map (`data/maps/manhattan.json` + clean-room generated map graphics) under the **Recharged** ruleset (`editions: ["recharged"]`), implementing **permanent Step 1**, **single-house custom-cost spaces (`10..40 Elektro`)**, **interactive 2-4 player pre-game space blocking** (`14` neutral houses per unchosen color matching the `3/3/2/2/2/2` cost quota), **discounted-plant bonus second buy in Phase 2**, **`5 Elektro`-per-transit Phase 4 pathfinding**, and Manhattan's **3-stage discard-pile deck lifecycle** (replacing `Step 3`), with Host/Client UI, rules notes, and explanatory action logs.

## Reference Documents
- `airef/game-rules/md/map-bremen-manhattan.md` (Map B: Manhattan)
- `airef/game-rules/md/ruleset-base-game-recharged.md`
- `airef/expansion-order.md` (#16 Manhattan)
- `airef/recharged-differences.md`

## Relevant Files
- `data/maps/manhattan.json` (new)
- `tools/build_assets.py` (verify map graphic generator picks up `manhattan.json` cleanly)
- `script/instance/rules/manhattan_rules.gd` (new modular helper)
- `script/instance/rules/match_setup_rules.gd`
- `script/instance/rules/plant_market.gd`
- `script/instance/rules/auction_rules.gd`
- `script/instance/rules/map_graph.gd`
- `script/instance/rules/bureaucracy_rules.gd`
- `script/instance/rules/game_engine.gd`
- `script/instance/rules/robots_expansion.gd`
- `script/instance/network/protocol.gd`
- `script/singleton/network.gd`
- `script/instance/ui/setup_regions_step.gd` (or dedicated pre-block setup integration in `match_setup.gd`)
- `script/instance/ui/map_canvas_view.gd`
- `script/instance/ui/client_map_view.gd`
- `script/instance/ui/rules_reference_modal.gd`
- `testing/suites/expansion_maps_tests.gd` (or `manhattan_tests.gd`)

## Implementation Checklist
- [ ] Author clean-room `data/maps/manhattan.json` matching Manhattan's single huge region, all building spaces with `slot_costs: [<10..40>]` (`slot_min_steps: [1]`, max 1 house per space), direct spatial adjacencies between building spaces, `start_resources: [3, 3, 6, 10]`, custom `end_game_cities` (`18` for 2P, `17` for 3-4P, `15` for 5P, `14` for 6P), Manhattan's constant replenishment table (same rates across all steps), `editions: ["recharged"]` (Recharged-only because Manhattan depends directly on plug/socket partitioning and the discount token), and `enabled: true`.
- [ ] Run `./regenerate_assets.sh --graphics` so clean-room `map_manhattan_base.jpg`, `map_manhattan_preview.jpg`, `map_manhattan_overlay.png`, and `map_manhattan_region_mask.png` are generated and imported in `asset/generated/graphics/map/`.
- [ ] Implement **Manhattan Deck Preparation** (`deck_mode: "manhattan_recharged"`):
  - Remove `Step 3` card (`0`) completely; for 2-3 players also remove `[20, 22, 37]`.
  - Shuffle all socket-back cards (`16..50`, minus `20, 22, 37` for 2-3P) as the base stack.
  - Shuffle the 13 plug-back cards (`03..15`), randomly remove `4` into the box, place remaining `9` atop the stack, and deal top `8` sorted ascending (`4` Actual / `4` Future).
- [ ] Implement **Permanent Step 1 Mode** (`rule_overrides.permanent_step_one: true`):
  - Disable Step 2 and Step 3 transitions permanently (`state.step` stays `1` for the entire game).
- [ ] Implement **Pre-Game Space Blocking (2-4 Players)** (`rule_overrides.manhattan_preblock_spaces: true`):
  - For 5-6 players, all spaces are open (skip blocking).
  - For 2-4 players, block `28` spaces (`2` unchosen colors x `14` houses) for 2-3P and `14` spaces (`1` unchosen color x `14` houses) for 4P, obeying the exact per-color cost quota: `3` at `10E`, `3` at `15E`, `2` at `20E`, `2` at `25E`, `2` at `30E`, `2` at `35E`.
  - Support both interactive selection in `MatchSetup` (with an Auto-Block button for fast setup) AND deterministic/config-passed `blocked_spaces` in `MatchSetupRules.create_match()`, storing neutral blocked occupants (`-1` or dedicated `state.blocked_cities` dictionary rendered on `MapCanvasView` / `ClientMapView` as permanently blocked neutral houses).
- [ ] Implement **Discounted-Plant Bonus Second Buy in Phase 2** (`rule_overrides.discounted_plant_grants_bonus_buy: true`):
  - In `AuctionRules._complete_auction()` and `_handle_replace_plant()`, if the winning player bought the plant holding `state.discount_token`, do **not** add them to `bought_this_round` (track `state.auction.bought_discounted_seat` instead so they may buy **1 additional** non-discounted plant in that same Phase 2, then add them to `bought_this_round` on their second purchase or pass).
  - Log `[Manhattan] Bought discounted Plant #N: seat may purchase 1 additional plant this round`.
- [ ] Implement **Transit-Count Phase 4 Pathfinding** (`rule_overrides.connection_cost_mode: "manhattan_transit"`):
  - First house: any empty unblocked space on the board at printed building cost (`10..40E`).
  - Directly adjacent space: `0` connection cost + printed building cost.
  - Non-adjacent space: `5 Elektro` per intermediate space transited (whether blocked/occupied or empty unbuilt) + destination printed building cost (`10..40E`), computed via unweighted BFS/Dijkstra hop count `(hops - 1) * 5`.
  - Log `[Manhattan] Transit through K space(s) (K*5E) + building cost XE = total YE` in `GameEngine._build_single_city_step()`, and update `calculate_staged_cart()`, `RobotsExpansion`, and map hover path preview.
- [ ] Implement **3-Stage Discard-Pile Deck Lifecycle** (`rule_overrides.deck_lifecycle_mode: "manhattan_three_stage"`):
  - Add `state.plant_discard_pile = []`, `state.deck_depletion_count = 0`, and `state.all_market_buyable_next_round = false` / `state.all_market_buyable = false`.
  - **Stage 1 (`depletion == 0`):** In Phase 5, place the **2 biggest** plants from `futures_market` face-down into `plant_discard_pile` and draw 2 replacements (logging `[Manhattan] Stage 1 cycle: moved 2 largest Future plants to discard pile`).
  - **Stage 2 (`depletion == 1`):** When `draw_pile` empties for the **1st time**, shuffle `plant_discard_pile` into a new `draw_pile`, clear discard pile, finish any pending 2nd draw, increment `deck_depletion_count = 1`, and log `[Manhattan] Deck depleted (1st time): reshuffled discard pile into new stack; Phase 5 now tucks 1 largest plant`. From then on, Phase 5 places the **1 biggest** Future plant below `draw_pile`.
  - **Stage 3 (`depletion == 2`):** When `draw_pile` empties for the **2nd time**, increment `deck_depletion_count = 2`, set `all_market_buyable_next_round = true` (at start of next round's Phase 2, move all market plants into `actual_market` so the entire market is buyable), and log `[Manhattan] Deck depleted (2nd time): all market plants become buyable next round; Phase 5 now removes smallest plant`. Thereafter Phase 5 removes the **smallest** market plant out of play; if the market empties completely, Phase 2 skips cleanly with no purchases possible.
- [ ] Write clear `rules_summary` and `rules_notes_by_edition` in `data/maps/manhattan.json` and update `RulesReferenceModal` to show current Manhattan deck stage (`Stage 1 / 2 / 3`) and discard-pile count.
- [ ] In `script/instance/rules/recharged_trust.gd`, implement Manhattan's 2P Recharged Trust addenda (`map-bremen-manhattan.md`): Trust gets `16` houses (`6` placed after the `28` neutral blocks in alternating order on `10 / 15+20 / 25+30 / 35`, leaving `10` supply); when the starting player buys the discounted plant first, Trust immediately takes its plant and both humans remain eligible to buy 1 more plant; and while Trust has supply houses, each time a human connects a building space, place a Trust house on an empty space with the **same or next higher** building cost.

## Constraints & Edge Cases
- Verify Manhattan only appears in `SetupMapStep` when **Recharged** ruleset is selected (hidden when `Original` is selected, because `editions` is `["recharged"]`).
- Verify the PDF worked example directly in unit tests: transiting through 1 blocked space and 1 empty space to build on a `20E` space costs `2 * 5 + 20 = 30 Elektro`.
- Keep engine files modular by placing Manhattan deck-stage, pre-blocking quota validation, and transit helpers in `script/instance/rules/manhattan_rules.gd`.
- Do not reference any file inside `airef/physical/` from `data/`, `script/`, `scene/`, or `asset/`.
- Follow all Watt Web coding standards (no comments, no single-character variable names, no abbreviations).

## Verification & Tests
- [ ] Add Manhattan unit/E2E tests verifying:
  - Manhattan appears in `Database.list_maps(false, false, "recharged")` and does NOT appear in `Database.list_maps(false, false, "original")`.
  - Setup removes `Step 3`, removes `[20, 22, 37]` for 2-3P, removes 4 of 13 plug cards, deals 8 ascending, and starts resources at `[3, 3, 6, 10]`.
  - Pre-blocking validates and places exact cost quotas (`28` blocked spaces for 2-3P, `14` for 4P, `0` for 5-6P); blocked spaces cannot be built on but CAN be transited for `5E`.
  - Buying the discounted plant allows buying 1 additional plant in the same Phase 2 and logs `[Manhattan]` bonus buy; buying a non-discounted plant allows only 1 purchase.
  - Transit pathfinding charges `0` for direct adjacency and reproduces `2 * 5 + 20 = 30E` for transiting 1 blocked + 1 empty space.
  - 3-stage deck lifecycle transitions cleanly through Stage 1 (2 biggest to discard) -> 1st depletion (reshuffle discard, 1 biggest to bottom) -> 2nd depletion (next round all market buyable, remove smallest, empty market ends Phase 2 cleanly) with `[Manhattan]` action-log entries.
  - Permanent Step 1 never advances to Step 2/3; end-game triggers at `18/17/17/15/14` spaces.
  - Generated preview texture for `manhattan` loads non-null in `VW.Assets.get_map_preview_texture("manhattan")`.
- [ ] Run `python3 testing/run_tests.py` and confirm all tests pass (exit code 0).
- [ ] Run `python3 tools/validate_repo.py` and confirm validation passes (exit code 0).
- [ ] Verify `script/singleton/scenes.gd` has `var FIRST_SCENE = MAIN_MENU`.

## Acceptance Criteria
- Manhattan is extracted with clean-room graphics, selectable under Recharged ruleset only, and playable end-to-end with permanent Step 1, pre-blocked spaces, discounted bonus buy, `5E` transit pathfinding, 3-stage discard-pile deck lifecycle, rules notes, and explanatory action logs.
