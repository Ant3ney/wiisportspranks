"""Export the active Dex or James rig with the Level 1 poses."""

from math import radians
from pathlib import Path
import sys

import bpy
from mathutils import Quaternion, Vector


sys.path.insert(0, str(Path(__file__).resolve().parent))
from eye_shapes import add_eye_gaze


CLIPS = {
    "Idle": [(1, 0.0), (19, 1.0), (37, 0.0)],
    "Walk": [(1, 1.0), (8, 0.0), (15, -1.0), (22, 0.0), (29, 1.0)],
    "Present": [(1, 0.24), (14, 0.95), (24, 0.54), (36, 0.70), (52, 0.24)],
    "React": [(1, 0.0), (10, 0.97), (23, 0.52), (39, 0.0)],
}


def bone_rotation(bone, rest_pose, axis, angle):
    basis = bone.bone.matrix_local.to_quaternion()
    return basis.inverted() @ Quaternion(Vector(axis), radians(angle)) @ basis @ rest_pose


def rotations(clip, t, dex):
    motion = [
        ("Head", (0, 0, 1), (5 if dex else 3) * t),
        ("Spine1", (1, 0, 0), -2 * t),
    ]
    if clip == "Walk":
        for side, sign in [("Left", 1), ("Right", -1)]:
            motion.extend([
                (side + "Arm", (1, 0, 0), 20 * t * sign),
                (side + "UpLeg", (1, 0, 0), -26 * t * sign),
                (side + "Leg", (1, 0, 0), 24 * max(0, t * sign)),
                (side + "Foot", (1, 0, 0), -10 * t * sign),
            ])
    if clip in ("Present", "React"):
        strength = (-101 if clip == "Present" else -67) if dex else -29
        motion.extend([
            ("RightArm", (1, 0, 0), strength * t),
            ("RightForeArm", (1, 0, 0), -13 * t),
            ("LeftArm", (1, 0, 0), -18 * t),
            ("LeftForeArm", (1, 0, 0), -28 * t),
        ])
    return motion


def export_cast():
    source = Path(bpy.data.filepath)
    dex = source.stem == "dex_daring"
    rig = bpy.data.objects["Armature"]
    scene = bpy.context.scene
    scene.frame_set(28)
    relaxed = {bone.name: bone.rotation_quaternion.copy() for bone in rig.pose.bones}
    rig.animation_data_clear()
    animation = rig.animation_data_create()

    for name, keyframes in CLIPS.items():
        action = bpy.data.actions.new(name)
        animation.action = action
        for frame, value in keyframes:
            for bone in rig.pose.bones:
                bone.rotation_mode = "QUATERNION"
                bone.rotation_quaternion = relaxed[bone.name]
            for key, axis, degrees in rotations(name, value, dex):
                bone = rig.pose.bones["mixamorig:" + key]
                bone.rotation_quaternion = bone_rotation(bone, relaxed[bone.name], axis, degrees)
            for bone in rig.pose.bones:
                bone.keyframe_insert(data_path="rotation_quaternion", frame=frame)
        track = animation.nla_tracks.new()
        track.name = name
        track.strips.new(name, 1, action)
        animation.action = None

    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    for part in rig.children:
        if part.type == "MESH" and part.name != "Tennis Racket":
            part.hide_set(False)
            part.select_set(True)
            if part.data.shape_keys:
                part.data.shape_keys.animation_data_clear()
                add_eye_gaze(part)
                for shape in part.data.shape_keys.key_blocks:
                    shape.value = 0.0
    scene.frame_set(1)
    target = source.parents[2] / "assets" / "bayside" / (source.stem + ".glb")
    bpy.ops.export_scene.gltf(
        filepath=str(target), use_selection=True, use_active_scene=True, export_format="GLB",
        export_animation_mode="NLA_TRACKS", export_anim_slide_to_zero=True,
        export_morph=True, export_morph_animation=False,
    )


if __name__ == "__main__":
    export_cast()
