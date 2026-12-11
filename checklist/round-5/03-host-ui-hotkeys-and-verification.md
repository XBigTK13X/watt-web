# 03 - Host Undo UI, Hotkeys, Confirmation Modal & Automated Verification

Adds the Host tabletop Undo button, keyboard/gamepad bindings, focus-safe hidden-information confirmation dialog, automa timer cancellation, UI state sync on undo, and full automated test coverage.

---

## Architecture Audit

- **Host Board (`script/scene/game/host_board.gd`)**:
  - Top status bar (`_status_row`) holds `_action_log_button`, `_stage_label`, `_turn_order_houses_row`, and `_turn_label`.
  - `_commit_local_action()` calls `GameEngine.apply_action()` directly without hidden-info confirmation or undo snapshot capture.
  - `_schedule_next_automa_step_if_needed()` schedules a one-shot timer (`_automa_pending = true`) calling `_on_automa_step_timeout()`. If the user triggers Undo while an automa timer is in flight, the stale timer callback could fire and apply an automa turn against the restored state unless guarded by a generation counter.
  - `_refresh_all()` uses `_last_phase`, `_last_step`, `_last_turn_seat`, and `_last_action_seq` to trigger phase-change tab delays, sound effects, and action arrows. Undoing across a phase or step boundary must switch tabs immediately (without transition delay) and avoid replaying forward action arrows.
- **Hotkeys & Settings (`script/singleton/settings.gd`, `project.godot`)**:
  - `DEFAULT_KEYBINDS` and `DEFAULT_GAMEPAD_BINDS` define all rebindable actions; `settings_menu.gd` automatically lists everything returned by `get_all_bindable_actions()`.
  - Currently `KEY_Z` (or `KEY_BACKSPACE`) and `JOY_BUTTON_BACK` (Select/View/Minus) are unbound and available for `undo_action`.
- **Popup Focus (`script/instance/ui/focus_manager.gd`)**:
  - Round 3 item 05 added full `FocusManager` swirl-indicator rendering inside `ConfirmationDialog` subwindows, so using a `ConfirmationDialog` (with `VW.Chrome.attach_focus_ring()` on its OK/Cancel buttons) automatically supports mouse, keyboard, and gamepad navigation.
- **Panel Local Carts**: `MapBoardView`, `ResourceMarketPanel`, and `BureaucracyPanel` maintain local staged carts/selections that must be cleared when an undo restores an earlier state.

## Critical Repo Rules (Apply Across All Items)

- Follow `tools/validate_repo.py`: no single-character variables, no abbreviated names, no comments in new or updated code.
- Always run automated tests via `python3 testing/run_tests.py` and repo validation via `python3 tools/validate_repo.py`.
- Confirm `script/singleton/scenes.gd` `var FIRST_SCENE` points to the appropriate scene for human verification when finished.

---

## Checklist

- [x] **Add `undo_action` keyboard and gamepad bindings in `settings.gd` and `project.godot`**
  - *Requirement*:
    - Add `"undo_action": KEY_Z` to `DEFAULT_KEYBINDS` and `"undo_action": JOY_BUTTON_BACK` to `DEFAULT_GAMEPAD_BINDS` in `script/singleton/settings.gd`.
    - Add `"undo_action": "Undo"` to `ACTION_DISPLAY_NAMES` in `script/singleton/settings.gd`.
    - Register the `undo_action` input action in `project.godot` so it is available immediately at startup before settings load.
  - *Implementation Suggestions*:
    - Verify `settings_menu.gd` displays `"Undo"` cleanly in the Controls tab and allows rebinding both keyboard and gamepad inputs as well as resetting to defaults.
  - *Test*: Launch `./debug.sh`, open Settings -> Controls, and verify `"Undo"` appears with default bindings (`Z` / `Back`) and can be rebound and reset to defaults.

- [x] **Add Host Undo button, hotkey handling, automa cancellation, and UI reset on `host_board.gd`**
  - *Requirement*:
    - Add an `_undo_button` in `_status_row` (next to `_action_log_button`) labeled `"Undo"` (with dynamic hotkey hint and tooltip showing the top undoable action summary, or `"Undo locked (hidden info revealed)"` when disabled).
    - Add `undo_action` handling in `host_board.gd:_unhandled_input()`:
      - Ignore while a text input is focused, while `_action_log_modal` is open, or while a confirmation dialog is open.
      - Trigger `_request_local_undo()` and mark input handled.
    - Add `_automa_generation` counter incremented whenever `_request_local_undo()`, `_commit_local_action()`, or network undo runs; capture `expected_generation` in `_schedule_next_automa_step_if_needed()` and ignore `_on_automa_step_timeout()` if `_automa_generation != expected_generation`.
    - When undo succeeds on the host:
      - Save active game (`VW.GameLibrary.save_active_game()`), broadcast state (`VW.Network.broadcast_state()`), and play a clean UI feedback sound (`VW.Audio.play_sound_effect("ui_click")`).
      - Sync `_last_action_seq = int(_game_state.get("action_seq", 0))`, `_last_phase = int(_game_state.get("phase", 1))`, `_last_step = int(_game_state.get("step", 1))`, `_last_turn_seat = _active_seat()`, immediately switch to `_select_tab_for_phase(_last_phase)` (no transition delay), clear staged carts on `_map_view`, `_resource_market_panel`, and `_bureaucracy_panel`, and refresh all panels.
  - *Implementation Suggestions*:
    - Add a `clear_staged_selection()` (or `reset_staged_cart()`) method to `MapBoardView`, `ResourceMarketPanel`, and `BureaucracyPanel` (or ensure `set_state()` clears carts whenever `action_seq` changes after an undo).
    - Update `_update_turn_banner_and_controls()` to refresh `_undo_button.disabled` and `_undo_button.tooltip_text` from `UndoManager.top_undo_info(_game_state)`.
  - *Test*: Launch `./debug.sh`, start a match, place bids or buy resources (without revealing hidden info), press Undo via button, `Z`, and gamepad `Back`, and verify state, player elektro, turn banner, active tab, and staged carts revert cleanly with no stale action arrow or automa race.

- [x] **Add Host Hidden-Information Confirmation Modal on `host_board.gd`**
  - *Requirement*:
    - Update `host_board.gd:_commit_local_action(action_name, parameters = {})` to call `GameEngine.submit_player_action(_game_state, seat, action_name, parameters, true)`.
    - When `result.error_code == NetworkProtocol.ERROR_CONFIRMATION_REQUIRED`:
      - Open a reusable `ConfirmationDialog` (`_hidden_info_confirm_dialog`) titled `"Confirm Hidden Information Reveal"`.
      - Display the exact reason(s) from `result.confirmation_reasons` plus a clear notice: `"This action will reveal new hidden information and lock undo for previous actions. Apply this action?"`.
      - Set OK button text to `"Confirm"` and Cancel button text to `"Cancel"`, attach focus rings via `VW.Chrome.attach_focus_ring()`, and focus the dialog cleanly for keyboard/gamepad navigation.
      - On Confirm: re-invoke `_commit_local_action(action_name, confirmed_parameters)` with `confirm_hidden_info = true`.
      - On Cancel: close the dialog, restore focus to the previously focused control, and leave game state unchanged.
    - Guard against double-opening or stale confirmation (clear pending confirmation if a remote client updates `_game_state` before the dialog is confirmed).
  - *Implementation Suggestions*:
    - Store `_pending_confirm_action = { seat_index, action_name, parameters, action_seq }` and verify `int(_game_state.get("action_seq", 0)) == int(_pending_confirm_action.action_seq)` before applying on Confirm.
    - Cancel any pending automa timer while the confirmation dialog is open (it will only be open on a human turn anyway).
  - *Test*: Launch `./debug.sh` on `HOST_BOARD` with keyboard/mouse and gamepad:
    1. Open an auction and have all other players pass so the final pass will complete the auction and draw a new plant. Verify the confirmation dialog opens with the swirl focus indicator visible on its buttons.
    2. Select `Cancel` -> verify the auction remains open and no plant is drawn.
    3. Trigger the final pass again and select `Confirm` -> verify the plant is won, a new plant is drawn from the deck, and the Undo button becomes disabled.
    4. Repeat for Phase 4 city build triggering obsolete plant removal, Phase 4 last-player pass triggering Step 2, and Phase 5 last-player bureaucracy market cycle.

- [x] **Add comprehensive `testing/suites/undo_tests.gd` headless test suite and validate repo**
  - *Requirement*:
    - Create `testing/suites/undo_tests.gd` and register it in `testing/run_tests.gd`.
    - Cover the following test cases:
      1. Undo single and multi-step non-hidden-info actions across Phases 2, 3, 4, and 5 (including atomic multi-city build and buy-resource + `end_phase`).
      2. Hidden-info prediction and confirmation gate for every reveal trigger:
         - Phase 2 auction win drawing a plant (when `< max_plants`)
         - Phase 2 auction win at `max_plants` (no confirmation on pass, confirmation required on `ACTION_REPLACE_PLANT`)
         - Phase 2 all-pass lowest plant removal + draw
         - Phase 4 `ACTION_BUILD_CITY` (single and `city_ids` batch) triggering `remove_plants_at_or_below`
         - Phase 4 last-player `ACTION_PASS_PHASE` triggering Step 2 + draw
         - Phase 5 last-player `ACTION_POWER_PLANTS` / `ACTION_PASS_PHASE` cycling market (non-empty `draw_pile` requires confirmation; empty `draw_pile` in Steps 1-2 does not)
      3. Confirmed hidden-info action clears `undo_stack` and blocks subsequent undo.
      4. Automa integration: deterministic Robot turn preserves human undo frame and rewinds cleanly; Frida card draw / Frida direct plant claim / Robot random city pick clears `undo_stack`.
      5. Network/client permissions: client can undo own last action even after turn advances to next seat; client cannot undo another seat's action; spectator cannot undo; `ERROR_CONFIRMATION_REQUIRED` details round-trip via `VW.Network`.
      6. Persistence: `undo_stack` survives `VW.GameLibrary.save_active_game()` + `resume_game()`, and legacy saves without `undo_stack` load cleanly.
    - Run `python3 testing/run_tests.py` and `python3 tools/validate_repo.py` and confirm zero failures and zero validation warnings.
  - *Implementation Suggestions*:
    - Construct deterministic `draw_pile`, `actual_market`, `futures_market`, and `players` states in `undo_tests.gd` (matching the pattern in `testing/suites/rules_tests.gd`) so every reveal edge case is tested deterministically without flaky randomness.
  - *Test*: Run `python3 testing/run_tests.py` (exits `0`) and `python3 tools/validate_repo.py` (exits `0`).
