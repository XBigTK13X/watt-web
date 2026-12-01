# 04 - Useful Action Logs & Explainable Automa Decisions

Make every logged operation informative and human-readable, especially explaining why Frida automa and Robots expansion players made each decision and what resulted.

---

- [ ] **Upgrade action history to structured, informative records for all phases**
  - *Requirement*: Extend `GameEngine.record_history` and `VW.EventLog` to store structured log entries (round, step, phase, actor seat/name/control mode, action type, summary, and detail/reason string) rather than bare messages like `"Bought 2 coal"` or `"Ended turn in Phase 4"`. Include concrete numbers and state transitions for human actions: auction opening/winning bid and Elektro remaining, per-resource unit counts and exact Elektro spent in Phase 3, connection cost + slot cost + total cost when building a city in Phase 4, plants fired + fuel burned + cities powered + Bureaucracy payout in Phase 5, and system events (Step 2/3 triggers, lowest/highest plant removals, resource refills, and player order changes).
  - *Test*: Play through a full round in `HOST_BOARD`, open the Rules & Log modal, and verify every human and system action explains what happened, the costs/deltas involved, and any triggered market or step changes.

- [ ] **Log Frida Automa card reasoning and outcomes for every phase**
  - *Requirement*: Update `script/instance/rules/automa_controller.gd` so every Frida action logs **which Frida card/side** drove the choice, **why** that branch was taken, and the **result**:
    - Phase 2: Card ID/summary, Left/Right side, market slot (`market1`/`market2`) and ante (`ante1`/`ante2`), direct claim vs auction opening reason (e.g., Round 1 or no eligible humans), and any plant tucked or discarded due to the 3-plant stack limit.
    - Phase 3: Resource mode (`0` none, `1` normal, `2` double top plant), which owned plants required fuel, hybrid coal-vs-oil cheapest-price tiebreak, and exact tokens removed from the market.
    - Phase 4: Build card compass direction and build count, starting city or anchor city + clockwise search direction, cities built, or `+1 city_score` fallback when no legal city was available.
    - Phase 5: Cities powered and resulting standings position.
  - *Test*: Run a match with 1 Human + 2 Frida players (Left and Right) across at least 2 full rounds and inspect the match log to confirm every Frida turn clearly states the drawn card parameters, decision rationale, and resulting board change.

- [ ] **Log Robots Expansion tile/piece reasoning and outcomes for every phase**
  - *Requirement*: Update `script/instance/rules/robots_expansion.gd` and `script/instance/rules/automa_controller.gd` so every Robot decision explicitly names the **Robot piece/tile** (human-readable label for the Slot 1-5 tile) that made the decision, the evaluation criteria, and the result:
    - Setup / Order: Slot 5 Special Ability tile when triggered (`Start with 100 Elektro`, `Always Last in Turn Order`, etc.).
    - Phase 2: Slot 2 Auction tile (e.g., `Cheapest Resources`, `Most Cities`, `Highest Number`), power-capacity check or candidate filter, max bid cap formula, `Half Bid` discount if active, and whether the Robot nominated, raised, won, or passed.
    - Phase 3: Slot 3 Resource tile (e.g., `Odd Normal / Even All`, `Normal + Under 5E`, `Normal + Least Available`), normal fuel needed vs bonus rule purchases, and total Elektro spent.
    - Phase 4: Slot 1 First City tile (Round 1) or Slot 4 Build tile (e.g., `Only Supplied Cities`, `Build 1/2/3 by Step`, `Never Trigger Step 2`), any Slot 5 cost override (`First City Free`, `Cities Cost 10E`), and cities built or why the Robot stopped building.
    - Phase 5: Plants powered, fuel consumed, `Income +1 Tier` ability if active, and Elektro earned.
  - *Test*: Run a match with 3 Robots having different profiles across at least 2 full rounds and inspect the match log to confirm every Robot action identifies the exact Robot tile/piece responsible and the resulting state change.

- [ ] **Upgrade Rules & Log UI on Host and Client for readability**
  - *Requirement*: Update `script/instance/ui/rules_reference_modal.gd` and state sync payloads so structured history entries are synced to clients and rendered with clear round/phase groupings, player color badges, concise headline summaries, and indented reasoning lines for Frida/Robots decisions (plus a filter toggle for All / Automa / My Actions).
  - *Test*: Open Rules & Log on both Host and a connected Client during a mixed Human + Frida + Robot match and verify logs match across both screens and are scannable at a glance.
