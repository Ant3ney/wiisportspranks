class_name BaysideProps
extends RefCounted

enum Vehicle { SEDAN, SUV, VAN, TRUCK }

const ALLOY := Color("#c3cbd3")
const CARS := [
	Color("#2776df"),
	Color("#e34e4e"),
	Color("#efeee5"),
	Color("#abe1df"),
	Color("#337a8c"),
	Color("#687b9f"),
	Color("#feb54b"),
	Color("#669aa3"),
	Color("#d4dfe6"),
	Color("#aca0bf"),
	Color("#324e70"),
	Color("#e9ddd4")
]

const LIBRARY := preload("res://assets/bayside/level_01_models.glb")
const VEHICLE_MODELS := [&"Sedan", &"SUV", &"Van", &"DeliveryTruck"]

static var _models: Dictionary[StringName, Mesh] = {}
static var _car_paints: Dictionary[String, ArrayMesh] = {}


static func mesh(id: StringName) -> Mesh:
	if _models.is_empty():
		var library := LIBRARY.instantiate()
		for part: MeshInstance3D in library.find_children("*", "MeshInstance3D", true, false):
			for surface in part.mesh.get_surface_count():
				var paint := part.mesh.surface_get_material(surface) as StandardMaterial3D
				if paint.resource_name.begins_with("Bayside Vertex Paint"):
					paint.vertex_color_use_as_albedo = true
			_models[part.name] = part.mesh
		library.free()
	return _models[id]


static func tree(
	geo: BaysideMeshes,
	at: Vector3,
	height: float,
	width: float,
	variant: int,
	detailed := true,
	solid := false
) -> void:
	if detailed:
		geo.model(
			mesh(&"Tree"), at, variant * 1.37, Vector3(width / 4.85, height / 6.8, width / 4.85)
		)
	else:
		geo.ball(
			at + Vector3.UP * (height * 0.70),
			Vector3(width, height * 0.58, width),
			Color("#77ab57"),
			false
		)
		geo.box(
			at + Vector3.UP * (height * 0.27),
			Vector3(width * 0.075, height * 0.54, width * 0.075),
			Color("#9b8662"),
			0,
			false
		)
	if solid:
		geo.collider(at + Vector3.UP * 1.3, Vector3(width * 0.10, 2.6, width * 0.10))


static func vehicle_size(kind: Vehicle) -> Vector3:
	match kind:
		Vehicle.SUV:
			return Vector3(1.95, 1.75, 4.90)
		Vehicle.VAN:
			return Vector3(2.04, 2.12, 5.20)
		Vehicle.TRUCK:
			return Vector3(2.55, 3.80, 10.00)
		_:
			return Vector3(1.80, 1.45, 4.60)


static func vehicle(
	geo: BaysideMeshes, at: Vector3, heading: float, kind: Vehicle, tint: Color, solid := true
) -> void:
	geo.model(vehicle_mesh(kind, tint), at, heading, Vector3.ONE, at.z < -79)
	if solid:
		var size := vehicle_size(kind)
		geo.collider(at + Vector3.UP * (size.y * 0.5 + 0.1), size - Vector3.UP * 0.2, heading)


static func vehicle_mesh(kind: Vehicle, tint: Color) -> ArrayMesh:
	var id := "%s/%s" % [kind, tint.to_html()]
	if not _car_paints.has(id):
		var colored := mesh(VEHICLE_MODELS[kind]).duplicate() as ArrayMesh
		for index in colored.get_surface_count():
			var source := colored.surface_get_material(index) as StandardMaterial3D
			if source.resource_name in ["Body Paint", "Roof Paint"]:
				var paint := source.duplicate() as StandardMaterial3D
				paint.albedo_color = (
					tint.lightened(0.14) if source.resource_name == "Roof Paint" else tint
				)
				colored.surface_set_material(index, paint)
		_car_paints[id] = colored
	return _car_paints[id]


static func cart(parent: Node3D, at: Vector3, yaw := 0.0, solid := false) -> Node3D:
	var node := BaysideMeshes.raised(parent, "Cart", at)
	node.rotation.y = yaw
	var geo := BaysideMeshes.new(node)
	geo.add_mesh(mesh(&"ShoppingCart"))
	if solid:
		geo.collider(Vector3(0, 0.55, 0), Vector3(0.60, 0.91, 1.05))
	return node


static func corral(geo: BaysideMeshes, area: Rect2, elevation: float, rail_height := 1.0) -> void:
	var inset := area.grow(-0.05)
	for x in [inset.position.x, inset.end.x]:
		for y in [inset.position.y, inset.get_center().y, inset.end.y]:
			geo.tube(
				BaysideMeshes.point(x, y, elevation),
				BaysideMeshes.point(x, y, elevation + rail_height - 0.04),
				0.08,
				ALLOY
			)
		for height in [rail_height - 0.04, rail_height * 0.54]:
			geo.tube(
				BaysideMeshes.point(x, inset.position.y, elevation + height),
				BaysideMeshes.point(x, inset.end.y, elevation + height),
				0.08,
				ALLOY
			)
		geo.collider(
			BaysideMeshes.point(x, inset.get_center().y, elevation + rail_height * 0.5),
			Vector3(0.08, rail_height, inset.size.y)
		)
	geo.tube(
		BaysideMeshes.point(inset.position.x, inset.position.y, elevation + rail_height - 0.04),
		BaysideMeshes.point(inset.end.x, inset.position.y, elevation + rail_height - 0.04),
		0.08,
		ALLOY
	)
	geo.collider(
		BaysideMeshes.point(inset.get_center().x, inset.position.y, elevation + rail_height * 0.5),
		Vector3(inset.size.x, rail_height, 0.08)
	)


static func lamp(geo: BaysideMeshes, at: Vector3, height: float, banner := false) -> void:
	var metal := Color("#727f90")
	geo.rounded_box(at + Vector3.UP * 0.22, Vector3(0.55, 0.44, 0.55), Color("#aaaeb1"))
	geo.collider(at + Vector3.UP * 0.35, Vector3(0.55, 0.70, 0.55))
	geo.cylinder(at + Vector3.UP * height * 0.5, Vector3(0.18, height, 0.18), metal)
	for side in [-1.0, 1.0]:
		geo.tube(
			at + Vector3(0, height - 0.27, 0),
			at + Vector3(side * 1.53, height - 0.27, 0),
			0.125,
			metal
		)
		geo.rounded_box(
			at + Vector3(side * 1.35, height - 0.12, 0), Vector3(0.89, 0.24, 0.55), metal
		)
		geo.rounded_box(
			at + Vector3(side * 1.35, height - 0.24, 0),
			Vector3(0.74, 0.075, 0.44),
			Color("#fff2bf")
		)
	if banner:
		for y in [height - 2.30, height - 4.50]:
			geo.tube(at + Vector3(0, y, 0), at + Vector3(0.91, y, 0), 0.044, ALLOY)
		geo.box(
			at + Vector3(0.49, height - 3.40, 0), Vector3(0.78, 2.16, 0.036), BaysideMeshes.BLUE
		)
		geo.label("BAYSIDE", at + Vector3(0.49, height - 3.85, 0.024), 0.23)
		geo.ball(
			at + Vector3(0.48, height - 3.17, 0.035),
			Vector3(0.45, 0.46, 0.025),
			BaysideMeshes.WHITE
		)


static func planter(geo: BaysideMeshes, at: Vector3) -> void:
	geo.model(mesh(&"FlowerPlanter"), at)
	geo.collider(at + Vector3.UP * 0.235, Vector3(2.66, 0.47, 1.56))
