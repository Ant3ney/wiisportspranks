class_name BaysideCastActor
extends NpcWalker

signal footstep(at: Vector3)

const VISEMES := [
	&"viseme_AA",
	&"viseme_EE",
	&"viseme_IH",
	&"viseme_OH",
	&"viseme_OO",
	&"viseme_MBP",
	&"viseme_FV"
]
const LOUDNESS := {"quiet": -9.0, "call": 1.5, "presenter": 1.0, "raised": 0.0}
const MOUTH_STEP := 0.04
const STRIDE := 0.55
const ARRIVAL_DISTANCE := 0.035
const MARK_RETURN_DISTANCE := 0.065
const MARK_RETURN_PACE := 1.32

var pose: FilmingPerformerPose
var listener: AudioListener3D
var head_height := 1.50
var aim_node: Node3D
var aim_point := Vector3.ZERO
var gaze_active := false
var basket: Node3D
var return_to_mark_on_push := false
var _character_face := &""
var _face_weights: Dictionary[StringName, float] = {}

var _rig: Skeleton3D
var _animator: AnimationPlayer
var _face: MeshInstance3D
var _voice: AudioStreamPlayer3D
var _npc: NpcActor
var _shapes: Dictionary[StringName, int] = {}
var _prop: MeshInstance3D
var _device: Node3D
var _device_left := 0.0
var _expression := Vector3.ZERO
var _expression_goal := Vector3.ZERO
var _expression_seconds := 0.0
var _path := PackedVector3Array()
var _mark := 0
var _pace := 0.0
var _detour := Vector3.INF
var _walking_cart: BaysideShoppingCart
var _blocked := 0.0
var _retry := 0.0
var _return_mark := Vector3.INF
var _return_detour := Vector3.INF
var _return_delay := 0.0
var _stride_travel := 0.0
var _clip := &""
var _gesture := ""
var _gesture_timer := 0.0
var _gesture_length := 0.0
var _reach_goal := 0.0
var _mouth: Array = []
var _speech_time := 0.0
var _speech_end := 0.0
var _voice_fading := false
var _turn_pending := false
var _turn_goal := 0.0
var _turn_delay := 0.0
var _face_time := 0.0
var _next_blink := 1.5


static func place(
	parent: Node3D, actor_name: String, scene: PackedScene, at: Vector3, look: NpcLook = null
) -> BaysideCastActor:
	var actor := BaysideCastActor.new()
	actor.name = actor_name
	actor.position = at
	var model := scene.instantiate() as Node3D
	if model is NpcActor:
		actor._npc = model
		actor._npc.look = look
		actor._npc.blocks_player = false
	else:
		actor.add_child(NpcKit.starter().new_contact_shadow())
	actor.add_child(model)
	parent.add_child(actor)
	return actor


func _ready() -> void:
	_rig = find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_animator = find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	_face = _npc.skeleton.get_node("face") if _npc else find_child("Face", true, false)
	head_height = to_local(_face.to_global(_face.get_aabb().get_center())).y + 0.04
	configure_body(clampf(head_height * 0.165, 0.22, 0.28), head_height + 0.14)
	for index in _face.get_blend_shape_count():
		_shapes[_face.mesh.get_blend_shape_name(index)] = index
	if not _npc:
		for clip in [&"Idle", &"Walk"]:
			_animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	pose = FilmingPerformerPose.new()
	pose.setup(_rig)
	_rig.add_child(pose)
	_voice = AudioStreamPlayer3D.new()
	_voice.name = "Voice"
	_voice.unit_size = 3.5
	_voice.max_distance = 25.0
	_voice.max_db = 0.0
	_voice.position.y = head_height - 0.12
	add_child(_voice)
	listener = AudioListener3D.new()
	listener.name = "Listener"
	listener.position.y = head_height
	listener.rotation.y = PI
	add_child(listener)
	_next_blink += fposmod(position.x * 7.09 + position.z * 3.32, 2.9)
	_motion(&"Idle")


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_advance_turn(delta)
	if is_instance_valid(_device):
		_device_left -= delta
		if _device_left <= 0.0:
			put_away_device()
	if _voice_fading:
		_voice.volume_db = move_toward(_voice.volume_db, -52.0, delta * 720.0)
		if _voice.volume_db <= -52.0:
			_voice.stop()
			_voice_fading = false
	pose.gaze_enabled = gaze_active
	pose.gaze_at = target()
	pose.gesture_at = pose.gaze_at
	_gesture_timer += delta
	pose.gesture_time = _gesture_timer
	var goal := 0.0
	if _gesture_timer < _gesture_length:
		goal = minf(1.0, (_gesture_length - _gesture_timer) * 5.0)
	else:
		gesture_finished()
	pose.gesture_weight = move_toward(pose.gesture_weight, goal, delta * 6.5)
	if pose.gesture_weight < 0.005 or goal > 0:
		pose.gesture = _gesture
	pose.reach_weight = move_toward(pose.reach_weight, _reach_goal, delta * 5.8)
	pose.carrying_basket = is_instance_valid(basket)
	if pose.carrying_basket:
		basket.global_transform = Transform3D(global_basis, pose.palms[0] + global_basis.z * 0.02)
	_animate_face(delta)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _return_mark.is_finite() and not walking():
		_advance_mark_return(delta)


func character_face(face: StringName) -> void:
	_character_face = face
	if not face.is_empty() and not _face_weights.has(face):
		_face_weights[face] = 0.0


func head() -> Vector3:
	return global_position + Vector3.UP * head_height


func hears(at: Vector3, radius: float) -> bool:
	return (
		is_visible_in_tree() and listener.global_position.distance_squared_to(at) < radius * radius
	)


func chest() -> Vector3:
	return global_position + Vector3.UP * (head_height * 0.61)


func look_at_point(at: Vector3) -> void:
	aim_node = null
	aim_point = at
	gaze_active = true
	_turn_pending = false


func look_at_node(node: Node3D) -> void:
	aim_node = node
	gaze_active = true
	_turn_pending = false


func attend_to(node: Node3D, body_turn: float, delay: float) -> void:
	look_at_node(node)
	if not is_instance_valid(node) or walking():
		return
	var direction := target() - global_position
	if Vector2(direction.x, direction.z).length_squared() <= 0.005:
		return
	_turn_goal = lerp_angle(global_rotation.y, atan2(direction.x, direction.z), body_turn)
	_turn_delay = delay
	_turn_pending = true


func _advance_turn(delta: float) -> void:
	if not _turn_pending:
		return
	_turn_delay -= delta
	if _turn_delay > 0.0:
		return
	var yaw := global_rotation.y
	yaw = lerp_angle(yaw, _turn_goal, 1.0 - exp(-delta * 9.5))
	global_rotation.y = yaw
	_turn_pending = absf(angle_difference(yaw, _turn_goal)) > 0.01


func target() -> Vector3:
	if aim_node is BaysideCastActor:
		return aim_node.head()
	if is_instance_valid(aim_node):
		return aim_node.global_position
	return aim_point


func face(at: Vector3, smoothing := 1.0) -> void:
	var direction := at - global_position
	if Vector2(direction.x, direction.z).length_squared() > 0.005:
		global_rotation.y = lerp_angle(
			global_rotation.y, atan2(direction.x, direction.z), smoothing
		)


func gesture(kind: String, duration := 1.0) -> void:
	_gesture = kind
	_gesture_timer = 0.0
	_gesture_length = duration


func gesture_active() -> bool:
	return _gesture_timer < _gesture_length


func gesture_finished() -> void:
	_gesture = ""


func reach_for(node: Node3D, both := true) -> void:
	pose.reach = node
	pose.reach_both = both
	_reach_goal = 1.0 if is_instance_valid(node) else 0.0


func release() -> void:
	_reach_goal = 0.0


func mood(tone: String) -> void:
	match tone:
		"presenter":
			_expression_goal = Vector3(0.68, 0.0, 0.21)
		"amused", "friendly":
			_expression_goal = Vector3(0.50, 0.0, 0.0)
		"polite":
			_expression_goal = Vector3(0.22, 0.0, 0.0)
		"blunt", "firm":
			_expression_goal = Vector3(0.0, 0.36, 0.0)
		"raised", "irritated", "offended":
			_expression_goal = Vector3(0.0, 0.81, 0.0)
		"nervous":
			_expression_goal = Vector3(0.0, 0.35, 0.37)
		"confused":
			_expression_goal = Vector3(0.0, 0.16, 0.27)
		"alert":
			_expression_goal = Vector3(0.0, 0.18, 0.22)
		"weary":
			_expression_goal = Vector3(0.0, 0.51, 0.0)
		_:
			_expression_goal = Vector3.ZERO


func speak(
	stream: AudioStream,
	mouth: Array,
	tone: String,
	offset: float,
	duration: float,
	project_voice := false
) -> void:
	_voice_fading = false
	_voice.stop()
	_voice.stream = stream
	_voice.unit_size = 5.0 if project_voice else 3.5
	_voice.volume_db = float(LOUDNESS.get(tone, -3.5)) + (2.0 if project_voice else 0.0)
	if stream:
		_voice.play(offset)
	_speech_time = offset
	_speech_end = offset + duration
	_mouth = mouth
	mood(tone)
	_expression_seconds = duration + 0.30


func speaking() -> bool:
	return _speech_time < _speech_end


func cut_speech() -> void:
	_voice_fading = _voice.playing
	_speech_end = 0.0
	_mouth = []


func set_prop(kind: String, tint: Color) -> void:
	if _prop:
		_prop.get_parent().queue_free()
		_prop = null
	if kind.is_empty():
		return
	_prop = _make_prop(kind, tint)
	_prop.visible = not is_instance_valid(_device)


func use_device(radio: bool, seconds: float) -> void:
	if is_inf(_device_left):
		return
	if is_instance_valid(_device):
		_device.queue_free()
	var kind := "radio" if radio else "phone"
	_device = _make_prop(kind, Color("#263747")).get_parent() as Node3D
	_device_left = seconds
	if _prop:
		_prop.hide()
	gesture("radio" if radio else "call", seconds)


func using_device() -> bool:
	return _device_left > 0.0


func put_away_device() -> void:
	if is_instance_valid(_device):
		_device.queue_free()
	_device = null
	_device_left = 0.0
	if _gesture in ["radio", "call"]:
		_gesture_length = _gesture_timer
	if _prop:
		_prop.show()


func _make_prop(kind: String, tint: Color) -> MeshInstance3D:
	var hand := BoneAttachment3D.new()
	hand.bone_name = "mixamorig:RightHand"
	if _rig.find_bone(hand.bone_name) == -1:
		hand.bone_name = "mixamorig_RightHand"
	_rig.add_child(hand)
	var box := BoxMesh.new()
	match kind:
		"phone":
			box.size = Vector3(0.061, 0.12, 0.023)
		"radio":
			box.size = Vector3(0.048, 0.105, 0.033)
		"baton":
			box.size = Vector3(0.042, 0.42, 0.042)
		"bag":
			box.size = Vector3(0.19, 0.24, 0.12)
		_:
			box.size = Vector3(0.097, 0.165, 0.056)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = tint
	box.material = paint
	var prop := MeshInstance3D.new()
	prop.mesh = box
	prop.position = Vector3(0.0, 0.073, -0.034)
	if kind == "baton":
		prop.position.y += 0.14
	hand.add_child(prop)
	if kind == "bag":
		var handles := BaysideMeshes.new(prop)
		for side in [-0.037, 0.037]:
			var z: float = side
			handles.tube(Vector3(-0.06, 0.105, z), Vector3(0.0, 0.184, z), 0.008, tint)
			handles.tube(Vector3(0.0, 0.184, z), Vector3(0.06, 0.105, z), 0.008, tint)
		handles.finish()
	if kind == "radio":
		var antenna := MeshInstance3D.new()
		var rod := BoxMesh.new()
		rod.size = Vector3(0.009, 0.067, 0.009)
		rod.material = paint
		antenna.mesh = rod
		antenna.position = Vector3(0.017, 0.070, 0)
		prop.add_child(antenna)
	return prop


func route(points: PackedVector3Array, pace: float) -> void:
	_return_mark = Vector3.INF
	_turn_pending = false
	_path = points
	_mark = 0
	_pace = pace
	_detour = Vector3.INF
	_blocked = 0.0
	_retry = 0.0


func walking() -> bool:
	return _mark < _path.size()


func waypoint() -> int:
	return _mark


func halt() -> void:
	_return_mark = Vector3.INF
	_mark = _path.size()
	_motion(&"Idle")


func advance_walk(delta: float, cart: BaysideShoppingCart = null) -> void:
	_walking_cart = cart
	if cart and cart.under_hand():
		stand()
		return
	if not walking():
		return
	var mark := _path[_mark]
	if _detour.distance_squared_to(global_position) <= ARRIVAL_DISTANCE * ARRIVAL_DISTANCE:
		_detour = Vector3.INF
	var goal := _detour if _detour.is_finite() else mark
	var motion := (goal - global_position).limit_length(_pace * delta)
	var drive := motion / delta
	var traveled: Vector3
	var gait := _pace
	var turn := 1.0 - exp(-delta * 11.0)
	blocked_by_character = false
	if cart:
		cart.steer_around(global_position, motion, delta)
		face(cart.center(), turn)
		traveled = step(cart.move_with(self, motion, delta, drive), false)
		if motion.dot(global_basis.z) < 0.0:
			gait = -gait
	else:
		face(goal, turn)
		traveled = step(motion, true, drive)
	_walk_animation(traveled.length(), gait)
	_retry = maxf(0.0, _retry - delta)
	if blocked_by_character or motion.dot(traveled) < motion.length_squared() * 0.22:
		_blocked += delta
		if _blocked >= 0.24 and _retry <= 0.0:
			var around := detour_to(mark, cart)
			_detour = around if not around.is_equal_approx(global_position) else Vector3.INF
			_retry = 0.46 + fposmod(head_height, 0.17)
	else:
		_blocked = 0.0
	var distance := global_position.distance_to(mark)
	if distance <= ARRIVAL_DISTANCE or (_blocked > 1.4 and distance < 0.64):
		_mark += 1
		_detour = Vector3.INF
		_blocked = 0.0
		if not walking():
			_motion(&"Idle")


func _bump_step(shove: Vector3, delta: float) -> void:
	if is_instance_valid(_walking_cart) and _walking_cart.is_driven_by(self):
		_return_mark = Vector3.INF
		var travel := _walking_cart.move_with(self, shove, delta)
		step(travel, false)
		return
	var before := global_position
	var travel := step(shove)
	var on_route := walking()
	if return_to_mark_on_push and not travel.is_zero_approx():
		if not _return_mark.is_finite():
			_return_mark = _path[-1] if on_route else before
		_return_detour = Vector3.INF
		_return_delay = 0.62
		if not on_route:
			stand()
	if not (on_route or speaking() or gesture_active()) and travel.length() > delta * 0.75:
		gesture("flinch", 0.26)


func _advance_mark_return(delta: float) -> void:
	_return_delay -= delta
	if _return_delay > 0.0:
		return
	var offset := _return_mark - global_position
	if offset.length() <= MARK_RETURN_DISTANCE:
		_return_mark = Vector3.INF
		stand()
		return
	if _return_detour.distance_to(global_position) <= MARK_RETURN_DISTANCE:
		_return_detour = Vector3.INF
	var toward := _return_detour - global_position if _return_detour.is_finite() else offset
	var motion := toward.limit_length(MARK_RETURN_PACE * delta)
	var travel := step(motion)
	if travel.dot(motion) < motion.length_squared() * 0.22:
		stand()
		_return_delay = 0.4
		_return_detour = Vector3.INF
		if _fits_at_offset(self, _return_mark - global_position):
			var around := detour_to(_return_mark)
			if around.distance_to(global_position) > MARK_RETURN_DISTANCE:
				_return_detour = around
		return
	var speed := -MARK_RETURN_PACE if travel.dot(global_basis.z) < 0.0 else MARK_RETURN_PACE
	_walk_animation(travel.length(), speed)


func pull_step(motion: Vector3) -> void:
	_return_mark = Vector3.INF
	_walk_animation(step(motion, false).length(), -1.1)


func _walk_animation(travel: float, speed: float) -> void:
	if travel <= 0.001:
		stand()
		return
	if _clip != &"Walk" and speed < 0.0:
		_clip = &"Walk"
		_animator.play(&"Walk", 0.16, 1.0, true)
	else:
		_motion(&"Walk")
	_animator.speed_scale = clampf(absf(speed) * 0.61, 0.63, 1.45) * signf(speed)
	_stride_travel += travel
	if _stride_travel >= STRIDE:
		_stride_travel -= STRIDE
		footstep.emit(global_position)


func stand() -> void:
	_motion(&"Idle")


func _motion(clip: StringName) -> void:
	if _clip == clip:
		return
	_clip = clip
	_animator.speed_scale = 1.0
	_animator.play(clip, 0.16)
	if _npc:
		_animator.advance(0.0)


func _animate_face(delta: float) -> void:
	_expression_seconds = maxf(0.0, _expression_seconds - delta)
	var goal := _expression_goal
	if _expression_seconds <= 0.0 and _gesture.is_empty():
		goal *= 0.52
	_expression = _expression.lerp(goal, 1.0 - exp(-delta * 7.0))
	_shape(&"smile", _expression.x)
	_shape(&"frown", _expression.y)
	_shape(&"surprise", _expression.z)
	for shape in _face_weights:
		var weight := 0.66 if shape == _character_face else 0.0
		_face_weights[shape] = move_toward(_face_weights[shape], weight, delta * 4.7)
		_shape(shape, _face_weights[shape])
	_shape(&"gaze_left", clampf(pose.gaze.x * 1.32, 0.0, 1.0))
	_shape(&"gaze_right", clampf(-pose.gaze.x * 1.32, 0.0, 1.0))
	_shape(&"gaze_up", clampf(pose.gaze.y * 2.4, 0.0, 1.0))
	_shape(&"gaze_down", clampf(-pose.gaze.y * 2.4, 0.0, 1.0))

	_face_time += delta
	if _face_time > _next_blink + 0.18:
		_next_blink += 2.6 + 1.37 * absf(sin(_face_time * 1.21 + position.x))
	var blink := 1.0 - absf((_face_time - _next_blink) / 0.083)
	_shape(&"blink_L", clampf(blink, 0.0, 1.0))
	_shape(&"blink_R", clampf(blink, 0.0, 1.0))

	_speech_time += delta
	var cell := _speech_time / MOUTH_STEP
	var first := floori(cell) * 2
	var blend := fposmod(cell, 1.0)
	for index in VISEMES.size():
		var weight := 0.0
		if first + 1 < _mouth.size() and int(_mouth[first]) == index:
			weight += float(_mouth[first + 1]) * (1.0 - blend)
		if first + 3 < _mouth.size() and int(_mouth[first + 2]) == index:
			weight += float(_mouth[first + 3]) * blend
		_shape(VISEMES[index], weight)


func _shape(shape: StringName, weight: float) -> void:
	var index: int = _shapes.get(shape, -1)
	if index >= 0:
		_face.set_blend_shape_value(index, weight)
