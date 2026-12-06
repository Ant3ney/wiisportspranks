class_name BaysideIntervention
extends RefCounted

const Tier := FilmingAngerRules.Tier
const NPC := preload("res://gameplay/npc/npc_actor.tscn")
const RESIDENTS := preload("res://data/npc/presets/residents.tres")
const STORY_AUDIO := "res://assets/audio/bayside"
const APPROACH_DISTANCE := 3.20
const REACTION_CAUSES := ["filming", "bump", "cart", "spill"]
const HAND_PRIORITY := {
	"hands_item_grab": 1,
	"hands_cart_grab": 2,
	"hands_cart_shove": 3,
	"hands_item_throw": 3,
	"hands_grab": 4,
	"hands_pull": 5,
	"hands_shove": 6,
}
const Highlight := FilmingHighlights.Kind

enum Mode {AUTHORED, COMPLAINT, HARASSMENT, WARNING, INTERVIEW, ESCORT, OUTRO, COMPLETE, DETENTION}
enum Response { DISPATCHED, APPROACHING, WITH_CREW, MONITORING, RESOLVED }


class Dispatch:
	var kind: FilmingAngerRules.Tier
	var reported_at: Vector3
	var cause: String
	var caller: BaysideCastActor
	var actor: BaysideCastActor
	var state := Response.DISPATCHED
	var calls := 1
	var due: float
	var visited := false
	var target := Vector3.INF
	var retry_at := 0.0
	var yielded_at := -INF
	var warning_at := -INF

	func _init(
		service: FilmingAngerRules.Tier, at: Vector3, reason: String, arrival: float
	) -> void:
		kind = service
		reported_at = at
		cause = reason
		due = arrival


class Complaint:
	var actor: BaysideCastActor
	var id: String
	var tier: FilmingAngerRules.Tier
	var cause: String
	var subject: String
	var queued_at: float

	func _init(
		speaker: BaysideCastActor,
		shopper_id: String,
		severity: FilmingAngerRules.Tier,
		why: String,
		who: String,
		now: float
	) -> void:
		actor = speaker
		id = shopper_id
		tier = severity
		cause = why
		subject = who
		queued_at = now


var mode := Mode.AUTHORED
var dialogue: FilmingConversation
var harassment: BaysideHarassment
var resolution := Tier.CALM
var cases: Dictionary[FilmingAngerRules.Tier, Dispatch] = {}
var _take: BaysideTake
var _rules: FilmingAngerRules
var _routes := BaysideAuthorityRoutes.new()
var _held: Array[BaysideCastActor] = []
var _speakers: Dictionary[String, Node3D] = {}
var _now := 0.0
var _active: Dispatch
var _complaint: Complaint
var _complaint_cause := ""
var _recent_hand_lines: Dictionary[String, float] = {}
var _escort_elapsed := 0.0
var _escort_last_progress := Vector3.ZERO
var _guest: BaysideCastActor


func _init(take: BaysideTake, settings: FilmingAngerRules) -> void:
	_take = take
	_rules = settings
	dialogue = _load_scenes()
	dialogue.line_ready = _foreground_ready
	harassment = BaysideHarassment.new(take, self, settings)
	dialogue.captions_changed.connect(take.captions_changed.emit)
	dialogue.edit_reached.connect(take._audio.play_edit)
	dialogue.line_started.connect(_line)
	dialogue.speaker_cut.connect(_cut)
	dialogue.cue_reached.connect(_cue)


func held() -> Array[BaysideCastActor]:
	return _held


func continue_simulation() -> void:
	if mode == Mode.COMPLETE:
		_resume_story()


func travelers() -> Array[Vector3]:
	var points: Array[Vector3] = []
	for arrival: Dispatch in cases.values():
		if is_instance_valid(arrival.actor):
			points.append(arrival.actor.global_position)
	return points


func guard_at(actor: BaysideCastActor) -> Dispatch:
	var guard := cases.get(Tier.CALL_SECURITY) as Dispatch
	return guard if guard and guard.actor == actor and guard.state != Response.RESOLVED else null


func is_police(actor: BaysideCastActor) -> bool:
	var police := cases.get(Tier.CALL_POLICE) as Dispatch
	return police != null and police.actor == actor


func begin_player_conflict(officer: BaysideCastActor = null) -> void:
	if mode == Mode.DETENTION:
		return
	dialogue.stop()
	_take._police_call.stop()
	if mode == Mode.HARASSMENT:
		harassment.release()
	if not _take.free_play:
		_take._cancel_story()
	for arrival: Dispatch in cases.values():
		if is_instance_valid(arrival.actor):
			arrival.actor.halt()
	_active = null
	_complaint = null
	_speakers.clear()
	_held = _take._crew()
	if officer:
		_speakers["authority"] = officer
		dialogue.name_speaker("authority", "Officer")
	mode = Mode.DETENTION


func route_responder(actor: BaysideCastActor, target: Vector3, pace: float) -> void:
	_plan(actor, target, pace)


func can_request(kind: FilmingAngerRules.Tier) -> bool:
	if mode >= Mode.INTERVIEW:
		return false
	return (
		_take.free_play
		or (
			not _take._story_ending()
			and (kind != Tier.CALL_SECURITY or not _take._story_security_present())
		)
	)


func request(
	kind: FilmingAngerRules.Tier,
	caller: BaysideCastActor,
	at: Vector3,
	cause: String,
	knowledge := BaysidePoliceCall.Knowledge.UNKNOWN
) -> bool:
	if not can_request(kind):
		return false
	var existing := cases.get(kind) as Dispatch
	if existing and (existing.state != Response.RESOLVED or not _take.free_play):
		existing.calls += 1
		return existing.state != Response.RESOLVED
	var delay := _rules.police_delay if kind == Tier.CALL_POLICE else _rules.security_delay
	var arrival := Dispatch.new(
		kind, at, cause, _take._escalation.now + delay + _rules.call_seconds
	)
	arrival.caller = caller
	if existing and is_instance_valid(existing.actor):
		arrival.actor = existing.actor
		arrival.actor.halt()
	cases[kind] = arrival
	caller.look_at_point(at)
	if kind == Tier.CALL_POLICE:
		_take._police_call.start(caller, cause, knowledge)
	return true


func offer_complaint(id: String, tier: FilmingAngerRules.Tier) -> bool:
	if mode != Mode.AUTHORED or _complaint:
		return false
	if not _take.free_play and _take._story_ending():
		return false
	var person := _take._escalation.people[id]
	_complaint = Complaint.new(
		_take._shoppers.actor(id), id, tier, person.last_cause, person.subject, _now
	)
	return true


func offer_hand_complaint(actor: BaysideCastActor, id: String, cause: String) -> void:
	if mode > Mode.ESCORT:
		return
	var priority: int = HAND_PRIORITY[cause]
	if _complaint and int(HAND_PRIORITY.get(_complaint.cause, 0)) >= priority:
		return
	var key := "%d/%s" % [actor.get_instance_id(), cause]
	if _now - _recent_hand_lines.get(key, -INF) < 3.6:
		return
	_complaint = Complaint.new(actor, id, Tier.OBJECT, cause, "camera", _now)


func advance(delta: float, now: float) -> bool:
	_now = now
	if mode < Mode.INTERVIEW:
		_advance_responses(delta)
	_record_activity(delta)
	match mode:
		Mode.AUTHORED:
			_select_interruption()
		Mode.COMPLAINT, Mode.WARNING:
			dialogue.advance(delta)
			if dialogue.scene.is_empty():
				_resume_story()
		Mode.HARASSMENT:
			dialogue.advance(delta)
			if not harassment.advance(delta, now):
				_resume_story()
		Mode.INTERVIEW:
			dialogue.advance(delta)
			if dialogue.scene.is_empty():
				_begin_escort()
		Mode.ESCORT:
			_escort(delta)
		Mode.OUTRO:
			_outro(delta)
		Mode.DETENTION:
			dialogue.advance(delta)
	return mode != Mode.AUTHORED


func _record_activity(delta: float) -> void:
	for arrival: Dispatch in cases.values():
		if not is_instance_valid(arrival.actor):
			continue
		var actors: Array[BaysideCastActor] = [arrival.actor]
		if arrival == _active and mode in [Mode.WARNING, Mode.INTERVIEW, Mode.ESCORT]:
			actors.append(_take._dex)
			if dialogue.flags.get("ricky_near", false):
				actors.append(_speakers["ricky"] as BaysideCastActor)
			if mode != Mode.ESCORT and dialogue.flags.get("witness", false):
				actors.append(_speakers["witness"] as BaysideCastActor)
		elif (
			mode >= Mode.INTERVIEW
			or arrival.state != Response.APPROACHING
			or not arrival.actor.walking()
		):
			continue
		if arrival.kind == Tier.CALL_POLICE:
			_take._record_highlight("police", Highlight.POLICE, actors, delta)
		else:
			_take._record_highlight("security", Highlight.SECURITY, actors, delta)
	if mode == Mode.COMPLAINT:
		var actor := _speakers["customer"] as BaysideCastActor
		_take._record_highlight("complaint_" + _complaint_cause, Highlight.REACTION, [actor], delta)


func debug_status() -> String:
	var status := PackedStringArray([Mode.keys()[mode] + "  " + dialogue.scene])
	if mode == Mode.HARASSMENT:
		status.append(" / ".join(harassment.joined))
	for arrival: Dispatch in cases.values():
		var name := "Police" if arrival.kind == Tier.CALL_POLICE else "Security"
		var phase: String = Response.keys()[arrival.state]
		if arrival.state == Response.DISPATCHED:
			phase += " %.1fs" % maxf(0.0, arrival.due - _now)
		status.append("%s %s (%d reports)" % [name, phase, arrival.calls])
	if _complaint and is_instance_valid(_complaint.actor):
		status.append("Complaint from " + String(_complaint.actor.name))
	return "  |  ".join(status)


func _advance_responses(delta: float) -> void:
	for kind: FilmingAngerRules.Tier in cases.keys():
		var arrival := cases[kind]
		if arrival == _active:
			continue
		if (
			kind == Tier.CALL_SECURITY
			and not _take.free_play
			and _take._story_security_present()
			and arrival.state < Response.MONITORING
		):
			arrival.state = Response.RESOLVED
			if arrival.actor:
				_plan(arrival.actor, BaysideShoppers.at(169.0, 128.9), 1.38)
		match arrival.state:
			Response.DISPATCHED:
				if _now >= arrival.due:
					if not is_instance_valid(arrival.actor):
						arrival.actor = _spawn(kind)
					arrival.state = Response.APPROACHING
			Response.APPROACHING, Response.WITH_CREW:
				_approach(arrival, delta)
			Response.MONITORING:
				_monitor(arrival, delta)
			Response.RESOLVED:
				if arrival.actor:
					arrival.actor.advance_walk(delta)


func _spawn(kind: FilmingAngerRules.Tier) -> BaysideCastActor:
	var police := kind == Tier.CALL_POLICE
	var rng := RandomNumberGenerator.new()
	rng.seed = 70804 if police else 51230
	var parts := {
		&"body": &"regular" if police else &"broad",
		&"hair": &"crop" if police else &"bald",
		&"top": &"polo",
		&"bottom": &"chinos",
		&"outfit": &"linen" if police else &"pool",
		&"accessory": &"cap" if police else &"none"
	}
	var look := NpcKit.starter().generator.make_look(rng, RESIDENTS, parts)
	var label := "BaysideOfficer" if police else "FloorSecurity"
	var at := BaysideShoppers.at(187.0, 116.0) if police else BaysideShoppers.at(169.0, 128.9)
	var actor := BaysideCastActor.place(_take, label, NPC, at, look)
	actor.return_to_mark_on_push = true
	actor.footstep.connect(_take._audio.step)
	var voice := actor.get_node("Voice") as AudioStreamPlayer3D
	voice.tree_exiting.connect(voice.stop)
	var uniform := BaysideMeshes.new(actor)
	uniform.rounded_box(Vector3(-0.13, 1.00, 0.17), Vector3(0.08, 0.08, 0.018), Color("#edc97d"))
	uniform.label("POLICE" if police else "SECURITY", Vector3(0.0, 0.91, 0.191), 0.048)
	uniform.finish()
	return actor


func _approach(arrival: Dispatch, delta: float) -> void:
	var actor := arrival.actor
	var dex := _take._dex
	var at := actor.position
	if not arrival.visited and at.distance_to(arrival.reported_at) <= APPROACH_DISTANCE:
		arrival.visited = true
	var focus := dex.position if arrival.visited else arrival.reported_at
	if arrival.visited and _can_speak_to(actor, dex, APPROACH_DISTANCE):
		if arrival.state != Response.WITH_CREW:
			_take._escalation.authority_arrived(actor)
			arrival.yielded_at = _now
		arrival.state = Response.WITH_CREW
		actor.halt()
		actor.attend_to(dex, 0.85, 0.0)
		return
	arrival.state = Response.APPROACHING
	if _now >= arrival.retry_at:
		var toward_actor := at - focus
		toward_actor.y = 0.0
		if not actor.walking() or arrival.target.distance_to(focus) > 1.65:
			if arrival.visited:
				_plan_conversation_spot(actor, dex, toward_actor)
			else:
				_plan(actor, focus + toward_actor.normalized() * 1.1, 2.25)
			arrival.target = focus
		arrival.retry_at = _now + 1.0
	actor.look_at_node(dex)
	actor.advance_walk(delta)


func _monitor(arrival: Dispatch, delta: float) -> void:
	arrival.actor.advance_walk(delta)
	if arrival.kind != Tier.CALL_SECURITY or _police_pending():
		return
	var more := _take._escalation.local_disruption(_take._dex.position, arrival.warning_at)
	var original := _take._escalation.local_disruption(arrival.reported_at, arrival.warning_at)
	more = maxf(more, original)
	if (
		more >= _rules.police_after_guard_warning
		and _rules.allow_police
		and can_request(Tier.CALL_POLICE)
	):
		var actor := arrival.actor
		request(Tier.CALL_POLICE, actor, arrival.reported_at, "continued disturbance")
	elif (
		more >= _rules.disruption_after_guard_warning
		and _now - arrival.warning_at >= _rules.guard_followup_delay
		and can_request(Tier.CALL_SECURITY)
	):
		arrival.state = Response.APPROACHING
		arrival.retry_at = _now
		arrival.target = Vector3.INF


func _select_interruption() -> void:
	for kind: FilmingAngerRules.Tier in [Tier.CALL_POLICE, Tier.CALL_SECURITY]:
		var arrival := cases.get(kind) as Dispatch
		if not arrival or arrival.state != Response.WITH_CREW:
			continue
		if not can_request(kind):
			arrival.state = Response.MONITORING
			arrival.warning_at = _now
			continue
		var removing := kind == Tier.CALL_POLICE or _should_escort(arrival)
		if not removing and not _take._story_can_pause():
			continue
		if _take._dialogue.talking() and _now - arrival.yielded_at < _rules.story_yield_seconds:
			return
		_begin_response(arrival, removing)
		return
	if _complaint and HAND_PRIORITY.has(_complaint.cause):
		if _complaint_ready():
			_begin_complaint()
			return
		if _complaint:
			return
	if _take._can_pause_for_contact():
		var reporter := harassment.next_reporter(_now)
		if not reporter.is_empty():
			_complaint = null
			_pause_story()
			mode = Mode.HARASSMENT
			harassment.begin(reporter, _now)
			return
	if _complaint_ready():
		_begin_complaint()


func _complaint_ready() -> bool:
	if not _complaint:
		return false
	var actor := _complaint.actor
	var wait := _now - _complaint.queued_at
	if (
		not is_instance_valid(actor)
		or wait > 7.0
		or actor.position.distance_to(_take._player.position) > 5.5
	):
		_complaint = null
		return false
	if actor.using_device() or actor == _take._conflict._striker:
		return false
	if HAND_PRIORITY.has(_complaint.cause):
		return (
			_take._can_pause_for_contact()
			and (
				(not actor.speaking() and not _take._dialogue.talking())
				or (wait >= 0.55 and _take._dialogue.talking())
			)
		)
	return (
		_take._story_can_pause()
		and not actor.speaking()
		and (not _take._dialogue.talking() or wait >= _rules.story_yield_seconds)
	)


func _should_escort(arrival: Dispatch) -> bool:
	if _police_pending():
		return false
	return (
		is_finite(arrival.warning_at)
		or (
			maxf(
				_take._escalation.local_disruption(arrival.reported_at),
				_take._escalation.local_disruption(_take._dex.position)
			)
			>= _rules.escort_disruption
		)
	)


func _police_pending() -> bool:
	var police := cases.get(Tier.CALL_POLICE) as Dispatch
	return police != null and police.state != Response.RESOLVED


func _begin_complaint(hold_story := true) -> void:
	var complaint := _complaint
	_complaint = null
	var actor := complaint.actor
	if hold_story:
		_pause_story()
		if not actor in _held:
			_held.append(actor)
		actor.stand()
		mode = Mode.COMPLAINT
	_bind_complainant(complaint)
	_speakers["subject"] = _take._dex
	dialogue.flags["dex_near"] = actor.position.distance_to(_take._dex.position) < 5.0
	var scene := "question"
	if HAND_PRIORITY.has(complaint.cause):
		scene = complaint.cause
		_recent_hand_lines["%d/%s" % [actor.get_instance_id(), scene]] = _now
	elif complaint.tier >= Tier.WARN:
		scene = "warn"
		_take._escalation.warning_to(complaint.id)
	elif complaint.tier >= Tier.OBJECT:
		scene = "object"
	if complaint.cause in REACTION_CAUSES:
		if scene == "warn" and complaint.cause not in ["filming", "bump"]:
			scene = "object"
		scene += "_" + complaint.cause
	if complaint.subject == "camera":
		_speakers["subject"] = _take._player.camera
	var person := _take._escalation.people.get(complaint.id) as FilmingAnger
	if person:
		if complaint.tier >= Tier.WARN and HAND_PRIORITY.has(complaint.cause):
			_take._escalation.warning_to(complaint.id)
		person.expressed = complaint.tier
		person.expressed_cause = complaint.cause
		person.last_reaction = _now
	_complaint_cause = complaint.cause
	dialogue.play(scene)


func _bind_complainant(complaint: Complaint) -> void:
	var actor := complaint.actor
	if actor in _take._crew():
		var voice := "dex" if actor == _take._dex else "ricky"
		_speakers["customer"] = actor
		dialogue.voice_speaker("customer", voice)
		dialogue.name_speaker("customer", voice.capitalize())
	elif _take._shoppers.people.has(complaint.id):
		_bind_shopper("customer", complaint.id)
	else:
		var guard := guard_at(actor) != null
		_speakers["customer"] = actor
		dialogue.voice_speaker("customer", "guard" if guard else "shopper_male")
		dialogue.name_speaker("customer", "Security" if guard else String(actor.name).capitalize())


func _begin_response(arrival: Dispatch, removing: bool) -> void:
	_active = arrival
	if _complaint and not HAND_PRIORITY.has(_complaint.cause):
		_complaint = null
	_speakers["authority"] = arrival.actor
	_speakers["dex"] = _take._dex
	var crew := _take._crew()
	dialogue.flags["ricky"] = crew.size() > 1
	dialogue.flags["ricky_near"] = (
		crew.size() > 1 and arrival.actor.position.distance_to(crew[1].position) < 8.0
	)
	if crew.size() > 1:
		_speakers["ricky"] = crew[1]
	var police := arrival.kind == Tier.CALL_POLICE
	dialogue.flags["police"] = police
	dialogue.name_speaker("authority", "Officer" if police else "Security")
	dialogue.flags["filming"] = arrival.cause == "filming"
	var caller := arrival.caller
	dialogue.flags["witness"] = (
		is_instance_valid(caller) and _can_speak_to(arrival.actor, caller, 5.0)
	)
	if dialogue.flags["witness"]:
		_speakers["witness"] = caller
		dialogue.name_speaker("witness", _take._story_names.get(String(caller.name), "Shopper"))
		var person := _take._shoppers.people.get(String(caller.name)) as BaysideShoppers.Shopper
		dialogue.voice_speaker("witness", person.voice if person else "guard")
	arrival.actor.halt()
	if removing:
		mode = Mode.INTERVIEW
		if not _take.free_play:
			resolution = arrival.kind
			_take._cancel_story()
		_held = crew
		dialogue.play("police_escort" if police else "security_escort")
		_take.direction_changed.emit("Film what happens next.", "", -1.0)
	else:
		_pause_story()
		mode = Mode.WARNING
		dialogue.play("security_warning")
	if dialogue.flags["witness"] and not caller in _held:
		_held.append(caller)
		caller.stand()


func _pause_story() -> void:
	if not _take.free_play:
		_take._dialogue.suspend()
		_held = _take._story_cast.duplicate()
		if _take._cart_pranks:
			for actor in _take._cart_pranks.held():
				if not actor in _held:
					_held.append(actor)
		for actor in _held:
			actor.stand()
	_take.direction_changed.emit("", "", -1.0)


func _resume_story() -> void:
	if mode == Mode.WARNING:
		_active.state = Response.MONITORING
		_active.warning_at = _now
		_plan(_active.actor, _active.actor.position + _active.actor.global_basis.z * -2.2, 1.25)
	_active = null
	_guest = null
	_speakers.clear()
	_held.clear()
	mode = Mode.AUTHORED
	_take._dialogue.resume()


func _begin_escort() -> void:
	mode = Mode.ESCORT
	_held = _take._crew()
	_escort_last_progress = _take._dex.position
	_set_escort_routes()
	dialogue.play("walkout")
	_take.direction_changed.emit("Store exit", "", -1.0)


func _set_escort_routes() -> void:
	var crew := _take._crew()
	var carts := _take.carts_in_play()
	_plan_around_carts(crew[0], BaysideShoppers.at(183.85, 116.60), 2.0, carts)
	if crew.size() > 1:
		_plan_around_carts(crew[1], BaysideShoppers.at(182.40, 116.91), 1.92, carts)
	_plan_around_carts(_active.actor, BaysideShoppers.at(176.6, 117.0), 1.72, carts)


func _plan_around_carts(
	actor: BaysideCastActor, to: Vector3, pace: float, carts: Array[BaysideShoppingCart]
) -> void:
	var path := _find_route(actor, to, carts)
	if path.is_empty():
		_plan(actor, to, pace)
	else:
		actor.route(path, pace)


func _escort(delta: float) -> void:
	var dex := _take._dex
	for actor in _take._crew():
		actor.advance_walk(delta)
	_active.actor.advance_walk(delta)
	_escort_elapsed += delta
	if dex.position.distance_to(_escort_last_progress) > 0.34:
		_escort_last_progress = dex.position
		_escort_elapsed = 0.0
	if _escort_elapsed >= 3.2 and dex.position.z < -119.5:
		_escort_elapsed = 0.0
		_set_escort_routes()
	dialogue.advance(delta)
	if dialogue.scene.is_empty() and _complaint and HAND_PRIORITY.has(_complaint.cause):
		if _complaint_ready():
			_begin_complaint(false)
	if dex.position.z > -119.65 and not dex.walking() and dialogue.scene.is_empty():
		_take.direction_changed.emit("", "", -1.0)
		_active.state = Response.RESOLVED
		if _take.free_play:
			_resume_story()
			return
		mode = Mode.OUTRO
		_guest = _take._escorted_outro_guest()
		dialogue.flags["james"] = is_instance_valid(_guest)
		if _guest:
			_speakers["james"] = _guest
		dialogue.play("outro")


func _outro(delta: float) -> void:
	if _guest:
		_guest.advance_walk(delta)
	if _take._crew().size() > 1:
		_take._crew()[1].advance_walk(delta)
	_active.actor.advance_walk(delta)
	dialogue.advance(delta)
	if not dialogue.scene.is_empty():
		return
	if _take.free_play:
		_resume_story()
		return
	mode = Mode.COMPLETE
	_take._roll = false
	_take.succeeded.emit()


func _plan(actor: BaysideCastActor, to: Vector3, pace: float) -> void:
	var path := _find_route(actor, to)
	if not path.is_empty():
		actor.route(path, pace)


func _find_route(
	actor: BaysideCastActor, to: Vector3, carts: Array[BaysideShoppingCart] = []
) -> PackedVector3Array:
	return _routes.route(
		actor.get_world_3d().direct_space_state, _take._site.store.doors, actor.position, to, carts
	)


func _plan_conversation_spot(
	actor: BaysideCastActor, dex: BaysideCastActor, toward_actor: Vector3
) -> void:
	var away := toward_actor.normalized() if not toward_actor.is_zero_approx() else Vector3.BACK
	for angle: float in [0.0, 1.05, -1.05, 2.10, -2.10, PI]:
		var wanted := dex.position + away.rotated(Vector3.UP, angle) * 1.9
		var path := _find_route(actor, wanted)
		if path.is_empty() or path[-1].distance_to(dex.position) > APPROACH_DISTANCE:
			continue
		var eyes := path[-1] + Vector3.UP * actor.head_height
		if _clear_sight(actor, eyes, dex.head()):
			actor.route(path, 2.25)
			return


func _line(
	row: Dictionary, stream: AudioStream, mouth: Array, offset: float, duration: float
) -> void:
	var actor := _resolve_actor(row["speaker"]) as BaysideCastActor
	var target := _resolve_actor(row.get("look", ""))
	_take._perform_line(actor, row, stream, mouth, offset, duration, true)
	if is_instance_valid(target):
		actor.attend_to(target, 0.70, 0.045)
		if target is BaysideCastActor and not target.speaking() and not target.walking():
			target.attend_to(actor, 0.25, 0.14)
	elif row.get("look", "") == "exit":
		actor.look_at_point(BaysideShoppers.at(173.0, 119.0) + Vector3.UP * 1.5)


func _cut(id: String) -> void:
	var actor := _resolve_actor(id) as BaysideCastActor
	if actor:
		actor.cut_speech()


func _foreground_ready(line: Dictionary) -> bool:
	return _take._police_call.allows_line(_resolve_actor(line["speaker"]))


func _cue(id: String) -> void:
	if id == "heard_bump_report" and mode == Mode.HARASSMENT:
		harassment.accept_report()


func _bind_shopper(slot: String, id: String) -> void:
	var person := _take._shoppers.people[id]
	_speakers[slot] = person.actor
	dialogue.name_speaker(slot, _take._story_names.get(id, id.capitalize()))
	dialogue.voice_speaker(slot, person.voice)


func _resolve_actor(id: String) -> Node3D:
	match id:
		"dex":
			return _take._dex
		"camera":
			return _take._player.camera
	return _speakers.get(id)


func _load_scenes() -> FilmingConversation:
	var scenes: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://data/bayside/authority_dialogue.json")
	)
	var recordings: Dictionary = {}
	var mouths: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://data/bayside/authority_mouth.json")
	)
	for take: String in ["first_day", "on_your_side"]:
		var folder := STORY_AUDIO if take == "first_day" else STORY_AUDIO.path_join(take)
		var base := "res://data/bayside/" + take
		var source: Dictionary = JSON.parse_string(
			FileAccess.get_file_as_string(base + "_dialogue.json")
		)
		var track: Dictionary = JSON.parse_string(
			FileAccess.get_file_as_string(base + "_mouth.json")
		)
		mouths.merge(track)
		for rows: Array in source.values():
			for row: Dictionary in rows:
				if row.has("id"):
					recordings[row["id"]] = {
						"text": row["text"], "tone": row["tone"], "audio_folder": folder
					}
	for rows: Array in scenes.values():
		for row: Dictionary in rows:
			if row.has("clip"):
				var clip: String = row["clip"]
				row["id"] = clip
				row.merge(recordings[clip])
			elif row.get("voice", "") == "shopper":
				row["voice_variant"] = true
	var names := {
		"dex": "Dex",
		"ricky": "Ricky",
		"james": "James",
		"authority": "Security",
		"customer": "Shopper"
	}
	return FilmingConversation.new(scenes, names, STORY_AUDIO.path_join("authority"), mouths)


static func _can_speak_to(from: BaysideCastActor, to: BaysideCastActor, distance: float) -> bool:
	if from.position.distance_squared_to(to.position) > distance * distance:
		return false
	return _clear_sight(from, from.head(), to.head())


static func _clear_sight(actor: BaysideCastActor, from: Vector3, to: Vector3) -> bool:
	var mask := NpcWalker.WORLD_LAYER | NpcWalker.CART_LAYER
	var ray := PhysicsRayQueryParameters3D.create(from, to, mask)
	return actor.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
