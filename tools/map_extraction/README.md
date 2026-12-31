# Extracting a stitched board

Run from the project root with the dependencies in `tools/pyproject.toml`. The Italy recipe uses pixel coordinates from the original 5546 × 7621 scan.

```bash
mkdir -p work
uv run --project tools python tools/extract_map.py airef/physical/map/stitch/italy.jpg tools/map_extraction/italy.json --output work/italy.json
```

Review the normalized output against `tools/game_data/maps/italy.json`. That file supplies the existing game settings and is the source for `tools/sync_godot_data.py`, which converts city positions to pixels in `data/maps/` and updates the render sizes.

## Australia and comparison previews

Run the extraction against the 7862 × 5353 stitched scan. After reviewing the output, copy it to `tools/game_data/maps/australia.json` to update the source map.

```bash
mkdir -p work
uv run --project tools python tools/extract_map.py airef/physical/map/stitch/australia.jpg tools/map_extraction/australia.json --output work/australia.json
```

Render the source map explicitly while Australia is disabled. The preview uses the rendered layers in `tools/dist/` and the photos in `airef/` via relative paths. Open `work/australia-comparison.html` locally. Drag or scroll either panel to move both views, or select a city to inspect its neighbors and costs.

```bash
uv run --project tools python tools/render_map.py --maps australia
uv run --project tools python tools/preview_map.py australia
```

The scan cuts through Launceston. The lower part of its plaque gives its center. Hobart and the 5-cost link to Launceston come from `airef/physical/map/web/australia.jpg`, rotated 180 degrees to match the stitch. The preview shows this reference above the scan. Sydney A and Melbourne A are the upper spaces in the scan. Their B spaces are immediately below. The graph records the three separate printed networks. The general 20-cost building rule belongs to gameplay.

## Preparing a recipe

- Start with `city_template` as the center x, center y, width and height of one city plaque. Include the repeated house slots. Set `city_threshold` for normalized correlation.
- Set `scan_filename` when the stitched image name differs from the map ID plus `.jpg`, as with `central-europe.jpg`.
- Measure `ring_radii` at the bright bands between the dark outlines around costs. For dark bands on a light background, set `dark_rings` to `true`. Set `ring_threshold` for the brightness difference between a band and its outlines.
- Run with `--detect-only` to get city centers, cost circles and candidate routes. Each route contains two zero-based city indices and corresponds to the ring at the same index. Check these against the scan, especially where several lines run close together.
- List false detections in `ignored_rings` as pixel centers `[x, y]`. France has six circular details near cities that resemble cost labels. The extractor excludes them before matching routes and checking `expected_rings`.
- Set `id` to the existing map ID and choose `render_size` for the game. Record `expected_rings` and one ring center per printed value in `cost_examples`. The extractor compares each numeral with the samples for its ring size.
- For a damaged price label, use `cost_corrections` with entries of the form `[x, y, cost]` after verifying the value. In Brazil, the seam crosses the Curitiba to Porto Alegre price. The full board in `airef/physical/map/web/brazil.jpg` confirms the cost of 11.
- Trace simplified region polygons in scan pixels. Labels are intentionally hidden. An optional `label` point records a preferred position for future use. Regions are numbered in list order. List city names within each region in detection order, top to bottom and then left to right for ties.
- Use `islands` for additional polygons in the same region. For cropped boards, `top_padding` extends the canvas above the scan, so positions in that margin have negative scan coordinates. The preview uses `supplement.bounds` in scan pixels as left, top, width and height.
- Use `additional_cities` for reviewed centers missing from detection and `additional_routes` for missing links with a known cost. The extractor sorts all centers together. Set `expected_components` when the printed graph has more than one connected network.
- Use `route_corrections` to replace guessed endpoints by ring center and city names. Put unnumbered links in `free_routes`. Run again without `--detect-only` and review the results.

Compass directions and Automa starts use the rendered coordinates. Each starting city lies furthest opposite the direction of travel, following the game's placement rule.
