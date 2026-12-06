# Game flow

Read this when changing navigation, the life of a take, player input, or the recording HUD.

## Ownership and transitions

- `game.gd` owns screen state and creates or removes the world and cameraman under `Stage`. `GameUi` mounts the current menu, restores focus, and handles transitions and menu audio. `UiKit` supplies shared controls and styles. [Main scene](../game.tscn) · [Flow controller](../game.gd) · [UI host](../ui/game_ui.gd) · [UI components](../ui/kit.gd)
- Starting, restarting, or replaying resets the take timer. A world with `playable_opening` starts in the viewfinder, and `playable_ending` goes straight to the result after success. Other worlds use an opening slate with Camera Ready and an ending slate. A result unloads the world. [Take transitions](../game.gd) · [Cutscene slate](../ui/scene_slate.gd)
- The game root keeps processing while `Stage` is pausable. The stage runs during recording and freezes while its world is behind a slate or an overlay. The HUD stays visible through Pause and Settings opened from Pause. Its timer advances only during recording. [Scene process modes](../game.tscn) · [HUD timer](../ui/recording_hud.gd)

## Controls and verification

The cameraman is a shared `CharacterBody3D` with a child camera. Movement follows body yaw, camera pitch is clamped, and mouse look uses screen-relative movement with the live profile sensitivity. Physical key bindings live in `project.godot`. [Cameraman controller](../gameplay/cameraman.gd) · [Input map](../project.godot)

The cameraman builds speed gradually, brakes faster than it accelerates, and sheds sideways speed during turns. Head bob follows horizontal ground travel after collision, scales with speed, and fades to the resting camera position. [Cameraman controller](../gameplay/cameraman.gd)

Jump and clamber share the Space action. A grounded press while moving toward a low ledge checks for a walkable top and room to lift the capsule and move forward. Crouching lowers the camera and shrinks the scene-local capsule at the feet. Releasing crouch checks headroom before the capsule expands. [Cameraman controller](../gameplay/cameraman.gd) · [Player scene](../gameplay/cameraman.tscn)

Wheel zoom steps are relative to the field of view sampled on the first scroll. This lets a scenario set its starting lens in `prepare_player()`. [Cameraman controller](../gameplay/cameraman.gd) · [Scene loading](../game.gd)

The `controls` smoke mode checks movement, aim, jump, clamber, crouch clearance, zoom, collision, and pause. Run it with a fresh profile and a display backend. On Linux, `xvfb-run` can supply a display for automated runs. [Controls test](../tests/campaign_smoke.gd)
