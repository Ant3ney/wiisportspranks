@tool
class_name NpcPreset
extends Resource

@export var label := ""
@export var role: StringName
@export var animation: StringName = &"Idle"
@export var allowed: Dictionary[StringName, PackedStringArray]
