class_name ScenarioWorld
extends Node3D

signal succeeded
signal failed

var scenario: ScenarioData

@onready var player_spawn: Marker3D = $PlayerSpawn


func configure(data: ScenarioData) -> void:
	scenario = data
