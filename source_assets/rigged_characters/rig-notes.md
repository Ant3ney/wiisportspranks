# Wii Sports Pranks character rigs

Each character has an editable Blender scene and a skinned FBX in meter units. The Blender scenes open in a neutral T-pose at frame 1, with Z up and the character facing −Y. The FBX files use Y up and −Z forward. Clothing, hair, props, and face colors use self-contained materials.

## Pose and face controls

Pose `Armature` in Pose Mode. The Body, Arms, Legs, and Fingers bone collections group the FK controls. The Blender timeline has a relaxed pose at frame 28 and a joint-bend pose at frame 61. The Camcorder and Tennis Racket are optional hand-bound props in their respective Blender scenes.

Select the `Face` mesh and open Object Data Properties, then Shape Keys. The values can be keyed independently of the body action. These names are shared across the cast.

| Shape key | Pose |
| --- | --- |
| `viseme_AA` | Open A vowel |
| `viseme_EE` | Wide E vowel |
| `viseme_IH` | Shallow I vowel |
| `viseme_OH` | Open rounded O vowel |
| `viseme_OO` | Small rounded U vowel |
| `viseme_MBP` | Closed lips for M, B, and P |
| `viseme_FV` | Lower lip against the upper teeth for F and V |
| `blink_L`, `blink_R` | Independent left and right blinks |
| `smile`, `frown`, `surprise` | Facial expressions |

Ricky adds `deadpan`, `offended`, `quiet_rebuke`, `outburst`, and `stifled_laugh` to the 12 shared controls. His Blender timeline has a neutral standing pose at frame 28 and one marker for each performance shape from frame 110 onward. [Editable rig](ricky_mercer.blend) · [FBX](ricky_mercer.fbx)

The runtime exports add four gaze shapes from the blink masks. These move the eyes slightly within the face while the game turns the head. Ricky's standalone Godot-ready model includes those gaze shapes, his five performance shapes, and the shared controls. [Standalone GLB](ricky_mercer.glb)

## Mixamo bone mapping

Match the bones by name. Each name has the `mixamorig:` prefix. `Left` and `Right` refer to the character's sides.

| Chain | Names after the prefix |
| --- | --- |
| Trunk and head | `Hips` → `Spine` → `Spine1` → `Spine2` → `Neck` → `Head` |
| Arms | `LeftShoulder` → `LeftArm` → `LeftForeArm` → `LeftHand`, and the equivalent `Right` chain |
| Fingers | `LeftHandThumb1` through `LeftHandThumb3`, with matching `Index`, `Middle`, `Ring`, and `Pinky` chains on both hands |
| Legs and feet | `LeftUpLeg` → `LeftLeg` → `LeftFoot` → `LeftToeBase`, and the equivalent `Right` chain |

When the clip has a different bone roll, convert each rotation from the source rest axes to the target rest axes. Scale hip translation by the target-to-source hip-height ratio and preserve the target's limb lengths. This is the mapping used in the Blender playback check.

## Verification

- Reimported each FBX in Blender 5.2 and checked the T-pose hierarchy, material slots, 52 deform bones, normalized skin weights, and all 12 facial shape keys. Every skinned vertex uses one to four influences.
- Inspected both sides at the shoulders, elbows, hips, and knees using the bend pose in the Blender scenes.
- Retargeted Mixamo's Samba Dancing example in Blender onto the six reimported FBXs. Evaluated the 12 shared facial controls and Ricky's five performance shapes on moving frames. [Mixamo example from three.js](https://threejs.org/examples/webgl_loader_fbx.html)
