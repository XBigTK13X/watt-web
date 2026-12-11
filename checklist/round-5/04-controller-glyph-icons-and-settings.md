# 04 - Controller Glyph Icons & Input Icon Style Setting

Replaces bracketed gamepad hotkey placeholders (`[X]`, `[Y]`, `[B]`, `[Back]`, `(L2)`) on buttons throughout the app with controller glyph textures from `asset/pad/`, renders controller glyph icons instead of text on the Input Settings gamepad binding buttons, and adds a persisted controller icon style selector above the bindings defaulting to Steam Controller.

---

## Architecture Audit

- **Controller Glyph Assets (`asset/pad/`)**:
  - Four controller families are present as `128x128` PNGs:
    - `asset/pad/Steam Controller/` (default)
    - `asset/pad/Xbox Series/`
    - `asset/pad/PlayStation Series/`
    - `asset/pad/Nintendo Switch/`
  - `script/singleton/assets.gd:_load_cached_texture()` caches loaded textures in `_named_textures`, using `ResourceLoader.exists()` + `load()` first and falling back to `Image.load_from_file()` when `.import` metadata has not been generated yet.
- **Settings Persistence (`script/singleton/settings.gd`)**:
  - Persists user preferences in `user://watt-web-settings.ini` via `ConfigFile`.
  - `DEFAULT_GAMEPAD_BINDS` and `GAMEPAD_BUTTON_NAMES` define the 15 named `JOY_BUTTON_*` constants (`A`, `B`, `X`, `Y`, `Back`, `Guide`, `Start`, `L3`, `R3`, `LB`, `RB`, `D-Pad Up/Down/Left/Right`).
  - `apply_keybinds()` calls `VW.Chrome.refresh_hotkey_labels()` whenever bindings change.
- **Button Hotkey Hints (`script/singleton/chrome.gd`)**:
  - `bind_action_hotkey_label(button, base_label, action_name)` stores `_hotkey_base_label` and `_hotkey_action_name` in node metadata and registers the button in `_hotkey_buttons`.
  - `format_action_hotkey_label(base_label, action_name)` currently appends `" [" + VW.Settings.gamepad_button_name(button_index) + "]"` when `is_gamepad_active()` is true and `" [" + key_text + "]"` when keyboard/mouse is active.
  - Current call sites of `bind_action_hotkey_label()`:
    - `script/scene/game/host_board.gd` (`_undo_button` -> `undo_action`)
    - `script/instance/ui/plant_market_panel.gd` (`_pass_phase_button`, `_bid_reset_button`, `_bid_commit_button`, `_pass_button`)
    - `script/instance/ui/resource_market_panel.gd` (`_clear_button`, `_purchase_button`, `_pass_button`)
    - `script/instance/ui/map_board_view.gd` (`_reset_cart_button`, `_purchase_button`, `_done_button`)
    - `script/instance/ui/bureaucracy_panel.gd` (`_clear_button`, `_power_button`, `_pass_button`)
  - `script/scene/game/host_board.gd:111` also hardcodes `"Action Log (L2)"` on `_action_log_button` for the `JOY_AXIS_TRIGGER_LEFT` shortcut.
- **Input Binding Screen (`script/scene/game/settings_menu.gd`)**:
  - `_build_input_tab(layout)` creates `bindings_header` followed immediately by `_bindings_grid` (3 columns: `Command`, `Keyboard`, `Gamepad`).
  - `_refresh_binding_buttons()` and `_restore_listening_button_text()` set `_gamepad_buttons[action_name].text = VW.Settings.gamepad_button_name(...)`.
  - `testing/suites/gamepad_focus_tests.gd:92-94` currently expects pressing `ui_up` once from the first Input Settings binding button to return directly to `_tab_bar`; adding a controller icon style control above the bindings will place that control between `_tab_bar` and the first binding row.

## Critical Repo Rules (Apply Across All Items)

- Follow `tools/validate_repo.py`: no single-character variables or loop indices, no abbreviated names, and no comments in new or updated code.
- Always run automated tests via `python3 testing/run_tests.py` and repo validation via `python3 tools/validate_repo.py`.
- Confirm `script/singleton/scenes.gd` `var FIRST_SCENE` points to the appropriate scene for human verification when finished.

---

## Checklist

- [x] **Add controller icon style preference in `settings.gd` and glyph texture lookup in `assets.gd`**
  - *Requirement*:
    - In `script/singleton/settings.gd`:
      - Define the four supported controller icon display styles in order with `"steam"` (`"Steam Controller"`) as the default:
        - `"steam"` -> `"Steam Controller"` (`asset/pad/Steam Controller`)
        - `"xbox"` -> `"Xbox Series"` (`asset/pad/Xbox Series`)
        - `"playstation"` -> `"PlayStation Series"` (`asset/pad/PlayStation Series`)
        - `"switch"` -> `"Nintendo Switch"` (`asset/pad/Nintendo Switch`)
      - Persist the preference in `watt-web-settings.ini` (e.g., section `"gamepad_controls"`, key `"icon_style"`, default `"steam"`).
      - Add helpers `gamepad_icon_style()`, `set_gamepad_icon_style(style_id)`, and `get_gamepad_icon_styles()` (and notify `VW.Chrome.refresh_hotkey_labels()` when changed).
      - Keep `reset_bindings_to_default()` focused on bindings (do not unexpectedly wipe the user's chosen controller icon style unless desired).
    - In `script/singleton/assets.gd`:
      - Add `get_gamepad_button_texture(button_index, style_id = "")` and `get_gamepad_trigger_texture(trigger_side, style_id = "")` (for `"left"` / `"right"` trigger, used by `Action Log`).
      - Map every `JOY_BUTTON_*` constant in `GAMEPAD_BUTTON_NAMES` to its verified PNG in `res://asset/pad/<Folder>/`:
        - **Steam Controller** (`asset/pad/Steam Controller/`):
          - `JOY_BUTTON_A`: `steam_button_color_a.png`
          - `JOY_BUTTON_B`: `steam_button_color_b.png`
          - `JOY_BUTTON_X`: `steam_button_color_x.png`
          - `JOY_BUTTON_Y`: `steam_button_color_y.png`
          - `JOY_BUTTON_BACK`: `steam_button_back_icon.png`
          - `JOY_BUTTON_START`: `steam_button_start_icon.png`
          - `JOY_BUTTON_GUIDE`: `controller_button_quickaccess.png`
          - `JOY_BUTTON_LEFT_SHOULDER`: `steam_lb.png`
          - `JOY_BUTTON_RIGHT_SHOULDER`: `steam_rb.png`
          - `JOY_BUTTON_LEFT_STICK`: `steam_stick_l_press.png`
          - `JOY_BUTTON_RIGHT_STICK`: `steam_pad_center.png`
          - `JOY_BUTTON_DPAD_UP/DOWN/LEFT/RIGHT`: `steam_dpad_up.png` / `steam_dpad_down.png` / `steam_dpad_left.png` / `steam_dpad_right.png`
          - Triggers (`left` / `right`): `steam_lt.png` / `steam_rt.png`
        - **Xbox Series** (`asset/pad/Xbox Series/`):
          - `JOY_BUTTON_A/B/X/Y`: `xbox_button_color_a.png` / `xbox_button_color_b.png` / `xbox_button_color_x.png` / `xbox_button_color_y.png`
          - `JOY_BUTTON_BACK`: `xbox_button_view.png`
          - `JOY_BUTTON_START`: `xbox_button_menu.png`
          - `JOY_BUTTON_GUIDE`: `xbox_guide.png`
          - `JOY_BUTTON_LEFT_SHOULDER` / `RIGHT_SHOULDER`: `xbox_lb.png` / `xbox_rb.png`
          - `JOY_BUTTON_LEFT_STICK` / `RIGHT_STICK`: `xbox_stick_l_press.png` / `xbox_stick_r_press.png`
          - `JOY_BUTTON_DPAD_UP/DOWN/LEFT/RIGHT`: `xbox_dpad_up.png` / `xbox_dpad_down.png` / `xbox_dpad_left.png` / `xbox_dpad_right.png`
          - Triggers (`left` / `right`): `xbox_lt.png` / `xbox_rt.png`
        - **PlayStation Series** (`asset/pad/PlayStation Series/`):
          - `JOY_BUTTON_A/B/X/Y`: `playstation_button_color_cross.png` / `playstation_button_color_circle.png` / `playstation_button_color_square.png` / `playstation_button_color_triangle.png`
          - `JOY_BUTTON_BACK`: `playstation5_button_create.png`
          - `JOY_BUTTON_START`: `playstation5_button_options.png`
          - `JOY_BUTTON_GUIDE`: `playstation_button_analog.png`
          - `JOY_BUTTON_LEFT_SHOULDER` / `RIGHT_SHOULDER`: `playstation_trigger_l1.png` / `playstation_trigger_r1.png`
          - `JOY_BUTTON_LEFT_STICK` / `RIGHT_STICK`: `playstation_button_l3.png` / `playstation_button_r3.png`
          - `JOY_BUTTON_DPAD_UP/DOWN/LEFT/RIGHT`: `playstation_dpad_up.png` / `playstation_dpad_down.png` / `playstation_dpad_left.png` / `playstation_dpad_right.png`
          - Triggers (`left` / `right`): `playstation_trigger_l2.png` / `playstation_trigger_r2.png`
        - **Nintendo Switch** (`asset/pad/Nintendo Switch/`):
          - `JOY_BUTTON_A/B/X/Y` (mapped by SDL/Godot physical face position): `switch_button_b.png` / `switch_button_a.png` / `switch_button_y.png` / `switch_button_x.png`
          - `JOY_BUTTON_BACK`: `switch_button_minus.png`
          - `JOY_BUTTON_START`: `switch_button_plus.png`
          - `JOY_BUTTON_GUIDE`: `switch_button_home.png`
          - `JOY_BUTTON_LEFT_SHOULDER` / `RIGHT_SHOULDER`: `switch_button_l.png` / `switch_button_r.png`
          - `JOY_BUTTON_LEFT_STICK` / `RIGHT_STICK`: `switch_stick_l_press.png` / `switch_stick_r_press.png`
          - `JOY_BUTTON_DPAD_UP/DOWN/LEFT/RIGHT`: `switch_dpad_up.png` / `switch_dpad_down.png` / `switch_dpad_left.png` / `switch_dpad_right.png`
          - Triggers (`left` / `right`): `switch_button_zl.png` / `switch_button_zr.png`
      - Return `null` cleanly for unbound (`< 0`) or unmapped button indices.
  - *Implementation Suggestions*:
    - Resolve the default `style_id` from `VW.Settings.gamepad_icon_style()` whenever `style_id == ""`.
    - Reuse `_load_cached_texture()` in `assets.gd` so every glyph is loaded once and cached for the lifetime of the app.
  - *Test*: Verify every mapped button and trigger returns a non-null `Texture2D` across all four styles (`steam`, `xbox`, `playstation`, `switch`) and that `VW.Settings.gamepad_icon_style()` defaults to `"steam"` and persists across `VW.Settings.load()`.

- [x] **Replace `[X]`-style gamepad text hints on buttons with actual controller glyph icons**
  - *Requirement*:
    - Update `script/singleton/chrome.gd` so `bind_action_hotkey_label(button, base_label, action_name)` and `refresh_hotkey_labels()` apply real controller glyph icons instead of `[Button]` text whenever gamepad mode is active (`is_gamepad_active() == true`):
      - Set `button.text = base_label` (removing the `[X]` / `[Y]` / `[B]` / `[Back]` bracketed placeholder).
      - Set `button.icon = VW.Assets.get_gamepad_button_texture(button_index)`, `button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT`, `button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER`, and `button.add_theme_constant_override("icon_max_width", 22)` (or `24`) so `128x128` PNGs render crisply inline with the button text without inflating button height.
      - If a bound button has no available glyph texture, fall back to `button.icon = null` and `button.text = base_label + " [" + VW.Settings.gamepad_button_name(button_index) + "]"`.
      - When keyboard/mouse mode is active (`is_gamepad_active() == false`), clear `button.icon = null` and display the keyboard hint (`base_label + " [" + key_text + "]"` when bound, else `base_label`).
    - Add a helper in `script/singleton/chrome.gd` (e.g., `bind_trigger_hotkey_label(button, base_label, trigger_side)`) and apply it to `_action_log_button` in `script/scene/game/host_board.gd` so `"Action Log (L2)"` becomes `"Action Log"` with the active controller family's left-trigger glyph in gamepad mode and plain `"Action Log"` in keyboard/mouse mode.
    - Verify all existing `bind_action_hotkey_label` buttons across `host_board.gd`, `plant_market_panel.gd`, `resource_market_panel.gd`, `map_board_view.gd`, and `bureaucracy_panel.gd` render with balanced spacing and no text clipping.
  - *Implementation Suggestions*:
    - Add a private `_apply_button_hotkey_display(button)` helper in `chrome.gd` called by both `bind_action_hotkey_label()`, `bind_trigger_hotkey_label()`, and `refresh_hotkey_labels()`.
    - Set `button.add_theme_constant_override("h_separation", 8)` when an icon is shown so there is clear breathing room between the label text and the controller glyph.
  - *Test*: Launch `./debug.sh` on `HOST_BOARD`, switch between mouse/keyboard and gamepad input across Phases 2, 3, 4, and 5, and verify `Action Log`, `Undo`, `Reset`, `Purchase`/`Bid`/`Power`, and `Pass` show crisp controller glyph icons in gamepad mode (with zero `[X]`/`(L2)` text placeholders) and swap back cleanly to keyboard hints on mouse/keyboard input.

- [x] **Add controller icon style toggle above bindings and show glyph icons on Input Settings gamepad buttons**
  - *Requirement*:
    - In `script/scene/game/settings_menu.gd:_build_input_tab(layout)`:
      - Directly above the bindings header/grid, add a labeled row (`"Controller Icons"`) with a focusable selector control (e.g., an `OptionButton` or toggle control with `VW.Chrome.attach_focus_ring()`) listing `Steam Controller`, `Xbox Series`, `PlayStation Series`, and `Nintendo Switch`, initialized to `VW.Settings.gamepad_icon_style()` (defaulting to `Steam Controller`).
      - Changing the selector immediately calls `VW.Settings.set_gamepad_icon_style(selected_style_id)` and refreshes all gamepad binding buttons on the screen so the user sees the new icon set live.
    - Update `_gamepad_buttons` in `script/scene/game/settings_menu.gd`:
      - When a gamepad binding is set and has a glyph texture, display the glyph icon centered on the button (`button.icon = glyph_texture`, `button.text = ""`, `button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER`, `button.add_theme_constant_override("icon_max_width", 26)`) and set `button.tooltip_text` to the readable button name.
      - When unbound (`< 0`) or unmapped, clear `button.icon = null` and display `"Unbound"` (or fallback button name).
      - While listening for a new gamepad binding (`_on_bind_button_pressed(action_name, "gamepad")`), clear `button.icon = null` and set `button.text = "Press a button..."`; restore the glyph icon cleanly on bind, cancel, or reset to defaults.
    - Ensure responsive layout (`_update_responsive_layout()`) keeps the icon style row and binding buttons cleanly sized in both landscape and portrait viewports.
  - *Implementation Suggestions*:
    - Extract a helper `_apply_gamepad_binding_button(action_name)` in `settings_menu.gd` and use it in `_build_input_tab()`, `_refresh_binding_buttons()`, and `_restore_listening_button_text()` so icon/text state never drifts out of sync.
    - Keep `_gamepad_icon_style_selector` stored on `settings_menu.gd` so automated tests can inspect and interact with it directly.
  - *Test*: Launch `./debug.sh`, open Settings -> Input Settings, and verify:
    1. The `Controller Icons` selector appears above the bindings and defaults to `Steam Controller`.
    2. Every bound action in the `Gamepad` column displays its Steam Controller glyph icon instead of text.
    3. Switching to `Xbox Series`, `PlayStation Series`, and `Nintendo Switch` updates all gamepad binding icons immediately and persists after reopening Settings or restarting.
    4. Clicking a gamepad binding shows `"Press a button..."` with no icon, and pressing a gamepad button (or pressing `Esc` to cancel) restores the new/original glyph icon cleanly.

- [x] **Import `asset/pad/` textures for Godot, update focus tests, and add automated headless verification**
  - *Requirement*:
    - Run a Godot headless import pass (or verify `.import` metadata generation) so `asset/pad/` textures are properly imported for both desktop and Android exports without runtime warnings.
    - Update `testing/suites/gamepad_focus_tests.gd` (`_test_settings_menu_focus_and_cancel`) to account for the new `Controller Icons` selector positioned above the bindings grid in Input Settings (verifying `ui_down` from `_tab_bar` visits the selector and bindings, and `ui_up` traverses cleanly back through the selector to `_tab_bar`).
    - Add automated headless tests (in `testing/suites/platform_tests.gd` or `testing/suites/ui_tests.gd`) covering:
      1. `VW.Settings.gamepad_icon_style()` defaults to `"steam"` (`Steam Controller`), cycles/sets all four styles (`steam`, `xbox`, `playstation`, `switch`), and persists across reload.
      2. `VW.Assets.get_gamepad_button_texture()` and `get_gamepad_trigger_texture()` return non-null `Texture2D` instances for every button in `GAMEPAD_BUTTON_NAMES` and both triggers across all four controller styles.
      3. `VW.Chrome.bind_action_hotkey_label()` and `bind_trigger_hotkey_label()` attach non-null glyph icons with plain base text (no `[...]` or `(L2)` text) when gamepad mode is active, swap icon textures when `set_gamepad_icon_style()` changes, and clear `button.icon` when switching back to keyboard/mouse mode.
      4. `SettingsMenu` Input Settings tab mounts the controller icon style selector above the bindings, renders non-null icons with empty text on bound `_gamepad_buttons`, switches icons live when the selector changes, and clears/restores the icon during rebind listening and cancel.
    - Confirm `script/singleton/scenes.gd` `FIRST_SCENE` points to `MAIN_MENU` and run `python3 testing/run_tests.py` and `python3 tools/validate_repo.py`.
  - *Implementation Suggestions*:
    - Reset `VW.Settings.set_gamepad_icon_style("steam")` and `VW.Chrome.set_gamepad_active(false)` at the end of new tests so test isolation is preserved.
  - *Test*: Run `python3 testing/run_tests.py` (exits `0`) and `python3 tools/validate_repo.py` (exits `0`).
