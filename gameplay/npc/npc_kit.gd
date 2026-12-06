@tool
class_name NpcKit
extends RefCounted

const PALETTE := preload("res://gameplay/npc/npc_palette.gdshader")
const STARTER_CATALOG := preload("res://data/npc/starter_catalog.tres")

static var _starter: NpcKit

var catalog: NpcCatalog
var generator: NpcGenerator
var _meshes := {}
var _materials: Dictionary[String, ShaderMaterial] = {}
var _bone_names := PackedStringArray()
var _bone_parents := PackedInt32Array()
var _rest_poses: Array[Transform3D] = []
var _animations := AnimationLibrary.new()
var _shadow := PlaneMesh.new()


static func starter() -> NpcKit:
	if _starter == null:
		_starter = NpcKit.new(STARTER_CATALOG)
	return _starter


func _init(data: NpcCatalog) -> void:
	catalog = data
	generator = NpcGenerator.new(data)
	var model := catalog.models.instantiate()
	var rigs := model.find_children("*", "Skeleton3D", true, false)
	if rigs.size() == 1:
		_load_rig(rigs[0])
		for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			_meshes[node.name] = [node.mesh, node.skin]
		var players := model.find_children("*", "AnimationPlayer", true, false)
		if not players.is_empty():
			_load_motion(players[0])
	model.free()
	_build_shadow()


func has_mesh(id: StringName) -> bool:
	return _meshes.has(id) and _meshes[id][0] is ArrayMesh and _meshes[id][1] is Skin


func can_build(look: NpcLook) -> bool:
	if _bone_names.is_empty() or not generator.is_valid(look) or _parts_for(look).is_empty():
		return false
	return (
		not catalog.option_for(&"skin", look.parts[&"skin"]).colors.is_empty()
		and not catalog.option_for(&"hair_color", look.parts[&"hair_color"]).colors.is_empty()
		and catalog.option_for(&"outfit", look.parts[&"outfit"]).colors.size() == 4
	)


func rig_for(look: NpcLook) -> Skeleton3D:
	var part_ids := _parts_for(look)
	if _bone_names.is_empty() or part_ids.is_empty():
		return null
	var rig := Skeleton3D.new()
	rig.name = "Skeleton3D"
	for index in _bone_names.size():
		rig.add_bone(_bone_names[index])
		rig.set_bone_parent(index, _bone_parents[index])
		rig.set_bone_rest(index, _rest_poses[index])
	rig.reset_bone_poses()
	var palette := _palette_for(look)
	for slot: StringName in part_ids:
		var geometry: Array = _meshes[part_ids[slot]]
		var instance := MeshInstance3D.new()
		instance.name = slot
		instance.mesh = geometry[0]
		instance.skin = geometry[1]
		instance.skeleton = NodePath("..")
		instance.material_override = palette
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rig.add_child(instance)
	return rig


func new_player() -> AnimationPlayer:
	var player := AnimationPlayer.new()
	player.add_animation_library(&"", _animations)
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	return player


func motion_names() -> Array[StringName]:
	return _animations.get_animation_list()


func new_contact_shadow() -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = _shadow
	instance.position.y = 0.018
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


func _parts_for(look: NpcLook) -> Dictionary:
	var parts := {}
	for slot in NpcCatalog.GEOMETRY_SLOTS:
		var option := catalog.option_for(slot, look.parts.get(slot, &""))
		if option == null:
			return {}
		var mesh_name := option.mesh_for(look.parts)
		if mesh_name.is_empty():
			if not option.fit_slot.is_empty() or slot not in [&"hair", &"accessory"]:
				return {}
		elif not has_mesh(mesh_name):
			return {}
		else:
			parts[slot] = mesh_name
	return parts


func _load_rig(imported: Skeleton3D) -> void:
	for index in range(imported.get_bone_count()):
		_bone_names.append(imported.get_bone_name(index))
		_bone_parents.append(imported.get_bone_parent(index))
		_rest_poses.append(imported.get_bone_rest(index))


func _load_motion(imported: AnimationPlayer) -> void:
	for id in imported.get_animation_list():
		var clip := imported.get_animation(id).duplicate() as Animation
		clip.loop_mode = Animation.LOOP_LINEAR
		for track in range(clip.get_track_count() - 1, -1, -1):
			var path := clip.track_get_path(track)
			if path.get_subname_count() != 1 or not _bone_names.has(path.get_subname(0)):
				clip.remove_track(track)
			else:
				clip.track_set_path(track, NodePath("Skeleton3D:" + String(path.get_subname(0))))
		_animations.add_animation(id, clip)


func _palette_for(look: NpcLook) -> ShaderMaterial:
	var key := "%s/%s/%s" % [look.parts[&"skin"], look.parts[&"hair_color"], look.parts[&"outfit"]]
	if not _materials.has(key):
		var skin := catalog.option_for(&"skin", look.parts[&"skin"]).colors
		var hair := catalog.option_for(&"hair_color", look.parts[&"hair_color"]).colors
		var outfit := catalog.option_for(&"outfit", look.parts[&"outfit"]).colors
		var palette := ShaderMaterial.new()
		palette.shader = PALETTE
		palette.set_shader_parameter("skin", skin[0])
		palette.set_shader_parameter("hair", hair[0])
		for index in range(4):
			palette.set_shader_parameter([&"top", &"bottom", &"trim", &"shoe"][index], outfit[index])
		_materials[key] = palette
	return _materials[key]


func _build_shadow() -> void:
	var falloff := Gradient.new()
	falloff.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	falloff.colors = PackedColorArray([Color(0.15, 0.21, 0.24, 0.32), Color(0.15, 0.21, 0.24, 0.20), Color(0.15, 0.21, 0.24, 0)])
	var texture := GradientTexture2D.new()
	texture.width = 32
	texture.height = 32
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.gradient = falloff
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow.size = Vector2(0.97, 0.72)
	_shadow.material = material
