# 01 - Undo Engine, Snapshot Stack & Hidden-Information Detection

Implements the authoritative undo snapshot stack, atomic multi-step player commits, exhaustive hidden-information reveal detection across all phases and automa modes, and save/load persistence.

---

## Architecture Audit

- **State Representation**: Match state (`_game_state` in `script/scene/game/host_board.gd`, created in `script/instance/rules/match_setup_rules.gd`) is a plain JSON-serializable `Dictionary` saved to `user://games/<game_id>.json` by `script/singleton/game_library.gd`.
- **Action Entry Point**: All rules mutations pass through `GameEngine.apply_action()` (`script/instance/rules/game_engine.gd`) or `AutomaController.take_turn_if_automa()` (`script/instance/rules/automa_controller.gd`).
- **Sources of Hidden Information in Watt Web**:
  1. **Plant Draw Pile (`state.draw_pile`)**: Any call to `PlantMarket.draw_replacement()` (`script/instance/rules/plant_market.gd`) when `draw_pile` is non-empty reveals a previously hidden power plant card or draws the Step 3 card (`0`, which also shuffles `draw_pile`):
     - Phase 2 `ACTION_SELECT_PLANT_FOR_AUCTION`: immediately completes the auction if all other seats have bought or passed; draws a replacement plant if the winner is not entering `pending_plant_replacement`.
     - Phase 2 `ACTION_PASS_AUCTION`: completes the auction if only one eligible bidder remains; draws a replacement plant unless a human winner is at `max_plants` (which defers the draw to `ACTION_REPLACE_PLANT`).
     - Phase 2 `ACTION_REPLACE_PLANT`: always calls `PlantMarket.draw_replacement()`.
     - Phase 2 `ACTION_PASS_PHASE`: when the last eligible seat passes and `any_plant_sold_this_round == false`, removes the lowest plant and calls `PlantMarket.draw_replacement()`.
     - Phase 4 `ACTION_BUILD_CITY`: calls `PlantMarket.remove_plants_at_or_below(state, max_cities)`, which draws replacement plant(s) if `max_cities` reaches or exceeds any plant number currently in `actual_market` or `futures_market`.
     - Phase 4 `ACTION_PASS_PHASE`: when `active_turn_position == 0`, calls `BureaucracyRules._finalize_phase_four()`, which triggers Step 2 (removing the lowest plant and calling `PlantMarket.draw_replacement()`) if `step == 1` and `max_cities >= step_two_cities`.
     - Phase 5 `ACTION_POWER_PLANTS` and `ACTION_PASS_PHASE`: when `active_turn_position == turn_order.size() - 1` and `not end_game_triggered`, calls `PlantMarket.cycle_bureaucracy_market()`, which draws from `draw_pile` (reveals hidden info if `draw_pile` was non-empty before cycling).
  2. **Frida Automa Deck (`state.frida_state`)**: `_draw_frida_round_cards()` (`script/instance/rules/automa_controller.gd`) draws 3 hidden phase cards from `frida_state.draw_pile` when `round_drawn != round_number` (and may reshuffle `discard_pile`).
  3. **Robots Expansion RNG**: `script/instance/rules/robot_phase_helpers.gd` calls `randi()` for `FIRST_CITY_RANDOM_CHOICE` and tie-breaking in Phase 4.
- **Multi-Action UI Commits**: `host_board.gd` and `client_screen.gd` currently submit multiple sequential actions for a single player commit (`_on_resource_purchase_requested` sends `buy_resource` then `pass_phase`; `_on_cities_purchase_requested` loops `build_city` per city). Making these atomic ensures a single confirmation check and a single undo step per logical commit.

## Critical Repo Rules (Apply Across All Items)

- Follow `tools/validate_repo.py`: never use single-character variable names or loop indices (use `ii` or descriptive names), never abbreviate variable names, and do not add comments to new or updated code.
- Keep `script/instance/rules/game_engine.gd` modular by placing undo and prediction logic in a dedicated `script/instance/rules/undo_manager.gd` module.
- Always run `python3 testing/run_tests.py` and `python3 tools/validate_repo.py` after changes.

---

## Checklist

- [x] **Create `script/instance/rules/undo_manager.gd` with snapshot stack management**
  - *Requirement*:
    - Create `script/instance/rules/undo_manager.gd` (`extends RefCounted`) to manage `state["undo_stack"]` (an `Array` of snapshot dictionaries, capped at `MAX_UNDO_DEPTH = 50`).
    - Initialize `undo_stack = []` in `script/instance/rules/match_setup_rules.gd:create_match()`.
    - Implement helper functions:
      - `ensure_undo_stack(state)`: initializes `state["undo_stack"]` if missing (for backward compatibility with older saved games).
      - `capture_snapshot(state, actor_seat, action_name, summary)`: deep-duplicates `state` with `undo_stack` omitted (to prevent recursive nesting) and pushes `{ actor_seat, action_name, summary, state_snapshot }` onto `state.undo_stack`, trimming from the front if exceeding `MAX_UNDO_DEPTH`.
      - `clear_undo_stack(state)`: empties `state["undo_stack"]`.
      - `can_undo(state, requesting_seat = -1)`: returns `false` if `state` is null, `finished == true`, or `undo_stack` is empty; if `requesting_seat >= 0`, returns `true` only when the top entry's `actor_seat == requesting_seat`.
      - `top_undo_info(state)`: returns `{ available, actor_seat, action_name, summary }` for UI and network sync.
      - `undo_last_action(state, requesting_seat = -1)`: validates `can_undo(state, requesting_seat)`, pops the top entry, restores all keys from `state_snapshot` onto `state` in-place while preserving the remaining `undo_stack`, and keeps `state["action_seq"]` strictly greater than the pre-undo `action_seq` so host/client event trackers never stall.
  - *Implementation Suggestions*:
    - Restore `state` in-place (`state.clear()`, copy keys from `entry.state_snapshot.duplicate(true)`, re-attach remaining `undo_stack`) so all references to `_game_state` and `VW.GameLibrary.active_game` remain pointing to the same `Dictionary` instance.
    - Save `var previous_action_seq = int(state.get("action_seq", 0))` before restoring, then set `state["action_seq"] = max(previous_action_seq + 1, int(state.get("action_seq", 0)) + 1)` and update `state["last_action_event"]` / `recent_action_events` cleanly without re-emitting old events.
  - *Test*: In a headless test, create a match, push two snapshots, call `undo_last_action()` twice, and verify board state, player elektro, turn position, and `undo_stack` depth restore identically while `action_seq` increases monotonically and `VW.GameLibrary.active_game` retains the same dictionary reference.

- [x] **Support atomic batch parameters on `ACTION_BUILD_CITY` and `ACTION_BUY_RESOURCE`**
  - *Requirement*:
    - Update `GameEngine._handle_build_city()` (`script/instance/rules/game_engine.gd`) to accept an optional `city_ids` array parameter (in addition to existing single `city_id`) so a staged multi-city cart commits atomically: validate all cities in order on a simulated copy first, reject the whole batch if any city is illegal or unaffordable, and only mutate live state if all succeed.
    - Update `GameEngine._handle_buy_resource()` to accept an optional `end_phase = true` boolean parameter that advances the Phase 3 turn (`_advance_reverse_or_forward_turn(state)`) within the same action commit after buying the cart.
    - Keep single `city_id` and `end_phase = false` (default) fully backward-compatible so all existing tests continue passing unchanged.
  - *Implementation Suggestions*:
    - For `city_ids`, simulate each city build sequentially (updating simulated `built_cities`, `city_occupancy`, `elektro`, `city_score`, `built_this_round`) because connection costs change as earlier cities in the cart are connected.
    - After applying all cities in the batch, call `PlantMarket.remove_plants_at_or_below(state, _max_connected_cities(state), ...)` once (or check per step matching existing rules) so obsolete plants are removed consistently.
    - Update `host_board.gd` (`_on_cities_purchase_requested`, `_on_resource_purchase_requested`) and `client_screen.gd` (`_on_cities_purchase_requested`, `_on_resource_purchase_requested`) to send the single atomic action payload instead of looping multiple calls.
  - *Test*: Run `python3 testing/run_tests.py` to confirm all existing rules tests pass, then verify building 2 connected cities via `city_ids` and buying resources with `end_phase = true` each execute as a single `apply_action` call.

- [x] **Implement exhaustive hidden-information reveal prediction in `UndoManager`**
  - *Requirement*:
    - Add `UndoManager.predict_hidden_info_reveal(state, seat_index, action_name, parameters = {})` that evaluates whether applying `(seat_index, action_name, parameters)` would reveal any new hidden information without mutating `state`.
    - Return `{ valid = bool, reveals_hidden_info = bool, reasons = Array[String], error_code = String, message = String }`.
    - Accurately detect every hidden-information reveal condition:
      1. **Plant draw pile reveal**: `state.draw_pile` is non-empty and the action causes `PlantMarket.draw_replacement()` to pop a previously hidden card (covers auction completion when not entering `pending_plant_replacement`, `ACTION_REPLACE_PLANT`, Phase 2 all-pass removal, Phase 4 city build triggering `remove_plants_at_or_below`, Phase 4 last-player pass triggering Step 2, and Phase 5 last-player bureaucracy market cycling).
      2. **No false positives**:
         - If `state.draw_pile` is empty before the action, no hidden plant card can be revealed (including Step 1-2 bureaucracy cycling where the highest visible plant moves to the empty draw pile and is immediately drawn back).
         - If an auction completes for a human player already at `max_plants`, `pending_plant_replacement` activates without drawing a card yet, so `reveals_hidden_info` must be `false` on the auction-closing action and `true` on `ACTION_REPLACE_PLANT`.
         - If the action itself is illegal (wrong turn, insufficient elektro, invalid phase), return `valid = false, reveals_hidden_info = false` with the validation error so illegal actions are rejected immediately instead of showing a confirmation prompt.
    - Provide concise, player-facing `reasons` strings (e.g., `"Draws a new Power Plant from the deck"`, `"Triggers Step 2 and draws a new Power Plant"`, `"Cycles the Power Plant market and draws a new card"`).
  - *Implementation Suggestions*:
    - Implement prediction using a dry-run on a deep copy of `state` (with `VW.EventLog` notifications suppressed during dry-run) combined with pre/post comparison of `draw_pile` and explicit reveal markers recorded on the dry-run state (e.g., `_reveal_reasons` array populated inside `PlantMarket.draw_replacement()` when popping a card that was present in the pre-action `draw_pile`).
    - Using a dry-run on a deep copy guarantees 100% parity with actual rules logic across all maps, player counts, and expansions without duplicating fragile conditionals.
    - Make sure dry-run does not mutate `VW.EventLog` or trigger audio/UI side effects (pass a `dry_run` flag on the copied state dictionary that `GameEngine.record_history()` checks before calling `VW.EventLog.notify()`).
  - *Test*: Write unit assertions covering all 7 reveal triggers plus the `pending_plant_replacement` deferral, empty `draw_pile` non-reveal, and illegal action rejection; verify `state` is bit-for-bit unchanged after `predict_hidden_info_reveal()`.

- [x] **Integrate confirmation gate and undo-stack updates into `GameEngine` and `AutomaController`**
  - *Requirement*:
    - Add `GameEngine.submit_player_action(state, seat_index, action_name, parameters = {}, require_hidden_confirmation = true)`:
      - Runs `UndoManager.predict_hidden_info_reveal(state, seat_index, action_name, parameters)`.
      - If `not prediction.valid`, returns the rejection result without mutating `state`.
      - If `require_hidden_confirmation` and `prediction.reveals_hidden_info` and not `bool(parameters.get("confirm_hidden_info", false))`:
        - Returns `{ accepted = false, error_code = NetworkProtocol.ERROR_CONFIRMATION_REQUIRED, message = "; ".join(prediction.reasons), confirmation_reasons = prediction.reasons, action_name = action_name, parameters = parameters.duplicate(true) }` without mutating `state`.
      - Otherwise:
        - Captures a pre-action snapshot via `UndoManager.capture_snapshot(...)` before calling `GameEngine.apply_action(...)` (when `not prediction.reveals_hidden_info`).
        - Calls `GameEngine.apply_action(...)`.
        - If accepted and `prediction.reveals_hidden_info` (or any hidden info was revealed during execution), calls `UndoManager.clear_undo_stack(state)`.
        - If rejected after snapshot capture, pops/discards the unused snapshot.
    - Track hidden-information reveals during `AutomaController.take_turn_if_automa(state)`:
      - Detect if the automa turn drew from `state.draw_pile`, drew new `frida_state` round cards, or used random robot city selection (`FIRST_CITY_RANDOM_CHOICE` / tie-break `randi()`).
      - If any hidden info was revealed during the automa turn, call `UndoManager.clear_undo_stack(state)`.
      - If no hidden info was revealed during the automa turn, leave `state.undo_stack` intact (do not push an automa snapshot) so a subsequent Undo rewinds cleanly back to the human player's pre-action state.
  - *Implementation Suggestions*:
    - Add a helper `UndoManager.detect_hidden_reveal_between(before_state, after_state)` that checks `draw_pile` consumption, `step_three_pending`/Step 3 deck shuffle, `frida_state.round_drawn`/`phase_cards` change, and an explicit `state["_rng_revealed"]` flag set in `robot_phase_helpers.gd` when `randi()` picks among multiple candidates.
    - Keep `GameEngine.apply_action()` callable directly for existing unit tests, while host/client gameplay paths call `GameEngine.submit_player_action()`.
  - *Test*: Verify that calling `submit_player_action()` on a hidden-info action without `confirm_hidden_info` returns `ERROR_CONFIRMATION_REQUIRED` and preserves state; calling with `confirm_hidden_info = true` applies the action and clears `undo_stack`; verify Frida card draws and Robot random picks clear `undo_stack` while deterministic Robot bids/resource buys preserve it.

- [x] **Persist `undo_stack` in `GameLibrary` save files with legacy save compatibility**
  - *Requirement*:
    - Verify `script/singleton/game_library.gd` saves and reloads `undo_stack` cleanly in `user://games/<game_id>.json` via `NetworkProtocol.normalize_json_numbers()`.
    - Ensure `resume_game()` calls `UndoManager.ensure_undo_stack(active_game)` so pre-existing saved games without `undo_stack` load without errors and start with an empty undo stack.
    - Strip any transient internal keys (such as `_dry_run` or `_rng_revealed`) before writing to disk.
  - *Implementation Suggestions*:
    - Add a `UndoManager.sanitize_for_persistence(state)` call in `GameLibrary.save_active_game()` to remove transient `_`-prefixed runtime flags.
  - *Test*: Save a match with 2 undoable actions, reload it via `VW.GameLibrary.resume_game()`, and verify `UndoManager.can_undo()` is `true` and undoing restores the exact pre-action state; also load a legacy JSON missing `undo_stack` and verify it resumes cleanly.
