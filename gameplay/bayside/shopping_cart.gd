class_name BaysideShoppingCart
extends CharacterBody3D

const MODEL := preload("res://assets/bayside/rolling_cart.glb")
const ROLL := preload("res://assets/audio/bayside/cart_roll.ogg")
const PAVER_ROLL := preload("res://assets/audio/bayside/cart_roll_plaza.ogg")
const CLANK := preload("res://assets/audio/bayside/cart_bump.ogg")
const WHEEL_RADIUS := 0.061
const BODY_SIZE := Vector3(0.55, 0.77, 1.035)
const DRAG := 2.65
const SPIN_DRAG := 5.0

var grip: Node3D
var shove_count := 0
var _wheels: Array[Node3D] = []
var _coast := Vector3.ZERO
var _spin := 0.0
var _last_move := -1
var _roll: AudioStreamPlayer3D
var _tile_roll: AudioStreamOggVorbis
var _paver_roll: AudioStreamOggVorbis
var _clank: AudioStreamPlayer3D
var _collision_cooldown := 0.0
var _driver: PhysicsBody3D
var _holder: PhysicsBody3D
var _impact_source: PhysicsBody3D


static func place(parent: Node3D, at: Vector3, heading: float) -> BaysideShoppingCart:
	var cart := BaysideShoppingCart.new()
	cart.position = at
	cart.rotation.y = heading
	parent.add_child(cart)
	return cart


func _ready() -> void:
	collision_layer = NpcWalker.CART_LAYER
	collision_mask = NpcWalker.WALK_MASK
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var model := MODEL.instantiate() as Node3D
	add_child(model)
	grip = model.find_child("Grip") as Node3D
	for index in 4:
		_wheels.append(model.find_child("Wheel%d" % index) as Node3D)
	var shape := BoxShape3D.new()
	shape.size = BODY_SIZE
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = 0.48
	add_child(collider)
	_tile_roll = ROLL.duplicate() as AudioStreamOggVorbis
	_paver_roll = PAVER_ROLL.duplicate() as AudioStreamOggVorbis
	_tile_roll.loop = true
	_paver_roll.loop = true
	_roll = _sound(_tile_roll, -80.0)
	_roll.name = "RollingCasters"
	_roll.unit_size = 4.1
	_roll.max_distance = 21.0
	_clank = _sound(CLANK, -12.0)


func behind(distance := 0.48) -> Vector3:
	var at := grip.global_position + global_basis.z * distance
	return Vector3(at.x, global_position.y, at.z)


func center() -> Vector3:
	return global_position + Vector3.UP * 0.72


func hands_on_handle(palms: Array[Vector3]) -> bool:
	var left := grip.to_global(Vector3(-0.17, 0.04, 0.025))
	var right := grip.to_global(Vector3(0.17, 0.04, 0.025))
	for hand in palms:
		if minf(hand.distance_to(left), hand.distance_to(right)) >= 0.131:
			return false
	return true


func roll_toward(at: Vector3, actor: PhysicsBody3D, delta: float) -> Vector3:
	return move_with(actor, (at - global_position).limit_length(delta * 1.21), delta)


func shove(instigator: PhysicsBody3D = null) -> void:
	_holder = null
	_impact_source = instigator
	_coast = -global_basis.z * 2.77
	_spin = 0.0
	shove_count += 1
	_clank.play()
	_collision_cooldown = 0.22


func rolling() -> bool:
	return _coast.length_squared() > 0.001 or absf(_spin) > 0.02


func held_by(actor: PhysicsBody3D) -> bool:
	return _holder == actor


func under_hand() -> bool:
	return is_instance_valid(_holder)


func begin_hold(actor: PhysicsBody3D) -> bool:
	if under_hand():
		return false
	set_driver(null)
	_holder = actor
	_coast = Vector3.ZERO
	_spin = 0.0
	return true


func release_hold(actor: PhysicsBody3D) -> void:
	if held_by(actor):
		_holder = null


func pull_by_hand(speed: Vector3, delta: float, actor: PhysicsBody3D) -> void:
	_move(speed * delta, delta, actor)


func receive_impact(push: Vector3, contact: Vector3, instigator: PhysicsBody3D = null) -> void:
	var speed := push.length()
	if speed < 0.43:
		return
	if _collision_cooldown <= 0.0 and speed > 0.95:
		_clank.pitch_scale = clampf(0.92 + speed * 0.045, 0.95, 1.12)
		_clank.play()
		_collision_cooldown = 0.29
	if is_instance_valid(_driver) or under_hand():
		return
	var direction := push / speed
	var wanted := minf(speed * 0.56, 2.45)
	var change := maxf(0.0, wanted - _coast.dot(direction))
	_coast = (_coast + direction * change).limit_length(2.85)
	if change > 0.05:
		_impact_source = instigator
	var torque := (contact - global_position).cross(push).y * 1.15
	_spin = lerpf(_spin, clampf(torque, -2.15, 2.15), 0.67)


func _physics_process(delta: float) -> void:
	if under_hand() or _last_move == Engine.get_physics_frames():
		return
	if not (rolling() or _roll.playing or _collision_cooldown > 0.0):
		return
	var instigator := _impact_source if is_instance_valid(_impact_source) else null
	_move(_coast * delta, delta, instigator)
	_coast = _coast.move_toward(Vector3.ZERO, DRAG * delta)
	if absf(_spin) > 0.02:
		var proposed := global_transform.rotated_local(Vector3.UP, _spin * delta)
		if not test_move(proposed, Vector3.ZERO, null, 0.003, true):
			global_transform = proposed
	_spin = move_toward(_spin, 0.0, delta * SPIN_DRAG)


func set_driver(actor: PhysicsBody3D) -> void:
	if _driver == actor or (actor and under_hand()):
		return
	if is_instance_valid(_driver):
		remove_collision_exception_with(_driver)
		_driver.remove_collision_exception_with(self)
	_driver = actor
	if _driver:
		_coast = Vector3.ZERO
		_spin = 0.0
		_impact_source = null
		# The pair advances by the same distance. The cart keeps colliding with everyone else.
		add_collision_exception_with(_driver)
		_driver.add_collision_exception_with(self)


func is_driven_by(actor: PhysicsBody3D) -> bool:
	return _driver == actor


func steer_around(owner: Vector3, motion: Vector3, delta: float) -> void:
	if motion.length_squared() < 0.000001:
		return
	var desired := motion.normalized()
	if -global_basis.z.dot(desired) < 0.0:
		desired = -desired
	var current_yaw := global_rotation.y
	var goal := atan2(-desired.x, -desired.z)
	var turn := clampf(angle_difference(current_yaw, goal), -2.65 * delta, 2.65 * delta)
	var pivot := Basis(Vector3.UP, turn)
	var proposed := Transform3D(pivot * global_basis, owner + pivot * (global_position - owner))
	if not test_move(proposed, Vector3.ZERO, null, 0.005, true):
		global_transform = proposed


func move_with(
	actor: PhysicsBody3D, travel: Vector3, delta: float, drive := Vector3.ZERO
) -> Vector3:
	if under_hand():
		return Vector3.ZERO
	var start := global_position
	var actor_hit := actor.move_and_collide(travel, true)
	if actor_hit:
		if actor is WalkingBody:
			actor.transfer_contact(actor_hit, drive)
		var direction := travel.normalized()
		travel = direction * clampf(actor_hit.get_travel().dot(direction), 0.0, travel.length())
	_move(travel, delta, actor)
	return global_position - start


func _move(travel: Vector3, delta: float, instigator: PhysicsBody3D) -> void:
	_last_move = Engine.get_physics_frames()
	_collision_cooldown = maxf(0, _collision_cooldown - delta)
	var start := global_position
	if travel.length_squared() > 0.0000003:
		var impact := move_and_collide(travel)
		if impact:
			_collide(impact, travel / delta, instigator)
	var moved := global_position - start
	if moved.length_squared() > 0.0000003:
		var local := global_basis.inverse() * moved
		var caster := wrapf(atan2(local.x, local.z) + PI * 0.5, 0.0, PI) - PI * 0.5
		for wheel in _wheels:
			wheel.rotation.y = lerp_angle(wheel.rotation.y, caster, delta * 12.0)
			var distance := local.dot(Vector3(sin(wheel.rotation.y), 0.0, cos(wheel.rotation.y)))
			wheel.rotation.x = fposmod(wheel.rotation.x + distance / WHEEL_RADIUS, TAU)
	var speed := moved.length() / maxf(delta, 0.001)
	if speed > 0.09:
		var surface := (
			_tile_roll if BaysideSupermarket.on_store_tile(global_position) else _paver_roll
		)
		if _roll.stream != surface:
			_roll.stream = surface
		_roll.volume_db = lerpf(-21.0, -9.5, minf(speed / 2.5, 1.0))
		_roll.pitch_scale = clampf(0.72 + speed * 0.19, 0.78, 1.19)
		if not _roll.playing:
			_roll.play(fposmod(global_position.x + global_position.z * 0.41, surface.get_length()))
	elif _roll.playing:
		_roll.volume_db = move_toward(_roll.volume_db, -55.0, delta * 95.0)
		if _roll.volume_db <= -51.0:
			_roll.stop()


func _collide(hit: KinematicCollision3D, drive: Vector3, instigator: PhysicsBody3D) -> void:
	var push := WalkingBody.contact_pressure(hit, drive)
	var body := hit.get_collider()
	if body and body.has_method(&"receive_impact"):
		body.call(&"receive_impact", push * 1.45, hit.get_position(), instigator)
	elif body is WalkingBody and _coast.length_squared() > 0.35:
		body._push_along(push.normalized(), minf(push.length() * 0.40, 0.72))
	if not push.is_zero_approx() and rolling():
		var axis := push.normalized()
		_coast = _coast.slide(axis) * 0.57 - _coast.project(axis) * 0.06
	elif rolling():
		_coast *= 0.12
	if _collision_cooldown <= 0.0 and push.length_squared() > 0.58:
		_clank.play()
		_collision_cooldown = 0.30


func _sound(stream: AudioStream, volume: float) -> AudioStreamPlayer3D:
	var audio := AudioStreamPlayer3D.new()
	audio.stream = stream
	audio.volume_db = volume
	audio.unit_size = 2.6
	audio.max_distance = 13.0
	audio.position.y = 0.28
	add_child(audio)
	audio.tree_exiting.connect(audio.stop)
	return audio
