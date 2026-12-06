class_name BaysideDoor
extends Node3D

signal sliding

const WIDTH := 2.4
const HEIGHT := 2.5

var _panels: Array[AnimatableBody3D] = []
var _open := 0.0
var _opening := false


func build(glass: Material) -> void:
	for side in [-1.0, 1.0]:
		var panel := AnimatableBody3D.new()
		panel.sync_to_physics = false
		panel.position.x = side * WIDTH * 0.25
		add_child(panel)
		_panels.append(panel)

		var opening := BoxShape3D.new()
		opening.size = Vector3(WIDTH * 0.5, HEIGHT, 0.105)
		var blocker := CollisionShape3D.new()
		blocker.shape = opening
		blocker.position.y = HEIGHT * 0.5
		panel.add_child(blocker)

		var frame := BaysideMeshes.new(panel)
		var size := WIDTH * 0.5
		var aluminum := Color("#b4c8d8")
		for height in [0.055, 0.97, HEIGHT - 0.04]:
			frame.box(Vector3(0, height, 0), Vector3(size, 0.08, 0.105), aluminum, 0, false)
		for edge in [-1.0, 1.0]:
			frame.box(
				Vector3(edge * (size * 0.5 - 0.03), HEIGHT * 0.5, 0),
				Vector3(0.055, HEIGHT, 0.10),
				aluminum,
				0,
				false
			)
		var window := BoxMesh.new()
		window.size = Vector3(size - 0.08, HEIGHT - 0.10, 0.028)
		window.material = glass
		var pane := frame.add_mesh(window, false)
		pane.position.y = HEIGHT * 0.5
		frame.finish()


func update_open(delta: float, travelers: Array[Vector3]) -> void:
	var should_open := travelers.any(_near)
	if should_open != _opening:
		_opening = should_open
		sliding.emit()
	_open = move_toward(_open, 1.0 if should_open else 0.0, delta * (4.4 if should_open else 2.25))
	_panels[0].position.x = -WIDTH * (0.25 + 0.5 * _open)
	_panels[1].position.x = WIDTH * (0.25 + 0.5 * _open)


func _near(at: Vector3) -> bool:
	var offset := at - global_position
	return absf(offset.x) < 1.75 and absf(offset.z) < 2.65 and absf(offset.y) < 0.85
