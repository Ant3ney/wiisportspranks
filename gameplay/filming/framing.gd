class_name FilmingFrame
extends RefCounted

const FOCUS_RANGE := 13.5
const SIGHT_MASK := NpcWalker.WORLD_LAYER | NpcWalker.CART_LAYER | NpcWalker.ACTOR_LAYER
const RECORDING_AREA := Rect2(0.055, 0.055, 0.89, 0.89)
const MIN_SUBJECT_SIZE := 0.008
const CLEAR_SUBJECT_SIZE := 0.026

var _camera: Camera3D
var _player: RID
var _last_aim: Vector3
var _turn_rate := 0.0


func _init(camera: Camera3D, player: RID) -> void:
	_camera = camera
	_player = player
	_last_aim = _camera.global_basis.z


func sample_motion(delta: float) -> void:
	var aim := _camera.global_basis.z
	var speed := aim.distance_to(_last_aim) / maxf(delta, 0.001)
	_turn_rate = lerpf(_turn_rate, speed, 1.0 - exp(-delta * 12.0))
	_last_aim = aim


func steady() -> bool:
	return _turn_rate < 0.80


func person_quality(head: Vector3, chest: Vector3, body: RID) -> float:
	var span := head.distance_to(chest)
	var head_quality := subject_quality(head, span, body)
	return maxf(head_quality, subject_quality(chest, span, body)) if head_quality < 1.0 else 1.0


func subject_quality(target: Vector3, width: float, body: RID) -> float:
	if _camera.is_position_behind(target):
		return 0.0
	var screen := _camera.get_viewport().get_visible_rect().size
	var point := _camera.unproject_position(target)
	if not RECORDING_AREA.has_point(point / screen):
		return 0.0
	var edge := _camera.unproject_position(target + _camera.global_basis.x * width)
	var size := point.distance_to(edge) / screen.y
	var quality := clampf(inverse_lerp(MIN_SUBJECT_SIZE, CLEAR_SUBJECT_SIZE, size), 0.0, 1.0)
	return quality if quality > 0.0 and unobstructed(target, body) else 0.0


func focus_offset(target: Vector3, fraction: float, body: RID) -> float:
	if (
		_camera.global_position.distance_squared_to(target) > FOCUS_RANGE * FOCUS_RANGE
		or _camera.is_position_behind(target)
	):
		return INF
	var area := Rect2(Vector2.ONE * (1.0 - fraction) * 0.5, Vector2.ONE * fraction)
	var screen := _camera.get_viewport().get_visible_rect().size
	var point := _camera.unproject_position(target) / screen
	if not area.has_point(point) or not unobstructed(target, body):
		return INF
	return (point - Vector2(0.5, 0.5)).length_squared()


func unobstructed(target: Vector3, ignore := RID()) -> bool:
	var exclude: Array[RID] = [_player]
	if ignore.is_valid():
		exclude.append(ignore)
	var ray := PhysicsRayQueryParameters3D.create(
		_camera.global_position, target, SIGHT_MASK, exclude
	)
	return _camera.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
