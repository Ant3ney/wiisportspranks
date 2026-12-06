class_name Cameraman
extends WalkingBody

signal hand_contact(body: PhysicsBody3D, action: CameramanHands.Action)

const WALK_SPEED := 4.0
const SPRINT_SPEED := 9.0
const CROUCH_SPEED := 2.0
const ACCELERATION := 10.0
const DECELERATION := 18.0
const TURN_DECELERATION := 32.0
const AIR_CONTROL := 0.35
const JUMP_SPEED := 4.0
const CROUCH_HEIGHT := 1.05
const CROUCH_RATE := 5.0
const CLAMBER_MIN_RISE := 0.30
const CLAMBER_MAX_RISE := 1.35
const CLAMBER_REACH := 0.50
const CLAMBER_CLEARANCE := 0.04
const CLAMBER_SPEED := 4.8

const LOOK_RADIANS_PER_PIXEL := 0.0024
const MAX_PITCH := deg_to_rad(85.0)
const ZOOM_FOV_STEP := 0.10
const STANDARD_ZOOM_STEPS := 5
const TELEPHOTO_ZOOM_STEPS := 10
const TELEPHOTO_MAGNIFICATION := 10.0
const ZOOM_OUT_STEPS := 2
const ZOOM_RATE := 8.0
const BOB_OFFSET := Vector3(0.013, 0.041, 0.0)
const BOB_FADE_RATE := 5.0
const MIN_STRIDE_LENGTH := 4.0
const MAX_STRIDE_LENGTH := 6.0

var _jump_requested := false
var _clambering := false
var _clamber_target := Vector3.ZERO
var _zoom_base_fov := 0.0
var _zoom_steps := 0
var _zoom_position := 0.0
var _bob_phase := 0.0
var _bob_strength := 0.0
var _movement_locked := false
var _ending := false
var _drop_camera := false
var _fade := 0.0

@onready var camera: Camera3D = $CameraRig/Camera
@onready var listener: AudioListener3D = $CameraRig/Camera/RecordingListener
@onready var movement_audio: CameramanAudio = $MovementAudio
@onready var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
@onready var _collider: CollisionShape3D = $CollisionShape3D
@onready var _capsule: CapsuleShape3D = _collider.shape
@onready var _standing_height := _capsule.height
@onready var _camera_rest_position := camera.position
@onready var _effects: CameramanEffects = $CameraEffects
@onready var _ending_shade: ColorRect = $CameraEffects/EndingShade
@onready var hands := CameramanHands.new(self)


func _ready() -> void:
	listener.make_current()


func _unhandled_input(event: InputEvent) -> void:
	if _ending or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseMotion:
		var sensitivity := Profile.sensitivity
		if camera.fov < _zoom_base_fov:
			sensitivity *= _half_fov_tangent(camera.fov) / _half_fov_tangent(_zoom_base_fov)
		var look: Vector2 = event.screen_relative * (LOOK_RADIANS_PER_PIXEL * sensitivity)
		rotate_y(-look.x)
		camera.rotation.x = clampf(camera.rotation.x - look.y, -MAX_PITCH, MAX_PITCH)
	elif event.is_action_pressed("jump"):
		_jump_requested = true
	elif event.is_action_pressed("zoom_in"):
		_adjust_zoom(1)
	elif event.is_action_pressed("zoom_out"):
		_adjust_zoom(-1)
	elif event.is_action_pressed(&"grab"):
		hands.request_grab()
	elif event.is_action_pressed(&"throw_held"):
		hands.request_throw()


func _physics_process(delta: float) -> void:
	var travel := Vector3.ZERO
	if _movement_locked:
		velocity = Vector3.ZERO
	elif _clambering:
		_advance_clamber(delta)
	else:
		travel = _move_player(delta)
	_jump_requested = false
	var distance := Vector2(travel.x, travel.z).length()
	var ground_speed := distance / delta
	var sprint_effort := 0.0
	if Input.is_action_pressed("sprint"):
		sprint_effort = smoothstep(WALK_SPEED, SPRINT_SPEED, ground_speed)
	movement_audio.advance(delta, ground_speed, is_on_floor(), sprint_effort)
	_update_camera(delta, distance)
	if _movement_locked or _clambering or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		hands.release()
	else:
		hands.advance(delta)


func _notification(what: int) -> void:
	if (
		hands
		and (
			what
			in [NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_EXIT_TREE]
		)
	):
		hands.release()


func react_to_impact(source: Vector3, kind: CameramanEffects.Hit) -> void:
	var away := global_position - source
	away.y = 0.0
	var force := 1.20 if kind == CameramanEffects.Hit.SHOVE else 1.65
	_push_along(away.normalized(), force)
	_effects.react_to_hit(source, kind)


func end_recording(drop_camera: bool) -> void:
	lock_movement()
	_ending = true
	_drop_camera = drop_camera
	_ending_shade.show()


func lock_movement() -> void:
	_movement_locked = true
	_clambering = false
	velocity = Vector3.ZERO
	hands.release()


func _move_player(delta: float) -> Vector3:
	var start := global_position
	var shove := take_push(delta)
	if not shove.is_zero_approx():
		step(shove)
	_update_crouch(delta)
	var grounded := is_on_floor()
	var crouched := not is_equal_approx(_capsule.height, _standing_height)
	var movement := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var direction := transform.basis * Vector3(movement.x, 0.0, movement.y)
	direction.y = 0.0
	if _jump_requested and grounded and not crouched:
		if _try_clamber(direction):
			return Vector3.ZERO
		velocity.y = JUMP_SPEED
		movement_audio.jump()
	elif not grounded:
		velocity.y -= gravity * delta

	var speed := SPRINT_SPEED if Input.is_action_pressed("sprint") else WALK_SPEED
	if crouched:
		speed = CROUCH_SPEED
	var horizontal := _steer(direction * speed, delta if grounded else delta * AIR_CONTROL)

	velocity.x = horizontal.x
	velocity.z = horizontal.z
	move_and_slide()
	for index in get_slide_collision_count():
		transfer_contact(get_slide_collision(index), direction * speed, horizontal)
	return global_position - start if is_on_floor() else Vector3.ZERO


func _steer(target: Vector3, delta: float) -> Vector3:
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	if target.is_zero_approx():
		return horizontal.move_toward(Vector3.ZERO, DECELERATION * delta)

	var aligned := horizontal.project(target)
	var lateral := (horizontal - aligned).move_toward(Vector3.ZERO, TURN_DECELERATION * delta)
	if aligned.dot(target) < 0.0:
		return aligned.move_toward(Vector3.ZERO, DECELERATION * delta) + lateral
	var rate := ACCELERATION if aligned.length_squared() < target.length_squared() else DECELERATION
	return (aligned + lateral).move_toward(target, rate * delta)


func _update_crouch(delta: float) -> void:
	var crouch := Input.is_action_pressed("crouch")
	if not crouch and not is_equal_approx(_capsule.height, _standing_height):
		# Sweeping the shorter capsule upward covers the volume added by standing.
		var extension := Vector3.UP * (_standing_height - _capsule.height)
		crouch = test_move(global_transform, extension, null, safe_margin)
	var target := CROUCH_HEIGHT if crouch else _standing_height
	var height := move_toward(_capsule.height, target, CROUCH_RATE * delta)
	if not is_equal_approx(height, _capsule.height):
		_capsule.height = height
		_collider.position.y = height * 0.5


func _try_clamber(direction: Vector3) -> bool:
	if direction.is_zero_approx():
		return false

	var heading := direction.normalized()
	var feet := global_position
	var face_start := feet + Vector3.UP * CLAMBER_MIN_RISE
	var face := _ledge_ray(face_start, face_start + heading * (_capsule.radius + CLAMBER_REACH))
	if not face.get("collider") is StaticBody3D:
		return false
	var face_normal: Vector3 = face["normal"]
	if face_normal.dot(heading) > -0.35:
		return false

	var landing: Vector3 = face["position"]
	landing.y = feet.y
	landing += heading * (_capsule.radius + CLAMBER_CLEARANCE)
	var top := _ledge_ray(
		landing + Vector3.UP * (CLAMBER_MAX_RISE + CLAMBER_CLEARANCE),
		landing + Vector3.UP * CLAMBER_MIN_RISE
	)
	if not top.get("collider") is StaticBody3D:
		return false
	var top_normal: Vector3 = top["normal"]
	var top_position: Vector3 = top["position"]
	var rise := top_position.y - feet.y
	if rise > CLAMBER_MAX_RISE or top_normal.y < cos(floor_max_angle):
		return false

	var lift := Vector3.UP * (rise + CLAMBER_CLEARANCE)
	if (
		test_move(global_transform, lift, null, safe_margin)
		or test_move(global_transform.translated(lift), landing - feet, null, safe_margin)
	):
		return false
	_clamber_target = landing + lift
	_clambering = true
	velocity = Vector3.ZERO
	return true


func _ledge_ray(start: Vector3, finish: Vector3) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(start, finish, NpcWalker.WORLD_LAYER, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray)


func _advance_clamber(delta: float) -> void:
	var remaining := _clamber_target - global_position
	var lifting := remaining.y > safe_margin
	var motion := Vector3.UP * remaining.y if lifting else Vector3(remaining.x, 0.0, remaining.z)
	var heading := motion.normalized()
	var distance := motion.length()
	var step := minf(distance, CLAMBER_SPEED * delta)
	velocity = heading * (step / delta)
	move_and_slide()
	# The capsule can brush the ledge face while still moving upward.
	var blocked := get_position_delta().dot(heading) < step - safe_margin
	if blocked or (not lifting and step == distance):
		_clambering = false
		velocity = Vector3.ZERO


func _adjust_zoom(step: int) -> void:
	if _zoom_base_fov == 0.0:
		_zoom_base_fov = camera.fov
	_zoom_steps = clampi(
		_zoom_steps + step, -ZOOM_OUT_STEPS, STANDARD_ZOOM_STEPS + TELEPHOTO_ZOOM_STEPS
	)


func _update_zoom(delta: float) -> float:
	var remaining := absf(_zoom_steps - _zoom_position)
	if remaining == 0.0:
		return 0.0
	_zoom_position = move_toward(
		_zoom_position, _zoom_steps, maxf(1.0, remaining) * ZOOM_RATE * delta
	)

	var standard := minf(_zoom_position, STANDARD_ZOOM_STEPS)
	var fov := _zoom_base_fov * (1.0 - standard * ZOOM_FOV_STEP)
	var telephoto := (_zoom_position - standard) / TELEPHOTO_ZOOM_STEPS
	var magnification := pow(TELEPHOTO_MAGNIFICATION, telephoto)
	camera.fov = rad_to_deg(2.0 * atan(_half_fov_tangent(fov) / magnification))

	return _zoom_steps - _zoom_position


func _half_fov_tangent(fov: float) -> float:
	return tan(deg_to_rad(fov * 0.5))


func _update_camera(delta: float, distance: float) -> void:
	var strength := minf(distance / (SPRINT_SPEED * delta), 1.0)
	var stride_length := lerpf(MIN_STRIDE_LENGTH, MAX_STRIDE_LENGTH, strength)
	_bob_phase = fposmod(_bob_phase + TAU * distance / stride_length, TAU)

	_bob_strength = move_toward(_bob_strength, strength, BOB_FADE_RATE * delta)
	var offset := Vector3(sin(_bob_phase), sin(2.0 * _bob_phase), 0.0) * BOB_OFFSET
	var crouch_offset := Vector3.UP * (_capsule.height - _standing_height)
	camera.position = _camera_rest_position + crouch_offset + offset * _bob_strength
	var zoom_remaining := 0.0
	var drop_roll := 0.0
	if _ending:
		_fade = move_toward(_fade, 1.0, delta * 1.5)
		_ending_shade.color.a = smoothstep(0.22, 1.0, _fade)
		if _drop_camera:
			camera.position.y -= _fade * 0.60
			drop_roll = _fade * 0.75
	else:
		zoom_remaining = _update_zoom(delta)
	_effects.advance(delta, zoom_remaining, drop_roll)
