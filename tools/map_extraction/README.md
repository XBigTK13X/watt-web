# Extracting a stitched board

Run from the project root with the dependencies in `tools/pyproject.toml`. The Italy recipe uses pixel coordinates from the original 5546 × 7621 scan.

```bash
mkdir -p work
uv run --project tools python tools/extract_map.py airef/physical/map/stitch/italy.jpg tools/map_extraction/italy.json --output work/italy.json
```

Review the normalized output against `tools/game_data/maps/italy.json`. That file supplies the existing game settings and is the source for `tools/sync_godot_data.py`, which converts city positions to pixels in `data/maps/` and updates the render sizes.

## Preparing a recipe

- Start with `city_template` as the center x, center y, width and height of one city plaque. Include the repeated house slots. Set `city_threshold` for normalized correlation.
- Measure `ring_radii` at the bright bands between the dark outlines around costs. Set `ring_threshold` for the brightness difference between a band and its outlines.
- Run with `--detect-only` to get city centers, cost circles and candidate routes. Each route contains two zero-based city indices and corresponds to the ring at the same index. Check these against the scan, especially where several lines run close together.
- Set `id` to the existing map ID and choose `render_size` for the game. Record `expected_rings` and one ring center per printed value in `cost_examples`. The extractor compares each numeral with the samples for its ring size.
- Trace simplified region polygons in scan pixels. Labels are intentionally hidden. An optional `label` point records a preferred position for future use. Regions are numbered in list order. List city names within each region in detection order, top to bottom and then left to right for ties.
- Use `route_corrections` to replace guessed endpoints by ring center and city names. Put unnumbered links in `free_routes`. Run again without `--detect-only` and review the results.

Compass directions and Automa starts use the rendered coordinates. Each starting city lies furthest opposite the direction of travel, following the game's placement rule.
