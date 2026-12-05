# Browser build

Read this when changing export settings or investigating browser input, audio, layout, or storage.

## Export boundary

The Web preset uses Godot's Compatibility renderer, WebGL 2, and single-threaded WebAssembly. The project config caps rendering at 60 FPS and requests 0.85 scale for 3D rendering. The preset exports all resources and excludes `tests/` and `build/`. Check the export log when adding large reference art, since `source_assets/` has no explicit exclusion in the preset. [Engine settings](../project.godot) · [Export preset](../export_presets.cfg) · [Build commands](../README.md#browser-build)

## Browser behavior

- Pointer capture and fullscreen need a user gesture. Skip Cutscene, Start Recording, and Resume request capture in their button callbacks. The game pauses on focus loss or when capture is lost after a short grace period. Fullscreen restoration waits until the player selects Play or Settings. [Flow controller](../game.gd) · [Fullscreen toggle](../ui/settings_menu.gd)
- Browser profiles use Godot's `user://` filesystem. The profile forces a filesystem sync after saving, and the game shows a session-only notice if persistent storage is unavailable. Check relaunches using the same browser profile and origin. [Profile saving](../data/profile.gd) · [Browser startup](../game.gd)
- `GameUi` starts browser menu music after an accepted menu interaction. Music plays on front-end screens and stops when a world is loaded or the browser session ends. Settings apply master volume to the music and sound effects. The track loops through its Ogg import settings. [Audio playback](../ui/game_ui.gd) · [Loop import settings](../assets/audio/bayside-menu.ogg.import) · [Volume control](../data/profile.gd)

Test the exported build over HTTP on localhost or HTTPS when hosted. Use a keyboard and mouse to verify capture, Escape, resume, and saved settings after a reload. The interface switches its logical canvas size for portrait windows. The desktop smoke tests drive the game flow without exercising browser APIs. [Browser export commands](../README.md#browser-build) · [Canvas sizing](../game.gd)
