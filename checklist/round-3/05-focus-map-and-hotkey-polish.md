# 05 - Focus Indicator, Map Reticle & Action Hotkey Polish

Follow-up fixes to the Round 3 focus management system addressing popup focus indicators, `TabBar` downward spatial targeting, Bureaucracy focus retention/indicators, map city focus and right-stick center-reticle interaction, top-layer reticle rendering, and consistent Reset / Purchase / Pass button language and hotkeys across all phases.

---

## Root Cause Audit

- **Popup windows (`ConfirmationDialog` / `AcceptDialog` / subwindows) lack the focus indicator**:
  - `FocusManager` (`script/instance/ui/focus_manager.gd`) creates `_focus_layer` (`CanvasLayer` layer `100`) on the main root viewport and `_update_focus_overlay()` only inspects `get_viewport().gui_get_focus_owner()`.
  - In Godot 4, `ConfirmationDialog` (e.g., `DeleteConfirmDialog` in `script/scene/game/main_menu.gd:261`) is a `Window` subclass with its own `Viewport`. Its OK/Cancel buttons call `VW.Chrome.attach_focus_ring()` (which replaces the native `focus` stylebox with `StyleBoxEmpty`), while `get_viewport().gui_get_focus_owner()` returns `null` and the main viewport's `_FocusOverlayLayer` does not draw inside subwindows.
- **Moving down from the Plant Market tab selects the rightmost plant instead of the leftmost plant**:
  - In `script/instance/ui/focus_manager.gd:369`, `_find_spatial_target()` overrides `effective_global_rect(source_control)` with `get_control_screen_rect(source_control)` whenever `source_control is TabBar`.
  - That measures from the center of the full-width `TabBar` (`x ~ 960`) instead of the active tab's rect (`effective_global_rect(tab_bar)`, around `x ~ 150` for the "Plant Market" tab). Because Actual Market sits on the left half of the screen (`x ~ 0..940`), the rightmost Actual Market plant is closest to `x = 960`.
- **Bureaucracy tab drops focus and/or hides the focus indicator on Reset**:
  - In `script/instance/ui/bureaucracy_panel.gd:582-588`, `_on_plant_toggled()` calls `_rebuild_view()` -> `_rebuild_plants()`, which calls `child.queue_free()` on every `OwnedPlantCard` without removing them immediately or restoring focus to the rebuilt plant card button. Similarly, `_on_clear_pressed()` disables `_clear_button` while it still holds focus without moving focus to a valid control.
  - In `script/instance/ui/focus_manager.gd:174-180`, pressing keyboard directional keys (`KEY_UP`/`KEY_DOWN`/`KEY_LEFT`/`KEY_RIGHT`) after a mouse click leaves `_gamepad_active == false`, so `_update_focus_overlay()` keeps `_focus_overlay.visible = false` even though focus moved.
  - Inside `BureaucracyPanel`'s `ScrollContainer` (`root_scroll`), `cart_row` is an `HFlowContainer` whose buttons must report valid non-zero screen rects and trigger `_update_focus_overlay()` cleanly after `follow_focus` scrolling.
- **Map city plaques are focus-enabled and right-stick panning does not use a center-locked reticle**:
  - `script/instance/ui/map_board_view.gd:344` sets `hit_button.focus_mode = Control.FOCUS_ALL if is_buildable else Control.FOCUS_NONE`, and `script/instance/ui/map_canvas_view.gd:207` creates `VW.Chrome.invisible_button()` with default `FOCUS_ALL` (affecting `client_map_view.gd` too). Cities on the map should never be focusable via UI focus traversal; players either navigate the City List / Cart Bar via focus, or manipulate the map directly via mouse/touch or the right analog stick.
  - `map_board_view.gd:176-220` pans `_camera_offset` with the right stick, which moves `_cursor_world_pos` off-screen with the map instead of keeping the reticle centered over the visible map area. Moving the right stick also leaves UI focus on whatever button was previously focused, so pressing `confirm_action` triggers that UI button instead of selecting the city under the reticle.
- **Map target symbol renders behind city plaques**:
  - `map_board_view.gd:222-233` draws the reticle in `MapBoardView._draw()`. In Godot, a parent Control's `_draw()` renders behind all child nodes (`_canvas` and its city plaques), so city plaques completely obscure the reticle when traversing the City List.
- **Inconsistent Reset / Purchase / Pass labels and incomplete/conflicting hotkeys**:
  - Pass buttons currently use five different labels: `"Pass Phase 2"`, `"Pass Bid"`, `"Pass"`, `"Done Buying"`, and `"Done Building"`.
  - `project.godot` and `script/singleton/settings.gd` have no `reset_action` at all (neither keyboard nor gamepad), and `quick_bid` has no default keyboard binding.
  - `settings.gd:196` binds `pass_action` (`JOY_BUTTON_B`) onto `ui_cancel`, while gameplay panels check `event.is_action_pressed("pass_action") and not event.is_action_pressed("ui_cancel")`, making `B` on a gamepad never trigger `pass_action`. `MapBoardView` does not handle `quick_bid`, `reset_action`, or `pass_action` hotkeys at all.

## Critical Godot 4 & Repo Rules (Apply Across All Items)

- **Repo coding standards (`tools/validate_repo.py`)**: Never use single-character variable names or loop indices (use `ii` or descriptive names like `child_index`), never abbreviate variable names (use `rectangle`, `direction`, `transform`, `button`), and do not add comments to new or updated code.
- **Subwindow Viewports**: A `Window` (including `ConfirmationDialog`) is a separate `Viewport`. Its `gui_get_focus_owner()` is independent of the main root viewport, and overlays meant to render on top of it must live inside that `Window`.
- **Test runner**: Always run automated tests via `python3 testing/run_tests.py` and repo validation via `python3 tools/validate_repo.py`.

---

## Checklist

- [x] **Render the focus indicator inside popup `Window` dialogs**
  - *Requirement*:
    - Update `script/instance/ui/focus_manager.gd` so that whenever a visible subwindow (`Window` descendant of `get_tree().root`, such as `ConfirmationDialog` / `DeleteConfirmDialog`) owns focus on a valid `Control` (`subwindow.gui_get_focus_owner()`), the animated swirl focus indicator renders on top of that focused control inside the subwindow.
    - Keep the main viewport `_focus_overlay` hidden while a subwindow focus overlay is active, and hide/clean up the subwindow overlay automatically when the subwindow closes, hides, or exits the tree.
    - Ensure gamepad or keyboard navigation inside a subwindow activates the focus indicator (`set_gamepad_active(true)`) so opening `DeleteConfirmDialog` (or any `ConfirmationDialog`) with a gamepad or keyboard immediately shows the focus indicator on its focused button (`Cancel` / `Delete`).
    - Do not interfere with `PopupMenu` (`OptionButton` dropdowns), which already highlight items natively via the `PopupMenu` theme hover stylebox and do not focus a child `Control`.
  - *Implementation Suggestions*:
    - Add `_find_focused_subwindow()` in `FocusManager` that recursively searches `get_tree().root` for a visible child `Window` (`node != root_window and node is Window and node.visible`) whose `gui_get_focus_owner()` is a valid visible `Control`.
    - Create a helper `_ensure_subwindow_overlay(target_window)` that attaches a lightweight `CanvasLayer` (`layer = 100`) + `ColorRect` sharing `_focus_swirl_material` to `target_window` (cleaning up any previous subwindow overlay if `target_window` changes, and connecting `tree_exited` / `visibility_changed`).
    - In `_update_focus_overlay()`, check `_find_focused_subwindow()` first. If found, hide `_focus_overlay`, compute `effective_global_rect(subwindow_focus_owner)` in the subwindow's canvas coordinates, and position/show the subwindow overlay. Otherwise, hide the subwindow overlay and run the normal main-viewport overlay logic.
    - Connect `window_input` on active subwindows (one-time per window instance) so joypad button/axis or navigation key events inside a dialog also call `set_gamepad_active(true)` and mouse/touch clicks call `set_gamepad_active(false)`.
  - *Test*: Launch `./debug.sh`, create or have a saved match on `MAIN_MENU`, navigate to its Delete button with a gamepad or keyboard, and open `DeleteConfirmDialog`. Confirm the swirl focus indicator is visibly rendered around the focused dialog button and moves cleanly between `Cancel` and `Delete` with Left/Right. Verify the indicator returns cleanly to `MAIN_MENU` after closing the dialog.

- [x] **Fix `TabBar` downward spatial navigation so Plant Market focuses the leftmost plant**
  - *Requirement*:
    - Update `script/instance/ui/focus_manager.gd:_find_spatial_target()` so that when `source_control is TabBar`, `source_rect` uses `effective_global_rect(source_control)` (the currently selected tab's screen rect) rather than `get_control_screen_rect(source_control)` (the full width of the `TabBar`).
    - Keep `target_rect = get_control_screen_rect(candidate)` when `candidate is TabBar` so pressing `ui_up` from any column below the tab strip (left, center, or right) still smoothly returns focus to the `TabBar`.
    - Verify that pressing `ui_down` from the `Plant Market` tab on `HOST_BOARD` focuses the leftmost focusable plant card in `Actual Market`, and pressing `ui_down` from the other tabs (`Map`, `Resource Market`, `Bureaucracy`, `Rules & Log`) and in `SETTINGS_MENU` lands on the visually expected top-left / aligned control below the active tab.
  - *Implementation Suggestions*:
    - Change line 369 of `script/instance/ui/focus_manager.gd` from:
      `var source_rect = get_control_screen_rect(source_control) if source_control is TabBar else effective_global_rect(source_control)`
      to:
      `var source_rect = effective_global_rect(source_control)`
    - Keep line 377 (`var target_rect = get_control_screen_rect(candidate) if candidate is TabBar else effective_global_rect(candidate)`) as-is so upward navigation into a `TabBar` from rightmost controls is never rejected by the anti-drift cone.
    - Verify edge cases where the active tab is slightly to the left of the leftmost plant card (e.g., if `Actual Market` is centered on a wide screen): ensure the leftmost plant card wins by `primary_gap` + `secondary_gap` / `secondary_center_delta` without being rejected by the anti-drift cone.
  - *Test*: Launch `./debug.sh`, enter a match (`HOST_BOARD`), focus the `Plant Market` tab on the `TabBar`, and press `ui_down`. Verify focus lands on the leftmost plant card in Actual Market. Press `ui_right` across the cards, then `ui_up` from both the leftmost and rightmost cards and verify focus returns cleanly to the `TabBar`.

- [x] **Fix Bureaucracy tab focus retention and focus indicator on Reset and Power**
  - *Requirement*:
    - In `script/instance/ui/bureaucracy_panel.gd`:
      - In `_rebuild_plants()`, call `_plants_grid.remove_child(child)` before `child.queue_free()` so stale cards never linger in the scene tree during the same frame.
      - In `_on_plant_toggled(plant_number)`, restore focus to the rebuilt `_plant_buttons[int(plant_number)]` (or `ensure_valid_focus(self, _pass_button)` if it became disabled) so selecting/deselecting a power plant card never drops `gui_get_focus_owner()` to `null`.
      - In `_on_clear_pressed()`, after `_rebuild_view()` disables `_clear_button` and `_power_button`, move focus cleanly via `focus_default_control()` (first plant card or `_pass_button`) so focus is never stranded on a disabled Reset button.
      - Verify `_clear_button` (Reset), `_power_button` (Power), and `_pass_button` (Pass) all remain inside `cart_row` with valid screen geometry and visible focus indicators when focused via `ui_down` from the power plant cards and `ui_left`/`ui_right` across the cart buttons.
    - In `script/instance/ui/focus_manager.gd`:
      - When directional UI navigation (`ui_left`, `ui_right`, `ui_up`, `ui_down`) or `KEY_TAB` is pressed on the keyboard (outside an editing `LineEdit`/`TextEdit`), call `set_gamepad_active(true)` so the focus indicator is always visible during keyboard navigation as well as gamepad navigation.
      - Audit `_update_focus_overlay()` to guarantee the overlay updates immediately after `ScrollContainer` `follow_focus` scrolling and layout updates on `BureaucracyPanel` (including `_clear_button`).
  - *Implementation Suggestions*:
    - Check whether `cart_row` in `bureaucracy_panel.gd:103` (`HFlowContainer`) wraps `_clear_button` awkwardly due to `_cart_summary_label` having `SIZE_EXPAND_FILL`. If `_cart_summary_label` causes layout instability in `HFlowContainer`, switch `cart_row` to an `HBoxContainer` (with `_cart_summary_label.clip_text = true` or `autowrap_mode`) or keep the three buttons in a dedicated `HBoxContainer` on the right so Reset, Power, and Pass always stay cleanly aligned horizontally with stable rects.
    - Remove the duplicate `VW.Chrome.attach_focus_ring(...)` calls on `_clear_button`, `_power_button`, and `_pass_button` (already attached by `VW.Chrome.styled_button()`).
    - Also apply the same focus-restoration fix in `script/instance/ui/client_dashboard_view.gd` when toggling Phase 5 plants if needed.
  - *Test*: Launch `./debug.sh`, advance to Phase 5 (`Bureaucracy` tab), select a power plant card (confirm focus stays on that card with a visible focus ring), press `ui_down` (confirm focus lands on `Reset` with a clearly visible focus indicator), press `ui_right` (confirm focus moves to `Power` with a visible focus indicator), press `ui_right` again (confirm focus moves to `Pass`), and trigger `Reset` (confirm focus cleanly returns to the first plant card or `Pass`).

- [x] **Disable UI focus on map city plaques across host and client map views**
  - *Requirement*:
    - Map city plaques must never be focusable via keyboard/gamepad UI focus traversal. Players select cities either by focusing items in the left City List, or by manipulating the map with the mouse/touch or right analog stick.
    - Set `hit_button.focus_mode = Control.FOCUS_NONE` unconditionally in:
      - `script/instance/ui/map_canvas_view.gd:_create_city_plaque()`
      - `script/instance/ui/map_board_view.gd:_rebuild_nodes()`
      - `script/instance/ui/client_map_view.gd:_rebuild_cities()`
    - Remove the `was_on_plaque` focus-restoration branch from `map_board_view.gd:_toggle_stage_city()`.
    - Preserve full mouse/touch click (`pressed`), hover (`mouse_entered`), and pointing-hand cursor behavior on buildable city plaques.
  - *Implementation Suggestions*:
    - Verify in `map_board_view.gd:_rebuild_nodes()` that `hit_button.focus_entered` is no longer needed (keep `hit_button.mouse_entered.connect(_on_city_focused.bind(city_id))` and `hit_button.pressed`).
    - Confirm that pressing `ui_right` from the left City List on the Map tab does not jump onto map city plaques (it either stays in the City List or moves spatially to the bottom Cart Bar if aligned, never focusing any map plaque).
    - Update any existing test in `testing/suites/gamepad_focus_tests.gd` or `testing/suites/focus_manager_tests.gd` that previously expected map city plaques to be focusable.
  - *Test*: Open the Map tab on `HOST_BOARD` during Phase 4 (Building) with a gamepad. Navigate through the left City List and Cart Bar with D-pad/left stick and verify focus never enters any city plaque on the map. Click a buildable city plaque directly with the mouse and verify it still stages/unstages normally.

- [x] **Rework Map tab right-stick panning with a center-locked target reticle and normal left-stick/arrow focus**
  - *Requirement*:
    - On `MapBoardView` (`script/instance/ui/map_board_view.gd`):
      - **Right analog stick** (`JOY_AXIS_RIGHT_X`, `JOY_AXIS_RIGHT_Y` beyond deadzone `0.2`):
        - Pans the map (`_camera_offset`) smoothly.
        - Enters center-reticle mode (`_map_reticle_active = true`) and releases focus from any currently focused UI button (`focus_owner.release_focus()`), so no UI button is focused while moving the map with the right stick.
        - Keeps the target reticle locked at the **center of the visible map area** (horizontally centered between the right edge of `_city_list_panel` and `size.x`; vertically centered between `0` and the top of `_cart_bar` when visible, else `size.y`).
        - Continuously updates `_cursor_world_pos` from that center screen position (`(map_center_screen - _camera_offset) / _camera_zoom`) and updates `_hovered_city_id` (plus `_tooltip_label`) to whichever city is currently underneath the center reticle.
      - **Select / Confirm action while in center-reticle mode** (`_map_reticle_active == true` and `gui_get_focus_owner() == null`):
        - Pressing `confirm_action` (or `ui_accept`) toggles/stages `_hovered_city_id` if that city is buildable, keeps `_map_reticle_active = true` with no UI button focused, and consumes the input.
      - **Left analog stick and directional arrows / D-pad** (`ui_left`, `ui_right`, `ui_up`, `ui_down`):
        - Always drive normal UI focus via `FocusManager` (exiting `_map_reticle_active = false`).
        - Remove the old `reticle_mode` left-stick cursor movement and `pan_*` D-pad map-panning branches from `map_board_view.gd:_process()` so left stick and arrows never conflict with UI focus navigation. (Keep keyboard WASD `pan_*` panning working if desired when not conflicting with `ui_*`, or ensure `pan_*` only responds to non-`ui_*` keys.)
        - When `FocusManager` receives a directional input (`ui_left`/`ui_right`/`ui_up`/`ui_down`) while `focus_owner == null` (because the user was in `_map_reticle_active`), `FocusManager` restores UI focus cleanly (e.g., to `_last_valid_focus_owner` or the City List / Cart Bar) and `MapBoardView` exits `_map_reticle_active`.
      - **City List focus**:
        - When a button in the left City List gains focus (`_on_city_list_button_focused(city_id)`), set `_map_reticle_active = false`, place `_cursor_world_pos = city_object.position`, set `_hovered_city_id = city_id`, pan the map if the city is outside the visible map area, and redraw the reticle on that city.
  - *Implementation Suggestions*:
    - Add a helper `_get_visible_map_center()` in `map_board_view.gd` that returns `Vector2((map_left + size.x) * 0.5, map_bottom * 0.5)`.
    - Add a helper `_get_reticle_screen_position()` that returns `_get_visible_map_center()` when `_map_reticle_active` is true, or `_cursor_world_pos * _camera_zoom + _camera_offset` when tracking a focused City List item.
    - When `gui_focus_changed` fires with a non-null focused control (or in `_on_city_list_button_focused`), set `_map_reticle_active = false`.
    - Check `_unhandled_input(event)` (or `_input(event)` when `is_visible_in_tree()`) for `confirm_action` / `ui_accept` when `_map_reticle_active` is true and `get_viewport().gui_get_focus_owner() == null`, so pressing A/Space selects the city under the center reticle without triggering `FocusManager` or any UI button.
    - Update `FocusManager._input()` so right-stick axis motion (`JOY_AXIS_RIGHT_X`, `JOY_AXIS_RIGHT_Y`) does NOT re-grab focus onto a UI button while `MapBoardView` is in reticle mode.
  - *Test*: On `HOST_BOARD` Phase 4 (Map tab) with a gamepad:
    1. Focus a city in the left City List -> verify the target reticle highlights that city on the map.
    2. Move the right analog stick -> verify UI focus clears (no focus ring on any UI button), the map pans smoothly, the target reticle stays locked at the center of the visible map area, and passing a city underneath updates the tooltip and turns the reticle green.
    3. Press A (`confirm_action`) while a buildable city is under the center reticle -> verify that city is staged/unstaged in the Build Cart and no UI button steals focus.
    4. Press the left stick or D-pad -> verify UI focus immediately resumes normally on the City List / Cart Bar / TabBar.

- [x] **Draw the map target reticle on the top layer above city plaques**
  - *Requirement*:
    - Move reticle rendering out of `MapBoardView._draw()` (which renders behind child nodes) into a dedicated top-layer overlay `Control` (`_reticle_overlay`) so the target symbol is always drawn **on top of** all map edges, connection badges, and city plaques.
    - Make the reticle visually unmistakable both when traversing the left City List and when panning with the right stick:
      - Render a dark contrast outline beneath the bright reticle ring and crosshairs so it stands out sharply over dark city plaques and bright borders alike.
      - Size the reticle so it clearly frames or brackets the city plaque (`radius ~ 26..30px` or outer ring + crosshairs + subtle pulsing/highlight when over a buildable city).
    - Add the same top-layer target reticle to `ClientMapView` (`script/instance/ui/client_map_view.gd`) when focusing/selecting cities from the client City List so host and client map views have matching visual clarity.
  - *Implementation Suggestions*:
    - Create a small inner class `_MapReticleOverlay extends Control` (or shared helper in `map_canvas_view.gd`) with `mouse_filter = Control.MOUSE_FILTER_IGNORE`, `set_anchors_preset(Control.PRESET_FULL_RECT)`, and `z_index = 20`.
    - Add `_reticle_overlay` as a child of `MapBoardView` (after `_canvas`, and positioned so it renders above `_canvas` and all city plaques; keep `_city_list_panel` and `_cart_bar` readable or clip reticle drawing to the visible map rect so it never draws over the City List or Cart Bar).
    - Trigger `_reticle_overlay.queue_redraw()` inside `_apply_transform()`, `_on_city_list_button_focused()`, `_update_hovered_city_from_cursor()`, and `set_state()`.
  - *Test*: Open the Map tab on `HOST_BOARD` (and `CLIENT_SCREEN`). Traverse the left City List with Up/Down and pan with the right stick. Verify the target symbol is drawn cleanly ON TOP of the city plaques, making the highlighted city immediately obvious at a glance.

- [x] **Standardize Reset, Purchase, and Pass button language and bind consistent keyboard/gamepad hotkeys**
  - *Requirement*:
    - **Unified button language** across all gameplay panels (`PlantMarketPanel`, `ResourceMarketPanel`, `MapBoardView`, `ClientMapView`, `BureaucracyPanel`, `ClientDashboardView`):
      - **Reset / Clear action**: always labeled `"Reset"` (rename the Client Map camera zoom reset button in `client_map_view.gd:47` to `"Fit View"` so it is not confused with cart Reset).
      - **Pass action**: always labeled `"Pass"` everywhere (replace `"Pass Phase 2"` in `plant_market_panel.gd:174`, `"Done Building"` in `map_board_view.gd:58` and `client_map_view.gd:103` and `client_dashboard_view.gd:526`, `"Done Buying"` in `client_dashboard_view.gd:516`, and `"Pass Bid"` in `client_dashboard_view.gd:478`).
      - **Purchase / Commit action**: `"Purchase"` on `ResourceMarketPanel`, `MapBoardView`, and `ClientMapView`, `"Bid"` on `PlantMarketPanel` auction commit, and `"Power"` on `BureaucracyPanel` and `ClientDashboardView` Phase 5, all sharing the same commit hotkey and consistent button order (`Reset`, `Purchase`/`Bid`/`Power`, `Pass`).
    - **Consistent keyboard & gamepad hotkeys for all three action types**:
      - Add `reset_action` to `project.godot` `[input]`, `script/singleton/settings.gd` (`DEFAULT_KEYBINDS`, `DEFAULT_GAMEPAD_BINDS`, `get_all_bindable_actions()`), and `script/scene/test/input_test.gd`.
      - Add a default keyboard binding for `quick_bid` (Purchase / Commit) in `script/singleton/settings.gd`:
        - Purchase / Commit (`quick_bid`): Keyboard `KEY_C` (or `KEY_B`), Gamepad `JOY_BUTTON_X`
        - Reset (`reset_action`): Keyboard `KEY_R`, Gamepad `JOY_BUTTON_Y`
        - Pass (`pass_action`): Keyboard `KEY_P`, Gamepad `JOY_BUTTON_B`
      - **Fix the `pass_action` vs `ui_cancel` gamepad conflict**:
        - Ensure pressing `JOY_BUTTON_B` on a gamepad actually triggers `pass_action` on active gameplay tabs (`PlantMarketPanel`, `ResourceMarketPanel`, `MapBoardView`, `BureaucracyPanel`), rather than being blocked by `and not event.is_action_pressed("ui_cancel")` or stolen by `host_board.gd:245`.
        - Keep `ui_cancel` (`Escape` / `JOY_BUTTON_B`) working normally to close modals (`RulesReferenceModal`, `DeleteConfirmDialog`), exit `LineEdit` editing, and navigate back in menus (`SettingsMenu`, `MatchSetup`).
      - Wire all three hotkeys (`quick_bid`, `reset_action`, `pass_action`) consistently in `_unhandled_input` across:
        - `script/instance/ui/plant_market_panel.gd` (Auction: `quick_bid` commits bid, `reset_action` resets ante, `pass_action` passes auction; Nomination in Round 2+: `pass_action` passes Phase 2)
        - `script/instance/ui/resource_market_panel.gd` (`quick_bid` purchases cart, `reset_action` resets cart, `pass_action` passes Phase 3)
        - `script/instance/ui/map_board_view.gd` (`quick_bid` purchases staged cities, `reset_action` resets cart, `pass_action` passes Phase 4)
        - `script/instance/ui/bureaucracy_panel.gd` (`quick_bid` powers selected plants, `reset_action` resets selection, `pass_action` passes Phase 5)
      - **Display hotkey hints on the buttons**:
        - Add a helper in `script/singleton/chrome.gd` (e.g., `bind_action_hotkey_label(button, base_label, action_name)`) that formats button text with the active input-mode hotkey (e.g., `"Reset [R]"` / `"Reset [Y]"`, `"Purchase [C]"` / `"Purchase [X]"`, `"Pass [P]"` / `"Pass [B]"`) and refreshes automatically when `VW.Chrome.input_mode_changed` fires.
        - Ensure Settings -> Input tab displays clear command names for `quick_bid`, `reset_action`, and `pass_action` and allows rebinding both keyboard and gamepad bindings.
  - *Implementation Suggestions*:
    - In `script/scene/game/host_board.gd:245-268`, only use `ui_cancel` to jump focus to `TabBar` on `KEY_ESCAPE` (or when no gameplay pass action is available), and remove the `and not event.is_action_pressed("ui_cancel")` guard from gameplay `pass_action` handlers while guarding with `not event.is_echo()` and checking that no modal focus scope or editing `LineEdit` is active.
    - Guard `reset_action`, `quick_bid`, and `pass_action` in every panel so they only fire when `is_visible_in_tree()`, the corresponding button is valid/visible/enabled, and no `LineEdit`/`TextEdit` is currently editing.
    - Ensure buttons with hotkey suffixes (`"Purchase [X]"`, `"Reset [Y]"`, `"Pass [B]"`) have enough `custom_minimum_size` width so text never clips.
  - *Test*: Launch `./debug.sh` and play through Phases 2, 3, 4, and 5 using both keyboard and gamepad. Verify every phase displays consistent `Reset`, `Purchase`/`Bid`/`Power`, and `Pass` labels with live `[Key]` / `[Button]` hints that swap automatically when switching between mouse/keyboard and gamepad. Verify pressing `R`/`Y` resets staged selections, `C`/`X` commits/purchases, and `P`/`B` passes in every phase, while `B`/`Esc` still closes `RulesReferenceModal` and `DeleteConfirmDialog`.

- [x] **Add automated headless regression tests for all fixes**
  - *Requirement*:
    - Update `testing/suites/focus_manager_tests.gd`, `testing/suites/gamepad_focus_tests.gd`, and `testing/suites/platform_tests.gd` to cover every fix in this checklist:
      1. **Popup window focus indicator**: Mount `MAIN_MENU`, open `DeleteConfirmDialog`, enable gamepad/keyboard focus mode, wait 2 frames, and assert `FocusManager` creates and shows a visible subwindow focus overlay covering the dialog's focused button, and hides/cleans it up on dialog close.
      2. **Plant Market `TabBar` downward navigation**: Mount `HOST_BOARD` in Phase 2, focus the `Plant Market` tab on `TabBar`, dispatch `ui_down`, and assert focus lands on the leftmost Actual Market plant card (not the rightmost).
      3. **Bureaucracy focus retention & indicator**: Mount `HOST_BOARD` in Phase 5 with a fuelable plant, focus and toggle the plant card, assert focus remains on the rebuilt plant card with `_focus_overlay.visible == true`; dispatch `ui_down` and assert focus lands on `_clear_button` (Reset) with `_focus_overlay.visible == true` covering `_clear_button`; dispatch `ui_right` and assert focus lands on `_power_button` (Power) with `_focus_overlay.visible == true`; press `_clear_button` and assert focus moves cleanly to a valid focusable control.
      4. **Map city plaques non-focusable & top-layer reticle**: Assert all `_city_buttons` on `MapBoardView` and `ClientMapView` have `focus_mode == Control.FOCUS_NONE`; assert `_reticle_overlay` exists above `_canvas` (higher child index / `z_index`) and updates when focusing a City List entry; assert right-stick reticle mode clears UI focus, centers the reticle on the visible map area, selects the city underneath on `confirm_action`, and returns to normal UI focus on directional input.
      5. **Unified button labels & hotkeys**: Assert `reset_action` and `quick_bid` and `pass_action` have both keyboard and gamepad default bindings in `VW.Settings` / `InputMap`; assert standardized button labels (`Reset`, `Pass`, `Purchase`/`Bid`/`Power`) and verify triggering `reset_action`, `quick_bid`, and `pass_action` (including gamepad `JOY_BUTTON_B` for `pass_action`) works across `PlantMarketPanel`, `ResourceMarketPanel`, `MapBoardView`, and `BureaucracyPanel`.
    - Verify `script/singleton/scenes.gd` `FIRST_SCENE` points to `MAIN_MENU`.
  - *Implementation Suggestions*:
    - Keep `testing/suites/ui_tests.gd` and `testing/suites/gamepad_focus_tests.gd` in sync with any renamed button text (`"Pass"`, `"Reset"`, `"Purchase"`).
    - Wait 2 process frames after mounting scenes or triggering layout rebuilds before asserting screen rects and `_focus_overlay` visibility/bounds.
  - *Test*: Run `python3 testing/run_tests.py` and `python3 tools/validate_repo.py` and confirm both exit `0` with all suites passing.
