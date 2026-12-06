class_name BaysidePlayerConflict
extends RefCounted

enum Stage { IDLE, ORDERED, PURSUIT, ARREST, ENDING }
enum Retaliation { NONE, SHOVE, PUNCH, BATON, BLADE, SHOT }
enum Ending { ARRESTED, KNOCKED_OUT, DEAD }

const Temperament := FilmingAngerRules.Temperament
const Weapon := FilmingAngerRules.Weapon
const FAST_BUMP := 4.45
const CONTACT_GAP := 0.14
const SWING_TIME := 0.27
const STRIKE_REACH := 1.48
const ORDER_GRACE := 0.80
const STILL_TIME := 0.85
const PURSUIT_PACE := Cameraman.SPRINT_SPEED + 1.65
const HITS_TO_KNOCKOUT := 3
const ENDING_TIME := 0.78
const ENDING_TITLES := ["Arrested", "Knocked Out", "Died"]


class Bumps:
	var last_touch := -INF
	var last_impact := -INF
	var pressure := 0.0
	var next_reaction := 0.0
	var count := 0
	var hard_count := 0
	var last_swing := Retaliation.NONE


var stage := Stage.IDLE
var _take: BaysideTake
var _rules: FilmingAngerRules
var _bumps: Dictionary[BaysideCastActor, Bumps] = {}
var _now := 0.0
var _officer: BaysideCastActor
var _ordered_at := 0.0
var _order_position := Vector3.ZERO
var _still := 0.0
var _next_route := 0.0
var _next_baton := 0.0
var _ignored_order := false
var _grab_escalated := false
var _striker: BaysideCastActor
var _swing := Retaliation.NONE
var _swing_at := 0.0
var _last_hit := -INF
var _hits_taken := 0
var _ending := Ending.ARRESTED
var _ending_at := 0.0
var _ending_detail := ""


func _init(take: BaysideTake, rules: FilmingAngerRules) -> void:
	_take = take
	_rules = rules


func accept_bump(
	actor: BaysideCastActor, effort: float, speed: float, deliberate := false
) -> float:
	if stage >= Stage.ARREST:
		return 0.0
	var bump := _bumps.get(actor) as Bumps
	if not bump:
		bump = Bumps.new()
		_bumps[actor] = bump
	var leaning := _now - bump.last_touch < CONTACT_GAP
	var gap := _now - bump.last_impact
	bump.last_touch = _now
	if gap < (CONTACT_GAP if deliberate else _rules.bump_interval):
		return 0.0
	if not deliberate and leaning and (effort < 6.0 or gap < _rules.sustained_shove_interval):
		return 0.0
	var force := maxf(speed, effort * 0.62)
	var recent := gap <= _rules.bump_memory
	var hard := force >= FAST_BUMP
	var weight := 1.6 if hard else 1.0
	bump.pressure = (maxf(0.0, bump.pressure - maxf(0.0, gap - 2.2) * 0.48) if recent else 0.0)
	bump.pressure += weight
	bump.count = (bump.count if recent else 0) + 1
	bump.hard_count = (bump.hard_count if recent else 0) + int(hard)
	bump.last_impact = _now
	return force


func react_to_shopper(actor: BaysideCastActor, person: FilmingAnger, force: float) -> void:
	if stage != Stage.IDLE or is_instance_valid(_officer):
		return
	var bump := _bumps[actor]
	var reaction := Retaliation.NONE
	if bump.pressure >= 2.55 and retaliates(person):
		reaction = Retaliation.SHOVE
		if bump.count >= _rules.shoves_to_punch or bump.hard_count >= _rules.shoves_to_punch - 1:
			reaction = Retaliation.PUNCH
	if person.temperament == Temperament.VOLATILE:
		if bump.pressure >= 4.45:
			reaction = Retaliation.PUNCH
		if bump.pressure >= 6.35 and force >= FAST_BUMP:
			match person.weapon:
				Weapon.BLADE:
					reaction = Retaliation.BLADE
				Weapon.FIREARM:
					reaction = Retaliation.SHOT
	if reaction != Retaliation.NONE and _try_swing(actor, reaction):
		return
	if not actor.speaking() and not actor.using_device() and actor != _striker:
		actor.attend_to(_take._player.camera, 0.40, 0.03)
		actor.mood("alert" if person.temperament == Temperament.PATIENT else "irritated")
		var gesture := "flinch" if force >= FAST_BUMP else "shake"
		actor.gesture(gesture, 0.56)


func react_to_officer(actor: BaysideCastActor, force: float) -> void:
	if actor == _officer and stage in [Stage.ORDERED, Stage.PURSUIT]:
		if not _grab_escalated and _now - _ordered_at >= 0.24 and force >= 2.1:
			_ignored_order = true
		return
	if stage != Stage.IDLE or _officer:
		return
	if _bumps[actor].pressure >= _rules.police_bump_limit:
		_officer = actor
	elif not actor.speaking():
		actor.attend_to(_take._player.camera, 0.70, 0.02)
		actor.mood("firm")
		actor.gesture("stop", 0.65)


func officer_grabbed(actor: BaysideCastActor) -> void:
	_take._player.hands.release()
	if _grab_escalated or stage >= Stage.ARREST:
		return
	_grab_escalated = true
	_ignored_order = false
	_officer = actor
	if stage != Stage.PURSUIT:
		_striker = null
		_next_baton = _now
		_next_route = _now
		_officer.halt()
		_officer.face(_take._player.global_position)
		_take._intervention.begin_player_conflict(_officer)
	_begin_pursuit("player_officer_grabbed")


func advance(delta: float) -> void:
	_now += delta
	if stage == Stage.ENDING:
		if _now >= _ending_at:
			_take.finish_conflict(ENDING_TITLES[_ending], _ending_detail)
		return
	if stage == Stage.IDLE and _officer:
		_order_stop()
	if _ignored_order:
		_take._audio.play_impact("report", _officer.chest())
		_end(Ending.DEAD, "Shot during the police confrontation")
		return
	if _striker:
		_take._record_highlight("retaliation", FilmingHighlights.Kind.REACTION, [_striker], delta)
		if _now >= _swing_at:
			_land_swing()
	match stage:
		Stage.ORDERED:
			_advance_order(delta)
		Stage.PURSUIT:
			_advance_pursuit(delta)
		Stage.ARREST:
			if _take._intervention.dialogue.scene.is_empty():
				_take._audio.play_impact("cuffs", _officer.chest())
				_end(Ending.ARRESTED, "Taken into custody by Bayside Police")


func detaining() -> bool:
	return is_instance_valid(_officer)


func pressure_on(actor: BaysideCastActor) -> float:
	var bump := _bumps.get(actor) as Bumps
	return bump.pressure if bump and _now - bump.last_impact <= _rules.bump_memory else 0.0


func shoves_on(actor: BaysideCastActor) -> int:
	var bump := _bumps.get(actor) as Bumps
	return bump.count if bump and _now - bump.last_impact <= _rules.bump_memory else 0


static func retaliates(person: FilmingAnger) -> bool:
	return person.temperament >= Temperament.IRRITABLE


func defend_shopper(actor: BaysideCastActor, person: FilmingAnger) -> bool:
	if not retaliates(person) or not _can_reach(actor, STRIKE_REACH):
		return false
	var reaction := (
		Retaliation.PUNCH if person.temperament == Temperament.VOLATILE else Retaliation.SHOVE
	)
	return _try_swing(actor, reaction)


func _try_swing(actor: BaysideCastActor, reaction: Retaliation) -> bool:
	if stage != Stage.IDLE or _officer or _striker:
		return false
	var bump := _bumps.get(actor) as Bumps
	if not bump:
		bump = Bumps.new()
		_bumps[actor] = bump
	var escalated := bump.last_swing == Retaliation.SHOVE and reaction == Retaliation.PUNCH
	if _now < bump.next_reaction and not escalated:
		return false
	bump.next_reaction = _now + 1.05
	bump.last_swing = reaction
	if not _take._police_call.allows_line(actor):
		_take._police_call.stop()
	_schedule(actor, reaction)
	return true


func _order_stop() -> void:
	stage = Stage.ORDERED
	_ordered_at = _now
	_order_position = _take._player.global_position
	_striker = null
	_officer.halt()
	_officer.face(_order_position)
	_take._intervention.begin_player_conflict(_officer)
	_take._intervention.dialogue.play("player_stop")
	_take.direction_changed.emit("Stand still.", "", -1.0)


func _advance_order(delta: float) -> void:
	var player := _take._player
	var travel := player.global_position - _order_position
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	if _now - _ordered_at < ORDER_GRACE:
		return
	if speed > 4.7 or Vector2(travel.x, travel.z).length() > 2.55:
		_begin_pursuit("player_pursuit")
		return
	var close := _follow_player(delta, 1.55, 2.85)
	_still = _still + delta if close and speed < 0.80 else 0.0
	if _still >= STILL_TIME and _take._intervention.dialogue.scene.is_empty():
		stage = Stage.ARREST
		player.lock_movement()
		_officer.gesture("detain", 1.55)
		_take._intervention.dialogue.play("player_arrest")


func _begin_pursuit(scene: String) -> void:
	stage = Stage.PURSUIT
	_officer.set_prop("baton", Color("#344354"))
	_take._intervention.dialogue.play(scene)
	_take.direction_changed.emit("Police pursuit", "", -1.0)


func _advance_pursuit(delta: float) -> void:
	if _striker == _officer:
		_follow_player(delta, 0.80, PURSUIT_PACE)
		return
	if _follow_player(delta, 1.18, PURSUIT_PACE) and _now >= _next_baton:
		_next_baton = _now + 0.90
		_schedule(_officer, Retaliation.BATON)


func _follow_player(delta: float, reach: float, pace: float) -> bool:
	var at := _take._player.global_position
	if _can_reach(_officer, reach):
		_officer.halt()
		_officer.face(at)
		_next_route = _now
		return true
	if _now >= _next_route:
		var offset := at - _officer.global_position
		offset.y = 0.0
		var goal := at - offset.normalized() * reach * 0.7
		goal.y = _officer.global_position.y
		if _can_reach(_officer, 8.0):
			_next_route = _now + 0.12
			_officer.route(PackedVector3Array([Vector3(at.x, goal.y, at.z)]), pace)
		else:
			_next_route = _now + 0.42
			_take._intervention.route_responder(_officer, goal, pace)
		_officer.look_at_node(_take._player.camera)
	_officer.advance_walk(delta)
	return false


func _schedule(actor: BaysideCastActor, reaction: Retaliation) -> void:
	_striker = actor
	_swing = reaction
	_swing_at = _now + SWING_TIME
	actor.attend_to(_take._player.camera, 1.0, 0.0)
	actor.mood("firm" if actor == _officer else "irritated")
	actor.gesture("push_back" if reaction == Retaliation.SHOVE else "swing", 0.60)


func _land_swing() -> void:
	var actor := _striker
	_striker = null
	if not _can_reach(actor, STRIKE_REACH):
		return
	match _swing:
		Retaliation.SHOVE:
			_take._audio.play_impact("thud", actor.chest())
			_take._player.react_to_impact(actor.head(), CameramanEffects.Hit.SHOVE)
		Retaliation.PUNCH, Retaliation.BATON:
			var baton := _swing == Retaliation.BATON
			var hit := CameramanEffects.Hit.BATON if baton else CameramanEffects.Hit.PUNCH
			_take._audio.play_impact("whack" if baton else "thud", actor.chest())
			_take._player.react_to_impact(actor.head(), hit)
			_hits_taken = 1 if _now - _last_hit > 12.0 else _hits_taken + 1
			_last_hit = _now
			if _hits_taken >= HITS_TO_KNOCKOUT:
				var detail := (
					"Knocked out during the pursuit"
					if actor == _officer
					else "Knocked out in a fight"
				)
				_end(Ending.KNOCKED_OUT, detail)
		Retaliation.BLADE, Retaliation.SHOT:
			var fired := _swing == Retaliation.SHOT
			_take._audio.play_impact("report" if fired else "cut", actor.chest())
			_end(
				Ending.DEAD,
				"Shot during a confrontation" if fired else "Stabbed during a confrontation"
			)


func _can_reach(actor: BaysideCastActor, distance: float) -> bool:
	var to := _take._player.global_position
	return (
		actor.global_position.distance_squared_to(to) <= distance * distance
		and BaysideIntervention._clear_sight(actor, actor.head(), to + Vector3.UP * 1.05)
	)


func _end(ending: Ending, detail: String) -> void:
	stage = Stage.ENDING
	_ending = ending
	_ending_detail = detail
	_ending_at = _now + ENDING_TIME
	_take._intervention.begin_player_conflict()
	_take._intervention.dialogue.stop()
	_take._player.end_recording(ending != Ending.ARRESTED)
	_take.direction_changed.emit("", "", -1.0)
