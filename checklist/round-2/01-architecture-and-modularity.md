# 01 - Architecture, Modularity & Code Maintainability

Refactor oversized modules, eliminate duplicated rendering/pathfinding logic, and fix structural issues from the Python asset generators up through the Godot game project so a human can easily read and modify every subsystem.

---

- [ ] **Split oversized rules modules and deduplicate pathfinding**
  - *Requirement*: Break up `script/instance/rules/game_engine.gd` (657 lines) and `script/instance/rules/robots_expansion.gd` (554 lines) into focused, human-readable modules under `script/instance/rules/` (such as match setup, auction rules, bureaucracy/end-game, and per-phase Robot AI helpers) while keeping `GameEngine` as a clean public facade. Deduplicate the custom Dijkstra implementation in `robots_expansion.gd` (`_restricted_connection_cost`) by adding an optional pass-through filter parameter to `script/instance/rules/map_graph.gd`.
  - *Test*: Run `godot --headless --script res://testing/run_tests.gd` and `python3 tools/validate_repo.py` and confirm every file under `script/instance/rules/` is cleanly scoped, under ~400 lines, and passes all rules assertions with zero regressions.

- [ ] **Unify duplicated Host and Client map canvas views**
  - *Requirement*: `script/instance/ui/map_board_view.gd` (349 lines) and `script/instance/ui/client_map_view.gd` (260 lines) duplicate pan/zoom camera state, mouse/touch/pinch gesture handling, map base texture sync, city plaque construction, and connection drawing (with `client_map_view.gd` missing Bezier curve avoidance and Elektro badges). Extract a shared, reusable `MapCanvasView` component under `script/instance/ui/` and keep thin Host and Client wrappers for their mode-specific interactions (host build highlights/keyboard pan vs client inspect/build bar).
  - *Test*: Open `HOST_BOARD` and `CLIENT_PREVIEW` via `script/singleton/scenes.gd` and verify both Host and Client maps share identical curved connection rendering, Elektro cost badges, region dimming, and smooth pan/zoom without duplicated drawing code.

- [ ] **Modularize oversized UI panels and scene scripts**
  - *Requirement*: Refactor oversized UI scripts (`script/instance/ui/player_summary_strip.gd` at 550 lines, `script/scene/game/host_board.gd` at 499 lines, `script/instance/ui/resource_market_panel.gd` at 484 lines, `script/scene/game/match_setup.gd` at 422 lines, `script/singleton/assets.gd` at 407 lines) by extracting reusable UI widgets and helpers (e.g., player tab card builder, robot profile board widget, segmented radio row control, resource track grid, plant card builder). Keep each file focused on a single clear responsibility so layout and styling changes are easy to make.
  - *Test*: Launch `MAIN_MENU`, `MATCH_SETUP`, `HOST_BOARD`, and `UI_TEST` and verify all UI panels render and operate identically with every refactored script under ~400 lines and zero console warnings.

- [ ] **Refactor and fix Python asset generators and shell tooling (`tools/`)**
  - *Requirement*: Split `tools/render_map.py` (607 lines) into clear, readable modules under `tools/graphics/` or `tools/map_rendering/` (geometry/coastlines, relief/shading, SVG/PNG assembly). Fix the music output directory mismatch in `tools/build_assets.py` (currently writes to `asset/audio/music` while `script/singleton/audio.gd`, `build_dist.sh`, and `debug.sh` expect `asset/generated/audio/music`). Remove unreferenced legacy scripts (`tools/generate_placeholders.py`, `tools/export_base_maps.py`). Clean up shell parameter-expansion default syntax in `build_dist.sh` and `regenerate_assets.sh`.
  - *Test*: Run `./regenerate_assets.sh --all` from a clean generated directory and verify graphics, sound effects, and music all land in `asset/generated/`, Godot imports them cleanly, `./debug.sh` launches without missing-asset errors, and `python3 tools/validate_repo.py` passes.

- [ ] **Eliminate branding/naming inconsistencies and architectural coupling**
  - *Requirement*: Replace remaining stale "Wattage Web" strings (`script/scene/game/main_menu.gd` header, `script/singleton/network.gd` `DISCOVERY_MAGIC`, legacy `dist/wattage-web.*` artifacts) with consistent `Watt Web` naming. Audit singletons and rules scripts to remove hidden scene/singleton assumptions (for example, cleanly managing host networking lifecycle instead of scattering network setup across `match_setup.gd`, `game_library.gd`, and `host_board.gd`, and cleaning up unused abbreviations in variable names).
  - *Test*: Grep the repository (excluding `airef/`) for `wattage` / `WATTAGE` to confirm zero stale references, and run `godot --headless --script res://testing/run_tests.gd` plus `python3 tools/validate_repo.py` with zero errors.
