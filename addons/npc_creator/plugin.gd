@tool
extends EditorPlugin

const PANEL := preload("res://addons/npc_creator/npc_creator_panel.gd")

var _dock: EditorDock


func _enter_tree() -> void:
	_dock = EditorDock.new()
	_dock.title = "NPC Creator"
	_dock.default_slot = EditorDock.DOCK_SLOT_RIGHT_UL
	_dock.add_child(PANEL.new())
	add_dock(_dock)
	add_tool_menu_item("NPC Creator", _dock.make_visible)


func _exit_tree() -> void:
	remove_tool_menu_item("NPC Creator")
	if _dock:
		remove_dock(_dock)
		_dock.queue_free()
