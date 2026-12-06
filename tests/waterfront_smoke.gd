extends Node3D

const PLAN := "res://source_assets/waterfront/plan_geometry.json"
const DECK := 2.55
const GRADE := 2.40
const MARGIN := 0.06

var _errors: Array[String] = []
@onready var _district: Node3D = $BaysideWaterfront/WaterfrontGeometry


func _ready() -> void:
	await get_tree().physics_frame
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PLAN))
	_measure_structures(plan)
	_measure_parking()
	_measure_sport()
	_measure_harbor()
	if DisplayServer.get_name() != "headless":
		_check_instances()
	await _walk_routes()
	for message in _errors:
		push_error(message)
	if _errors.is_empty():
		print(
			"PASS waterfront. 16 blocks, 76 features, 352 houses, 80 shops, 1,356 stalls, 252 berths."
		)
		print(
			"PASS measured sports facilities and walkable landmark entrances, pier and ferry bridge."
		)
	get_tree().quit(0 if _errors.is_empty() else 1)


func _measure_structures(plan: Dictionary) -> void:
	_check(plan.blocks.size() == 16, "District has sixteen surveyed blocks")
	_check(plan.features.size() == 76, "District has all fixed named features")
	for id: String in plan.features:
		var entry: Dictionary = plan.features[id]
		var expected := _rect(entry.bounds)
		var node := _district.get_node_or_null("%s/%s" % [entry.block, id])
		if node == null:
			_check(false, "Missing fixed feature %s" % id)
			continue
		_check(node.get_meta("plan_bounds") == expected, "%s plan bounds" % id)
		if int(entry.height) > 0:
			_check_asset(node, expected, float(entry.height))
	var home_count := 0
	for id in ["M1", "M2", "N1", "N2"]:
		var area := _district.get_node(id)
		var lots: Array = area.get_meta("lots")
		var homes: Array = area.get_meta("homes")
		for i in lots.size():
			_check(lots[i].size == Vector2(20, 40), "20 × 40 m %s residential lot" % id)
			_check(
				homes[i].size == Vector2(14, 16) and lots[i].encloses(homes[i]),
				"14 × 16 m %s house fits its lot" % id
			)
		home_count += homes.size()
	_check(home_count == 352, "352 full-size house footprints")
	for id in ["D1", "D3"]:
		var count := 0
		for node in _district.get_node(id).get_children():
			if not node.name.begins_with(id + "_Shops_"):
				continue
			_check_asset(node, node.get_meta("plan_bounds"), 0.0)
			count += 1
		_check(count == 40, "%s has forty 26 × 36 m buildings" % id)


func _check_asset(node: Node, expected: Rect2, height: float) -> void:
	var model := node.get_child(0) as MeshInstance3D
	if model == null:
		_check(false, "%s has a measured Blender model" % node.name)
		return
	var box := model.global_transform * model.mesh.get_aabb()
	var footprint := Rect2(box.position.x, -box.end.z, box.size.x, box.size.z)
	_check(
		(
			footprint.position.distance_to(expected.position) < MARGIN
			and footprint.size.distance_to(expected.size) < MARGIN
		),
		"%s model footprint %s matched %s" % [node.name, footprint, expected]
	)
	if height > 0.0:
		_check(
			absf(box.end.y - DECK - height) < MARGIN,
			"%s model top %s matched %s" % [node.name, box.end.y, DECK + height]
		)


func _measure_parking() -> void:
	var total := 0
	for path in ["F1/B11", "F4/T03", "D2/C05", "M3/R03", "M4/E03"]:
		var lot := _district.get_node(path)
		var area: Rect2 = lot.get_meta("plan_bounds")
		var regular: Array = lot.get_meta("ordinary_stalls")
		var wide: Array = lot.get_meta("accessible_stalls")
		var combined := regular + wide
		for i in combined.size():
			var width := 3.0 if i < regular.size() else 3.5
			_check(
				combined[i].size == Vector2(width, 5.5) and area.encloses(combined[i]),
				"%s managed stall at %s" % [path, combined[i]]
			)
			for j in range(i + 1, combined.size()):
				if combined[i].intersects(combined[j]):
					_check(false, "%s parking spaces overlap" % path)
					break
		_check(
			int(lot.get_meta("parked_count")) == floori(0.65 * combined.size()),
			"%s daytime parking occupancy" % path
		)
		total += combined.size()
	_check(total == 1356, "1,356 marked parking spaces")


func _measure_sport() -> void:
	for path in ["N3/A01", "N4/S01"]:
		var track := _district.get_node(path)
		var area: Rect2 = track.get_meta("track_bounds")
		_check(is_equal_approx(float(track.get_meta("measured_lap")), 400.0), "400 m athletics lap")
		_check(
			absf(area.size.x - 176.90939) < 0.003 and is_equal_approx(area.size.y, 92.52),
			"Eight-lane athletics oval is measured in meters"
		)
		_check(_field_size(track) == Vector2(105, 68), "Track infield regulation pitch")
	for path in ["M4/E01", "M4/E02", "N3/A02", "N3/A03"]:
		_check(
			_field_size(_district.get_node(path)) == Vector2(105, 68), "105 × 68 m training pitch"
		)
	var tennis: Array = _district.get_node("M3/R05").get_meta("doubles_rects")
	_check(tennis.size() == 8, "Eight tennis courts")
	for court in tennis:
		_check(court.size.is_equal_approx(Vector2(10.97, 23.77)), "Measured doubles lines")
	for path in ["M3/R01", "M3/R06"]:
		var courts: Array = _district.get_node(path).get_meta("playing_rects")
		_check(courts.size() == (2 if path.ends_with("R01") else 4), "%s basketball count" % path)
		for court in courts:
			_check(court.size == Vector2(28, 15), "28 × 15 m basketball playing surface")
	var pools := _district.get_node("M3/R02")
	_check((pools.get_meta("pool_bounds") as Rect2).size == Vector2(50, 25), "50 m main pool")
	_check(int(pools.get_meta("main_pool_lanes")) == 10, "Ten pool lanes")
	_check(absf(_floor_at(988, 570) - 0.40) < MARGIN, "Main pool bottom at elevation 0.40 m")


func _measure_harbor() -> void:
	var harbor := _district.get_node("Harbor")
	var deck: Rect2 = harbor.get_node("Promenade").get_meta("plan_bounds")
	_check(deck == Rect2(0, 0, 1600, 24), "Waterfront promenade has its full 24 m width")
	var berths: Array = harbor.get_node("Marina").get_meta("slip_centers")
	_check(
		berths.size() == 252 and int(_district.get_meta("occupied_slips")) == 163,
		"252 marina berths and 163 boats"
	)
	for x in [100, 200, 300, 400, 500, 600]:
		_check(absf(_floor_at(x, -10) - 1.60) < MARGIN, "Marina gangway half-height")
		_check(absf(_floor_at(x, -100) - 0.65) < MARGIN, "Floating dock height")
	_check(absf(_floor_at(1397, -90) - DECK) < MARGIN, "Ferry bridge deck height")
	var ferried: Node3D = harbor.get_node("FerryLanding/FV")
	var ferry := ferried.get_child(0) as MeshInstance3D
	var ferry_box := ferry.global_transform * ferry.mesh.get_aabb()
	_check(
		Vector2(ferry_box.size.x, ferry_box.size.z).is_equal_approx(Vector2(18, 90)),
		"90 × 18 m ferry hull"
	)
	_check($BaysideWaterfront/Ocean.position.y == 0.0, "Mean sea level")


func _check_instances() -> void:
	var with_transforms := 0
	var origin_only := 0
	for batch: MultiMeshInstance3D in _district.find_children(
		"*", "MultiMeshInstance3D", true, false
	):
		if batch.multimesh.get_instance_transform(0).origin.length_squared() > 1.0:
			with_transforms += 1
		else:
			origin_only += 1
	_check(
		with_transforms > 500 and origin_only < 10, "Baked project retained the visible instances"
	)


func _walk_routes() -> void:
	var home: Rect2 = _district.get_node("M1/HouseInterior").get_meta("plan_bounds")
	var routes := [
		["Bev's café", [Vector2(58, 38), Vector2(58, 51)]],
		["Town hall chamber", [Vector2(495, 379), Vector2(495, 421)]],
		["Indoor recreation center", [Vector2(878, 540), Vector2(878, 568)]],
		["Full-size house", [home.position + Vector2(3.17, -1), home.position + Vector2(3.17, 9)]],
		[
			"Ferry from landside",
			[Vector2(1386, 108), Vector2(1386, 45), Vector2(1386, -90), Vector2(1404, -90)]
		],
		["Ferry boarding gangway", [Vector2(100, 4), Vector2(100, -31)]],
		["Friendship Cup concourse", [Vector2(1394, 880), Vector2(1394, 898)]],
	]
	for route in routes:
		await _walk(route[0], route[1])


func _walk(label: String, points: Array) -> void:
	var actor := CharacterBody3D.new()
	actor.floor_snap_length = .26
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = .28
	capsule.height = 1.65
	collider.position.y = .825
	collider.shape = capsule
	actor.add_child(collider)
	var start: Vector2 = points[0]
	var floor := _floor_at(start.x, start.y)
	actor.position = BaysideMeshes.point(start.x, start.y, floor + .022)
	add_child(actor)
	await get_tree().physics_frame
	for next: Vector2 in points.slice(1):
		var goal := BaysideMeshes.point(next.x, next.y)
		var reached := false
		var steps := (
			ceili(Vector2(goal.x - actor.position.x, goal.z - actor.position.z).length() * 15) + 180
		)
		for _i in steps:
			var offset := goal - actor.position
			offset.y = 0.0
			if offset.length_squared() < .08:
				reached = true
				break
			actor.velocity = offset.normalized() * 4.0 - Vector3.UP * .70
			actor.move_and_slide()
			await get_tree().physics_frame
		_check(reached, "%s route reached %s, stopped at %s" % [label, next, actor.position])
		if not reached:
			break
	actor.queue_free()
	await get_tree().physics_frame


func _floor_at(x: float, y: float) -> float:
	var from := BaysideMeshes.point(x, y, DECK + .24)
	var to := from - Vector3.UP * 5.0
	var hit := get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(from, to)
	)
	if hit.is_empty():
		_check(false, "Floor underneath (%s, %s)" % [x, y])
		return DECK
	return hit.position.y


func _field_size(node: Node) -> Vector2:
	return (node.get_meta("playing_bounds") as Rect2).size


func _check(result: bool, failure: String) -> void:
	if not result and failure not in _errors:
		_errors.append(failure)


static func _rect(v: Array) -> Rect2:
	return Rect2(float(v[0]), float(v[1]), float(v[2]), float(v[3]))
