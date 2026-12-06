class_name CrowdZone
extends Resource

@export var id: StringName
@export var center := Vector3.ZERO
@export var size := Vector2(6.0, 5.0)
@export var face_toward := Vector3(0.0, 0.0, 3.0)
@export var seed := 0
@export_range(0, 100, 1) var count := 12
@export_range(0.7, 5.0, 0.05) var spacing := 1.15
@export_range(0.1, 5.0, 0.05) var floor_tolerance := 0.42
@export var blocks_player := true
@export var roles: Array[CrowdRole]
