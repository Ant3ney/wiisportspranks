class_name NpcWalker
extends CharacterBody3D

const WORLD_LAYER := 1
const PLAYER_LAYER := 2
const ACTOR_LAYER := 4
const CART_LAYER := 8
const WALK_MASK := WORLD_LAYER | PLAYER_LAYER | ACTOR_LAYER | CART_LAYER

const FOOT_CLEARANCE := 0.035
const ROUTE_CELL := 0.40
const ROUTE_PADDING := Vector2i(6, 6)


static func capsule(radius: float, height: float) -> CollisionShape3D:
	var shape := CapsuleShape3D.new()
	shape.radius = radius
	shape.height = height
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = height * 0.5 + FOOT_CLEARANCE
	return collision


func configure_body(radius: float, height: float) -> void:
	motion_mode = MOTION_MODE_FLOATING
	collision_layer = ACTOR_LAYER
	collision_mask = WALK_MASK
	add_child(capsule(radius, height))


func step(motion: Vector3, slide := true) -> Vector3:
	var start := global_position
	var hit := move_and_collide(motion)
	if hit and slide:
		var along := hit.get_remainder().slide(hit.get_normal())
		move_and_collide(Vector3(along.x, 0.0, along.z))
	return global_position - start


func detour_to(goal: Vector3, companion: PhysicsBody3D = null) -> Vector3:
	var offset := goal - global_position
	var planar := Vector2(offset.x, offset.z).limit_length(12.0)
	var finish := Vector2i((planar / ROUTE_CELL).round())
	var minimum := finish.min(Vector2i.ZERO) - ROUTE_PADDING
	var maximum := finish.max(Vector2i.ZERO) + ROUTE_PADDING + Vector2i.ONE
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(minimum, maximum - minimum)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for x in range(minimum.x, maximum.x):
		for z in range(minimum.y, maximum.y):
			var cell := Vector2i(x, z)
			if cell == Vector2i.ZERO:
				continue
			var offset_at_cell := _cell_offset(cell)
			grid.set_point_solid(
				cell,
				(
					not _fits_at_offset(self, offset_at_cell)
					or (companion != null and not _fits_at_offset(companion, offset_at_cell))
				)
			)
	var path := grid.get_id_path(Vector2i.ZERO, finish, true)
	var detour := global_position
	for index in range(1, path.size()):
		var motion := _cell_offset(path[index])
		if (
			test_move(global_transform, motion)
			or (companion != null and companion.test_move(companion.global_transform, motion))
		):
			break
		detour = global_position + motion
	return detour


static func _fits_at_offset(body: PhysicsBody3D, offset: Vector3) -> bool:
	var probe := body.global_transform
	probe.origin += offset
	return not body.test_move(probe, Vector3.ZERO, null, 0.012, true)


static func _cell_offset(cell: Vector2i) -> Vector3:
	return Vector3(cell.x, 0.0, cell.y) * ROUTE_CELL
