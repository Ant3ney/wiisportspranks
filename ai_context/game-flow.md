# Game flow

Read this when changing navigation, the life of a take, player input, or the recording HUD.

## Ownership and transitions

- `game.gd` owns screen state and creates or removes the world and cameraman under `Stage`. `GameUi` mounts the current menu, restores focus, and handles transitions and menu audio. `UiKit` supplies shared controls and styles. [Main scene](../game.tscn) · [Flow controller](../game.gd) · [UI host](../ui/game_ui.gd) · [UI components](../ui/kit.gd)
- Starting, restarting, or replaying resets the take timer. A world with `playable_opening` starts in the viewfinder, and `playable_ending` goes straight to the result after success. Other worlds use an opening slate with Camera Ready and an ending slate. Success pauses the current world behind the result. A failed take unloads it. [Take transitions](../game.gd) · [Cutscene slate](../ui/scene_slate.gd)
- The game root keeps processing while `Stage` is pausable. The stage runs during recording and freezes while its world is behind a slate or an overlay. The HUD stays visible through Pause and Settings opened from Pause. Its timer advances only during recording. [Scene process modes](../game.tscn) · [HUD timer](../ui/recording_hud.gd)
- **Continue** resumes the existing player and world in free play. **Pause > Scenario Results** restores the completed take's result and its replay and campaign actions. Choosing a different scenario, replaying, or leaving to a menu unloads the stage. [Game flow](../game.gd) · [World contract](../gameplay/scenario_world.gd)
- A world can set `terminal_result` before emitting `succeeded` to end the session with a named scored result. It can happen during the regular take or free play. That result offers replay and campaign navigation. [World contract](../gameplay/scenario_world.gd) · [Game flow](../game.gd)

## Bayside video views

- Opening calls, pranks, travel, authority responses, and outros progress on their own. A fresh take starts at zero views and the result shows the views it earned. The green viewfinder center marks clear footage of current action. Unlocks use the same completion signal at any view count. [Shared take](../gameplay/bayside/take.gd) · [Results screen](../game.gd)
- The camera checks whether a participant or moving prank cart is in frame and visible. Coverage depends on apparent subject size and camera motion. A clear zoomed shot across the plaza can earn full credit. Shopper awareness uses its own close-range focus check. [Shot and awareness checks](../gameplay/filming/framing.gd)
- Each authored prank can earn 3,000 views. The authored investigations and walkouts share the final prank's limit. A dynamic police response can earn 9,000 views from the arrival, conversation, and escort, with a clear arrival alone able to reach that limit. A dynamic security response can earn 5,000 views, and each distinct off-script complaint cause can earn 600. Each limit caps repeated coverage of the same event. [View scoring](../gameplay/filming/highlights.gd) · [Authority activity](../gameplay/bayside/intervention.gd)
- In free play the supermarket keeps running its shoppers, doors, traffic, audio, physics, and reactions. The authored ending stays complete and its views stay fixed. A fall below the floor returns the player to the scenario's spawn in the same scene. [Shared take](../gameplay/bayside/take.gd) · [Authority activity](../gameplay/bayside/intervention.gd)

## Controls and verification

The cameraman is a shared `CharacterBody3D` with a child camera. Movement follows body yaw, camera pitch is clamped, and mouse look uses screen-relative movement with the live profile sensitivity. Physical key bindings live in `project.godot`. [Cameraman controller](../gameplay/cameraman.gd) · [Input map](../project.godot)

The cameraman builds speed gradually, brakes faster than it accelerates, and sheds sideways speed during turns. Head bob follows horizontal ground travel after collision, scales with speed, and fades to the resting camera position. [Cameraman controller](../gameplay/cameraman.gd)

Jump and clamber share the Space action. A grounded press while moving toward a low ledge checks for a walkable top and room to lift the capsule and move forward. Crouching lowers the camera and shrinks the scene-local capsule at the feet. Releasing crouch checks headroom before the capsule expands. [Cameraman controller](../gameplay/cameraman.gd) · [Player scene](../gameplay/cameraman.tscn)

Player footfalls alternate sides and follow actual grounded speed. A jump plays a short takeoff cue, and landing after time in the air plays a heavier footfall. Sprint breathing builds with grounded sprint speed and fades during recovery. The takeoff and breathing sounds are edited from a CC0 recording by SPAudiobooks. [Movement audio](../gameplay/cameraman_audio.gd) · [Breathe Running](https://freesound.org/people/SPAudiobooks/sounds/843335/)

Wheel zoom samples the starting field of view on the first scroll, after the scenario sets its lens in `prepare_player()`. Five steps narrow the field of view to half its starting angle. Ten more steps increase the projected magnification another tenfold, with finer aiming at higher magnification. [Cameraman controller](../gameplay/cameraman.gd) · [Scene loading](../game.gd)

The camera effects layer draws beneath the recording HUD. It combines slight motion blur from camera movement and panning with defocus during zoom travel. The zoom motor follows the lens direction and fades when it stops moving. Both cues use an ElevenLabs CLI motor recording. The zoom-in cue filters out its strongest tones and adds gear noise. [Camera effects](../gameplay/cameraman_effects.gd) · [Scene blur shader](../gameplay/zoom_defocus.gdshader) · [Zoom in](../assets/audio/camera-zoom-in.ogg) · [Zoom out](../assets/audio/camera-zoom-out.ogg)

A landed shove, punch, or baton strike kicks the camera rig and adds a red vignette. The recoil pivot is centered on the lens. The child camera holds the aim and field of view. Each frontal baton hit rolls a 50% crack chance while the glass is intact. Cracks stay visible until the cameraman is replaced. [Landed strikes](../gameplay/bayside/player_conflict.gd) · [Camera effects](../gameplay/cameraman_effects.gd) · [Player scene](../gameplay/cameraman.tscn)

The `controls` smoke mode checks movement, traversal, footfalls, jump and sprint audio, camera blur, zoom audio, impact feedback, and pause. Run it with a fresh profile and a display backend. On Linux, `xvfb-run` can supply a display for automated runs. [Controls test](../tests/campaign_smoke.gd)
