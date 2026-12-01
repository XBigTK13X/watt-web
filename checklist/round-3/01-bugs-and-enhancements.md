# 01 - Bugs, Enhancements & Graphics Work

Running tally of post-Round-2 bugs, gameplay/UI enhancements, and procedural graphics improvements. Each item tracks what is needed to implement or fix it and how to verify completion.

---

## Bugs / Enhancements

- [x] **Android client Action Log tab**
  - *Requirement*: Add an `Action Log` tab to `script/scene/game/client_screen.gd` (alongside Dashboard, Map, Plant Market, Resource Market, and Players) using the embedded log view from `script/instance/ui/rules_reference_modal.gd` (or a shared action log component), kept in sync whenever `state_sync` arrives on the client.
  - *Test*: Launch Host and Client (desktop preview or Android), perform actions across multiple phases, open the Action Log tab on the Client, and confirm every synced match event appears in real time in both portrait and landscape orientations; also verify `godot --headless --script res://testing/run_tests.gd` passes.

- [x] **Android client automatic rejoin after backgrounding**
  - *Requirement*: Handle Android lifecycle pause/resume notifications (`NOTIFICATION_APPLICATION_PAUSED`, `NOTIFICATION_APPLICATION_RESUMED`, `NOTIFICATION_APPLICATION_FOCUS_IN`) in `script/scene/game/client_screen.gd` and `script/singleton/network.gd`. Persist the last connected host IP, port, and `device_id` / seat assignment in memory (and optional session state) so returning from the background automatically checks socket health and reconnects + rebinds the player's seat without manual re-entry.
  - *Test*: Connect an Android client (or simulate disconnect + resume notification in a headless ENet loopback test), send the app to the background for several seconds, return to the app, and confirm it automatically reconnects to the host and restores the player's seat and current state.

- [x] **Allow selecting Spectate from Client**
  - *Requirement*: Ensure the Client UI (`script/scene/game/client_screen.gd`) always exposes a clear `Spectate` option both during initial seat selection (even if all player seats are filled or roster updates arrive late) and via a switch-seat / spectate control after joining, calling `VW.Network.join_as_spectator()` and rendering read-only views cleanly.
  - *Test*: Connect a Client to an active Host match (both with open seats and with all seats occupied), select Spectate, and confirm the client enters read-only Spectator mode (`SPECTATOR_SEAT_INDEX`) with live board/market/log updates and disabled action controls.

- [x] **Fix Host header still showing Guest Offline after guest joins**
  - *Requirement*: Fix seat-connection state synchronization between `script/singleton/network.gd`, `script/instance/network/seat_registry.gd`, and `script/scene/game/host_board.gd` (`_seat_role_label` / `seat_roster_changed` signal) so that as soon as a remote client claims a seat (or disconnects), the Host updates the seat registry's `connected` state and immediately refreshes the header/turn banner.
  - *Test*: Start a match on Host, connect a Client and claim a seat, and verify the Host header immediately updates from offline to connected (and back to offline if the client disconnects); cover with an assertion in `testing/suites/enet_loopback_tests.gd`.

- [x] **Make Main Menu responsive for phone portrait**
  - *Requirement*: Refactor `script/scene/game/main_menu.gd` so that narrow phone portrait viewports (e.g. 540x960 or 390x844) scale title/subtitle font sizes, margins, button minimum sizes, and stored-game row layouts cleanly with zero clipping, overlap, or horizontal overflow, matching the responsive behavior of `client_screen.gd`.
  - *Test*: Open `MAIN_MENU` at phone portrait dimensions (via Android build or desktop window resize / `testing/suites/integration_e2e_tests.gd` portrait layout test) with 0 and 5+ saved games, and verify all buttons, titles, and saved-game entries fit cleanly within the viewport and scroll smoothly.

- [x] **Set music volume to zero after clicking Join as Client on Main Menu**
  - *Requirement*: When clicking `Join as Client` in `script/scene/game/main_menu.gd`, immediately set music volume to `0%` (via `VW.Settings.change("game", "audio_volume_music_percent", 0)` and `VW.Audio.apply_volume_settings()`) in addition to stopping playback in `client_screen.gd`, so client devices stay silent even if they return to menus.
  - *Test*: Launch the app with music audible on `MAIN_MENU`, click `Join as Client`, verify music stops immediately and the music volume setting in `VW.Settings` and `SETTINGS_MENU` is `0%`.

- [x] **Default music volume to 50%**
  - *Requirement*: Update the default `audio_volume_music_percent` value in `script/singleton/settings.gd` (`load()` and `music_volume_percent()`) from `100` to `50`.
  - *Test*: Delete or point `settings_path` to a fresh temporary file, call `VW.Settings.load()`, and verify `VW.Settings.music_volume_percent()` returns `50` and `SETTINGS_MENU` initializes the Music slider to `50%`.

- [x] **Add Cycle Music option and now-playing filename display in Settings**
  - *Requirement*: Add a `Cycle Music` (next track) button and a live `Now Playing: <filename>` label to `script/scene/game/settings_menu.gd`, backed by helper methods in `script/singleton/audio.gd` (e.g. `cycle_music_track()` and `get_current_music_filename()`, plus a `music_track_changed` signal so the label updates automatically on track finish or manual cycle).
  - *Test*: Open `SETTINGS_MENU` while music is playing, confirm the current track filename is displayed accurately, click `Cycle Music`, and verify a different track starts immediately and the displayed filename updates to match.

- [x] **Ensure music cycles and picks a random track across restarts**
  - *Requirement*: Verify and harden `script/singleton/audio.gd` track selection so that: (1) tracks always advance on `finished` (`_disable_stream_loop` applied to all stream types and `finished` connected reliably), (2) `_rng.randomize()` is seeded with fresh entropy on startup, and (3) the last played track per category is persisted in `VW.Settings` (or a small state key) so closing and reopening the app does not repeatedly start on the same track.
  - *Test*: Launch the app multiple times and check the initial menu track across restarts (and unit-test `_next_track_for_category` across fresh `Audio` instances in `testing/`), confirming random selection without repeating the previous session's track and automatic cycling when a track ends.

- [x] **Replace Host/Guest seat modes with a single Human mode**
  - *Requirement*: Remove the Host vs. Guest distinction in `script/scene/game/match_setup.gd` (`RADIO_OPTIONS` -> `Human`, `Frida`, `Robot`) and unify human seat handling across `script/instance/network/seat_registry.gd`, `script/instance/rules/match_setup_rules.gd`, `script/singleton/network.gd`, and `script/scene/game/host_board.gd`. Any Human seat can be driven locally on the host OR claimed remotely by a connected client without needing to pre-designate it as Host or Guest (preserving backward compatibility when loading older saved games with `local`/`remote` modes).
  - *Test*: Create a new match in `MATCH_SETUP` and verify only `Human`, `Frida`, and `Robot` appear; confirm a Human seat can be played locally on the Host, claimed by a remote Client, and still controlled by the Host if needed; run `godot --headless --script res://testing/run_tests.gd`.

- [x] **Add confirmation prompt before deleting a saved game on Main Menu**
  - *Requirement*: Update `script/scene/game/main_menu.gd` so clicking `Delete` on a stored game opens a `ConfirmationDialog` showing the match title before invoking `VW.GameLibrary.delete_game(game_id)` and refreshing the list.
  - *Test*: On `MAIN_MENU` with at least one saved game, click `Delete`, cancel the dialog and verify the save remains intact, then click `Delete` again and confirm to verify the save is removed from disk and the list refreshes.

- [x] **Show Elektro symbol instead of E in Action Log**
  - *Requirement*: Update action log formatting in `script/instance/rules/` (where history messages are generated), `script/instance/ui/rules_reference_modal.gd`, and `script/instance/ui/visual_feedback_helpers.gd` to render the Elektro symbol (`€` or the dedicated Elektro currency glyph/icon) consistently instead of a plain `E` suffix.
  - *Test*: Run actions involving bids, resource purchases, city builds, and bureaucracy payouts, inspect the Action Log on both Host and Client, and verify all currency amounts display the Elektro symbol rather than `E`.

- [x] **Fix UI scaling being too small on 4K TVs**
  - *Requirement*: Audit `project.godot` stretch settings (`window/size/viewport_width`, `viewport_height`, `window/stretch/mode`, `aspect`, `content_scale_factor`) and `script/singleton/vw.gd` / `script/singleton/chrome.gd` dynamic scaling logic so that 3840x2160 (4K) displays render crisp, readable typography and controls equivalent to a 1080p living-room layout rather than shrinking UI elements to tiny pixel sizes. Also consider exposing a UI Scale setting in `settings_menu.gd` if needed for TV viewing distances.
  - *Test*: Launch the game in a 3840x2160 fullscreen/windowed viewport (or simulate 3840x2160 in display settings) and verify headers, tabs, cards, map city plaques, and dialogs are comfortably legible at couch distance with no clipping or overflow.

- [x] **Unify cart/bid reset wording to Reset instead of Clear**
  - *Requirement*: Replace `Clear` button labels and related copy (such as `_clear_button` in `script/instance/ui/resource_market_panel.gd` and any similar cart/input buttons across `script/instance/ui/` and `script/scene/game/`) with `Reset` so all panels use consistent terminology.
  - *Test*: Search `script/` for user-facing `"Clear"` labels, launch Host and Client, inspect Plant Market, Resource Market, and City Build panels, and verify every reset control is labeled `Reset`.

- [x] **City building cart workflow (staged cities + connection cost + Purchase/Reset)**
  - *Requirement*: Replace the immediate single-city `ConfirmationDialog` flow in `script/scene/game/host_board.gd`, `script/instance/ui/map_board_view.gd`, `script/instance/ui/client_map_view.gd`, and `script/scene/game/client_screen.gd` with a staged city-building cart matching the Resource Market cart pattern. Tapping/selecting a buildable city adds it to the pending cart (highlighting staged cities and recalculating cumulative slot + shortest-path connection costs across already-owned and staged cities), with a cart bar showing staged city names, total Elektro cost, `Purchase` (commits all staged builds in order), `Reset` (clears staged cities), and `Done Building` / `Pass`.
  - *Test*: Enter Phase 4 (Build Cities) on both Host and Client, stage 2+ connected cities, verify connection cost updates dynamically as each city is staged, test `Reset` to revert without spending Elektro, then re-stage and click `Purchase` to verify all cities are built atomically and Elektro/occupancy update accurately.

- [x] **Fix gamepad focus loss when leaving and returning to Resource Market with a filled cart**
  - *Requirement*: Debug `script/instance/ui/resource_market_panel.gd`, `script/instance/ui/resource_track_grid.gd`, and `script/scene/game/host_board.gd` tab-switching focus handoff. When a player stages items in the resource cart, switches to another tab/screen, and returns to the Resource Market tab, ensure focus is reliably restored to a valid focusable control inside the Resource Market (e.g. active resource track row or Purchase/Reset button) instead of landing on a freed, disabled, or hidden node that breaks gamepad navigation.
  - *Test*: With a gamepad connected on Host, open Resource Market during Phase 3, add resources to the cart, switch to Map or Players tab via LB/RB, return to Resource Market, and confirm D-pad/stick navigation and A/B buttons immediately work to add more resources, Reset, or Purchase.

- [x] **Add gamepad map cursor target and ordered city list on Map screen**
  - *Requirement*: Enhance `script/instance/ui/map_board_view.gd` (and `map_canvas_view.gd`) for gamepad usability by adding: (1) a visible map targeting reticle/cursor moved with the left stick/D-pad that highlights and selects nearby cities when pressing confirm, and (2) a toggleable or side-docked alphabetically/cost-ordered city list panel so players can either hover around the map with the target cursor OR scroll down the ordered city list to inspect and select cities.
  - *Test*: On the Map tab with a gamepad, verify the player can move the map target cursor to hover and select cities directly on the map, AND can switch focus to the side ordered city list to step through cities by name and select/stage them cleanly.

- [x] **Use right analog stick to pan the map on Map screen**
  - *Requirement*: Read `JOY_AXIS_RIGHT_X` and `JOY_AXIS_RIGHT_Y` (with a deadzone around `0.2`) in `script/instance/ui/map_board_view.gd` `_process(delta)` across all connected joypads (`Input.get_connected_joypads()`) to smoothly pan `_camera_offset` whenever the Map tab is active.
  - *Test*: Open the Map tab with a gamepad connected, deflect the right stick in all directions, and verify the map pans smoothly with no drift when released.

- [x] **Show owned plants and stored resources on Plant Market page**
  - *Requirement*: Add a compact active-player summary strip/dock inside `script/instance/ui/plant_market_panel.gd` displaying the acting player's currently owned power plants (card thumbnails or compact badges showing plant number, fuel type/cost, and cities powered) and stored fuel counts, so players do not need to leave the Plant Market tab during Phase 2 auctions to check replacement or fuel-type synergy.
  - *Test*: Enter Phase 2 on Host and Client after players own 1-3 plants and resources, open the Plant Market tab, and verify the acting player's owned plants and stored resources are clearly visible and update immediately after winning a plant.

- [x] **Show Step 2 and End-Game city thresholds in global header**
  - *Requirement*: Update `script/scene/game/host_board.gd` (and `client_screen.gd` header/status bar) to display the current map/player-count Step 2 trigger city count and End-Game trigger city count (from `VW.Database.get_map(map_id).player_count_rules` / `match_setup_rules.gd`) directly in the global header (e.g. `Step 2: 7 | End: 17`).
  - *Test*: Start matches with different player counts (e.g. 2P, 4P, 6P) and verify the header displays the exact Step 2 and End-Game city thresholds for that player count and map ruleset.

- [x] **Show city count on player color badges in global header**
  - *Requirement*: Update the turn-order player house/color badges (`_turn_order_houses_row`) in `script/scene/game/host_board.gd` so each player's colored house indicator displays their current built city count overlaid or adjacent to the house icon.
  - *Test*: Build cities during Phase 4 across multiple players and verify each player's colored header indicator updates immediately to show their accurate city count.

- [x] **Reverse Action Log order with action counter prefix**
  - *Requirement*: Render Action Log entries in reverse chronological order (newest action at the top) in `script/instance/ui/rules_reference_modal.gd` (and the shared client action log view), prefixing each entry with its sequential action counter (e.g. `#42 - ...`) derived from `structured_history` / `action_seq`.
  - *Test*: Play several turns, open the Action Log tab on Host and Client, and confirm the most recent action appears at the very top with the highest `#N` counter and older actions descend in order below it.

- [x] **Replace "Cities" word with house symbol on Players tab**
  - *Requirement*: Update `script/instance/ui/player_summary_strip.gd` so player tabs and city-count badges use the player's colored house icon (`VW.Assets.get_house_texture(color)`) alongside the numeric count instead of the word `"Cities"`.
  - *Test*: Open the Players tab on Host and Client and verify the house icon + count is displayed cleanly with no `"Cities"` text label.

- [x] **Fix gamepad navigation into player sub-tabs on Players menu**
  - *Requirement*: Fix focus neighbors and focus routing in `script/instance/ui/player_summary_strip.gd` and `script/scene/game/host_board.gd` so pressing Down from the top tab bar (or focusing the Players tab content) moves gamepad focus cleanly into the individual player sub-tabs and their inner controls (such as Phase 5 power-plant toggles and confirm buttons).
  - *Test*: Switch to the Players tab with a gamepad, navigate down into the player sub-tabs, switch between players with D-pad/stick, and interact with inner controls without getting stuck on the outer tab bar.

- [x] **Slow down post-action screen transition/animation and make it tunable**
  - *Requirement*: Audit automatic tab switching and visual feedback timing after actions in `script/scene/game/host_board.gd`, `script/instance/ui/host_hud_helpers.gd`, and `script/instance/ui/action_arrow_overlay.gd`. Introduce a configurable delay/duration setting (e.g. `action_transition_delay_seconds` in `script/singleton/settings.gd`, exposed as a slider/option in `script/scene/game/settings_menu.gd`) so the screen pauses long enough for players to see the action feedback before transitioning, with a slower default than current instant switching.
  - *Test*: Perform actions that advance phases or turns (winning an auction, finishing resources, building a city), verify the transition pauses visibly at the slower default speed, then adjust the tuning option in `SETTINGS_MENU` and confirm the transition speed changes accordingly.

- [x] **Allow immediate typing on player name LineEdit focus (Steam / virtual keyboard)**
  - *Requirement*: Inspect `LineEdit` player-name inputs in `script/scene/game/match_setup.gd` (and any other `LineEdit` inputs). Ensure `edit()` / virtual keyboard activation triggers automatically on `focus_entered` (or avoid swallowing key events while focused so typing starts immediately without pressing Enter first, while still allowing gamepad D-pad navigation out of the field when not actively editing via Steam's on-screen keyboard).
  - *Test*: Navigate to `MATCH_SETUP`, focus a player name `LineEdit` via mouse, keyboard Tab, or gamepad/Steam Deck, and verify typing works immediately without having to press Enter first and that Steam's virtual keyboard opens as expected on Steam/Big Picture.

- [x] **Fix gamepad selection of plant cards on Host for plant auction**
  - *Requirement*: Debug `script/instance/ui/plant_market_panel.gd` focus setup and button wiring so every eligible Actual Market plant card button is focusable (`FOCUS_ALL`), properly linked in focus neighbors from the Plant Market header/tabs, and activates plant nomination when pressing the gamepad confirm button (`A` / `ui_accept`) on Host.
  - *Test*: Start a match on Host in Phase 2 using only a gamepad, navigate into the Actual Market plant cards, highlight a card, press `A` to nominate it for auction, and complete bidding/passing with the gamepad.

- [x] **Fix double focus highlight on TabContainer / TabBar menus**
  - *Requirement*: Remove `VW.Chrome.attach_focus_ring(...)` from `TabBar` nodes (`script/scene/game/host_board.gd` line 152 and `script/instance/ui/player_summary_strip.gd` line 38) and override/clean up the `TabBar` focus stylebox so only actual interactive buttons/tabs get a single clean focus highlight instead of double-highlighting the entire tab strip container.
  - *Test*: Navigate across the main tab bar and the Players sub-tab bar with a gamepad and verify no double focus ring appears around the tab container, while individual buttons and active controls show a single crisp focus indicator.

- [x] **Verify and fix region selection randomness**
  - *Requirement*: Audit `_select_active_regions` in `script/instance/rules/match_setup_rules.gd` to confirm it seeds/uses fresh randomness (`randomize()` / `RandomNumberGenerator`), starts from a random region, and expands randomly across contiguous adjacent regions rather than deterministically picking the same starting region or order every match.
  - *Test*: Add a headless test in `testing/suites/rules_tests.gd` that invokes `_select_active_regions` (or `create_match`) 30+ times on `united_states` and `germany` for 3-player and 4-player counts, asserting every selection is connected, has the exact required region count, and produces multiple distinct region subsets rather than repeating a single deterministic subset.

- [x] **Add Random / Choose region selection option when creating a match**
  - *Requirement*: Add a `Regions: Random / Choose` selector in `script/scene/game/match_setup.gd`. When `Random` is selected, starting the match picks random contiguous regions as before. When `Choose` is selected, clicking `Next` / `Start Match` transitions to a second region-selection screen (previewing the chosen map and its regions with adjacency validation) where the host toggles the exact required number of contiguous regions before launching the match with `config.active_regions`.
  - *Test*: In `MATCH_SETUP`, select a map and player count with `Regions: Choose`, advance to the region selection screen, verify non-contiguous or wrong-count selections are prevented with clear feedback, select valid contiguous regions, start the match, and verify `HOST_BOARD` opens with those exact active regions.

- [x] **Show active player's money in the global header**
  - *Requirement*: Update `script/scene/game/host_board.gd` (`_update_turn_banner_and_controls`) to display the active human player's current Elektro balance (with the Elektro symbol) in the global status header next to their name/turn info (omitting or showing `-` for Frida who has no money, and keeping privacy appropriate on Client).
  - *Test*: Launch a match on Host, spend and earn Elektro across Phases 2, 3, 4, and 5, and verify the global header always displays the active player's up-to-date Elektro balance.

---

## Graphics Work

> [!IMPORTANT]
> For all items in this section, **only modify the procedural texture/SVG/asset generators under `tools/`** (`tools/graphics/`, `tools/build_assets.py`, etc.) and regenerate outputs via `./regenerate_assets.sh --graphics`. Never hand-edit or tweak generated output files under `asset/generated/`.

- [x] **Generate Steam icons and hero artwork**
  - *Requirement*: Add a dedicated procedural generator module under `tools/graphics/` (invoked via `tools/build_assets.py` or a dedicated flag in `regenerate_assets.sh`) that generates clean-room Watt Web Steam store/library assets (application icon, library capsule, library hero, library logo, and header capsule at standard Steam pixel dimensions) directly from code/SVG + PIL material passes. Never tweak generated PNG outputs manually.
  - *Test*: Run `./regenerate_assets.sh --graphics` and `python3 tools/validate_repo.py`, verify all Steam icon/hero assets are generated at exact expected dimensions with clean typography and framing, and visually inspect the generated outputs.

- [x] **Add richer texture to window/panel backgrounds (less blank/flat look)**
  - *Requirement*: Update the procedural background and panel frame generators in `tools/graphics/tokens.py` (`make_menu_backdrop_svg`, `make_ornate_panel_svg`) and `tools/graphics/materials.py` (`postprocess_asset_image` for `ui/menu_backdrop` and `ui/panel_frame*`, which currently bypass postprocessing) to apply subtle tactile board-game textures (fine paper/slate grain, subtle weave/brushed metal sheen, soft vignette, and layered depth). Only modify the generator code; never tweak generated PNGs directly.
  - *Test*: Run `./regenerate_assets.sh --graphics`, launch the game (`./debug.sh`), inspect `MAIN_MENU`, `MATCH_SETUP`, `SETTINGS_MENU`, `HOST_BOARD`, and `CLIENT_SCREEN`, and confirm window and panel backgrounds have rich tactile texture without hurting text legibility.

- [x] **Add swirl animation for focused UI element**
  - *Requirement*: Generate a clean-room procedural swirl/energy focus-ring texture (or multi-frame/tileable shader texture) in `tools/graphics/tokens.py` (`make_focus_ring_svg` or a dedicated swirl ring texture) and pair it with a lightweight CanvasItem shader / animated overlay in `script/singleton/chrome.gd` (`attach_focus_ring`) so the currently focused gamepad element displays a smooth animated swirl highlight. Only modify generator scripts for texture assets; never tweak generated outputs directly.
  - *Test*: Run `./regenerate_assets.sh --graphics`, launch the game with a gamepad, navigate across menus and board controls, and verify the focused element displays a smooth, readable swirl animation with no performance drops or clipping.

- [x] **Replace card back grid texture with a linen texture**
  - *Requirement*: Update the procedural card/back weave generator in `tools/graphics/svg_builder.py` (`add_linen_pattern`, which currently draws a harsh regular 6x6 SVG line grid), `tools/graphics/cards.py`, `tools/graphics/automa.py`, and `tools/graphics/materials.py` so card backs and card surfaces use an organic procedural linen weave texture (woven fiber noise + subtle cloth embossing) instead of a stark geometric grid. Only modify the generator scripts; never tweak generated PNGs directly.
  - *Test*: Run `./regenerate_assets.sh --graphics`, inspect the generated card and card-back textures in `tools/dist/preview.html` and in-game on the Plant Market and Automa views, and confirm the grid look is replaced by a natural linen texture.
