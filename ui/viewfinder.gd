class_name Viewfinder
extends Control

var inset := Vector2(34, 30)
var arms := 23.0
var show_center := true
var show_thirds := true
var framed := false:
	set(value):
		if framed != value:
			framed = value
			queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var area := Rect2(inset, size - inset * 2.0)
	var left := area.position.x
	var top := area.position.y
	var right := area.end.x
	var bottom := area.end.y
	_corner(Vector2(left, top), Vector2.RIGHT, Vector2.DOWN)
	_corner(Vector2(right, top), Vector2.LEFT, Vector2.DOWN)
	_corner(Vector2(left, bottom), Vector2.RIGHT, Vector2.UP)
	_corner(Vector2(right, bottom), Vector2.LEFT, Vector2.UP)

	if show_thirds:
		var grid_color := Color(1, 1, 1, 0.19)
		for fraction in [1.0 / 3.0, 2.0 / 3.0]:
			var x: float = left + area.size.x * fraction
			var y: float = top + area.size.y * fraction
			draw_line(Vector2(x, top + 6), Vector2(x, bottom - 6), grid_color, 1.0, true)
			draw_line(Vector2(left + 6, y), Vector2(right - 6, y), grid_color, 1.0, true)
	if show_center:
		var center := size * 0.5
		var focus := Color("#b0efab") if framed else Color("#fffdf2d1")
		draw_line(center - Vector2(9, 0), center + Vector2(9, 0), focus, 2, true)
		draw_line(center - Vector2(0, 9), center + Vector2(0, 9), focus, 2, true)


func _corner(origin: Vector2, horizontal: Vector2, vertical: Vector2) -> void:
	var points := PackedVector2Array([origin + horizontal * arms, origin, origin + vertical * arms])
	draw_polyline(points, Color("#17324d70"), 4.0, true)
	draw_polyline(points, Color("#ffffffeb"), 2.0, true)
