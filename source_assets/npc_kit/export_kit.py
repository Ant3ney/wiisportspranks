from pathlib import Path
import sys

import bpy


sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "rigged_characters"))
from eye_shapes import add_eye_gaze


MASKS = {
    "Skin": (1.0, 0.0, 0.0),
    "Hair": (0.0, 1.0, 0.0),
    "Top": (0.0, 0.0, 1.0),
    "Bottom": (1.0, 1.0, 0.0),
    "Trim": (1.0, 0.0, 1.0),
    "Shoe": (0.0, 1.0, 1.0),
    "White": (1.0, 1.0, 1.0),
    "Ink": (0.0, 0.0, 0.0),
    "Mouth": (0.40, 0.0, 0.0),
    "Tongue": (0.40, 1.0, 0.0),
    "Cheek": (0.40, 0.0, 1.0),
}


def assign_palette_mask(mesh):
    old_mask = mesh.color_attributes.get("PaletteMask")
    if old_mask:
        mesh.color_attributes.remove(old_mask)
    mask = mesh.color_attributes.new(name="PaletteMask", type="FLOAT_COLOR", domain="CORNER")
    for polygon in mesh.polygons:
        material = mesh.materials[polygon.material_index]
        if material is None or material.name not in MASKS:
            raise ValueError(f"{mesh.name} has a face without a kit palette material")
        channel = MASKS[material.name] + (1.0,)
        for corner in polygon.loop_indices:
            mask.data[corner].color = channel
    mesh.color_attributes.active_color = mask


def export_kit():
    folder = Path(bpy.data.filepath).resolve().parent
    target = folder.parents[1] / "assets" / "npc" / "bayside_character_kit.glb"
    rig = bpy.data.objects["CrowdRig"]
    parts = [part for part in rig.children if part.type == "MESH"]
    if not parts or not rig.animation_data:
        raise ValueError("CrowdRig needs skinned parts and shared animations")

    bpy.ops.object.select_all(action="DESELECT")
    rig.select_set(True)
    material = bpy.data.materials.new("Crowd Palette Mask")
    material.diffuse_color = (1.0, 1.0, 1.0, 1.0)
    for part in parts:
        part.hide_set(False)
        part.select_set(True)
        part.data = part.data.copy()
        if part.data.shape_keys:
            add_eye_gaze(part)
        assign_palette_mask(part.data)
        # Palette labels export in COLOR_0 so all colors use one GPU surface per part.
        part.data.materials.clear()
        part.data.materials.append(material)
    for track in rig.animation_data.nla_tracks:
        track.mute = False

    bpy.ops.export_scene.gltf(
        filepath=str(target),
        use_selection=True,
        export_format="GLB",
        export_vertex_color="ACTIVE",
        export_all_vertex_colors=False,
        export_morph=True,
        export_morph_animation=False,
        export_animation_mode="NLA_TRACKS",
        export_anim_slide_to_zero=True,
        export_apply=False,
    )


if __name__ == "__main__":
    export_kit()
