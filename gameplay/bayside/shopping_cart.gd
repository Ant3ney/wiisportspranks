class_name BaysideShoppingCart
extends CharacterBody3D

const MODEL := preload("res://assets/bayside/rolling_cart.glb")
const ROLL := preload("res://assets/audio/bayside/cart_roll.ogg")
const CLANK := preload("res://assets/audio/bayside/cart_bump.ogg")
const WHEEL_RADIUS := 0.061
const DRAG := 2.65

var grip: Node3D
var shove_count := 0
var _wheels: Array[Node3D] = []
var _coast := Vector3.ZERO
var _roll: AudioStreamPlayer3D
var _clank: AudioStreamPlayer3D
var _collision_cooldown := 0.0


static func place(parent: Node3D, at: Vector3, heading: float) -> BaysideShoppingCart:
	var cart := BaysideShoppingCart.new()
	cart.position = at
	cart.rotation.y = heading
	parent.add_child(cart)
	return cart


func _ready() -> void:
	collision_layer = 2
	collision_mask = 3
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var model := MODEL.instantiate() as Node3D
	add_child(model)
	grip = model.find_child("Grip") as Node3D
	for index in 4:
		_wheels.append(model.find_child("Wheel%d" % index) as Node3D)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.55, 0.77, 1.035)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = 0.48
	add_child(collider)
	_roll = _sound(ROLL, -23.0)
	(_roll.stream as AudioStreamOggVorbis).loop = true
	_clank = _sound(CLANK, -12.0)


func behind(distance := 0.48) -> Vector3:
	var at := grip.global_position + global_basis.z * distance
	return Vector3(at.x, global_position.y, at.z)


func center() -> Vector3:
	return global_position + Vector3.UP * 0.72


func shove() -> void:
	_coast = -global_basis.z * 2.77
	shove_count += 1
	_clank.play()
	_collision_cooldown = 0.22


func rolling() -> bool:
	return _coast.length_squared() > 0.001


func coast(delta: float) -> void:
	_move(_coast * delta, delta)
	_coast = _coast.move_toward(Vector3.ZERO, DRAG * delta)


func tow(owner: Vector3, heading: float, delta: float) -> void:
	if rolling():
		coast(delta)
		return
	var yaw := lerp_angle(rotation.y, heading + PI, 1.0 - exp(-delta * 8.0))
	var test := global_transform
	test.basis = Basis(Vector3.UP, yaw)
	if not test_move(test, Vector3.ZERO):
		rotation.y = yaw
	var center_at := owner - transform.basis.z * 0.97
	var travel := (center_at - global_position).limit_length(delta * 1.85)
	_move(travel, delta)


func _move(travel: Vector3, delta: float) -> void:
	_collision_cooldown = maxf(0, _collision_cooldown - delta)
	var start := global_position
	if travel.length_squared() > 0.0000003:
		var impact := move_and_collide(travel)
		if impact and _coast.length_squared() > 0.35:
			_coast *= 0.12
			if _collision_cooldown <= 0.0 and global_position.distance_to(start) < travel.length():
				_clank.play()
				_collision_cooldown = 0.30
	var distance := global_basis.z.dot(global_position - start)
	for wheel in _wheels:
		wheel.rotation.x = fposmod(wheel.rotation.x + distance / WHEEL_RADIUS, TAU)
	var speed := global_position.distance_to(start) / maxf(delta, 0.001)
	if speed > 0.09:
		_roll.volume_db = lerpf(-29.0, -16.5, minf(speed / 2.5, 1.0))
		_roll.pitch_scale = clampf(0.72 + speed * 0.19, 0.78, 1.19)
		if not _roll.playing:
			_roll.play()
	elif _roll.playing:
		_roll.volume_db = move_toward(_roll.volume_db, -55.0, delta * 95.0)
		if _roll.volume_db <= -51.0:
			_roll.stop()


func _sound(stream: AudioStream, volume: float) -> AudioStreamPlayer3D:
	var audio := AudioStreamPlayer3D.new()
	audio.stream = stream
	audio.volume_db = volume
	audio.unit_size = 2.6
	audio.max_distance = 13.0
	audio.position.y = 0.28
	add_child(audio)
	return audio
