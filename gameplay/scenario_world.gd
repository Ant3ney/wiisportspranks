class_name ScenarioWorld
extends Node3D

signal succeeded
signal failed
signal direction_changed(prompt: String, detail: String, progress: float)
signal framing_changed(usable: bool)
signal captions_changed(lines: Array[String])

@export var crowd_layout: CrowdLayout
@export var playable_opening := false
@export var playable_ending := false

var scenario: ScenarioData
var development_tools := false
var free_play := false
var terminal_result := ""

@onready var player_spawn: Marker3D = $PlayerSpawn


func configure(data: ScenarioData) -> void:
	scenario = data


func prepare_player(player: Cameraman) -> void:
	player.global_transform = player_spawn.global_transform


func start_recording() -> void:
	pass


func continue_simulation() -> void:
	free_play = true


func take_summary() -> String:
	return ""


func populate_crowd() -> void:
	var layout := scenario.crowd_layout if scenario and scenario.crowd_layout else crowd_layout
	if layout == null or has_node("Crowd"):
		return
	var crowd := CrowdSpawner.new()
	crowd.name = "Crowd"
	crowd.layout = layout
	crowd.level_id = scenario.id if scenario else name
	crowd.player_start = player_spawn.position
	add_child(crowd)
