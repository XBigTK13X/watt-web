# Extracting a board from a photo

Run from the project root with the dependencies in `tools/pyproject.toml`. The Italy recipe uses pixel coordinates from the original 5546 × 7621 scan.

```bash
mkdir -p work
uv run --project tools python tools/extract_map.py airef/physical/map/stitch/italy.jpg tools/map_extraction/italy.json --output work/italy.json
```

Review the normalized output against `tools/game_data/maps/italy.json`. That file supplies the existing game settings and is the source for `tools/sync_godot_data.py`, which converts city positions to pixels in `data/maps/` and updates the render sizes.

Each source map's `editions` array lists the published Power Grid editions that include the map. Use `"original"`, `"recharged"` or both in that order. The development sample uses `[]`. Compatibility alone does not count as a release. For example, [Quebec and Baden-Württemberg](https://2f-games.com/2f-spiele/power-grid-game-family/power-grid-quebec-baden-wuerttemberg-limited-expansion/) work with Recharged but were published as a classic expansion. The standalone Deluxe game is outside this field's scope.

## Australia and comparison previews

Run the extraction against the 7862 × 5353 stitched scan. After reviewing the output, copy it to `tools/game_data/maps/australia.json` to update the source map.

```bash
mkdir -p work
uv run --project tools python tools/extract_map.py airef/physical/map/stitch/australia.jpg tools/map_extraction/australia.json --output work/australia.json
```

Render the source map explicitly while Australia is disabled. The preview uses the rendered layers in `tools/dist/` and the photos in `airef/` via relative paths. Open `work/mapcompare/australia-comparison.html` locally. Drag or scroll either panel to move both views, or select a city to inspect its neighbors and costs.

```bash
uv run --project tools python tools/render_map.py --maps australia
uv run --project tools python tools/preview_map.py australia
```

The scan cuts through Launceston. The lower part of its plaque gives its center. Hobart and the 5-cost link to Launceston come from `airef/physical/map/web/australia.jpg`, rotated 180 degrees to match the stitch. The preview shows this reference above the scan. Sydney A and Melbourne A are the upper spaces in the scan. Their B spaces are immediately below. The graph records the three separate printed networks. The general 20-cost building rule belongs to gameplay.

## Baden-Wurttemberg

The recipe uses the 1937 × 2666 web photo. It scales the photo by three before detection so the cost rings and city plaques are comparable in size to those in the stitched scans. The five border cities use a different plaque design, so the recipe records their centers separately. Mannheim and Ludwigshafen share an unnumbered connection.

```bash
mkdir -p work
uv run --project tools python tools/extract_map.py airef/physical/map/web/baden-wurtenberg.jpg tools/map_extraction/baden_wurttemberg.json --output work/baden_wurttemberg.json
```

## China

The recipe scales the 2580 × 1856 web photo by three. The unnumbered links between Shenyang and Fushun and between Tangshan and Tianjin each cost zero. Haikou is on Hainan, recorded as an island in the yellow region.

```bash
mkdir -p work
uv run --project tools python tools/extract_map.py airef/physical/map/web/china.jpg tools/map_extraction/china.json --output work/china.json
```

## Korea

The recipe scales the 1965 × 2367 web photo by three. The northern end of the board is farther from the camera, so the same price can appear in different ring sizes. The recipe sets `match_costs_across_radii` to compare each normalized numeral with all price examples. It records three faint price labels in `additional_routes` and five unnumbered links in `free_routes`.

```bash
mkdir -p work
uv run --project tools python tools/extract_map.py airef/physical/map/web/korea.jpg tools/map_extraction/korea.json --output work/korea.json
```

## Japan

The recipe scales the 2816 × 2112 web photo by three. It uses the dark outlines of the price circles and includes 20 manually reviewed city centers and 10 numbered routes missed by detection. The three unnumbered links cost zero.

Hokkaido shares the orange region with northern Honshu. The headland and inlet near Aomori appear twice in the photo. Matching them places Hakodate northeast of Aomori across the strait. The recipe moves Hokkaido and its three cities together and assigns the printed 15-cost circle to one ordinary Aomori to Hakodate connection.

```bash
uv run --project tools python tools/extract_map.py airef/physical/map/web/japan.jpg tools/map_extraction/japan.json --output work/japan.json
```

## Russia

The recipe scales the 2816 × 2112 web photo by three and uses the English names on the upper line of each city label. Kaliningrad belongs to the same region as Moscow. The two unnumbered links, Moscow to Yaroslavl and Tula to Ryazan, cost zero.

The photo shows 89 numbered routes. The recipe matches 79 price circles, records the other 10 routes in `additional_routes` and adds the reviewed centers of Murmansk, St. Petersburg and Kaliningrad.

```bash
uv run --project tools python tools/extract_map.py airef/physical/map/web/russia.jpg tools/map_extraction/russia.json --output work/russia.json
```

## Europe

The recipe scales the 2048 × 1377 expansion photo by four. It detects all 49 cities across seven regions and reads 61 price circles. The photo is angled and soft near the edges, so the recipe supplies 43 more numbered connections in `additional_routes`. The 18-cost line from London ends at Randstad.

The [Europe references](../../airef/physical/map/hunt/europe/README.md) include a Deluxe photo for resolving blurred labels and 14 independent cost checks. The expansion photo determines region colors and placement.

```bash
uv run --project tools python tools/extract_map.py airef/physical/map/web/europe.jpg tools/map_extraction/europe.json --output work/europe.json
uv run --project tools python tools/render_map.py --maps europe
uv run --project tools python tools/preview_map.py europe
```

## Middle East

The recipe scales the 1000 × 1364 web photo by eight and frames the playable area between rows 170 and 1170 of the original. It detects 42 cities and 84 numbered connections. The [aligned Tesera photo](../../airef/physical/map/hunt/middle_east/README.md) clarifies the labels and confirms the 9-cost connection between Doha and Abu Dhabi.

```bash
uv run --project tools python tools/extract_map.py airef/physical/map/web/middle-east.jpg tools/map_extraction/middle_east.json --output work/middle_east.json
uv run --project tools python tools/render_map.py --maps middle_east
uv run --project tools python tools/preview_map.py middle_east
```

## North America

The recipe scales the 2048 × 1402 expansion photo by four. It detects 47 city spaces and 76 price circles. The reviewed coordinates add Edmonton and Calgary, and `additional_routes` supplies 21 numbered connections. All 12 [cost checks](../../airef/physical/map/hunt/north_america/cost-checks.csv) agree with the extracted costs.

New York and Mexico City each have an upper space A and a lower space B joined at zero cost. The expansion photo shows the 11-cost line from Pittsburgh entering New York B. The 10-cost line from Guadalajara meets the divider between the Mexico City spaces, so the recipe assigns it to B along the line of approach. The 17-cost line from Monterrey enters A.

```bash
uv run --project tools python tools/extract_map.py airef/physical/map/web/north-america.jpg tools/map_extraction/north_america.json --output work/north_america.json
uv run --project tools python tools/render_map.py --maps north_america
uv run --project tools python tools/preview_map.py north_america
```

## Quebec

The recipe scales the 1000 × 719 web photo by eight. It detects 42 cities and 56 price circles. The [aligned screenshot](../../airef/physical/map/hunt/quebec/README.md) confirms the 3-cost link from Repentigny to the Montréal hub. The board has nine unnumbered links, including four in Montréal and three in Québec.

The printed routes end at shared hubs. The recipe assigns each route to a city on the side it approaches. Lachute connects to Laval, Repentigny to Longueuil, Vaudreuil-Dorion to Pointe-Claire and Brossard to Montréal. At the Québec hub, Jonquière, St-Siméon and Shawinigan connect to Charlesbourg, Trois-Rivières and Victoriaville to Beauport, and Montmagny and St-Georges to Québec. Select **Align city insets** in the comparison to place the two printed groups over their hubs.

```bash
uv run --project tools python tools/extract_map.py airef/physical/map/web/quebec.jpg tools/map_extraction/quebec.json --output work/quebec.json
uv run --project tools python tools/render_map.py --maps quebec
uv run --project tools python tools/preview_map.py quebec
```

## South Africa

The recipe scales the 1390 × 1000 web photo by eight. It detects 29 domestic spaces and 57 numbered routes. The six [international flags](../../airef/physical/map/hunt/south_africa/README.md) are recorded as single spaces named for the neighboring countries. Their printed cost of 30 includes the house. The one-player limit and building cost exception belong to the rules.

Cape Town, Durban, Johannesburg and Pretoria each have an upper space A and a lower space B linked at zero cost. Where lines meet near a divider, the recipe assigns Mbombela to Pretoria A, Rustenburg to Pretoria B, Germiston to Johannesburg A and Klerksdorp to Johannesburg B. The 26-cost line runs from Springbok to De Aar.

```bash
uv run --project tools python tools/extract_map.py airef/physical/map/web/south-africa.jpg tools/map_extraction/south_africa.json --output work/south_africa.json
uv run --project tools python tools/render_map.py --maps south_africa
uv run --project tools python tools/preview_map.py south_africa
```

## Preparing a recipe

- Start with `city_template` as the center x, center y, width and height of one city plaque. Include the repeated house slots. Set `city_threshold` for normalized correlation.
- Set `scan_filename` when the photo name differs from the map ID plus `.jpg`, as with `central-europe.jpg`. The preview looks in `airef/physical/map/stitch` unless `scan_folder` names another folder under `airef/physical/map`.
- Set `scan_scale` to an integer enlargement factor for smaller photos. Use scaled pixel coordinates for all measurements, including padding and supplement bounds.
- For a displaced inset, trace its `outline` in the source photo. Set `inset.transform` to a two-row affine matrix mapping scaled scan coordinates `[x, y, 1]` to the aligned position. Detection and region membership use the original scan. The comparison preview clips the rest of the photo to `inset.main_outline` and applies the same transform to the inset. Use `view_box` to frame the assembled map as left, top, width and height.
- For groups of cities printed separately from their regions, use `city_insets`. Each entry has `bounds` in scaled pixels as left, top, width and height, and a two-row affine `transform`. The extractor moves those centers before matching routes and assigning regions, keeping the original detection order for city names.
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
