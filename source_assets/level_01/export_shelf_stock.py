"""Export loose products and bare fixtures from the Bayside Blender library."""

from pathlib import Path
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from export_models import bake_palette


def export_stock():
    scene = bpy.context.scene
    library = scene.collection.children["Bayside Models"]
    staging = bpy.data.collections.new("Shelf Stock Export")
    scene.collection.children.link(staging)
    depsgraph = bpy.context.evaluated_depsgraph_get()
    paint = bpy.data.materials.new("Bayside Vertex Paint")
    paint.use_nodes = True
    paint.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.72

    def merge(name, objects, fixture_inverse, pivot):
        bpy.ops.object.select_all(action="DESELECT")
        for original in objects:
            geometry = bpy.data.meshes.new_from_object(original.evaluated_get(depsgraph))
            geometry.transform(Matrix.Translation(-pivot) @ fixture_inverse @ original.matrix_world)
            part = bpy.data.objects.new("Stock Export Part", geometry)
            staging.objects.link(part)
            part.select_set(True)
            bpy.context.view_layer.objects.active = part
        if len(objects) > 1:
            bpy.ops.object.join()
        merged = bpy.context.view_layer.objects.active
        bake_palette(merged.data, paint)
        merged.name = name
        merged.location = pivot
        return merged

    try:
        for fixture_name, stock in (
            ("ShelfBay", (("Grocery carton", "Printed product band"), ("Juice bottle", "Bottle cap"))),
            ("ProduceBin", (("Fresh produce", ""),)),
        ):
            fixture = library.children[fixture_name]
            anchor = next(obj for obj in fixture.objects if obj.type == "EMPTY")
            inverse = anchor.matrix_world.inverted()
            meshes = [obj for obj in fixture.objects if obj.type == "MESH"]
            frame = set(meshes)
            index = 0
            for item_name, detail_name in stock:
                products = sorted((obj for obj in meshes if obj.name.startswith(item_name)),
                                  key=lambda obj: obj.name)
                details = {obj.name.removeprefix(detail_name): obj for obj in meshes
                           if detail_name and obj.name.startswith(detail_name)}
                for item in products:
                    parts = [item]
                    if detail_name:
                        parts.append(details[item.name.removeprefix(item_name)])
                    frame.difference_update(parts)
                    pivot = inverse @ item.matrix_world.translation
                    merge(f"{fixture_name}Item{index:02d}", parts, inverse, pivot)
                    index += 1
            merge(f"{fixture_name}Frame", sorted(frame, key=lambda obj: obj.name), inverse, Vector())

        output = Path(bpy.data.filepath).resolve().parents[2] / "assets/bayside/shelf_stock.glb"
        bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB", collection=staging.name,
                                 export_vertex_color="ACTIVE", export_animations=False)
    finally:
        for obj in list(staging.objects):
            bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.collections.remove(staging)


if __name__ == "__main__":
    export_stock()
