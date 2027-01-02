# Task 12: Expansion Map 10 - China

## Goal
Enable and fully support the **China** expansion map in both `original` and `recharged` rulesets by implementing China's planned-economy deterministic ascending deck (`5..30` ordered, `31..35 + Step 3` shuffled, `36..50` shuffled), fixed player-count plant removals, no Future Market, deferred Phase 5 market refilling with minimum draws and lowest-plant pruning, Phase-5-only Step 3 activation (4 plants in Step 3), disabled discount token / no-buy removal, empty starting Uranium (`0`), rules notes, and action-log explanations.

## Reference Documents
- `airef/game-rules/md/map-china-korea.md` (Map B: China)
- `airef/game-rules/md/ruleset-base-game-recharged.md`
- `airef/expansion-order.md` (#10 China)
- `airef/recharged-differences.md`

## Relevant Files
- `data/maps/china.json`
- `script/instance/rules/plant_market.gd`
- `script/instance/rules/auction_rules.gd`
- `script/instance/rules/bureaucracy_rules.gd`
- `script/instance/rules/match_setup_rules.gd`
- `script/instance/rules/game_engine.gd`
- `script/instance/ui/plant_market_panel.gd`
- `script/instance/ui/client_dashboard_view.gd`
- `script/instance/ui/rules_reference_modal.gd`
- `testing/suites/expansion_maps_tests.gd`

## Implementation Checklist
- [x] Implement `deck_mode: "china_planned"` in `PlantMarket.setup_deck_and_market()`:
  - Remove fixed plants by player count:
    - `2-3 players`: `[3, 4, 9, 11, 16, 18, 20, 24, 30, 33, 46]`
    - `4 players`: `[3, 4, 11, 18, 24, 33, 46]`
    - `5-6 players`: `[3, 4, 33]`
  - Build `draw_pile` top-to-bottom: remaining `5..30` strictly ascending (`5` at index 0), then shuffled remaining `31..35` + `Step 3` (`0`), then shuffled remaining `36..50`.
  - Deal Round 1 market into `actual_market` with empty `futures_market`: `1` plant per participant (`5, 6` for Original 2P; `5, 6, 7` for 3P or Recharged 2P; `5, 6, 7, 8` for 4P; etc.).
- [x] Implement China Phase 2 rules (`no_future_market: true`, `no_mid_phase_two_refill_before_step_three: true`, `disable_discount_token: true`, `disable_no_buy_removal: true`):
  - `PlantMarket.sort_market()` places all market cards into `actual_market` (`futures_market` stays empty; hide Future Market row cleanly in `PlantMarketPanel` and `ClientDashboardView` when `no_future_market` is true).
  - In Steps 1 and 2, do **not** call `draw_replacement()` when a plant is bought in `AuctionRules._complete_auction()` / `_handle_replace_plant()`. Resume immediate mid-Phase-2 replacement draws in Step 3.
  - At end of Phase 2, if `actual_market` becomes empty before all seats act, advance remaining seats to Phase 3 cleanly with an action-log note (`[China] Market depleted for this round; remaining seats advance to Phase 3`).
- [x] Implement China Step 2 and Phase 5 market refill rules:
  - At Step 2 trigger (`BureaucracyRules._finalize_phase_four()`), remove the smallest plant from `actual_market` once and draw 1 replacement from top of `draw_pile` (logging `[China] Step 2 replaced lowest Plant #X with next planned Plant #Y`).
  - At the **start of Phase 5** (or during `_restock_resources_and_cycle_market` before next Round's Phase 2) in Steps 1 and 2:
    - Target size = `2` for 2P, `player_count - 1` for 3-6P (`2 / 3 / 4 / 5`).
    - Draw at least `min_draw` (`1` for 2-3P, `2` for 4-5P, `3` for 6P) from `draw_pile`, continuing to draw until reaching target size.
    - If market size exceeds target size after mandatory draws, prune the lowest-numbered plants out of play down to target size. Never remove the largest plant in Steps 1-2.
    - Log `[China] Phase 5 planned-economy refill drew X plant(s) and pruned [...] to target market size Y`.
  - **Phase-5-Only Step 3:** When `Step 3` card (`0`) is drawn, remove `Step 3` and the smallest plant from the market, then draw cards until `actual_market.size() == 4` (if already `>= 4`, draw none). Log `[China] Step 3 activated in Phase 5 (4-plant market active; mid-auction refill enabled)`.
  - In Step 3 Phase 5, remove the smallest plant and replace with 1 new plant from `draw_pile` so 4 plants remain.
- [x] Update `data/maps/china.json`:
  - Set `enabled: true` and `editions: ["original", "recharged"]`.
  - Set `start_resources: [5, 5, 7, 0]` (Coal `5..8`, Oil `5..8`, Garbage `7..8`, Uranium empty `0`).
  - Source and populate China's official replenishment table into `player_count_info.refill` (updating `airef/game-rules/md/map-china-korea.md` if verified from official print).
  - Configure `rule_overrides`, `rules_summary`, and `rules_notes_by_edition`.
- [x] In `script/instance/rules/recharged_trust.gd`, implement China's 2P Recharged Trust addendum (`map-china-korea.md`): during Steps 1 and 2, after one of the two human players buys the first offered plant (or after the first player passes), the Trust claims the second (higher-numbered) plant in the 2-plant market without drawing a replacement and logs `[China - Trust] Claimed second planned plant #N`.

## Constraints & Edge Cases
- Verify `AuctionRules` handles `actual_market.is_empty()` cleanly during Steps 1-2 (in Rounds 2+, only `N - 1` plants are available so at least 1 player cannot buy a plant each round; `PurchaseRules.resolve_auto_passes` or `_advance_phase_two_turn` must advance Phase 2 without stalling).
- If `Step 3` card happens to be drawn during the Step 2 replacement draw, defer Step 3 activation until Phase 5 per China's rule ("Step 3 only begins in Phase 5").
- Keep `plant_market.gd` modular (extract China planned-economy helpers into a dedicated helper module if `plant_market.gd` approaches ~400 lines).
- Follow all Watt Web coding standards (no comments, no single-character variable names, no abbreviations).

## Verification & Tests
- [x] Add China unit tests to `testing/suites/expansion_maps_tests.gd` verifying:
  - Fixed plant removals for 2P/3P, 4P, and 5P/6P match the rulebook lists exactly.
  - Plants `5..30` appear in strict ascending order at the top of `draw_pile`, followed by `31..35 + Step 3`, followed by `36..50`.
  - Starting resources match `[5, 5, 7, 0]` (Coal 12, Oil 12, Garbage 6, Uranium 0).
  - Round 1 has no Future Market, does NOT refill on purchase during Phase 2, and advances cleanly once all Round 1 plants are bought.
  - Phase 5 Step 1-2 refill respects `min_draw` (`1/2/3`), prunes lowest plants down to target size (`2 / N-1`), does NOT remove the highest plant, and logs `[China]` explanations.
  - Drawing `Step 3` activates a 4-plant market and re-enables mid-Phase-2 replacement draws.
- [x] Run `python3 testing/run_tests.py` and confirm all tests pass (exit code 0).
- [x] Run `python3 tools/validate_repo.py` and confirm validation passes (exit code 0).
- [x] Verify `script/singleton/scenes.gd` has `var FIRST_SCENE = MAIN_MENU`.

## Acceptance Criteria
- China is selectable and playable in Original and Recharged modes with deterministic planned-economy deck, no Future Market, Phase 5 refill/pruning, Step 3 4-plant transition, rules notes, and explanatory action logs.
