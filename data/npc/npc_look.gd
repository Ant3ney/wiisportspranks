@tool
class_name NpcLook
extends Resource

@export var label := ""
@export var parts: Dictionary[StringName, StringName]


func signature(geometry_only := false) -> String:
	var ids := PackedStringArray()
	var slots := NpcCatalog.GEOMETRY_SLOTS if geometry_only else NpcCatalog.SLOTS
	for slot in slots:
		ids.append(String(parts.get(slot, &"")))
	return "/".join(ids)
