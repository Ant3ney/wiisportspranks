@tool
extends SubViewportContainer

var _viewport: SubViewport
var _stage: Node3D
var _camera: Camera3D
var _actor: NpcActor
var _angle := 0.18


func _ready() -> void:
	stretch = true
	custom_minimum_size = Vector2(240, 264)
	tooltip_text = "Drag to orbit"
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_viewport.msaa_3d = Viewport.MSAA_2X
	add_child(_viewport)
	_stage = Node3D.new()
	_viewport.add_child(_stage)

	var studio := WorldEnvironment.new()
	studio.environment = Environment.new()
	studio.environment.background_mode = Environment.BG_COLOR
	studio.environment.background_color = Color("#dcecf5")
	studio.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	studio.environment.ambient_light_color = Color("#cbdff7")
	studio.environment.ambient_light_energy = 0.75
	_stage.add_child(studio)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-42, 34, 0)
	light.light_color = Color("#fff0dd")
	light.light_energy = 1.05
	_stage.add_child(light)

	var plinth := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.98
	disc.bottom_radius = 1.0
	disc.height = 0.08
	disc.radial_segments = 48
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("#b3d4e8")
	paint.roughness = 0.86
	disc.material = paint
	plinth.mesh = disc
	plinth.position.y = -0.04
	_stage.add_child(plinth)
	_camera = Camera3D.new()
	_camera.fov = 34.0
	_stage.add_child(_camera)
	_camera.make_current()
	_place_camera()


func show_look(look: NpcLook, kit: NpcKit, clip: StringName, face: StringName) -> void:
	if _actor:
		_stage.remove_child(_actor)
		_actor.queue_free()
		_actor = null
	if look == null:
		return
	_actor = NpcActor.new()
	_actor.preview = true
	_actor.look = look
	_actor.kit = kit
	_actor.motion = clip
	_stage.add_child(_actor)
	show_expression(face)


func show_expression(shape: StringName) -> void:
	if not _actor:
		return
	for option in NpcActor.FACIAL_SHAPES:
		_actor.set_face(option, 1.0 if option == shape else 0.0)


func play_motion(clip: StringName) -> void:
	if _actor:
		_actor.play_motion(clip)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_angle -= event.relative.x * 0.015
		_place_camera()
		accept_event()


func _place_camera() -> void:
	_camera.position = Vector3(sin(_angle) * 3.65, 1.47, cos(_angle) * 3.65)
	_camera.look_at(Vector3(0, 0.99, 0))
