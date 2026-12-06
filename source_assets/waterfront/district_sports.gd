extends RefCounted

const DECK := 2.55
const GRADE := 2.40
const WHITE := Color("#fff8e9")
const NAVY := Color("#305675")
const TRACK := Color("#c6634e")
const TURF := Color("#659d52")
const BLUE := Color("#3e8ca5")
const GREEN := Color("#438c79")
const BASKET := Color("#eb9556")
const STRAIGHT := (400.0 - TAU * 36.8) / 2.0

var bake: SceneTree


func _init(builder: SceneTree) -> void:
	bake = builder


func build() -> void:
	for id in ["E01", "E02", "A02", "A03"]:
		var area: Rect2 = bake.bounds(id)
		var node: Node3D = bake.found(id)
		var geo := BaysideMeshes.new(node)
		bake.slab(geo, area, GRADE, DECK, TURF, true)
		var playing := Rect2(area.get_center() - Vector2(52.5, 34.0), Vector2(105, 68))
		node.set_meta("playing_bounds", playing)
		_pitch(geo, playing, DECK)
		_pitch_lights(geo, area)
		geo.finish()
	_tracks()
	_tennis_complex()
	_basketball_courts()
	_aquatics()
	_skate_park()


func _pitch(geo: BaysideMeshes, field: Rect2, base: float) -> void:
	var center := field.get_center()
	for i in range(10):
		geo.flat(
			Rect2(field.position.x + 10.5 * i, field.position.y, 10.5, field.size.y),
			base + .013,
			TURF.lightened(.10 if i % 2 else .034)
		)
	_outline(geo, field, .118, base + .020)
	geo.stripe(
		Vector2(center.x, field.position.y), Vector2(center.x, field.end.y), .12, base + .020, WHITE
	)
	_arc(geo, center, 9.15, 0, TAU, .11, base + .021)
	for sign in [-1.0, 1.0]:
		var x: float = center.x + sign * 52.5
		var box_x := x if sign < 0 else x - 16.5
		var goalkeeper_x := x if sign < 0 else x - 5.5
		_outline(geo, Rect2(box_x, center.y - 20.16, 16.5, 40.32), .12, base + .021)
		_outline(geo, Rect2(goalkeeper_x, center.y - 9.16, 5.5, 18.32), .12, base + .023)
		geo.flat(Rect2(x - sign * 11 - .095, center.y - .095, .19, .19), base + .024, WHITE)
		_goal(geo, x, center.y, base, sign)


func _goal(geo: BaysideMeshes, x: float, y: float, height: float, side: float) -> void:
	var post_depth := x + side * .09
	for post in [y - 3.66, y + 3.66]:
		geo.tube(
			BaysideMeshes.point(post_depth, post, height),
			BaysideMeshes.point(post_depth, post, height + 2.44),
			.12,
			WHITE
		)
		geo.tube(
			BaysideMeshes.point(post_depth, post, height + 2.44),
			BaysideMeshes.point(post_depth + 1.50 * side, post, height + .12),
			.042,
			WHITE
		)
	geo.tube(
		BaysideMeshes.point(post_depth, y - 3.66, height + 2.44),
		BaysideMeshes.point(post_depth, y + 3.66, height + 2.44),
		.12,
		WHITE
	)


func _pitch_lights(geo: BaysideMeshes, area: Rect2) -> void:
	for x: float in [area.position.x + 3.30, area.end.x - 3.30]:
		for y: float in [area.position.y + 3.35, area.end.y - 3.35]:
			var base := BaysideMeshes.point(x, y, DECK)
			geo.tube(base, base + Vector3.UP * 11.90, .37, Color("#738689"))
			geo.rounded_box(base + Vector3.UP * 11.82, Vector3(1.65, .37, .58), NAVY)
			geo.rounded_box(base + Vector3.UP * 11.61, Vector3(1.42, .14, .41), WHITE)


func _tracks() -> void:
	for id in ["A01", "S01"]:
		var parent: Node3D = bake.found(id)
		var c := Vector2(999, 959) if id == "A01" else Vector2(1394, 990)
		var geo := BaysideMeshes.new(parent)
		if id == "A01":
			bake.slab(geo, bake.bounds(id), GRADE, DECK, TURF, true)
			_bleacher(geo)
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for lane in range(8):
			var r0 := 36.5 + lane * 1.22
			_ring(
				surface,
				_capsule(c, r0),
				_capsule(c, r0 + 1.22),
				DECK + .011,
				TRACK.lightened(.028 if lane % 2 == 0 else 0.0)
			)
		for lane in range(9):
			var radius := 36.5 + lane * 1.22
			_ring(
				surface, _capsule(c, radius - .025), _capsule(c, radius + .025), DECK + .018, WHITE
			)
		surface.set_material(BaysideMeshes.material())
		geo.add_mesh(surface.commit(), false)
		var field := Rect2(c - Vector2(52.5, 34), Vector2(105, 68))
		geo.flat(Rect2(c - Vector2(90, 49), Vector2(180, 98)), DECK + .003, TURF)
		_pitch(geo, field, DECK + .008)
		var bounds := Vector2(STRAIGHT + 92.52, 92.52)
		parent.set_meta("track_bounds", Rect2(c - bounds * .5, bounds))
		parent.set_meta("measured_lap", 2.0 * STRAIGHT + TAU * 36.8)
		parent.set_meta("playing_bounds", field)
		geo.finish()


func _ring(
	surface: SurfaceTool,
	inner: PackedVector2Array,
	outer: PackedVector2Array,
	height: float,
	tint: Color
) -> void:
	for i in inner.size():
		var j := (i + 1) % inner.size()
		var a := BaysideMeshes.point(inner[i].x, inner[i].y, height)
		var b := BaysideMeshes.point(outer[i].x, outer[i].y, height)
		var c := BaysideMeshes.point(outer[j].x, outer[j].y, height)
		var d := BaysideMeshes.point(inner[j].x, inner[j].y, height)
		BaysideMeshes.triangle(surface, a, c, b, tint, Vector3.UP)
		BaysideMeshes.triangle(surface, a, d, c, tint, Vector3.UP)


func _capsule(center: Vector2, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for side in [1.0, -1.0]:
		var pivot := center + Vector2(side * STRAIGHT * .5, 0)
		var start := -PI * .5 if side > 0 else PI * .5
		for i in range(65):
			points.append(pivot + Vector2.from_angle(start + PI * i / 64.0) * radius)
	return points


func _bleacher(geo: BaysideMeshes) -> void:
	for tier in range(16):
		var y := 1020.0 + 1.18 * tier
		var height := DECK + .48 + .44 * tier
		for unit in range(6):
			var start := 900.0 + unit * 33.0
			var w := 29.8
			bake.slab(
				geo,
				Rect2(start, y, w, 1.18),
				height - .37,
				height,
				NAVY.lightened(.075 if unit % 2 == 0 else 0),
				true
			)
	for offset in [16.0, 80.0, 144.0, 185.0]:
		var at := BaysideMeshes.point(900 + offset, 1039.7, DECK)
		geo.tube(at, at + Vector3.UP * 8.0, .28, NAVY)
	geo.box(BaysideMeshes.point(999, 1038.5, DECK + 7.89), Vector3(198, .22, 2.9), WHITE)


func _tennis_complex() -> void:
	var node: Node3D = bake.found("R05")
	var area: Rect2 = bake.bounds("R05")
	var geo := BaysideMeshes.new(node)
	bake.slab(geo, area, GRADE, DECK, Color("#317f78"), true)
	var court_bounds: Array[Rect2] = []
	for x in range(4):
		for y in range(2):
			var center := area.position + Vector2(10 + 20 * x, 19 + 38 * y)
			var doubles := Rect2(center - Vector2(10.97, 23.77) * .5, Vector2(10.97, 23.77))
			court_bounds.append(doubles)
			geo.flat(doubles, DECK + .009, Color("#408cb0"))
			_outline(geo, doubles, .05, DECK + .015)
			for edge in [center.x - 4.115, center.x + 4.115]:
				geo.stripe(
					Vector2(edge, doubles.position.y),
					Vector2(edge, doubles.end.y),
					.05,
					DECK + .016,
					WHITE
				)
			for north in [center.y - 6.40, center.y + 6.40]:
				geo.stripe(
					Vector2(center.x - 4.115, north),
					Vector2(center.x + 4.115, north),
					.05,
					DECK + .016,
					WHITE
				)
			geo.stripe(
				Vector2(center.x, center.y - 6.40),
				Vector2(center.x, center.y + 6.40),
				.05,
				DECK + .016,
				WHITE
			)
			_tennis_net(geo, center)
	_court_fence(geo, area)
	node.set_meta("doubles_rects", court_bounds)
	geo.finish()


func _tennis_net(geo: BaysideMeshes, center: Vector2) -> void:
	for side in [-1.0, 1.0]:
		var x: float = center.x + side * 6.4
		var y := center.y
		geo.tube(
			BaysideMeshes.point(x, y, DECK), BaysideMeshes.point(x, y, DECK + 1.07), .115, NAVY
		)
		geo.tube(
			BaysideMeshes.point(x, y, DECK + 1.07),
			BaysideMeshes.point(center.x, y, DECK + .914),
			.045,
			WHITE
		)
	for row in range(8):
		var h := DECK + .09 + .105 * row
		geo.box(BaysideMeshes.point(center.x, center.y, h), Vector3(12.8, .021, .018), NAVY)
	for i in range(63):
		var x := center.x - 6.38 + i * .205
		geo.box(BaysideMeshes.point(x, center.y, DECK + .455), Vector3(.013, .91, .016), NAVY)
	geo.collider(BaysideMeshes.point(center.x, center.y, DECK + .455), Vector3(12.8, .08, .91))


func _court_fence(geo: BaysideMeshes, area: Rect2) -> void:
	var stops := [area.position.x + 8, area.end.x - 8]
	for x in [area.position.x + .15, area.end.x - .15]:
		for i in range(23):
			var north := area.position.y + .16 + i * (area.size.y - .32) / 22
			geo.tube(
				BaysideMeshes.point(x, north, DECK),
				BaysideMeshes.point(x, north, DECK + 3.23),
				.089,
				WHITE
			)
		for z in [.21, 1.67, 3.22]:
			geo.box(
				BaysideMeshes.point(x, area.get_center().y, DECK + z),
				Vector3(.062, .059, area.size.y - .30),
				WHITE
			)
		geo.collider(
			BaysideMeshes.point(x, area.get_center().y, DECK + 1.60),
			Vector3(.07, 3.2, area.size.y - .3)
		)
	for north in [area.position.y + .15, area.end.y - .15]:
		for span in [
			Vector2(area.position.x + .15, stops[0]),
			Vector2(stops[0] + 2.6, stops[1]),
			Vector2(stops[1] + 2.6, area.end.x - .15)
		]:
			var midpoint: float = (span.x + span.y) * .5
			for z in [0.21, 1.67, 3.22]:
				geo.box(
					BaysideMeshes.point(midpoint, north, DECK + z),
					Vector3(span.y - span.x, .059, .062),
					WHITE
				)
			geo.collider(
				BaysideMeshes.point(midpoint, north, DECK + 1.60),
				Vector3(span.y - span.x, 3.2, .071)
			)


func _basketball_courts() -> void:
	var outdoor: Node3D = bake.found("R06")
	var outer: Rect2 = bake.bounds("R06")
	var geo := BaysideMeshes.new(outdoor)
	bake.slab(geo, outer, GRADE, DECK, BLUE, true)
	var outside: Array[Rect2] = []
	for i in range(2):
		for j in range(2):
			var center := outer.position + Vector2(i * 36 + 18, j * 22 + 11)
			var playing := Rect2(center - Vector2(14, 7.5), Vector2(28, 15))
			outside.append(playing)
			_basketball(geo, playing, DECK)
	outdoor.set_meta("playing_rects", outside)
	geo.finish()

	var indoor: Node3D = bake.found("R01")
	var room: Rect2 = bake.bounds("R01")
	var gym := BaysideMeshes.new(indoor)
	var inside: Array[Rect2] = []
	for north in [29.0, 54.0]:
		var center := room.position + Vector2(20.0, north)
		var court := Rect2(center - Vector2(14, 7.5), Vector2(28, 15))
		inside.append(court)
		_basketball(gym, court, DECK + .018, true)
	indoor.set_meta("playing_rects", inside)
	gym.finish()


func _basketball(geo: BaysideMeshes, court: Rect2, height: float, wood := false) -> void:
	var c := court.get_center()
	geo.flat(court, height + .007, Color("#d9ad7e") if wood else BLUE.darkened(.11))
	_outline(geo, court, .05, height + .013)
	geo.stripe(Vector2(c.x, court.position.y), Vector2(c.x, court.end.y), .05, height + .013, WHITE)
	_arc(geo, c, 1.8, 0, TAU, .05, height + .015)
	for side in [-1.0, 1.0]:
		var base: float = c.x + side * 14.0
		var goal_x: float = base - side * 1.575
		var painted: float = base if side < 0.0 else base - 5.80
		geo.flat(
			Rect2(painted, c.y - 2.45, 5.80, 4.90),
			height + .010,
			Color("#7dac99") if wood else GREEN
		)
		_outline(geo, Rect2(painted, c.y - 2.45, 5.80, 4.90), .05, height + .014)
		var goal := Vector2(goal_x, c.y)
		var start := -PI * .5 if side < 0.0 else PI * .5
		_arc(geo, goal, 6.75, start, start + PI, .05, height + .017)
		var stand_x: float = base + side * 1.72
		geo.tube(
			BaysideMeshes.point(stand_x, c.y, height),
			BaysideMeshes.point(stand_x, c.y, height + 3.64),
			.15,
			NAVY
		)
		geo.tube(
			BaysideMeshes.point(stand_x, c.y, height + 3.49),
			BaysideMeshes.point(goal_x + side * .34, c.y, height + 3.49),
			.12,
			NAVY
		)
		geo.box(
			BaysideMeshes.point(goal_x + side * .37, c.y, height + 3.40),
			Vector3(.09, 1.05, 1.80),
			WHITE
		)
		_arc(geo, goal, .225, 0, TAU, .037, height + 3.05, BASKET)


func _aquatics() -> void:
	var node: Node3D = bake.found("R02")
	var area: Rect2 = bake.bounds("R02")
	var geo := BaysideMeshes.new(node)
	var main := Rect2(area.position + Vector2(12, 16), Vector2(50, 25))
	var teaching := Rect2(area.position + Vector2(75, 16), Vector2(20, 12))
	node.set_meta("pool_bounds", main)
	node.set_meta("teaching_pool_bounds", teaching)
	node.set_meta("main_pool_lanes", 10)
	for pool in [main, teaching]:
		geo.flat(pool, GRADE, Color("#56b8d0"))
		_outline(geo, pool, .18, DECK + .003)
	for i in range(1, 10):
		var y := main.position.y + i * 2.5
		for x in range(25):
			var left := main.position.x + 2.0 * x
			geo.stripe(
				Vector2(left, y),
				Vector2(left + 2.0, y),
				.092,
				GRADE + .012,
				WHITE if x % 2 == 0 else Color("#2992bf")
			)
	geo.finish()


func _skate_park() -> void:
	var node: Node3D = bake.found("R10")
	var area: Rect2 = bake.bounds("R10")
	var geo := BaysideMeshes.new(node)
	for y in [area.position.y + 8, area.position.y + 23, area.position.y + 38]:
		var slab := Rect2(area.position.x + 13, y, 14, 8)
		bake.ramp(node, slab, DECK, DECK + 1.72, Color("#b6c8c4"))
		bake.slab(
			geo, Rect2(slab.position.x, y + 8, 14, 2.6), DECK, DECK + 1.72, Color("#b6c8c4"), true
		)
	for x in [area.position.x + 34, area.position.x + 49]:
		bake.slab(
			geo, Rect2(x, area.position.y + 14, 7.2, 16), DECK, DECK + .31, Color("#8aa1a6"), true
		)
	geo.finish()


func _outline(geo: BaysideMeshes, rect: Rect2, width: float, elevation: float) -> void:
	var a := rect.position
	var c := rect.end
	var b := Vector2(c.x, a.y)
	var d := Vector2(a.x, c.y)
	for span in [[a, b], [b, c], [c, d], [d, a]]:
		geo.stripe(span[0], span[1], width, elevation, WHITE)


func _arc(
	geo: BaysideMeshes,
	at: Vector2,
	radius: float,
	start: float,
	end: float,
	width: float,
	height: float,
	tint := WHITE
) -> void:
	var count := maxi(12, ceili((end - start) * 6.0))
	for step in count:
		var a := at + Vector2.from_angle(lerpf(start, end, float(step) / count)) * radius
		var b := at + Vector2.from_angle(lerpf(start, end, float(step + 1) / count)) * radius
		geo.stripe(a, b, width, height, tint)
