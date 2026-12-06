class_name BaysideAuthorityRoutes
extends RefCounted

const CELL := 0.52
const FLOOR_AREA := Rect2(Vector2(143.0, -162.0), Vector2(80.0, 52.0))
const NO_CELL := Vector2i(-1, -1)
const WALK_RADIUS := 0.36
const CART_HALF_SIZE := (
	Vector2(BaysideShoppingCart.BODY_SIZE.x, BaysideShoppingCart.BODY_SIZE.z) * 0.5
)

var _grid := AStarGrid2D.new()
var _built := false


func route(
	space: PhysicsDirectSpaceState3D,
	doors: Array[BaysideDoor],
	from: Vector3,
	to: Vector3,
	carts: Array[BaysideShoppingCart] = []
) -> PackedVector3Array:
	if not _built:
		_build(space, doors)
	var occupied := _add_carts(carts)
	var marks := _route_cells(from, to)
	for cell in occupied:
		_grid.set_point_solid(cell, false)
	return marks


func _route_cells(from: Vector3, to: Vector3) -> PackedVector3Array:
	var start := _open_cell(from)
	var finish := _open_cell(to)
	if start == NO_CELL or finish == NO_CELL:
		return PackedVector3Array()
	var cells := _grid.get_id_path(start, finish)
	var marks := PackedVector3Array()
	var previous := Vector2i.ZERO
	for i in range(1, cells.size()):
		var direction := cells[i] - cells[i - 1]
		if i > 1 and direction != previous:
			marks.append(_point(cells[i - 1]))
		previous = direction
	if not cells.is_empty():
		marks.append(_point(cells[-1]))
	return marks


func _add_carts(carts: Array[BaysideShoppingCart]) -> Array[Vector2i]:
	var occupied: Array[Vector2i] = []
	for cart in carts:
		var center := _cell_at(cart.position)
		var bounds := Rect2i(center - Vector2i(3, 3), Vector2i(7, 7)).intersection(_grid.region)
		for x in range(bounds.position.x, bounds.end.x):
			for y in range(bounds.position.y, bounds.end.y):
				var cell := Vector2i(x, y)
				if _grid.is_point_solid(cell):
					continue
				var local := cart.to_local(_point(cell))
				var outside := (Vector2(local.x, local.z).abs() - CART_HALF_SIZE).max(Vector2.ZERO)
				if outside.length_squared() < WALK_RADIUS * WALK_RADIUS:
					_grid.set_point_solid(cell)
					occupied.append(cell)
	return occupied


func _build(space: PhysicsDirectSpaceState3D, doors: Array[BaysideDoor]) -> void:
	_grid.region = Rect2i(Vector2i.ZERO, Vector2i((FLOOR_AREA.size / CELL).ceil()))
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	var capsule := CapsuleShape3D.new()
	capsule.radius = WALK_RADIUS
	capsule.height = 1.56
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = NpcWalker.WORLD_LAYER
	var panels: Array[RID] = []
	for door in doors:
		for child in door.get_children():
			if child is PhysicsBody3D:
				panels.append(child.get_rid())
	query.exclude = panels
	for x in _grid.region.size.x:
		for y in _grid.region.size.y:
			var cell := Vector2i(x, y)
			query.transform = Transform3D(Basis.IDENTITY, _point(cell) + Vector3.UP * 0.84)
			if not space.intersect_shape(query, 1).is_empty():
				_grid.set_point_solid(cell)
	_built = true


func _open_cell(at: Vector3) -> Vector2i:
	var cell := _cell_at(at)
	var best := INF
	var nearest := NO_CELL
	for x in range(cell.x - 4, cell.x + 5):
		for y in range(cell.y - 4, cell.y + 5):
			var candidate := Vector2i(x, y)
			if not _grid.region.has_point(candidate) or _grid.is_point_solid(candidate):
				continue
			var distance := _point(candidate).distance_squared_to(at)
			if distance < best:
				best = distance
				nearest = candidate
	return nearest


static func _cell_at(at: Vector3) -> Vector2i:
	return Vector2i(((Vector2(at.x, at.z) - FLOOR_AREA.position) / CELL).round())


static func _point(cell: Vector2i) -> Vector3:
	var at := FLOOR_AREA.position + Vector2(cell) * CELL
	return Vector3(at.x, BaysideMeshes.FLOOR, at.y)
