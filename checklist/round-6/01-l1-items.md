# 01 - Round 6 L1 Polish, Rules & UX Fixes

Implements the L1 items triaged from `checklist/round-4/planka-sorted.md`.

Note: The controller glyph icons and Input Settings selector item (`Swap hotkey letters for pregenned controller icons...`) was already completed in `checklist/round-5/04-controller-glyph-icons-and-settings.md` and is omitted here.

---

## Workflow & Completion Instructions

- Work through one unchecked `- [ ]` item at a time unless explicitly asked to batch multiple items.
- Follow `tools/validate_repo.py` rules: no single-character variable names or loop indices, no abbreviated identifiers, and no comments in new or updated code (preserve existing comments).
- For every completed item:
  1. Run `python3 testing/run_tests.py` and confirm exit code `0`.
  2. Run `python3 tools/validate_repo.py` and confirm exit code `0`.
  3. Confirm `script/singleton/scenes.gd` `var FIRST_SCENE` points to the scene needed for human verification of that item.
  4. Mark the item checked off (`- [x]`) in `checklist/round-6/01-l1-items.md`.
  5. Report concise verification steps for the human reviewer.

---

## Checklist

- [x] **1. Auction Pass-After-Raise & Frida Market Cost Display**
  - *What is Needed*:
    - In `script/instance/rules/auction_rules.gd` and `script/instance/rules/game_engine.gd`:
      - When a live auction loops back around after another player raises the bid (antes up), ensure every remaining active bidder is explicitly given a turn to either raise again or pass before the auction resolves.
    - In `script/instance/rules/automa_controller.gd`, `script/instance/rules/plant_market.gd`, and `script/instance/ui/plant_market_panel.gd`:
      - When Frida increases a plant's minimum/base cost, expose that adjusted base cost in state/view data and display the updated minimum cost directly on that plant card in the Plant Market.
  - *How to Test*:
    - Add or extend unit tests in `testing/suites/rules_tests.gd` and `testing/suites/automa_e2e_tests.gd` covering:
      1. Multi-player auction raise cycle where a player who previously bid can pass after being outbid.
      2. Frida plant cost increase reflected in both rules validation and the Plant Market card display.
    - Run `python3 testing/run_tests.py` and `python3 tools/validate_repo.py`.
    - Launch `./debug.sh` on `HOST_BOARD`, trigger a multi-player auction raise and a Frida match, and verify both pass-after-raise flow and updated market prices.

- [x] **2. Plant Market Active House, Bid Markers, Round Summary & Card Polish**
  - *What is Needed*:
    - In `script/instance/ui/plant_market_panel.gd`, `script/instance/ui/owned_plant_card.gd`, and `script/singleton/chrome.gd`:
      - When a plant is actively up for auction, make it visually unmistakable by placing a colored player house icon (matching the current highest bidder) over the active plant card.
      - Render compact money/currency symbols under participating players' color indicators in the Plant Market showing their current bid values.
      - Add a summary strip at the bottom of the Plant Market displaying who won which plant and for how much during the current round.
      - Make the power output (cities powered) indicator on plant cards larger and higher contrast so it is easy to read at a glance.
      - Apply consistent rounded corners (`corner_radius_top_left/top_right/bottom_left/bottom_right`) to plant card panel styles.
  - *How to Test*:
    - Add or update UI assertions in `testing/suites/ui_tests.gd` verifying active auction house indicator, per-player bid markers, round-winner summary entries, and rounded card styles.
    - Run `python3 testing/run_tests.py` and `python3 tools/validate_repo.py`.
    - Launch `./debug.sh` on `HOST_BOARD` in Phase 2, bid on and win plants across multiple seats, and verify the active house overlay, bid symbols, bottom round summary, legible power output, and rounded card corners.

- [x] **3. Resource Buying Cart Decrement & Efficiency-Based Auto-Fill**
  - *What is Needed*:
    - In `script/instance/ui/resource_market_panel.gd`:
      - Add a button to remove a single resource unit from the pending purchase cart (per resource type or decrementing the selected/last-added resource) without forcing a full cart clear.
    - In `script/instance/rules/resource_market.gd` and `script/instance/rules/game_engine.gd`:
      - Replace left-to-right plant resource auto-filling with efficiency-ordered filling: sort candidate owned plants by lowest resource cost to highest city power output first, then fill downward along that metric (using deterministic tie-breaking such as higher plant number).
  - *How to Test*:
    - Add unit tests in `testing/suites/rules_tests.gd` verifying resource auto-fill chooses the best cost-to-output plant first across mixed and hybrid plants, and UI tests in `testing/suites/ui_tests.gd` verifying the remove-one cart button updates cart counts and total cost accurately.
    - Run `python3 testing/run_tests.py` and `python3 tools/validate_repo.py`.
    - Launch `./debug.sh` on `HOST_BOARD` in Phase 3, add multiple resources, remove single units from the cart, commit purchase, and verify plants fill in cost-to-output order.

- [x] **4. Bureaucracy Zero-City Payout Preview & Resource Rearrangement**
  - *What is Needed*:
    - In `script/instance/rules/bureaucracy_rules.gd` and `script/instance/ui/bureaucracy_panel.gd`:
      - Fix the bureaucracy payout preview so powering `0` cities displays the correct base payout (`10` Elektro) from the Power Grid income track.
    - In `script/instance/rules/game_engine.gd`, `script/instance/rules/bureaucracy_rules.gd`, `script/instance/ui/bureaucracy_panel.gd`, and `script/instance/ui/owned_plant_card.gd`:
      - Allow players during Phase 5 (Bureaucracy) to click a stored resource on one owned plant and move it to another owned plant that accepts that resource type and has spare capacity, updating powerable-city and payout previews live.
  - *How to Test*:
    - Add tests in `testing/suites/rules_tests.gd` and `testing/suites/ui_tests.gd` covering:
      1. Zero-city bureaucracy payout preview equals `10` Elektro.
      2. Moving a valid resource between two owned plants updates storage counts and rejects incompatible or full target plants.
    - Run `python3 testing/run_tests.py` and `python3 tools/validate_repo.py`.
    - Launch `./debug.sh` on `HOST_BOARD` in Phase 5, verify the `0` cities preview shows `10`, and click resources to transfer them between compatible plants.

- [x] **5. Building Cart Multi-Connection Pathing, Remaining Cash & Auto-Complete Phase**
  - *What is Needed*:
    - In `script/instance/rules/map_graph.gd`, `script/instance/rules/game_engine.gd`, and `script/instance/ui/map_board_view.gd`:
      - Allow queuing and purchasing multiple cities across multi-hop connection costs in a single building cart, including when choosing a second city during the player's very first building turn (calculating connection costs from the first city already queued in the cart).
      - Display the player's projected remaining money (`current_cash - cart_total`) in the city placing cart summary.
      - After a player confirms a city purchase on the map screen, automatically complete Phase 4 for that player so turn order advances without an extra manual Done/Pass click.
  - *How to Test*:
    - Add tests in `testing/suites/rules_tests.gd`, `testing/suites/rules_e2e_tests.gd`, and `testing/suites/ui_tests.gd` verifying:
      1. First-turn multi-city cart correctly computes multi-hop connection costs from the queued starting city.
      2. Cart UI displays accurate money remaining after purchase.
      3. Confirming purchase advances the active player or exits Phase 4 automatically.
    - Run `python3 testing/run_tests.py` and `python3 tools/validate_repo.py`.
    - Launch `./debug.sh` on `HOST_BOARD` in Phase 4, queue two or more cities on turn 1, verify remaining cash, purchase, and confirm the phase advances immediately.

- [x] **6. Map Board Ownership Borders, Slot Costs, Dot Size, Yellow Target & Norfolk-Raleigh Label**
  - *What is Needed*:
    - In `script/instance/ui/map_canvas_view.gd` and `script/instance/ui/map_board_view.gd`:
      - Draw cities already built in by the current active turn player with that player's color border.
      - Display the building slot cost (`10`, `15`, or `20`) clearly on each city marker.
      - Increase connection dot sizes so route endpoints/markers are clearly visible.
      - Update the focused/targeted city highlight ring to a bright shiny yellow.
    - In `data/maps/united_states.json` and/or `script/instance/ui/map_canvas_view.gd`:
      - Fix label overlap/occlusion on the `norfolk` to `raleigh` connection so its connection cost is clearly visible.
  - *How to Test*:
    - Add or update map rendering/data assertions in `testing/suites/ui_tests.gd` verifying active-player city border color, slot cost display, target highlight color, and non-occluded Norfolk-Raleigh label geometry.
    - Run `python3 testing/run_tests.py` and `python3 tools/validate_repo.py`.
    - Launch `./debug.sh` on `HOST_BOARD` using the United States map, build in cities, inspect slot costs, larger dots, shiny yellow target highlight, and the Norfolk-Raleigh connection cost.

- [x] **7. Map Left-Stick Zoom, City List Stick Throttling & Pan Shimmering Fix**
  - *What is Needed*:
    - In `script/instance/ui/map_board_view.gd` and `script/instance/ui/map_canvas_view.gd`:
      - Remap left analog stick vertical input while on the map view to zoom in/out instead of changing city selection focus.
      - Eliminate connection line and cost badge shimmering during smooth right-stick map scrolling (e.g., consistent antialiasing, integer-snapped draw transforms or stable subpixel projection).
    - In `script/instance/ui/map_board_view.gd` and `script/instance/ui/focus_manager.gd`:
      - Apply proper deadzone and repeat-delay/repeat-rate throttling to left-stick focus movement on the city list so focus does not fling too fast.
  - *How to Test*:
    - Add or update gamepad input tests in `testing/suites/gamepad_focus_tests.gd` and `testing/suites/focus_manager_tests.gd` verifying left-stick zoom on map, throttled stick repeat rate on city list, and stable pan coordinates.
    - Run `python3 testing/run_tests.py` and `python3 tools/validate_repo.py`.
    - Launch `./debug.sh` on `HOST_BOARD` with a gamepad, verify left stick zooms the map, right stick pans smoothly without connection shimmering, and city list navigation moves at a controlled pace.

- [x] **8. Top Header Integer Step Thresholds, Action Circle, Bobbing Arrow & Swapped Notices**
  - *What is Needed*:
    - In `script/scene/game/host_board.gd`, `script/instance/ui/host_hud_helpers.gd`, `script/instance/ui/player_summary_strip.gd`, `script/instance/ui/action_arrow_overlay.gd`, and `script/instance/ui/visual_feedback_helpers.gd`:
      - Format top header step-end and game-end city threshold numbers as integers without trailing `.0` decimals.
      - Fix player action circle positioning so it accurately centers on and encircles the active player's header icon across viewport sizes and player counts.
      - Add a smooth bobbing arrow indicator above the current player taking their turn.
      - Swap the top-right and top-left HUD notice positions so each appears in the opposite top corner.
  - *How to Test*:
    - Add or update UI assertions in `testing/suites/ui_tests.gd` checking integer formatting of step thresholds, action circle centering bounds relative to the active player icon, bobbing arrow visibility on active turn, and swapped notice anchors.
    - Run `python3 testing/run_tests.py` and `python3 tools/validate_repo.py`.
    - Launch `./debug.sh` on `HOST_BOARD`, resize the window, advance turns, and verify integer step numbers, centered action circle, bobbing active-player arrow, and swapped top-left/top-right notices.

- [x] **9. Host Turn-Progression Focus Reset, Frida 3-Plant Layout & Portrait Client Width**
  - *What is Needed*:
    - In `script/scene/game/host_board.gd` and `script/instance/ui/focus_manager.gd`:
      - When the host screen progresses turns and refreshes components, prevent focus from dropping to null; restore focus to the matching primary interactive element on the same page for the next player.
    - In `script/instance/ui/player_automa_widgets.gd` and `script/scene/game/host_board.gd`:
      - Reduce unnecessary horizontal width on the left side of the player view and tighten vertical layout so Frida holding 3 owned plants fits cleanly without pushing content off the bottom of the screen.
    - In `script/scene/game/client_screen.gd`, `script/instance/ui/client_dashboard_view.gd`, and `script/instance/ui/client_map_view.gd`:
      - Fix horizontal overflow in portrait client mode so all panels, labels, and action controls fit inside the portrait viewport width.
  - *How to Test*:
    - Add or update tests in `testing/suites/gamepad_focus_tests.gd`, `testing/suites/focus_manager_tests.gd`, and `testing/suites/ui_tests.gd` verifying:
      1. Valid non-null focus is restored on the same phase view after turn progression.
      2. Frida player view with 3 plants stays within vertical bounds.
      3. Client portrait viewport has zero controls overflowing horizontal width.
    - Run `python3 testing/run_tests.py` and `python3 tools/validate_repo.py`.
    - Launch `./debug.sh` on `HOST_BOARD` and `CLIENT_PREVIEW` (portrait) to visually verify focus continuity, Frida 3-plant fit, and portrait width containment.

- [x] **10. Final Standings Hide/Inspect Toggle & Main Menu Match Timestamps**
  - *What is Needed*:
    - In `script/scene/game/host_board.gd`:
      - Add a toggle button on the Final Standings end-game overlay allowing players to hide the standings modal to inspect the final board/markets/player state and restore the standings overlay at will.
    - In `script/singleton/database.gd`, `script/singleton/game_library.gd`, and `script/scene/game/main_menu.gd`:
      - Persist `created_at` when a match is created and update `last_action_at` whenever a match action is committed.
      - Display both created time and last-action time cleanly on saved match rows in the Main Menu (handling legacy saves gracefully if timestamps are missing).
  - *How to Test*:
    - Add tests in `testing/suites/platform_tests.gd` and `testing/suites/ui_tests.gd` verifying:
      1. Final standings overlay hides and re-shows via its toggle button without losing end-game state.
      2. `created_at` and `last_action_at` are stored, updated on actions, persisted across reload, and rendered in the Main Menu list.
    - Run `python3 testing/run_tests.py` and `python3 tools/validate_repo.py`.
    - Launch `./debug.sh` on `MAIN_MENU` and `HOST_BOARD` (end-game state) to verify match timestamps and the standings hide/show toggle.
