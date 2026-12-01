# 03 - Landscape Host & Landscape/Portrait Remote Clients

Ensure the host always delivers a clean landscape tabletop experience while remote clients seamlessly adapt to both landscape and portrait screens across phones and tablets.

---

- [ ] **Enforce a dedicated Landscape layout policy for Host screens**
  - *Requirement*: Decouple Host orientation scaling from Client orientation scaling in `script/singleton/vw.gd` so Host mode stays locked to landscape tabletop scaling (`1920x1080` base with `expand` aspect) and does not unexpectedly collapse into phone portrait scale (`580x1030`) when a desktop window is resized. Audit `main_menu.gd`, `match_setup.gd`, `host_board.gd`, `plant_market_panel.gd`, `resource_market_panel.gd`, and `player_summary_strip.gd` across common landscape resolutions (`1280x720`, `1920x1080`, `2560x1440`, and ultrawide `2560x1080`) so headers, turn-order houses, plant cards, resource grids, and modals never clip or overlap.
  - *Test*: Run the host in `MAIN_MENU`, `MATCH_SETUP`, and `HOST_BOARD` and resize across 16:9, 16:10, and 21:9 landscape window dimensions, confirming every panel stays legible, properly aligned, and free of horizontal overflow.

- [ ] **Build responsive Landscape and Portrait layouts for Remote Client Dashboard**
  - *Requirement*: Upgrade `script/scene/game/client_screen.gd` and `script/instance/ui/client_dashboard_view.gd` to detect and react live to orientation changes (`viewport_layout_changed`) so both portrait phones (e.g., `580x1030`, `1080x2340`) and landscape phones/tablets (e.g., `1280x720`, `2340x1080`) have first-class layouts. In landscape client mode, arrange player status/Elektro + owned plants alongside available phase actions in a balanced two-column split; in portrait client mode, stack vertically with generous touch targets and clean scrolling. Include responsive seat-selection and connection panels for both orientations.
  - *Test*: Launch `CLIENT_PREVIEW` and `CLIENT_SCREEN`, resize/rotate dynamically between portrait (`540x960`) and landscape (`960x540` and `1280x720`) during Phases 2, 3, 4, and 5, and verify all cards, Elektro badges, fuel counts, and action buttons remain fully visible and tappable with zero clipping.

- [ ] **Auto-fit and polish Client Map Inspection across orientations**
  - *Requirement*: Replace the hardcoded `_camera_offset = Vector2(40, 40)` and `_camera_zoom = 1.0` in the client map view with an automatic fit-to-viewport calculation centered on the active map regions whenever the map loads, resets, or rotates between portrait and landscape. Ensure the top zoom controls and bottom city-inspection/build bar never block interaction with edge cities on narrow portrait or short landscape screens.
  - *Test*: Open `CLIENT_PREVIEW` on both `germany` and `united_states`, switch between portrait and landscape while inspecting the Map tab, click Reset, pinch/drag/zoom, and tap edge cities to confirm clean framing and unobstructed build controls.
