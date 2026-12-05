class_name Cameraman
extends CharacterBody3D

const WALK_SPEED := 4.0
const SPRINT_SPEED := 7.0
const ACCELERATION := 24.0
const LOOK_RADIANS_PER_PIXEL := 0.0024
const MAX_PITCH := deg_to_rad(85.0)

@onready var camera: Camera3D = $Camera
@onready var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var look: Vector2 = event.screen_relative * (LOOK_RADIANS_PER_PIXEL * Profile.sensitivity)
		rotate_y(-look.x)
		camera.rotation.x = clampf(camera.rotation.x - look.y, -MAX_PITCH, MAX_PITCH)


func _physics_process(delta: float) -> void:
	var movement := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var direction := transform.basis * Vector3(movement.x, 0.0, movement.y)
	var speed := SPRINT_SPEED if Input.is_action_pressed("sprint") else WALK_SPEED

	velocity.x = move_toward(velocity.x, direction.x * speed, ACCELERATION * delta)
	velocity.z = move_toward(velocity.z, direction.z * speed, ACCELERATION * delta)
	if not is_on_floor():
		velocity.y -= gravity * delta
	move_and_slide()
