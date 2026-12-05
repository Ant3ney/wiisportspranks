# Wii Sports Pranks

Open [project.godot](project.godot) in Godot 4.7.2 and press **F5**. The project uses the Compatibility renderer.

## Play

- **WASD** moves the cameraman, **mouse** aims, and **Shift** sprints.
- **Escape** or **P** pauses. Use **Fail Level** and **Succeed Level** to exercise progression.
- **Skip Cutscene** starts the take immediately. If the opening slate finishes on its own, click **Start Recording** to capture the mouse.
- **Unlock All** opens the full campaign for replay. Completed scenarios are tracked independently.
- Progress and settings save to `user://profile.cfg`. Browser saves are local to the site and browser profile. The browser restores a saved fullscreen preference on a click.

The menu track and confirmation sound were generated with ElevenLabs and are bundled with the project. In the browser, audio starts after the first menu interaction.

## Browser build

With matching Godot export templates installed, export the **Web** preset and serve the output over HTTP on localhost or HTTPS when hosted.

```sh
mkdir -p build/web
godot --headless --export-release Web build/web/index.html
python3 -m http.server 8066 --bind 127.0.0.1 --directory build/web
```

Open [the local build](http://127.0.0.1:8066/). It uses single-threaded WebAssembly and WebGL 2. Serve the export with gzip or Brotli compression when hosting it. [Godot web export documentation](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html)

## Add a scenario scene

Edit [campaign.tres](data/campaign.tres) to assign a scene to a scenario. Use a root that extends `ScenarioWorld` and a child named `PlayerSpawn` of type `Marker3D`. The game passes in the scenario data before adding the scene to the tree. Emit the world's `succeeded` or `failed` signal to resolve a take. Scenarios without an assigned scene use the shared practice set.

Turn off **Show Development Controls** on the root of [game.tscn](game.tscn) when the scenarios handle their own outcomes.

## Smoke test

On Linux, use a temporary data directory so the test keeps your profile intact.

```sh
pranks_test_data="$(mktemp -d)"
XDG_DATA_HOME="$pranks_test_data" godot --headless res://tests/campaign_smoke.tscn -- campaign
XDG_DATA_HOME="$pranks_test_data" godot --headless res://tests/campaign_smoke.tscn -- relaunch
```

## AI Context

Start at the [AI Context index](ai_context/index.md) and read only the topics relevant to your task. Check the current implementation before relying on the notes. Update the narrowest relevant document when durable project knowledge changes, and keep secrets out of the documentation. See the [agent instructions](AGENTS.md).
