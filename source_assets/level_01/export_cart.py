"""Export the existing shopping cart with separate wheel pivots."""

from pathlib import Path
import sys

import bpy
from mathutils import Matrix

sys.path.insert(0, str(Path(__file__).resolve().parent))
from export_models import bake_palette


def export_cart():
    scene = bpy.context.scene
    library = scene.collection.children["Bayside Models"]
    model = next(group for group in library.children if "ShoppingCart" in group.name)
    anchor = next(obj for obj in model.objects if obj.type == "EMPTY")
    handle = next(obj for obj in model.objects if obj.name == "Blue cart handle")
    staging = bpy.data.collections.new("Cart Export")
    scene.collection.children.link(staging)
    depsgraph = bpy.context.evaluated_depsgraph_get()
    vertex_paint = bpy.data.materials.new("Bayside Vertex Paint")
    vertex_paint.use_nodes = True
    vertex_paint.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.72

    def merge(name, objects, origin):
        parts = []
        bpy.ops.object.select_all(action="DESELECT")
        for obj in objects:
            geometry = bpy.data.meshes.new_from_object(obj.evaluated_get(depsgraph))
            geometry.transform(Matrix.Translation(-origin) @ obj.matrix_world)
            part = bpy.data.objects.new("Cart Export Part", geometry)
            staging.objects.link(part)
            part.select_set(True)
            parts.append(part)
        bpy.context.view_layer.objects.active = parts[0]
        if len(parts) > 1:
            bpy.ops.object.join()
        merged = parts[0]
        bake_palette(merged.data, vertex_paint)
        merged.name = name
        merged.location = origin - anchor.matrix_world.translation
        return merged

    wheels = sorted((obj for obj in model.objects if obj.name.startswith("Shopping cart tire")),
                    key=lambda obj: obj.name)
    caps = sorted((obj for obj in model.objects if obj.name.startswith("Caster cap")),
                  key=lambda obj: obj.name)
    body = [obj for obj in model.objects if obj.type == "MESH" and obj not in wheels + caps]
    models = [merge("Basket", body, anchor.matrix_world.translation)]
    for index, (wheel, cap) in enumerate(zip(wheels, caps, strict=True)):
        models.append(merge(f"Wheel{index}", [wheel, cap], wheel.matrix_world.translation))
    grip = bpy.data.objects.new("Grip", None)
    grip.location = handle.matrix_world.translation - anchor.matrix_world.translation
    staging.objects.link(grip)
    models.append(grip)

    bpy.ops.object.select_all(action="DESELECT")
    for part in models:
        part.select_set(True)
    output = Path(bpy.data.filepath).resolve().parents[2] / "assets/bayside/rolling_cart.glb"
    bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB", use_selection=True,
                             export_vertex_color="ACTIVE", export_animations=False)


if __name__ == "__main__":
    export_cart()
