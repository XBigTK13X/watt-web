# Task 02: Recharged Base Engine Rules (Plug/Socket Deck, Discount Token, Germany/USA Rules & Against the Trust)

## Goal
Implement the complete **Recharged Edition** base-game rules documented in `airef/game-rules/md/ruleset-base-game-recharged.md` and `airef/recharged-differences.md` whenever `state.ruleset == "recharged"`, while keeping `state.ruleset == "original"` behavior 100% unchanged. Include clear action-log messages explaining every Recharged-driven event and UI indicators for the Discount Token, USA Coal Storage Space, and 2-player Trust competitor on Host and Client screens.

## Reference Documents
- `airef/game-rules/md/ruleset-base-game-recharged.md`
- `airef/game-rules/md/ruleset-base-game-v1.md`
- `airef/recharged-differences.md`

## Relevant Files
- `data/maps/germany.json`
- `data/maps/united_states.json`
- `script/instance/rules/recharged_trust.gd` (new modular helper for 2P "Against the Trust")
- `script/instance/rules/match_setup_rules.gd`
- `script/instance/rules/plant_market.gd`
- `script/instance/rules/resource_market.gd`
- `script/instance/rules/auction_rules.gd`
- `script/instance/rules/purchase_rules.gd`
- `script/instance/rules/bureaucracy_rules.gd`
- `script/instance/rules/game_engine.gd`
- `script/instance/rules/undo_manager.gd`
- `script/instance/ui/plant_market_panel.gd`
- `script/instance/ui/resource_market_panel.gd`
- `script/instance/ui/client_dashboard_view.gd`
- `script/instance/ui/rules_reference_modal.gd`
- `script/singleton/network.gd`
- `testing/run_tests.gd`
- `testing/suites/recharged_tests.gd` (new)

## Implementation Checklist
- [x] Add helper `is_recharged(state)` checking `str(state.get("ruleset", "original")) == "recharged"`.
- [x] Implement exact Recharged **Plug/Socket Deck Setup** in `PlantMarket.setup_deck_and_market()` (per `ruleset-base-game-recharged.md` Section 2):
  - Partition the deck into the 13 plug-back cards (`03..15`) and 29 socket-back cards (`16..50`).
  - Shuffle plug cards, deal top **8** sorted ascending into `actual` (4) and `futures` (4), and set **1** more plug card aside face-down (leaving 4 plug cards).
  - Shuffle socket cards, then randomly remove face-down **both plug and socket cards** by player count:
    - `2P`: `1` plug + `5` socket (`6` total)
    - `3P`: `2` plug + `6` socket (`8` total)
    - `4P`: `1` plug + `3` socket (`4` total)
    - `5-6P`: `0` plug + `0` socket (`0` total)
  - **Shuffle all remaining plug and socket cards together** as the supply stack, place `Step 3` (`0`) at the bottom, and place the **1 set-aside plug card** on top of `draw_pile`.
- [x] Update base map Recharged starting resources and special rules (`data/maps/germany.json`, `data/maps/united_states.json`):
  - Add `start_resources_by_edition` support in `MapDefinition` / `MatchSetupRules.create_match()` so Germany and USA start Garbage at **`6..8`** (9 tokens) in `recharged` while keeping **`7..8`** (6 tokens) in `original`.
  - **Germany (`recharged`):** Implement reusable `recharged_uranium_phase_out_plants` (`{ "base_game": 39, "new_plants_2": 39, "new_plants_1": 39 }`) so buying Plant `#39` in Phase 2 sets `state.uranium_restock_disabled = true`, permanently halts Uranium resupply in Phase 5, and logs `[Germany - Recharged] Nuclear Power Phase-Out triggered by Plant #39: Uranium resupply halted`.
  - **USA (`recharged`):** Implement the **Coal Storage Space** (`state.usa_coal_storage = 0` at start): Coal burned in Phase 5 moves to `usa_coal_storage`, Phase 5 Coal resupply draws from `usa_coal_storage`, and in Phase 3 whenever Coal on spaces `1..8` is depleted, players can buy Coal from `usa_coal_storage` for **`8 Elektro`** each (with UI indicator in `ResourceMarketPanel` / `ClientDashboardView` and `[USA - Recharged] Bought Coal from Coal Storage Space for 8E` action log).
- [x] Implement Recharged **Discount Token (`"1"` marker)** state and lifecycle (per `ruleset-base-game-recharged.md` Section 4 Phase 2):
  - Add `state.discount_token = { active = false, plant_number = 0 }` (synced in public state for remote clients).
  - At the start of Phase 2 each round (including Round 1) when `ruleset == "recharged"` and not disabled by map `rule_overrides.disable_discount_token`, place the discount token on the lowest-numbered plant in `actual_market` (`min bid = 1 Elektro`) and log `[Recharged] Discount token placed on Plant #N (min bid 1E)`.
  - Update `PlantMarket.minimum_plant_cost()`, `AuctionRules._handle_select_plant()`, and `PurchaseRules._unaffordable_minimum()` so the discounted plant opens at `1 Elektro` (+ any Frida surcharge).
  - If bought, clear `state.discount_token` for the rest of Phase 2 and note `(discounted min bid 1E)` in the auction log.
  - While `state.discount_token.active` is true, the **first time** `PlantMarket.draw_replacement()` draws a plant with `next_card > 0` and `next_card < state.discount_token.plant_number`, immediately remove that drawn card from the game, clear `state.discount_token` for the rest of Phase 2, log `[Recharged] Removed drawn Plant #X (lower than discounted Plant #Y) and cleared discount token`, and immediately draw another replacement.
  - At the end of Phase 2, if `state.discount_token.active` is still true (discounted plant went unbought even if other plants sold), remove that discounted plant from the game, clear the token, log `[Recharged] Removed unbought discounted Plant #N at end of Phase 2`, and draw a replacement.
- [x] Disable Original's immediate city-count obsolescence removal in `PlantMarket.remove_plants_at_or_below()` when `ruleset == "recharged"`.
- [x] Implement Recharged 2-player scaling and modular **"Against the Trust"** competitor in `script/instance/rules/recharged_trust.gd` (per `ruleset-base-game-recharged.md` Section 6):
  - Recharged 2P scaling defaults: `max_plants = 3` (all player counts `2..6`), `step_two_cities = 7`, `end_game_cities = 18`, `removed_plug = 1`, `removed_socket = 5`.
  - When a 2-player match runs in `recharged` mode with two non-Frida seats (or when Trust is enabled for 2P Recharged), track `state.trust` (`houses_total = 16`, `supply_houses = 10`, `plants = []`, `built_cities = []`, `blocked_second_slots = []`):
    - Place 6 adjacent setup Trust houses on `10E` spaces (blocking those cities during Step 1; auto-placed or interactively placed during setup).
    - Trust is **always 2nd** in player order (`Phase 1`).
    - **Phase 2:** After 1 human buys a plant OR the 1st human passes, Trust claims the **4th (biggest)** Current Market plant for free (drawing a replacement); if Trust already owns 3 plants, only takes it if strictly greater than Trust's smallest plant (scrapping smallest). Log `[Recharged - Trust] Claimed Plant #N from Current Market`.
    - **Phase 3:** On Trust's reverse-order turn, Trust takes exact fuel needed to run all owned plants once for free (no storage; alternates Coal then Oil starting Coal for Hybrids; takes as many as available if short) and logs `[Recharged - Trust] Consumed ... from resource market`.
    - **Phase 4:** Trust does not trigger Step 2; while `supply_houses > 0`, whenever either human connects a new (empty) city, place a Trust house on that city's `15E` space (blocking the opponent until Step 3) and log `[Recharged - Trust] Blocked 15E slot in <City>`.
    - **Phase 5:** Trust returns all taken fuel to supply (or USA Coal Storage Space). Trust cannot win.
- [x] Display the `"1E DISCOUNT"` badge on the discounted plant in `PlantMarketPanel` and `ClientDashboardView`, show USA Coal Storage availability when active, and update `RulesReferenceModal` with active Recharged rules notes.
- [x] Verify `UndoManager` hidden-reveal detection works cleanly with discount-token draws and Trust plant claims.

## Constraints & Edge Cases
- Original ruleset (`state.ruleset == "original"`) must remain 100% behaviorally identical so zero existing tests regress.
- Keep all engine scripts modular under ~400 lines (isolate Trust logic in `recharged_trust.gd`).
- Ensure Frida/Robots Automa seats still operate cleanly under Recharged mode without stalling.
- Follow all Watt Web coding standards (no comments, no single-character variable names, no abbreviations).

## Verification & Tests
- [x] Create `testing/suites/recharged_tests.gd` and register it in `testing/run_tests.gd` covering:
  - Exact Recharged plug/socket deck setup (opening 8 from `03..15`, top card of `draw_pile` from `03..15`, exact `1+5 / 2+6 / 1+3 / 0+0` removals, `Step 3` at bottom, remaining plug+socket cards shuffled together).
  - Recharged starting Garbage on Germany/USA is `6..8` (9 tokens), vs `7..8` (6 tokens) in Original.
  - Germany Recharged `#39` Nuclear Phase-Out halts Uranium resupply and logs the reason; Original Germany does not.
  - USA Recharged Coal Storage Space collects burned Coal and allows `8E` Coal purchases when spaces `1..8` are empty.
  - Discount token: placed at start of Round 1 & Round 2+, `1E` min bid, cleared when bought, lower drawn replacement card is removed + clears token + draws again, unbought discounted plant removed at end of Phase 2 even if other plants sold, city-count obsolescence disabled.
  - 2P Recharged scaling (`max_plants == 3`, `step_two_cities == 7`, `end_game_cities == 18`) and Against the Trust Phase 2 plant claim, Phase 3 resource consumption (including Hybrid Coal-first alternation), Phase 4 `15E` slot blocking, and action-log entries.
- [x] Run `python3 testing/run_tests.py` and confirm all tests pass (exit code 0).
- [x] Run `python3 tools/validate_repo.py` and confirm validation passes (exit code 0).
- [x] Verify `script/singleton/scenes.gd` has `var FIRST_SCENE = MAIN_MENU`.

## Acceptance Criteria
- Matches created with `ruleset = "recharged"` execute the official Recharged ruleset accurately (plug/socket setup, starting Garbage `6..8`, Germany `#39` phase-out, USA `8E` Coal storage, `"1"` discount token, disabled city-count obsolescence, and 2P Against the Trust) with UI indicators, rules notes, and explanatory action-log entries.
