# NPC creator and crowds

The editor and gameplay share the same Blender kit, appearance recipes, and crowd presets.

## Make and reuse a look

In the Godot editor, open **Project > Tools > NPC Creator**. The dock previews the same meshes, palettes, and animations used in the game. Drag the preview to orbit. Pick parts manually, lock any choices to keep, and select **Reroll unlocked** or **Generate batch**. The animation and face lists preview body and facial motion together. **Save look** and **Save batch** write project Resources that the dock can open again.

For a recurring NPC, instance [NPC Actor](../gameplay/npc/npc_actor.tscn) in each scene and assign the same saved Resource to **Look**. A look stores explicit part and palette IDs. Keep existing IDs stable when adding options so saved characters keep their appearance.

## Add parts and presets

1. Open [Bayside Character Kit](../source_assets/npc_kit/bayside_character_kit.blend). It opens in the common T-pose with one sample assembly visible. Duplicate a part from its collection in the Outliner, keep its object origin and armature modifier, and give it a unique object name. The fitted tops and bottoms carry the body proportions. Fit faces, hair, and accessories to their matching head.
2. Assign the existing palette materials to the part in Blender. The exporter writes those labels as vertex colors and combines them into one surface per mesh. Faces use the same shape keys as the [individual character rigs](../source_assets/rigged_characters/rig-notes.md). The export adds gaze shapes from the blink masks.
3. Save the Blender source and export the updated [game model library](../assets/npc/bayside_character_kit.glb) from the project root.

   ~~~sh
   blender --background source_assets/npc_kit/bayside_character_kit.blend \
     --python-exit-code 1 --python source_assets/npc_kit/export_kit.py
   ~~~

4. Add an `NpcOption` in the [starter catalog](../data/npc/starter_catalog.tres). A standalone part uses **Mesh Name**. A fitted part uses **Fit Slot** and a **Fit Meshes** entry for each supported body or head ID. **Requires** demands tags supplied by other choices in the look. **Excludes** rejects those tags. The starter cap requires a shaved head or close crop, and the wave and sun jerseys require their own team palettes.
5. Create an `NpcPreset` Resource to restrict IDs by slot, assign a role, and select a shared body animation. Add it to the catalog's **Presets** array to make it available in the dock. [Example preset](../data/npc/presets/athletes.tres)

The [NPC Actor](../gameplay/npc/npc_actor.gd) exposes `set_face()` for speech and expressions during animation. The common rig supplies hat, face, and hand attachment bones such as `mixamorig_SocketHat` and `mixamorig_SocketRightHand`. The [kit loader](../gameplay/npc/npc_kit.gd) shares meshes, skin bindings, palette materials, and animation clips while giving every actor its own pose.

## Populate another level

Duplicate the [Friendship Cup crowd layout](../data/npc/friendship_cup_crowd.tres) or [Sports Center crowd layout](../data/npc/sports_center_crowd.tres). Assign it to **Crowd Layout** on the scenario Resource in the [campaign](../data/campaign.tres) or on the root of a custom `ScenarioWorld`. A scenario's layout takes precedence over the scene's layout.

- Give each zone a stable ID. **Center** is relative to the world root. **Size** sets the width along X and depth along Z. **Face Toward** is a point in the same local space.
- Set **Count**, **Spacing**, and the weighted **Roles**. Each role entry references a preset. Set **Seed** on the layout and on individual zones to control the arrangement.
- Add **Keep Clear** boxes around routes, camera staging areas, and entrances. Use **Placement Mask** to select the floor and obstacle layers. The spawner checks for walkable ground, space for the NPC, spacing from other actors, and a gap around the player spawn. Each zone can also disable player collision for its NPCs.
- The crowd appears at the first active physics frame after loading. The same seed, catalog, zone geometry, and collision setup reproduce the crowd. A zone with too little usable space reports the number placed.

**World's Best Coach** and **International Content** use these layouts in the shared practice environments. [World hook](../gameplay/scenario_world.gd) · [Crowd placement](../gameplay/npc/crowd_spawner.gd)

## Verification

Run the [NPC smoke test](../tests/npc_smoke.tscn) with a temporary profile. The default mode checks 4,096 distinct mesh combinations with skin, hair, and outfit colors held fixed, validates imported skin weights, and reopens a saved look for animation and face tests. The `crowd` mode checks both campaign scenarios and compares the Friendship Cup crowd before and after restart.

~~~sh
npc_test_data="$(mktemp -d)"
XDG_DATA_HOME="$npc_test_data" godot --headless res://tests/npc_smoke.tscn
XDG_DATA_HOME="$npc_test_data" godot --headless res://tests/npc_smoke.tscn -- crowd
~~~
