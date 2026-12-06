"""Build the editable Bayside waterfront model library in Blender."""

import math
import sys
from itertools import pairwise
from pathlib import Path
from types import SimpleNamespace

import bmesh
import bpy
from mathutils import Matrix, Vector

SOURCE = Path(__file__).resolve().parent
ROOT = SOURCE.parents[1]
PALETTE = {
    "Ivory": "fbf2db",
    "White": "fdf9ef",
    "Stone": "d9c6a4",
    "Trim": "d4e2de",
    "Mint": "9bd8cd",
    "Seafoam": "3d9e91",
    "Navy": "234668",
    "Blue": "277fc8",
    "Glass": "6cb9df",
    "Bluegray": "528397",
    "Steel": "a9bcc1",
    "Charcoal": "384650",
    "Caramel": "bd8860",
    "Wood": "dbb184",
    "Deck": "e4c295",
    "Brick": "d77557",
    "Coral": "ee6955",
    "Yellow": "f0b747",
    "Lavender": "aa99ce",
    "Lawn": "7dba69",
    "Leaf": "58a649",
    "Lime": "91cf56",
    "Pine": "337e69",
    "Sand": "eddbc1",
    "Water": "39bbcb",
    "Aqua": "4abbba",
    "Court": "56aeb1",
    "Clay": "c86e53",
    "Runner": "6aa587",
    "Rubber": "323c46",
    "Paving": "dcded4",
    "GlassTint": "6caec4",
}


def linear(value):
    return value / 12.92 if value <= 0.04045 else ((value + 0.055) / 1.055) ** 2.4


def material(name, hex_color):
    mat = bpy.data.materials.new("WF " + name)
    rgba = tuple(linear(int(hex_color[i : i + 2], 16) / 255) for i in (0, 2, 4)) + (
        1.0,
    )
    mat.diffuse_color = rgba if name != "GlassTint" else (*rgba[:3], 0.42)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = rgba
    shader.inputs["Roughness"].default_value = 0.38 if name.startswith("Glass") else 0.7
    if name == "GlassTint":
        shader.inputs["Alpha"].default_value = 0.42
        mat.surface_render_method = "BLENDED"
    return mat


class Library:
    def __init__(self, scene):
        self.scene = scene
        self.collection = bpy.data.collections.new("Waterfront Models")
        scene.collection.children.link(self.collection)
        self.palette = {name: material(name, rgb) for name, rgb in PALETTE.items()}
        self.models = []

    def model(self, name, location=None):
        if location is None:
            i = len(self.models)
            location = ((i % 6) * 196.0, (i // 6) * 146.0, 0.0)
        model = Model(self, name, location)
        self.models.append(model)
        return model


class Model:
    def __init__(self, lib, name, at):
        self.lib = lib
        self.name = name
        self.at = Vector(at)
        self.collection = bpy.data.collections.new(name)
        lib.collection.children.link(self.collection)
        self.origin = bpy.data.objects.new(name + " Origin", None)
        self.origin.location = self.at
        self.origin.empty_display_size = 1.0
        self.collection.objects.link(self.origin)
        self.parts = []

    def _object(self, name, mesh, color, at, solid, smooth=False):
        obj = bpy.data.objects.new(name, mesh)
        mesh.materials.append(self.lib.palette[color])
        self.collection.objects.link(obj)
        obj.location = self.at + Vector(at)
        if solid:
            obj["Waterfront collision"] = True
        if smooth:
            for polygon in mesh.polygons:
                polygon.use_smooth = True
        self.parts.append(obj)
        return obj

    def box(self, name, x, y, z, color, solid=False, bevel=0.0):
        center = [(lo + hi) * 0.5 for lo, hi in (x, y, z)]
        size = [hi - lo for lo, hi in (x, y, z)]
        if min(size) <= 1e-5:
            return None
        mesh = bpy.data.meshes.new(name)
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1, matrix=Matrix.Diagonal((*size, 1)))
        bm.to_mesh(mesh)
        bm.free()
        obj = self._object(name, mesh, color, center, solid, bool(bevel))
        if bevel:
            modifier = obj.modifiers.new("Soft edge", "BEVEL")
            modifier.width = bevel
            modifier.segments = 2
            obj.modifiers.new("Face normals", "WEIGHTED_NORMAL")
        return obj

    def cuboid(self, name, center, size, color, solid=False, bevel=0.0):
        bounds = [(v - d / 2, v + d / 2) for v, d in zip(center, size)]
        return self.box(name, *bounds, color, solid, bevel)

    def poly(self, name, vertices, faces, color, solid=False):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(vertices, [], faces)
        mesh.update()
        return self._object(name, mesh, color, (0, 0, 0), solid)

    def pipe(self, name, a, b, diameter, color, sides=12, taper=1.0):
        a, b = Vector(a), Vector(b)
        direction = b - a
        bm = bmesh.new()
        bmesh.ops.create_cone(
            bm,
            cap_ends=True,
            cap_tris=False,
            segments=sides,
            radius1=diameter * 0.5,
            radius2=diameter * taper * 0.5,
            depth=direction.length,
        )
        mesh = bpy.data.meshes.new(name)
        bm.to_mesh(mesh)
        bm.free()
        obj = self._object(name, mesh, color, (a + b) * 0.5, False, True)
        obj.rotation_mode = "QUATERNION"
        obj.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(
            direction.normalized()
        )
        return obj

    def ellipsoid(self, name, center, size, color, segments=12, rings=8):
        mesh = bpy.data.meshes.new(name)
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(
            bm,
            u_segments=segments,
            v_segments=rings,
            radius=0.5,
            matrix=Matrix.Diagonal((*size, 1)),
        )
        bm.to_mesh(mesh)
        bm.free()
        return self._object(name, mesh, color, center, False, True)

    def gable(self, name, x, y, eave, ridge, color):
        west, east = x
        south, north = y
        # The list is repeated at the opposite edge so both gable ends have their own face.
        vertices = [
            (u, v, z)
            for v in (south, north)
            for u, z in ((west, eave), ((west + east) / 2, ridge), (east, eave))
        ]
        return self.poly(
            name,
            vertices,
            [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (0, 2, 5, 3)],
            color,
        )


def portals(width, sizes, centers=None):
    positions = centers if centers is not None else [width / 2]
    return [
        (x - size / 2, x + size / 2, 0.0, height)
        for x, (size, height) in zip(positions, sizes)
    ]


def wall_x(model, label, x, y, bottom, top, holes, tint):
    """Leave apertures completely clear across the wall thickness."""
    west, east = x
    cuts = {west, east}
    for a, b, _, _ in holes:
        cuts.update((a, b))
    ordered = sorted(cuts)
    for left, right in pairwise(ordered):
        height = bottom
        midpoint = (left + right) * 0.5
        openings = sorted((lo, hi) for a, b, lo, hi in holes if a < midpoint < b)
        for low, high in openings:
            model.box(label, (left, right), y, (height, low), tint, True)
            height = high
        model.box(label, (left, right), y, (height, top), tint, True)


def windows(model, spans, y, tint="GlassTint"):
    for x0, x1, low, high in spans:
        center = sum(y) * 0.5
        model.box(
            "Window glass",
            (x0 + 0.025, x1 - 0.025),
            (center - 0.016, center + 0.016),
            (low + 0.022, high - 0.022),
            tint,
            True,
        )
        for x in [x0 + 0.036, (x0 + x1) * 0.5, x1 - 0.036]:
            model.cuboid(
                "Ivory mullions",
                (x, center, (low + high) / 2),
                (0.072, 0.14, high - low),
                "White",
            )
        for z in [low + 0.04, high - 0.04]:
            model.box(
                "Window sill and head",
                (x0, x1),
                (center - 0.085, center + 0.085),
                (z - 0.043, z + 0.043),
                "Trim",
                False,
                0.018,
            )


def window_row(width, count, lo, hi, opening=None):
    spans = []
    for i in range(count):
        center = width * (i + 0.5) / count
        half = width / count * 0.34
        if opening and any(
            center + half + 0.75 > a and center - half - 0.75 < b
            for a, b, _, _ in opening
        ):
            continue
        spans.append((center - half, center + half, lo, hi))
    return spans


def floor_hole(model, label, outer, hole, bottom, top, tint):
    (x0, x1), (y0, y1) = outer
    (a, b), (c, d) = hole
    for x, y in [
        ((x0, a), (y0, y1)),
        ((b, x1), (y0, y1)),
        ((a, b), (y0, c)),
        ((a, b), (d, y1)),
    ]:
        model.box(label, x, y, (bottom, top), tint, True)


def shell(
    model,
    w,
    d,
    h,
    paint,
    front,
    back=(),
    windows_count=7,
    lower=3.85,
    thickness=0.30,
    roof=True,
    floor=True,
    upper_windows=(),
):
    if floor:
        model.box("Ground slab", (0, w), (0, d), (-0.15, 0), "Paving", True)
    if roof:
        model.box("Roof slab", (0, w), (0, d), (h - 0.36, h), "White", True, 0.085)
    front_glass = window_row(w, windows_count, 0.52, lower - 0.50, front)
    facade = front_glass + list(upper_windows)
    wall_x(
        model,
        "South wall",
        (0, w),
        (0, thickness),
        0,
        h - 0.23,
        list(front) + facade,
        paint,
    )
    windows(model, facade, (0, thickness))
    back_glass = window_row(w, max(2, windows_count - 2), 0.75, lower - 0.50, back)
    wall_x(
        model,
        "North wall",
        (0, w),
        (d - thickness, d),
        0,
        h - 0.23,
        list(back) + back_glass,
        paint,
    )
    windows(model, back_glass, (d - thickness, d))
    for x in [(0, thickness), (w - thickness, w)]:
        model.box(
            "Side wall", x, (thickness, d - thickness), (0, h - 0.23), paint, True
        )
    for passages, y in [(front, 0.17), (back, d - 0.17)]:
        for a, b, _, top in passages:
            model.box(
                "Entry lintel",
                (a - 0.14, b + 0.14),
                (y - 0.13, y + 0.13),
                (top, top + 0.16),
                "Navy",
            )
            for x in (a - 0.06, b + 0.06):
                model.cuboid("Entry jamb", (x, y, top / 2), (0.12, 0.24, top), "Trim")


def layer(model, w, d, elevation, stairwell=None):
    outer = ((0.30, w - 0.30), (0.30, d - 0.30))
    if stairwell:
        floor_hole(
            model, "Upper slab", outer, stairwell, elevation - 0.30, elevation, "Ivory"
        )
    else:
        model.box("Upper slab", *outer, (elevation - 0.30, elevation), "Ivory", True)


def stair_run(model, x, y, width, clearance, count, start=0, backwards=False):
    rise = clearance / count
    for i in range(count):
        direction = count - 1 - i if backwards else i
        step_y = y + direction * 0.28
        model.box(
            "Stair tread",
            (x, x + width),
            (step_y, step_y + 0.28),
            (start, start + rise * (i + 1)),
            "Stone",
            True,
        )
    for side in [x + 0.055, x + width - 0.055]:
        low, high = y, y + count * 0.28
        y0, y1 = (high, low) if backwards else (low, high)
        model.pipe(
            "Stair handrail",
            (side, y0, start + 0.90),
            (side, y1, start + clearance + 0.90),
            0.068,
            "White",
            sides=8,
        )


def bench(model, x, y, z=0.0, length=1.8):
    model.cuboid(
        "Bench seat", (x, y, z + 0.425), (length, 0.50, 0.08), "Wood", True, 0.035
    )
    model.cuboid(
        "Bench back",
        (x, y + 0.21, z + 0.72),
        (length, 0.075, 0.37),
        "Wood",
        False,
        0.030,
    )
    for side in [-1, 1]:
        model.cuboid(
            "Bench legs",
            (x + side * length * 0.35, y, z + 0.22),
            (0.09, 0.38, 0.44),
            "Navy",
        )


def table(model, x, y, z=0.0, umbrella=False):
    model.cuboid("Tabletop", (x, y, z + 0.726), (0.8, 0.8, 0.05), "Wood", True, 0.026)
    model.pipe("Table pedestal", (x, y, z + 0.02), (x, y, z + 0.72), 0.10, "Navy")
    for side in [-1, 1]:
        model.cuboid(
            "Dining chair",
            (x, y + side * 0.75, z + 0.425),
            (0.48, 0.49, 0.075),
            "Seafoam",
            True,
            0.032,
        )
        model.cuboid(
            "Chair back",
            (x, y + side * 0.93, z + 0.72),
            (0.45, 0.07, 0.39),
            "Seafoam",
            False,
            0.033,
        )
    if umbrella:
        shade(model, x, y, z)


def shade(model, x, y, z):
    model.pipe("Parasol pole", (x, y, z), (x, y, z + 2.38), 0.043, "Wood")
    for i in range(12):
        a = i * math.tau / 12
        b = (i + 1) * math.tau / 12
        vertices = [
            (x, y, z + 2.4),
            (x + 1.1 * math.cos(a), y + 1.1 * math.sin(a), z + 1.93),
            (x + 1.1 * math.cos(b), y + 1.1 * math.sin(b), z + 1.93),
        ]
        model.poly(
            "Parasol fabric", vertices, [(0, 1, 2)], "Coral" if i % 2 else "Ivory"
        )


def cafe(lib):
    model = lib.model("BevsCafe")
    w, d = 36.0, 34.0
    doors = portals(w, [(3.0, 2.85)])
    shell(
        model,
        w,
        d,
        8,
        "Mint",
        doors,
        portals(w, [(1.5, 2.4)], [25.8]),
        6,
        upper_windows=window_row(w, 6, 4.82, 6.81),
    )
    layer(model, w, d, 4.10, ((28.15, 33.0), (25.9, 32.4)))
    model.box(
        "Teal cafe sign fascia", (0.22, 35.78), (-0.023, 0.14), (3.24, 4.04), "Seafoam"
    )
    model.box("Teal roof coping", (0, 36), (0.20, 1.18), (7.66, 8), "Seafoam")
    wall_x(
        model,
        "Kitchen and staff partitions",
        (0.3, 35.7),
        (21.3, 21.5),
        0,
        3.8,
        [
            (4.0, 5.2, 0, 2.32),
            (17.1, 19.0, 0, 2.40),
            (24.8, 26.1, 0, 2.33),
            (29.5, 31.3, 0, 2.45),
        ],
        "Ivory",
    )
    for x in [(20.3, 20.5), (27.5, 27.7)]:
        model.box("Back-of-house divider", x, (21.5, 33.7), (0, 3.8), "Ivory", True)
    for x in [4.0, 8.25, 12.50, 17.50, 21.7]:
        for y in [4.0, 8.2, 12.6, 17.1]:
            if x == 17.5 and y < 8.3:
                continue
            table(model, x, y)
    model.box(
        "Service counter", (26, 34.4), (16, 17.1), (0, 1.06), "Seafoam", True, 0.10
    )
    model.box(
        "Service countertop",
        (25.94, 34.5),
        (15.93, 17.17),
        (1.03, 1.115),
        "Wood",
        False,
        0.028,
    )
    model.box(
        "Kitchen prep", (0.6, 14.2), (31.68, 32.62), (0, 0.91), "Steel", True, 0.045
    )
    model.box(
        "Kitchen island", (5.1, 11.2), (25.1, 26.29), (0, 0.92), "Steel", True, 0.045
    )
    for side in [(0.3, 1.12), (34.83, 35.7)]:
        model.box("Cafe wainscot", side, (0.95, 21.18), (0, 0.68), "Seafoam")
    stair_run(model, 28.35, 26.18, 1.95, 2.05, 12)
    model.box(
        "Stair landing", (28.35, 32.45), (29.54, 31.58), (1.88, 2.05), "Stone", True
    )
    stair_run(model, 30.50, 26.18, 1.95, 2.05, 12, 2.05, True)
    for x in [5.5, 10.5, 15.5, 20.5]:
        for y in [6.2, 13.3, 18.5]:
            table(model, x, y, 4.10)


def cafe_awning(lib):
    model = lib.model("CafeAwning")
    for i in range(24):
        x0, x1 = 0.46 + i * 1.46, 0.46 + (i + 1) * 1.46
        tint = "Coral" if i % 2 else "Ivory"
        vertices = [
            (x0, -2.25, 2.94),
            (x1, -2.25, 2.94),
            (x1, 0.04, 3.32),
            (x0, 0.04, 3.32),
            (x0, -2.25, 2.72),
            (x1, -2.25, 2.72),
        ]
        model.poly("Striped cafe awning", vertices, [(0, 1, 2, 3), (4, 5, 1, 0)], tint)
    for x in [0.53, 12.15, 24.1, 35.4]:
        model.pipe(
            "Bronze canopy support", (x, -0.02, 2.54), (x, -2.2, 2.89), 0.076, "Caramel"
        )


def storefront(lib, name, width, depth, height, color, accent, floors, detail=True):
    model = lib.model(name)
    main = portals(width, [(3.0, 2.7)])
    back = portals(width, [(1.5, 2.35)], [width * 0.72]) if detail else []
    windows_high = []
    for base in floors:
        windows_high.extend(
            window_row(
                width,
                max(4, int(width / 4.1)),
                base + 0.62,
                min(height - 0.62, base + 2.65),
            )
        )
    shell(
        model,
        width,
        depth,
        height,
        color,
        main,
        back,
        max(3, int(width / 4.7)),
        upper_windows=windows_high,
    )
    for base in floors:
        layer(model, width, depth, base)
    model.box(
        "Continuous coping",
        (0, width),
        (0.03, 0.50),
        (height - 0.31, height),
        "Ivory",
        False,
        0.07,
    )
    model.box(
        "Shop canopy",
        (0.45, width - 0.45),
        (0.024, min(2.3, depth * 0.1)),
        (3.00, 3.37),
        accent,
        False,
        0.08,
    )
    model.box(
        "Shop sign band",
        (width * 0.095, width * 0.905),
        (-0.022, 0.11),
        (3.47, 4.12),
        accent,
    )
    if detail:
        y = 28.3 if width == 34 else 25.3
        wall_x(
            model,
            "Stockroom wall",
            (0.30, width - 0.30),
            (y, y + 0.20),
            0,
            3.8,
            [(width * 0.65, width * 0.65 + 3.0, 0, 2.45)],
            "Ivory",
        )
        for x in [4.1, width * 0.35, width * 0.64, width - 4.2]:
            model.cuboid(
                "Retail shelving",
                (x, 15, 0.82),
                (0.84, 8.50, 1.64),
                "White",
                True,
                0.036,
            )
        model.cuboid(
            "Service counter",
            (width - 4.0, 5, 0.52),
            (4.25, 1.02, 1.04),
            accent,
            True,
            0.078,
        )
    return model


def civic(lib):
    model = lib.model("TownHall")
    w, d = 80, 66
    main = portals(w, [(4.8, 3.4)], [40])
    upper = window_row(w, 12, 5.48, 7.82) + window_row(w, 12, 9.2, 11.45)
    shell(
        model,
        w,
        d,
        15,
        "Ivory",
        main,
        portals(w, [(3, 3)], [40]),
        11,
        4.55,
        upper_windows=upper,
    )
    layer(model, w, d, 4.8, ((64.0, 69.3), (49.5, 57.4)))
    layer(model, w, d, 8.5, ((64.0, 69.3), (49.5, 57.4)))
    model.box(
        "Classical portico", (23, 57), (0.04, 7.8), (6.0, 6.52), "White", False, 0.12
    )
    model.box("Deep blue parapet", (25, 55), (-0.022, 0.19), (10.78, 12.30), "Navy")
    for x in [23.7, 29.1, 50.9, 56.3]:
        model.pipe(
            "Civic column", (x, 5.92, 0), (x, 5.92, 6.05), 0.94, "White", 20, 0.87
        )
        model.cuboid(
            "Column plinth", (x, 5.92, 0.16), (1.35, 1.35, 0.32), "Stone", True, 0.045
        )
    for x in [(19.8, 20), (60, 60.2)]:
        for y in [(0.3, 7.6), (10.0, 30.9), (33.3, 65.7)]:
            model.box("Lobby wing wall", x, y, (0, 4.50), "Ivory", True)
    wall_x(
        model,
        "Council chamber front",
        (20, 60),
        (18, 18.2),
        0,
        4.50,
        [(38, 42, 0, 3.10)],
        "Stone",
    )
    wall_x(
        model,
        "Council rear door",
        (20, 60),
        (48, 48.2),
        0,
        4.50,
        [(38.8, 41.2, 0, 2.7)],
        "Stone",
    )
    model.box("Council dais", (26.5, 53.5), (42, 47.7), (0, 0.30), "Wood", True)
    model.box("Council desk", (27, 53), (45.6, 46.7), (0.30, 1.45), "Navy", True, 0.05)
    for y in [22, 25, 28, 31, 34, 37]:
        for x in [25.2, 28.1, 31.0, 33.9, 46.1, 49.0, 51.9, 54.8]:
            bench(model, x, y, length=2.4)
    for z in [0, 4.8]:
        count = 14 if z == 0 else 11
        rise = 2.4 if z == 0 else 1.85
        stair_run(model, 64.3, 49.7, 2.18, rise, count, z)
        landing = 49.7 + count * 0.28
        model.box(
            "Civic stair landing",
            (64.3, 68.9),
            (landing, landing + 1.95),
            (z + rise - 0.2, z + rise),
            "Stone",
            True,
        )
        stair_run(model, 66.72, 49.7, 2.18, rise, count, z + rise, True)
    for x in [10.0, 70.0]:
        for y in [11.0, 18.0, 23.0, 38.0]:
            model.cuboid(
                "Public service desk",
                (x, y, 0.51),
                (4.5, 0.90, 1.02),
                "Seafoam",
                True,
                0.06,
            )


def wave_roof(model, w, d, low, high, tint):
    profile = [
        (w * i / 36, low + (high - low) * math.sin(i * math.pi / 36)) for i in range(37)
    ]
    for (l, a), (r, b) in pairwise(profile):
        vertices = [
            (l, 0, a),
            (r, 0, b),
            (r, d, b),
            (l, d, a),
            (l, 0, a - 0.28),
            (r, 0, b - 0.28),
            (r, d, b - 0.28),
            (l, d, a - 0.28),
        ]
        model.poly(
            "Curved roof panel",
            vertices,
            [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (3, 2, 6, 7)],
            tint,
        )
    for x, z in profile[4:-1:4]:
        model.pipe(
            "Laminated roof rib", (x, 0, z - 0.26), (x, d, z - 0.26), 0.24, "Navy"
        )


def ferry_terminal(lib):
    model = lib.model("FerryTerminal")
    w, d = 150, 60
    entry = portals(w, [(6, 4.3)], [126])
    shell(
        model,
        w,
        d,
        8.52,
        "Mint",
        entry,
        entry,
        18,
        lower=5.25,
        roof=False,
        upper_windows=window_row(w, 18, 5.65, 7.78),
    )
    wave_roof(model, w, d, 8.40, 12.0, "White")
    model.box(
        "Terminal blue entrance band", (111, 141), (-0.021, 0.15), (4.70, 5.59), "Navy"
    )
    for x in [8, 17, 26, 35]:
        model.cuboid(
            "Ticket counter", (x, 46, 0.52), (6.1, 1.14, 1.04), "Blue", True, 0.060
        )
    for y in [6, 12, 18, 24]:
        for x in [46, 54, 66, 74, 86, 94, 104, 115, 144]:
            bench(model, x, y, length=3.4)
    for x in [7.0, 13.5, 20, 27, 33]:
        for y in [8.0, 17.0, 24.0]:
            table(model, x, y)
    for x in [(37.98, 38.18), (109.80, 110.0)]:
        for y in [(0.30, 12.6), (16.6, 25.0)]:
            model.box("Low concourse divider", x, y, (0, 1.12), "Trim", True)
    for x in [38.25, 62, 89, 110, 147.5]:
        for y in [8, 28, 50]:
            model.pipe("Terminal support", (x, y, 0), (x, y, 8.4), 0.49, "White")
    for x in [40.5, 80.5, 115.5, 141.2]:
        model.box(
            "Suspended wayfinding",
            (x - 4.5, x + 4.5),
            (29.4, 29.65),
            (3.72, 4.60),
            "Navy",
        )


def recreation(lib):
    model = lib.model("RecreationCenter")
    w, d = 96, 68
    door = portals(w, [(4.8, 3.4)], [36])
    shell(
        model,
        w,
        d,
        10.6,
        "Blue",
        door,
        portals(w, [(3.6, 3)], [30]),
        12,
        thickness=0.40,
        roof=False,
        upper_windows=window_row(w, 12, 6.25, 9.08),
    )
    wave_roof(model, w, d, 10.46, 14.0, "White")
    model.box("Timber sport floor", (0.4, 72.40), (14.60, 67.60), (0, 0.012), "Deck")
    wall_x(
        model,
        "Lobby dividing wall",
        (0.4, 95.6),
        (14.4, 14.6),
        0,
        4.3,
        [(9, 12.6, 0, 2.8), (32, 36.8, 0, 3.2), (57, 60.6, 0, 3), (80, 83, 0, 2.8)],
        "Ivory",
    )
    for y in [(14.6, 35.7), (38.1, 54.7), (57.1, 67.6)]:
        model.box("Support wing wall", (72.4, 72.6), y, (0, 4.1), "Ivory", True)
    for x in [45.0, 49, 54, 59, 64, 69]:
        bench(model, x, 64.5, length=3.0)
    for x in [14, 54, 76]:
        bench(model, x, 8.6, length=3.6)
    model.box("Gym reception", (66, 79), (7.5, 9.0), (0, 1.05), "Mint", True, 0.09)


def aquatics(lib):
    model = lib.model("AquaticsCenter")
    w, d = 110, 80
    shell(
        model,
        w,
        d,
        9.8,
        "Aqua",
        portals(w, [(4.8, 3.45)], [53]),
        [],
        12,
        thickness=0.40,
        roof=False,
        floor=False,
        upper_windows=window_row(w, 12, 5.40, 8.60),
    )
    wave_roof(model, w, d, 9.7, 13.0, "White")
    floor_hole(
        model, "Pool deck", ((0, 68), (0, 80)), ((12, 62), (16, 41)), -0.15, 0, "Ivory"
    )
    floor_hole(
        model,
        "Teaching pool deck",
        ((68, 110), (0, 80)),
        ((75, 95), (16, 28)),
        -0.15,
        0,
        "Ivory",
    )
    for x, y, depth in [((12, 62), (16, 41), 2.15), ((75, 95), (16, 28), 1.25)]:
        model.box("Pool basin", x, y, (-depth - 0.12, -depth), "Aqua", True)
        for border in [(x[0] - 0.20, x[0]), (x[1], x[1] + 0.20)]:
            model.box("Pool sidewall", border, y, (-depth, 0), "Trim", True)
        for border in [(y[0] - 0.20, y[0]), (y[1], y[1] + 0.20)]:
            model.box("Pool sidewall", x, border, (-depth, 0), "Trim", True)
    wall_x(
        model,
        "Aquatics support wing",
        (0.4, 109.6),
        (49.8, 50.0),
        0,
        4.05,
        [(22, 26, 0, 2.7), (57, 61, 0, 2.7), (85, 89, 0, 2.7)],
        "Ivory",
    )


def market(lib):
    model = lib.model("MarketHall")
    w, d = 130, 70
    shell(
        model,
        w,
        d,
        8.15,
        "Ivory",
        portals(w, [(4.8, 3.5)]),
        portals(w, [(4.8, 3.5)]),
        16,
        upper_windows=window_row(w, 16, 5.05, 7.65),
        roof=False,
    )
    wave_roof(model, w, d, 8.07, 12.0, "Seafoam")
    model.box("Market sign panel", (42, 88), (-0.021, 0.15), (4.52, 5.32), "Seafoam")
    for row in range(7):
        for x in [21, 30, 39, 49, 78, 89, 99, 110]:
            y = 8.5 + 8.1 * row
            if y > 50:
                continue
            model.cuboid(
                "Market vendor counter",
                (x, y, 0.54),
                (5.7, 1.0, 1.08),
                "Wood",
                True,
                0.05,
            )
            model.cuboid(
                "Market stall canopy",
                (x, y + 1.6, 2.8),
                (6.0, 4.0, 0.16),
                ["Mint", "Yellow", "Coral"][row % 3],
                False,
                0.07,
            )
    for x in [31, 43, 54, 77, 89, 101]:
        for y in [55, 60.5, 65]:
            table(model, x, y)


def bigger_building(lib, name, w, d, h, color, accent, kind):
    model = lib.model(name)
    clear = 8.0 if kind == "service" else 4.1
    main = portals(w, [(5.5 if kind == "service" else 4.2, clear * 0.77)])
    shell(
        model,
        w,
        d,
        h,
        color,
        main,
        portals(w, [(5.5 if kind == "service" else 3.0, clear * 0.77)]),
        max(6, int(w / 7.0)),
        clear,
        upper_windows=window_row(w, max(6, int(w / 6)), clear + 0.79, h - 1.32)
        if kind != "service"
        else [],
    )
    model.box(
        "Painted frontage band",
        (2, w - 2),
        (-0.024, 0.15),
        (clear - 0.32, clear + 0.66),
        accent,
        False,
        0.075,
    )
    model.box("Roof coping", (0, w), (0.06, 0.80), (h - 0.25, h), "Ivory")
    if kind == "hotel":
        for floor in [4, 7.8, 11.50]:
            layer(model, w, d, floor)
        for row in [5.5, 9.25, 12.85]:
            for x in range(4, int(w - 4), 7):
                model.cuboid(
                    "Guest windows", (x, 0.028, row), (4.1, 0.04, 1.71), "Bluegray"
                )
        for x in [13, 19, 25, 33, 41, 75, 82, 88]:
            for y in [12, 18, 24]:
                table(model, x, y)
    elif kind == "library":
        for x in [16, 25, 34, 43, 52, 70, 79, 88, 97, 106]:
            for y in [25, 39, 53]:
                model.cuboid(
                    "Reading room bookcase",
                    (x, y, 0.825),
                    (1.04, 8.4, 1.65),
                    "Wood",
                    True,
                    0.035,
                )
        for x in [22, 35, 50, 75, 86, 99]:
            table(model, x, 9.0)
    elif kind == "event":
        model.box("Press riser", (30, w - 30), (d - 16, d - 7), (0, 0.52), "Navy", True)
        for x in [15, 22, w - 17, w - 23]:
            bench(model, x, 9.5, length=3.8)
    return model


def house(lib, name, color, roof_tint, two_story=False, interior=False):
    model = lib.model(name)
    w, d = 14.0, 16.0
    if interior:
        opening = portals(w, [(5.0, 2.35), (1.1, 2.23)], [3.25, 9.0])
        shell(
            model,
            w,
            d,
            3.2,
            color,
            opening,
            portals(w, [(1.15, 2.2)], [9.0]),
            3,
            thickness=0.25,
            roof=False,
        )
        for a, b in [(0.25, 2.60), (3.50, 8.0), (8.9, 12.35), (13.25, 13.75)]:
            model.box(
                "Ground-floor partition", (a, b), (6.75, 6.90), (0, 2.85), "Ivory", True
            )
        model.box(
            "Garage demising wall", (6.25, 6.40), (0.25, 6.75), (0, 2.85), "Ivory", True
        )
        for y in [(6.90, 9.15), (10.05, 15.75)]:
            model.box("Kitchen partition", (8.25, 8.4), y, (0, 2.85), "Ivory", True)
        model.box(
            "Kitchen worktop",
            (9.1, 13.35),
            (14.64, 15.39),
            (0, 0.94),
            "Seafoam",
            True,
            0.058,
        )
        model.cuboid(
            "Living room couch",
            (4.0, 13.3, 0.48),
            (2.40, 0.90, 0.96),
            "Lavender",
            True,
            0.13,
        )
        table(model, 4.0, 9.5)
        if two_story:
            floor_hole(
                model,
                "House upper floor",
                ((0, 14), (4, 16)),
                ((10.75, 12.10), (4, 9.45)),
                2.90,
                3.20,
                "Ivory",
            )
            stair_run(model, 10.85, 4.10, 1.1, 3.2, 19)
    else:
        model.box("House exterior", (0, w), (0, d), (0, 3.2), color, True)
        model.box(
            "Recessed garage door", (0.81, 5.81), (0.012, 0.075), (0.046, 2.37), "Stone"
        )
        for stripe in range(6):
            model.box(
                "Garage panel joint",
                (0.82, 5.8),
                (0, 0.027),
                (0.29 + 0.31 * stripe, 0.335 + 0.31 * stripe),
                "Trim",
            )
        model.box(
            "Front door",
            (8.55, 9.65),
            (0, 0.10),
            (0.02, 2.26),
            "Bluegray",
            False,
            0.025,
        )
        model.box(
            "Front bay glass",
            (10.28, 13.12),
            (0.008, 0.039),
            (0.94, 2.33),
            "Glass",
            False,
            0.018,
        )
    if two_story:
        if interior:
            model.box("Upper south wall", (0, w), (4, 4.25), (3.2, 6.4), color, True)
            model.box("Upper north wall", (0, w), (15.75, 16), (3.2, 6.4), color, True)
            for edge in [(0, 0.25), (13.75, 14)]:
                model.box(
                    "Upper side wall", edge, (4.25, 15.75), (3.2, 6.4), color, True
                )
        else:
            model.box("Second story", (0, w), (4, 16), (3.2, 6.4), color, True)
        model.box("Lower porch roofing", (0, 14), (0, 4), (3.05, 3.2), roof_tint)
        model.gable("Upper gabled roof", (0, 14), (4, 16), 6.4, 9.0, roof_tint)
        for x in [2.5, 7, 11.5]:
            model.box(
                "Upstairs window sill",
                (x - 0.95, x + 0.95),
                (4, 4.13),
                (4.03, 4.13),
                "White",
            )
            model.box(
                "Upstairs window",
                (x - 0.85, x + 0.85),
                (4.002, 4.042),
                (4.13, 5.51),
                "Glass",
            )
    else:
        model.gable("Gabled roof", (0, 14), (0, 16), 3.2, 5.8, roof_tint)
    for y in [3.65, 9.3]:
        model.box("Side window", (13.955, 14), (y, y + 2.55), (1.2, 2.46), "Glass")
    model.box("Porch step", (7.82, 10.22), (0.05, 1.9), (0, 0.12), "Ivory")
    return model


def stadium(lib):
    model = lib.model("FriendshipStadium")
    w, d = 260, 200
    gates = portals(w, [(6, 5.0)] * 3, [56, 130, 204])
    service = portals(w, [(8, 5.0)], [130])
    model.box("Bowl ground slab", (0, w), (0, d), (-0.15, 0), "Ivory", True)
    wall_x(
        model, "Stadium south ground wall", (0, w), (0, 0.42), 0, 5.45, gates, "Ivory"
    )
    wall_x(
        model,
        "Stadium north ground wall",
        (0, w),
        (d - 0.42, d),
        0,
        5.45,
        service,
        "Ivory",
    )
    for x in [(0, 0.42), (w - 0.42, w)]:
        model.box("Stadium end walls", x, (0.42, d - 0.42), (0, 5.45), "Ivory", True)
    for y in [(0, 10), (190, 200)]:
        for x in [(0, w)]:
            floor_hole(
                model,
                "Upper concourse deck",
                (x, y),
                ((37, 41), (y[0] + 1, y[0] + 9.04)),
                5.35,
                5.7,
                "Stone",
            )
    for x in [(0, 10), (250, 260)]:
        model.box("Upper concourse end", x, (10, 190), (5.35, 5.7), "Stone", True)
    for y in [0.08, 199.92]:
        for z in [5.65, 12.52, 19.82]:
            model.cuboid(
                "Blue stadium fascia", (130, y, z), (259.85, 0.15, 0.89), "Blue"
            )
        for i in range(22):
            x = 5.9 + i * 11.81
            model.cuboid(
                "Vertical stadium fins",
                (x, y, 13.10),
                (1.82, 0.15, 15.3),
                "Ivory" if i % 3 else "Mint",
            )
            model.cuboid(
                "Upper western glazing",
                (x + 3.08, y, 9.1),
                (4.20, 0.14, 4.50),
                "Bluegray",
            )
    for x in [0.08, 259.92]:
        for i in range(15):
            y = 7.7 + i * 12.95
            model.cuboid("End pilaster", (x, y, 12.10), (0.15, 1.8, 14.9), "Ivory")
            model.cuboid("End glazing", (x, y + 3.4, 8.55), (0.15, 4.20, 4.5), "Glass")
    for side in [0, 1]:
        for row in range(40):
            y = (
                (43.15 - row * 0.85, 44 - row * 0.85)
                if side == 0
                else (156 + row * 0.85, 156.85 + row * 0.85)
            )
            landing = 0.40 + row * 0.348
            for left, right in [(34, 53), (59, 127), (133, 201), (207, 226)]:
                tint = ["Navy", "Blue", "Blue", "Mint", "Ivory"][(row // 3) % 5]
                model.box(
                    "Bowl tread",
                    (left, right),
                    y,
                    (landing - 0.26, landing),
                    tint,
                    True,
                )
                if row % 2 == 0:
                    model.box(
                        "Seating backs",
                        (left + 0.08, right - 0.08),
                        (y[0] + 0.52, y[0] + 0.64),
                        (landing, landing + 0.38),
                        tint,
                    )
            for a, b in [(53, 59), (127, 133), (201, 207)]:
                model.box(
                    "Aisle stair",
                    (a, b),
                    y,
                    (landing - 0.17, landing - 0.02),
                    "Stone",
                    True,
                )
        for row in range(28):
            x = (
                (33.15 - row * 0.85, 34 - row * 0.85)
                if side == 0
                else (226 + row * 0.85, 226.85 + row * 0.85)
            )
            landing = 0.40 + row * 0.36
            for a, b in [(44, 87), (92, 111), (116, 156)]:
                tint = ["Navy", "Blue", "Mint", "Ivory"][(row // 3) % 4]
                model.box(
                    "End bowl tread", x, (a, b), (landing - 0.24, landing), tint, True
                )
            for a, b in [(87, 92), (111, 116)]:
                model.box(
                    "End aisle stair",
                    x,
                    (a, b),
                    (landing - 0.18, landing - 0.01),
                    "Stone",
                    True,
                )
        y0, y1 = (0, 22) if side == 0 else (178, 200)
        for i in range(36):
            a, b = (260 * i / 36, 260 * (i + 1) / 36)
            za = 25.9 + 8.1 * math.sin(math.pi * i / 36)
            zb = 25.9 + 8.1 * math.sin(math.pi * (i + 1) / 36)
            vertices = [
                (a, y0, za),
                (b, y0, zb),
                (b, y1, zb - 5.2),
                (a, y1, za - 5.2),
                (a, y0, za - 0.62),
                (b, y0, zb - 0.62),
                (b, y1, zb - 5.82),
                (a, y1, za - 5.82),
            ]
            model.poly(
                "Cantilever roof",
                vertices,
                [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (3, 2, 6, 7)],
                "White",
            )
        for x in [10, 35, 62, 88, 114, 146, 172, 198, 225, 250]:
            y = 3.35 if side == 0 else 196.65
            height = 25.5 + 8.1 * math.sin(math.pi * x / 260)
            model.pipe(
                "Roof compression column",
                (x, y, 5.70),
                (x, y, height),
                0.85,
                "Navy",
                12,
                0.75,
            )
    stair_run(model, 37.2, 1.15, 1.75, 2.85, 17)
    model.box(
        "South concourse landing",
        (37.2, 40.85),
        (5.91, 7.68),
        (2.64, 2.85),
        "Stone",
        True,
    )
    stair_run(model, 39.07, 1.15, 1.75, 2.85, 17, 2.85, True)
    for x in [(146, 146.3), (161, 161.3)]:
        model.box("Broadcast suite side", x, (0.42, 9.0), (5.7, 9.78), "Ivory", True)
    wall_x(
        model,
        "Broadcast suite front",
        (146, 161.3),
        (8.7, 9.0),
        5.7,
        9.78,
        [(150.0, 152.4, 5.7, 8.35)],
        "Glass",
    )
    model.box("Broadcast desk", (148.5, 158.9), (1.25, 2.45), (5.7, 6.74), "Navy", True)


def capped_hull(model, name, axis_length, beam, top, keel, color, direction="y"):
    stations = [-0.5, -0.43, -0.34, 0, 0.34, 0.43, 0.5]
    widths = [0.19, 0.76, 1.0, 1.0, 1.0, 0.65, 0.13]
    vertices = []
    for t, fraction in zip(stations, widths):
        for lateral, z in [
            (-0.5, top),
            (-0.44, top * 0.34),
            (-0.19, keel),
            (0.19, keel),
            (0.44, top * 0.34),
            (0.5, top),
        ]:
            x = beam * fraction * lateral
            y = axis_length * t
            vertices.append((x, y, z) if direction == "y" else (y, -x, z))
    faces = [tuple(reversed(range(6))), tuple(range(36, 42))]
    for i in range(len(stations) - 1):
        for j in range(6):
            k = (j + 1) % 6
            faces.append((6 * i + j, 6 * i + k, 6 * i + 6 + k, 6 * i + 6 + j))
    return model.poly(name, vertices, faces, color, True)


def boats(lib):
    for name, paint, sail in [
        ("CabinCruiser", "Blue", False),
        ("HarborSloop", "Coral", True),
        ("DayBoat", "Yellow", False),
    ]:
        model = lib.model(name)
        capped_hull(
            model, "Waterline hull", 10, 3.5, 0.93, -0.86, "White", direction="x"
        )
        model.cuboid(
            "Painted deck edge",
            (0.04, 0, 0.83),
            (7.62, 3.36, 0.20),
            paint,
            False,
            0.095,
        )
        model.cuboid(
            "Teak deck", (0.12, 0, 0.98), (6.91, 2.99, 0.10), "Deck", False, 0.035
        )
        if sail:
            model.pipe("Sloop mast", (0.3, 0, 1.0), (0.3, 0, 8.3), 0.112, "Navy")
            model.poly(
                "Mainsail",
                [(-2.8, 0, 2.05), (0.3, 0, 2.11), (0.3, 0, 7.66)],
                [(0, 1, 2)],
                "Ivory",
            )
            model.poly(
                "Jib",
                [(0.46, 0, 2.26), (3.9, 0, 1.21), (0.46, 0, 6.28)],
                [(0, 1, 2)],
                "Mint",
            )
        else:
            model.cuboid(
                "Cabin", (0.43, 0, 1.51), (3.45, 2.59, 1.24), "White", False, 0.21
            )
            model.cuboid(
                "Pilot window",
                (0.84, 0, 1.66),
                (3.04, 2.61, 0.48),
                "Bluegray",
                False,
                0.11,
            )
            model.cuboid(
                "Cabin visor", (0.76, 0, 2.065), (3.42, 2.51, 0.22), paint, False, 0.085
            )
        for side in [-1, 1]:
            for x in [2.5, 3.5, 4.1]:
                model.pipe(
                    "Bow rail stanchion",
                    (x, side * (1.45 if x < 3.7 else 1.05), 0.92),
                    (x, side * (1.45 if x < 3.7 else 1.05), 1.38),
                    0.040,
                    "Steel",
                    8,
                )
            model.pipe(
                "Bow handrail",
                (2.5, side * 1.45, 1.38),
                (4.1, side * 1.05, 1.38),
                0.045,
                "Steel",
                8,
            )

    ferry = lib.model("BaysideFerry")
    capped_hull(ferry, "Ferry hull at mean waterline", 90, 18, 2.50, -2.4, "Navy")
    ferry.box(
        "Ferry main boarding deck", (-9, 9), (-31, 31), (2.29, 2.55), "Deck", True
    )
    ferry.box("Ferry decking", (-7.8, 7.8), (-38, 37), (2.34, 2.55), "Deck", True)
    for floor in [2.55, 6.15, 9.75]:
        ferry.box(
            "Upper deck and ceiling",
            (-8.14, 8.14),
            (-34.0, 31),
            (floor + 3.3, floor + 3.6),
            "White",
            True,
            0.12,
        )
        for y in [-27, -20.7, -14.4, -8.1, 4.6, 10.9, 17.2, 23.5]:
            ferry.box(
                "Passenger rail solid panel",
                (-8.13, -7.98),
                (y, y + 3.4),
                (floor, floor + 0.86),
                "Ivory",
                True,
            )
            ferry.box(
                "Passenger window",
                (-8.13, -8.05),
                (y, y + 3.4),
                (floor + 1.05, floor + 2.96),
                "GlassTint",
                True,
            )
            ferry.box(
                "Passenger window",
                (8.05, 8.13),
                (y, y + 3.4),
                (floor + 1.05, floor + 2.96),
                "GlassTint",
                True,
            )
        for x in [-5.1, 5.1]:
            for y in [-23, -15, -7, 8, 15, 24]:
                bench(ferry, x, y, floor, length=2.5)
        ferry.box(
            "Bluewater stripe",
            (-8.15, 8.15),
            (-34, 31),
            (floor + 3.10, floor + 3.32),
            "Blue",
        )
    ferry.box(
        "Bridge windows",
        (-6.4, 6.4),
        (18.7, 31.3),
        (13.35, 15.6),
        "Bluegray",
        False,
        0.53,
    )
    ferry.box(
        "Pilot bridge roof",
        (-6.6, 6.6),
        (17.6, 31.6),
        (15.2, 16.3),
        "White",
        False,
        0.59,
    )
    ferry.pipe("Mast", (0, 21, 15.8), (0, 21, 18), 0.31, "White")
    for y in [-12, 12]:
        ferry.cuboid(
            "Liferaft container",
            (7.27, y, 13.88),
            (1.30, 3.84, 1.25),
            "Coral",
            False,
            0.32,
        )
    for i in range(3):
        count = 11
        base = 2.55 + i * 3.6
        stair_run(ferry, -7.2, -33, 1.9, 1.8, count, base)
        ferry.box(
            "Aft stair landing",
            (-7.2, -3.16),
            (-29.92, -27.92),
            (base + 1.6, base + 1.8),
            "Deck",
            True,
        )
        stair_run(ferry, -5.12, -33, 1.9, 1.8, count, base + 1.8, True)


def urban_props(lib):
    palm = lib.model("CoastalPalm")
    trunk = [(0, 0, 0), (0.20, 0.08, 3.28), (0.55, 0.22, 6.55), (0.62, 0.29, 9.3)]
    for a, b in pairwise(trunk):
        palm.pipe("Rounded palm trunk", a, b, 0.42, "Caramel", 10, 0.88)
    for index in range(10):
        angle = math.tau * index / 10
        dx, dy = math.cos(angle), math.sin(angle)
        for step in range(5):
            t = step / 5
            u = (step + 1) / 5
            a = Vector(
                (0.62 + dx * 3.8 * t, 0.29 + dy * 3.8 * t, 9.3 + 2.32 * t - 3.1 * t * t)
            )
            b = Vector(
                (0.62 + dx * 3.8 * u, 0.29 + dy * 3.8 * u, 9.3 + 2.32 * u - 3.1 * u * u)
            )
            width = math.sin(math.pi * (t + 0.08)) * 0.72
            tangent = Vector((-dy * width, dx * width, 0))
            middle = (a + b) * 0.5
            palm.poly(
                "Folded palm leaf",
                [a, b, middle + tangent, middle - tangent],
                [(0, 2, 1), (1, 3, 0)],
                "Lime" if index % 3 == 0 else "Leaf",
            )
    palm.ellipsoid("Palm fruit", (0.62, 0.29, 9.29), (0.81, 0.77, 0.61), "Caramel")
    bench(lib.model("HarborBench"), 0, 0)
    for variant in ["TerraceTable", "TerraceParasol"]:
        table(lib.model(variant), 0, 0, umbrella=(variant == "TerraceParasol"))
    lamp = lib.model("ShoreLamp")
    lamp.pipe("Blue cast iron base", (0, 0, 0), (0, 0, 1.25), 0.34, "Navy", 14, 0.62)
    lamp.pipe("Lamppost", (0, 0, 1.1), (0, 0, 7.4), 0.18, "Navy", 12, 0.82)
    for side in [-1, 1]:
        lamp.pipe("Lamp crossarm", (0, 0, 7.16), (side * 1.04, 0, 7.28), 0.088, "Navy")
        lamp.cuboid(
            "Lantern shell",
            (side * 0.95, 0, 7.3),
            (0.66, 0.41, 0.32),
            "Navy",
            False,
            0.105,
        )
        lamp.cuboid(
            "Lamp lens",
            (side * 0.95, 0, 7.17),
            (0.45, 0.31, 0.10),
            "Ivory",
            False,
            0.045,
        )
    fountain = lib.model("HarborFountain")
    fountain.pipe("Fountain footing", (0, 0, 0), (0, 0, 0.24), 24, "Stone", 64)
    fountain.pipe(
        "Shallow fountain water", (0, 0, 0.24), (0, 0, 0.60), 22.62, "Water", 64
    )
    for i in range(64):
        a, b = math.tau * i / 64, math.tau * (i + 1) / 64
        p = lambda radius, angle, z: (
            radius * math.cos(angle),
            radius * math.sin(angle),
            z,
        )
        points = [
            p(rad, theta, z)
            for z in (0.19, 0.76)
            for rad, theta in ((11.3, a), (12, a), (12, b), (11.3, b))
        ]
        fountain.poly(
            "Limestone fountain coping",
            points,
            [(1, 2, 6, 5), (4, 5, 6, 7), (3, 0, 4, 7)],
            "Ivory",
            True,
        )
    fountain.pipe("Fountain pedestal", (0, 0, 0.22), (0, 0, 2.3), 3.3, "Ivory", 32, 0.7)
    fountain.pipe(
        "Upper fountain bowl", (0, 0, 2.16), (0, 0, 2.66), 5.63, "Mint", 32, 1.24
    )
    for i in range(10):
        ang = i * math.tau / 10
        start = (0, 0, 3.15)
        crown = (1.32 * math.cos(ang), 1.32 * math.sin(ang), 3.7)
        end = (3.27 * math.cos(ang), 3.27 * math.sin(ang), 0.64)
        fountain.pipe("Water jet", start, crown, 0.080, "Water", 6)
        fountain.pipe("Water jet", crown, end, 0.067, "Glass", 6)
    bus = lib.model("ShoreBus")
    bus.cuboid(
        "Municipal bus chassis", (0, 0, 0.89), (2.55, 12, 1.40), "Ivory", False, 0.20
    )
    bus.cuboid(
        "Bluewater transit color band",
        (0, 0, 1.51),
        (2.55, 11.85, 0.37),
        "Blue",
        False,
        0.14,
    )
    bus.cuboid(
        "Bus windows", (0, 0, 2.11), (2.47, 11.65, 0.91), "Bluegray", False, 0.19
    )
    bus.cuboid("Bus roof", (0, 0, 2.91), (2.55, 11.91, 0.78), "Ivory", False, 0.17)
    for y in [-3.86, 3.91]:
        for side in [-1, 1]:
            x = side * 1.16
            bus.pipe(
                "Bus tire", (x - 0.11, y, 0.48), (x + 0.11, y, 0.48), 0.92, "Rubber", 18
            )
    for y in [-5.2, -3.7, -2.2, -0.72, 0.75, 2.25, 3.72, 5.22]:
        for side in [-1, 1]:
            bus.cuboid(
                "Bus window divider",
                (side * 1.238, y, 2.13),
                (0.068, 0.085, 0.78),
                "Ivory",
            )
    for side in [-1, 1]:
        bus.cuboid(
            "Bus headlight",
            (side * 0.89, 5.97, 1.09),
            (0.38, 0.059, 0.22),
            "White",
            False,
            0.048,
        )


HILLS = [
    (-2800, 2300, 1300, 1100, 135),
    (-1100, 3900, 1300, 1000, 165),
    (900, 3900, 1500, 1100, 175),
    (3000, 3100, 1400, 1100, 150),
    (4900, 2200, 1500, 1200, 115),
]


def land_height(x, y):
    t = min(1, max(0, (y - 1200) / 600))
    base = 2.4 + 6 * t * t * (3 - 2 * t)
    hills = [
        h * max(0.0, 1 - ((x - cx) / rx) ** 2 - ((y - cy) / ry) ** 2) ** 2
        for cx, cy, rx, ry, h in HILLS
    ]
    return base + max(hills)


def terrain(lib):
    land = lib.model("MainlandTerrain", (0, 1200, 0))
    step = 40
    w = 12000 // step + 1
    d = 6000 // step + 1
    vertices = [
        (x * step - 5200, y * step, land_height(x * step - 5200, y * step))
        for y in range(d)
        for x in range(w)
    ]
    faces = []
    for y in range(d - 1):
        for x in range(w - 1):
            if 130 <= x < 170 and y < 30:
                continue
            i = y * w + x
            faces.append((i, i + 1, i + w + 1, i + w))
    obj = land.poly("Sculpted Bluewater shoreline and hills", vertices, faces, "Lawn")
    mesh = obj.data
    colors = mesh.color_attributes.new(
        name="Bayside Palette", type="FLOAT_COLOR", domain="POINT"
    )
    for i, (x, y, z) in enumerate(vertices):
        blend = min(1, (z - 2.4) / 125)
        field = 0.048 * math.sin(x * 0.003 + y * 0.0015) + 0.049 * math.cos(
            x * 0.0011 - y * 0.005
        )
        tint = (
            0.196 + field * 0.35 - blend * 0.069,
            0.39 + field - blend * 0.09,
            0.103 + field * 0.30 + blend * 0.07,
            1.0,
        )
        colors.data[i].color = tint
    mesh.color_attributes.active_color = colors
    for polygon in mesh.polygons:
        polygon.use_smooth = True

    pebble = lib.model("PebbleIsland", (0, 750, 0))
    vertices = [(0, 0, 4.05)]
    count = 64
    for step in range(1, 13):
        t = step / 12
        for segment in range(count):
            angle = segment * math.tau / count
            vertices.append(
                (
                    400 * t * math.cos(angle),
                    250 * t * math.sin(angle),
                    4.05 * (1 - t**4),
                )
            )
    faces = [(0, 1 + i, 1 + (i + 1) % count) for i in range(count)]
    for ring in range(11):
        for i in range(count):
            a = ring * count + 1 + i
            b = ring * count + 1 + (i + 1) % count
            faces.append((a, a + count, b + count, b))
    pebble.poly("Pebble Island elliptical terrain", vertices, faces, "Lawn")


def exterior_library(lib):
    cafe(lib)
    cafe_awning(lib)
    storefront(lib, "BoardwalkMint", 34, 40, 9, "Mint", "Seafoam", [4.10])
    storefront(lib, "BoardwalkCoral", 34, 40, 9, "Ivory", "Coral", [4.10])
    storefront(lib, "BoardwalkLavender", 34, 40, 9, "Lavender", "Navy", [4.10])
    storefront(lib, "DowntownIvory", 26, 36, 9.2, "Ivory", "Coral", [4.10])
    storefront(lib, "DowntownMint", 26, 36, 12.2, "Mint", "Blue", [4.10, 7.40])
    storefront(lib, "DowntownRose", 26, 36, 9.2, "Brick", "Seafoam", [4.10])
    bigger_building(lib, "WaterfrontHotel", 110, 84, 16, "Ivory", "Navy", "hotel")
    market(lib)
    bigger_building(lib, "VisitorCenter", 70, 56, 9, "Mint", "Blue", "public")
    bigger_building(lib, "BoatService", 102, 60, 9, "Ivory", "Blue", "service")
    ferry_terminal(lib)
    civic(lib)
    bigger_building(lib, "PublicLibrary", 120, 78, 14, "Ivory", "Seafoam", "library")
    bigger_building(lib, "PressAnnex", 120, 72, 12, "Mint", "Navy", "event")
    bigger_building(lib, "Warehouse130", 130, 70, 11, "Trim", "Blue", "service")
    bigger_building(lib, "Warehouse140", 140, 70, 11, "Trim", "Seafoam", "service")
    recreation(lib)
    aquatics(lib)
    bigger_building(lib, "Clubhouse", 80, 42, 8, "Ivory", "Blue", "public")
    bigger_building(lib, "FestivalOperations", 70, 120, 10, "Trim", "Navy", "service")
    bigger_building(lib, "MedicalPavilion", 40, 82, 7, "Ivory", "Seafoam", "public")
    bigger_building(lib, "AthleticsSupport", 62, 82, 8, "Mint", "Blue", "public")
    stadium(lib)
    for i, (wall, roof) in enumerate(
        [("White", "Bluegray"), ("Mint", "Navy"), ("Sand", "Brick")]
    ):
        house(lib, f"HouseOne{i + 1}", wall, roof)
        house(lib, f"HouseTwo{i + 1}", wall, roof, two_story=True)
    house(lib, "HouseInterior", "Ivory", "Bluegray", two_story=True, interior=True)
    boats(lib)
    urban_props(lib)
    terrain(lib)


def merged_mesh(model, collision, depsgraph, materials):
    vertices, faces, paint, glass_faces, smooth = [], [], [], [], []
    for obj in model.parts:
        if collision and not obj.get("Waterfront collision", False):
            continue
        evaluated = obj if collision else obj.evaluated_get(depsgraph)
        mesh = evaluated.to_mesh()
        try:
            base = len(vertices)
            vertices.extend((obj.matrix_world @ v.co) - model.at for v in mesh.vertices)
            for face in mesh.polygons:
                faces.append(tuple(base + v for v in face.vertices))
                smooth.append(face.use_smooth)
            if not collision:
                colors = mesh.color_attributes.get("Bayside Palette")
                tint = mesh.materials[0]
                is_glass = tint.name.rsplit(".", 1)[0].endswith("GlassTint")
                glass_faces.extend(is_glass for _ in mesh.polygons)
                color = (1, 1, 1, 1) if is_glass else tint.diffuse_color
                if colors is not None and colors.domain == "POINT":
                    paint.extend(
                        tuple(colors.data[loop.vertex_index].color)
                        for loop in mesh.loops
                    )
                else:
                    paint.extend(tuple(color) for _ in mesh.loops)
        finally:
            evaluated.to_mesh_clear()
    if not faces:
        return None
    name = model.name + ("Collision" if collision else "")
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    if not collision:
        mesh.materials.append(materials[0])
        mesh.materials.append(materials[1])
        for polygon, is_glass, use_smooth in zip(mesh.polygons, glass_faces, smooth):
            polygon.material_index = 1 if is_glass else 0
            polygon.use_smooth = use_smooth
        colors = mesh.color_attributes.new(
            name="Bayside Palette", type="FLOAT_COLOR", domain="CORNER"
        )
        colors.data.foreach_set(
            "color", [channel for color in paint for channel in color]
        )
        mesh.color_attributes.active_color = colors
    return bpy.data.objects.new(name, mesh)


def export_glb(library, target=None):
    scene = library.scene
    staging = bpy.data.collections.new("GLB Export")
    scene.collection.children.link(staging)
    depsgraph = bpy.context.evaluated_depsgraph_get()
    vertex_paint = material("Vertex Paint", "ffffff")
    materials = (vertex_paint, library.palette["GlassTint"])
    if target is None:
        target = ROOT / "assets" / "waterfront" / "waterfront_models.glb"
    selected = list(bpy.context.selected_objects)
    active = bpy.context.view_layer.objects.active
    try:
        for model in library.models:
            for collision in (False, True):
                obj = merged_mesh(model, collision, depsgraph, materials)
                if obj is not None:
                    staging.objects.link(obj)
        bpy.context.view_layer.update()
        bpy.ops.object.select_all(action="DESELECT")
        for obj in staging.objects:
            obj.select_set(True)
        bpy.ops.export_scene.gltf(
            filepath=str(target),
            export_format="GLB",
            use_selection=True,
            use_active_scene=True,
            export_animations=False,
            export_vertex_color="ACTIVE",
            export_normals=True,
        )
    finally:
        for obj in list(staging.objects):
            bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.collections.remove(staging)
        for obj in selected:
            obj.select_set(True)
        bpy.context.view_layer.objects.active = active
    return target


def export_edited_library(target=None):
    scene = bpy.context.scene
    collection = next(
        group
        for group in scene.collection.children
        if group.name.startswith("Waterfront Models")
    )
    models = []
    visibility = {}
    for group in collection.children:
        origin = next(obj for obj in group.objects if obj.type == "EMPTY")
        name = origin.name.split(" Origin", 1)[0]
        models.append(
            SimpleNamespace(
                name=name,
                at=origin.matrix_world.translation.copy(),
                parts=[obj for obj in group.objects if obj.type == "MESH"],
            )
        )
        visibility[group] = group.hide_viewport
        group.hide_viewport = False
    glass = next(
        mat for mat in bpy.data.materials if mat.name.startswith("WF GlassTint")
    )
    library = SimpleNamespace(scene=scene, models=models, palette={"GlassTint": glass})
    try:
        bpy.context.view_layer.update()
        return export_glb(library, target)
    finally:
        for group, hidden in visibility.items():
            group.hide_viewport = hidden


def build():
    window = bpy.context.window
    previous = window.scene if window else None
    scene = bpy.data.scenes.new("Bayside Waterfront Model Library")
    if window:
        window.scene = scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.length_unit = "METERS"
    try:
        library = Library(scene)
        exterior_library(library)
        bpy.context.view_layer.update()
        glb = export_glb(library)
        for model in library.models:
            if model.name in {"MainlandTerrain", "PebbleIsland"}:
                model.collection.hide_viewport = True
        source = SOURCE / "bayside_waterfront_models.blend"
        bpy.data.libraries.write(str(source), {scene}, fake_user=True, compress=True)
        return {
            "source": str(source),
            "glb": str(glb),
            "models": [model.name for model in library.models],
        }
    finally:
        if window:
            window.scene = previous


if __name__ == "__main__":
    if "--export-only" in sys.argv:
        args = sys.argv[sys.argv.index("--export-only") + 1 :]
        output = Path(args[0]).resolve() if args else None
        result = {"glb": str(export_edited_library(output))}
    else:
        result = build()
