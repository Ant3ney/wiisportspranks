class_name FilmingFrame
extends RefCounted

const MAX_RANGE := 13.5
const SIGHT_MASK := NpcWalker.WORLD_LAYER | NpcWalker.CART_LAYER | NpcWalker.ACTOR_LAYER
const OPENING_AREA := Rect2(0.18, 0.09, 0.64, 0.83)
const RECORDING_AREA := Rect2(0.055, 0.055, 0.89, 0.89)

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


func person(head: Vector3, chest: Vector3, opening := false, body := RID()) -> bool:
	var area := OPENING_AREA if opening else RECORDING_AREA
	var head_visible := _within(head, area) and unobstructed(head, body)
	var chest_visible := _within(chest, area) and unobstructed(chest, body)
	return (head_visible and chest_visible) if opening else (head_visible or chest_visible)


func object(target: Vector3, body: RID) -> bool:
	return _within(target, RECORDING_AREA) and unobstructed(target, body)


func unobstructed(target: Vector3, ignore := RID()) -> bool:
	var exclude: Array[RID] = [_player]
	if ignore.is_valid():
		exclude.append(ignore)
	var ray := PhysicsRayQueryParameters3D.create(
		_camera.global_position, target, SIGHT_MASK, exclude
	)
	return _camera.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _within(target: Vector3, area: Rect2) -> bool:
	if (
		_camera.global_position.distance_squared_to(target) > MAX_RANGE * MAX_RANGE
		or _camera.is_position_behind(target)
	):
		return false
	var screen := _camera.get_viewport().get_visible_rect().size
	return area.has_point(_camera.unproject_position(target) / screen)
