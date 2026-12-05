class_name MenuBackdrop
extends Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	resized.connect(queue_redraw)


func _draw() -> void:
	draw_polygon(
		PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]),
		PackedColorArray([Color("#eef7ff"), Color("#d6ebff"), Color("#e6f3ff"), Color("#fafcff")])
	)
	var center := Vector2(size.x * 0.92, -size.y * 0.22)
	for radius in [size.x * 0.35, size.x * 0.40, size.x * 0.45]:
		draw_arc(center, radius, 0, PI, 52, Color("#ffffffa8"), 2.0, true)
	draw_circle(Vector2(-29, size.y + 29), size.x * 0.19, Color("#d3e9ff97"))
