class_name ScenarioThumbnail
extends Control

var scenario: ScenarioData
var locked := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	if not scenario:
		return
	draw_set_transform(Vector2.ZERO, 0, size / Vector2(240, 104))

	var sky := Color("#93d9f8")
	var ground := Color("#9bcc73")
	var sky_deep := Color("#6bc0ef")
	var sand := Color("#ede0bd")
	var cream := Color("#fff4da")
	var accent := scenario.accent
	if locked:
		sky = Color("#b8d3e3")
		ground = Color("#a9bdaf")
		sky_deep = Color("#92b8cf")
		sand = Color("#d5d2c4")
		cream = Color("#f0efe7")
		accent = accent.lerp(Color("#8fa5b6"), 0.72)

	draw_rect(Rect2(0, 0, 240, 104), sky)
	draw_circle(Vector2(183, 23), 15, cream)
	_polygon(
		[
			Vector2(0, 70),
			Vector2(57, 45),
			Vector2(110, 67),
			Vector2(178, 51),
			Vector2(240, 69),
			Vector2(240, 104),
			Vector2(0, 104)
		],
		sky_deep
	)
	draw_rect(Rect2(0, 75, 240, 29), ground)

	match scenario.setting:
		ScenarioData.Setting.MARKET:
			draw_rect(Rect2(0, 79, 240, 25), Color("#657185"))
			draw_rect(Rect2(42, 55, 151, 23), cream)
			draw_rect(Rect2(111, 41, 82, 36), cream)
			draw_circle(Vector2(151, 49), 32, cream)
			draw_circle(Vector2(151, 51), 26, sky_deep.darkened(0.14))
			draw_rect(Rect2(111, 52, 82, 7), accent)
			for x in [52, 74, 96, 124, 145, 166]:
				draw_rect(Rect2(x, 61, 15, 17), sky_deep.darkened(0.19))
			draw_rect(Rect2(143, 31, 17, 13), accent)
			draw_line(Vector2(146, 35), Vector2(156, 35), cream, 2, true)
			draw_circle(Vector2(148, 40), 1.5, cream)
			draw_circle(Vector2(154, 40), 1.5, cream)
			for x in range(81, 201, 26):
				draw_line(Vector2(x, 90), Vector2(x - 8, 103), cream, 2, true)
			_tree(27, 79, ground.darkened(0.18), sand.darkened(0.36))
		ScenarioData.Setting.PARK:
			_polygon(
				[Vector2(46, 104), Vector2(116, 76), Vector2(132, 76), Vector2(190, 104)], cream
			)
			_tree(51, 72, ground.darkened(0.26), accent)
			_tree(196, 73, ground.darkened(0.24), accent)
			draw_rect(Rect2(93, 73, 43, 8), cream)
			draw_arc(Vector2(114, 72), 12, PI, TAU, 12, Color.WHITE, 3, true)
		ScenarioData.Setting.COURT, ScenarioData.Setting.STADIUM:
			_polygon(
				[Vector2(29, 104), Vector2(63, 65), Vector2(183, 65), Vector2(218, 104)], accent
			)
			draw_polyline(
				PackedVector2Array(
					[Vector2(45, 103), Vector2(70, 70), Vector2(176, 70), Vector2(202, 103)]
				),
				cream,
				2,
				true
			)
			draw_line(Vector2(58, 88), Vector2(190, 88), cream, 2, true)
			draw_line(Vector2(123, 70), Vector2(123, 103), cream, 2, true)
			if scenario.setting == ScenarioData.Setting.STADIUM:
				draw_rect(Rect2(47, 52, 148, 10), cream)
				for x in range(65, 190, 28):
					draw_rect(Rect2(x, 36, 3, 17), cream)
					draw_rect(Rect2(x + 3, 37, 11, 8), accent)
		ScenarioData.Setting.BOARDWALK, ScenarioData.Setting.MARINA:
			draw_rect(Rect2(0, 70, 240, 16), sky_deep.darkened(0.12))
			draw_rect(Rect2(0, 85, 240, 19), sand)
			if scenario.setting == ScenarioData.Setting.MARINA:
				_polygon(
					[Vector2(165, 72), Vector2(222, 72), Vector2(211, 81), Vector2(174, 81)], cream
				)
				_polygon([Vector2(191, 48), Vector2(191, 70), Vector2(171, 70)], cream)
				draw_rect(Rect2(39, 62, 38, 24), accent)
				draw_rect(Rect2(74, 71, 30, 15), accent.lightened(0.18))
			else:
				_kiosk(52, accent, cream)
				_kiosk(136, accent.lightened(0.2), cream)
		ScenarioData.Setting.PLAZA, ScenarioData.Setting.PAVILION:
			draw_rect(Rect2(0, 83, 240, 21), sand)
			_polygon([Vector2(54, 56), Vector2(120, 32), Vector2(189, 56)], accent)
			draw_rect(Rect2(61, 55, 122, 5), cream)
			for x in [67, 99, 131, 163]:
				draw_rect(Rect2(x, 59, 10, 26), cream)
			draw_rect(Rect2(55, 85, 138, 5), cream)


func _tree(x: float, y: float, leaves: Color, trunk: Color) -> void:
	draw_rect(Rect2(x - 2, y - 11, 4, 18), trunk)
	draw_circle(Vector2(x - 5, y - 19), 11, leaves)
	draw_circle(Vector2(x + 4, y - 23), 13, leaves.lightened(0.09))


func _kiosk(x: float, accent: Color, cream: Color) -> void:
	draw_rect(Rect2(x + 3, 55, 53, 31), cream)
	draw_rect(Rect2(x + 11, 61, 38, 12), accent.darkened(0.15))
	for segment in range(6):
		var stripe := accent if segment % 2 == 0 else cream
		draw_rect(Rect2(x + segment * 10, 49, 10, 10), stripe)


func _polygon(points: Array[Vector2], color: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points), color)
