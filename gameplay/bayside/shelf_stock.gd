class_name BaysideShelf
extends StaticBody3D

signal stock_spilled(at: Vector3, instigator: PhysicsBody3D)

const STOCK_LAYER := 16
const MIN_IMPACT := 2.05
const HAND_DEPTH := 0.68
const LIBRARY := preload("res://assets/bayside/shelf_stock.glb")


class Item:
	var mesh: ArrayMesh
	var at: Vector3


class Display:
	var frame: ArrayMesh
	var items: Array[Item] = []


static var _displays: Dictionary[StringName, Display] = {}

var _intact: BaysideMeshes.Batch
var _instance_index: int
var _display: Display
var _stock: Array[Item] = []
var _opened: MeshInstance3D
var _produce: bool
var _next_impact := 0


static func place(
	parent: Node3D, geometry: BaysideMeshes, id: StringName, at: Vector3, size: Vector3
) -> BaysideShelf:
	if _displays.is_empty():
		_load_displays()
	var shelf := BaysideShelf.new()
	shelf.name = id
	shelf.position = at
	shelf.collision_layer = NpcWalker.WORLD_LAYER
	shelf.collision_mask = 0
	shelf._intact = geometry.model(BaysideProps.mesh(id), at, 0.0, Vector3.ONE, false)
	shelf._instance_index = shelf._intact.transforms.size() - 1
	shelf._display = _displays[id]
	shelf._stock = shelf._display.items.duplicate()
	shelf._produce = id == &"ProduceBin"
	_add_box(shelf, Vector3.UP * size.y * 0.5, size)
	parent.add_child(shelf, true)
	return shelf


func receive_impact(push: Vector3, contact: Vector3, instigator: PhysicsBody3D = null) -> void:
	var speed := push.length()
	var frame := Engine.get_physics_frames()
	if speed < MIN_IMPACT or _stock.is_empty() or frame < _next_impact:
		return
	_next_impact = frame + ceili(0.65 * Engine.physics_ticks_per_second)
	if not _opened:
		_reveal_stock()
	var nearest := to_local(contact) + Vector3.UP * 0.47
	_stock.sort_custom(
		func(a: Item, b: Item) -> bool:
			return a.at.distance_squared_to(nearest) < b.at.distance_squared_to(nearest)
	)
	var count := mini(_stock.size(), clampi(floori(speed * 0.75), 1, 4))
	var away := -push / speed
	for index in count:
		var item: Item = _stock.pop_front()
		var spread := 0.82 * (2.0 * float(index) / (count - 1) - 1.0) if count > 1 else 0.0
		var direction := away.rotated(Vector3.UP, spread)
		_drop(item, direction * clampf(speed * 0.55, 1.42, 2.5))
	_rebuild_display()
	stock_spilled.emit(contact, instigator)


func take_item(entry: Vector3, reach: Vector3) -> RigidBody3D:
	var direction := (reach - entry).normalized()
	var start := to_local(entry - direction * 0.05)
	var end := to_local(entry + (reach - entry).limit_length(HAND_DEPTH))
	var selected: Item
	var nearest := INF
	for item in _stock:
		var bounds := item.mesh.get_aabb().grow(0.035)
		var hit: Variant = bounds.intersects_segment(start - item.at, end - item.at)
		if hit is Vector3:
			var distance := start.distance_squared_to(item.at + hit)
			if distance < nearest:
				nearest = distance
				selected = item
	if not selected:
		return null
	if not _opened:
		_reveal_stock()
	_stock.erase(selected)
	_rebuild_display()
	return _spawn_item(selected)


func _reveal_stock() -> void:
	# The original batched stock gives way to the same pieces at their original positions.
	_intact.instances.set_instance_transform(
		_instance_index, Transform3D(Basis.IDENTITY, Vector3.DOWN * 1000.0)
	)
	_opened = MeshInstance3D.new()
	_opened.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_opened)
	var supports := StaticBody3D.new()
	supports.collision_layer = STOCK_LAYER
	supports.collision_mask = 0
	if _produce:
		_add_box(supports, Vector3(0.0, 0.747, 0.0), Vector3(1.64, 0.18, 2.5))
		for x in [-0.785, 0.785]:
			_add_box(supports, Vector3(x, 0.851, 0.0), Vector3(0.062, 0.129, 2.49))
		for z in [-1.214, -0.406, 0.406, 1.214]:
			_add_box(supports, Vector3(0.0, 0.851, z), Vector3(1.61, 0.132, 0.062))
	else:
		_add_box(supports, Vector3(0.0, 1.015, 0.0), Vector3(0.12, 2.03, 1.98))
		_add_box(supports, Vector3(0.0, 0.11, 0.0), Vector3(1.59, 0.22, 1.98))
		for height in [0.32, 0.77, 1.23, 1.68]:
			_add_box(supports, Vector3(0.0, height, 0.0), Vector3(1.59, 0.064, 1.98))
	add_child(supports)


func _rebuild_display() -> void:
	var surface := SurfaceTool.new()
	surface.append_from(_display.frame, 0, Transform3D.IDENTITY)
	for item in _stock:
		surface.append_from(item.mesh, 0, Transform3D(Basis.IDENTITY, item.at))
	surface.set_material(_display.frame.surface_get_material(0))
	_opened.mesh = surface.commit()


func _drop(item: Item, launch: Vector3) -> void:
	var loose := _spawn_item(item)
	launch.y = 1.7 if _produce else 0.52
	loose.linear_velocity = launch
	loose.angular_velocity = Vector3.UP.cross(launch) * 1.2


func _spawn_item(item: Item) -> RigidBody3D:
	var loose := RigidBody3D.new()
	loose.name = "LooseGrocery"
	loose.position = item.at
	loose.mass = 0.16 if _produce else 0.28
	loose.collision_layer = STOCK_LAYER
	loose.collision_mask = NpcWalker.WALK_MASK | STOCK_LAYER
	loose.continuous_cd = true
	var surface := PhysicsMaterial.new()
	surface.friction = 0.49
	surface.bounce = 0.23 if _produce else 0.06
	loose.physics_material_override = surface
	var mesh := MeshInstance3D.new()
	mesh.mesh = item.mesh
	loose.add_child(mesh)
	var bounds := item.mesh.get_aabb()
	if _produce:
		var shape := SphereShape3D.new()
		shape.radius = bounds.size.y * 0.48
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position = bounds.get_center()
		loose.add_child(collider)
	else:
		_add_box(loose, bounds.get_center(), bounds.size)
	add_child(loose, true)
	loose.add_collision_exception_with(self)
	return loose


static func _add_box(body: PhysicsBody3D, at: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = at
	body.add_child(collider)


static func _load_displays() -> void:
	var library := LIBRARY.instantiate()
	for id in [&"ShelfBay", &"ProduceBin"]:
		var display := Display.new()
		for part: MeshInstance3D in library.find_children(
			"%s*" % id, "MeshInstance3D", true, false
		):
			var paint := part.mesh.surface_get_material(0) as StandardMaterial3D
			paint.vertex_color_use_as_albedo = true
			if part.name.ends_with("Frame"):
				display.frame = part.mesh
			else:
				var item := Item.new()
				item.mesh = part.mesh
				item.at = part.position
				display.items.append(item)
		_displays[id] = display
	library.free()
