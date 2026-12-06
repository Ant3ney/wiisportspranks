class_name BaysideEscalation
extends RefCounted

const Role := FilmingAngerRules.Role
const Tier := FilmingAngerRules.Tier
const Temperament := FilmingAngerRules.Temperament
const Weapon := FilmingAngerRules.Weapon
const Hand := CameramanHands.Action
const SAMPLE_INTERVAL := 0.20
const SEEN := 1
const HEARD := 2
const RADIO := preload("res://assets/audio/bayside/on_your_side/radio_cue.ogg")


class Heat:
	var at: Vector3
	var value := 0.0

	func _init(position: Vector3) -> void:
		at = position


class Impact:
	var at: Vector3
	var time: float
	var amount: float

	func _init(position: Vector3, now: float, points: float) -> void:
		at = position
		time = now
		amount = points


var people: Dictionary[String, FilmingAnger] = {}
var rules: FilmingAngerRules
var now := 0.0
var _take: BaysideTake
var _authority: BaysideIntervention
var _actor_ids: Dictionary[BaysideCastActor, String] = {}
var _heat: Array[Heat] = []
var _impacts: Array[Impact] = []
var _handled_authored: Dictionary[String, bool] = {}
var _contact_at: Dictionary[int, float] = {}
var _rng := RandomNumberGenerator.new()
var _sampling := 0.0
var _radio := AudioStreamPlayer3D.new()
var _watcher := ""


func _init(take: BaysideTake, settings: FilmingAngerRules, authority: BaysideIntervention) -> void:
	_take = take
	rules = settings
	_authority = authority
	_rng.seed = 70133 + take._shoppers.people.size()
	for id: String in take._shoppers.people:
		var actor := take._shoppers.actor(id)
		if actor in take._crew():
			continue
		var patience := _rng.randf_range(rules.patience_range.x, rules.patience_range.y)
		var role := _role(id)
		var person := FilmingAnger.new(role, rules.patience_by_name.get(id, patience))
		person.temperament = rules.temperament_by_name.get(id, _temperament(id, role))
		person.weapon = rules.weapon_by_name.get(id, Weapon.NONE)
		people[id] = person
		_actor_ids[actor] = id
	_radio.stream = RADIO
	_radio.unit_size = 2.0
	_radio.max_distance = 13.0
	_radio.volume_db = -12.0
	_take.add_child(_radio)
	_radio.tree_exiting.connect(_radio.stop)


func advance(delta: float) -> void:
	now += delta
	_sampling += delta
	if _sampling < SAMPLE_INTERVAL:
		return
	var duration := _sampling
	_sampling = 0.0
	for i in range(_heat.size() - 1, -1, -1):
		_heat[i].value -= rules.community_decay * duration
		if _heat[i].value <= 0.0:
			_heat.remove_at(i)
	while not _impacts.is_empty() and now - _impacts.front().time > rules.warning_memory:
		_impacts.pop_front()
	_sample_camera(duration)
	_consider_reactions(duration)


func on_contact(body: Object, pressure: float, impact_speed: float) -> void:
	if not _take._roll or pressure < 0.75 or body == _take._player.hands.held():
		return
	var id := ""
	var at: Vector3
	var cause := "bump"
	var amount := 0.0
	var force := 0.0
	var source := _take._player.get_rid()
	var guard: BaysideIntervention.Dispatch
	if body is BaysideCastActor:
		id = _actor_ids.get(body, "")
		var police := _authority.is_police(body)
		if id.is_empty():
			guard = _authority.guard_at(body)
			if not police and not guard:
				return
		force = _take._conflict.accept_bump(body, pressure, impact_speed)
		if force <= 0.0:
			return
		amount = rules.run_bump if force >= BaysidePlayerConflict.FAST_BUMP else rules.walk_bump
		amount *= 1.0 + maxf(0.0, impact_speed - 5.0) * 0.07
		at = body.chest()
		if police:
			_take._conflict.react_to_officer(body, force)
	elif body is BaysideShoppingCart:
		if pressure < 1.15:
			return
		id = _cart_owner(body)
		cause = "cart"
		at = body.center()
		source = body.get_rid()
		amount = rules.cart_bump
	else:
		return
	_record_impact(body, at, cause, amount, id, source, guard)
	if cause == "bump" and not id.is_empty():
		_take._conflict.react_to_shopper(body, people[id], force)
		_authority.harassment.note_bump(id, _take._conflict.shoves_on(body), now)


func on_hand_contact(body: PhysicsBody3D, action: CameramanHands.Action) -> void:
	if not _take._roll or _take._conflict.stage >= BaysidePlayerConflict.Stage.ARREST:
		return
	if body is BaysideCastActor:
		_hand_on_person(body, action)
	elif body is BaysideShoppingCart:
		var thrown := action == Hand.THROW
		var cause := "hands_cart_shove" if thrown else "hands_cart_grab"
		var strength := rules.cart_bump * (1.45 if thrown else 0.60)
		var owner := _cart_owner(body)
		var at := body.center()
		if (
			not owner.is_empty()
			and not _perception(_take._shoppers.actor(owner), at, 5.0, body.get_rid())
		):
			owner = ""
		_hand_on_object(body, at, cause, strength, owner)
	elif body is RigidBody3D:
		var thrown := action == Hand.THROW
		var cause := "hands_item_throw" if thrown else "hands_item_grab"
		var strength := rules.item_throw if thrown else rules.item_grab
		var at := (
			body.global_position
			if thrown
			else _take._player.camera.global_position.lerp(body.global_position, 0.44)
		)
		_hand_on_object(body, at, cause, strength)


func _hand_on_person(actor: BaysideCastActor, action: CameramanHands.Action) -> void:
	var cause: String = ["hands_grab", "hands_pull", "hands_shove"][action]
	var strength: float = [rules.person_grab, rules.person_pull, rules.person_shove][action]
	var id: String = _actor_ids.get(actor, "")
	var guard := _authority.guard_at(actor)
	_record_impact(actor, actor.chest(), cause, strength, id, actor.get_rid(), guard)
	if action == Hand.THROW:
		_take._audio.play_impact("thud", actor.chest())
	if _authority.is_police(actor):
		if action == Hand.GRAB:
			_take._conflict.officer_grabbed(actor)
		return
	if actor == _take._police_call.caller:
		_take._police_call.stop()
	_authority.offer_hand_complaint(actor, id if not id.is_empty() else String(actor.name), cause)
	if id.is_empty():
		return
	var effort := 3.0 if action == Hand.GRAB else 5.0
	var force := _take._conflict.accept_bump(actor, effort, effort, true)
	if force > 0.0:
		_take._conflict.react_to_shopper(actor, people[id], force)
		_authority.harassment.note_bump(id, _take._conflict.shoves_on(actor), now)


func _hand_on_object(
	body: PhysicsBody3D, at: Vector3, cause: String, strength: float, owner := ""
) -> void:
	var id := owner
	if id.is_empty():
		id = _object_observer(at, body.get_rid())
	_record_impact(body, at, cause, strength, id, body.get_rid())
	if not id.is_empty():
		_authority.offer_hand_complaint(_take._shoppers.actor(id), id, cause)


func _object_observer(at: Vector3, source: RID) -> String:
	var selected := ""
	var best := INF
	for id: String in people:
		var actor := _take._shoppers.actor(id)
		if actor.position.distance_squared_to(_take._player.position) > 5.0 * 5.0:
			continue
		var distance := actor.head().distance_squared_to(at)
		var bias := 0.73 if people[id].role != Role.CIVILIAN else 1.0
		var score := distance * bias
		if score < best and (_perception(actor, at, 0.0, source) & SEEN) != 0:
			selected = id
			best = score
	return selected


func _cart_owner(cart: BaysideShoppingCart) -> String:
	for id: String in people:
		if _take._shoppers.people[id].cart == cart:
			return id
	return ""


func on_spill(at: Vector3, instigator: PhysicsBody3D, shelf: BaysideShelf) -> void:
	if not _take._roll or instigator != _take._player:
		return
	var closest := 5.0
	var witness := ""
	for id: String in people:
		var actor := _take._shoppers.actor(id)
		var distance := actor.position.distance_to(instigator.position)
		if distance >= closest:
			continue
		if _perception(actor, at, rules.hearing_radius, shelf.get_rid()) & SEEN:
			closest = distance
			witness = id
	_record_impact(shelf, at, "spill", rules.shelf_spill, witness, shelf.get_rid())


func _record_impact(
	body: Object,
	at: Vector3,
	cause: String,
	amount: float,
	id: String,
	source: RID,
	guard: BaysideIntervention.Dispatch = null
) -> void:
	var key := body.get_instance_id()
	if (
		cause
		not in [
			"bump",
			"hands_grab",
			"hands_pull",
			"hands_shove",
			"hands_cart_shove",
			"hands_item_throw"
		]
	):
		if now - _contact_at.get(key, -INF) < rules.impact_cooldown:
			return
		if (
			not id.is_empty()
			and cause != "spill"
			and now - people[id].last_impact < rules.impact_cooldown
		):
			return
	_contact_at[key] = now
	var disruption := amount * 0.40
	if guard:
		disruption = amount
		if now - guard.warning_at <= rules.warning_memory:
			disruption *= rules.warned_multiplier
	if not id.is_empty():
		var person := people[id]
		var before := person.provocation
		person.incident(rules, now, amount, cause, "camera", at, true, false)
		person.witnessed = true
		disruption = person.provocation - before
	_impacts.append(Impact.new(at, now, disruption))
	_witness_event(at, amount, cause, "camera", id, source, rules.hearing_radius, false)


func authored_prank(id: String, at: Vector3) -> void:
	if people.has(id):
		people[id].incident(rules, now, rules.authored_prank, "prank", "dex", at, false, true)


func authored_noise(event: String, at: Vector3, radius: float, source: RID) -> void:
	if _handled_authored.has(event):
		return
	_handled_authored[event] = true
	var crew := _take._crew()
	var subject := "ricky" if crew.size() > 1 and crew[1].get_rid() == source else "dex"
	_witness_event(at, rules.authored_noise, "prank", subject, "", source, radius, true)


func warning_to(id: String) -> void:
	people[id].last_warning = now


func local_disruption(at: Vector3, since := -INF) -> float:
	var sum := 0.0
	for impact in _impacts:
		if impact.time >= since and _close_area(at, impact.at, rules.community_radius * 1.6):
			sum += impact.amount
	return sum


func tension_at(at: Vector3) -> float:
	var sum := 0.0
	for heat in _heat:
		if _close_area(at, heat.at, rules.community_radius):
			sum += heat.value * (1.0 - at.distance_to(heat.at) / rules.community_radius)
	return minf(sum, rules.community_bonus_limit)


func authority_arrived(actor: BaysideCastActor) -> void:
	for id: String in people:
		var observer := _take._shoppers.actor(id)
		if observer.speaking() or not _take._shoppers.people[id].automatic:
			continue
		var senses := _perception(observer, actor.head(), 4.5, actor.get_rid())
		if senses and people[id].patience < 1.10:
			observer.look_at_node(actor)
			observer.gesture("glance", 0.8)


func make_call(actor: BaysideCastActor, radio: bool) -> void:
	actor.use_device(radio, rules.call_seconds)
	if radio and not _radio.playing:
		_radio.global_position = actor.head()
		_radio.play()


func debug_rows() -> PackedStringArray:
	var lines := PackedStringArray()
	for id: String in people:
		var person := people[id]
		var actor := _take._shoppers.actor(id)
		var local := _local_tension(person, actor)
		var state: String = FilmingAwareness.State.keys()[
			_take._shoppers.people[id].awareness.state
		]
		var notice := (
			"CAM %.1fs" % person.camera_time
			if person.camera_time > 0.1
			else (("seen " if person.witnessed else "") + ("heard " if person.heard else ""))
		)
		lines.append(
			(
				"%-17s %5.1f +%4.1f  %4.2f  %-9s %4.1f  %-13s  %s %s"
				% [
					id,
					person.anger,
					local,
					person.patience,
					Temperament.keys()[person.temperament],
					_take._conflict.pressure_on(actor),
					Tier.keys()[person.tier(rules, local)],
					state,
					notice
				]
			)
		)
	return lines


func _sample_camera(delta: float) -> void:
	var camera := _take._player.camera
	var at := camera.global_position
	var target := ""
	var best := INF
	for actor: BaysideCastActor in _take._crew():
		best = minf(best, _focus(actor))
	for id: String in people:
		var actor := _take._shoppers.actor(id)
		var offset := at - actor.head()
		if offset.length_squared() > rules.camera_distance * rules.camera_distance:
			continue
		if actor.global_basis.z.dot(offset.normalized()) < rules.camera_facing_dot:
			continue
		var distance := _focus(actor)
		if distance < best:
			best = distance
			target = id
	for id: String in people:
		var person := people[id]
		if id != target:
			person.camera_time = move_toward(person.camera_time, 0.0, delta * 2.5)
			continue
		person.camera_time += delta
		if person.camera_time >= rules.camera_notice_seconds:
			person.incident(
				rules, now, rules.filming_per_second * delta, "filming", "camera", at, false, false
			)
			person.witnessed = true


func _focus(actor: BaysideCastActor) -> float:
	return _take._framing.focus_offset(
		actor.head().lerp(actor.chest(), 0.48), rules.camera_center_fraction, actor.get_rid()
	)


func _witness_event(
	at: Vector3,
	amount: float,
	cause: String,
	subject: String,
	directly_involved: String,
	source: RID,
	radius: float,
	authored: bool
) -> void:
	var witnessed := not directly_involved.is_empty()
	for id: String in people:
		if id == directly_involved:
			continue
		var actor := _take._shoppers.actor(id)
		var how := _perception(actor, at, radius, source)
		if how == 0:
			continue
		var person := people[id]
		person.witnessed = (how & SEEN) != 0
		person.heard = (how & HEARD) != 0
		var weight := rules.witness_fraction if person.witnessed else rules.heard_fraction
		person.incident(rules, now, amount * weight, cause, subject, at, false, authored)
		witnessed = true
	if witnessed:
		_add_heat(at, amount)


func _perception(actor: BaysideCastActor, at: Vector3, radius: float, source: RID) -> int:
	var offset := at - actor.head()
	var distance := offset.length()
	if distance > maxf(radius, rules.sight_radius):
		return 0
	var excluded: Array[RID] = [actor.get_rid()]
	if source.is_valid():
		excluded.append(source)
	var mask := NpcWalker.WORLD_LAYER | NpcWalker.CART_LAYER
	var ray := PhysicsRayQueryParameters3D.create(actor.head(), at, mask, excluded)
	var blocked := not actor.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	var seen := (
		not blocked
		and distance < rules.sight_radius
		and actor.global_basis.z.dot(offset.normalized()) > -0.13
	)
	var audible_range := radius
	if blocked:
		audible_range = (
			radius * rules.through_fixture_hearing if _same_area(actor.head(), at) else 0.0
		)
	return (SEEN if seen else 0) | (HEARD if distance < audible_range else 0)


func _consider_reactions(delta: float) -> void:
	var strongest := ""
	var strongest_tier := Tier.CALM
	for id: String in people:
		var person := people[id]
		person.advance(rules, delta, now)
		var actor := _take._shoppers.actor(id)
		var local := _local_tension(person, actor)
		var tier := person.tier(rules, local)
		_consider_call(id, actor, person, tier)
		tier = _reaction_tier(person, tier)
		if tier < Tier.WATCH or now - person.last_event > rules.community_memory:
			continue
		var same_reaction := person.expressed_cause == person.last_cause or not person.direct
		if tier <= person.expressed and same_reaction:
			continue
		var escalation := tier > person.expressed and person.last_impact > person.last_reaction
		var cooldown := rules.reaction_cooldown
		if not same_reaction or escalation:
			cooldown *= 0.4
		if now - person.last_reaction < cooldown:
			continue
		if actor.speaking() or actor.using_device() or actor in _authority.held():
			continue
		var near := actor.position.distance_to(_take._player.position) < 4.8
		if tier >= Tier.QUESTION and near and (person.direct or tier >= Tier.WARN):
			if tier > strongest_tier:
				strongest = id
				strongest_tier = tier
		elif person.expressed < Tier.WATCH:
			_watch(id, actor, person, local)
	if not strongest.is_empty():
		_authority.offer_complaint(strongest, strongest_tier)


func _reaction_tier(person: FilmingAnger, tier: FilmingAngerRules.Tier) -> FilmingAngerRules.Tier:
	if not person.direct:
		return tier
	match person.last_cause:
		"filming":
			if person.camera_time >= rules.camera_object_seconds:
				return maxi(tier, Tier.OBJECT) as FilmingAngerRules.Tier
			if person.camera_time >= rules.camera_question_seconds:
				return maxi(tier, Tier.QUESTION) as FilmingAngerRules.Tier
		"cart", "spill":
			return maxi(tier, Tier.QUESTION) as FilmingAngerRules.Tier
		"hands_grab", "hands_pull", "hands_shove", "hands_cart_grab", "hands_cart_shove", "hands_item_throw":
			return maxi(tier, Tier.OBJECT) as FilmingAngerRules.Tier
		"bump":
			if person.provocation >= rules.run_bump:
				return maxi(tier, Tier.QUESTION) as FilmingAngerRules.Tier
	return tier


func _consider_call(
	id: String, actor: BaysideCastActor, person: FilmingAnger, tier: FilmingAngerRules.Tier
) -> void:
	if person.last_cause == "bump_report" or _authority.harassment.seeking_help(id):
		return
	var wanted := Tier.CALM
	if tier >= Tier.CALL_POLICE and rules.allow_police:
		wanted = Tier.CALL_POLICE
	elif tier >= Tier.CALL_SECURITY and rules.allow_security:
		wanted = Tier.CALL_SECURITY
	if wanted <= person.reported:
		return
	if wanted == person.attempted and now - person.last_report_attempt < rules.reaction_cooldown:
		return
	if actor.speaking() or actor.using_device() or not _authority.can_request(wanted):
		return
	person.last_report_attempt = now
	person.attempted = wanted
	var chance := (
		rules.police_call_chance if wanted == Tier.CALL_POLICE else rules.security_call_chance
	)
	if _rng.randf() >= chance:
		return
	person.reported = wanted
	var announced := _authority.request(
		wanted, actor, person.position, person.last_cause, _caller_knowledge(person)
	)
	if announced:
		if wanted == Tier.CALL_SECURITY:
			make_call(actor, person.role != Role.CIVILIAN)
		var closest_staff: BaysideCastActor
		var closest := INF
		for listener_id: String in people:
			var listener := people[listener_id]
			if listener.role == Role.CIVILIAN or listener_id == id:
				continue
			var observer := _take._shoppers.actor(listener_id)
			if _perception(observer, actor.head(), 5.0, actor.get_rid()) & HEARD:
				listener.incident(
					rules,
					now,
					minf(6.0, person.anger * 0.10),
					"complaint",
					person.subject,
					person.position,
					false,
					false
				)
				listener.heard = true
				var distance := actor.position.distance_to(observer.position)
				if distance < closest:
					closest = distance
					closest_staff = observer
		if person.role == Role.CIVILIAN and closest_staff:
			actor.attend_to(closest_staff, 0.55, 0.13)


static func _caller_knowledge(person: FilmingAnger) -> BaysidePoliceCall.Knowledge:
	if person.direct:
		return BaysidePoliceCall.Knowledge.DIRECT
	if person.witnessed:
		return BaysidePoliceCall.Knowledge.SEEN
	if person.heard:
		return BaysidePoliceCall.Knowledge.HEARD
	return BaysidePoliceCall.Knowledge.UNKNOWN


func _watch(id: String, actor: BaysideCastActor, person: FilmingAnger, local: float) -> void:
	var partner := _take._shoppers.actor(_watcher) if not _watcher.is_empty() else null
	if (
		is_instance_valid(partner)
		and partner != actor
		and local > 2.0
		and partner.position.distance_to(actor.position) < 2.7
	):
		actor.look_at_node(partner)
		actor.gesture("open", 1.15)
	else:
		var subject: Node3D = (
			_take._player.camera if person.subject == "camera" else _take._actor(person.subject)
		)
		actor.attend_to(subject, 0.22, 0.07)
		actor.gesture("shake" if person.patience < 0.95 else "glance", 0.80)
		var shopper := _take._shoppers.people[id]
		if (
			local > 3.8
			and shopper.automatic
			and not (shopper.visit or shopper.cart or actor.walking())
		):
			var toward := person.position - actor.position
			toward.y = 0.0
			if toward.length() > 2.8 and toward.length() < 5.4:
				actor.route(PackedVector3Array([actor.position + toward.normalized() * 0.72]), 1.15)
	actor.mood("irritated" if person.patience < 0.96 else "confused")
	_watcher = id
	person.expressed = Tier.WATCH


func _local_tension(person: FilmingAnger, actor: BaysideCastActor) -> float:
	return tension_at(actor.position) if now - person.last_event < rules.community_memory else 0.0


func _add_heat(at: Vector3, amount: float) -> void:
	for heat in _heat:
		if _close_area(heat.at, at, 2.2):
			heat.value = minf(
				heat.value + amount * rules.community_gain, rules.community_bonus_limit * 1.6
			)
			return
	var heat := Heat.new(at)
	heat.value = amount * rules.community_gain
	_heat.append(heat)


static func _close_area(a: Vector3, b: Vector3, radius: float) -> bool:
	return a.distance_squared_to(b) < radius * radius and _same_area(a, b)


static func _same_area(a: Vector3, b: Vector3) -> bool:
	return BaysideSupermarket.on_store_tile(a) == BaysideSupermarket.on_store_tile(b)


static func _role(id: String) -> FilmingAngerRules.Role:
	match id:
		"clerk", "Cashier", "PantryStocker":
			return Role.EMPLOYEE
		"manager":
			return Role.MANAGER
		"guard":
			return Role.SECURITY
	return Role.CIVILIAN


static func _temperament(id: String, role: FilmingAngerRules.Role) -> FilmingAngerRules.Temperament:
	if role != Role.CIVILIAN:
		return Temperament.EVEN
	var personality := id.hash() % 100
	if personality < 26:
		return Temperament.PATIENT
	if personality < 77:
		return Temperament.EVEN
	if personality < 96:
		return Temperament.IRRITABLE
	return Temperament.VOLATILE
