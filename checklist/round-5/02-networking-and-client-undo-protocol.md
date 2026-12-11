# 02 - Networking Protocol, Seat Permissions & Client Undo / Confirmation UI

Extends the host-authoritative network protocol and thin client UI (Android & desktop) to support hidden-information action confirmations and per-seat undo requests.

---

## Architecture Audit

- **Protocol (`script/instance/network/protocol.gd`)**: Defines `VALID_ACTIONS`, `ERROR_*` constants, `build_action_request()`, and `build_action_result()`. Currently has no `ACTION_UNDO`, no `ERROR_CONFIRMATION_REQUIRED`, and `build_action_result()` only carries `request_id`, `accepted`, `error_code`, and `message`.
- **Network Transport (`script/singleton/network.gd`)**:
  - `handle_host_message()` routes `MESSAGE_ACTION_REQUEST` to `handle_host_action_from_seat()`, verifies the peer's assigned seat via `seat_registry`, rejects spectators and mismatched seats, and broadcasts state on `accepted == true`.
  - `handle_host_action_from_seat()` currently drops extra fields from `_action_validator` results when building `MESSAGE_ACTION_RESULT`.
- **Host State Projection (`script/scene/game/host_board.gd`)**: `_provide_network_state(seat_index)` constructs `public_state` and per-seat `private_state` (including `legal_actions`).
- **Client UI (`script/scene/game/client_screen.gd`, `script/instance/ui/client_dashboard_view.gd`)**:
  - `client_screen.gd:_on_action_requested()` currently blocks sending actions whenever `active_seat != local_seat_index`. For `ACTION_UNDO`, a client who just completed their turn (so `active_seat` moved to the next player, and no hidden info was revealed yet) MUST still be allowed to send `ACTION_UNDO`!
  - `client_screen.gd:_on_action_result()` currently only updates `_feedback_label.text` and does not open a confirmation dialog.

## Critical Repo Rules (Apply Across All Items)

- Follow `tools/validate_repo.py`: no single-character variables, no abbreviated names, no comments in new or updated code.
- Maintain strict host authority: clients never compute or mutate authoritative game state, and clients may only undo actions taken by their own assigned seat.

---

## Checklist

- [x] **Extend `NetworkProtocol` and `VW.Network` for Undo and Confirmation responses**
  - *Requirement*:
    - In `script/instance/network/protocol.gd`:
      - Add `const ACTION_UNDO = "undo"` and include it in `VALID_ACTIONS`.
      - Add `const ERROR_CONFIRMATION_REQUIRED = "CONFIRMATION_REQUIRED"`.
      - Extend `build_action_result(request_id, accepted, error_code = "", message = "", details = {})` to optionally include a `details` dictionary (carrying `confirmation_reasons`, `action_name`, and `parameters` when `error_code == ERROR_CONFIRMATION_REQUIRED`) while remaining backward-compatible with existing 4-argument callers.
    - In `script/singleton/network.gd`:
      - Update `handle_host_action_from_seat()` to pass through `validation.get("details", {})` into `NetworkProtocol.build_action_result(...)`.
      - Ensure spectators (`SPECTATOR_SEAT_INDEX`) and unassigned peers continue to be rejected for `ACTION_UNDO`.
  - *Implementation Suggestions*:
    - Only include the `details` key (or default to `{}`) in `build_action_result()` so existing tests asserting exact fields on `action_result` continue passing.
  - *Test*: Verify `NetworkProtocol.is_valid_action_name("undo")` is `true`, and `handle_host_action_from_seat()` preserves `error_code = "CONFIRMATION_REQUIRED"` and `details.confirmation_reasons` in the returned packet.

- [x] **Enforce seat-scoped Undo and Hidden-Info Confirmation in `host_board.gd` network handlers**
  - *Requirement*:
    - Update `host_board.gd:_validate_and_apply_network_action(seat_index, action_name, parameters)`:
      - When `action_name == NetworkProtocol.ACTION_UNDO`:
        - Call `UndoManager.undo_last_action(_game_state, int(seat_index))` so a remote client can ONLY undo when the top undo snapshot belongs to `seat_index` and no hidden info has been revealed.
        - On success: cancel any pending automa timer, save the game via `VW.GameLibrary.save_active_game()`, call `call_deferred("_refresh_all")`, and return `{ accepted = true, message = "Undid: " + summary }`.
        - On failure: return `{ accepted = false, error_code = NetworkProtocol.ERROR_ILLEGAL_ACTION, message = reason }`.
      - For all gameplay actions:
        - Route through `GameEngine.submit_player_action(_game_state, int(seat_index), str(action_name), parameters, true)`.
        - If `result.error_code == NetworkProtocol.ERROR_CONFIRMATION_REQUIRED`, return `{ accepted = false, error_code = NetworkProtocol.ERROR_CONFIRMATION_REQUIRED, message = result.message, details = { confirmation_reasons = result.confirmation_reasons, action_name = str(action_name), parameters = parameters.duplicate(true) } }`.
        - On accepted action: save game and refresh host UI.
    - Update `host_board.gd:_provide_network_state(seat_index)`:
      - Include `undo_info = UndoManager.top_undo_info(_game_state)` in `public_state`.
      - Include `can_undo = UndoManager.can_undo(_game_state, int(seat_index))` and `undo_summary = str(undo_info.summary) if can_undo else ""` in `private_state`.
      - Include `NetworkProtocol.ACTION_UNDO` in `_legal_actions_for_seat(seat_index)` whenever `UndoManager.can_undo(_game_state, seat_index)` is `true` (even if `seat_index != _active_seat()`, because the player may have just ended their turn without revealing hidden info).
  - *Implementation Suggestions*:
    - Keep `_legal_actions_for_seat()` checking `UndoManager.can_undo()` before the `if seat_index != _active_seat(): return []` early exit, so a player who just passed Phase 3 still sees `undo` as a legal action until the next player acts or hidden info is revealed.
  - *Test*: Simulate two remote clients in a headless network test: Seat 0 buys resources and ends Phase 3 (`active_seat` moves to Seat 1). Confirm Seat 0 has `private_state.can_undo == true`, Seat 1 has `can_undo == false`, Seat 1's `ACTION_UNDO` is rejected, and Seat 0's `ACTION_UNDO` succeeds and restores Phase 3 to Seat 0.

- [x] **Add Client Undo button and Hidden-Info Confirmation modal to `client_screen.gd`**
  - *Requirement*:
    - In `script/scene/game/client_screen.gd`:
      - Add an `_undo_button` in the top bar (next to `_rules_button`), hidden for spectators, enabled only when `private_state.get("can_undo", false)` is `true`, and displaying a clear tooltip/status for the undoable action.
      - Clicking `_undo_button` sends `VW.Network.send_action_request(NetworkProtocol.ACTION_UNDO, {}, VW.Network.local_seat_index)` without being blocked by the `active_seat != local_seat_index` check.
      - Update `_on_action_result(result)`: when `result.error_code == NetworkProtocol.ERROR_CONFIRMATION_REQUIRED`, open a modal `ConfirmationDialog` (or styled `VW.Chrome` confirmation overlay) listing `details.confirmation_reasons` and warning that confirming will reveal hidden information and lock undo.
      - On Confirm: re-send `details.action_name` with `details.parameters` merged with `confirm_hidden_info = true`.
      - On Cancel: close the dialog and display `"Action cancelled."` in `_feedback_label`.
      - Update `_update_client_visual_feedback()` so that if `current_seq` advances due to an undo (or if an undo occurred), the action ribbon displays `"Action undone"` cleanly without replaying stale action events.
  - *Implementation Suggestions*:
    - Store `_pending_confirmation_payload = {}` on `client_screen.gd` and clear it when a new `state_sync` changes `action_seq` or phase (so a stale confirmation dialog cannot be confirmed after the board moved on).
    - Update `_update_responsive_layout()` so `_undo_button` fits cleanly in both portrait (Android phone) and landscape layouts.
  - *Test*: Run an ENet loopback test (or launch host + client preview) where a client submits an auction-completing pass that draws a plant: verify the client receives `ERROR_CONFIRMATION_REQUIRED`, displays the confirmation dialog, cancels cleanly without mutating host state, and succeeds upon confirming with `confirm_hidden_info = true` while disabling `_undo_button`.
