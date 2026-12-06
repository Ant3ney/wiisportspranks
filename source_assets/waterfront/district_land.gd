extends RefCounted

const SEA := 0.0
const GRADE := 2.40
const DECK := 2.55
const ROAD := Color("#536779")
const PLAZA := Color("#e4d7be")
const CURB := Color("#d9ddcc")
const GREEN := Color("#78ab5e")
const GRASS := Color("#84b36b")
const TURF := Color("#95be73")
const GOLD := Color("#f1c961")
const BLUE := Color("#498cb5")
const VERTICAL := [
	Vector2(0, 20), Vector2(390, 418), Vector2(790, 818), Vector2(1180, 1208), Vector2(1580, 1600)
]
const HORIZONTAL := [Vector2(210, 238), Vector2(490, 518), Vector2(810, 834), Vector2(1180, 1200)]
const BLOCK_ROWS := [Vector2(24, 210), Vector2(238, 490), Vector2(518, 810), Vector2(834, 1180)]
const PARKING_GROUPS := {"B11": 4, "T03": 4, "C05": 2, "R03": 3, "E03": 6}
const PLAZAS := ["B08", "B13", "P01", "T02", "T07", "C02", "C07", "R08", "R10", "E06", "S02"]
const GREENS := ["P04", "P05", "W01", "C08", "R07"]
const YARDS := ["B10", "W03", "L08", "L09", "L10", "L11", "S03"]
const DRIVES := [
	"B12", "B14", "B15", "W04", "T04", "T06", "C06", "L05", "L06", "L07", "R04", "E04", "E08", "S04"
]
const SHOPS := [
	"Bayside Bakery",
	"Harbor Threads",
	"Salt & Scone",
	"Bluewater Sports",
	"Coast Books",
	"Seabreeze Gifts"
]

var parking_count := 0
var house_count := 0
var shop_count := 0
var bake: SceneTree
var _rng := RandomNumberGenerator.new()


func _init(builder: SceneTree) -> void:
	bake = builder
	_rng.seed = 525181


func build() -> void:
	_grade()
	_street_grid()
	_land_use()
	_landmarks()
	_commercial("D1")
	_commercial("D3")
	for id in ["M1", "M2", "N1", "N2"]:
		_residential(id)
	for id: String in PARKING_GROUPS:
		_parking(id, PARKING_GROUPS[id])
	_public_spaces()
	_entry_connections()
	_bus_terminal()


func _grade() -> void:
	var base: Node3D = bake.group("CoreLand")
	var geo := BaysideMeshes.new(base)
	var pool: Rect2 = bake.bounds("R02")
	for plot in [
		Rect2(0, 0, pool.position.x, 1200),
		Rect2(pool.end.x, 0, 1600 - pool.end.x, 1200),
		Rect2(pool.position.x, 0, pool.size.x, pool.position.y),
		Rect2(pool.position.x, pool.end.y, pool.size.x, 1200 - pool.end.y)
	]:
		bake.slab(geo, plot, 0.0, GRADE, GRASS, true)
	geo.finish()


func _street_grid() -> void:
	var street_grid: Node3D = bake.group("StreetGrid")
	var geo := BaysideMeshes.new(street_grid)
	for band: Vector2 in HORIZONTAL:
		_road(street_grid, geo, Vector2(0, 1600), band, true, VERTICAL)
	for band: Vector2 in VERTICAL:
		for run: Vector2 in BLOCK_ROWS:
			var breaks: Array[Vector2] = []
			for id: String in DRIVES:
				var driveway: Rect2 = bake.bounds(id)
				if driveway.position.y < run.x or driveway.end.y > run.y:
					continue
				if (
					is_equal_approx(driveway.position.x, band.y)
					or is_equal_approx(driveway.end.x, band.x)
				):
					breaks.append(Vector2(driveway.position.y, driveway.end.y))
			_road(street_grid, geo, run, band, false, breaks)
	geo.finish()


func _road(
	parent: Node3D, geo: BaysideMeshes, run: Vector2, row: Vector2, east_west: bool, breaks: Array
) -> void:
	var width := row.y - row.x
	var walk := 4.0 if width == 28 else (3.0 if width == 24 else 2.5)
	var verge := 2.0 if width >= 24 else 1.5
	var road_edge := walk + verge
	var core := Vector2(row.x + road_edge, row.y - road_edge)
	geo.flat(_street_rect(run, core, east_west), GRADE + 0.008, ROAD)
	geo.flat(
		_street_rect(run, Vector2(core.x, core.x + 2.5), east_west),
		GRADE + 0.009,
		ROAD.lightened(0.10)
	)
	geo.flat(
		_street_rect(run, Vector2(core.y - 2.5, core.y), east_west),
		GRADE + 0.009,
		ROAD.lightened(0.10)
	)
	for segment in _clear_segments(run, breaks):
		for band: Vector2 in [Vector2(row.x, row.x + walk), Vector2(row.y - walk, row.y)]:
			_sidewalk(parent, geo, run, segment, band, east_west)
		geo.flat(
			_street_rect(segment, Vector2(row.x + walk, core.x), east_west), GRADE + 0.012, GREEN
		)
		geo.flat(
			_street_rect(segment, Vector2(core.y, row.y - walk), east_west), GRADE + 0.012, GREEN
		)
		var center := (core.x + core.y) * 0.5
		for i in range(floori((segment.y - segment.x - 10.0) / 9.0)):
			var x := segment.x + 5.0 + i * 9.0
			geo.flat(
				_street_rect(Vector2(x, x + 3.2), Vector2(center - .06, center + .06), east_west),
				GRADE + 0.016,
				GOLD
			)
		for lateral: float in [core.x + 2.5, core.y - 2.5]:
			geo.flat(
				_street_rect(segment, Vector2(lateral - .036, lateral + .036), east_west),
				GRADE + 0.014,
				BaysideMeshes.PAINT.darkened(0.18)
			)
		for i in range(floori((segment.y - segment.x - 12.0) / 22.0)):
			var longitudinal := segment.x + 9.0 + i * 22.0
			var transverse := row.x + walk + verge * .5
			var x := longitudinal if east_west else transverse
			var north_pos := transverse if east_west else longitudinal
			_tree(geo, x, north_pos, GRADE, 5.3, i, false)
	for crossing: Vector2 in breaks:
		var width_along := crossing.y - crossing.x
		var narrowed := crossing
		if east_west and width_along >= 20.0:
			var shoulder := 6.0 if width_along >= 28 else 4.0
			narrowed += Vector2(shoulder, -shoulder)
		for edge in [Vector2(row.x, core.x), Vector2(core.y, row.y)]:
			geo.flat(_street_rect(narrowed, edge, east_west), GRADE + 0.009, ROAD)
		if width_along >= 20.0:
			for i in range(floori((narrowed.y - narrowed.x) / 0.94)):
				var stripe := narrowed.x + i * .94 + 0.14
				for edge in [
					Vector2(core.x + .2, core.x + 2.6), Vector2(core.y - 2.6, core.y - .2)
				]:
					geo.flat(
						_street_rect(Vector2(stripe, stripe + .42), edge, east_west),
						GRADE + 0.017,
						BaysideMeshes.PAINT
					)


func _sidewalk(
	parent: Node3D,
	geo: BaysideMeshes,
	run: Vector2,
	segment: Vector2,
	band: Vector2,
	east_west: bool
) -> void:
	var ramp_run := minf(1.875, (segment.y - segment.x) * .33)
	var begin := segment.x
	var end := segment.y
	if segment.x > run.x:
		begin += ramp_run
		bake.ramp(
			parent,
			_street_rect(Vector2(segment.x, begin), band, east_west),
			GRADE,
			DECK,
			CURB,
			east_west
		)
	if segment.y < run.y:
		end -= ramp_run
		bake.ramp(
			parent,
			_street_rect(Vector2(end, segment.y), band, east_west),
			DECK,
			GRADE,
			CURB,
			east_west
		)
	bake.slab(geo, _street_rect(Vector2(begin, end), band, east_west), GRADE, DECK, CURB, true)


func _clear_segments(run: Vector2, cuts: Array) -> Array[Vector2]:
	var ordered := cuts.duplicate()
	ordered.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var result: Array[Vector2] = []
	var start := run.x
	for passage: Vector2 in ordered:
		if passage.x > start:
			result.append(Vector2(start, passage.x))
		start = maxf(start, passage.y)
	if run.y > start:
		result.append(Vector2(start, run.y))
	return result


func _street_rect(run: Vector2, band: Vector2, horizontal: bool) -> Rect2:
	if horizontal:
		return Rect2(run.x, band.x, run.y - run.x, band.y - band.x)
	return Rect2(band.x, run.x, band.y - band.x, run.y - run.x)


func _land_use() -> void:
	for id: String in PLAZAS + YARDS + DRIVES + GREENS:
		var feature: Node3D = bake.found(id)
		var geo := BaysideMeshes.new(feature)
		var area: Rect2 = bake.bounds(id)
		if id in PLAZAS:
			bake.slab(geo, area, GRADE, DECK, PLAZA, true)
		elif id in GREENS:
			geo.flat(area, GRADE + 0.010, TURF)
		else:
			geo.flat(area, GRADE + 0.011, ROAD.lightened(0.11))
		geo.finish()
	for parcel: Node3D in bake.blocks.values():
		var area: Rect2 = parcel.get_meta("plan_bounds")
		var walk := BaysideMeshes.new(parcel)
		for strip in [
			Rect2(area.position.x, area.position.y, area.size.x, 4),
			Rect2(area.position.x, area.end.y - 4, area.size.x, 4),
			Rect2(area.position.x, area.position.y + 4, 4, area.size.y - 8),
			Rect2(area.end.x - 4, area.position.y + 4, 4, area.size.y - 8)
		]:
			walk.flat(strip, DECK - 0.10, CURB)
		walk.finish()


func _landmarks() -> void:
	bake.structure("B01", "BevsCafe", "BEV'S  CAFE", Vector3(18, 3.62, -.038))
	bake.place(bake.found("B01"), "CafeAwning", BaysideMeshes.point(40, 40, DECK), 0.0, false)
	for index in range(6):
		var id := "B%02d" % (index + 2)
		var model: String = ["BoardwalkMint", "BoardwalkCoral", "BoardwalkLavender"][index % 3]
		bake.structure(id, model, SHOPS[index].to_upper(), Vector3(17, 3.85, -.033))
	bake.structure("B09", "WaterfrontHotel", "BAYSIDE  GRAND", Vector3(55, 4.24, -.042))
	bake.structure("P02", "MarketHall", "HARBOR  MARKET", Vector3(65, 4.98, -.048))
	bake.structure("P03", "VisitorCenter", "VISITOR  CENTER", Vector3(35, 4.25, -.042))
	bake.structure("W02", "BoatService", "BAYSIDE  BOATWORKS", Vector3(51, 8.18, -.05))
	bake.structure("T01", "FerryTerminal", "BAYSIDE  FERRIES", Vector3(126, 5.16, -.036))
	bake.structure("C01", "TownHall", "BAYSIDE  TOWN  HALL", Vector3(40, 11.61, -.044))
	bake.structure("C03", "PublicLibrary", "BAYSIDE  LIBRARY", Vector3(60, 4.33, -.042))
	bake.structure("C04", "PressAnnex", "CIVIC  EVENTS", Vector3(60, 4.25, -.042))
	for id in ["L01", "L02", "L03", "L04"]:
		var asset := "Warehouse130" if bake.bounds(id).size.x == 130 else "Warehouse140"
		bake.structure(id, asset)
	bake.structure("R01", "RecreationCenter", "BAYSIDE  RECREATION", Vector3(48, 4.58, -.035))
	bake.structure("R02", "AquaticsCenter", "AQUATICS", Vector3(55, 4.48, -.037))
	bake.structure("R09", "Clubhouse", "CLUBHOUSE", Vector3(40, 4.28, -.042))
	bake.structure("E05", "FestivalOperations", "FESTIVAL  SERVICES", Vector3(35, 8.21, -.042))
	bake.structure("E07", "MedicalPavilion", "FIRST  AID", Vector3(20, 4.24, -.042))
	bake.structure("A04", "AthleticsSupport", "COMMUNITY  ATHLETICS", Vector3(31, 4.22, -.042))
	bake.structure("S01", "FriendshipStadium", "FRIENDSHIP  CUP", Vector3(130, 21.42, -.04))


func _commercial(id: String) -> void:
	var block: Node3D = bake.blocks[id]
	var area: Rect2 = block.get_meta("plan_bounds")
	var midpoint := area.get_center().x
	var streets := BaysideMeshes.new(block)
	_road(
		block,
		streets,
		Vector2(238, 490),
		Vector2(midpoint - 10, midpoint + 10),
		false,
		[Vector2(355, 375), Vector2(296, 304), Vector2(424, 432)]
	)
	var shell_index := 0
	for side in [Vector2(area.position.x, midpoint - 10), Vector2(midpoint + 10, area.end.x)]:
		_road(block, streets, side, Vector2(355, 375), true, [])
		for y in [296, 424]:
			streets.flat(Rect2(side.x, y, side.y - side.x, 8), GRADE + 0.010, ROAD)
		var start: float = side.x + (side.y - side.x - 146.0) * .5
		for row in range(4):
			var north: float = [252, 313, 381, 440][row]
			var faces_north := row % 2 == 1
			for i in range(5):
				var x := start + 30.0 * i
				var plot := Rect2(x, north, 26.0, 36.0)
				var shell_name: String = ["DowntownIvory", "DowntownMint", "DowntownRose"][
					(i + row + shell_index) % 3
				]
				var shop := bake.group("%s_Shops_%02d" % [id, shell_index + 1], block) as Node3D
				shop.set_meta("plan_bounds", plot)
				var origin := plot.end if faces_north else plot.position
				bake.place(
					shop,
					shell_name,
					BaysideMeshes.point(origin.x, origin.y, DECK),
					PI if faces_north else 0.0
				)
				var apron_north := north + 36 if faces_north else north - 6.0
				bake.slab(streets, Rect2(x, apron_north, 26, 6), GRADE, DECK, PLAZA, true)
				if row in [0, 3] and i in [0, 2, 4]:
					var hue: String = [
						"CAFE", "COAST OUTFITTERS", "BOOKS", "CORNER MARKET", "PHARMACY"
					][i]
					var door_side := north + 36.041 if faces_north else north - 0.041
					streets.label(
						hue,
						BaysideMeshes.point(x + 13, door_side, DECK + 3.82),
						0.67,
						BaysideMeshes.WHITE,
						PI if faces_north else 0.0
					)
				shop_count += 1
				shell_index += 1
	streets.finish()


func _residential(id: String) -> void:
	var block: Node3D = bake.blocks[id]
	var area: Rect2 = block.get_meta("plan_bounds")
	var midpoint := area.get_center().x
	var geo := BaysideMeshes.new(block)
	var roads := [8, 108, 208]
	var rows := [28, 68, 128, 168, 228]
	if area.size.y == 346:
		roads.append(308)
		rows.append(268)
	var side_roads: Array[Vector2] = []
	for offset: int in roads:
		side_roads.append(Vector2(area.position.y + offset, area.position.y + offset + 20.0))
	_road(
		block,
		geo,
		Vector2(area.position.y, area.end.y),
		Vector2(midpoint - 10, midpoint + 10),
		false,
		side_roads
	)
	var house_index := 0
	var lots: Array[Rect2] = []
	var homes: Array[Rect2] = []
	for writing in [Vector2(area.position.x, midpoint - 10), Vector2(midpoint + 10, area.end.x)]:
		var num := floori((writing.y - writing.x - 12.0) / 20.0)
		var start: float = writing.x + (writing.y - writing.x - 20 * num) * 0.5
		var drives: Array[Vector2] = []
		for i in range(num):
			var x := start + 20 * i
			drives.append(Vector2(x + 3, x + 9))
			drives.append(Vector2(x + 11, x + 17))
		for road in side_roads:
			_road(block, geo, writing, road, true, drives)
		for row in rows.size():
			var north: float = area.position.y + rows[row]
			var faces_north := row % 2 == 1
			for i in range(num):
				var x := start + 20 * i
				var lot := Rect2(x, north, 20, 40)
				var house := Rect2(x + 3, north + (17.0 if faces_north else 7.0), 14, 16)
				lots.append(lot)
				homes.append(house)
				var origin := house.end if faces_north else house.position
				var yaw := PI if faces_north else 0.0
				var variant := str((i + row) % 3 + 1)
				var asset := ("HouseTwo" if (i + row + 1) % 5 < 3 else "HouseOne") + variant
				var at := BaysideMeshes.point(origin.x, origin.y, DECK)
				if i == 0 and row == 0 and house_index == 0:
					var sample := bake.group("HouseInterior", block) as Node3D
					sample.set_meta("plan_bounds", house)
					sample.set_meta("lot_bounds", lot)
					bake.place(sample, "HouseInterior", at, yaw)
				else:
					geo.model(bake.assets[asset], at, yaw, Vector3.ONE, false)
					var height := 6.40 if asset.begins_with("HouseTwo") else 3.2
					geo.collider(
						BaysideMeshes.point(
							house.get_center().x, house.get_center().y, DECK + height * .5
						),
						Vector3(14, height, 16)
					)
				var driveway_x := x + 11.0 if faces_north else x + 3.0
				var driveway_y := lot.end.y - 7.0 if faces_north else north
				geo.flat(Rect2(driveway_x, driveway_y, 6, 7), GRADE + .013, CURB)
				geo.flat(
					Rect2(x + .12, north + .12, 19.76, 39.76),
					GRADE + .008,
					TURF.darkened(float(i % 3) * .03)
				)
				var tree_y := north + 4.2 if faces_north else north + 35.2
				_tree(geo, x + 16.5, tree_y, GRADE, 5.6, i + row, false)
				house_count += 1
				house_index += 1
	block.set_meta("lots", lots)
	block.set_meta("homes", homes)
	geo.finish()


func _parking(id: String, groups: int) -> void:
	var parent: Node3D = bake.found(id)
	var area: Rect2 = bake.bounds(id)
	var geo := BaysideMeshes.new(parent)
	var spaces_per_row := floori((area.size.x - 22.0) / 3.0)
	var modules := floori((area.size.y - 13.0) / 22.0)
	var residual := area.size.y - (16 + 19 * modules + 3 * (modules - 1))
	var x_zero := area.position.x + 11.0 + (area.size.x - 22.0 - 3.0 * spaces_per_row) * .5
	var y_zero := area.position.y + 8.0 + residual * .5
	var last_north := y_zero + (modules - 1) * 22.0 + 19.0
	var removed: Dictionary[int,bool] = {}
	var stalls: Array[Rect2] = []
	var accessible: Array[Rect2] = []
	var north_facing: Array[bool] = []
	geo.flat(area, GRADE + 0.013, ROAD)
	bake.slab(geo, Rect2(area.position.x, area.end.y, area.size.x, 2), GRADE, DECK, CURB, true)
	for group_index in groups:
		var index := floori(float(spaces_per_row - 4) * group_index / (groups - 1))
		var x := x_zero + 3.0 * index
		bake.ramp(parent, Rect2(x + 3.5, area.end.y - 1.875, 2.5, 1.875), GRADE, DECK, CURB)
		for stall in range(index, index + 4):
			removed[stall] = true
		for inset in [0.0, 6.0]:
			var stall := Rect2(x + inset, last_north - 5.5, 3.5, 5.5)
			accessible.append(stall)
			geo.flat(stall, GRADE + .016, BLUE)
			var center := stall.get_center()
			for side in [.22, 1.08]:
				geo.flat(
					Rect2(center.x - .55, center.y - side, 1.1, .064),
					GRADE + .02,
					BaysideMeshes.WHITE
				)
		for margin in [3.50, 9.50]:
			for stripe in range(8):
				var n := last_north - 5.37 + stripe * .68
				geo.stripe(
					Vector2(x + margin + .10, n),
					Vector2(x + margin + 2.38, n + .54),
					.10,
					GRADE + .021,
					BaysideMeshes.PAINT
				)
		for y in range(floori(area.end.y - last_north)):
			geo.flat(
				Rect2(x + 3.60, last_north + y + .12, 2.30, .42), GRADE + .020, BaysideMeshes.WHITE
			)
		for inset in [0.0, 3.5, 6.0, 9.5, 12.0]:
			geo.flat(
				Rect2(x + inset - .05, last_north - 5.5, .10, 5.5),
				GRADE + .021,
				BaysideMeshes.WHITE
			)
		if group_index == 0:
			var at := BaysideMeshes.point(x + 1.55, last_north - .25, GRADE)
			geo.tube(at, at + Vector3.UP * 1.9, .075, Color("#718ca1"))
			geo.rounded_box(at + Vector3.UP * 1.70, Vector3(.50, .40, .09), BLUE)
			geo.label("VAN", at + Vector3(0, 1.70, .054), .23)
	for module_index in modules:
		var module_y := y_zero + 22.0 * module_index
		for row in range(2):
			var y := module_y + (13.5 if row == 1 else 0.0)
			var can_replace := module_index == modules - 1 and row == 1
			var edges: Dictionary[float,bool] = {}
			for i in spaces_per_row:
				if can_replace and removed.has(i):
					continue
				var x := x_zero + 3.0 * i
				stalls.append(Rect2(x, y, 3, 5.5))
				north_facing.append(row == 1)
				edges[x] = true
				edges[x + 3] = true
			for x in edges:
				geo.flat(Rect2(x - .05, y, .10, 5.5), GRADE + .021, BaysideMeshes.WHITE)
		if module_index < modules - 1:
			var median := Rect2(area.position.x + 8.0, module_y + 19.0, area.size.x - 16.0, 3.0)
			bake.slab(geo, median, GRADE, DECK, GREEN, true)
			for i in floori((median.size.x - 5) / 14.0):
				_tree(geo, median.position.x + 5.5 + i * 14.0, module_y + 20.5, DECK, 5.8, i, true)
		for i in range(floori((area.size.x - 32) / 14.0)):
			var x := area.position.x + 19.0 + i * 14.0
			geo.flat(Rect2(x, module_y + 9.46, 3.30, .09), GRADE + .018, GOLD)
	var order: Array[int] = []
	for index in stalls.size():
		order.append(index)
	for last in range(order.size() - 1, 0, -1):
		var j := _rng.randi_range(0, last)
		var current := order[last]
		order[last] = order[j]
		order[j] = current
	var parked_access := floori(accessible.size() * .65)
	var occupied := floori((stalls.size() + accessible.size()) * .65)
	for i in occupied - parked_access:
		var slot := order[i]
		_park_car(geo, stalls[slot].get_center(), north_facing[slot], false)
	for i in parked_access:
		_park_car(geo, accessible[i].get_center(), true, i == 0)
	parent.set_meta("ordinary_stalls", stalls)
	parent.set_meta("accessible_stalls", accessible)
	parent.set_meta("parked_count", occupied)
	parking_count += stalls.size() + accessible.size()
	geo.finish()


func _park_car(geo: BaysideMeshes, at: Vector2, faces_north: bool, van: bool) -> void:
	var kind := BaysideProps.Vehicle.SUV if _rng.randf() < .30 else BaysideProps.Vehicle.SEDAN
	if van:
		kind = BaysideProps.Vehicle.VAN
	var tint: Color = BaysideProps.CARS[_rng.randi_range(0, BaysideProps.CARS.size() - 1)]
	var yaw := 0.0 if faces_north else PI
	var point := BaysideMeshes.point(at.x, at.y, GRADE)
	var size := BaysideProps.vehicle_size(kind)
	geo.model(BaysideProps.vehicle_mesh(kind, tint), point, yaw, Vector3.ONE, false)
	geo.collider(point + Vector3.UP * (size.y * .5 + .10), size - Vector3.UP * .20, yaw)


func _public_spaces() -> void:
	var terrace := BaysideMeshes.new(bake.found("B08"))
	for x in [44, 49, 54, 59, 64, 69, 73]:
		for y in [32.1, 36.4]:
			var model := "TerraceParasol" if y == 32.1 else "TerraceTable"
			var at := BaysideMeshes.point(x, y, DECK)
			terrace.model(bake.assets[model], at)
			terrace.collider(at + Vector3.UP * .37, Vector3(.82, .74, .82))
	bake.slab(terrace, Rect2(40, 39, 36, 1), GRADE, DECK, PLAZA, true)
	terrace.finish()

	var harbor_square: Node3D = bake.found("P01")
	var square := BaysideMeshes.new(harbor_square)
	bake.place(harbor_square, "HarborFountain", BaysideMeshes.point(528, 96, DECK))
	_dress_square(square, bake.bounds("P01"), 7.0)
	for edge in [438.55, 616.45]:
		square.flat(Rect2(edge, 40.5, 1.0, 111.0), DECK + .008, Color("#c8ab91"))
	square.finish()

	for id in ["C02", "W01", "P05", "R07", "P04", "C08"]:
		var plaza: Rect2 = bake.bounds(id)
		var geo := BaysideMeshes.new(bake.found(id))
		_dress_square(geo, plaza, 7.0 if plaza.size.x > 85 else 4.0)
		if id in GREENS:
			var center := plaza.get_center()
			geo.flat(
				Rect2(plaza.position.x + 2, center.y - 2, plaza.size.x - 4, 4), GRADE + .021, PLAZA
			)
			geo.flat(
				Rect2(center.x - 2, plaza.position.y + 2, 4, plaza.size.y - 4), GRADE + .022, PLAZA
			)
		geo.finish()
	var civic := BaysideMeshes.new(bake.found("C07"))
	for x in [463, 527]:
		civic.model(bake.assets["ShoreLamp"], BaysideMeshes.point(x, 381.5, DECK))
	civic.finish()

	var public := BaysideMeshes.new(bake.group("FrontageConnections"))
	for id: String in ["B01", "B02", "B03", "B04", "B05", "B06", "B07", "P02", "W02", "T02"]:
		var area: Rect2 = bake.bounds(id)
		if id == "B01" or id == "T02":
			continue
		var wide := 7.0 if area.size.x > 70 else 4.0
		bake.slab(
			public,
			Rect2(area.get_center().x - wide * .5, 24, wide, area.position.y - 24),
			GRADE,
			DECK,
			PLAZA,
			true
		)
	public.finish()


func _dress_square(geo: BaysideMeshes, area: Rect2, inset: float) -> void:
	var paved := area.size == Vector2(180, 112)
	var height := DECK if paved else GRADE
	for y: float in [area.position.y + inset, area.end.y - inset]:
		for i in range(maxi(1, floori((area.size.x - inset * 2) / 18.0))):
			var x := area.position.x + inset + i * 17.8
			var at := BaysideMeshes.point(x, y, height)
			var palm := i % 3 == 0
			if palm:
				geo.model(bake.assets["CoastalPalm"], at, i * .86)
			else:
				_tree(geo, x, y, height, 6.2, i, true)
			geo.model(
				bake.assets["HarborBench"],
				at + Vector3(3.2, 0, -2.7),
				0.0 if y == area.position.y + inset else PI
			)
			if i % 4 == 1:
				geo.model(bake.assets["ShoreLamp"], at + Vector3(5.8, 0, 0))


func _entry_connections() -> void:
	var parent: Node3D = bake.group("WalkwayConnections")
	var ground := BaysideMeshes.new(parent)
	for opening in [
		Vector3(878, 542, 4.8),
		Vector3(1013, 542, 4.8),
		Vector3(710, 388, 4.2),
		Vector3(705, 260, 4.2),
		Vector3(675, 136, 4.2),
		Vector3(882, 740, 4.2)
	]:
		bake.ramp(
			parent,
			Rect2(opening.x - opening.z * .5, opening.y - 1.875, opening.z, 1.875),
			GRADE,
			DECK,
			PLAZA
		)
	bake.ramp(parent, Rect2(1383, 105, 6, 1.875), DECK, GRADE, PLAZA)
	ground.flat(Rect2(1383, 106.875, 6, 13.125), GRADE + .022, PLAZA)
	for i in range(10):
		ground.flat(Rect2(1383, 120.10 + i * .8, 6, .38), GRADE + .024, BaysideMeshes.WHITE)
	for x in [1320.0, 1394.0, 1468.0]:
		bake.slab(ground, Rect2(x - 3, 884, 6, 6.0), GRADE, DECK, PLAZA, true)
	for block in ["M1", "M2", "N1", "N2"]:
		var home: Node3D = bake.blocks[block].get_node("HouseInterior")
		var plot: Rect2 = home.get_meta("plan_bounds")
		bake.ramp(
			home,
			Rect2(plot.position.x + .65, plot.position.y - 1.875, 5.2, 1.875),
			GRADE,
			DECK,
			CURB
		)
		bake.ramp(
			home,
			Rect2(plot.position.x + 8.28, plot.position.y - 1.875, 1.45, 1.875),
			GRADE,
			DECK,
			CURB
		)
	ground.finish()


func _bus_terminal() -> void:
	var bay: Node3D = bake.found("T05")
	var geo := BaysideMeshes.new(bay)
	geo.flat(bake.bounds("T05"), GRADE + .014, ROAD)
	for area in [
		Rect2(1468, 48, 80.5, 144), Rect2(1548.5, 48, 3.5, 7), Rect2(1548.5, 170, 3.5, 22)
	]:
		bake.slab(geo, area, GRADE, DECK, TURF, true)
	for i in range(6):
		var n := 55.0 + 20.0 * i
		if i < 5:
			bake.slab(geo, Rect2(1548.5, n + 15.0, 3.5, 5), GRADE, DECK, TURF, true)
		geo.flat(Rect2(1548.53, n + .08, 3.34, .1), GRADE + .018, BaysideMeshes.WHITE)
		geo.flat(Rect2(1548.53, n + 14.85, 3.34, .1), GRADE + .018, BaysideMeshes.WHITE)
		geo.flat(Rect2(1548.53, n + .08, .10, 14.87), GRADE + .018, BaysideMeshes.WHITE)
		geo.model(bake.assets["HarborBench"], BaysideMeshes.point(1546.7, n + 6.0, DECK), -PI * .5)
		if i in [0, 2, 4]:
			var at := BaysideMeshes.point(1550.25, n + 7.5, GRADE)
			geo.model(bake.assets["ShoreBus"], at)
			geo.collider(at + Vector3.UP * 1.55, Vector3(2.55, 3.10, 12.0))
	for i in range(8):
		_tree(geo, 1513, 60 + 16 * i, DECK, 6.9, i, false)
	geo.finish()


func _tree(
	geo: BaysideMeshes, x: float, north: float, height: float, size: float, twist: int, shadow: bool
) -> void:
	var at := BaysideMeshes.point(x, north, height)
	var model := BaysideProps.mesh(&"Tree")
	geo.model(model, at, twist * 1.37, Vector3(size / 5.85, size / 6.8, size / 5.85), shadow)


func build_context() -> void:
	var context: Node3D = bake.group("CoastalContext")
	var ground: MeshInstance3D = bake.place(context, "MainlandTerrain", Vector3.ZERO, 0, false)
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var geo := BaysideMeshes.new(context)
	var shore := ["west", "east"]
	for side in shore:
		var run := Vector2(-1200, 0) if side == "west" else Vector2(1600, 2800)
		geo.flat(Rect2(run.x, 0, run.y - run.x, 24), DECK, PLAZA)
		for band in HORIZONTAL:
			_context_road(geo, _street_rect(run, band, true), true)
	var vertical: Array[Vector2] = []
	for x in [-1100, -900, -700, -500, -300, -100, 1700, 1900, 2100, 2300, 2500, 2700]:
		var strip := Vector2(x - 10.0, x + 10.0)
		vertical.append(strip)
		_context_road(geo, Rect2(strip.x, 24, 20, 2776), false)
	for band in VERTICAL:
		vertical.append(band)
		_context_road(geo, Rect2(band.x, 1200, band.y - band.x, 1600), false)
	var rows: Array[Vector2] = []
	for north in range(1400, 2800, 200):
		var strip := Vector2(north - 10.0, north + 10.0)
		rows.append(strip)
		_context_road(geo, Rect2(-1200, strip.x, 4000, 20), true)
	rows.append(Vector2(2780, 2800))
	_context_road(geo, Rect2(-1200, 2780, 4000, 20), true)
	var bands := _clear_segments(Vector2(-1200, 2800), vertical)
	for band in bands:
		if band.x < 0.0 or band.y > 1600:
			for north in _clear_segments(Vector2(24, 1180), HORIZONTAL):
				_context_block(geo, Rect2(band.x, north.x, band.y - band.x, north.y - north.x))
		for north in _clear_segments(Vector2(1200, 2800), rows):
			_context_block(geo, Rect2(band.x, north.x, band.y - band.x, north.y - north.x))
	geo.finish()


func _context_block(geo: BaysideMeshes, area: Rect2) -> void:
	if area.size.x < 37 or area.size.y < 38:
		return
	var east_west := area.size.x >= area.size.y
	var run := area.size.x if east_west else area.size.y
	var depth := area.size.y if east_west else area.size.x
	if depth > 220:
		var strip := (
			Rect2(area.position.x, area.position.y + 118, area.size.x, 20)
			if east_west
			else Rect2(area.position.x + 118, area.position.y, 20, area.size.y)
		)
		_context_road(geo, strip, east_west)
		var a := area
		var b := area
		if east_west:
			a.size.y = 118
			b.position.y += 138
			b.size.y -= 138
		else:
			a.size.x = 118
			b.position.x += 138
			b.size.x -= 138
		_context_block(geo, a)
		_context_block(geo, b)
		return
	var count := floori((run - 10) / 20.0)
	for side in [-1, 1]:
		var front := 14.9 if side < 0 else depth - 14.9
		for i in range(count):
			var along := (run - 20.0 * count) * .5 + i * 20.0 + 10.0
			var center := (
				area.position + (Vector2(along, front) if east_west else Vector2(front, along))
			)
			var z := _context_height(center.y)
			var yaw := 0.0 if east_west else PI * .5
			var size := Vector3(14.0, 3.2, 16.0)
			geo.box(
				BaysideMeshes.point(center.x, center.y, z + 1.55),
				size,
				Color("#dfd5b9"),
				yaw,
				false
			)
			geo.box(
				BaysideMeshes.point(center.x, center.y, z + 3.96),
				Vector3(14.0, 1.54, 16.0),
				[Color("#6e8ca2"), Color("#b48472"), Color("#7aa4a3")][i % 3],
				yaw,
				false
			)
			if i % 3 == 1:
				var tree := center + Vector2(7.5, 7.0 * side)
				geo.ball(
					BaysideMeshes.point(tree.x, tree.y, _context_height(tree.y) + 4.0),
					Vector3(5.5, 5.5, 5.5),
					Color("#67a66b"),
					false
				)


func _context_road(geo: BaysideMeshes, area: Rect2, horizontal: bool) -> void:
	var tint := ROAD.lightened(0.20)
	var center := area.get_center()
	var z := _context_height(center.y)
	if horizontal:
		geo.flat(area, z + .030, tint)
		return
	var count := ceili(area.size.y / 40.0)
	for i in range(count):
		var south := area.position.y + i * 40.0
		var north := minf(south + 40.0, area.end.y)
		var low := _context_height(south)
		var high := _context_height(north)
		var delta := high - low
		var at := BaysideMeshes.point(center.x, (south + north) * .5, (low + high) * .5 + .034)
		var road := PlaneMesh.new()
		road.size = Vector2(area.size.x, Vector2(north - south, delta).length())
		var fill := StandardMaterial3D.new()
		fill.albedo_color = tint
		road.material = fill
		var piece := geo.add_mesh(road, false)
		piece.position = at
		piece.rotation.x = atan2(delta, north - south)


func _context_height(y: float) -> float:
	var t := clampf((y - 1200.0) / 600.0, 0.0, 1.0)
	return GRADE + 6.0 * t * t * (3 - 2 * t)
