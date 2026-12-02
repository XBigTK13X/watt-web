# Watt Web Testing & Verification Guide

## Headless Automated Suite

Run the automated headless suite (maps and decks, base Power Grid v1 rules, end-to-end v1 rules enforcement, Frida & Robots full-match simulations, real ENet loopback multiplayer, save/resume, multi-gamepad routing, responsive scene layout, logging, and UI eligibility) from the project root:

```bash
python3 testing/run_tests.py
```

Always run the full test suite via `testing/run_tests.py` (which isolates `XDG_DATA_HOME` in a temporary directory and summarizes results). Never invoke `testing/RunTests.tscn` or `res://testing/run_tests.gd` with `godot` directly.

Exits with code `0` when all assertions pass and `1` on any failure.

### Headless Suites (`testing/suites/`)
- `rules_tests.gd`: Setup scaling, base Power Grid v1 checks, Frida/Robots unit checks.
- `rules_e2e_tests.gd`: End-to-end Power Grid v1 rules enforcement across Phases 1-5, Step 2/3 transitions, and end-game tie-breakers.
- `network_tests.gd`: Host/client protocol validation, public/private state isolation, seat hot-swap, and spectator client.
- `enet_loopback_tests.gd`: Real `ENetMultiplayerPeer` Host + 2 Clients over `127.0.0.1` loopback (handshake, seat claim, isolation, forged/out-of-turn rejection, disconnect/reconnect rebinding, and host-for-guest action broadcast).
- `automa_e2e_tests.gd`: Full-match Frida and Robots simulations on `germany` and `united_states` verifying invariants and structured reasoning logs.
- `integration_e2e_tests.gd`: Mid-match save/resume integrity, `InputMap` multi-gamepad routing (`0`, `1`, `2`), and responsive `HOST_BOARD` / `CLIENT_SCREEN` instantiation across landscape and portrait sizes.
- `platform_tests.gd`: Multi-gamepad bindings and map/menu music cycling.
- `logging_tests.gd`: Structured event logging and `RulesReferenceModal` filtering.
- `ui_tests.gd`: Responsive layout configuration, visual feedback ring buffer, and UI button eligibility.

## Repository & Asset Validation

Check clean-room boundaries and GDScript naming conventions:

```bash
python3 tools/validate_repo.py
```

Regenerate all clean-room graphics, sound effects, and music (then re-import into Godot and validate):

```bash
./regenerate_assets.sh --all
```

## Interactive `dev/` & `test/` Verification Scenes

Set `var FIRST_SCENE = <SCENE_CONST>` in `script/singleton/scenes.gd` and launch Godot to inspect a specific subsystem:

### `dev/`
- `CLIENT_PREVIEW` (`script/scene/dev/client_preview.gd`): Remote two-view client (Dashboard & Actions + Zoom/Pan Map Inspection) in landscape and portrait orientations.

### `test/`
- `FRAMEWORK_TEST` (`script/scene/test/framework_test.gd`): `VW` singleton wiring, `EventLog`, `Settings`, `Chrome` panels, and `Scenes.goto()`.
- `INPUT_TEST` (`script/scene/test/input_test.gd`): Keyboard, mouse, and gamepad action map + focus-ring switching.
- `DATABASE_TEST` (`script/scene/test/database_test.gd`): `germany`, `united_states`, `sample_map`, expansion map metadata, and all 3 plant decks.
- `UI_TEST` (`script/scene/test/ui_test.gd`): Clean-room 6-color house tokens, resource icons, city slot markers, and plant cards.
- `AUDIO_TEST` (`script/scene/test/audio_test.gd`): Synthesized SFX cues, map/menu music playback, and volume/mute controls.
- `NETWORK_TEST` (`script/scene/test/network_test.gd`): Host/client protocol validation, public/private state isolation, and seat hot-swap.
- `RULES_TEST` (`script/scene/test/rules_test.gd`): Setup scaling, Phases 1-5, Dijkstra pathfinding, and Frida/Robots automa turns.
- `SAVE_TEST` (`script/scene/test/save_test.gd`): Persistent game library, suspend/resume between multiple matches, and state equality checks.
