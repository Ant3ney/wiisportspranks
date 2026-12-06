class_name BaysideMeshes
extends RefCounted

const WHITE := Color("#fff6e9")
const PAINT := Color("#fff5dd")
const CONCRETE := Color("#dcd5c8")
const ASPHALT := Color("#555d70")
const ROAD := Color("#4d5768")
const GRASS := Color("#85b85b")
const RED := Color("#ee4844")
const BLUE := Color("#2379b8")
const FLOOR := 0.12
const SIGN_FONT := preload("res://assets/fonts/BarlowCondensed-ExtraBoldItalic.ttf")


class Batch:
	var mesh: Mesh
	var instances: MultiMesh
	var casts_shadow: bool
	var tinted := true
	var transforms: Array[Transform3D] = []
	var colors: PackedColorArray = []


var _parent: Node3D
var _body: StaticBody3D
var _batches: Dictionary[String, Batch] = {}
var _meshes: Dictionary[String, Mesh] = {}


func _init(parent: Node3D) -> void:
	_parent = parent


static func point(x: float, north: float, height := 0.0) -> Vector3:
	return Vector3(x, height, -north)


static func bounds(west: float, east: float, south: float, north: float) -> Rect2:
	return Rect2(west, south, east - west, north - south)


static func raised(parent: Node3D, node_name: String, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	node.position = at
	parent.add_child(node)
	return node


func box(at: Vector3, size: Vector3, color: Color, yaw := 0.0, shadows := true) -> void:
	_add("Box", at, size, color, Basis(Vector3.UP, yaw), shadows)


func rounded_box(at: Vector3, size: Vector3, color: Color, yaw := 0.0, shadows := true) -> void:
	_add("RoundedBox", at, size, color, Basis(Vector3.UP, yaw), shadows)


func ball(at: Vector3, size: Vector3, color: Color, shadows := true) -> void:
	_add("Sphere", at, size, color, Basis.IDENTITY, shadows)


func cylinder(
	at: Vector3, size: Vector3, color: Color, basis := Basis.IDENTITY, shadows := true
) -> void:
	_add("Cylinder", at, size, color, basis, shadows)


func flat(area: Rect2, elevation: float, color: Color) -> void:
	var center := area.get_center()
	_add(
		"Plane",
		point(center.x, center.y, elevation),
		Vector3(area.size.x, 1.0, area.size.y),
		color,
		Basis.IDENTITY,
		false
	)


func stripe(a: Vector2, b: Vector2, width: float, elevation: float, color := PAINT) -> void:
	var center := (a + b) * 0.5
	var along := b - a
	_add(
		"Plane",
		point(center.x, center.y, elevation),
		Vector3(along.length(), 1.0, width),
		color,
		Basis(Vector3.UP, along.angle()),
		false
	)


func tube(a: Vector3, b: Vector3, diameter: float, color: Color, round := true) -> void:
	var direction := b - a
	var axis := direction.normalized()
	var right := axis.cross(Vector3.FORWARD if absf(axis.z) < 0.8 else Vector3.UP).normalized()
	var basis := Basis(right, axis, right.cross(axis))
	_add(
		"Cylinder" if round else "Box",
		(a + b) * 0.5,
		Vector3(diameter, direction.length(), diameter),
		color,
		basis,
		true
	)


func volume(area: Rect2, bottom: float, top: float, color: Color, solid := false) -> void:
	var center := area.get_center()
	var at := point(center.x, center.y, (bottom + top) * 0.5)
	var size := Vector3(area.size.x, top - bottom, area.size.y)
	box(at, size, color)
	if solid:
		collider(at, size)


func collider(at: Vector3, size: Vector3, yaw := 0.0) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	_add_collision(shape, at, yaw)


func ramp(area: Rect2, height: float, color: Color) -> void:
	var west := area.position.x
	var east := area.end.x
	var south := area.position.y
	var north := area.end.y
	var corners := PackedVector3Array(
		[
			point(west, south),
			point(west, north, height),
			point(east, north, height),
			point(east, south)
		]
	)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var normal := Vector3(0, area.size.y, height).normalized()
	triangle(surface, corners[0], corners[1], corners[2], color, normal)
	triangle(surface, corners[0], corners[2], corners[3], color, normal)
	surface.set_material(material())
	add_mesh(surface.commit(), false)
	var shape := ConvexPolygonShape3D.new()
	for corner in [
		point(west, north), point(east, north), point(west, south, -0.03), point(east, south, -0.03)
	]:
		corners.append(corner)
	shape.points = corners
	_add_collision(shape, Vector3.ZERO, 0.0)


func label(copy: String, at: Vector3, size: float, color := WHITE, yaw := 0.0) -> Label3D:
	var sign := Label3D.new()
	sign.text = copy
	sign.font = SIGN_FONT
	sign.font_size = 96
	sign.pixel_size = size / 96.0
	sign.modulate = color
	sign.outline_size = 0
	sign.position = at
	sign.rotation.y = yaw
	_parent.add_child(sign)
	return sign


func add_mesh(mesh: Mesh, shadows := true) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	if not shadows:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_parent.add_child(instance)
	return instance


func model(mesh: Mesh, at: Vector3, yaw := 0.0, size := Vector3.ONE, shadows := true) -> Batch:
	var id := _batch_id(str(mesh.get_instance_id()), at, shadows)
	var batch := _batches.get(id) as Batch
	if batch == null:
		batch = Batch.new()
		batch.mesh = mesh
		batch.casts_shadow = shadows
		batch.tinted = false
		_batches[id] = batch
	batch.transforms.append(Transform3D(Basis(Vector3.UP, yaw).scaled_local(size), at))
	return batch


func finish() -> void:
	var shared_material := material()
	for batch: Batch in _batches.values():
		var instances := MultiMesh.new()
		instances.transform_format = MultiMesh.TRANSFORM_3D
		instances.use_colors = batch.tinted
		instances.mesh = batch.mesh
		instances.instance_count = batch.transforms.size()
		var mesh_bounds := batch.mesh.get_aabb()
		var aabb := batch.transforms[0] * mesh_bounds
		for index in batch.transforms.size():
			var transform := batch.transforms[index]
			instances.set_instance_transform(index, transform)
			if batch.tinted:
				instances.set_instance_color(index, batch.colors[index])
			aabb = aabb.merge(transform * mesh_bounds)
		instances.custom_aabb = aabb
		batch.instances = instances
		var node := MultiMeshInstance3D.new()
		node.multimesh = instances
		if batch.tinted:
			node.material_override = shared_material
		if not batch.casts_shadow:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_parent.add_child(node)
	_batches.clear()


static func material() -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.roughness = 0.87
	return paint


static func triangle(
	surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color, normal: Vector3
) -> void:
	surface.set_color(color.srgb_to_linear())
	surface.set_normal(normal)
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)


func _add(
	shape: String, at: Vector3, size: Vector3, color: Color, basis: Basis, shadows: bool
) -> void:
	var id := _batch_id(shape, at, shadows)
	var batch := _batches.get(id) as Batch
	if batch == null:
		batch = Batch.new()
		batch.mesh = _mesh_for(shape)
		batch.casts_shadow = shadows
		_batches[id] = batch
	batch.transforms.append(Transform3D(basis.scaled_local(size), at))
	batch.colors.append(color.srgb_to_linear())


static func _batch_id(shape: String, at: Vector3, shadows: bool) -> String:
	var chunk := Vector2i(floori(at.x / 64.0), floori(at.z / 64.0))
	return "%s/%s/%s" % [shape, chunk, shadows]


func _add_collision(shape: Shape3D, at: Vector3, yaw: float) -> void:
	if _body == null:
		_body = StaticBody3D.new()
		_parent.add_child(_body)
	var collision := CollisionShape3D.new()
	collision.position = at
	collision.rotation.y = yaw
	collision.shape = shape
	_body.add_child(collision)


func _mesh_for(shape: String) -> Mesh:
	if _meshes.has(shape):
		return _meshes[shape]

	var mesh: Mesh
	match shape:
		"Plane":
			var plane := PlaneMesh.new()
			plane.size = Vector2.ONE
			mesh = plane
		"Sphere":
			var sphere := SphereMesh.new()
			sphere.radial_segments = 12
			sphere.rings = 6
			mesh = sphere
		"Cylinder":
			var cylinder_mesh := CylinderMesh.new()
			cylinder_mesh.height = 1.0
			cylinder_mesh.radial_segments = 12
			cylinder_mesh.rings = 0
			mesh = cylinder_mesh
		"RoundedBox":
			mesh = _rounded_box_mesh()
		_:
			mesh = BoxMesh.new()
	_meshes[shape] = mesh
	return mesh


static func _rounded_box_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const BREAKS := [-0.5, -0.36, 0.36, 0.5]
	const CHAMFER := 0.13
	for normal in [
		Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD
	]:
		var u: Vector3 = normal.cross(Vector3.UP if absf(normal.y) < 0.5 else Vector3.BACK)
		var v: Vector3 = u.cross(normal)
		for i in range(3):
			for j in range(3):
				var quad := PackedVector3Array(
					[
						normal * 0.5 + u * BREAKS[i] + v * BREAKS[j],
						normal * 0.5 + u * BREAKS[i + 1] + v * BREAKS[j],
						normal * 0.5 + u * BREAKS[i + 1] + v * BREAKS[j + 1],
						normal * 0.5 + u * BREAKS[i] + v * BREAKS[j + 1]
					]
				)
				for corner in [0, 1, 2, 0, 2, 3]:
					var outer := quad[corner]
					var inner := outer.clamp(Vector3.ONE * -0.37, Vector3.ONE * 0.37)
					var rounded_normal := (outer - inner).normalized()
					surface.set_normal(rounded_normal)
					surface.add_vertex(inner + rounded_normal * CHAMFER)
	return surface.commit()
