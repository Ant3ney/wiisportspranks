@tool
class_name NpcOption
extends Resource

@export var id: StringName
@export var label: String
@export var slot: StringName
@export var mesh_name: StringName
@export var fit_slot: StringName
@export var fit_meshes: Dictionary[StringName, StringName]
@export var tags: PackedStringArray
@export var requires: PackedStringArray
@export var excludes: PackedStringArray
@export var colors: PackedColorArray
@export_range(0.5, 1.5, 0.01) var body_scale := 1.0


func mesh_for(parts: Dictionary) -> StringName:
	if fit_slot.is_empty():
		return mesh_name
	return fit_meshes.get(parts.get(fit_slot, &""), &"")
