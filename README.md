# Wii Sports Pranks

Open [project.godot](project.godot) in Godot 4.7.2 and press **F5**. The project uses the Compatibility renderer.

## Play

- **Play > First Day on the Job** opens Bayside Supermarket. Dex takes his cart prank through cereal, beverages, and produce before James joins him on the plaza.
- **Play > I'm on Your Side, Bro** returns to Bayside after Level 1. Ricky poses as a customer and turns a cart prank into an argument with security.
- Film whatever catches your eye. Clear footage of pranks, reactions, and authority responses earns video views. Both supermarket takes can finish with zero views.
- **WASD** moves the cameraman, **mouse** aims, and **Shift** sprints.
- **Space** jumps. Press it while moving into a low ledge to clamber up.
- Hold **C** to crouch. Scroll **up** to zoom in and **down** to zoom out.
- **Escape** or **P** pauses. Use **Fail Level** and **Succeed Level** to exercise progression.
- Choose **Continue** on the results screen to stay in the scenario. Open **Pause > Scenario Results** when you want to replay or move on.
- The two supermarket levels start in the viewfinder. In scenarios with an opening slate, use **Skip Cutscene** or wait and click **Start Recording**.
- **Unlock All** opens the full campaign for replay. Completed scenarios are tracked independently.
- Progress and settings save to `user://profile.cfg`. Browser saves are local to the site and browser profile. The browser restores a saved fullscreen preference on a click.

The supermarket dialogue, music, and effects are bundled with the game. In the browser, audio starts after the first menu interaction. [Store and plaza audio](ai_context/bayside-audio.md)

With development controls enabled in a debug build, press **F7** during either Bayside take to inspect NPC anger, local tension, and authority dispatch. [Escalation settings and tests](ai_context/bayside-escalation.md)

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

See the [Level 1 gameplay notes](ai_context/first-day-on-the-job.md), [Level 2 gameplay notes](ai_context/im-on-your-side-bro.md), and [randomized cart encounters](ai_context/bayside-cart-pranks.md) for dialogue, audio, and encounter setup. The [Bayside site plan](ai_context/level-01-site-plan.md#the-supermarket-in-godot) links to the geometry and Blender sources.

## NPC Creator

In Godot, open **Project > Tools > NPC Creator** to preview, lock, reroll, and save modular looks. Play **Collab with the Other Side** or **International Content** to see the seeded crowds. See the [NPC kit and crowd setup](ai_context/npc-crowds.md) for the Blender source, recurring characters, and level layouts.

## Smoke test

On Linux, use a temporary data directory so the test keeps your profile intact.

```sh
pranks_test_data="$(mktemp -d)"
XDG_DATA_HOME="$pranks_test_data" godot --headless res://tests/campaign_smoke.tscn -- campaign
XDG_DATA_HOME="$pranks_test_data" godot --headless res://tests/campaign_smoke.tscn -- relaunch
```

The [randomized cart smoke test](tests/cart_pranks_smoke.tscn) takes a level number and seed. Run both levels with seeds `1`, `2`, and `5` to exercise two, three, and four carts. The `library` option validates the encounter catalog and bundled recordings.

```sh
cart_test_data="$(mktemp -d)"
XDG_DATA_HOME="$cart_test_data" godot --headless --fixed-fps 60 res://tests/cart_pranks_smoke.tscn -- 1 5
XDG_DATA_HOME="$cart_test_data" godot --headless --fixed-fps 60 res://tests/cart_pranks_smoke.tscn -- 2 1 library
```

The [Level 1 smoke test](tests/level_01_smoke.tscn) exercises the original blocking with missed and obstructed footage, cart physics, dialogue overlap, pause, restart, and the Level 2 unlock. Give it a fresh profile.

```sh
pranks_level_data="$(mktemp -d)"
XDG_DATA_HOME="$pranks_level_data" godot --headless --fixed-fps 60 res://tests/level_01_smoke.tscn
```

The [Level 2 smoke test](tests/level_02_smoke.tscn) exercises the original blocking for witness memory, Ricky-only footage, the cart return, and the Level 3 unlock.

```sh
pranks_second_data="$(mktemp -d)"
XDG_DATA_HOME="$pranks_second_data" godot --headless --fixed-fps 60 res://tests/level_02_smoke.tscn
```

## AI Context

Start at the [AI Context index](ai_context/index.md) and read only the topics relevant to your task. Check the current implementation before relying on the notes. Update the narrowest relevant document when durable project knowledge changes, and keep secrets out of the documentation. See the [agent instructions](AGENTS.md).
