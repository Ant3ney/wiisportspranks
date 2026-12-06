class_name BaysideHarassment
extends RefCounted

enum Phase { IDLE, WARNING, WALKING, REPORTING, DEFENDING, RETURNING }

const WARNING_GAP := 2.0
const MEETING_RANGE := 2.5
const FOLLOW_PROGRESS := 0.85
const WALK_PACE := 1.78


class Detour:
	var actor: BaysideCastActor
	var home: Vector3
	var route: PackedVector3Array
	var pace: float
	var gaze: Node3D
	var look_at: Vector3
	var gaze_active: bool
	var return_to_mark: bool
	var driving: bool
	var automatic: bool

	func _init(shopper: BaysideShoppers.Shopper) -> void:
		actor = shopper.actor
		home = actor.position
		if not actor.walking() and actor._return_mark.is_finite():
			home = actor._return_mark
		route = actor._path.slice(actor.waypoint())
		pace = actor._pace
		gaze = actor.aim_node
		look_at = actor.aim_point
		gaze_active = actor.gaze_active
		return_to_mark = actor.return_to_mark_on_push
		driving = shopper.driving
		automatic = shopper.automatic
		actor.halt()
		actor.return_to_mark_on_push = false
		if shopper.cart:
			shopper.cart.set_driver(null)
		shopper.driving = false
		actor.release()


var phase := Phase.IDLE
var joined: Array[String] = []
var _take: BaysideTake
var _authority_ref: WeakRef
var _authority: BaysideIntervention:
	get:
		return _authority_ref.get_ref()
var _rules: FilmingAngerRules
var _pending: Dictionary[String, float] = {}
var _warned_at: Dictionary[String, float] = {}
var _group: Dictionary[String, Detour] = {}
var _lead := ""
var _listener := ""
var _age := 0.0
var _clock := 0.0
var _route_at := 0.0
var _left_at := 0.0
var _last_bump := -INF
var _player_at_start := Vector3.ZERO
var _meeting := Vector3.ZERO
var _will_defend := false
var _defended := false
var _reports := 0


func _init(take: BaysideTake, authority: BaysideIntervention, rules: FilmingAngerRules) -> void:
	_take = take
	_authority_ref = weakref(authority)
	_rules = rules


func note_bump(id: String, count: int, now: float) -> void:
	if phase not in [Phase.IDLE, Phase.RETURNING] and _group.has(id):
		_last_bump = now
		return
	var since: float = now - _warned_at.get(id, -INF)
	if (
		count >= _rules.shoves_to_seek_help
		and since >= WARNING_GAP
		and _near_player(_actor(id), 5.5)
	):
		_pending[id] = now


func next_reporter(now: float) -> String:
	var next := ""
	var recent := -INF
	for id: String in _pending.keys():
		var time := _pending[id]
		var actor := _actor(id)
		if (
			now - time > _rules.bump_memory
			or actor.position.distance_to(_take._player.position) > 7.0
		):
			_pending.erase(id)
		elif (
			time > recent
			and _near_player(actor, 5.5)
			and not actor.using_device()
			and actor != _take._conflict._striker
		):
			recent = time
			next = id
	return next


func seeking_help(id: String) -> bool:
	var in_chain := phase not in [Phase.IDLE, Phase.RETURNING] and _group.has(id)
	return (
		(_pending.has(id) or in_chain)
		and not BaysidePlayerConflict.retaliates(_take._escalation.people[id])
		and _take._conflict.shoves_on(_actor(id)) < _rules.shoves_to_seek_help + 2
	)


func begin(id: String, now: float) -> void:
	_clock = now
	_pending.erase(id)
	_lead = id
	_reports = 0
	_last_bump = -INF
	joined.assign([id])
	_borrow(id)
	_authority._bind_shopper("customer", id)
	var person := _take._escalation.people[id]
	var already_objected := person.expressed_cause == "bump"
	_take._escalation.warning_to(id)
	person.expressed = maxi(person.expressed, FilmingAngerRules.Tier.WARN) as FilmingAngerRules.Tier
	person.expressed_cause = "bump"
	person.last_reaction = now
	_warned_at[id] = now
	_authority.dialogue.play("warn_bump" if already_objected else "warn_bump_again")
	_step(Phase.WARNING)


func advance(delta: float, now: float) -> bool:
	_clock = now
	_age += delta
	for member in _group.values():
		if not member.actor.using_device():
			member.actor.advance_walk(delta)
	if phase != Phase.RETURNING:
		var actors: Array[BaysideCastActor] = []
		for id in joined:
			actors.append(_actor(id))
		_take._record_highlight("shove_reports", FilmingHighlights.Kind.REACTION, actors, delta)

	match phase:
		Phase.WARNING:
			if _authority.dialogue.scene.is_empty():
				if BaysidePlayerConflict.retaliates(_take._escalation.people[_lead]):
					_start_return()
				else:
					_start_report_walk()
		Phase.WALKING:
			_walk_to_listener()
		Phase.REPORTING:
			if _authority.dialogue.scene.is_empty():
				_continue_report()
		Phase.DEFENDING:
			_defend()
		Phase.RETURNING:
			if _age > 14.0 or not _group_is_walking():
				release()
				return false
	return true


func accept_report() -> void:
	if phase != Phase.REPORTING or _listener in joined:
		return
	var reporter := _take._escalation.people[_lead]
	var listener := _take._escalation.people[_listener]
	listener.hear_shove_report(reporter, _clock)
	joined.append(_listener)
	_reports += 1


func release() -> void:
	for id: String in _group:
		var member := _group[id]
		var actor := member.actor
		var shopper := _take._shoppers.people[id]
		actor.return_to_mark_on_push = member.return_to_mark
		actor.gaze_active = member.gaze_active
		if member.gaze_active:
			if is_instance_valid(member.gaze):
				actor.look_at_node(member.gaze)
			else:
				actor.look_at_point(member.look_at)
		if member.driving and shopper.cart:
			# The cart stayed where it was parked during the report.
			_take._shoppers.retrieve(id, member.route)
			shopper.automatic = member.automatic
		elif member.route.is_empty():
			actor.halt()
			if member.return_to_mark and actor.position.distance_to(member.home) > 0.30:
				actor._return_mark = member.home
				actor._return_detour = Vector3.INF
		else:
			actor.route(member.route, member.pace)
	_group.clear()
	joined.clear()
	_listener = ""
	_lead = ""
	_step(Phase.IDLE)


func _start_report_walk() -> void:
	var leader := _actor(_lead)
	var choices: Array[String] = []
	for id: String in _take._escalation.people:
		if _group.has(id):
			continue
		var candidate := _actor(id)
		if (
			candidate.is_visible_in_tree()
			and not candidate.speaking()
			and not candidate.using_device()
			and BaysideEscalation._same_area(leader.position, candidate.position)
			and candidate.position.distance_to(leader.position) < _rules.help_search_radius
		):
			choices.append(id)
	choices.sort_custom(
		func(a: String, b: String) -> bool:
			return (
				_actor(a).position.distance_squared_to(leader.position)
				< _actor(b).position.distance_squared_to(leader.position)
			)
	)
	for id: String in choices:
		var listener := _actor(id)
		var route := _meeting_route(leader, listener)
		if route.is_empty():
			continue
		_listener = id
		_meeting = route[-1]
		_borrow(id)
		leader.route(route, WALK_PACE)
		leader.look_at_node(listener)
		listener.look_at_node(leader)
		_player_at_start = _take._player.position
		_left_at = _clock
		_step(Phase.WALKING)
		return
	_start_return()


func _meeting_route(leader: BaysideCastActor, listener: BaysideCastActor) -> PackedVector3Array:
	var toward := (leader.position - listener.position).normalized()
	if toward.is_zero_approx():
		toward = listener.global_basis.z
	var carts := _take.carts_in_play()
	for angle in [0.0, 0.95, -0.95, PI]:
		var spot := listener.position + toward.rotated(Vector3.UP, angle) * 1.63
		if spot.distance_to(leader.position) < 0.68 and angle != PI:
			continue
		var path := _authority._find_route(leader, spot, carts)
		if path.is_empty():
			continue
		var at := path[-1] + Vector3.UP * leader.head_height
		if (
			path[-1].distance_to(listener.position) < MEETING_RANGE
			and BaysideIntervention._clear_sight(leader, at, listener.head())
		):
			return path
	return PackedVector3Array()


func _walk_to_listener() -> void:
	if _age > 18.0:
		_start_return()
		return
	var leader := _actor(_lead)
	var listener := _actor(_listener)
	if (
		leader.position.distance_to(_meeting) < 0.82
		and BaysideIntervention._can_speak_to(leader, listener, MEETING_RANGE)
	):
		leader.halt()
		_authority._bind_shopper("customer", _lead)
		_authority._bind_shopper("witness", _listener)
		_will_defend = (
			_player_followed()
			and BaysidePlayerConflict.retaliates(_take._escalation.people[_listener])
		)
		_authority.dialogue.flags["reported_once"] = _reports > 0
		_authority.dialogue.flags["will_defend"] = _will_defend
		_authority.dialogue.play("bump_report")
		_step(Phase.REPORTING)
		return
	if _clock < _route_at:
		return
	_route_at = _clock + 0.65
	var tail := leader
	for id: String in joined:
		if id == _lead:
			continue
		var companion := _actor(id)
		var offset := companion.position - tail.position
		if offset.length() > 1.9:
			_walk(companion, tail.position + offset.normalized() * 1.12, WALK_PACE * 1.12)
		tail = companion
	if not leader.walking():
		var path := _meeting_route(leader, listener)
		if not path.is_empty():
			_meeting = path[-1]
			leader.route(path, WALK_PACE)


func _continue_report() -> void:
	if not _listener in joined or not _player_followed():
		_start_return()
		return
	_lead = _listener
	_listener = ""
	if _will_defend:
		_defended = false
		_step(Phase.DEFENDING)
	else:
		_start_report_walk()


func _defend() -> void:
	var actor := _actor(_lead)
	if _defended:
		if _take._conflict._striker != actor:
			_start_return()
		return
	if not _near_player(actor, _rules.help_follow_distance) or _age > 2.65:
		_start_return()
		return
	if _take._conflict.defend_shopper(actor, _take._escalation.people[_lead]):
		actor.halt()
		_defended = true
		return
	if _clock >= _route_at:
		_route_at = _clock + 0.42
		var toward := _take._player.position - actor.position
		_walk(actor, _take._player.position - toward.normalized() * 0.94, 2.18)


func _start_return() -> void:
	for member in _group.values():
		var actor: BaysideCastActor = member.actor
		actor.halt()
		if actor.position.distance_to(member.home) > 0.30:
			_walk(actor, member.home, 1.85)
	_step(Phase.RETURNING)


func _group_is_walking() -> bool:
	for member in _group.values():
		if member.actor.walking():
			return true
	return false


func _walk(actor: BaysideCastActor, to: Vector3, pace: float) -> void:
	var path := _authority._find_route(actor, to, _take.carts_in_play())
	if not path.is_empty():
		if path[-1].distance_to(to) < 0.39:
			path[-1] = to
		actor.route(path, pace)


func _player_followed() -> bool:
	var actor := _actor(_lead)
	var player_at := _take._player.position
	var close := player_at.distance_to(actor.position) <= 1.65
	var stride := player_at - _player_at_start
	var toward := (actor.position - _player_at_start).normalized()
	return (
		_near_player(actor, _rules.help_follow_distance)
		and (close or _last_bump >= _left_at or stride.dot(toward) >= FOLLOW_PROGRESS)
	)


func _near_player(actor: BaysideCastActor, distance: float) -> bool:
	return (
		actor.position.distance_to(_take._player.position) <= distance
		and (BaysideIntervention._clear_sight(
			actor, actor.head(), _take._player.camera.global_position
		))
	)


func _borrow(id: String) -> void:
	var member := Detour.new(_take._shoppers.people[id])
	_group[id] = member
	if not member.actor in _authority.held():
		_authority.held().append(member.actor)


func _actor(id: String) -> BaysideCastActor:
	return _take._shoppers.actor(id)


func _step(next: Phase) -> void:
	phase = next
	_age = 0.0
	_route_at = _clock
