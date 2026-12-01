# 06 - Integration & End-to-End Verification

Build meaningful headless integration and end-to-end tests that verify real Power Grid rules enforcement, live ENet host/client multiplayer, full automa matches, save/resume integrity, multi-gamepad input, and responsive layouts rather than trivial unit tests.

---

- [x] **End-to-end Power Grid v1 rules enforcement test suite**
  - *Requirement*: Expand `testing/` with full-match and scenario-based headless integration tests that exercise the entire Power Grid v1 ruleset through `GameEngine.apply_action` and verify strict rule enforcement:
    - Phase 1: Turn order sorting (cities -> highest plant), Round 1 post-auction reorder.
    - Phase 2: Round 1 mandatory buy, auctioneer turn retention after losing an auction, rejection of out-of-turn / under-bid / unaffordable bids, max-plant replacement with stored-fuel clamping, no-sale lowest-plant removal, and Step 3 card deferral until end of Phase 2.
    - Phase 3: Reverse turn order, multi-bin progressive pricing, hybrid storage capacity enforcement, and stock/Elektro exhaustion rejection.
    - Phase 4: Reverse turn order, Dijkstra shortest connection cost across occupied and empty cities, Step 1/2/3 slot limits (`10/15/20E`), market plant removal when `plant <= max_cities`, Step 2 trigger and lowest-plant removal, and End-Game trigger.
    - Phase 5: Forward turn order, hybrid fuel consumption, exact Bureaucracy payout table, supply-bounded resource restocking, Step 1/2 vs Step 3 market cycling, and End-Game tie-breakers (powered cities -> Elektro -> built cities).
  - *Test*: Run `godot --headless --script res://testing/run_tests.gd` and confirm every end-to-end rules scenario passes and exits with code `0`.

- [x] **Real ENet loopback Host/Client multiplayer integration test**
  - *Requirement*: Add an automated headless multiplayer test script (invoked by `testing/run_tests.gd` or a dedicated runner invoked from it) that launches a real `ENetMultiplayerPeer` Host and at least two real Client peers over `127.0.0.1` loopback, exercising:
    - Connection handshake, seat selection/assignment, and `state_sync` delivery.
    - Public/private state isolation (Client A never receives Client B's private Elektro or legal actions).
    - Authoritative seat enforcement (Client A submitting an action on Client B's turn or seat is rejected; valid action mutates Host state and broadcasts updated state to all clients).
    - Mid-game client disconnect and reconnect rebinding by `device_id` with full state resync.
    - Host acting on behalf of a guest seat and broadcasting the updated state to connected clients.
  - *Test*: Run the headless test suite from the terminal and verify real ENet packets complete all multiplayer assertions deterministically with zero timeouts or leaked peers.

- [x] **Full-game Automa (Frida & Robots) and decision-log integration tests**
  - *Requirement*: Add headless integration tests that simulate complete matches to end-game (or deep multi-round progression through Step 2 and Step 3) on both `germany` and `united_states` with 1 Human + 2 Frida and 1 Human + 2 Robots, verifying zero stalls/infinite loops, valid game-state invariants (non-negative Elektro, legal city occupancy, valid market sizes, storage within capacity) after every turn, and that every Frida/Robot turn emits structured reasoning logs naming the card or Robot tile that drove the choice.
  - *Test*: Run `godot --headless --script res://testing/run_tests.gd` and verify all Frida and Robots full-match simulations complete cleanly with valid standings and decision logs.

- [x] **Save/Resume, Multi-Gamepad, and Orientation/Layout integration tests**
  - *Requirement*: Add headless integration tests verifying:
    - Mid-match save via `VW.GameLibrary`, full state reload from disk, exact state equality, and resuming play through the next phase/round without corruption.
    - Multi-gamepad input routing: verify all joypad bindings in `InputMap` target `InputEvent.DEVICE_ID_ALL_DEVICES` (`-1`) and simulated input from devices `0`, `1`, and `2` triggers host actions.
    - Responsive scene instantiation: instantiate `HOST_BOARD` at landscape (`1920x1080`, `1280x720`) and `CLIENT_SCREEN` at both portrait (`580x1030`) and landscape (`1280x720`), apply real match state, trigger layout updates, and assert zero null/script errors and valid non-zero control rects.
  - *Test*: Run `godot --headless --script res://testing/run_tests.gd` and `python3 tools/validate_repo.py` and confirm all integration checks pass. Update `testing/README.md` with any new test commands or suites added.
