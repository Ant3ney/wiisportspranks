class_name FilmingAngerRules
extends Resource

enum Role { CIVILIAN, EMPLOYEE, MANAGER, SECURITY, POLICE }
enum Tier { CALM, WATCH, QUESTION, OBJECT, WARN, CALL_SECURITY, CALL_POLICE }
enum Temperament { PATIENT, EVEN, IRRITABLE, VOLATILE }
enum Weapon { NONE, BLADE, FIREARM }

@export_group("Patience and thresholds")
@export var patience_range := Vector2(0.82, 1.18)
@export var patience_by_name: Dictionary[String, float] = {}
@export var civilian := PackedFloat32Array([8, 18, 28, 41, 60, 100])
@export var employee := PackedFloat32Array([6, 13, 23, 33, 47, 82])
@export var manager := PackedFloat32Array([5, 11, 20, 29, 40, 74])
@export var security := PackedFloat32Array([5, 11, 20, 27, 39, 66])

@export_group("Personal space")
@export var temperament_by_name: Dictionary[String, Temperament] = {}
@export var weapon_by_name: Dictionary[String, Weapon] = {}
@export var bump_memory := 8.0
@export var bump_interval := 0.58
@export var sustained_shove_interval := 1.25
@export_range(2, 8) var shoves_to_seek_help := 3
@export_range(3, 9) var shoves_to_punch := 5
@export var help_search_radius := 16.0
@export var help_follow_distance := 5.5
@export var police_bump_limit := 3.0

@export_group("Disturbances")
@export var walk_bump := 5.0
@export var run_bump := 11.0
@export var person_grab := 12.0
@export var person_pull := 16.0
@export var person_shove := 24.0
@export var item_grab := 1.5
@export var item_throw := 17.0
@export var cart_bump := 15.0
@export var shelf_spill := 14.0
@export var authored_prank := 6.0
@export var authored_noise := 4.0
@export var authored_max := 12.0
@export var impact_cooldown := 1.85
@export var repeat_window := 14.0
@export var repeat_bonus := 0.17
@export var repeat_limit := 0.68
@export var warned_multiplier := 1.38
@export var warning_memory := 45.0
@export var decay_delay := 14.0
@export var decay_per_second := 0.58
@export var reaction_cooldown := 8.0

@export_group("Noticing the camera")
@export var camera_distance := 2.85
@export var camera_center_fraction := 0.28
@export var camera_facing_dot := 0.20
@export var camera_notice_seconds := 1.80
@export var camera_question_seconds := 7.5
@export var camera_object_seconds := 19.0
@export var filming_per_second := 0.335

@export_group("Witnesses and community")
@export var sight_radius := 9.0
@export var hearing_radius := 10.0
@export var through_fixture_hearing := 0.34
@export var witness_fraction := 0.22
@export var heard_fraction := 0.10
@export var community_radius := 7.5
@export var community_memory := 27.0
@export var community_decay := 0.44
@export var community_bonus_limit := 7.0
@export var community_gain := 0.24

@export_group("Dispatch and intervention")
@export var allow_security := true
@export var allow_police := true
@export var security_call_chance := 0.88
@export var police_call_chance := 1.0
@export var call_seconds := 1.65
@export var security_delay := 12.0
@export var police_delay := 26.0
@export var escort_disruption := 55.0
@export var disruption_after_guard_warning := 15.0
@export var police_after_guard_warning := 36.0
@export var guard_followup_delay := 5.0
@export var story_yield_seconds := 2.2


func thresholds(role: Role) -> PackedFloat32Array:
	match role:
		Role.EMPLOYEE:
			return employee
		Role.MANAGER:
			return manager
		Role.SECURITY:
			return security
	return civilian
