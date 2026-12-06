# Campaign and saves

Read this when adding a playable scenario, changing scenario order, or working on progression and profile data.

## Scenario scene contract

- Campaign array order sets menu numbering and the predecessor used for sequential unlocking. Each `ScenarioData.id` is a stable save key. Changing a title leaves its completion intact. Changing an ID requires migrating any existing completion entries for that ID. [Campaign catalogue](../data/campaign.tres) · [Scenario resource](../data/scenario.gd)
- Slot 2 displays **I'm on Your Side, Bro** and keeps the `best-coach` save key used by the earlier practice scenario. `everything-free` remains the Level 3 key. [Campaign catalogue](../data/campaign.tres)
- Assign the scenario's `scene` in the campaign catalogue. The root extends `ScenarioWorld` and provides a `PlayerSpawn` child of type `Marker3D`. The game calls `configure()` before adding the world to the stage, then instantiates the shared cameraman at the marker's global transform. An unassigned scene uses the shared practice set. [World contract](../gameplay/scenario_world.gd) · [Scene loading](../game.gd)
- Emit `succeeded` or `failed` from the scenario world. The game defers those callbacks and accepts them from the active world during play or pause. In free play, a new result requires `succeeded` with a named `terminal_result`. The `show_development_controls` property exposes the temporary outcome buttons in Pause. After a regular success, the game can call `continue_simulation()` to resume the same world in free play. [Outcome handling](../game.gd) · [World contract](../gameplay/scenario_world.gd)

## Progression and persistence

- A scenario is available if it is first, already completed, immediately after a completed scenario, or covered by Unlock All. The Unlock All flag persists independently of completions. Reordering scenarios can change what an existing completion unlocks. [Progression rules](../data/progression.gd)
- `Profile` owns campaign progress and player settings. It writes a `ConfigFile` to `user://profile.cfg.tmp` and renames it to `user://profile.cfg`. Success saves before the ending slate. Failure preserves earned progress. Volume and sensitivity apply immediately and save after a short debounce. [Profile autoload](../data/profile.gd) · [Game outcomes](../game.gd)

The `campaign` and `relaunch` smoke modes use the same temporary profile. Run the `unlock` and `unlock-relaunch` pair with a separate clean profile. [Smoke test commands](../README.md#smoke-test) · [Smoke test cases](../tests/campaign_smoke.gd)
