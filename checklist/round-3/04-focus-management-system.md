# 04 - Systematic Spatial Focus & Pointer Sync

Systematic rework of focus management across Watt Web so that all focus behavior is governed by a single centralized system rather than per-scene patches, enforcing two global rules:

1. **Pointer / Touch to Gamepad Focus Sync (Rule 1)**: Clicking or touching any focusable UI element makes it the current focused element for subsequent gamepad navigation.
2. **Position-Based Spatial Navigation (Rule 2)**: Directional focus movement (`ui_left`, `ui_right`, `ui_up`, `ui_down`) resolves targets strictly by 2D virtual-screen geometry and distance in the requested direction, never by scene-tree traversal order or upward/downward drift when moving horizontally.

---

## Architecture Audit & Root Causes

- **Godot's default focus solver mixes geometry with tree traversal**: When no explicit `focus_neighbor_*` is set, Godot 4 falls back to tree-order traversal (`find_next_valid_focus`) and wide-angle heuristics. Moving right from the rightmost control in a row can jump upward or downward into another container or row.
- **Brittle case-by-case patches exist across scenes**: `settings_menu.gd` (`_wire_focus_neighbors()` and `_tab_bar.gui_input`), `plant_market_panel.gd` (`focus_neighbor_left`/`right` loops), `host_board.gd` (`tab_bar.gui_input`), `player_summary_strip.gd` (`tab_bar.gui_input`), and `rules_reference_modal.gd` (manual `gui_focus_changed` trap) each patch around Godot's default solver individually.
- **Pointer and touch clicks do not reliably anchor gamepad focus**:
  - `VW.Chrome._input()` (`script/singleton/chrome.gd`) flips `_gamepad_active = false` on `InputEventMouseButton` and does not handle `InputEventScreenTouch`.
  - Clicking composite controls, controls with `MOUSE_FILTER_PASS` inside `ScrollContainer`s, or touch targets does not guarantee `gui_get_focus_owner()` updates before `pressed` handlers run (which can rebuild/free controls).
  - Clicking a `TabBar` tab in `host_board.gd` triggers `_on_tab_changed()`, which currently steals focus away from `TabBar` even on direct pointer clicks (unlike `settings_menu.gd`).
- **Modularity**: `script/singleton/chrome.gd` is already at 400 lines. Focus management should be extracted into a dedicated module (`script/instance/ui/focus_manager.gd`) owned by `VW.Chrome` so `chrome.gd` stays focused on styling and widget factories.

## Critical Godot 4 Implementation Gotchas (Apply Across All Items)

- **Internal `TabBar` children**: In Godot 4, `TabContainer.get_tab_bar()` is an internal child and is NOT returned by `node.get_children()`. Any tree walker (both candidate collection and pointer hit-testing) MUST explicitly visit `node.get_tab_bar()` whenever `node is TabContainer and node.tabs_visible`.
- **Viewport coordinate space**: Always compute a control's screen-space `Rect2` using canvas transform so 4K scaling and `CanvasLayer`s match `event.position`:
  - `var canvas_transform = control.get_global_transform_with_canvas()`
  - `var screen_rect = Rect2(canvas_transform * Vector2.ZERO, control.size * canvas_transform.get_scale())`
  - For `TabBar`, use `var tab_rect = tab_bar.get_tab_rect(tab_bar.current_tab)` and `Rect2(canvas_transform * tab_rect.position, tab_rect.size * canvas_transform.get_scale())`.
- **Pointer focus ordering with `LineEdit`**: On mouse/touch press, ALWAYS call `set_gamepad_active(false)` BEFORE calling `target.grab_focus()`. Otherwise `enable_immediate_line_edit()` sees `_gamepad_active == true` inside `focus_entered` and immediately calls `unedit()`.
- **Repo coding rules (`tools/validate_repo.py`)**: Never use single-character variable names or loop indices (use `ii` or descriptive names like `child_index`), and do not abbreviate variable names (use `direction`, `rectangle`, `candidate`, `transform`).

---

## Checklist

- [x] **Extract a centralized `FocusManager` module owned by `VW.Chrome`**
  - *Requirement*:
    - Create `script/instance/ui/focus_manager.gd` (extending `Node`) and instantiate it as a child of `VW.Chrome` during `VW.Chrome._ready()`.
    - Move focus-tracking state (`_gamepad_active`, `_focus_layer`, `_focus_overlay`, `_focus_swirl_material`, `_last_valid_focus_owner`), focusability predicates (`is_control_focusable`, `find_first_focusable`, `focus_first_valid`, `ensure_valid_focus`), modal focus-scope stack (`push_focus_scope`, `pop_focus_scope`, `get_active_scope`), and the focus swirl overlay update into `FocusManager`.
    - Keep thin forwarding methods on `VW.Chrome` (`is_gamepad_active`, `set_gamepad_active`, `is_control_focusable`, `find_first_focusable`, `focus_first_valid`, `ensure_valid_focus`, `push_focus_scope`, `pop_focus_scope`, `get_focus_manager`) and re-emit `VW.Chrome.input_mode_changed` so all existing callers continue working unchanged.
    - Connect to `get_viewport().gui_focus_changed` inside `FocusManager._ready()` to track `_last_valid_focus_owner`.
  - *Implementation Suggestions*:
    - Set `process_mode = Node.PROCESS_MODE_ALWAYS` on `FocusManager`.
    - Move `_input(event)` from `script/singleton/chrome.gd` into `FocusManager._input(event)` so all input-mode switching, pointer focus sync, and spatial navigation live in one `_input` handler in deterministic order.
    - Verify `script/singleton/chrome.gd` drops well below 400 lines after extraction.
  - *Test*: Run `python3 testing/run_tests.py` and `python3 tools/validate_repo.py` and verify both exit `0` with zero regressions.

- [x] **Implement systematic mouse-click and touch-to-focus synchronization (Rule 1)**
  - *Requirement*:
    - In `FocusManager._input(event)`, handle left mouse presses (`event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT`) and touch presses (`event is InputEventScreenTouch and event.pressed`).
    - First call `set_gamepad_active(false)`.
    - Next, hit-test `event.position` within the active focus scope to find the deepest visible `Control` at that point, walk up its ancestors to the first control satisfying `is_control_focusable(control)`, and synchronously call `control.grab_focus()` if it is not already focused.
    - Do NOT call `get_viewport().set_input_as_handled()` on pointer/touch presses, so normal button clicks, drag-scrolling, slider dragging, `OptionButton` popups, and `LineEdit` caret placement continue working identically.
    - If a click or touch lands on non-focusable background space, do NOT release or clear focus; keep the current valid focus owner (or restore `_last_valid_focus_owner` if valid) so pressing a gamepad direction next still has a valid anchor.
    - Ensure clicking a `TabBar` tab keeps focus on the `TabBar`: update `script/scene/game/host_board.gd:_on_tab_changed()` so it does NOT steal focus when `focus_owner == tab_bar` and `_switching_tab_via_shoulder == false` (matching `settings_menu.gd:329`).
  - *Implementation Suggestions*:
    - Implement `_find_focusable_at_position(root_node, screen_position)`:
      1. Skip if `not is_instance_valid(root_node)`. If `root_node is CanvasItem and not root_node.visible`, return `null`. If `root_node is CanvasLayer and not root_node.visible`, return `null`.
      2. If `root_node is Control and root_node.clip_contents`: check `effective_global_rect(root_node).has_point(screen_position)`; if false, return `null` (prunes clipped subtrees).
      3. Build an ordered child list: all `root_node.get_children()`, plus `root_node.get_tab_bar()` if `root_node is TabContainer and root_node.tabs_visible`. Iterate in reverse draw order (`child_index` from `size - 1` down to `0`) so frontmost overlapping controls win.
      4. Recurse into each child; if a descendant returns a hit result (`{ hit = true, target = control_or_null }`), propagate it immediately (if `mouse_filter == MOUSE_FILTER_STOP` on a non-focusable backdrop like a modal dimmer, return `{ hit = true, target = null }` so clicks do not pierce behind modals).
      5. When no child hit, check if `root_node is Control` and `root_node.mouse_filter != Control.MOUSE_FILTER_IGNORE` and `effective_global_rect(root_node).has_point(screen_position)`. If so, walk up from `root_node` to find the nearest ancestor (including self) where `is_control_focusable(node)` is true and return `{ hit = true, target = nearest_focusable }`.
    - Skip pointer hit-testing if an `OptionButton` popup or separate `Window` (`ConfirmationDialog`) is currently open and owns focus, so native popup clicks are never interfered with.
  - *Test*: Run `./debug.sh` with both mouse and gamepad connected. Across `MAIN_MENU`, `SETTINGS_MENU`, `MATCH_SETUP`, and `HOST_BOARD` (including `TabBar` tabs, sliders, checkboxes, plant cards, resource rows, and map city buttons), click a focusable element with the mouse, then immediately press a gamepad direction and verify the focus ring appears and moves starting from that exact clicked element. Also verify clicking empty background does not drop focus, and clicking a `LineEdit` enters text editing cleanly.

- [x] **Implement global 2D position-based spatial focus navigation engine (Rule 2)**
  - *Requirement*:
    - In `FocusManager._input(event)`, intercept directional UI actions (`ui_left`, `ui_right`, `ui_up`, `ui_down`) whenever `event.is_action_pressed(action_name, true)` (supporting hold-to-repeat echo) BEFORE Godot's built-in focus traversal runs.
    - Resolve the next focus target strictly by 2D viewport-space geometry within the active focus scope (`get_active_scope()`).
    - Enforce strict directional filtering so horizontal movement never drifts upward or downward into an unrelated row, and vertical movement never drifts sideways into an unrelated column.
    - If no valid candidate lies in the requested direction, keep focus on the current control and call `get_viewport().set_input_as_handled()` (preventing Godot's default tree-traversal fallback from firing).
    - If `gui_get_focus_owner()` is `null` or not focusable when a directional action is pressed, call `ensure_valid_focus(get_active_scope(), _last_valid_focus_owner)` and consume the event.
    - Handle `ScrollContainer` visibility correctly:
      - If a candidate shares the same ancestor `ScrollContainer` as `source_control`, allow it even when currently scrolled outside that `ScrollContainer`'s clip rect (so `follow_focus = true` scrolls it into view).
      - If a candidate is inside a `ScrollContainer` that is NOT an ancestor of `source_control`, require the candidate's rect to intersect that `ScrollContainer`'s visible rect so entering a list from outside lands on a visible item.
      - For any non-`ScrollContainer` ancestor with `clip_contents == true`, require the candidate's rect to intersect that ancestor's rect.
  - *Implementation Suggestions*:
    - Implement `_collect_focusable_candidates(scope_root, source_control)` recursively, remembering to include `node.get_tab_bar()` when `node is TabContainer and node.tabs_visible`, skipping hidden nodes (`not node.visible`), and checking `is_control_focusable(candidate)` plus `rect.size.x > 1.0 and rect.size.y > 1.0`.
    - Implement `_find_spatial_target(source_control, direction, candidates)` with these exact formulas:
      - `source_rect = effective_global_rect(source_control)` (using active tab rect for `TabBar`) and `source_center = source_rect.get_center()`.
      - For each `candidate` (`candidate != source_control`):
        - `target_rect = effective_global_rect(candidate)` and `target_center = target_rect.get_center()`.
        - Horizontal (`direction.x != 0.0`, `axis_sign = sign(direction.x)`):
          - `primary_delta = (target_center.x - source_center.x) * axis_sign`
          - Reject if `primary_delta <= 1.0`.
          - Leading-edge guard: if `axis_sign > 0.0` reject if `target_rect.position.x < source_rect.position.x - 1.0`; if `axis_sign < 0.0` reject if `target_rect.end.x > source_rect.end.x + 1.0`.
          - `primary_gap = max(0.0, target_rect.position.x - source_rect.end.x)` if `axis_sign > 0.0` else `max(0.0, source_rect.position.x - target_rect.end.x)`.
          - `secondary_gap = max(0.0, max(source_rect.position.y - target_rect.end.y, target_rect.position.y - source_rect.end.y))`.
          - `secondary_center_delta = abs(target_center.y - source_center.y)`.
        - Vertical (`direction.y != 0.0`, `axis_sign = sign(direction.y)`): symmetric formulas swapping `x` and `y`.
        - Anti-drift cone filter: if `secondary_gap > 0.0 and secondary_center_delta > primary_delta * 0.85`: reject (`continue`).
        - Band-prioritized distance score:
          - If `secondary_gap <= 0.0`: `score = primary_gap + secondary_center_delta * 0.25`
          - Else: `score = 10000.0 + primary_gap + secondary_gap * 3.0 + secondary_center_delta * 0.25`
        - Pick the candidate with the smallest `score`.
    - After picking `best_candidate`, call `best_candidate.grab_focus()` and `get_viewport().set_input_as_handled()`.
  - *Test*: Open `SETTINGS_MENU`, `MATCH_SETUP`, `HOST_BOARD` (all tabs), and `CLIENT_SCREEN` with a gamepad. Press `ui_right` on the rightmost control of rows and confirm focus stays put instead of jumping upward/downward; navigate across grids, `OwnedPlantCard` pips and cards, `ResourceTrackGrid` rows and cart buttons, and `MapBoardView` city list and cart bar and confirm focus always moves to the spatially closest control in the pressed direction.

- [x] **Handle native interactive control sub-modes and systematic modal focus scoping**
  - *Requirement*:
    - Add `_should_pass_direction_to_control(focus_owner, direction)` in `FocusManager` so controls that legitimately consume directional inputs continue working natively:
      - Open `OptionButton` popup (`focus_owner is OptionButton and focus_owner.get_popup().visible`) or any open modal `Window` (`ConfirmationDialog` / `PopupMenu`): pass directional input through untouched.
      - `LineEdit` or `TextEdit` when `focus_owner.is_editing()` is `true`: pass directional input through for caret movement.
      - `HSlider`, `HScrollBar`, `SpinBox`: pass horizontal (`direction.x != 0.0`) through for value adjustment, while handling vertical (`direction.y != 0.0`) via the spatial solver. (Invert axes for `VSlider` / `VScrollBar`.)
      - `TabBar`: pass `ui_left` through when `focus_owner.current_tab > 0`, and pass `ui_right` through when `focus_owner.current_tab < focus_owner.tab_count - 1`. Handle `ui_up`, `ui_down`, and outward presses at the leftmost/rightmost tab via the spatial solver.
      - `MapBoardView` reticle mode: when `focus_owner` is `null` while `MapBoardView` is visible, do not interfere with right-stick/reticle panning; when focus is on a city plaque, City List button, Cart Bar button, or `TabBar`, let `FocusManager` navigate spatially and ensure `map_board_view.gd` does not simultaneously pan the map when focus is on a focusable UI control.
    - Implement `push_focus_scope(scope_control, restore_focus_control = null)` and `pop_focus_scope(scope_control)` on `FocusManager`:
      - Store a stack of `{ scope = scope_control, restore = restore_focus_control }`.
      - Auto-clean entries when `scope_control` emits `tree_exited` (restoring `restore` if it is still valid and focusable).
      - `get_active_scope()` returns the topmost valid visible scope on the stack, or `get_tree().current_scene` / `get_viewport()` when the stack is empty.
  - *Implementation Suggestions*:
    - Check `focus_owner.get_viewport().gui_is_dragging()` and pass through if true.
    - Update `RulesReferenceModal.open_modal()` (`script/instance/ui/rules_reference_modal.gd`) and `PlayerAutomaWidgets.show_end_game_modal()` (`script/instance/ui/player_automa_widgets.gd`) to call `VW.Chrome.push_focus_scope(modal, previous_focus)` on open and `VW.Chrome.pop_focus_scope(modal)` on close.
    - In `script/instance/ui/map_board_view.gd`, review `reticle_mode` (lines 176-183) so D-pad panning only runs when `focus_owner == null` (not while navigating city plaques, City List, or Cart Bar with D-pad).
  - *Test*: With a gamepad, adjust `HSlider`s in `SETTINGS_MENU` with Left/Right and move off them with Up/Down; open `OptionButton` dropdowns in `MATCH_SETUP` and select items with Up/Down; press A on a `LineEdit` and move the caret with Left/Right; open `RulesReferenceModal` and `DeleteConfirmDialog` and verify directional focus stays trapped inside the modal and restores cleanly on close.

- [x] **Remove obsolete per-scene `focus_neighbor_*` overrides and `TabBar` `ui_down` patches**
  - *Requirement*:
    - Remove all case-by-case focus traversal patches superseded by `FocusManager`:
      - `script/scene/game/settings_menu.gd`: remove `focus_neighbor_top`/`bottom` assignments (lines 257-258, 309-310), `_wire_focus_neighbors()` (lines 314-322, 392), and the manual `_tab_bar.gui_input` `ui_down` handler (lines 360-368).
      - `script/instance/ui/plant_market_panel.gd`: remove the manual `focus_neighbor_left`/`right` loop on Actual Market cards (lines 344-349).
      - `script/scene/game/host_board.gd`: remove the manual `tab_bar.gui_input` `ui_down` handler (lines 159-165).
      - `script/instance/ui/player_summary_strip.gd`: remove the manual `tab_bar.gui_input` `ui_down` handler (lines 40-48).
      - `script/instance/ui/rules_reference_modal.gd`: remove the manual `viewport.gui_focus_changed` focus-trap closure (lines 138-147) now handled by `push_focus_scope`.
    - Audit clickable composite controls (`OwnedPlantCard`, `ResourceTrackGrid`, `PlantMarketPanel`, `BureaucracyPanel`, `MapBoardView`, `ClientDashboardView`) to verify decorative children use `MOUSE_FILTER_IGNORE` and disabled controls set `focus_mode = Control.FOCUS_NONE`.
  - *Implementation Suggestions*:
    - Run `grep -rn "focus_neighbor_" script/` after cleanup and verify zero matches remain.
    - Test `TabBar` -> `ui_down` -> `ui_up` -> `TabBar` in `SETTINGS_MENU`, `HOST_BOARD`, and `PlayerSummaryStrip` to confirm pure spatial navigation transitions cleanly between the active tab and tab body.
  - *Test*: Confirm `grep -rn "focus_neighbor_" script/` returns no matches. Run `python3 testing/run_tests.py` and `python3 tools/validate_repo.py` and verify both exit `0`.

- [x] **Add automated headless regression tests for spatial focus and pointer sync**
  - *Requirement*:
    - Add a dedicated test suite `testing/suites/focus_manager_tests.gd` (registered in `testing/run_tests.gd`) and update `testing/suites/gamepad_focus_tests.gd` to thoroughly test Rule 1 and Rule 2:
      1. **Spatial solver unit tests (synthetic 2D Control layouts)**:
         - Pressing `ui_right` on the rightmost control of Row 2 stays on that control and does NOT jump upward to Row 1 or downward to Row 3.
         - Pressing `ui_left`/`ui_right`/`ui_up`/`ui_down` picks the closest aligned control by screen coordinates even when children are added in reverse or shuffled scene-tree order.
         - A perpendicularly aligned control beats a closer off-axis diagonal control.
         - Off-screen items inside a `ScrollContainer` along the scroll axis remain reachable via `ui_down`/`ui_up`.
         - An active modal scope (`push_focus_scope`) prevents directional navigation from reaching background controls and restores focus on `pop_focus_scope`.
      2. **Rule 1 mouse-click and touch sync tests**:
         - Synthesize `InputEventMouseButton` (left press) and `InputEventScreenTouch` (press) at `effective_global_rect(control).get_center()` via `viewport.push_input(event)` on focusable controls across `MAIN_MENU`, `SETTINGS_MENU`, `MATCH_SETUP`, and `HOST_BOARD` (buttons, sliders, `TabBar` tabs, `ResourceTrackGrid` rows, `OwnedPlantCard` pips/cards). Assert `viewport.gui_get_focus_owner() == control`, then dispatch a gamepad directional action and assert navigation moves from that exact control.
         - Synthesize a mouse click on empty non-focusable background space and assert `gui_get_focus_owner()` is preserved (not `null`).
         - Synthesize a mouse click on a `LineEdit` while `_gamepad_active == true` and assert `line_edit` gains focus and enters editing mode cleanly.
      3. **Rule 2 end-to-end scene tests**:
         - Verify `SETTINGS_MENU` `HSlider` adjusts value on `ui_left`/`ui_right` and moves spatially on `ui_up`/`ui_down`; `TabBar` enters/exits both tabs spatially without `focus_neighbor_*`.
         - Verify `HOST_BOARD` Plant Market, Resource Market, Map, and Bureaucracy tabs navigate cleanly by screen position.
    - Verify `script/singleton/scenes.gd` `FIRST_SCENE` points to `MAIN_MENU`.
  - *Implementation Suggestions*:
    - In test helpers, dispatch input events with `root_node.get_viewport().push_input(event)` only (do not also call `Input.parse_input_event(event)` for the same event, which can double-trigger `_input` and skip two controls at once).
    - Wait 2 process frames (`await _wait_frames(runner, 2)`) after mounting scenes or synthetic containers so Godot finalizes layout rects before reading `get_global_transform_with_canvas()`.
  - *Test*: Run `python3 testing/run_tests.py` and `python3 tools/validate_repo.py` and verify both exit `0` with all new and existing tests passing.
