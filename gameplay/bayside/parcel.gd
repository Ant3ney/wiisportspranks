class_name BaysideParcel
extends RefCounted

const BANKS := [20, 124]
const MODULES := [16, 38, 60, 82]
const ACCESS_BLOCKS := [35.0, 83.0, 139.0, 175.0, 199.0]
const CROSSINGS := [39.75, 87.75, 143.75, 179.75, 203.75]
const PLAZA_PLANTERS := [
	Vector2(151.5, 118.25),
	Vector2(210.5, 118.25),
	Vector2(37.5, 116.3),
	Vector2(69.5, 116.3),
	Vector2(101.5, 116.3),
	Vector2(133.5, 116.3)
]
const PAVERS := preload("res://gameplay/bayside/plaza_pavers.gdshader")
const PARKED_ORDINARY := 278
const FEATURED_STALLS := [158.5, 164.5, 191.5]
const OCCUPIED_ACCESSIBLE := [0, 3, 5, 9]
const YELLOW := Color("#f8cc56")
const ACCESS_BLUE := Color("#2883c9")

var ordinary: Array[Rect2] = []
var accessible: Array[Rect2] = []
var parked := 0
var carts: Array[BaysideShoppingCart] = []
var _parent: Node3D
var _geo: BaysideMeshes
var _ground: BaysideGround


func build(parent: Node3D, ground: BaysideGround) -> void:
	_parent = parent
	_geo = BaysideMeshes.new(parent)
	_ground = ground
	_pave_drives()
	_build_parking()
	_build_plaza()
	_loading_area()
	_geo.finish()


func _pave_drives() -> void:
	for road in [
		BaysideMeshes.bounds(0, 240, 8, 16),
		BaysideMeshes.bounds(5, 13, 8, 196),
		BaysideMeshes.bounds(227, 235, 8, 200),
		BaysideMeshes.bounds(116, 124, 0, 112),
		BaysideMeshes.bounds(5, 235, 104, 112),
		BaysideMeshes.bounds(5, 235, 184, 192),
		BaysideMeshes.bounds(13, 148, 148, 184),
		BaysideMeshes.bounds(148, 220, 176, 184)
	]:
		_ground.cover(road, BaysideMeshes.ROAD)
	for start: int in MODULES:
		for bank: int in BANKS:
			_ground.cover(Rect2(bank, start, 96, 19), BaysideMeshes.ASPHALT)
		_ground.cover(Rect2(13, start + 5.5, 214, 8), BaysideMeshes.ROAD)
	_line_dashes(18, 218, 12.0)
	_line_dashes(18, 218, 188.0)
	for start: int in MODULES:
		for run in [Vector2(17, 114), Vector2(126, 224)]:
			_line_dashes(run.x, run.y, start + 9.5)
		_arrow(Vector2(129.5, start + 7.4), 0.0)
		_arrow(Vector2(111, start + 11.6), PI)
	var splits := _cuts(20, 220, CROSSINGS + [120.0], 1.95)
	for piece in splits:
		_line_dashes(piece.x, piece.y, 108.0)
	for lane in [Vector2(7.8, 116.5), Vector2(221.4, 109.9), Vector2(118.1, 97.0)]:
		if lane.x == 118.1:
			_arrow(lane, -PI * 0.5)
		else:
			_arrow(lane, PI * 0.5)


func _line_dashes(west: float, east: float, north: float) -> void:
	for index in range(floori((east - west) / 8.0)):
		var x := west + index * 8.0
		_geo.flat(Rect2(x, north - 0.05, 2.6, 0.10), 0.006, YELLOW)


func _arrow(at: Vector2, angle: float) -> void:
	var front := at + Vector2(1.06, 0).rotated(angle)
	_geo.stripe(at + Vector2(-1.06, 0).rotated(angle), front, 0.17, 0.009)
	for y in [-0.46, 0.46]:
		_geo.stripe(at + Vector2(0.47, y).rotated(angle), front, 0.17, 0.009)


func _build_parking() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 362806
	for bank: int in BANKS:
		for start: int in MODULES:
			_row(bank, start, false)
			_row(bank, start + 13.5, start == MODULES[-1])
			_islands(bank, start)
			_islands(bank, start + 13.5, false)
			if start < MODULES[-1]:
				_median(bank, start + 19)
	_mark_accessible()

	var order: Array[Rect2] = []
	for space in ordinary:
		var center := space.get_center()
		if center.y != 98.25 or center.x < 153 or center.x > 192:
			order.append(space)
	for end in range(order.size() - 1, 0, -1):
		var selected := rng.randi_range(0, end)
		var previous := order[end]
		order[end] = order[selected]
		order[selected] = previous
	for index in PARKED_ORDINARY - FEATURED_STALLS.size():
		var center := order[index].get_center()
		var facing_north := (int(floor(center.y)) - 18) % 22 == 14
		var kind := BaysideProps.Vehicle.SUV if rng.randf() < 0.31 else BaysideProps.Vehicle.SEDAN
		BaysideProps.vehicle(
			_geo,
			BaysideMeshes.point(center.x, center.y),
			0.0 if facing_north else PI,
			kind,
			BaysideProps.CARS[rng.randi_range(0, BaysideProps.CARS.size() - 1)]
		)
		parked += 1
	for index in FEATURED_STALLS.size():
		var x: float = FEATURED_STALLS[index]
		var kind := BaysideProps.Vehicle.SUV if index == 0 else BaysideProps.Vehicle.SEDAN
		BaysideProps.vehicle(
			_geo, BaysideMeshes.point(x, 98.25), 0.0, kind, BaysideProps.CARS[index]
		)
		parked += 1
	for index in OCCUPIED_ACCESSIBLE:
		var center := accessible[index].get_center()
		var kind := BaysideProps.Vehicle.VAN if index in [0, 9] else BaysideProps.Vehicle.SEDAN
		BaysideProps.vehicle(
			_geo, BaysideMeshes.point(center.x, center.y), 0.0, kind, BaysideProps.CARS[index]
		)
		parked += 1


func _row(bank: int, south: float, access_row: bool) -> void:
	var edges: Dictionary[float, bool] = {}
	for run in [3, 51]:
		for index in range(14):
			var x := float(bank + run + index * 3)
			if access_row and _is_replaced(x):
				continue
			ordinary.append(Rect2(x, south, 3, 5.5))
			edges[x] = true
			edges[x + 3.0] = true
	for x in edges:
		_geo.flat(Rect2(x - 0.05, south, 0.10, 5.5), 0.007, BaysideMeshes.PAINT)


func _is_replaced(x: float) -> bool:
	for block: float in ACCESS_BLOCKS:
		if x >= block and x < block + 12.0:
			return true
	return false


func _mark_accessible() -> void:
	for block: float in ACCESS_BLOCKS:
		for x: float in [block, block + 6.0]:
			var spot := Rect2(x, 95.5, 3.5, 5.5)
			accessible.append(spot)
			_geo.flat(spot, 0.004, ACCESS_BLUE.darkened(0.20))
			_access_symbol(Vector2(x + 1.75, 98.30))
		for x: float in [block, block + 3.5, block + 6.0, block + 9.5, block + 12.0]:
			_geo.flat(Rect2(x - 0.05, 95.5, 0.10, 5.5), 0.008, BaysideMeshes.PAINT)
		for x: float in [block + 3.5, block + 9.5]:
			_hatch(Rect2(x + 0.06, 95.5, 2.38, 5.5))
	for index in [0, 9]:
		var pos := accessible[index].get_center()
		_geo.tube(
			BaysideMeshes.point(pos.x, 100.85),
			BaysideMeshes.point(pos.x, 100.85, 1.64),
			0.055,
			Color("#8097a8")
		)
		_geo.rounded_box(
			BaysideMeshes.point(pos.x, 100.85, 1.45), Vector3(0.46, 0.46, 0.07), ACCESS_BLUE
		)
		_geo.label("VAN", BaysideMeshes.point(pos.x, 100.802, 1.47), 0.23)


func _access_symbol(at: Vector2) -> void:
	var wheel := at + Vector2(-0.12, -0.14)
	for tick in range(11):
		var a := PI * 0.26 + tick * TAU / 14.0
		var b := a + TAU / 14.0
		_geo.stripe(
			wheel + Vector2.from_angle(a) * 0.41, wheel + Vector2.from_angle(b) * 0.41, 0.075, 0.013
		)
	for i in range(12):
		var a := i * TAU / 12.0
		var b := a + TAU / 12.0
		var head := at + Vector2(-0.10, 0.68)
		_geo.stripe(
			head + Vector2.from_angle(a) * 0.10, head + Vector2.from_angle(b) * 0.10, 0.12, 0.013
		)
	var points := [
		Vector2(-0.08, 0.48), Vector2(0.02, 0.00), Vector2(0.46, 0.00), Vector2(0.70, -0.40)
	]
	for i in range(points.size() - 1):
		_geo.stripe(at + points[i], at + points[i + 1], 0.105, 0.013)


func _hatch(area: Rect2) -> void:
	var width := area.size.x
	for index in range(11):
		var offset := -width + 0.75 * index
		var a := maxf(0, -offset)
		var b := minf(width, area.size.y - offset)
		if b > a:
			_geo.stripe(
				area.position + Vector2(a, offset + a),
				area.position + Vector2(b, offset + b),
				0.105,
				0.009
			)


func _islands(bank: int, south: float, corral := true) -> void:
	for index in [0, 93]:
		var area := Rect2(bank + index, south, 3, 5.5)
		_curbed(area)
		BaysideProps.tree(
			_geo,
			BaysideMeshes.point(area.get_center().x, south + 3.25, BaysideMeshes.FLOOR),
			6.5,
			4.30,
			bank + int(south),
			true,
			true
		)
	if corral:
		for area in [
			Rect2(bank + 45, south, 1.5, 5.5),
			Rect2(bank + 49.5, south, 1.5, 5.5),
			Rect2(bank + 46.5, south, 3, 0.5)
		]:
			_curbed(area)
		BaysideProps.corral(_geo, Rect2(bank + 46.5, south + 0.5, 3, 5), 0.0)
		for side in [-0.40, 0.40]:
			var at := BaysideMeshes.point(bank + 48 + side, south + 1.45)
			_park_cart(at, 0.0)
	else:
		var center := Rect2(bank + 45, south, 6, 5.5)
		_curbed(center)
		BaysideProps.tree(
			_geo,
			BaysideMeshes.point(bank + 48, south + 3.0, BaysideMeshes.FLOOR),
			7.15,
			4.8,
			bank - int(south),
			true,
			true
		)


func _curbed(area: Rect2) -> void:
	_geo.volume(area, 0.0, BaysideMeshes.FLOOR, BaysideMeshes.CONCRETE, true)
	_geo.flat(area.grow(-0.11), BaysideMeshes.FLOOR + 0.002, BaysideMeshes.GRASS)


func _median(bank: int, south: float) -> void:
	_curbed(Rect2(bank, south, 96, 3))
	for x: float in [bank + 1.5, bank + 94.5]:
		BaysideProps.lamp(_geo, BaysideMeshes.point(x, south + 1.5, BaysideMeshes.FLOOR), 8.0, true)
	for i in range(5):
		BaysideProps.tree(
			_geo,
			BaysideMeshes.point(bank + 13 + i * 17.5, south + 1.5, BaysideMeshes.FLOOR),
			6.0 + (i % 3) * 0.52,
			4.40,
			bank + i + int(south),
			true,
			true
		)


func _build_plaza() -> void:
	_ground.cover(Rect2(13, 101, 214, 3), BaysideMeshes.CONCRETE)
	_ground.cover(Rect2(116, 101, 8, 3), BaysideMeshes.ROAD)
	_ground.cover(Rect2(13, 112, 214, 8), BaysideMeshes.CONCRETE)
	_geo.volume(Rect2(13, 112, 7, 8), 0.0, BaysideMeshes.FLOOR, BaysideMeshes.CONCRETE, true)
	_geo.volume(Rect2(220, 112, 7, 8), 0.0, BaysideMeshes.FLOOR, BaysideMeshes.CONCRETE, true)

	for span in _cuts(13, 227, CROSSINGS + [120.0], 1.5, 4.0):
		_geo.volume(
			Rect2(span.x, 101, span.y - span.x, 3),
			0,
			BaysideMeshes.FLOOR,
			BaysideMeshes.CONCRETE,
			true
		)

	for span in _cuts(20, 220, CROSSINGS, 1.5):
		_geo.volume(
			Rect2(span.x, 112, span.y - span.x, 1.5),
			0,
			BaysideMeshes.FLOOR,
			BaysideMeshes.CONCRETE,
			true
		)
		_pavers(Rect2(span.x, 112, span.y - span.x, 1.5))
	_geo.volume(Rect2(20, 113.5, 200, 6.5), 0, BaysideMeshes.FLOOR, BaysideMeshes.CONCRETE, true)
	_pavers(Rect2(20, 113.5, 200, 6.5))

	for x: float in CROSSINGS:
		_geo.ramp(Rect2(x - 1.5, 112, 3.0, 1.5), BaysideMeshes.FLOOR, BaysideMeshes.CONCRETE)
		for band in range(15):
			_geo.flat(
				Rect2(x - 1.38, 101.12 + 0.719 * band, 2.76, 0.32), 0.012, BaysideMeshes.PAINT
			)
		_geo.flat(
			Rect2(x - 1.50, 113.53, 3.0, 0.27), BaysideMeshes.FLOOR + 0.006, YELLOW.lightened(0.12)
		)
	for band in range(8):
		_geo.flat(Rect2(116.30 + 0.95 * band, 101.18, 0.45, 2.64), 0.012, BaysideMeshes.PAINT)

	for planter: Vector2 in PLAZA_PLANTERS:
		BaysideProps.planter(_geo, BaysideMeshes.point(planter.x, planter.y, BaysideMeshes.FLOOR))
	for start in [154.0, 198.0]:
		for index in range(5):
			_park_cart(
				BaysideMeshes.point(start + 0.96 + index * 0.99, 118.72, BaysideMeshes.FLOOR), PI
			)
		BaysideProps.corral(
			_geo, Rect2(start + 0.35, 117.30, 5.80, 1.96), BaysideMeshes.FLOOR, 0.80
		)
	for x in [28, 66, 123, 145, 218]:
		BaysideProps.lamp(_geo, BaysideMeshes.point(x, 116.8, BaysideMeshes.FLOOR), 4.6, x != 218)


func _park_cart(at: Vector3, heading: float) -> void:
	var cart := BaysideShoppingCart.place(_parent, at, heading)
	cart.name = "CorralCart%d" % carts.size()
	carts.append(cart)


func _pavers(area: Rect2) -> void:
	var plane := PlaneMesh.new()
	plane.size = area.size
	var surface := ShaderMaterial.new()
	surface.shader = PAVERS
	plane.material = surface
	var instance := _geo.add_mesh(plane, false)
	var center := area.get_center()
	instance.position = BaysideMeshes.point(center.x, center.y, BaysideMeshes.FLOOR + 0.003)


func _cuts(
	west: float, east: float, openings: Array, half_width: float, center_width := -1.0
) -> Array[Vector2]:
	var left := west
	var spans: Array[Vector2] = []
	var sorted := openings.duplicate()
	sorted.sort()
	for x: float in sorted:
		var half := center_width if x == 120.0 and center_width > 0 else half_width
		spans.append(Vector2(left, x - half))
		left = x + half
	spans.append(Vector2(left, east))
	return spans


func _loading_area() -> void:
	_geo.flat(Rect2(186, 183.52, 18, 0.16), 0.008, YELLOW)
	_geo.flat(Rect2(186, 179.98, 18, 0.14), 0.008, YELLOW)
	for x in [186, 204]:
		_geo.flat(Rect2(x - 0.06, 180, 0.12, 3.5), 0.008, YELLOW)
	for x in [156, 162, 211, 215]:
		_geo.rounded_box(
			BaysideMeshes.point(x, 177.7, 0.47), Vector3(1.15, 0.94, 1.15), Color("#8f6e56")
		)
	BaysideProps.vehicle(
		_geo,
		BaysideMeshes.point(195, 181.75),
		-PI / 2.0,
		BaysideProps.Vehicle.TRUCK,
		BaysideMeshes.BLUE
	)
