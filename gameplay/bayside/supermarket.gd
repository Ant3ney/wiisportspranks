class_name BaysideSupermarket
extends RefCounted

const SHELL := Color("#f2d9b6")
const FASCIA := Color("#d86150")
const METAL := Color("#afc3d4")
const FLOOR_TINT := Color("#e7e1d2")
const NAVY := Color("#235374")
const FLOOR_SHADER := preload("res://gameplay/bayside/plaza_pavers.gdshader")
const FRONT_NORTH := 120.0
const VESTIBULE_NORTH := 125.0
const CHECKOUT_NORTH := 129.4
const DEPT := [Color("#398352"), Color("#d47540"), Color("#237cab"), Color("#9566a5")]
const SHOPS := [
	"Bayside Cafe",
	"Rise & Rye Bakery",
	"Seabreeze Pharmacy",
	"Harbor Threads",
	"Pet Stop",
	"Bluewater Sports",
	"Home & Harbor",
	"The Lunch Counter"
]
const AWNINGS := [
	Color("#da6f54"),
	Color("#efae62"),
	Color("#38a784"),
	Color("#8164c8"),
	Color("#e582b0"),
	Color("#2d80c5"),
	Color("#47a0aa"),
	Color("#e16458")
]

var doors: Array[BaysideDoor] = []
var shelves: Array[BaysideShelf] = []
var _parent: Node3D
var _geo: BaysideMeshes
var _glass := StandardMaterial3D.new()
var _glint := StandardMaterial3D.new()


func build(parent: Node3D) -> void:
	_parent = parent
	_geo = BaysideMeshes.new(parent)
	_tint_glass(_glass, Color("#80c9f44e"))
	_tint_glass(_glint, Color("#c1eaff59"))
	_shops()
	_market_shell()
	_front()
	_vestibule()
	_customer_floor()
	_geo.finish()


func update_doors(delta: float, travelers: Array[Vector3]) -> void:
	for door in doors:
		door.update_open(delta, travelers)


static func checkout_at(index: int) -> Vector3:
	return BaysideMeshes.point(178.62 + index * 3.89, CHECKOUT_NORTH, BaysideMeshes.FLOOR)


static func on_store_tile(at: Vector3) -> bool:
	return at.x > 148.25 and at.x < 219.75 and at.z <= -FRONT_NORTH and at.z > -176.0 and at.y < 6.4


static func interior_amount(at: Vector3) -> float:
	return smoothstep(FRONT_NORTH, VESTIBULE_NORTH + 1.35, -at.z) if on_store_tile(at) else 0.0


func _shops() -> void:
	_geo.volume(BaysideMeshes.bounds(20, 148, 120, 148), BaysideMeshes.FLOOR, 5.62, SHELL, true)
	_geo.volume(BaysideMeshes.bounds(20, 148, 120, 120.25), 5.60, 6.42, SHELL)
	_geo.volume(BaysideMeshes.bounds(20, 148, 147.76, 148), 5.60, 6.42, SHELL)
	for index in SHOPS.size():
		var x := 28.0 + index * 16.0
		var tint: Color = AWNINGS[index]
		_geo.model(BaysideProps.mesh(&"ShopFront"), BaysideMeshes.point(x, 120.0))
		_geo.box(BaysideMeshes.point(x, 119.91, 4.69), Vector3(10.90, 1.12, 0.15), tint)
		_geo.label(SHOPS[index], BaysideMeshes.point(x, 119.815, 4.70), 0.65)
		_geo.box(BaysideMeshes.point(x, 119.10, 3.46), Vector3(15.42, 0.28, 1.8), tint)
		if index % 2 == 0:
			for stripe in range(9):
				_geo.box(
					BaysideMeshes.point(x - 6.59 + stripe * 1.64, 119.09, 3.48),
					Vector3(0.64, 0.30, 1.81),
					BaysideMeshes.WHITE
				)
		for side in [-1.0, 1.0]:
			var edge: float = x + side * 7.77
			_geo.box(
				BaysideMeshes.point(edge, 119.78, 2.72),
				Vector3(0.28, 5.2, 0.34),
				SHELL.lightened(0.19)
			)
		_geo.box(BaysideMeshes.point(x, 148.025, 1.29), Vector3(1.08, 2.36, 0.12), Color("#a48c71"))
		_geo.box(
			BaysideMeshes.point(x + 2.89, 148.05, 0.52), Vector3(2.12, 1.00, 0.87), Color("#65836b")
		)


func _market_shell() -> void:
	_geo.volume(
		BaysideMeshes.bounds(148, 220, 120, 176), 0.0, BaysideMeshes.FLOOR, FLOOR_TINT, true
	)
	_geo.volume(BaysideMeshes.bounds(148, 220, 120, 176), 7.35, 7.62, Color("#efebdc"), true)
	_geo.volume(BaysideMeshes.bounds(148, 148.25, 120, 176), BaysideMeshes.FLOOR, 8.42, SHELL, true)
	_geo.volume(BaysideMeshes.bounds(219.75, 220, 120, 176), BaysideMeshes.FLOOR, 8.42, SHELL, true)
	for span in [Vector2(148.25, 193), Vector2(197, 219.75)]:
		_geo.volume(
			BaysideMeshes.bounds(span.x, span.y, 175.75, 176),
			BaysideMeshes.FLOOR,
			8.42,
			SHELL,
			true
		)
	_geo.volume(BaysideMeshes.bounds(193, 197, 175.75, 176), 3.39, 8.42, SHELL, true)
	_geo.volume(BaysideMeshes.bounds(148.25, 219.75, 120, 120.25), 3.62, 8.42, FASCIA, true)
	_geo.volume(BaysideMeshes.bounds(148, 220, 120, 120.36), 8.18, 8.42, BaysideMeshes.WHITE)
	_geo.volume(BaysideMeshes.bounds(148, 220, 175.64, 176), 8.18, 8.42, BaysideMeshes.WHITE)
	for side_x in [148.0, 219.74]:
		_geo.volume(Rect2(side_x, 120.3, 0.26, 55.36), 8.20, 8.42, BaysideMeshes.WHITE)
	_geo.volume(
		BaysideMeshes.bounds(148.25, 219.75, 162, 162.15),
		BaysideMeshes.FLOOR,
		7.35,
		Color("#dedcc8"),
		true
	)
	_geo.volume(
		BaysideMeshes.bounds(193, 197, 175.92, 176),
		BaysideMeshes.FLOOR,
		3.39,
		Color("#909fac"),
		true
	)
	for i in range(11):
		_geo.box(
			BaysideMeshes.point(195, 176.060, 0.34 + i * 0.276), Vector3(4.0, 0.028, 0.032), METAL
		)
	_geo.label("RECEIVING", BaysideMeshes.point(195, 176.076, 3.82), 0.45, NAVY, PI)


func _front() -> void:
	_geo.model(BaysideProps.mesh(&"MarketFront"), BaysideMeshes.point(175, 120))
	for span in [Vector2(148.25, 165.8), Vector2(168.2, 171.8), Vector2(174.2, 219.75)]:
		_glazing(span.x, span.y, 120, BaysideMeshes.FLOOR, 3.62)
	for x in [167.0, 173.0]:
		_door(x, FRONT_NORTH)
		_door_header(x, FRONT_NORTH)
	_geo.label("BAYSIDE SUPERMARKET", BaysideMeshes.point(173.0, 117.972, 4.00), 0.50)
	_geo.label("ENTRANCE", BaysideMeshes.point(167, 119.895, 2.93), 0.37)
	_geo.label("EXIT", BaysideMeshes.point(173, 119.895, 2.93), 0.37)
	for sign_x in [161.5, 185.0, 200.0, 211.0]:
		_geo.box(BaysideMeshes.point(sign_x, 120.45, 2.52), Vector3(1.50, 0.62, 0.11), DEPT[0])
		_geo.label("FRESH", BaysideMeshes.point(sign_x, 120.38, 2.51), 0.39)
	for x in [148.65, 156.7, 193.35, 209.5, 219.45]:
		_geo.box(BaysideMeshes.point(x, 119.928, 3.92), Vector3(0.36, 7.60, 0.24), SHELL)


func _vestibule() -> void:
	for x in [164.0, 176.0]:
		var center := BaysideMeshes.point(x, 122.65, 1.40)
		_window(center, Vector3(0.055, 2.56, 4.7), _glass)
		_geo.collider(center, Vector3(0.15, 2.56, 4.73))
		for north in [120.3, 122.6, 124.98]:
			_geo.box(
				BaysideMeshes.point(x, north, 1.42), Vector3(0.12, 2.60, 0.13), METAL, 0, false
			)
		_geo.box(BaysideMeshes.point(x, 122.65, 2.72), Vector3(0.13, 0.12, 4.73), METAL, 0, false)
	for span in [Vector2(164, 165.8), Vector2(168.2, 171.8), Vector2(174.2, 176)]:
		_glazing(span.x, span.y, 125, BaysideMeshes.FLOOR, 3.62)
	for x in [167.0, 173.0]:
		_door(x, VESTIBULE_NORTH)
		_door_header(x, VESTIBULE_NORTH)
	_geo.flat(
		BaysideMeshes.bounds(165.6, 174.4, 120.50, 122.10),
		BaysideMeshes.FLOOR + 0.012,
		Color("#658398")
	)


func _glazing(west: float, east: float, north: float, low: float, high: float) -> void:
	var center := BaysideMeshes.point((west + east) * 0.5, north + 0.055, (low + high) * 0.5)
	var width := east - west
	_window(center, Vector3(width, high - low, 0.034), _glass)
	_geo.collider(center, Vector3(width, high - low, 0.15))
	_window(
		BaysideMeshes.point((west + east) * 0.5, north + 0.027, high - 0.50),
		Vector3(width, 0.31, 0.008),
		_glint
	)
	var columns := ceili(width / 2.76)
	for index in range(columns + 1):
		var x := lerpf(west, east, float(index) / columns)
		if index in [0, columns]:
			x += 0.035 if index == 0 else -0.035
		_geo.box(
			BaysideMeshes.point(x, north + 0.015, center.y),
			Vector3(0.071, high - low, 0.15),
			METAL,
			0,
			false
		)
	for y in [low + 0.08, 2.70, high - 0.02]:
		_geo.box(
			BaysideMeshes.point(center.x, north + 0.012, y),
			Vector3(width, 0.10, 0.15),
			METAL,
			0,
			false
		)


func _window(at: Vector3, size: Vector3, surface: Material) -> void:
	var pane := BoxMesh.new()
	pane.size = size
	pane.material = surface
	_geo.add_mesh(pane, false).position = at


func _door(x: float, north: float) -> void:
	var door := BaysideDoor.new()
	door.name = (
		"%s_%s" % ["Entrance" if x < 170.0 else "Exit", "Outer" if north < 125.0 else "Inner"]
	)
	door.position = BaysideMeshes.point(x, north, BaysideMeshes.FLOOR)
	_parent.add_child(door)
	door.build(_glass)
	doors.append(door)


func _door_header(x: float, north: float) -> void:
	_geo.box(BaysideMeshes.point(x, north, 3.12), Vector3(2.40, 1.0, 0.17), NAVY)
	_geo.collider(BaysideMeshes.point(x, north, 3.12), Vector3(2.40, 1.0, 0.17))
	_geo.box(
		BaysideMeshes.point(x, north - 0.10, 2.666), Vector3(0.37, 0.10, 0.11), Color("#334955")
	)


func _customer_floor() -> void:
	_tile_floor()
	_mark_floor()
	for x in [151.4, 154.6, 158.0, 161.6]:
		for north in [129.8, 133.2, 141.0, 145.1]:
			shelves.append(
				BaysideShelf.place(
					_parent,
					_geo,
					&"ProduceBin",
					BaysideMeshes.point(x, north, BaysideMeshes.FLOOR),
					Vector3(1.64, 0.91, 2.50)
				)
			)
	for x_index in range(11):
		var x := 170.8 + x_index * 4.61
		for row in [138.0, 152.2]:
			var count := 5 if is_equal_approx(row, 138.0) else 3
			for i in count:
				shelves.append(
					BaysideShelf.place(
						_parent,
						_geo,
						&"ShelfBay",
						BaysideMeshes.point(x, row + 0.99 + 1.98 * i, BaysideMeshes.FLOOR),
						Vector3(1.60, 2.03, 1.98)
					)
				)
		_sign(
			"%02d  %s" % [x_index + 1, ["CEREAL", "BEVERAGES", "PANTRY", "BAKING"][x_index % 4]],
			x,
			137.42,
			1.92,
			DEPT[(x_index + 1) % 4]
		)
	for i in range(10):
		var x := checkout_at(i).x
		_fixture(&"Checkout", x, CHECKOUT_NORTH, Vector3(1.13, 1.00, 4.18), PI)
		_sign("%02d" % (i + 1), x, 131.6, 0.81, NAVY)
	for x in [155, 166, 176, 186, 196, 206, 215]:
		for north in [123.65, 133.12, 144.55, 152.4, 159.8]:
			_ceiling_light(x, north)
	_window(BaysideMeshes.point(168.5, 158.7, 7.18), Vector3(16.8, 0.13, 0.8), _light_material())
	for x in [154.5, 163.5, 172.5, 181.5, 190.5, 199.5, 208.5, 216.5]:
		_geo.box(
			BaysideMeshes.point(x, 161.77, 2.83), Vector3(7.24, 0.78, 0.31), DEPT[2].lightened(0.15)
		)
		_geo.label("DAIRY", BaysideMeshes.point(x, 161.59, 2.82), 0.52)
		for i in range(4):
			var at := BaysideMeshes.point(x - 2.66 + 1.77 * i, 161.08, 1.05)
			_geo.box(at, Vector3(1.72, 2.1, 1.55), Color("#a8bcc9"))
			_geo.box(at + Vector3(0, 0.18, 0.79), Vector3(1.46, 1.53, 0.08), Color("#638da1"))
	_geo.collider(BaysideMeshes.point(184, 161.06, 1.10), Vector3(70.8, 2.00, 1.55))
	_sign("FRESH PRODUCE", 158.2, 127.6, 6.5, DEPT[0])
	_sign("CHECKOUT", 184.6, 125.0, 6.7, DEPT[2])
	_sign("EXIT", 173.0, 125.33, 1.7, DEPT[0], PI)
	_geo.rounded_box(BaysideMeshes.point(148.27, 139, 3.57), Vector3(0.12, 1.30, 10.5), DEPT[0])
	_geo.label(
		"BAYSIDE PRODUCE",
		BaysideMeshes.point(148.341, 139, 3.55),
		0.91,
		BaysideMeshes.WHITE,
		PI * 0.5
	)


func _tile_floor() -> void:
	var tiles := PlaneMesh.new()
	tiles.size = Vector2(71.5, 36.84)
	var finish := ShaderMaterial.new()
	finish.shader = FLOOR_SHADER
	finish.set_shader_parameter(&"store_floor", true)
	tiles.material = finish
	_geo.add_mesh(tiles, false).position = BaysideMeshes.point(
		184, 143.5, BaysideMeshes.FLOOR + 0.005
	)


func _fixture(id: StringName, x: float, north: float, collision: Vector3, yaw := 0.0) -> void:
	_geo.model(
		BaysideProps.mesh(id),
		BaysideMeshes.point(x, north, BaysideMeshes.FLOOR),
		yaw,
		Vector3.ONE,
		false
	)
	_geo.collider(
		BaysideMeshes.point(x, north, BaysideMeshes.FLOOR + collision.y * 0.5), collision, yaw
	)


func _mark_floor() -> void:
	for y in [125.5, 127.5, 129.5, 131.5, 133.5, 135.5]:
		_geo.flat(Rect2(166.90, y, 0.2, 0.8), BaysideMeshes.FLOOR + 0.009, BaysideMeshes.WHITE)
	for north in [135.1, 150.0]:
		for x in range(151, 218, 2):
			_geo.flat(Rect2(x, north, 0.92, 0.08), BaysideMeshes.FLOOR + 0.010, BaysideMeshes.WHITE)


func _sign(copy: String, x: float, north: float, width: float, color: Color, yaw := 0.0) -> void:
	var at := BaysideMeshes.point(x, north, 3.67)
	_geo.rounded_box(at, Vector3(width, 0.65, 0.17), color)
	_geo.label(
		copy,
		at + Basis(Vector3.UP, yaw) * Vector3(0, -0.025, 0.093),
		0.47,
		BaysideMeshes.WHITE,
		yaw
	)
	_geo.tube(
		BaysideMeshes.point(x, north, 3.98), BaysideMeshes.point(x, north, 7.35), 0.041, METAL
	)


func _ceiling_light(x: float, north: float) -> void:
	_geo.box(
		BaysideMeshes.point(x, north, 6.62), Vector3(3.38, 0.15, 0.69), Color("#c6cfd0"), 0, false
	)
	_window(BaysideMeshes.point(x, north, 6.514), Vector3(3.13, 0.065, 0.53), _light_material())
	if x in [155, 166, 176, 186] and north in [133.12, 144.55, 152.4]:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color("#fff7e6")
		lamp.light_energy = 0.94
		lamp.omni_range = 13.0
		lamp.omni_attenuation = 1.19
		lamp.position = BaysideMeshes.point(x, north, 5.4)
		_parent.add_child(lamp)


static func _tint_glass(material: StandardMaterial3D, color: Color) -> void:
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


static func _light_material() -> StandardMaterial3D:
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color("#fff6d9")
	return glow
