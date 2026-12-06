class_name CameramanHands
extends RefCounted

enum Action { GRAB, PULL, THROW }

const REACH := 2.25
const BREAK_REACH := 3.05
const CARRY_DISTANCE := 1.15
const THROW_SPEED := 8.4
const SHOVE_SPEED := 3.05
const PULL_INTERVAL := 1.3

var _player: Cameraman
var _held: PhysicsBody3D
var _hold_distance := 0.0
var _touch := Vector3.ZERO
var _pull_time := 0.0
var _pull_distance := 0.0
var _last_position := Vector3.ZERO
var _grab_requested := false
var _throw_requested := false
var _source_shelf: BaysideShelf


func _init(player: Cameraman) -> void:
	_player = player


func held() -> PhysicsBody3D:
	return _held if is_instance_valid(_held) else null


func request_grab() -> void:
	_grab_requested = true


func request_throw() -> void:
	_throw_requested = true


func advance(delta: float) -> void:
	var grab := _grab_requested
	var toss := _throw_requested
	_grab_requested = false
	_throw_requested = false
	if not Input.is_action_pressed(&"grab"):
		release()
		return
	if grab:
		_acquire()
	if not held():
		return
	var camera := _player.camera
	var at := _held.to_global(_touch)
	if camera.global_position.distance_squared_to(at) > BREAK_REACH * BREAK_REACH:
		release()
		return
	var obstacle: Object = _ray(camera.global_position, at, NpcWalker.WORLD_LAYER).get("collider")
	if obstacle and obstacle != _source_shelf:
		release()
		return
	if toss:
		_throw()
		return
	if not obstacle:
		_source_shelf = null
	if _held is RigidBody3D:
		_carry(_held)
		return
	_pull_grounded(delta)


func release() -> void:
	var body := held()
	_held = null
	_grab_requested = false
	_throw_requested = false
	_source_shelf = null
	if body is RigidBody3D:
		_player.remove_collision_exception_with(body)
		body.remove_collision_exception_with(_player)
	elif body is BaysideShoppingCart:
		body.release_hold(_player)


func _acquire() -> void:
	if held():
		return
	var camera := _player.camera
	var at := camera.global_position
	var forward := -camera.global_basis.z
	var hit := _ray(at, at + forward * REACH, NpcWalker.WALK_MASK | BaysideShelf.STOCK_LAYER)
	var body := hit.get("collider") as PhysicsBody3D
	if body is BaysideShelf:
		_source_shelf = body
		body = body.take_item(hit["position"], at + forward * REACH)
	if body is RigidBody3D and not body.freeze:
		body.add_collision_exception_with(_player)
		_player.add_collision_exception_with(body)
		body.sleeping = false
		_touch = Vector3.ZERO
	elif body is BaysideShoppingCart or body is NpcWalker:
		if body is BaysideShoppingCart and not body.begin_hold(_player):
			return
		_touch = body.to_local(hit["position"])
		var distance := _flat(body.global_position - _player.global_position).length()
		_hold_distance = clampf(distance - 0.13, 0.98, 1.55)
	else:
		return
	_held = body
	_pull_time = 0.0
	_pull_distance = 0.0
	_last_position = body.global_position
	_player.hand_contact.emit(body, Action.GRAB)


func _carry(body: RigidBody3D) -> void:
	var camera := _player.camera
	var goal := camera.to_global(Vector3(0.23, -0.20, -CARRY_DISTANCE))
	var correction := (goal - body.global_position) * 15.0 - body.linear_velocity * 5.8
	var compensate := Vector3.UP * _player.gravity * body.gravity_scale
	body.apply_central_force((correction.limit_length(51.0) + compensate) * body.mass)


func _pull_grounded(delta: float) -> void:
	var body := _held
	var ahead := _player.global_position - _player.global_basis.z * _hold_distance
	var pull := _flat(ahead - body.global_position) * 3.4
	if body is BaysideShoppingCart:
		if not body.held_by(_player):
			release()
			return
		body.pull_by_hand(pull.limit_length(2.2), delta, _player)
	elif body is NpcWalker:
		body._push_along(pull.normalized(), minf(pull.length(), 1.18))
	_pull_time += delta
	_pull_distance += _flat(body.global_position - _last_position).length()
	_last_position = body.global_position
	if _pull_time >= PULL_INTERVAL and _pull_distance >= 0.39:
		_pull_time = 0.0
		_pull_distance = 0.0
		_player.hand_contact.emit(body, Action.PULL)


func _throw() -> void:
	var body := _held
	release()
	var away := -_player.global_basis.z
	if body is RigidBody3D:
		var camera := _player.camera
		var velocity := -camera.global_basis.z * THROW_SPEED + Vector3.UP * 0.65
		body.continuous_cd = true
		body.linear_velocity = velocity + _player.velocity.limit_length(2.0) * 0.38
		body.angular_velocity = camera.global_basis.x * 4.5
	elif body is BaysideShoppingCart:
		body.receive_impact(away * 4.55, body.center(), _player)
	elif body is NpcWalker:
		body._push_along(away, SHOVE_SPEED, SHOVE_SPEED)
	_player.hand_contact.emit(body, Action.THROW)


func _ray(from: Vector3, to: Vector3, mask: int) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, mask, [_player.get_rid()])
	return _player.get_world_3d().direct_space_state.intersect_ray(query)


static func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)
