## Overarching Goal
- **Watt Web** is a clean-room Godot implementation of the original (non-Recharged) board game *Power Grid* and all of its original maps and rulesets.
- Supported control schemes:
  - Mouse and keyboard
  - Standard gamepads (any number of connected gamepads on the host)
  - Android device running in client mode (acting as a private second screen and action controller)
- **Host/Client Architecture**:
  - **Host mode**: Runs the game in a landscape tabletop layout, renders the main board, accepts local input (mouse/keyboard and any connected gamepad) to drive any player seat, and allows remote clients to join over LAN/IP. All authoritative board game state is kept and managed exclusively on the host instance.
  - **Client mode**: Thin client (including Android devices in either landscape or portrait orientation) that selects a single player seat, sends action messages to the host to commit actions for that seat only, and receives public + per-seat private state views from the host.

## Checklist Workflow
- Project action items are tracked in round directories under `checklist/round-N/*.md` in numerical order (e.g., `checklist/round-1/` for archived Round 1 items, `checklist/round-2/01-architecture-and-modularity.md`, ...).
- Before starting implementation work, check the latest active `checklist/round-N/` directory (currently `checklist/round-3/`) to find the earliest ordered file with unchecked `[ ]` items and work on the top-most unchecked item.
- Each checklist item defines both the requirement to complete and how to test that it is complete and ready for verification.
- When an item is completed, always check it off (`[x]`) in its `checklist/round-N/*.md` file and report how to verify it.
- When finishing an item, make sure `script/singleton/scenes.gd` `var FIRST_SCENE = <scene>` points to the correct scene for human verification.

## Build, Assets & Verification
- `./regenerate_assets.sh [--graphics|--sound|--music|--all]`: Generates clean-room SVG/PNG graphics, synthesized SFX, and music via `tools/build_assets.py`, re-imports into Godot, and runs `tools/validate_repo.py`.
- `./debug.sh`: Verifies generated audio assets exist and launches Godot.
- `./build_dist.sh [--release]`: Exports Linux (`dist/watt-web.x86_64`) and Android (`dist/watt-web.apk`) builds.
- `python3 testing/run_tests.py`: Runs the full automated headless test suite in an isolated data directory (exits `0` on pass, `1` on failure). Always use this script to run the test suite; never run `testing/RunTests.tscn` or `res://testing/run_tests.gd` with `godot` directly.
- `python3 tools/validate_repo.py`: Checks clean-room boundaries and GDScript naming rules.


## Requirements
- Do not use any of the real life board game images in this version of the game
- Instead translate the game details into a new implementation

## Code Standards
- Don't abbreviate words to make variable names shorter. For example, use "texture" instead of "tex"

## Retail Game Inspection (`airef/`)
- `airef/physical/map` contains photos of the real board game maps
- `airef/physical/component` contains various photos of game components
- `airef/game-rules/md` contains markdown rulebooks for the base game, expansion maps, and automa variants (`automa-frida.md`, `automa-robots.md`, `ruleset-base-game-v1.md`, etc.)
- `airef/game-rules/pdf` contains the corresponding original PDF rulebooks
- `airef/archive/` holds superseded historical references (original `dredmor` baseline, Python `automa` reference, completed specs, graphic refs, and music generation prompts). Do not traverse `airef/archive/` to understand the current Watt Web architecture; inspect the live `script/`, `scene/`, and `data/` trees instead.
