class_name BaysideCastActor
extends Node3D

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

var pose: FilmingPerformerPose
var head_height := 1.50
var aim_node: Node3D
var aim_point := Vector3.ZERO
var gaze_active := false

var _rig: Skeleton3D
var _animator: AnimationPlayer
var _face: MeshInstance3D
var _voice: AudioStreamPlayer3D
var _npc: NpcActor
var _shapes: Dictionary[StringName, int] = {}
var _prop: MeshInstance3D
var _expression := Vector3.ZERO
var _expression_goal := Vector3.ZERO
var _expression_seconds := 0.0
var _path := PackedVector3Array()
var _mark := 0
var _pace := 0.0
var _stride_travel := 0.0
var _clip := &""
var _gesture := ""
var _gesture_timer := 0.0
var _gesture_length := 0.0
var _reach_goal := 0.0
var _mouth: Array = []
var _speech_time := 0.0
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
	_voice.position.y = head_height - 0.12
	add_child(_voice)
	_next_blink += fposmod(position.x * 7.09 + position.z * 3.32, 2.9)
	_motion(&"Idle")


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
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
	_animate_face(delta)


func head() -> Vector3:
	return global_position + Vector3.UP * head_height


func chest() -> Vector3:
	return global_position + Vector3.UP * (head_height * 0.61)


func look_at_point(at: Vector3) -> void:
	aim_node = null
	aim_point = at
	gaze_active = true


func look_at_node(node: Node3D) -> void:
	aim_node = node
	gaze_active = true


func target() -> Vector3:
	if aim_node is BaysideCastActor:
		return aim_node.head()
	if is_instance_valid(aim_node):
		return aim_node.global_position
	return aim_point


func face(at: Vector3, smoothing := 1.0) -> void:
	var direction := at - global_position
	if Vector2(direction.x, direction.z).length_squared() > 0.005:
		rotation.y = lerp_angle(rotation.y, atan2(direction.x, direction.z), smoothing)


func gesture(kind: String, duration := 1.0) -> void:
	_gesture = kind
	_gesture_timer = 0.0
	_gesture_length = duration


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
		"amused":
			_expression_goal = Vector3(0.50, 0.0, 0.0)
		"polite":
			_expression_goal = Vector3(0.22, 0.0, 0.0)
		"blunt":
			_expression_goal = Vector3(0.0, 0.36, 0.0)
		"raised", "irritated":
			_expression_goal = Vector3(0.0, 0.81, 0.0)
		"nervous":
			_expression_goal = Vector3(0.0, 0.35, 0.37)
		"confused":
			_expression_goal = Vector3(0.0, 0.16, 0.48)
		"weary":
			_expression_goal = Vector3(0.0, 0.51, 0.0)
		_:
			_expression_goal = Vector3.ZERO


func speak(stream: AudioStream, mouth: Array, tone: String, duration: float) -> void:
	_voice.stop()
	_voice.stream = stream
	_voice.volume_db = LOUDNESS.get(tone, -3.5)
	if stream:
		_voice.play()
	_speech_time = 0.0
	_mouth = mouth
	mood(tone)
	_expression_seconds = duration + 0.30


func set_prop(kind: String, tint: Color) -> void:
	if _prop:
		_prop.get_parent().queue_free()
		_prop = null
	if kind.is_empty():
		return
	var hand := BoneAttachment3D.new()
	hand.bone_name = "mixamorig:RightHand"
	if _rig.find_bone(hand.bone_name) == -1:
		hand.bone_name = "mixamorig_RightHand"
	_rig.add_child(hand)
	var box := BoxMesh.new()
	box.size = Vector3(0.061, 0.12, 0.023) if kind == "phone" else Vector3(0.097, 0.165, 0.056)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = tint
	box.material = paint
	_prop = MeshInstance3D.new()
	_prop.mesh = box
	_prop.position = Vector3(0.0, 0.073, -0.034)
	hand.add_child(_prop)


func route(points: PackedVector3Array, pace: float) -> void:
	_path = points
	_mark = 0
	_pace = pace


func walking() -> bool:
	return _mark < _path.size()


func near_remaining_route(at: Vector3, margin: float) -> bool:
	var start := position
	for index in range(_mark, _path.size()):
		var finish := _path[index]
		var near := Geometry3D.get_closest_point_to_segment(at, start, finish)
		if near.distance_squared_to(at) <= margin * margin:
			return true
		start = finish
	return false


func waypoint() -> int:
	return _mark


func halt() -> void:
	_mark = _path.size()
	_motion(&"Idle")


func advance_walk(delta: float) -> void:
	if not walking():
		return
	var goal := _path[_mark]
	var start := position
	face(goal, 1.0 - exp(-delta * 11.0))
	position = position.move_toward(goal, _pace * delta)
	var travel := position.distance_to(start)
	if travel > 0.001:
		_motion(&"Walk")
		_animator.speed_scale = clampf(_pace * 0.61, 0.63, 1.45)
		_stride_travel += travel
		if _stride_travel >= STRIDE:
			_stride_travel -= STRIDE
			footstep.emit(global_position)
	if position.is_equal_approx(goal):
		_mark += 1
		if not walking():
			_motion(&"Idle")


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
