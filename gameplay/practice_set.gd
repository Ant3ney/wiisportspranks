extends ScenarioWorld

const WHITE := Color("#fff7e8")
const BLUE := Color("#316ab7")
const PAVING := Color("#ded3b8")
const GRASS := Color("#82c35c")
const WATER := Color("#42b4e9")
const WOOD := Color("#be8b63")
const SIGN_FONT := preload("res://assets/fonts/BarlowCondensed-ExtraBoldItalic.ttf")

var _set: SetGeometry
var _accent: Color


func _ready() -> void:
	_set = SetGeometry.new(self)
	_accent = scenario.accent if scenario else BLUE
	var setting := scenario.setting if scenario else ScenarioData.Setting.PARK

	_build_backdrop()
	var is_waterfront := setting in [ScenarioData.Setting.BOARDWALK, ScenarioData.Setting.MARINA]
	_build_floor(Color("#dbb78d") if is_waterfront else PAVING)

	match setting:
		ScenarioData.Setting.PARK:
			_build_park()
		ScenarioData.Setting.COURT:
			_build_court(false)
		ScenarioData.Setting.STADIUM:
			_build_court(true)
		ScenarioData.Setting.BOARDWALK:
			_build_waterfront(false)
		ScenarioData.Setting.MARINA:
			_build_waterfront(true)
		ScenarioData.Setting.PLAZA:
			_build_plaza(false)
		ScenarioData.Setting.PAVILION:
			_build_plaza(true)

	if scenario:
		_add_sign(scenario.location, Vector3(0, 3.98, -9.85))


func _build_backdrop() -> void:
	_set.box(Vector3(0, -0.78, -18), Vector3(116, 0.1, 105), WATER)
	_set.sphere(Vector3(-30, -1, -46), Vector3(30, 13, 21), Color("#75bc94"))
	_set.sphere(Vector3(24, -0.8, -51), Vector3(42, 13, 22), Color("#6cad9c"))
	_set.sphere(Vector3(39, -1.8, -45), Vector3(28, 10, 22), Color("#85c398"))
	for cloud in [
		Vector3(-22, 13, -38), Vector3(9, 14, -47), Vector3(27, 9, -41), Vector3(4, 18, 31)
	]:
		_set.sphere(cloud, Vector3(8.0, 1.7, 3.0), WHITE)
		_set.sphere(cloud + Vector3(-0.9, 0.8, 0), Vector3(4.5, 2.9, 3.4), WHITE)


func _build_floor(color: Color) -> void:
	_set.box(Vector3(0, -0.32, 0), Vector3(28, 0.64, 24), color, true)
	_set.box(Vector3(0, 0.60, -11.7), Vector3(28, 0.15, 0.16), WHITE)
	_set.box(Vector3(0, 0.60, 11.7), Vector3(28, 0.15, 0.16), WHITE)
	_set.collider(Vector3(0, 2, -11.9), Vector3(28, 4, 0.3))
	_set.collider(Vector3(0, 2, 11.9), Vector3(28, 4, 0.3))
	for side in [-1.0, 1.0]:
		_set.box(Vector3(13.7 * side, 0.60, 0), Vector3(0.16, 0.15, 24), WHITE)
		_set.collider(Vector3(13.9 * side, 2, 0), Vector3(0.3, 4, 24))
		for x in range(-12, 13, 4):
			_set.box(Vector3(x, 0.33, 11.7 * side), Vector3(0.16, 0.67, 0.16), BLUE)
		for z in range(-9, 10, 6):
			_set.box(Vector3(13.7 * side, 0.33, z), Vector3(0.16, 0.67, 0.16), BLUE)


func _build_park() -> void:
	_set.box(Vector3(0, 0.012, -5.8), Vector3(26, 0.024, 10), GRASS)
	_set.box(Vector3(0, 0.026, -5.8), Vector3(4.5, 0.02, 10), PAVING)
	_set.box(Vector3(0, 0.016, 1.7), Vector3(9.4, 0.023, 7.8), Color("#eee2c9"))
	_set.disc(Vector3(-4.8, 0.22, -2.9), 3.2, 0.44, WHITE)
	_set.disc(Vector3(-4.8, 0.447, -2.9), 2.83, 0.04, WATER)
	_set.disc(Vector3(-4.8, 0.79, -2.9), 0.42, 0.72, WHITE)
	_set.disc(Vector3(-4.8, 1.18, -2.9), 1.18, 0.12, Color("#c9e5ee"))
	_set.collider(Vector3(-4.8, 0.22, -2.9), Vector3(2.65, 0.44, 2.65))
	_bench(Vector3(-7, 0, 2.2))
	_bench(Vector3(6, 0, 0.4))
	_kiosk(Vector3(6.9, 0, -7.5), _accent)
	_sign_board(6.0, _accent)
	for spot in [Vector3(-9, 0, -6), Vector3(-11, 0, 2), Vector3(10, 0, 1), Vector3(-6, 0, -9)]:
		_tree(spot)


func _build_court(stadium: bool) -> void:
	var surface := Color("#5996ce") if stadium else Color("#559e8f")
	_set.box(Vector3(0, 0.015, 0.0), Vector3(17.8, 0.03, 18.6), surface)
	for side in [-1.0, 1.0]:
		_set.box(Vector3(side * 8.1, 0.038, 0), Vector3(0.095, 0.014, 17.2), WHITE)
		_set.box(Vector3(0, 0.038, side * 8.6), Vector3(16.3, 0.014, 0.095), WHITE)
		_set.box(Vector3(0, 0.038, -2 + side * 2.5), Vector3(12.0, 0.014, 0.095), WHITE)
		_set.box(Vector3(side * 6.0, 0.038, -2), Vector3(0.095, 0.014, 5.0), WHITE)
		_set.box(Vector3(side * 6.2, 0.55, -2), Vector3(0.19, 1.1, 0.19), _accent, true)
		_bench(Vector3(side * 10.3, 0, 3.5))
	_set.box(Vector3(0, 0.95, -2), Vector3(12, 0.14, 0.13), WHITE)
	_set.box(Vector3(0, 0.49, -2), Vector3(12, 0.85, 0.045), Color("#a7c7d8"), true)
	if stadium:
		for step in range(3):
			var height := 0.35 + step * 0.45
			_set.box(
				Vector3(0, height * 0.5, -7.0 - step * 1.24),
				Vector3(24, height, 1.24),
				_accent.lightened(step * 0.12),
				true
			)
	_sign_board(8.4, _accent)


func _build_waterfront(marina: bool) -> void:
	for z in range(-10, 12, 2):
		_set.box(Vector3(0, 0.012, z), Vector3(27.5, 0.018, 0.055), Color("#c99d77"))
	if marina:
		for position in [Vector3(-4.8, 0.6, -3.4), Vector3(5.5, 0.6, -4.2), Vector3(7, 0.6, -6.7)]:
			_set.box(position, Vector3(1.7, 1.2, 1.65), _accent, true)
			_set.box(position + Vector3(0, 0.615, 0), Vector3(1.74, 0.06, 1.7), WHITE)
		_set.box(Vector3(7.4, -0.36, -14.3), Vector3(9.0, 0.42, 2.0), WHITE)
		_set.box(Vector3(7.4, 0.15, -14.3), Vector3(3.8, 0.65, 1.6), _accent)
	else:
		_kiosk(Vector3(-6.1, 0, -6.5), _accent)
		_kiosk(Vector3(6.1, 0, -6.5), _accent.lightened(0.22))
		_bench(Vector3(-6.0, 0, 1.5))
		_bench(Vector3(5.0, 0, 1.5))
	_sign_board(8.2, _accent)


func _build_plaza(pavilion: bool) -> void:
	_set.box(Vector3(0, 0.13, -6.1), Vector3(14.5, 0.26, 5.4), WHITE, true)
	_set.box(Vector3(0, 0.06, -3.4), Vector3(10, 0.12, 0.8), WHITE, true)
	if pavilion:
		_set.box(Vector3(0, 3.18, -6.35), Vector3(14.7, 0.22, 5.9), _accent)
		for x in [-6.5, 6.5]:
			_set.box(Vector3(x, 1.64, -4.0), Vector3(0.38, 3.0, 0.38), WHITE, true)
	else:
		_set.box(Vector3(0, 1.52, -8.45), Vector3(14.5, 3.02, 1.7), WHITE, true)
		for x in [-5.0, 0.0, 5.0]:
			_set.box(Vector3(x, 1.63, -7.58), Vector3(2.0, 1.53, 0.04), Color("#87bddf"))
	_sign_board(9.6, _accent)
	for x in [-10.0, 10.0]:
		_set.box(Vector3(x, 0.22, -0.9), Vector3(2.1, 0.44, 2.1), _accent, true)
		_tree(Vector3(x, 0.35, -0.9))


func _tree(position: Vector3) -> void:
	_set.box(position + Vector3(0, 0.65, 0), Vector3(0.25, 1.3, 0.25), WOOD, true)
	_set.sphere(position + Vector3(-0.28, 1.96, 0.06), Vector3(2.0, 1.9, 1.9), GRASS)
	_set.sphere(position + Vector3(0.56, 2.09, 0), Vector3(1.52, 1.65, 1.62), Color("#a3d767"))


func _kiosk(position: Vector3, color: Color) -> void:
	_set.box(position + Vector3(0, 1.11, 0), Vector3(3.2, 2.22, 2.45), WHITE, true)
	_set.box(position + Vector3(0, 1.46, 1.25), Vector3(2.5, 0.82, 0.06), Color("#7da6bd"))
	_set.box(position + Vector3(0, 2.21, 0.32), Vector3(3.62, 0.20, 3.3), color)


func _bench(position: Vector3) -> void:
	_set.box(position + Vector3(0, 0.38, 0), Vector3(2.05, 0.17, 0.66), WOOD, true)
	_set.box(position + Vector3(0, 0.67, -0.27), Vector3(2.05, 0.28, 0.12), WOOD, true)
	for x in [-0.8, 0.8]:
		_set.box(position + Vector3(x, 0.17, 0), Vector3(0.15, 0.34, 0.55), BLUE)


func _sign_board(width: float, color: Color) -> void:
	_set.box(Vector3(0, 3.97, -9.98), Vector3(width, 0.89, 0.24), color)
	for x in [-1.0, 1.0]:
		_set.box(Vector3(x * (width * 0.5 - 0.27), 1.97, -10.04), Vector3(0.15, 3.94, 0.18), WHITE)


func _add_sign(text: String, position: Vector3) -> void:
	var sign := Label3D.new()
	sign.text = text.to_upper()
	sign.font = SIGN_FONT
	sign.font_size = 53
	sign.pixel_size = 0.0123
	sign.outline_size = 0
	sign.position = position
	add_child(sign)
