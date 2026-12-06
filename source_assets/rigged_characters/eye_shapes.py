"""Add small independent eye movements using the rig's blink masks."""

from mathutils import Vector


def add_eye_gaze(obj):
    keys = obj.data.shape_keys.key_blocks
    basis = keys[0]
    masks = (keys.get("blink_L"), keys.get("blink_R"))
    if any(mask is None for mask in masks):
        return

    eyes = [
        index for index, point in enumerate(basis.data)
        if any((mask.data[index].co - point.co).length > 0.0001 for mask in masks)
    ]
    for name, x, z in (
        ("gaze_left", 0.015, 0),
        ("gaze_right", -0.015, 0),
        ("gaze_up", 0, 0.011),
        ("gaze_down", 0, -0.011),
    ):
        pose = obj.shape_key_add(name=name, from_mix=False)
        for index in eyes:
            point = basis.data[index].co
            curve = x * (0.39 if point.x > 0 else -0.39) + z * 0.31
            pose.data[index].co = point + Vector((x, curve, z))
