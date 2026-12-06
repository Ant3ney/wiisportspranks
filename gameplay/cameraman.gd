class_name Cameraman
extends CharacterBody3D

const WALK_SPEED := 4.0
const SPRINT_SPEED := 9.0
const ACCELERATION := 10.0
const DECELERATION := 18.0
const TURN_DECELERATION := 32.0
const LOOK_RADIANS_PER_PIXEL := 0.0024
const MAX_PITCH := deg_to_rad(85.0)
const BOB_OFFSET := Vector3(0.012, 0.035, 0.0)
const BOB_FADE_RATE := 5.0
const MIN_STRIDE_LENGTH := 4.0
const MAX_STRIDE_LENGTH := 6.0

var _bob_phase := 0.0
var _bob_strength := 0.0

@onready var camera: Camera3D = $Camera
@onready var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
@onready var _camera_rest_position := camera.position


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var look: Vector2 = event.screen_relative * (LOOK_RADIANS_PER_PIXEL * Profile.sensitivity)
		rotate_y(-look.x)
		camera.rotation.x = clampf(camera.rotation.x - look.y, -MAX_PITCH, MAX_PITCH)


func _physics_process(delta: float) -> void:
	var movement := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var direction := transform.basis * Vector3(movement.x, 0.0, movement.y)
	var speed := SPRINT_SPEED if Input.is_action_pressed("sprint") else WALK_SPEED
	var horizontal := _steer(Vector3(direction.x, 0.0, direction.z) * speed, delta)

	velocity.x = horizontal.x
	velocity.z = horizontal.z
	if not is_on_floor():
		velocity.y -= gravity * delta
	move_and_slide()
	_update_head_bob(delta)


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


func _update_head_bob(delta: float) -> void:
	var strength := 0.0
	if is_on_floor():
		var travel := get_position_delta()
		var distance := Vector2(travel.x, travel.z).length()
		strength = minf(distance / (SPRINT_SPEED * delta), 1.0)
		var stride_length := lerpf(MIN_STRIDE_LENGTH, MAX_STRIDE_LENGTH, strength)
		_bob_phase = fposmod(_bob_phase + TAU * distance / stride_length, TAU)

	_bob_strength = move_toward(_bob_strength, strength, BOB_FADE_RATE * delta)
	var offset := Vector3(sin(_bob_phase), sin(2.0 * _bob_phase), 0.0) * BOB_OFFSET
	camera.position = _camera_rest_position + offset * _bob_strength
