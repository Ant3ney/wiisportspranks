"""Export the Bayside model collections as a single Godot mesh library."""

from pathlib import Path

import bpy
from mathutils import Matrix


def export_models():
    source = Path(bpy.data.filepath)
    target = source.parents[2] / "assets" / "bayside" / "level_01_models.glb"
    scene = bpy.context.scene
    library = scene.collection.children["Bayside Models"]
    staging = bpy.data.collections.new("GLB Export")
    scene.collection.children.link(staging)
    selected = list(bpy.context.selected_objects)
    active = bpy.context.view_layer.objects.active
    depsgraph = bpy.context.evaluated_depsgraph_get()
    vertex_paint = bpy.data.materials.new("Bayside Vertex Paint")
    vertex_paint.use_nodes = True
    vertex_paint.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.72

    try:
        models = []
        for model in library.children:
            anchor = next(obj for obj in model.objects if obj.type == "EMPTY")
            inverse = anchor.matrix_world.inverted()
            parts = []
            for obj in model.objects:
                if obj.type != "MESH":
                    continue
                geometry = bpy.data.meshes.new_from_object(obj.evaluated_get(depsgraph))
                part = bpy.data.objects.new("Export Part", geometry)
                staging.objects.link(part)
                geometry.transform(inverse @ obj.matrix_world)
                parts.append(part)
            bpy.ops.object.select_all(action="DESELECT")
            for part in parts:
                part.select_set(True)
            bpy.context.view_layer.objects.active = parts[0]
            if len(parts) > 1:
                bpy.ops.object.join()
            merged = bpy.context.view_layer.objects.active
            bake_palette(merged.data, vertex_paint)
            merged.name = anchor.name.removesuffix(" Origin")
            merged.matrix_world = Matrix.Identity(4)
            models.append(merged)

        bpy.ops.object.select_all(action="DESELECT")
        for model in models:
            model.select_set(True)
        bpy.ops.export_scene.gltf(
            filepath=str(target),
            export_format="GLB",
            use_selection=True,
            use_active_scene=True,
            export_vertex_color="ACTIVE",
            export_animations=False,
            export_materials="EXPORT",
        )
    finally:
        for obj in list(staging.objects):
            bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.collections.remove(staging)
        for obj in selected:
            obj.select_set(True)
        bpy.context.view_layer.objects.active = active


def bake_palette(mesh, vertex_paint):
    paints = [vertex_paint]
    swatches = list(mesh.materials)
    custom = {"Body Paint", "Roof Paint"}
    for swatch in swatches:
        if swatch.name in custom:
            paints.append(swatch)
    assignments = [face.material_index for face in mesh.polygons]
    mesh.materials.clear()
    for material in paints:
        mesh.materials.append(material)
    layers = mesh.color_attributes
    colors = layers.new(name="Bayside Palette", type="FLOAT_COLOR", domain="CORNER")
    for face, slot in zip(mesh.polygons, assignments):
        swatch = swatches[slot]
        face.material_index = paints.index(swatch) if swatch.name in custom else 0
        color = (1.0, 1.0, 1.0, 1.0) if face.material_index else swatch.diffuse_color
        for corner in face.loop_indices:
            colors.data[corner].color = color
    layers.active_color = colors


if __name__ == "__main__":
    export_models()
