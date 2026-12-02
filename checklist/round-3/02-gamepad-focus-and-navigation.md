# 02 - Gamepad Focus, Traversal & Couch Highlighting

Audit of how focus is currently wired across Watt Web, the root causes of gamepad traversal and highlight failures, and the checklist to fix every issue while keeping mouse/touch input unaffected.

---

## 1. Current Focus Architecture & Wiring

### Global Input Mapping (`script/singleton/settings.gd`, `project.godot`)
- `VW.Settings.apply_keybinds()` (`script/singleton/settings.gd:172-217`) binds game actions (`pan_up/down/left/right` -> D-Pad, `next_panel` -> RB, `previous_panel` -> LB, `confirm_action` -> A, `pass_action` -> B, `quick_bid` -> X) across `ALL_GAMEPAD_DEVICES (-1)`.
- It also syncs `confirm_action` into `ui_accept` and `pass_action` into `ui_cancel`, and sets `device = -1` on all joypad events in `ui_up`, `ui_down`, `ui_left`, `ui_right`, `ui_accept`, and `ui_cancel`.
- `ui_up/down/left/right` retain Godot's default D-Pad + Left Analog Stick bindings, which directly overlap with `pan_*` (D-Pad) and `map_board_view.gd`'s manual Left Stick polling.

### Theme & Visual Focus Indicator (`script/singleton/assets.gd`, `script/singleton/chrome.gd`)
- `VW.Assets.get_theme()` (`script/singleton/assets.gd:248-283`) sets `focus` to `StyleBoxEmpty.new()` on `Button` and `OptionButton`, and `tab_focus` to `StyleBoxEmpty.new()` on `TabContainer`.
- `VW.Chrome` (`script/singleton/chrome.gd:7-92`) tracks `_gamepad_active` (starts `false`, flips `true` on any joypad press or axis >= `0.35`, flips `false` on any keyboard or mouse button press).
- `VW.Chrome.attach_focus_ring(control)` sets `focus_mode = FOCUS_ALL` if `FOCUS_NONE`, adds a child `NinePatchRect` named `_FocusRing` (`ui/focus_ring` 64x64 texture, `patch_margin = 12`, `PRESET_FULL_RECT`) using `FOCUS_SWIRL_SHADER_CODE`, and toggles `ring.visible = _gamepad_active and control.has_focus()`.
- `VW.Chrome.styled_button()`, `invisible_button()`, and `enable_immediate_line_edit()` call `attach_focus_ring()`. `CheckButton`, `OptionButton`, and `HSlider` must call `attach_focus_ring()` manually at each call site.
- `VW.Chrome.pass_drag_to_scroll(control)` (`script/singleton/chrome.gd:234-238`) sets `mouse_filter = MOUSE_FILTER_PASS` and `focus_mode = Control.FOCUS_NONE`.

### Per-Scene Initial Focus & Traversal Wiring
| Scene / View | Initial Focus | Custom Focus / Input Handling |
|---|---|---|
| `main_menu.gd` | `new_match_button` (deferred) | None. Saved-game `Resume`/`Delete` buttons call `pass_drag_to_scroll()`. `DeleteConfirmDialog` is a stock `ConfirmationDialog`. |
| `settings_menu.gd` | `fullscreen_toggle` (deferred) | `_input()` captures keys/buttons only when rebinding (`KEY_ESCAPE` only to cancel). All rebind buttons call `pass_drag_to_scroll()`. No `ui_cancel` back handler. |
| `match_setup.gd` | `_map_option` (deferred) | `name_input` uses `enable_immediate_line_edit()`. Seat radio buttons call `pass_drag_to_scroll()` then `attach_focus_ring()`. Region picker hides `_setup_box` and shows `_region_picker_box` with no focus handoff. No `ui_cancel` back handler. |
| `client_connect.gd` | `_host_ip_input` (deferred) | `_host_ip_input` uses `enable_immediate_line_edit()`. Swapping between `_connection_panel` and `_seat_selection_panel` performs no focus handoff. No `ui_cancel` back handler. |
| `host_board.gd` | `_tab_container.get_tab_bar()` (deferred) | `tab_focus` is `StyleBoxEmpty.new()` with no focus ring. `_unhandled_input()` handles LB/RB tab switch, `ui_down` from TabBar into `focus_default_control()`, `pass_action` (B), and `confirm_action` (A in Phase 5). `_on_tab_changed()` calls `focus_default_control()` only if current focus owner is hidden or is the TabBar. |
| `client_screen.gd` | `_dashboard_tab_button` (deferred) | `_switch_view()` toggles view visibility with no focus handoff. No LB/RB or `ui_cancel` handling. |
| `plant_market_panel.gd` | `focus_default_control()` | Sets horizontal `focus_neighbor_left/right` on Actual Market cards, then calls `pass_drag_to_scroll()` on every card. Rebuilds cards on `set_state()` without restoring focus. |
| `resource_market_panel.gd` / `resource_track_grid.gd` | `focus_default_control()` | Calls `pass_drag_to_scroll()` then manually re-applies `FOCUS_ALL` on row buttons (including disabled ones). Rebuilds grid on `set_state()` without restoring focus. |
| `map_board_view.gd` / `map_canvas_view.gd` | `focus_default_control()` -> `_city_list_toggle` | Canvas root has `FOCUS_ALL`. All 42+ city plaques use `invisible_button()` (`FOCUS_ALL` even when disabled). City List buttons call `pass_drag_to_scroll()`. `_process()` polls D-Pad (`pan_*`) and Left Stick unconditionally. |
| `player_summary_strip.gd` | `focus_default_control()` -> inner `TabBar` | Inner `TabBar` has `tab_focus = StyleBoxEmpty.new()` and no focus ring. `_unhandled_input()` handles `ui_down` from inner TabBar. Rebuilds pages on `set_state()` without restoring focus. |
| `rules_reference_modal.gd` | None | Missing `focus_default_control()`. Modal does not grab focus, trap focus, or close on `ui_cancel`. |
| `client_dashboard_view.gd` | None | Plant nomination cards call `attach_focus_ring()` then `pass_drag_to_scroll()`. |
| `player_automa_widgets.gd` | None | `show_end_game_modal()` does not grab focus on `Return to Main Menu`. |

---

## 2. Root Causes of Gamepad Traversal & Highlight Failures

1. **`pass_drag_to_scroll()` destroys focusability across the app** (`script/singleton/chrome.gd:237`).
   - Setting `control.focus_mode = Control.FOCUS_NONE` inside `pass_drag_to_scroll()` silently disables gamepad focus on every control where it is called after button creation:
     - `settings_menu.gd:286, 293`: All Keyboard and Gamepad binding buttons become unfocusable, so pressing Down from `Cycle Music` skips straight over the entire Bindings section to `Reset Bindings` / `Back to Main Menu`.
     - `main_menu.gd:226, 233`: Every saved game's `Resume` and `Delete` button is unfocusable.
     - `plant_market_panel.gd:547, 558`: Every Actual Market plant card is immediately stripped back to `FOCUS_NONE` right after `attach_focus_ring()`, making cards unfocusable on gamepad.
     - `map_board_view.gd:349`: Every button in the ordered City List is stripped to `FOCUS_NONE`, so opening the City List can never focus any city (`first.focus_mode != Control.FOCUS_NONE` at line 297 is always false).
     - `client_dashboard_view.gd:259`: Client plant nomination cards are stripped to `FOCUS_NONE`.

2. **ScrollContainers do not scroll to keep focused elements visible** (`script/singleton/chrome.gd:228-232`).
   - `ScrollContainer.follow_focus` defaults to `false` in Godot 4, and `configure_scroll_container()` never enables it (`client_connect.gd:85` does not even call it). Navigating down long lists (Settings, Stored Games, Match Setup, City List, Players, Rules & Log) moves focus off-screen without scrolling.

3. **Weak, inconsistent, and frequently invisible focus highlight** (`script/singleton/chrome.gd:7-92`, `script/singleton/assets.gd:253,268`).
   - `_gamepad_active` starts `false` and resets to `false` on any keyboard or mouse event, causing focus highlights to vanish on startup or after touching a key/mouse even when focus is active.
   - `FOCUS_SWIRL_SHADER_CODE` only modulates a thin 2.8px gold border by ~22% alpha and 45% warm-gold tint over buttons that already have gold borders, making it hard to spot from a couch.
   - Because `_FocusRing` is a child `NinePatchRect` (`patch_margin = 12`), Godot renders 9 separate UV sub-quads (distorting `atan(UV - 0.5)` on wide/short buttons) and clips/deforms on short controls like `HSlider`.
   - `TabBar`s (`host_board.gd:153`, `player_summary_strip.gd:37`) have `tab_focus = StyleBoxEmpty.new()` and no focus ring, leaving focused tabs completely invisible.

4. **Missing Back / Cancel (`ui_cancel` / B button) navigation and action collision**.
   - Menus (`settings_menu.gd`, `match_setup.gd` setup & region picker, `client_connect.gd` connect & seat select) and modals (`rules_reference_modal.gd`, `DeleteConfirmDialog`, `show_end_game_modal()`) do not handle `ui_cancel` to step back or close.
   - Settings gamepad rebinding (`settings_menu.gd:93`) can only be cancelled with `KEY_ESCAPE`.
   - On `host_board.gd`, `pass_action` (B) is also bound to `ui_cancel`. Pressing B in `_unhandled_input()` (`host_board.gd:231-244`, `plant_market_panel.gd:215-217`, `resource_market_panel.gd:154-156`) immediately commits a game-state Pass instead of backing out of a sub-panel (such as closing the City List, leaving a sub-panel back to the top TabBar, or closing an open modal).

5. **Focus is lost or stranded on dynamic rebuilds, visibility swaps, modals, and disabled controls**.
   - Panel visibility swaps (`match_setup.gd` region picker, `client_connect.gd` seat panel, `client_screen.gd` tab views) hide the focused control without transferring focus to the newly shown panel.
   - Dynamic UI rebuilds (`main_menu.gd:_refresh_games_list`, `plant_market_panel.gd:set_state`, `resource_market_panel.gd:set_state`, `map_board_view.gd:_toggle_stage_city`, `player_summary_strip.gd:set_state`) call `queue_free()` on the focused node without restoring focus to a valid sibling/fallback.
   - Disabling a focused control (`plant_market_panel.gd:_refresh_bid_controls`) leaves focus stuck or dropped.
   - Disabled controls left with `FOCUS_ALL` (`map_board_view.gd:403` unbuildable city plaques, `resource_track_grid.gd:80` disabled rows) and the unfocused-looking `map_canvas_view.gd:24` container hijack Godot's spatial focus solver.
   - Modals (`rules_reference_modal.gd`, `show_end_game_modal()`, `DeleteConfirmDialog`) do not grab or trap focus, allowing gamepad traversal behind the modal.

6. **Input traps and overlapping gamepad bindings**.
   - `VW.Chrome.enable_immediate_line_edit()` (`chrome.gd:174-183`) immediately calls `edit()` on `focus_entered`. In Godot 4, an editing `LineEdit` consumes `ui_left`/`ui_right` for caret movement and pops the virtual keyboard on pass-through navigation, trapping focus in `match_setup.gd` and `client_connect.gd`.
   - `map_board_view.gd:212-240` polls D-Pad (`pan_*`) and Left Stick unconditionally while the Map tab is visible, causing GUI focus traversal on the Map tab (City List, Cart Bar, TabBar) to simultaneously pan the map and drift the reticle.
   - `host_board.gd:226-230` and `player_summary_strip.gd:66-72` intercept `ui_down` in `_unhandled_input()`, which runs *after* Godot's GUI focus solver has already consumed `ui_down`.

---

## 3. Fix Checklist

- [x] **Fix `pass_drag_to_scroll()` and enable `follow_focus` on all ScrollContainers**
  - *Requirement*: Remove `control.focus_mode = Control.FOCUS_NONE` from `VW.Chrome.pass_drag_to_scroll()` in `script/singleton/chrome.gd` so touch-drag scrolling never disables gamepad focusability. Set `scroll.follow_focus = true` inside `VW.Chrome.configure_scroll_container()` and ensure every `ScrollContainer` (including `client_connect.gd:85`) uses `configure_scroll_container()`. Audit all `pass_drag_to_scroll()` call sites (`main_menu.gd`, `settings_menu.gd`, `match_setup.gd`, `plant_market_panel.gd`, `map_board_view.gd`, `resource_track_grid.gd`, `client_dashboard_view.gd`) so disabled controls explicitly set `focus_mode = Control.FOCUS_NONE` while enabled controls keep `Control.FOCUS_ALL`.
  - *Test*: Open `SETTINGS_MENU` with a gamepad, press Down through all sliders and `Cycle Music`, and verify focus enters and traverses every Keyboard and Gamepad binding button while the `ScrollContainer` scrolls automatically to keep the focused row visible. Verify `MAIN_MENU` saved-game `Resume`/`Delete` buttons, `PlantMarketPanel` cards, and `MapBoardView` City List buttons are all focusable.

- [x] **Build a single couch-readable swirling focus highlight overlay in `VW.Chrome`**
  - *Requirement*: Replace the per-child `NinePatchRect` `_FocusRing` approach in `script/singleton/chrome.gd` with a dedicated high-visibility swirling focus overlay (a top-level `CanvasLayer` / overlay `Control` managed by `VW.Chrome` that tracks `get_viewport().gui_get_focus_owner()` each frame, or a unified shader border rendered in full-rect normalized UV space without 9-patch UV seams). The shader must render an unmistakable, slowly swirling luminous gold/cyan/amber energy border + subtle outer glow (padded slightly outside the focused control's global rect, and for `TabBar` tracking the exact active/focused tab rect via `tab_bar.get_tab_rect(tab_bar.current_tab)`). Keep it visible whenever `_gamepad_active` is true (and initialize `_gamepad_active = true` automatically if `Input.get_connected_joypads().size() > 0` on startup, without clearing on keyboard arrows/Tab/Enter so Steam Big Picture / virtual keyboard use never hides the ring). Ensure mouse clicks/hover continue to work cleanly without leaving a stuck gamepad ring.
  - *Test*: Launch with a gamepad connected across `MAIN_MENU`, `SETTINGS_MENU`, `MATCH_SETUP`, and `HOST_BOARD` (including `HSlider`, `CheckButton`, `OptionButton`, `LineEdit`, `Button`, `TextureButton`, and `TabBar`). Verify every focused control shows a single, crisp, slowly swirling highlight that is clearly legible at TV/couch viewing distance with no clipping, no double rings, and no `NinePatchRect` distortion.

- [x] **Add consistent Back / Cancel (`ui_cancel` / B button) navigation across menus, sub-views, and modals**
  - *Requirement*: Implement a clear hierarchical Back behavior on `ui_cancel` (Gamepad B / Esc):
    - `settings_menu.gd`: If listening for a rebind, cancel rebinding (allowing Esc or holding/pressing Back/Start or a dedicated cancel button/timeout so B itself can still be bound, or Esc/Start to cancel); otherwise return to `MAIN_MENU`.
    - `match_setup.gd`: If `_region_picker_box.visible`, return to `_setup_box` and restore focus; otherwise return to `MAIN_MENU`.
    - `client_connect.gd`: If `_seat_selection_panel.visible`, disconnect back to `_connection_panel` and restore focus; otherwise stop network and return to `MAIN_MENU`.
    - `rules_reference_modal.gd`: When opened as a modal (`not _embedded`), close the modal and restore focus to the opener.
    - `main_menu.gd`: `DeleteConfirmDialog` cancels cleanly on `ui_cancel` and restores focus to the menu.
    - `host_board.gd`: Separate UI Back (`ui_cancel`) from game-state Pass so pressing B first backs out of sub-contexts (closes open modal -> closes City List -> moves focus from tab content back up to the top `TabBar`) and only triggers an explicit pass via dedicated UI buttons or when appropriate without accidental turn skips.
  - *Test*: Using only a gamepad, navigate `MAIN_MENU` -> `Settings` -> B (returns to `MAIN_MENU`); `MAIN_MENU` -> `New Match` -> `Choose Regions` -> B (returns to `Match Setup`) -> B (returns to `MAIN_MENU`); `MAIN_MENU` -> `Join as Client` -> B (returns to `MAIN_MENU`). On `HOST_BOARD`, enter City List -> B closes City List; press B inside a tab -> focus returns to the top `TabBar` without accidentally passing the turn.

- [x] **Fix `LineEdit` focus trapping for gamepad vs. typing/Steam virtual keyboard**
  - *Requirement*: Update `VW.Chrome.enable_immediate_line_edit()` (`script/singleton/chrome.gd:174-183`) so gamepad focus traversal (`_gamepad_active == true`) does NOT immediately lock the `LineEdit` into `edit()` mode on `focus_entered`. Instead, allow D-pad/stick to pass freely through `LineEdit` controls in `match_setup.gd` and `client_connect.gd`; pressing `ui_accept` (A) enters `edit()` mode (opening the virtual keyboard), and pressing `ui_cancel` (B) or submitting exits edit mode while keeping focus on the `LineEdit` so the user can keep navigating. Keep immediate typing on mouse click / physical keyboard focus intact.
  - *Test*: On `MATCH_SETUP` and `CLIENT_CONNECT` with a gamepad, navigate across `name_input` and `_host_ip_input` using D-pad Up/Down/Left/Right without getting trapped or popping the virtual keyboard; press A on the field to edit, press B/Enter to finish editing, and verify D-pad navigation immediately resumes.

- [x] **Eliminate focus loss on dynamic rebuilds, panel swaps, disabled controls, and modals**
  - *Requirement*: Add a small focus-recovery helper in `VW.Chrome` (e.g., `ensure_valid_focus(root_control, fallback_control)` / `focus_first_valid(candidates)`) and wire it into every visibility swap, rebuild, and modal:
    - `main_menu.gd`: Restore focus after `_refresh_games_list()` and after `DeleteConfirmDialog` closes; focus the dialog's Cancel/OK button when opened.
    - `match_setup.gd`: Focus first region button when `_open_region_picker()` opens; restore focus to `_start_button` when returning to `_setup_box`; restore focus after `_rebuild_seat_rows()` if focus was inside `_seats_container`.
    - `client_connect.gd`: Focus first available seat or Spectator button when `_seat_selection_panel` opens; restore focus to Connect/Host IP when returning to `_connection_panel`.
    - `client_screen.gd`: Add LB/RB view switching and transfer focus to the newly visible view's `focus_default_control()` in `_switch_view()`.
    - `plant_market_panel.gd`: Restore focus after `set_state()` rebuilds cards (to `_bid_plus_one_button` / `_pass_button` when an auction opens, or to the nearest focusable card) and after `_refresh_bid_controls()` disables a currently focused bid button.
    - `resource_market_panel.gd` & `resource_track_grid.gd`: Set `focus_mode = Control.FOCUS_NONE` on disabled resource row buttons, and restore focus after `set_state()` if the panel is visible and lost focus.
    - `player_summary_strip.gd`: Restore focus to the active player tab or inner control when `set_state()` rebuilds tabs.
    - `rules_reference_modal.gd`: Add `focus_default_control()` (focusing the active filter button) for embedded tab mode; in modal mode, grab focus on the `Close` / filter button, trap focus within the modal, and restore prior focus on close.
    - `player_automa_widgets.gd`: In `show_end_game_modal()`, call `menu_button.call_deferred("grab_focus")`.
  - *Test*: Drive every transition with a gamepad (delete save, open/close region picker, start auction, bid until `+1`/`+5` disables, buy resources until row disables, switch client tabs, open/close rules modal, reach end-game modal) and verify `get_viewport().gui_get_focus_owner()` never becomes `null`, hidden, or disabled.

- [x] **Fix Host Board TabBar navigation and Map tab gamepad focus/pan separation**
  - *Requirement*:
    - In `host_board.gd` and `player_summary_strip.gd`, replace the `_unhandled_input` `ui_down` hack with explicit `_gui_input` on the `TabBar` (or explicit `focus_neighbor_bottom` wiring) so pressing Down from the `TabBar` deterministically enters the active tab's `focus_default_control()`, and pressing Up from the top row of tab content returns to the `TabBar`.
    - In `host_board.gd:_on_tab_changed()`, always hand focus into the new tab's `focus_default_control()` when switching tabs via LB/RB (`next_panel`/`previous_panel`) and fall back to the `TabBar` if the tab has no inner focusable control.
    - In `map_canvas_view.gd`, set `focus_mode = Control.FOCUS_NONE` on the root canvas container so it never steals focus.
    - In `map_board_view.gd`, set `hit_button.focus_mode = Control.FOCUS_ALL if is_buildable else Control.FOCUS_NONE` on city plaques, restore focus to the toggled city after `_toggle_stage_city()` rebuilds the City List, and gate D-Pad panning + Left-Stick reticle movement so they ONLY run when the map reticle is the active mode (NOT while focus is inside the City List, Cart Bar, top bar, or `TabBar`). Keep Right Stick pan working smoothly whenever the Map tab is active.
  - *Test*: On `HOST_BOARD` with a gamepad, switch across all 5 tabs with LB/RB, press Down to enter each tab and Up/B to return to the `TabBar`. On the Map tab in Phase 4, open the City List, scroll and stage/unstage multiple cities with D-pad/Left Stick without the map panning away, then navigate to `Purchase` / `Reset` / `Done Building` and verify smooth traversal.

- [x] **Add automated headless gamepad focus & traversal regression tests**
  - *Requirement*: Add a dedicated test suite under `testing/suites/` (registered in `testing/run_tests.gd`) that instantiates `MAIN_MENU`, `SETTINGS_MENU`, `MATCH_SETUP`, `CLIENT_CONNECT`, and `HOST_BOARD`, simulates gamepad `ui_down` / `ui_up` / `ui_left` / `ui_right` / `ui_accept` / `ui_cancel` events, and asserts:
    1. In `SETTINGS_MENU`, pressing `ui_down` traverses into `_keybind_buttons` / `_gamepad_buttons` (does not skip bindings), and `ui_cancel` returns to `MAIN_MENU`.
    2. In `MAIN_MENU`, saved-game `Resume`/`Delete` buttons have `FOCUS_ALL`.
    3. In `MATCH_SETUP`, `ui_cancel` steps back from Region Picker to Setup and from Setup to `MAIN_MENU`, and `LineEdit` does not trap `ui_right` in gamepad mode.
    4. In `HOST_BOARD`, every Actual Market clickable plant card, enabled Resource Market row, and Map City List entry has `FOCUS_ALL`, disabled city plaques have `FOCUS_NONE`, and switching tabs never leaves focus `null` or hidden.
  - *Test*: Run `godot --headless --script res://testing/run_tests.gd` and `python3 tools/validate_repo.py` and verify both exit `0`.
