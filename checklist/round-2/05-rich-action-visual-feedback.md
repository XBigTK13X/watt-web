# 05 - Rich Visual Feedback for Game Actions

Replace reliance on a single bottom toast with immediate, in-context visual feedback across the Host board and all connected Clients whenever any player or automa takes an action.

---

- [ ] **Emit structured action-feedback events in authoritative game state**
  - *Requirement*: Enrich `last_action_event` (and keep a short sequence-indexed ring buffer of recent events so multi-step automa turns do not drop earlier feedback) with structured visual targets: `action_type`, `seat_index`, `player_color`, `plant_number`, `city_id`, `connection_path`, `resources_delta`, `elektro_delta`, `powered_plants`, `powered_cities`, `phase_changed`, and `step_changed`. Include these recent events in `state_sync` so both Host and all Clients animate the exact same actions.
  - *Test*: Perform actions across Phases 2, 3, 4, and 5 and inspect the emitted event payloads (in `RULES_TEST` or headless verification) to confirm every action populates its visual target fields accurately.

- [ ] **Add in-context visual animations on the Host board**
  - *Requirement*: Trigger targeted, non-blocking visual feedback inside the relevant Host panels alongside the action log:
    - **Map (`MapBoardView`)**: Expanding player-colored ring/pulse and house drop-in scale bounce on the newly built city, brief highlight of the connecting route, and a floating `-XX E` cost badge.
    - **Plant Market (`PlantMarketPanel`)**: Glowing highlight on a newly nominated plant, pulse/flash on the bid amount when raised, and a colored win/claim burst when a plant is awarded or replaced.
    - **Resource Market (`ResourceMarketPanel`)**: Cell flash/pop on the exact resource price bins purchased by a player or removed by Frida, with a floating quantity/cost delta.
    - **Players & Top Bar (`PlayerSummaryStrip` & `host_board.gd`)**: Floating `+XX E` / `-XX E` Elektro delta badges, power-up glow on fired plants in Phase 5, turn-order house shift pulse, and a distinct Phase/Step transition banner.
  - *Test*: Play a full round on `HOST_BOARD` (including human and automa turns) and visually verify every auction nomination/bid/win, resource purchase/removal, city build, bureaucracy power-up, and phase/step transition produces clear in-context board feedback.

- [ ] **Add visual action feedback and turn alerts on Remote Clients**
  - *Requirement*: Update `script/scene/game/client_screen.gd`, `client_dashboard_view.gd`, and `client_map_view.gd` so remote players see live visual feedback for both their own actions and other players' actions: a color-coded action banner/ribbon, animated Elektro/fuel/plant delta highlights on the dashboard when their own state changes, city build pulse highlights on the client map view, and an unmistakable visual turn-start pulse when it becomes their turn.
  - *Test*: Connect a client to a live host match, take turns from both the host and the client (and automa), and verify the client displays animated visual cues for remote builds/purchases/bids as well as clear turn-start and Elektro/resource delta feedback.
