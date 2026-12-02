# 03 - Resources & Power Plants Rework

Rework of power plant resource ownership, card slot UI, Resource Market cart allocation, max-plant replacement with automatic resource shifting, and Bureaucracy hybrid fuel spend allocation based on `airef/resources-and-plants.md`.

---

## Architecture Notes

- **Authoritative per-plant storage**: Each player dictionary stores `plant_resources` keyed by stringified plant number (for JSON save/load and ENet sync safety), mapping to an ordered array of resource strings up to `plant.fuel_cost * 2` entries (e.g. `player.plant_resources["5"] = ["coal", "coal", "oil"]`). `player.stored_resources` is retained as a synchronized aggregate count derived from `plant_resources` for market restock calculations, history logs, and backward compatibility.
- **Shared owned plant card widget**: A reusable `OwnedPlantCard` control (`script/instance/ui/owned_plant_card.gd`) renders a vertical column of `fuel_cost * 2` resource slot pips to the left of the full plant card art (0 pips for ecological plants). Every slot pip supports empty, stored resource, and green-checkmark selected/staged states, plus optional click/gamepad focus handling.
- **Host & Client parity**: All new state fields (`plant_resources`, `pending_plant_replacement`) and protocol parameters (`plant_number` / `placements` on `buy_resource`, `ACTION_REPLACE_PLANT`, `fuel_allocations` on `power_plants`) are synced in `host_board.gd` and handled identically on `client_screen.gd` / `client_dashboard_view.gd`.

---

## Checklist

- [ ] **Per-plant resource ownership data model, rules, and network sync**
  - *Requirement*:
    - Add `plant_resources = {}` to initial player dictionaries in `script/instance/rules/match_setup_rules.gd`.
    - Extend `script/instance/rules/resource_market.gd` with per-plant helpers:
      - `plant_storage_capacity(plant_definition)` (`0` if `is_ecological`, else `int(plant_definition.fuel_cost) * 2`).
      - `plant_accepts_resource(plant_definition, resource_type)` (checks `accepted_fuels` / `fuel_type`).
      - `ensure_plant_resources(player, deck_id)` (ensures every owned plant has an entry in `player.plant_resources`, removes stale entries for unowned plants, and lazily migrates legacy saves/tests that only set `stored_resources` without `plant_resources` by distributing stored tokens onto compatible owned plants).
      - `sync_stored_resources_from_plants(player)` (recomputes `player.stored_resources` totals from `player.plant_resources`).
      - `can_store_resource_on_plant(player, deck_id, plant_number, resource_type, add_amount = 1)` and `find_valid_plants_for_resource(player, deck_id, resource_type)`.
      - `add_resource_to_plant(player, deck_id, plant_number, resource_type)` (stores on `plant_number`, or on the first valid plant if `plant_number <= 0`, then calls `sync_stored_resources_from_plants`).
      - Update `can_store_resource(player, deck_id, resource_type, add_amount = 1)` and `clamp_stored_resources(player, deck_id)` to operate against per-plant slots and keep `stored_resources` in sync.
    - Update `GameEngine._handle_buy_resource` (`script/instance/rules/game_engine.gd`) to accept optional `plant_number` (int) or `placements` (array of `{ resource, plant_number }`) in `parameters`. Validate that each target plant is owned by the player, accepts the resource type, and has free slot capacity; deduct Elektro, place each token onto the target plant's `plant_resources` array, and sync `stored_resources`. Keep fallback placement onto the first valid plant when `plant_number` is omitted so existing callers and automa remain valid.
    - Update `script/instance/rules/robot_phase_helpers.gd` (`_buy_cheapest_token_for_plant` and `execute_phase_three_with_report`) to store purchased tokens onto specific plants via `ResourceMarket.add_resource_to_plant`.
    - Sync `plant_resources` in `script/scene/game/host_board.gd` (`_provide_network_state`, both `public_players` and `private_state`) and merge it in `script/scene/game/client_screen.gd` (`_build_merged_client_state`).
  - *Test*: Run headless unit tests verifying that buying coal with a target `plant_number` stores it specifically on that plant, rejects storing on an incompatible or full plant, updates `stored_resources` totals accurately, migrates a legacy `stored_resources`-only player state cleanly, and round-trips `plant_resources` through `state_sync` JSON normalization.

- [ ] **Create reusable `OwnedPlantCard` component with left slot pips and green checkmark overlay**
  - *Requirement*:
    - Create `script/instance/ui/owned_plant_card.gd` (extending `Control` / `HBoxContainer`) that displays:
      - A vertical slot column (`VBoxContainer`) to the **left** of the plant card art containing exactly `fuel_cost * 2` slot pips (e.g., 4 pips for a plant costing 2 coal, 6 pips for a plant costing 3 fuel, 0 pips for an ecological plant), sized dynamically so all pips align cleanly beside the card height.
      - Each slot pip renders one of three states:
        1. **Empty**: visible empty socket pip (recessed rounded border/circle) showing available storage space.
        2. **Stored**: resource icon (`VW.Assets.get_resource_texture(resource_type)`) filling the pip.
        3. **Checked (staged or selected to spend)**: resource icon overlayed with a crisp, high-contrast green checkmark badge/overlay control.
      - The full plant card visual (`VW.Assets.build_plant_card(plant_definition, deck_id, card_size)`) to the right of the slot column, with optional selection border/status footer.
    - Support interactive modes with signals:
      - `pip_activated(plant_number, slot_index, slot_data)` when an interactive pip (e.g., a green-checkmark staged pip in Resource Market, or a stored fuel pip on a hybrid plant in Bureaucracy) is clicked or confirmed via gamepad.
      - `card_activated(plant_number)` when the plant card itself is clickable (e.g., selecting a plant to replace in Phase 2, or toggling a plant to power in Phase 5).
    - Wire `VW.Chrome.attach_focus_ring()` and `VW.Chrome.pass_drag_to_scroll()` on interactive pip buttons and card buttons, setting `focus_mode = Control.FOCUS_ALL` only when interactive and `Control.FOCUS_NONE` when non-interactive/disabled.
  - *Test*: Instantiate `OwnedPlantCard` in a UI test and in-game for a 2-coal plant (4 pips), a 3-oil plant (6 pips), a hybrid plant with mixed resources + checked pips, and an ecological plant (0 pips); verify left-side pip count, empty/stored/checked visuals, click/gamepad activation signals, and no clipping or layout overflow.

- [ ] **Move payout summary panel from Plant Market tab to Bureaucracy tab**
  - *Requirement*:
    - Remove `_build_payments_card()`, `_SlantedCellBackground`, `_payments_grid`, and its responsive column logic from `script/instance/ui/plant_market_panel.gd`.
    - Add the `PAYMENTS (Bureaucracy Income)` card and responsive `_payments_grid` column sizing (`7` / `5` / `3` columns based on viewport width) into `script/instance/ui/bureaucracy_panel.gd`, placed cleanly inside a scrollable layout so owned plants, Power Cart, and the payout table all remain accessible without crowding on both landscape and portrait viewports.
    - Ensure the Bureaucracy cart reset button (`_clear_button`) is labeled `"Reset"` (consistent with other panels).
  - *Test*: Launch `HOST_BOARD` (`./debug.sh`), open the `Plant Market` tab and verify the `PAYMENTS (Bureaucracy Income)` table is gone; open the `Bureaucracy` tab and verify the full 0 to 20+ payout table renders cleanly at both desktop landscape and narrow widths.

- [ ] **Show full owned plant cards with resource slots beneath the Plant Market and across player views**
  - *Requirement*:
    - Replace the compact text-badge strip in `script/instance/ui/plant_market_panel.gd` (`_refresh_owned_summary`) so the section beneath the Actual/Futures market renders full `OwnedPlantCard` widgets for every plant owned by the active player (or the client's bound seat when `_restricted_seat_index >= 0`), displaying each plant's full card art and left resource slot column with empty and filled pips.
    - Update `script/instance/ui/player_summary_strip.gd` and `script/instance/ui/client_dashboard_view.gd` to render owned plants using `OwnedPlantCard` backed directly by `player.plant_resources` instead of heuristic resource-stacking badges (`PlayerAutomaWidgets._allocate_resources_to_plants`).
  - *Test*: Start a match where players own 1 to 3 plants with stored resources, inspect the `Plant Market` tab (Host and Client), `Players` tab, and Client `Dashboard`, and confirm full plant cards with accurate left-side empty and filled resource pips appear beneath the Plant Market and update immediately after buying plants or resources.

- [ ] **Rework Resource Market cart to show owned plants, green-checkmark staged pips, and click-to-cycle**
  - *Requirement*:
    - Refactor `script/instance/ui/resource_market_panel.gd` to track staged cart items as per-plant placements (`_pending_placements`, an array of `{ id, resource, plant_number }`) instead of only flat counts per resource type, deriving per-resource counts and simulated market pricing from `_pending_placements`.
    - Render the acting player's owned plants inside the Resource Market `Order Cart` panel using `OwnedPlantCard`:
      - Already-owned resources on each plant display as normal resource icons in the left slot column.
      - Unused slots display as empty pips.
      - When the player adds a resource to the cart from the market grid, find the first owned plant (in display order) that accepts that resource type and has an empty pip (accounting for committed + already-staged items), and display the staged resource in that pip with the resource symbol overlayed with a **green checkmark**.
    - Implement click-to-cycle on green-checkmark pips:
      - When multiple owned plants can accept that resource type, clicking (or pressing gamepad Confirm on) a green-checkmark staged pip moves that staged resource to the next valid owned plant with an available empty pip in wrap-around order and refreshes the cart UI (restoring gamepad focus to the moved pip or its card).
      - When no other owned plant can accept or fit that resource, clicking is a safe no-op.
    - Update `purchase_requested` emission in `resource_market_panel.gd` and handlers in `script/scene/game/host_board.gd` (`_on_resource_purchase_requested`) and `script/scene/game/client_screen.gd` (`_on_resource_purchase_requested`) to submit the explicit per-plant placements (`ACTION_BUY_RESOURCE` with `plant_number` or `placements`) before `ACTION_PASS_PHASE`.
    - Clicking `Reset` clears `_pending_placements` and reverts all green-checkmark pips back to empty pips.
  - *Test*: Enter Phase 3 on Host and Client with a player owning two plants that both accept Coal (e.g., a Coal plant and a Coal/Oil hybrid plant). Add Coal to the cart and verify it appears with a green checkmark on the first valid plant's empty pip; click the green-checkmark Coal pip and verify it cycles to the second compatible plant; click `Reset` to verify rollback; re-add, cycle to the desired plant, click `Purchase`, and verify the committed resource is stored on that exact plant in `player.plant_resources` and shown on all tabs.

- [ ] **Interactive max-plants replacement picker with automatic resource shifting**
  - *Requirement*:
    - Add `ACTION_REPLACE_PLANT = "replace_plant"` to `script/instance/network/protocol.gd` (`VALID_ACTIONS`) and wire it in `GameEngine.apply_action` (`script/instance/rules/game_engine.gd`) and `host_board.gd` (`_legal_actions_for_seat`).
    - Implement `ResourceMarket.shift_resources_from_discarded_plant(player, deck_id, discarded_resources)` in `script/instance/rules/resource_market.gd`: iterates through each resource token that was stored on the discarded plant and moves it onto the first remaining owned plant (including the newly acquired plant) that accepts that fuel type and has free capacity; any unplaceable tokens are returned to the supply. Calls `sync_stored_resources_from_plants(player)` and returns `{ shifted = ..., discarded = ... }`.
    - Update `AuctionRules._complete_auction` (`script/instance/rules/auction_rules.gd`):
      - For human players who already own `max_plants`, do not auto-discard `plants[0]`. Instead, set `state["pending_plant_replacement"] = { active = true, seat_index = winner_seat, new_plant_number = plant_number, cost = paid_cost }`, pause auction turn advancement, and return `pending_plant_replacement.seat_index` from `GameEngine.active_seat(state)` until `ACTION_REPLACE_PLANT` is submitted.
      - Add `AuctionRules._handle_replace_plant(state, seat_index, parameters, engine)` to validate `discard_plant_number` is owned, deduct `cost` Elektro, capture and remove `discard_plant_number` (and its `plant_resources`), add `new_plant_number`, auto-shift the discarded plant's resources via `shift_resources_from_discarded_plant`, clear `pending_plant_replacement`, record history (noting replaced plant and shifted/returned fuel), draw replacement plant in market, and advance Phase 2 turn.
      - For `automa_robots` at `max_plants`, keep automatic discard of the lowest plant and call `shift_resources_from_discarded_plant` so robot resources shift cleanly too.
    - Include `pending_plant_replacement` in `host_board.gd` `_provide_network_state` (`public_state`) and initialize `pending_plant_replacement = { active = false }` in `match_setup_rules.gd`.
    - Update `script/instance/ui/plant_market_panel.gd` (and `script/instance/ui/client_dashboard_view.gd` / `host_board.gd` / `client_screen.gd`):
      - When `pending_plant_replacement.active` is true for the active local/client seat, show a prominent prompt banner (`"Plant limit reached! Pick an owned plant to replace with Plant #X"`) with a preview of the won plant, disable market nomination cards, make each owned `OwnedPlantCard` beneath the market clickable/focusable with a highlighted border, and automatically move gamepad focus to the first owned plant card.
      - Clicking an owned plant emits `plant_replacement_selected(discard_plant_number)` and submits `ACTION_REPLACE_PLANT`.
  - *Test*: Give a human player 3 plants (e.g., Coal plant #4 with 2 coal, Hybrid plant #5 with 0 fuel, Oil plant #7 with 2 oil) and win a 4th plant in Phase 2 (on both Host and Client). Verify the replacement prompt appears, selecting Plant #4 replaces it with the new plant, and the 2 coal from Plant #4 automatically shift onto Plant #5 (or any compatible plant with capacity, including the newly bought plant), while incompatible/overflow resources are discarded cleanly and logged in Action Log.

- [ ] **Per-plant Bureaucracy powering and hybrid resource spend allocation UI**
  - *Requirement*:
    - Update `script/instance/rules/bureaucracy_rules.gd`:
      - Enforce that each plant can only power using resources stored on **that specific plant** (`player.plant_resources[str(plant_number)]`), never borrowing fuel stored on other plants.
      - Extend `ACTION_POWER_PLANTS` (`_handle_power_plants`) and `preview_power_plants(state, seat_index, selected_plants, fuel_allocations = {})` to accept optional `fuel_allocations` mapping `str(plant_number)` to an array of fuel strings (or fuel-count dictionary) to burn from that plant.
      - Validate provided `fuel_allocations` against the plant's `fuel_cost`, `accepted_fuels`, and actual stored resources on that plant; fall back to default deterministic consumption from that plant's stored resources when `fuel_allocations` is omitted (e.g., automa or non-hybrid plants).
      - Deduct the exact burned tokens from each plant's `plant_resources` array and call `ResourceMarket.sync_stored_resources_from_plants(player)`.
    - Update `script/instance/ui/bureaucracy_panel.gd` and `script/instance/ui/client_dashboard_view.gd`:
      - Render owned plants using `OwnedPlantCard` with their left resource slot pip column.
      - Clicking an owned plant card toggles powering that plant on/off (only enabled if ecological or if that specific plant holds at least `fuel_cost` stored resources).
      - When a plant is selected to power, mark the chosen `fuel_cost` stored pips on that plant with the **green checkmark overlay** (reusing the same checkmark visual as the Resource Market cart).
      - For **hybrid plants** holding more than `fuel_cost` resources with multiple fuel types (e.g., 2 coal + 1 oil on a cost-2 hybrid), make the stored resource pips interactive: clicking an unchecked stored resource pip selects it with a green checkmark (shifting a checkmark off another checked pip if already at `fuel_cost`, or toggling selection cleanly while keeping `selected_count == fuel_cost` required before powering), so the player can allocate the exact coal/oil or garbage/oil mix to spend.
      - Update `power_plants_requested` signal in `bureaucracy_panel.gd` and handlers in `host_board.gd` / `client_dashboard_view.gd` / `client_screen.gd` to pass `{ plants = selected_plants, fuel_allocations = allocations }`.
  - *Test*: Enter Phase 5 with a hybrid plant (#5, cost 2) holding 2 Coal and 2 Oil (and a pure plant with fuel). Verify toggling the pure plant checks its required fuel pips; toggle the hybrid plant on, click its pips to switch between `2 Coal`, `1 Coal + 1 Oil`, and `2 Oil` (confirming green checkmarks update immediately), click `Power`, and verify only the exact checked resources are removed from that hybrid plant while unchecked resources remain stored on it. Test on both Host and Client.

- [ ] **Automated headless rules, UI, gamepad, and ENet regression tests**
  - *Requirement*:
    - Update existing tests affected by per-plant storage, payout panel relocation, and human max-plant replacement (`testing/suites/rules_tests.gd`, `testing/suites/rules_e2e_tests.gd`, `testing/suites/ui_tests.gd`, `testing/suites/gamepad_focus_tests.gd`, `testing/suites/enet_loopback_tests.gd`).
    - Add targeted regression assertions covering:
      1. Per-plant resource purchase, rejection when target plant is full/incompatible, and legacy `stored_resources` migration.
      2. `OwnedPlantCard` slot pip counts (`fuel_cost * 2`, `0` for ecological) and green-checkmark overlay states.
      3. Payout summary grid present in `BureaucracyPanel` and removed from `PlantMarketPanel`.
      4. `PlantMarketPanel` rendering full owned `OwnedPlantCard`s beneath the market.
      5. `ResourceMarketPanel` default placement on first valid plant, click-to-cycle moving the green-checkmark staged resource to the next valid plant, `Reset`, and `Purchase` committing to the chosen plant.
      6. Human max-plant auction win entering `pending_plant_replacement`, `ACTION_REPLACE_PLANT` replacing the chosen plant, and automatic resource shifting to remaining/new compatible plants (with overflow discarded).
      7. `BureaucracyRules` & `BureaucracyPanel` enforcing per-plant fuel ownership and burning exact player-allocated fuel on hybrid plants over both Host and ENet Client sync.
    - Verify `script/singleton/scenes.gd` `FIRST_SCENE` points to `MAIN_MENU` (or appropriate verification scene) when finished.
  - *Test*: Run `godot --headless --script res://testing/run_tests.gd` and `python3 tools/validate_repo.py` and confirm both exit `0` with zero failures or warnings.
