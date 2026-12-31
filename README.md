# Watt Web

A unofficial reimplementation of the board game Power Grid.

# Why?

I kicked around the idea of making Power Grid on Board Game Arena, but the publisher told me no because they were making a standalone digital implementation. Then that game released on Steam and was perhaps one of the worst board game apps I have ever used. So here we are, making our own little unofficial way to play.

# Credits

Controller icons from kenney.nl

# Adding a New Map

## Where do I edit map data?

Edit `tools/game_data/maps/*.json` and run `./regenerate_assets.sh`. It converts normalized city positions to pixels in `data/maps/` and rebuilds graphics for enabled game maps. The game loads the generated JSON files.

Use germany.json or united_states.json as your reference.

- regions defines region names, colors and boundaries.
- region_connections defines neighboring regions.
- cities defines city IDs, names, region assignments and positions.
- connections defines city pairs, directions and connection costs. Enter each connection once. The game automatically creates the reverse connection.
- automa_start_cities defines AI starting cities.
- player_count_info and start_resources define map-specific setup rules.

Set `"enabled": true` when a map is ready to play. Both the game and the renderer treat a missing flag as enabled and skip development maps by default. Use `./regenerate_assets.sh --maps italy` to render a specific map regardless of its flags.

## Region labels

Region labels are intentionally hidden on the board and in the region picker. Landlocked regions can be difficult to identify with labels outside the map. Keep `SHOW_REGION_LABELS` in `tools/map_rendering/labels.py` disabled until explicitly requested. The generator retains the placement code and optional label coordinates.

## Does Frida use the automa start cities?

Yes. Frida’s building logic uses automa_start_cities for her first city, keyed by her card’s compass direction.

If the entry is missing or the city is unavailable, she automatically selects the legal city farthest in the opposite direction. For example, a north card starts her at the southernmost available city.