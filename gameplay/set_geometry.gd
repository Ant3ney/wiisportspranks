class_name SetGeometry
extends RefCounted

var _parent: Node3D
var _materials: Dictionary[Color, StandardMaterial3D] = {}
var _box := BoxMesh.new()
var _sphere := SphereMesh.new()
var _cylinder := CylinderMesh.new()


func _init(parent: Node3D) -> void:
	_parent = parent
	_sphere.radial_segments = 14
	_sphere.rings = 7
	_cylinder.radial_segments = 20
	_cylinder.rings = 0


func box(position: Vector3, size: Vector3, color: Color, solid := false) -> MeshInstance3D:
	if solid:
		collider(position, size)
	return _mesh(_box, position, size, color)


func sphere(position: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	return _mesh(_sphere, position, size, color)


func disc(
	position: Vector3, diameter: float, height: float, color: Color, solid := false
) -> MeshInstance3D:
	if solid:
		var shape := CylinderShape3D.new()
		shape.radius = diameter * 0.5
		shape.height = height
		_place_collider(position, shape)
	return _mesh(_cylinder, position, Vector3(diameter, height / 2.0, diameter), color)


func collider(position: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	_place_collider(position, shape)


func _place_collider(position: Vector3, shape: Shape3D) -> void:
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	body.position = position
	collision.shape = shape
	body.add_child(collision)
	_parent.add_child(body)


func _mesh(mesh: PrimitiveMesh, position: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	if not _materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.85
		_materials[color] = material

	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = _materials[color]
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.position = position
	instance.scale = size
	_parent.add_child(instance)
	return instance
