# Task 15: Expansion Map 13 - Korea

## Goal
Enable and fully support the **Korea** expansion map in both `original` and `recharged` rulesets by implementing **dual separate resource markets (North and South)** across engine state, network sync, auto-pass, Automa/Robots, Phase 3 per-round single-market locking, Phase 5 North-then-South sequential restocking, and Host + Android Client dual-market UI, with clear rules notes and action-log entries.

## Reference Documents
- `airef/game-rules/md/map-china-korea.md` (Map A: Korea)
- `airef/game-rules/md/ruleset-base-game-recharged.md`
- `airef/expansion-order.md` (#13 Korea)
- `airef/recharged-differences.md`

## Relevant Files
- `data/maps/korea.json`
- `script/instance/rules/resource_market.gd`
- `script/instance/rules/match_setup_rules.gd`
- `script/instance/rules/game_engine.gd`
- `script/instance/rules/purchase_rules.gd`
- `script/instance/rules/bureaucracy_rules.gd`
- `script/instance/rules/automa_controller.gd`
- `script/instance/rules/robots_expansion.gd`
- `script/instance/network/protocol.gd`
- `script/singleton/network.gd`
- `script/instance/ui/resource_market_panel.gd`
- `script/instance/ui/resource_track_grid.gd`
- `script/instance/ui/client_dashboard_view.gd`
- `script/instance/ui/rules_reference_modal.gd`
- `testing/suites/expansion_maps_tests.gd`

## Implementation Checklist
- [x] Implement **Dual Resource Markets (`state.resource_markets`)** when `rule_overrides.dual_resource_markets` is configured:
  - Initialize `state.resource_markets = { "north": ..., "south": ... }` using board-accurate per-space capacities (fitting within the base 24 Coal / 24 Oil / 24 Garbage / 12 Uranium global pool):
    - **North Market:** Coal `1..8`, Oil `3..8`, Garbage `7..8`, no Uranium (`0` spaces/stock).
    - **South Market:** Coal `1..8`, Oil `3..8`, Garbage `7..8`, Uranium `14..16`.
  - Keep `state.resource_market` intact for all single-market maps and sync `state.resource_markets` in public network state for remote clients.
- [x] Implement **Phase 3 Per-Round Single-Market Lock**:
  - Track `player.round_resource_market` (`""`, `"north"`, or `"south"`), cleared for all players at the start of Phase 3.
  - Extend `GameEngine._handle_buy_resource()` to accept optional `market_id` (`"north"` or `"south"`).
  - Players may choose either market regardless of where their cities are built; once a player buys their first token in Phase 3 (or submits a batch cart from one market), lock `player.round_resource_market` to that market and reject any purchase from the other market (even if the chosen market runs out of a desired resource), returning an explicit error message.
  - Include `[Korea] Bought from North/South market (locked for this round)` in the Phase 3 action log.
  - Update `PurchaseRules._unaffordable_minimum()` to check the player's locked market (or cheapest across both North and South before locking).
  - Update `AutomaController`, `RobotsExpansion`, and `recharged_trust.gd` Phase 3 buying to pick the single market providing the cheapest resources to power the largest number of owned plants that round (preferring **South Korea** on tie, per `map-china-korea.md`).
- [x] Implement **Phase 5 Sequential Restocking (North First, Then South)**:
  - In `BureaucracyRules._restock_resources_and_cycle_market()`, when `state.resource_markets` is active, compute total stock across **both** North and South markets plus player storage against the global pool, restock **North first** up to North's refill rate, then restock **South** with remaining supply up to South's refill rate.
  - Record an explicit Phase 5 action-log entry reporting North additions first and South additions second (`[Korea] Refilled North market first (...), then South market (...)`).
- [x] Update Host and Client Phase 3 UI (`ResourceMarketPanel`, `ResourceTrackGrid`, `ClientDashboardView`):
  - When `state.resource_markets` is present, display North and South markets clearly with a market switcher / side-by-side panels, indicate which market is locked for the active player this round, and send `market_id` in `ACTION_BUY_RESOURCE` requests.
- [x] Update `data/maps/korea.json`:
  - Set `enabled: true` and `editions: ["original", "recharged"]`.
  - Source and populate Korea's official North & South refill rates in `player_count_info`, configure `rule_overrides.dual_resource_markets`, `rules_summary`, and `rules_notes_by_edition`.

## Constraints & Edge Cases
- All single-market maps must continue using `state.resource_market` without any regression.
- A player who buys 1 Coal from North cannot buy Uranium from South in the same Phase 3 (North has no Uranium, so they cannot buy Uranium that round).
- Keep `resource_market.gd` and `resource_market_panel.gd` modular (split dual-market UI helpers if a file exceeds ~400 lines).
- Follow all Watt Web coding standards (no comments, no single-character variable names, no abbreviations).

## Verification & Tests
- [x] Add Korea unit tests to `testing/suites/expansion_maps_tests.gd` verifying:
  - North market initializes with Coal/Oil/Garbage and zero Uranium; South market initializes with Coal/Oil/Garbage and Uranium on `14, 16`; total tokens across both markets never exceed global supply caps.
  - Player buying from North locks `round_resource_market == "north"` and is rejected from buying from South in the same round, even if North is out of Coal or has no Uranium; next round resets the lock so they may pick South.
  - Phase 5 restocking fills North before South when global supply is scarce (e.g., if only 2 Coal remain in supply and both markets request 2 Coal, North gets 2 and South gets 0) and logs `[Korea]` North-then-South restock details.
  - Automa/Robots buy legally from a single market per round without splitting across North and South.
- [x] Run `python3 testing/run_tests.py` and confirm all tests pass (exit code 0).
- [x] Run `python3 tools/validate_repo.py` and confirm validation passes (exit code 0).
- [x] Verify `script/singleton/scenes.gd` has `var FIRST_SCENE = MAIN_MENU`.

## Acceptance Criteria
- Korea is selectable and playable in Original and Recharged modes on Host and Client with North/South resource markets, per-round single-market locks, North-first sequential restocking, rules notes, and explanatory action logs.
