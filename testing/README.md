# Watt Web Testing & Verification Guide

## Headless Automated Suite

Run the automated headless suite (maps and decks, base Power Grid v1 rules, Frida automa, Robots expansion, networking seat registry, default scene, audio music cycling, and orientation/responsive config) from the project root:

```bash
godot --headless --script res://testing/run_tests.gd
```

Exits with code `0` when all assertions pass and `1` on any failure.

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
