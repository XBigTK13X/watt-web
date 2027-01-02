# Task 08: Expansion Map 06 - Central Europe

## Goal
Enable and fully support the **Central Europe** expansion map in both `original` and `recharged` rulesets by reusing the region-based Nuclear ban (Hungary, Czech Republic, Slovakia allowed; Poland and Austria banned) and adding the reusable **city-based resource discount** (`Wien` grants `-1 Elektro` per Garbage token, minimum `1 Elektro`), along with Central Europe's starting resources, replenishment table, rules notes, and action-log entries.

## Reference Documents
- `airef/game-rules/md/map-benelux-central-europe.md` (Map A: Central Europe)
- `airef/game-rules/md/ruleset-base-game-recharged.md`
- `airef/expansion-order.md` (#6 Central Europe)
- `airef/recharged-differences.md`

## Relevant Files
- `data/maps/central_europe.json`
- `script/instance/rules/resource_market.gd`
- `script/instance/rules/game_engine.gd`
- `script/instance/rules/purchase_rules.gd`
- `script/instance/rules/automa_controller.gd`
- `script/instance/ui/resource_market_panel.gd`
- `script/instance/ui/client_dashboard_view.gd`
- `script/instance/ui/rules_reference_modal.gd`
- `testing/suites/expansion_maps_tests.gd`

## Implementation Checklist
- [x] Inspect `data/maps/central_europe.json` regions and cities to identify the exact `city_id` for **Wien** (Vienna) and verify which `region_id`s belong to **Poland**, **Austria**, **Hungary**, **Czech Republic**, and **Slovakia** (confirming `nuclear_allowed_regions` covers Hungary, Czech Republic, and Slovakia accurately).
- [x] Implement reusable **City Resource Discount** hook via `rule_overrides.city_resource_discounts` (e.g. `{ "wien": { "resource": "garbage", "discount": 1, "min_price": 1, "label": "Wien Garbage discount" } }`):
  - Add helper `ResourceMarket.effective_unit_price(state, player, resource_type, base_price)` applying matching city discounts with `max(min_price, base_price - discount)`.
  - Use `effective_unit_price` in `GameEngine._handle_buy_resource()` (both simulation and commit), `PurchaseRules._unaffordable_minimum()`, Automa/Robots Phase 3 buying, and `ResourceMarketPanel` / `ClientDashboardView` price display/cart totals.
  - When a discount is applied during a purchase, record it clearly in the Phase 3 action-log detail (e.g. `[Central Europe] Wien discount (-1E/garbage, min 1E) saved XE`).
- [x] Update `data/maps/central_europe.json`:
  - Set `enabled: true` and `editions: ["original", "recharged"]`.
  - Set `start_resources: [1, 3, 7, 8]` (Coal `1..8`, Oil `3..8`, Garbage `7..8`, Uranium `8, 10, 12, 14, 16` = 5 tokens).
  - Populate Central Europe's exact replenishment table from `airef/game-rules/md/map-benelux-central-europe.md` for 2P-6P across Steps 1-3:
    - 2P: `[4,1,1,1]`, `[5,2,3,1]`, `[3,3,3,1]`
    - 3P: `[5,2,1,1]`, `[6,2,3,1]`, `[3,3,3,1]`
    - 4P: `[6,2,2,1]`, `[7,3,4,2]`, `[5,4,4,1]`
    - 5P: `[7,3,3,2]`, `[8,4,4,2]`, `[5,5,5,2]`
    - 6P: `[8,4,3,2]`, `[9,5,5,3]`, `[6,5,6,2]`
  - Configure `rule_overrides` (`nuclear_allowed_regions`, `nuclear_ban_reason`, `city_resource_discounts`) and clear `rules_summary` / `rules_notes_by_edition`.
- [x] In `script/instance/rules/recharged_trust.gd`, honor Central Europe's Nuclear ban for the 2P Recharged Trust (if the Trust's targeted 4th Current Market plant is Nuclear and the Trust has no city in Hungary/Czech Republic/Slovakia, the Trust skips taking a plant that round and logs `[Central Europe - Trust] Skipped Nuclear Plant #N (no city in allowed region)`).

## Constraints & Edge Cases
- Wien's Garbage discount must never reduce a token's price below `1 Elektro` (buying from space `1` still costs `1 Elektro`; buying from spaces `2..8` costs `space_price - 1`).
- Buying non-Garbage resources while owning Wien receives no discount.
- Ensure `PurchaseRules._unaffordable_minimum()` does not wrongly auto-pass a player who owns Wien and has `6 Elektro` when the cheapest Garbage bin is at space `7` (effective price `6`).
- Follow all Watt Web coding standards (no comments, no single-character variable names, no abbreviations).

## Verification & Tests
- [x] Add Central Europe unit tests to `testing/suites/expansion_maps_tests.gd` verifying:
  - Starting resources match `[1, 3, 7, 8]` (Coal 24, Oil 18, Garbage 6, Uranium 5).
  - Player with cities only in Poland/Austria (or 0 cities) cannot nominate or bid on Nuclear plants, while a player with a city in Hungary/Czech Republic/Slovakia can.
  - Player owning `wien` pays `space_price - 1` for Garbage on spaces `2..8`, pays `1 Elektro` on space `1` (minimum floor), pays full price for Coal/Oil/Uranium, and gets a `[Central Europe]` Wien discount note in the action log.
  - Player owning `wien` with `6 Elektro` when Garbage is at space `7` is NOT auto-passed in Phase 3.
  - Phase 5 refills match Central Europe's replenishment table.
- [x] Run `python3 testing/run_tests.py` and confirm all tests pass (exit code 0).
- [x] Run `python3 tools/validate_repo.py` and confirm validation passes (exit code 0).
- [x] Verify `script/singleton/scenes.gd` has `var FIRST_SCENE = MAIN_MENU`.

## Acceptance Criteria
- Central Europe is selectable and playable in Original and Recharged modes with regional Nuclear restrictions, Wien Garbage discount in engine/UI/auto-pass/action log, accurate replenishment, and passing tests.
