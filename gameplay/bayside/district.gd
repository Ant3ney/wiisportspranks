class_name BaysideDistrict
extends RefCounted

const LOT := Color("#a5c779")
const HILLS: Array[Vector4] = [
	Vector4(-100, 1250, 700, 500),
	Vector4(1050, 1250, 550, 500),
	Vector4(1350, 200, 550, 650),
	Vector4(1250, -1150, 600, 550),
	Vector4(350, -1450, 700, 600),
	Vector4(-1150, -1250, 650, 550),
	Vector4(-1350, 150, 600, 700),
	Vector4(-1150, 1200, 600, 550)
]
const PEAKS := [110.0, 140.0, 95.0, 85.0, 105.0, 120.0, 100.0, 130.0]
const ENVELOPE := Rect2(-2880, -2900, 6000, 6000)
const ROAD_GREEN := Color("#95ba6e")
const ROAD_CENTER := Color("#edc955")


class Street:
	var area: Rect2
	var east_west: bool
	var arterial: bool
	var carriageway: Rect2

	func _init(region: Rect2, horizontal: bool, major: bool) -> void:
		area = region
		east_west = horizontal
		arterial = major
		carriageway = inset(5.0 if arterial else 4.5)

	func inset(margin: float) -> Rect2:
		var edge := Vector2(0, margin) if east_west else Vector2(margin, 0)
		return Rect2(area.position + edge, area.size - 2.0 * edge)


var _geo: BaysideMeshes
var _ground: BaysideGround
var _streets: Array[Street] = []


func build(parent: Node3D, ground: BaysideGround) -> void:
	_geo = BaysideMeshes.new(parent)
	_ground = ground
	_register_streets()
	_develop_neighborhood()
	_develop_mid_distance()
	_render_streets()
	_terrain()
	_geo.finish()


func _register_streets() -> void:
	for y in [-24.0, 200.0]:
		_street(Rect2(-456, y, 1152, 24), true, true)
	for x in [-24.0, 240.0]:
		_street(Rect2(x, -476, 24, 1152), false, true)
	for y in [-128.0, 296.0]:
		_street(Rect2(-180, y, 600, 16), true, false)
	for y in [-476.0, 224.0]:
		_street(Rect2(112, y, 16, 452), false, false)
	for x in [-456.0, 240.0]:
		var from: float = x if x < 0.0 else 264.0
		var to := -24.0 if x < 0.0 else 696.0
		_street(BaysideMeshes.bounds(from, to, 92, 108), true, false)
	for x in [-108.0, 332.0]:
		_street(Rect2(x, 0, 16, 200), false, false)
	for y in [-500.0, 676.0]:
		_street(Rect2(-480, y, 1200, 24), true, true)
	for x in [-480.0, 696.0]:
		_street(Rect2(x, -476, 24, 1152), false, true)


func _street(area: Rect2, east_west: bool, arterial: bool) -> void:
	_streets.append(Street.new(area, east_west, arterial))


func _render_streets() -> void:
	for street in _streets:
		_ground.cover(street.area, BaysideMeshes.CONCRETE)
	for street in _streets:
		_ground.cover(street.inset(3.0 if street.arterial else 2.0), ROAD_GREEN)
	for street in _streets:
		_ground.cover(street.carriageway, BaysideMeshes.ROAD)

	for street in _streets:
		_link_end(street, true)
		_link_end(street, false)
		_mark_street(street)

	for apron in [
		Rect2(116, -5, 8, 5), Rect2(-5, 8, 5, 8), Rect2(240, 8, 5, 8), Rect2(227, 200, 8, 5)
	]:
		_ground.cover(apron, BaysideMeshes.ROAD)
	for x in [-12, 252]:
		for y in [-12, 212]:
			_intersection(x, y)


func _link_end(street: Street, start: bool) -> void:
	# Continue the travel lanes to the intersecting carriageway across its verge and sidewalk.
	var point := street.carriageway.get_center()
	if street.east_west:
		point.x = street.area.position.x if start else street.area.end.x
	else:
		point.y = street.area.position.y if start else street.area.end.y
	var sign := 1.0 if start else -1.0
	var toward := Vector2(sign, 0) if street.east_west else Vector2(0, sign)
	for cross in _streets:
		if cross.east_west == street.east_west:
			continue
		if not cross.area.grow(0.05).has_point(point - toward * 0.10):
			continue
		var width := street.carriageway.size.y if street.east_west else street.carriageway.size.x
		var margin := 5.0 if cross.arterial else 4.5
		var extension := point - toward * margin
		var long_edge := (
			minf(point.x, extension.x) if street.east_west else minf(point.y, extension.y)
		)
		var region := (
			Rect2(long_edge, point.y - width * 0.5, margin, width)
			if street.east_west
			else Rect2(point.x - width * 0.5, long_edge, width, margin)
		)
		_ground.cover(region, BaysideMeshes.ROAD)
		return


func _mark_street(street: Street) -> void:
	var transverse := street.area.get_center().y if street.east_west else street.area.get_center().x
	var begin := street.area.position.x if street.east_west else street.area.position.y
	var end := street.area.end.x if street.east_west else street.area.end.y
	for index in range(floori((end - begin - 10.0) / 11.0)):
		var along := begin + 5.0 + index * 11.0
		var middle := Vector2(along, transverse) if street.east_west else Vector2(transverse, along)
		if _at_intersection(middle, street):
			continue
		var dash := Vector2(1.75, 0) if street.east_west else Vector2(0, 1.75)
		_geo.stripe(middle - dash, middle + dash, 0.12, 0.008, ROAD_CENTER)
		if street.arterial:
			for lateral in [-3.50, 3.50]:
				var lane := Vector2(0, lateral) if street.east_west else Vector2(lateral, 0)
				_geo.stripe(middle + lane - dash, middle + lane + dash, 0.10, 0.008)


func _at_intersection(at: Vector2, street: Street) -> bool:
	for cross in _streets:
		if cross.east_west != street.east_west and cross.area.grow(5.0).has_point(at):
			return true
	return false


func _intersection(x: float, y: float) -> void:
	var steel := Color("#698193")
	for side in [-1.0, 1.0]:
		for i in range(11):
			var offset := -6.48 + i * 1.26
			_geo.flat(
				Rect2(x + offset, y + side * 8.5 - 0.72, 0.46, 1.44), 0.011, BaysideMeshes.PAINT
			)
			_geo.flat(
				Rect2(x + side * 8.5 - 0.72, y + offset, 1.44, 0.46), 0.011, BaysideMeshes.PAINT
			)
		var at := Vector2(x + side * 9.03, y + side * 8.65)
		_geo.tube(
			BaysideMeshes.point(at.x, at.y), BaysideMeshes.point(at.x, at.y, 4.71), 0.145, steel
		)
		_geo.tube(
			BaysideMeshes.point(at.x, at.y, 4.64),
			BaysideMeshes.point(at.x - side * 2.75, at.y, 4.64),
			0.12,
			steel
		)
		_geo.rounded_box(
			BaysideMeshes.point(at.x - side * 2.52, at.y, 4.28),
			Vector3(0.32, 0.78, 0.29),
			Color("#344658")
		)
		_geo.ball(
			BaysideMeshes.point(at.x - side * 2.52, at.y - side * 0.156, 4.05),
			Vector3(0.17, 0.17, 0.09),
			Color("#68ed8a")
		)


func _develop_neighborhood() -> void:
	var frontage := [Vector2(-180, -24), Vector2(0, 112), Vector2(128, 240), Vector2(264, 420)]
	for xs in frontage:
		_develop(BaysideMeshes.bounds(xs.x, xs.y, 224, 296), xs.x == 128.0, true)
		if xs.x == -180:
			_park(BaysideMeshes.bounds(-180, -24, 312, 400))
		else:
			_develop(BaysideMeshes.bounds(xs.x, xs.y, 312, 400), false, true)
		_develop(BaysideMeshes.bounds(xs.x, xs.y, -112, -24), true, true)
		_develop(BaysideMeshes.bounds(xs.x, xs.y, -200, -128), false, true)

	for ys in [Vector2(0, 92), Vector2(108, 200)]:
		for xs in [Vector2(-180, -108), Vector2(-92, -24), Vector2(264, 332), Vector2(348, 420)]:
			_develop(BaysideMeshes.bounds(xs.x, xs.y, ys.x, ys.y), xs.y == -24.0, false)


func _develop_mid_distance() -> void:
	var north_south_x := [
		Vector2(-456, -180),
		Vector2(-180, -24),
		Vector2(0, 112),
		Vector2(128, 240),
		Vector2(264, 420),
		Vector2(420, 696)
	]
	var side_y := [Vector2(0, 92), Vector2(108, 200)]
	for x in north_south_x:
		_mid_block(BaysideMeshes.bounds(x.x, x.y, -476, -200), true)
		_mid_block(BaysideMeshes.bounds(x.x, x.y, 400, 676), true)
	for y in side_y:
		_mid_block(BaysideMeshes.bounds(-456, -180, y.x, y.y), false)
		_mid_block(BaysideMeshes.bounds(420, 696, y.x, y.y), false)


func _mid_block(area: Rect2, east_west: bool) -> void:
	if east_west:
		var street := Rect2(area.position.x, area.position.y + 120, area.size.x, 16)
		_street(street, true, false)
		_develop(Rect2(area.position, Vector2(area.size.x, 120)), false, true, false)
		_develop(
			Rect2(street.position + Vector2(0, 16), Vector2(area.size.x, area.size.y - 136)),
			false,
			true,
			false
		)
	else:
		var street := Rect2(area.position.x + 120, area.position.y, 16, area.size.y)
		_street(street, false, false)
		_develop(Rect2(area.position, Vector2(120, area.size.y)), false, false, false)
		_develop(
			Rect2(street.position + Vector2(16, 0), Vector2(area.size.x - 136, area.size.y)),
			false,
			false,
			false
		)


func _develop(area: Rect2, commercial: bool, east_west: bool, detailed := true) -> void:
	var frontage := area.size.x if east_west else area.size.y
	var depth := area.size.y if east_west else area.size.x
	var lot_width := 20.0 if commercial else 14.0
	var lot_depth := 35.0 if commercial else 28.0
	var count := floori((frontage - 8.0) / lot_width)
	var row_count := 2 if depth >= 8.0 + lot_depth * 2.0 else 1
	var facing := 0.0 if east_west else -PI * 0.5
	var id := &"NeighborhoodShop" if commercial else &"House"
	if commercial and area.position.y == 224.0:
		id = &"Apartment"
	var house_depth := 18.0 if commercial else 12.0
	_ground.cover(area, LOT if commercial else BaysideMeshes.GRASS)
	for i in range(count):
		for row in range(row_count):
			var front := 4.0 + 5.0
			var d := front + house_depth * 0.5
			var along := (frontage - count * lot_width) * 0.5 + (i + 0.5) * lot_width
			var local := Vector2(along, d if row == 0 else depth - d)
			var center := area.position + (local if east_west else Vector2(local.y, local.x))
			var heading := facing + PI * row
			var model := BaysideProps.mesh(id)
			if detailed:
				_geo.model(
					model, BaysideMeshes.point(center.x, center.y), heading, Vector3.ONE, false
				)
				var drive_local := local
				drive_local.y = front * 0.5 if row == 0 else depth - front * 0.5
				var drive_center := (
					area.position
					+ (drive_local if east_west else Vector2(drive_local.y, drive_local.x))
				)
				var size := Vector2(3.40, front) if east_west else Vector2(front, 3.40)
				_geo.flat(Rect2(drive_center - size * 0.5, size), 0.004, BaysideMeshes.CONCRETE)
			else:
				_simple_house(center, heading, i + row)
			var lawn := (
				center
				+ (
					Vector2(-lot_width * 0.43, 8.0)
					if east_west
					else Vector2(8.0, -lot_width * 0.43)
				)
			)
			BaysideProps.tree(
				_geo, BaysideMeshes.point(lawn.x, lawn.y), 6.5 + i % 3 * 0.72, 4.8, i + row, false
			)


func _simple_house(center: Vector2, heading: float, variation: int, height := 0.0) -> void:
	var roof: Color = [Color("#6d91ad"), Color("#ce8f78"), Color("#8196a5")][variation % 3]
	_geo.box(
		BaysideMeshes.point(center.x, center.y, height + 1.49),
		Vector3(9, 2.98, 12),
		BaysideMeshes.WHITE,
		heading,
		false
	)
	_geo.box(
		BaysideMeshes.point(center.x, center.y, height + 3.58),
		Vector3(9, 1.2, 12),
		roof,
		heading,
		false
	)


func _park(area: Rect2) -> void:
	var path := Rect2(area.position.x + 3, area.get_center().y - 1.6, area.size.x - 6.0, 3.2)
	_ground.cover(path, BaysideMeshes.CONCRETE)
	for i in range(17):
		for y in [area.position.y + 12.0 + (i % 3) * 4.0, area.end.y - 12.0 - (i % 4) * 3.0]:
			BaysideProps.tree(
				_geo,
				BaysideMeshes.point(area.position.x + 11 + 8.3 * i, y),
				7.5 + (i % 3) * 0.77,
				5.8,
				i,
				i % 2 == 0
			)


static func hillside(x: float, y: float) -> float:
	var height := 0.0
	for index in HILLS.size():
		var hill := HILLS[index]
		var offset := Vector2((x - hill.x) / hill.z, (y - hill.y) / hill.w)
		var falloff := maxf(0, 1.0 - offset.length_squared())
		height = maxf(height, PEAKS[index] * falloff * falloff)
	return height


func _terrain() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const STEP := 30.0
	const CELLS := 200
	for j in range(CELLS + 1):
		for i in range(CELLS + 1):
			var x := ENVELOPE.position.x + STEP * i
			var north := ENVELOPE.position.y + STEP * j
			var elevation := hillside(x, north)
			var dx := (hillside(x + 4, north) - hillside(x - 4, north)) / 8.0
			var dy := (hillside(x, north + 4) - hillside(x, north - 4)) / 8.0
			var tint := Color("#8dbb6c").lerp(Color("#70a956"), elevation / 155.0)
			surface.set_color(tint.srgb_to_linear())
			surface.set_normal(Vector3(-dx, 1, dy).normalized())
			surface.add_vertex(BaysideMeshes.point(x, north, elevation))
	for j in range(CELLS):
		for i in range(CELLS):
			if i >= 80 and i < 120 and j >= 80 and j < 120:
				continue
			var sw := j * (CELLS + 1) + i
			var nw := sw + CELLS + 1
			for index in [sw, nw, nw + 1, sw, nw + 1, sw + 1]:
				surface.add_index(index)
	surface.set_material(BaysideMeshes.material())
	_geo.add_mesh(surface.commit(), false)

	var rng := RandomNumberGenerator.new()
	rng.seed = 10620
	for hill in HILLS:
		for i in range(125):
			var x := hill.x + rng.randf_range(-0.75, 0.75) * hill.z
			var y := hill.y + rng.randf_range(-0.77, 0.77) * hill.w
			var elevation := hillside(x, y)
			if elevation > 15.0:
				BaysideProps.tree(
					_geo,
					BaysideMeshes.point(x, y, elevation),
					rng.randf_range(6.8, 9.5),
					5.60,
					i,
					false
				)
		_hill_homes(hill)
	for center in [Vector2(-100, 1250), Vector2(1050, 1250)]:
		_turbine(BaysideMeshes.point(center.x, center.y, hillside(center.x, center.y)))


func _hill_homes(hill: Vector4) -> void:
	for side in [-1, 1]:
		var north := hill.y + float(side) * hill.w * 0.68
		for i in range(7):
			var x := hill.x + float(i - 3) * 16.0
			var height := hillside(x, north)
			var dx := (hillside(x + 6, north) - hillside(x - 6, north)) / 12.0
			var dy := (hillside(x, north + 6) - hillside(x, north - 6)) / 12.0
			if Vector2(dx, dy).length() <= 0.10 and height > 12.0:
				_geo.model(
					BaysideProps.mesh(&"House"),
					BaysideMeshes.point(x, north, height - 0.24),
					PI * 0.13,
					Vector3.ONE,
					false
				)


func _turbine(at: Vector3) -> void:
	var hub := at + Vector3.UP * 65.0
	_geo.tube(at, hub, 3.9, BaysideMeshes.WHITE)
	_geo.rounded_box(hub, Vector3(5.4, 4.9, 9.0), BaysideMeshes.WHITE, PI * 0.10, false)
	for i in range(3):
		var angle := TAU / 3.0 * i + 0.38
		var end := hub + Vector3(sin(angle) * 28.0, cos(angle) * 28.0, 4.50)
		_geo.tube(hub + Vector3.BACK * 4.50, end, 1.76, BaysideMeshes.WHITE, false)
