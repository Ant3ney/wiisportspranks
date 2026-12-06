extends RefCounted

const DECK := 2.55
const FLOAT := 0.65
const PAVING := Color("#e0cfad")
const EDGE := Color("#e9dfcc")
const WHITE := Color("#f6f4e7")
const WOOD := Color("#caa277")
const METAL := Color("#597081")
const TEAL := Color("#5d9392")
const TILES := preload("res://gameplay/waterfront/shore_tiles.gdshader")
const PIERS := [100, 200, 300, 400, 500, 600]

var bake: SceneTree


func _init(builder: SceneTree) -> void:
	bake = builder


func build() -> void:
	var harbor: Node3D = bake.group("Harbor")
	_promenade(harbor)
	_marina(harbor)
	_ferry(harbor)
	_offshore(harbor)


func _promenade(harbor: Node3D) -> void:
	var walk: Node3D = bake.group("Promenade", harbor)
	walk.set_meta("plan_bounds", Rect2(0, 0, 1600, 24))
	var geo := BaysideMeshes.new(walk)
	for band in [
		Vector3(0, 2, 0),
		Vector3(2, 8, 1),
		Vector3(8, 12, 2),
		Vector3(12, 18, 3),
		Vector3(18, 24, 1)
	]:
		var area := Rect2(0, band.x, 1600, band.y - band.x)
		var tint: Color = [EDGE, PAVING, TEAL, Color("#a3b777")][int(band.z)]
		bake.slab(geo, area, 0.0, DECK, tint, true)
		if band.z == 1:
			_tiles(walk, area, DECK + .004, 0)
	geo.box(BaysideMeshes.point(800, .18, 1.15), Vector3(1600, 2.30, .34), Color("#b7a78e"))
	geo.box(BaysideMeshes.point(800, .12, 2.46), Vector3(1600, .18, .22), WHITE)
	geo.flat(Rect2(0, 8.04, 1600, .088), DECK + .01, WHITE)
	geo.flat(Rect2(0, 11.87, 1600, .088), DECK + .01, WHITE)
	for x in range(2, 1597, 7):
		geo.flat(Rect2(x, 9.95, 2.8, .10), DECK + .011, WHITE)
	var last := 0.20
	var access: Array[Vector2] = []
	for x: int in PIERS:
		access.append(Vector2(x - 2.05, x + 2.05))
	access.append(Vector2(1379.95, 1392.05))
	for gate in access:
		_railing_run(geo, last, gate.x, .58, DECK)
		last = gate.y
		for i in range(6):
			geo.flat(
				Rect2(gate.x + .12, 8.12 + i * .62, gate.y - gate.x - .24, .28), DECK + .014, WHITE
			)
		geo.flat(Rect2(gate.x, 12.0, gate.y - gate.x, 6), DECK + .007, PAVING)
	_railing_run(geo, last, 1599.80, .58, DECK)
	for i in range(67):
		var x := 9.0 + i * 24.0
		if x > 1370 and x < 1401:
			continue
		var near_gate := false
		for gate in access:
			if x >= gate.x - 2 and x <= gate.y + 2:
				near_gate = true
				break
		if near_gate:
			continue
		var at := BaysideMeshes.point(x, 14.75, DECK)
		geo.model(
			bake.assets["CoastalPalm"], at, i * .82, Vector3(1.0, .91 + 0.16 * (i % 3), 1.0), true
		)
		geo.model(bake.assets["HarborBench"], at + Vector3(4.2, 0, 0), PI)
		if i % 2 == 0:
			geo.model(bake.assets["ShoreLamp"], at + Vector3(-3.6, 0, -0.75))
		geo.collider(at + Vector3.UP * 1.05, Vector3(.44, 2.10, .44))
	for x in [27, 396, 800, 1185, 1425]:
		geo.rounded_box(
			BaysideMeshes.point(x, 15.9, DECK + .59), Vector3(2.6, 1.18, .27), Color("#336e8f")
		)
		var label := "BAYSIDE  BOARDWALK" if x < 1000 else "FERRY  TERMINAL"
		geo.label(label, BaysideMeshes.point(x, 15.745, DECK + .61), .24)
	geo.finish()


func _railing_run(geo: BaysideMeshes, begin: float, end: float, y: float, height: float) -> void:
	var length := end - begin
	if length < 0.1:
		return
	for elevation in [.34, .71, 1.065]:
		geo.box(
			BaysideMeshes.point((begin + end) * .5, y, height + elevation),
			Vector3(length, .070, .071),
			WHITE
		)
	geo.collider(
		BaysideMeshes.point((begin + end) * .5, y, height + .55), Vector3(length, 1.1, .078)
	)
	var count := ceili(length / 2.20)
	for i in range(count + 1):
		var x := lerpf(begin, end, float(i) / count)
		geo.box(BaysideMeshes.point(x, y, height + .55), Vector3(.094, 1.10, .094), WHITE)


func _marina(harbor: Node3D) -> void:
	var marina: Node3D = bake.group("Marina", harbor)
	marina.set_meta("plan_bounds", Rect2(40, -350, 730, 350))
	var geo := BaysideMeshes.new(marina)
	var random := RandomNumberGenerator.new()
	random.seed = 778243
	var slips: Array[Vector3] = []
	for index in PIERS.size():
		var x: float = PIERS[index]
		var pier: Node3D = bake.group("Pier_%d" % (index + 1), marina)
		var deck := Rect2(x - 2, -220, 4, 200)
		pier.set_meta("plan_bounds", deck)
		bake.slab(geo, deck, FLOAT - .33, FLOAT, WOOD, true)
		_tiles(marina, deck, FLOAT + .005, 1)
		var slope := Rect2(x - 2, -20, 4, 20)
		bake.ramp(pier, slope, FLOAT, DECK, WOOD)
		for side in [-1.0, 1.0]:
			var edge: float = x + side * 1.93
			var land := BaysideMeshes.point(edge, 0, DECK)
			var water := BaysideMeshes.point(edge, -20, FLOAT)
			for lift in [.35, .74, 1.067]:
				geo.tube(land + Vector3.UP * lift, water + Vector3.UP * lift, .066, WHITE)
			for i in range(9):
				var base := land.lerp(water, i / 8.0)
				geo.tube(base, base + Vector3.UP * 1.1, .092, WHITE)
			for j in range(22):
				var y := -35.0 - 8.0 * j
				var start: float = x - 16.0 if side < 0 else x + 2.0
				var finger := Rect2(start, y - .75, 14, 1.5)
				bake.slab(geo, finger, FLOAT - .30, FLOAT, WOOD, true)
				geo.flat(finger.grow(-.095), FLOAT + .003, Color("#dbbe97"))
				var cleat := BaysideMeshes.point(x + side * 14.5, y, FLOAT + .06)
				geo.rounded_box(cleat, Vector3(.29, .14, .10), METAL)
				if j < 21:
					slips.append(BaysideMeshes.point(x + side * 9.0, -39.0 - 8.0 * j, 0))
		for y in [-28, -71, -114, -157, -199, -217]:
			for side in [-1.0, 1.0]:
				var at := BaysideMeshes.point(x + side * 1.77, y, 0.08)
				geo.tube(at, at + Vector3.UP * 1.94, .37, Color("#856b54"))
				geo.tube(at + Vector3.UP * 1.88, at + Vector3.UP * 2.01, .43, WHITE)
	for last in range(slips.size() - 1, 0, -1):
		var slot := random.randi_range(0, last)
		var at := slips[last]
		slips[last] = slips[slot]
		slips[slot] = at
	var occupied := floori(slips.size() * .65)
	marina.set_meta("slip_centers", slips)
	bake._district.set_meta("occupied_slips", occupied)
	for i in occupied:
		var asset: String = ["DayBoat", "CabinCruiser", "HarborSloop", "CabinCruiser"][i % 4]
		var at := slips[i]
		geo.model(bake.assets[asset], at, PI if i % 2 == 0 else 0, Vector3.ONE, true)
	for part in [["BW1", Rect2(40, -350, 590, 12)], ["BW2", Rect2(758, -350, 12, 240)]]:
		var wall: Node3D = bake.group(part[0], marina)
		var area: Rect2 = part[1]
		wall.set_meta("plan_bounds", area)
		bake.slab(geo, area, -.45, 2.20, Color("#a69c8b"), true)
		geo.flat(area.grow(-1.90), 2.205, Color("#e2d3b5"))
	for at in [Vector2(624, -344), Vector2(764, -344), Vector2(764, -117)]:
		var base := BaysideMeshes.point(at.x, at.y, 2.20)
		geo.tube(base, base + Vector3.UP * 5.3, 1.0, WHITE)
		geo.tube(base + Vector3.UP * 4.9, base + Vector3.UP * 5.45, 1.08, Color("#db6858"))
	geo.finish()


func _ferry(harbor: Node3D) -> void:
	var boarding: Node3D = bake.group("FerryLanding", harbor)
	var geo := BaysideMeshes.new(boarding)
	var pier := Rect2(1380, -160, 12, 160)
	var bridge := Rect2(1392, -92, 9, 4)
	var deck: Node3D = bake.group("FP", boarding)
	deck.set_meta("plan_bounds", pier)
	var gangway: Node3D = bake.group("BoardingBridge", boarding)
	gangway.set_meta("plan_bounds", bridge)
	for area in [pier, bridge]:
		bake.slab(geo, area, DECK - .28, DECK, WOOD, true)
		_tiles(boarding, area, DECK + .004, 1)
	for x in [1380.48, 1391.52]:
		var sides := (
			[Vector2(-159.7, -92.0), Vector2(-88.0, -.28)] if x > 1390 else [Vector2(-159.7, -.28)]
		)
		for span: Vector2 in sides:
			var pivot := (span.x + span.y) * .5
			for altitude in [.44, 1.066]:
				geo.box(
					BaysideMeshes.point(x, pivot, DECK + altitude),
					Vector3(.085, .068, span.y - span.x),
					WHITE
				)
			geo.collider(
				BaysideMeshes.point(x, pivot, DECK + .55), Vector3(.085, 1.10, span.y - span.x)
			)
			for i in range(ceili((span.y - span.x) / 3.0) + 1):
				var y := minf(span.x + i * 3.0, span.y)
				geo.box(BaysideMeshes.point(x, y, DECK + .55), Vector3(.088, 1.10, .088), WHITE)
	for y in [-91.91, -88.09]:
		_railing_run(geo, 1392.02, 1400.98, y, DECK)
	for y in [-155, -135, -115, -95, -75, -55, -35, -15]:
		for x in [1381.28, 1390.72]:
			geo.tube(
				BaysideMeshes.point(x, y, -1.2),
				BaysideMeshes.point(x, y, 2.30),
				.70,
				Color("#8f7761")
			)
	for y in [-12, -45, -72, -110, -143]:
		geo.model(bake.assets["ShoreLamp"], BaysideMeshes.point(1382.0, y, DECK), PI * .5)
	geo.finish()
	var vessel: Node3D = bake.group("FV", boarding)
	vessel.set_meta("plan_bounds", Rect2(1401, -135, 18, 90))
	bake.place(vessel, "BaysideFerry", BaysideMeshes.point(1410, -90))
	var nameplate := BaysideMeshes.new(vessel)
	nameplate.label(
		"BAYSIDE  FERRY", BaysideMeshes.point(1400.97, -78.6, 5.68), .76, WHITE, -PI * .5
	)


func _offshore(harbor: Node3D) -> void:
	var geo := BaysideMeshes.new(harbor)
	geo.flat(Rect2(-5200, -6000, 12000, 6000), -13.0, Color("#b4a886"))
	bake.place(harbor, "PebbleIsland", BaysideMeshes.point(800, -2200), 0, false)
	var far_coast := SurfaceTool.new()
	far_coast.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(40):
		var west := -5200.0 + 300.0 * index
		var east := west + 300.0
		var near_w := -4920 + 90 * sin(index * .52)
		var near_e := -4920 + 90 * sin((index + 1) * .52)
		var a := BaysideMeshes.point(west, -6000, 27.0)
		var b := BaysideMeshes.point(west, near_w, 1.20)
		var c := BaysideMeshes.point(east, near_e, 1.20)
		var d := BaysideMeshes.point(east, -6000, 27.0)
		BaysideMeshes.triangle(far_coast, a, b, c, Color("#5f997c"), Vector3.UP)
		BaysideMeshes.triangle(far_coast, a, c, d, Color("#5f997c"), Vector3.UP)
	far_coast.set_material(BaysideMeshes.material())
	geo.add_mesh(far_coast.commit(), false)
	geo.finish()


func _tiles(parent: Node3D, area: Rect2, height: float, type: int) -> void:
	var plane := PlaneMesh.new()
	plane.size = area.size
	var finish := ShaderMaterial.new()
	finish.shader = TILES
	finish.set_shader_parameter(&"wood", type == 1)
	plane.material = finish
	var visual: MeshInstance3D = bake.place_mesh(parent, plane)
	var center := area.get_center()
	visual.position = BaysideMeshes.point(center.x, center.y, height)
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
