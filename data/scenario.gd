class_name ScenarioData
extends Resource

enum Setting { PARK, COURT, BOARDWALK, PLAZA, PAVILION, MARINA, STADIUM }

@export var id: String
@export var title: String
@export var location: String
@export var setting: Setting
@export var accent: Color
@export var scene: PackedScene
