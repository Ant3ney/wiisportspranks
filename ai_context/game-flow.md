# Game flow

Read this when changing navigation, the life of a take, player input, or the recording HUD.

## Ownership and transitions

- `game.gd` owns screen state and creates or removes the world and cameraman under `Stage`. `GameUi` mounts the current menu, restores focus, and handles transitions and menu audio. `UiKit` supplies shared controls and styles. [Main scene](../game.tscn) · [Flow controller](../game.gd) · [UI host](../ui/game_ui.gd) · [UI components](../ui/kit.gd)
- Starting, restarting, or replaying a scenario resets the take timer and opens its slate. Skipping the opening starts the take. When the opening finishes on its own, Camera Ready opens. Success runs the ending slate before the result, and failure goes directly to the result. A result unloads the world. [Take transitions](../game.gd) · [Cutscene slate](../ui/scene_slate.gd)
- The game root keeps processing while `Stage` is pausable. The stage runs during recording and freezes while its world is behind a slate or an overlay. The HUD stays visible through Pause and Settings opened from Pause. Its timer advances only during recording. [Scene process modes](../game.tscn) · [HUD timer](../ui/recording_hud.gd)

## Controls and verification

The cameraman is a shared `CharacterBody3D` with a child camera. Movement follows body yaw, camera pitch is clamped, and mouse look uses screen-relative movement with the live profile sensitivity. Physical key bindings live in `project.godot`. [Cameraman controller](../gameplay/cameraman.gd) · [Input map](../project.godot)

The `controls` smoke mode checks mouse capture, aim, walking, sprinting, collision, and pause. Run it with a fresh profile and a display backend. On Linux, `xvfb-run` can supply a display for automated runs. [Controls test](../tests/campaign_smoke.gd)
