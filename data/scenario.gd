class_name ScenarioData
extends Resource

enum Setting { PARK, COURT, BOARDWALK, PLAZA, PAVILION, MARINA, STADIUM, MARKET }

@export var id: String
@export var title: String
@export var location: String
@export var setting: Setting
@export var accent: Color
@export var scene: PackedScene
@export var crowd_layout: CrowdLayout
