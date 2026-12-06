@tool
class_name NpcActor
extends Node3D

const FACIAL_SHAPES := [
	&"viseme_AA", &"viseme_EE", &"viseme_IH", &"viseme_OH", &"viseme_OO", &"viseme_MBP",
	&"viseme_FV", &"blink_L", &"blink_R", &"smile", &"frown", &"surprise",
	&"gaze_left", &"gaze_right", &"gaze_up", &"gaze_down",
]

@export var look: NpcLook
@export var motion: StringName = &"Idle"
@export var blocks_player := true

var kit: NpcKit
var role: StringName
var phase := 0.0
var preview := false
var skeleton: Skeleton3D
var animator: AnimationPlayer
var _face: MeshInstance3D
var _animation_delta := 0.0


func _ready() -> void:
	if Engine.is_editor_hint() and not preview:
		set_process(false)
		return
	if kit == null:
		kit = NpcKit.starter()
	if not kit.can_build(look):
		push_warning("NPC %s needs a valid look from its kit." % name)
		set_process(false)
		return
	var body := kit.catalog.option_for(&"body", look.parts[&"body"])
	skeleton = kit.rig_for(look)
	skeleton.scale = Vector3.ONE * body.body_scale
	add_child(skeleton)
	_face = skeleton.get_node("face")
	animator = kit.new_player()
	add_child(animator)
	add_child(kit.new_contact_shadow())
	_play_setup()
	if blocks_player and not preview:
		_add_collider(body.body_scale)


func _process(delta: float) -> void:
	_animation_delta += delta
	var camera := get_viewport().get_camera_3d()
	if camera and not preview:
		var distance := global_position.distance_squared_to(camera.global_position)
		var interval := 0.20 if distance > 900.0 else 0.08 if distance > 100.0 else 0.0
		if _animation_delta < interval:
			return
	animator.advance(_animation_delta)
	_animation_delta = 0.0


func play_motion(clip: StringName) -> void:
	if animator and animator.has_animation(clip):
		animator.play(clip)
		animator.advance(0.0)


func set_face(shape: StringName, weight: float) -> void:
	if _face == null:
		return
	var index := _face.find_blend_shape_by_name(shape)
	if index != -1:
		_face.set_blend_shape_value(index, clampf(weight, 0.0, 1.0))


func socket(bone_name: StringName) -> BoneAttachment3D:
	if skeleton == null or skeleton.find_bone(bone_name) == -1:
		return null
	var attachment: BoneAttachment3D = skeleton.get_node_or_null(NodePath(bone_name))
	if attachment == null:
		attachment = BoneAttachment3D.new()
		attachment.name = bone_name
		attachment.bone_name = bone_name
		skeleton.add_child(attachment)
	return attachment


func _play_setup() -> void:
	play_motion(motion if animator.has_animation(motion) else &"Idle")
	if animator.is_playing():
		var animation := animator.get_animation(animator.current_animation)
		animator.seek(animation.length * phase, true)
	_animation_delta = phase * 0.06


func _add_collider(body_scale: float) -> void:
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.30 * body_scale
	capsule.height = 1.75 * body_scale
	collision.shape = capsule
	collision.position.y = capsule.height * 0.5
	body.add_child(collision)
	add_child(body)
