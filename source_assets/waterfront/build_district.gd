extends SceneTree

const Land := preload("res://source_assets/waterfront/district_land.gd")
const Harbor := preload("res://source_assets/waterfront/district_harbor.gd")
const Sports := preload("res://source_assets/waterfront/district_sports.gd")

const MODEL_LIBRARY := "res://assets/waterfront/waterfront_models.glb"
const PLAN := "res://source_assets/waterfront/plan_geometry.json"
const OUTPUT := "res://assets/waterfront/waterfront_geometry.scn"
const FLOOR := 2.55
const GRADE := 2.40

var blocks: Dictionary[String, Node3D] = {}
var features: Dictionary
var assets: Dictionary[String, Mesh] = {}
var _collision: Dictionary[String, Shape3D] = {}
var _district := Node3D.new()


func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Bake with a display backend so the saved scene contains the MultiMesh buffers.")
		quit(1)
		return
	_build.call_deferred()


func _build() -> void:
	var model_library := load(MODEL_LIBRARY) as PackedScene
	if model_library == null:
		push_error("Import the waterfront model library before baking the district.")
		quit(1)
		return
	_load_library(model_library)
	var plan: Variant = JSON.parse_string(FileAccess.get_file_as_string(PLAN))
	if plan is not Dictionary or not plan.has("blocks") or not plan.has("features"):
		push_error("Could not read the waterfront plan geometry.")
		quit(1)
		return
	features = plan["features"]
	_district.name = "WaterfrontGeometry"
	root.add_child(_district)
	for id: String in plan["blocks"]:
		var block: Dictionary = plan["blocks"][id]
		var section := group(id)
		section.set_meta("land_use", block["label"])
		section.set_meta("plan_bounds", _rect(block["bounds"]))
		blocks[id] = section

	var land := Land.new(self)
	land.build()
	Sports.new(self).build()
	Harbor.new(self).build()
	land.build_context()

	_own(_district)
	var packed := PackedScene.new()
	var error := packed.pack(_district)
	if error == OK:
		error = ResourceSaver.save(packed, OUTPUT, ResourceSaver.FLAG_COMPRESS)
	if error != OK:
		push_error("Could not save the waterfront geometry: %s" % error_string(error))
	print(
		(
			"Baked waterfront: %d blocks, %d features, %d stalls, %d houses, %d shops, %d boats"
			% [
				blocks.size(),
				features.size(),
				land.parking_count,
				land.house_count,
				land.shop_count,
				_district.get_meta("occupied_slips")
			]
		)
	)
	quit(error)


func group(node_name: String, parent: Node3D = null) -> Node3D:
	var container := Node3D.new()
	container.name = node_name
	(parent if parent != null else _district).add_child(container)
	return container


func found(id: String) -> Node3D:
	var definition: Dictionary = features[id]
	var parent := blocks[definition["block"] as String]
	var node := parent.get_node_or_null(NodePath(id)) as Node3D
	if node == null:
		node = group(id, parent)
		node.set_meta("label", definition["label"])
		node.set_meta("plan_bounds", bounds(id))
		node.set_meta("planned_height", float(definition["height"]))
	return node


func bounds(id: String) -> Rect2:
	return _rect(features[id]["bounds"])


func structure(id: String, model: String, sign: String = "", sign_position := Vector3.ZERO) -> void:
	var area := bounds(id)
	var container := found(id)
	place(container, model, BaysideMeshes.point(area.position.x, area.position.y, FLOOR))
	if not sign.is_empty():
		var geometry := BaysideMeshes.new(container)
		geometry.label(
			sign,
			BaysideMeshes.point(
				area.position.x + sign_position.x,
				area.position.y + sign_position.z,
				FLOOR + sign_position.y
			),
			maxf(0.64, minf(area.size.x * 0.035, 1.68)),
			Color("#fff7e7")
		)


func place(parent: Node3D, model: String, at: Vector3, yaw := 0.0, solid := true) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = model
	mesh.mesh = assets[model]
	mesh.position = at
	mesh.rotation.y = yaw
	parent.add_child(mesh)
	if solid:
		block_model(parent, model, at, yaw)
	return mesh


func block_model(parent: Node3D, model: String, at: Vector3, yaw := 0.0) -> void:
	var id := model + "Collision"
	if not assets.has(id):
		return
	if not _collision.has(id):
		var shape := assets[id].create_trimesh_shape()
		shape.backface_collision = true
		_collision[id] = shape
	var body := StaticBody3D.new()
	body.position = at
	body.rotation.y = yaw
	var collision := CollisionShape3D.new()
	collision.shape = _collision[id]
	body.add_child(collision)
	parent.add_child(body)


func ramp(
	parent: Node3D, area: Rect2, low: float, high: float, color: Color, east_west := false
) -> void:
	var points := PackedVector3Array(
		[
			BaysideMeshes.point(area.position.x, area.position.y, low),
			BaysideMeshes.point(area.position.x, area.end.y, low if east_west else high),
			BaysideMeshes.point(area.end.x, area.end.y, high),
			BaysideMeshes.point(area.end.x, area.position.y, high if east_west else low),
		]
	)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var slope := high - low
	var normal := (
		Vector3(-slope, area.size.x, 0).normalized()
		if east_west
		else Vector3(0, area.size.y, slope).normalized()
	)
	BaysideMeshes.triangle(surface, points[0], points[1], points[2], color, normal)
	BaysideMeshes.triangle(surface, points[0], points[2], points[3], color, normal)
	surface.set_material(BaysideMeshes.material())
	var visual := place_mesh(parent, surface.commit())
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	collision.shape = visual.mesh.create_trimesh_shape()
	body.add_child(collision)
	parent.add_child(body)


func place_mesh(parent: Node3D, mesh: Mesh) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	parent.add_child(visual)
	return visual


func slab(
	geo: BaysideMeshes, area: Rect2, bottom: float, top: float, color: Color, solid: bool
) -> void:
	var center := area.get_center()
	var at := BaysideMeshes.point(center.x, center.y, (bottom + top) * 0.5)
	var size := Vector3(area.size.x, top - bottom, area.size.y)
	geo.box(at, size, color, 0.0, false)
	if solid:
		geo.collider(at, size)


func _load_library(library: PackedScene) -> void:
	var imported := library.instantiate()
	for instance: MeshInstance3D in imported.find_children("*", "MeshInstance3D", true, false):
		var mesh := instance.mesh.duplicate() as ArrayMesh
		mesh.resource_name = instance.name
		for slot in mesh.get_surface_count():
			var source := mesh.surface_get_material(slot) as StandardMaterial3D
			if source == null:
				continue
			var paint := source.duplicate() as StandardMaterial3D
			if source.resource_name.contains("Vertex Paint"):
				paint.vertex_color_use_as_albedo = true
			if source.resource_name.contains("GlassTint"):
				paint.albedo_color = Color("#81b7d760")
				paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				paint.roughness = 0.28
			paint.cull_mode = BaseMaterial3D.CULL_DISABLED
			mesh.surface_set_material(slot, paint)
		assets[instance.name] = mesh
	imported.free()


func _own(node: Node) -> void:
	for child in node.get_children():
		child.owner = _district
		_own(child)


static func _rect(values: Array) -> Rect2:
	return Rect2(float(values[0]), float(values[1]), float(values[2]), float(values[3]))
