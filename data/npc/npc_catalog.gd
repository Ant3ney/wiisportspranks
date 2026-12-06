@tool
class_name NpcCatalog
extends Resource

const GEOMETRY_SLOTS := [&"body", &"head", &"face", &"hair", &"top", &"bottom", &"shoes", &"accessory"]
const SLOTS := [
	&"body", &"top", &"bottom", &"outfit", &"head", &"face", &"hair", &"accessory", &"shoes",
	&"skin", &"hair_color",
]

@export var models: PackedScene
@export var options: Array[NpcOption]
@export var presets: Array[NpcPreset]


func choices(slot: StringName) -> Array[NpcOption]:
	var matching: Array[NpcOption] = []
	for option in options:
		if option and option.slot == slot:
			matching.append(option)
	return matching


func option_for(slot: StringName, id: StringName) -> NpcOption:
	for option in options:
		if option and option.slot == slot and option.id == id:
			return option
	return null
