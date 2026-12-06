class_name WalkingBody
extends CharacterBody3D

signal contact_driven(body: Object, pressure: float, impact_speed: float)

const PUSH_LIMIT := 1.65
const PUSH_FRICTION := 7.5

var blocked_by_character := false
var _push_velocity := Vector3.ZERO


func step(motion: Vector3, slide := true, drive := Vector3.ZERO) -> Vector3:
	var start := global_position
	var hit := move_and_collide(motion)
	if hit:
		transfer_contact(hit, drive)
		if slide:
			var along := hit.get_remainder().slide(hit.get_normal())
			move_and_collide(Vector3(along.x, 0.0, along.z))
	return global_position - start


func transfer_contact(hit: KinematicCollision3D, drive: Vector3, incoming := Vector3.INF) -> void:
	if drive.is_zero_approx():
		return
	for index in hit.get_collision_count():
		var push := contact_pressure(hit, drive, index)
		if push.length_squared() < 0.28 * 0.28:
			continue
		var other := hit.get_collider(index)
		var pressure := push.length()
		var impact := (
			contact_pressure(hit, incoming, index).length() if incoming.is_finite() else pressure
		)
		if other is WalkingBody:
			contact_driven.emit(other, pressure, impact)
			blocked_by_character = true
			var away := push.normalized()
			var speed := minf(PUSH_LIMIT, pressure * 0.68)
			other._push_along(away, speed)
			_push_along(-away, speed * 0.22)
		elif other and other.has_method(&"receive_impact"):
			contact_driven.emit(other, pressure, impact)
			other.call(&"receive_impact", push, hit.get_position(index), self)


static func contact_pressure(hit: KinematicCollision3D, drive: Vector3, index := 0) -> Vector3:
	var normal := hit.get_normal(index)
	if absf(normal.y) > 0.55:
		return Vector3.ZERO
	var away := -Vector3(normal.x, 0.0, normal.z).normalized()
	return away * maxf(0.0, drive.dot(away))


func take_push(delta: float) -> Vector3:
	var motion := _push_velocity * delta
	_push_velocity = _push_velocity.move_toward(Vector3.ZERO, PUSH_FRICTION * delta)
	return motion


func _push_along(direction: Vector3, speed: float, limit := PUSH_LIMIT) -> void:
	var missing := maxf(0.0, speed - _push_velocity.dot(direction))
	_push_velocity = (_push_velocity + direction * missing).limit_length(limit)
