class_name BaysideCartEncounters
extends RefCounted

const AUDIO := "res://assets/audio/bayside/cart_encounters"
const DATA := "res://data/bayside/cart_encounters"
const ANNOUNCE := FilmingAwareness.State
const FINALES := ["final_return", "final_camera", "final_statement"]
const OPEN := 1.65
const HALL_RADIUS := 0.33

enum Stage { IDLE, PICK, APPROACH, SHOVE, REACTION, WARNING, STAFF, FINALE, EXIT, DONE }
enum Restore { NONE, APPROACH, GRIP, PULL }

var total: int
var seed_used: int
var incidents: Array[Dictionary] = []
var finale := ""
var stage := Stage.IDLE
var cast: Array[BaysideCartPrankCast.Customer]
var profile_voices: Dictionary

var _take: BaysideTake
var _rng := RandomNumberGenerator.new()
var _routes := BaysideAuthorityRoutes.new()
var _catalog: Dictionary
var _dex: BaysideCastActor
var _ricky: BaysideCastActor
var _manager: BaysideCastActor
var _clerk: BaysideCastActor
var _guard: BaysideCastActor
var _owner: BaysideCartPrankCast.Customer
var _witness: BaysideShoppers.Shopper
var _cast_marks: Array[Vector3] = []
var _staff: Array[BaysideCastActor] = []
var _support: Array[BaysideCastActor] = []
var _visited: Dictionary = {}
var _played: Dictionary = {}
var _blocked: Dictionary = {}
var _scene := ""
var _age := 0.0
var _timeout := 0.0
var _mark := Vector3.ZERO
var _home := Vector3.ZERO
var _restore := Restore.NONE
var _restore_time := 0.0
var _follow_until := 0.0
var _exit_point: Vector3
var _exit_route := PackedVector3Array()
var _exit_chat := false
var _exit_retry := 0.0
var _exit_progress: Dictionary[BaysideCastActor, Vector3] = {}
var _escort_doors: Dictionary[BaysideCastActor, float] = {}
var _attempts := 0
var _capsule := CapsuleShape3D.new()


func _init(take: BaysideTake, returning: bool, seed_value: int) -> void:
	_take = take
	_dex = take._dex
	_clerk = take._shoppers.actor("clerk")
	_manager = take._shoppers.actor("manager")
	if returning:
		_ricky = take._shoppers.actor("ricky")
		_guard = take._shoppers.actor("guard")
	if seed_value == 0:
		_rng.randomize()
	else:
		_rng.seed = seed_value
	seed_used = _rng.seed
	total = _rng.randi_range(2, 4)
	var library: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA + ".json"))
	_catalog = library["scenes"]
	profile_voices = library["profile_voices"]
	cast = BaysideCartPrankCast.arrange(take._shoppers, _rng, returning, profile_voices)
	_capsule.radius = HALL_RADIUS
	_capsule.height = 1.54


func bind() -> void:
	var path := DATA + "_mouth.json"
	if FileAccess.file_exists(path):
		var tracks: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		_take._dialogue.add_mouth_tracks(tracks)
	for customer in cast:
		if not _take.escalation_rules.temperament_by_name.has(customer.id):
			_take._escalation.people[customer.id].temperament = (BaysideCartPrankCast.TEMPERAMENTS[
				customer.profile
			])


func start(exit_path: PackedVector3Array) -> void:
	_exit_route = exit_path
	_exit_point = exit_path[-1]
	_switch(Stage.PICK)


func performer(id: String) -> BaysideCastActor:
	if id == "owner" and _owner:
		return _owner.person.actor
	if id == "witness" and _witness:
		return _witness.actor
	return null


func held() -> Array[BaysideCastActor]:
	if stage in [Stage.IDLE, Stage.DONE]:
		return []
	var actors: Array[BaysideCastActor] = []
	if _ricky:
		actors.append(_ricky)
	if _owner:
		actors.append(_owner.person.actor)
	if _witness:
		actors.append(_witness.actor)
	actors.append_array(_staff)
	return actors


func can_pause() -> bool:
	return stage != Stage.SHOVE and _restore == Restore.NONE


func debug_status() -> String:
	var target := ""
	if _owner:
		target = "  %s (%s)" % [_owner.id.capitalize(), _owner.profile]
	return (
		"%s  carts %d/%d  seed %d%s"
		% [Stage.keys()[stage], incidents.size(), total, seed_used, target]
	)


func security_here() -> bool:
	return _guard != null and stage in [Stage.FINALE, Stage.EXIT]


func cancel() -> void:
	_finish_restore()
	_release_cast(not incidents.is_empty() and stage >= Stage.REACTION)
	_staff.clear()
	_switch(Stage.DONE)


func advance(delta: float) -> void:
	_age += delta
	if stage != Stage.SHOVE and _take._shove.active():
		_take._shove.advance(delta)
	_restore_cart(delta)
	if _restore != Restore.PULL:
		_dex.advance_walk(delta)
	for actor in held():
		if not actor.using_device():
			actor.advance_walk(delta)
	if stage >= Stage.REACTION:
		_take._dialogue.advance(delta)
	if stage == Stage.REACTION and _age < _follow_until and _owner:
		_follow_retreat()

	match stage:
		Stage.PICK:
			_pick_when_clear()
		Stage.APPROACH:
			_approach()
		Stage.SHOVE:
			if _take._shove.advance(delta):
				_contact()
			elif _age > 4.6:
				_abandon()
		Stage.REACTION:
			_record(delta)
			if _take._dialogue.scene.is_empty() and _restore == Restore.NONE:
				_end_reaction()
		Stage.WARNING:
			_warning(delta)
		Stage.STAFF:
			_staff_arrival(delta)
		Stage.FINALE:
			_record(delta)
			if _take._dialogue.scene.is_empty() and _restore == Restore.NONE:
				_begin_exit()
		Stage.EXIT:
			_walk_out(delta)


func on_cue(id: String) -> void:
	match id:
		"put_back":
			_restore = Restore.APPROACH
			_restore_time = 0.0
		"give_room":
			_give_room()
		"square_up":
			_square_up()
		"follow_dex":
			_square_up()
			_follow_until = _age + 0.95
		"check_cart":
			_dex.look_at_node(_take._cart.grip)
			_owner.person.actor.look_at_node(_take._cart.grip)
		"report_incident":
			var owner := _owner.person.actor
			owner.attend_to(_clerk, 0.50, 0.10)
			owner.use_device(false, 1.1)
			_owner.person.awareness.remember(_scene, "dex", -3)
			incidents[-1]["reported"] = true


func _pick_when_clear() -> void:
	if _age < _timeout:
		return
	var last := incidents.size() == total - 1
	var options: Array[Dictionary] = []
	for candidate in cast:
		if _visited.has(candidate.id) or _blocked.has(candidate.id):
			continue
		if last and not candidate.room:
			continue
		var cart := candidate.person.cart
		if cart.position.distance_to(candidate.person.actor.position) > 3.5:
			continue
		if not _cart_accessible(cart):
			continue
		var path := _path(_dex, cart.behind(0.61))
		if path.is_empty():
			continue
		for id: String in _catalog:
			var entry: Dictionary = _catalog[id]
			if not _compatible(candidate, id, entry):
				continue
			var distance := cart.position.distance_to(_dex.position)
			var next_heat := mini(
				2, incidents.size() + int(_ricky != null and not incidents.is_empty())
			)
			var weight := 2.1 / (1.0 + 0.046 * distance)
			weight *= 1.34 if next_heat == int(entry["heat"]) else 0.86
			options.append({"id": id, "owner": candidate, "path": path, "weight": weight})
	if options.is_empty():
		if _age > 6.0 and _attempts < cast.size():
			_blocked.clear()
		if _age > 14.0:
			_begin_staff()
		else:
			_timeout = _age + 0.75
		return
	var weights := PackedFloat32Array()
	for option in options:
		weights.append(option["weight"])
	var next: Dictionary = options[_rng.rand_weighted(weights)]
	_owner = next["owner"]
	_scene = next["id"]
	_take._cart = _owner.person.cart
	_mark = _take._cart.behind(0.61)
	_owner.person.actor.halt()
	_owner.person.actor.release()
	_owner.person.actor.return_to_mark_on_push = true
	_owner.person.cart.set_driver(null)
	_dex.mood("plain")
	_dex.route(next["path"], _rng.randf_range(1.87, 2.18))
	_rally_support()
	_switch(Stage.APPROACH)
	_timeout = maxf(18.0, _walk_length(_dex, next["path"]) / 1.4 + 7.0)
	_take.direction_changed.emit(_owner.department.capitalize(), "", -1.0)


func _compatible(candidate: BaysideCartPrankCast.Customer, id: String, entry: Dictionary) -> bool:
	if _played.has(id) or not candidate.profile in entry["temperaments"]:
		return false
	if incidents.is_empty() and int(entry["heat"]) > 0:
		return false
	if entry.has("region") and entry["region"] != candidate.department:
		return false
	if entry.has("prop") and entry["prop"] != candidate.loadout:
		return false
	if entry.get("space", "") == "open" and not candidate.room:
		return false
	if entry.get("witness", false) and not _find_witness(candidate):
		return false
	return true


func _cart_accessible(cart: BaysideShoppingCart) -> bool:
	if (
		cart.rolling()
		or cart.under_hand()
		or not Rect2(149.0, -154.2, 53.0, 23.0).has_point(Vector2(cart.position.x, cart.position.z))
	):
		return false
	return (
		_clear(cart.behind(0.53), _dex)
		and not cart.test_move(cart.global_transform, -cart.global_basis.z * 0.69)
	)


func _rally_support() -> void:
	var entry: Dictionary = _catalog[_scene]
	var cart := _take._cart
	_cast_marks = [cart.behind(0.50), _owner.person.actor.position]
	if _ricky:
		var spot := _support_spot(_ricky, cart, 2.40)
		_plan(_ricky, spot, 2.48)
		_ricky.mood("plain")
		_ricky.gesture("browse", 1.8)
	if entry.get("witness", false):
		_witness = _find_witness(_owner)
		if _witness:
			_witness.actor.halt()
			_witness.actor.look_at_node(_owner.person.actor)
	if entry.get("clerk", false):
		_send_staff(_clerk, cart, 2.05)
	elif _clerk in _staff:
		_send_staff(_clerk, cart, 2.9)


func _approach() -> void:
	var cart := _take._cart
	if _age > _timeout:
		_abandon()
		return
	if _mark.distance_to(cart.behind(0.61)) > 0.34:
		var path := _path(_dex, cart.behind(0.61))
		if not path.is_empty():
			_mark = cart.behind(0.61)
			_dex.route(path, 2.05)
	if _dex.position.distance_to(_mark) > 0.30:
		if not _dex.walking() and _age > 1.0:
			_dex.route(_path(_dex, _mark), 1.6)
		return
	var required: bool = _catalog[_scene].get("clerk", false)
	if required and _clerk.position.distance_to(cart.position) > 3.4:
		return
	if cart.rolling() or _age < 0.65:
		return
	if cart.test_move(cart.global_transform, -cart.global_basis.z * 0.30):
		_abandon()
		return
	_home = cart.position
	_dex.halt()
	_take._shove.begin(_dex, cart)
	_switch(Stage.SHOVE)


func _contact() -> void:
	var cart := _take._cart
	var entry: Dictionary = _catalog[_scene]
	_visited[_owner.id] = true
	_played[_scene] = true
	_blocked.clear()
	incidents.append({"scene": _scene, "owner": _owner.id, "at": _home, "reported": false})
	_take._escalation.authored_prank(_owner.id, cart.center())
	_take._shoppers.disturb(_scene, cart.center(), 8.5, cart.get_rid())
	_take._shoppers.story_state(
		_owner.id, ANNOUNCE.CONFUSED if entry["heat"] == 0 else ANNOUNCE.CONFRONTING
	)
	var customer := _owner.person.actor
	customer.look_at_node(cart.grip)
	customer.mood("confused" if entry["heat"] == 0 else "irritated")
	if entry["heat"] != 0:
		customer.gesture("flinch", 0.33)
	_take._dialogue.name_speaker("owner", _owner.id.capitalize())
	_take._dialogue.voice_speaker("owner", _owner.voice)
	if _witness:
		var name_id := String(_witness.actor.name)
		_take._dialogue.name_speaker("witness", name_id.capitalize())
		_take._dialogue.voice_speaker(
			"witness", "sarah" if _witness.voice == "shopper_female" else "roger"
		)
	if _ricky:
		_ricky.look_at_node(customer)
		if _ricky.position.distance_to(customer.position) < 5.0:
			_plan(_ricky, _support_spot(_ricky, cart, 1.90), 1.35)
	if incidents.size() == total - 1 and not _clerk in _staff:
		_send_staff(_clerk, cart, 2.15)
	_attempts = 0
	_follow_until = 0.0
	if entry["heat"] == 2:
		_take._audio.play_edit("bass")
	else:
		_take._audio.play_edit("block")
	_play(_scene)
	_take._dialogue.mark("cart_contact")
	_switch(Stage.REACTION)


func _end_reaction() -> void:
	if incidents.size() >= total:
		_begin_staff()
		return
	var warn := incidents.size() == total - 1
	if warn:
		if not _clerk in _staff:
			_send_staff(_clerk, _take._cart, 2.05)
		incidents[-1]["reported"] = true
	_release_cast(true)
	_switch(Stage.WARNING if warn else Stage.PICK)
	_timeout = _rng.randf_range(0.68, 1.62)


func _warning(delta: float) -> void:
	if _take._dialogue.scene.is_empty():
		if _age > 0.4 and _clerk.position.distance_to(_dex.position) < 3.4:
			if _scene == "front_desk":
				_switch(Stage.PICK)
			else:
				_scene = "front_desk"
				_play(_scene)
		elif _age > 23.0:
			_switch(Stage.PICK)
	else:
		_record(delta)


func _begin_staff() -> void:
	var cart := _take._cart
	if not cart:
		_begin_exit()
		return
	_cast_marks = [_dex.position]
	if _owner:
		_cast_marks.append(_owner.person.actor.position)
	_send_staff(_clerk, cart, 2.05)
	if _ricky:
		_cast_marks.append(_ricky.position)
		_send_staff(_guard, cart, 2.46)
		_clerk.use_device(true, 0.85)
	_send_staff(_manager, cart, 2.68)
	_switch(Stage.STAFF)


func _staff_arrival(delta: float) -> void:
	_record(delta)
	if _age > 30.0:
		_begin_exit()
		return
	if _age < 0.55:
		return
	for actor in _staff:
		if actor.position.distance_to(_dex.position) >= 4.5:
			return
	for actor in _staff:
		actor.halt()
		actor.look_at_node(_dex)
	var variants := FINALES.duplicate() if _owner else ["final_camera"]
	if _take._cart.position.distance_to(_home) < 0.14:
		variants.erase("final_return")
	finale = variants[_rng.randi_range(0, variants.size() - 1)]
	_play(finale)
	_switch(Stage.FINALE)


func _begin_exit() -> void:
	_release_cast(true)
	_finish_restore()
	_dex.mood("plain")
	_dex.route(_path(_dex, _exit_route[0]) + _exit_route, 2.12)
	if _ricky:
		_plan_escort(_ricky, BaysideShoppers.at(174.0, 117.55), 1.98)
		_plan_escort(_guard, BaysideShoppers.at(172.10, 118.25), 1.80)
		_staff.assign([_guard, _manager])
	else:
		_staff.assign([_manager])
	_plan_escort(_manager, BaysideShoppers.at(171.1, 117.3), 1.78)
	_take.direction_changed.emit("Store exit", "", -1.0)
	_exit_chat = false
	_exit_retry = 5.0
	_exit_progress.clear()
	for actor in [_dex, _ricky, _guard, _manager]:
		if actor:
			_exit_progress[actor] = actor.position
	_switch(Stage.EXIT)


func _walk_out(delta: float) -> void:
	_record(delta)
	var outside := -120.0
	if not _exit_chat and _age > 1.02:
		_exit_chat = true
		if _ricky:
			_take._dialogue.flags["escort_started"] = true
			_take._dialogue.flags["escort_at_door"] = false
			_take._dialogue.play("exit")
		else:
			_play("quiet_exit")
	if _ricky and not _take._dialogue.flags.get("escort_at_door", false):
		_take._dialogue.flags["escort_at_door"] = (
			_ricky.position.z > outside and _guard.position.z > outside
		)
	if _age > _exit_retry:
		_exit_retry = _age + 5.0
		_recover_escort(_dex, _exit_point, 2.14)
		if _ricky and not _take._dialogue.flags.get("escort_at_door", false):
			_recover_escort(_ricky, BaysideShoppers.at(174.0, 117.55), 2.11)
			_recover_escort(_guard, BaysideShoppers.at(172.10, 118.25), 1.88)
	if _dex.position.z <= outside or (_dex.walking() and _age < 45.0):
		return
	if _take._dialogue.scene.is_empty() and _exit_chat:
		_staff.clear()
		_switch(Stage.DONE)


func _plan_escort(actor: BaysideCastActor, to: Vector3, pace: float) -> void:
	var door := BaysideShoppers.at(_escort_doors.get(actor, 173.0), 121.85)
	actor.route(_path(actor, door) + _path_from(door, to), pace)


func _recover_escort(actor: BaysideCastActor, to: Vector3, pace: float) -> void:
	var progressed := actor.position.distance_to(_exit_progress[actor]) > 0.50
	_exit_progress[actor] = actor.position
	if actor.position.distance_to(to) < 0.60 or progressed:
		return
	if actor.position.z < -120.0:
		_escort_doors[actor] = 167.0 if _escort_doors.get(actor, 173.0) == 173.0 else 173.0
		_plan_escort(actor, to, pace)
	elif actor == _dex:
		_plan(actor, to, pace)


func _play(id: String) -> void:
	var lines: Array = []
	var entry: Dictionary = _catalog[id]
	_take._dialogue.flags["ricky_here"] = (
		_ricky != null and _ricky.position.distance_to(_dex.position) < 9.0
	)
	_take._dialogue.flags["guard_here"] = _guard in _staff
	if _guard in _staff and entry.has("guard_opening"):
		_append_guard_lines(lines, entry["guard_opening"])
	for base_row: Dictionary in entry["lines"]:
		if base_row["speaker"] == "owner" and not _owner:
			continue
		var row := base_row.duplicate()
		row["audio_folder"] = AUDIO
		row["gap"] = float(row["gap"]) + _rng.randf_range(-0.053, 0.075)
		if row.get("after", "") == "cart_contact":
			row["gap"] += float(entry["contact"]) * 0.5
		if row.get("cue", "") == "wait_for_cart":
			row.erase("cue")
			row["wait"] = "cart_restored"
		if not _ricky and row["look"] == "ricky":
			continue
		if _owner == null and row["look"] == "owner":
			row["look"] = "dex"
		if row["speaker"] == "ricky" and row["tone"] != "raised":
			row["face"] = "deadpan"
		lines.append(row)
		if _guard in _staff and row.get("id") == entry.get("guard_break_at", ""):
			_append_guard_lines(lines, entry.get("guard_break", []))
	_take._dialogue.flags["cart_restored"] = false
	_take._dialogue.play_rows(id, lines)


func _append_guard_lines(lines: Array, recordings: Array) -> void:
	for id: String in recordings:
		var row := _take._dialogue.line_in("security", id)
		if row.is_empty():
			continue
		for staging_key in ["cue", "edit", "after", "wait", "when", "unless"]:
			row.erase(staging_key)
		lines.append(row)


func _record(delta: float) -> void:
	if incidents.is_empty():
		return
	_support.assign([_dex])
	if _ricky and _ricky.position.distance_to(_dex.position) < 9.0:
		_support.append(_ricky)
	if _owner:
		_support.append(_owner.person.actor)
	if _witness:
		_support.append(_witness.actor)
	for actor in _staff:
		if actor.speaking() or actor.position.distance_to(_dex.position) < 8.0:
			_support.append(actor)
	_take._record_highlight(
		incidents[-1]["scene"], BaysideTake.Highlight.PRANK, _support, delta, _take._cart
	)


func _release_cast(retrieve: bool) -> void:
	if _witness:
		_take._shoppers.resume(String(_witness.actor.name))
		_witness = null
	if not _owner:
		return
	var person := _owner.person
	person.actor.halt()
	person.automatic = true
	if retrieve:
		var cart := person.cart
		var offset := -cart.global_basis.z * 1.08
		if not _clear(cart.position + offset, person.actor):
			offset = Vector3.ZERO
		_take._shoppers.retrieve(_owner.id, PackedVector3Array([cart.behind(0.46) + offset]))
		person.automatic = true
	else:
		_take._shoppers.resume(_owner.id)
	_owner = null


func _abandon() -> void:
	_take._shove.cancel()
	_blocked[_owner.id] = true
	_attempts += 1
	_release_cast(false)
	_switch(Stage.PICK)
	_timeout = 0.34


func _give_room() -> void:
	var cart := _take._cart
	var spot := _dex.position + cart.global_basis.z * 0.94
	if _clear(spot, _dex):
		_plan(_dex, spot, 1.65)


func _square_up() -> void:
	var actor := _owner.person.actor
	var space := _dex.position - actor.position
	if space.length() > 0.76:
		var spot := actor.position + space.normalized() * minf(space.length() - 0.72, 0.85)
		if _clear(spot, actor):
			_plan(actor, spot, 2.24)
	actor.gesture("stop", 0.68)
	_dex.mood("nervous")
	_dex.gesture("flinch", 0.36)
	_give_room()


func _follow_retreat() -> void:
	var actor := _owner.person.actor
	var offset := _dex.position - actor.position
	if not actor.walking() and offset.length() > 0.95:
		var spot := actor.position + offset.normalized() * minf(0.9, offset.length() - 0.76)
		if _clear(spot, actor):
			_plan(actor, spot, 2.42)


func _restore_cart(delta: float) -> void:
	if _restore == Restore.NONE:
		return
	var cart := _take._cart
	_restore_time += delta
	if _restore_time > 5.9:
		_finish_restore()
		return
	match _restore:
		Restore.APPROACH:
			if not cart.rolling():
				_dex.reach_for(cart.grip)
				_dex.look_at_node(cart.grip)
				_dex.route(PackedVector3Array([cart.behind(0.29)]), 1.14)
				_restore = Restore.GRIP
		Restore.GRIP:
			_dex.face(cart.center(), 0.34)
			if cart.hands_on_handle(_dex.pose.palms):
				_restore = Restore.PULL
			else:
				_dex.look_at_node(cart.grip)
		Restore.PULL:
			var travel := cart.roll_toward(_home, _dex, delta)
			_dex.pull_step(travel)
			if cart.position.distance_to(_home) < 0.075:
				_finish_restore()


func _finish_restore() -> void:
	if _restore != Restore.NONE:
		_restore = Restore.NONE
		_take._dialogue.flags["cart_restored"] = true
		_dex.release()
		_dex.halt()


func _send_staff(actor: BaysideCastActor, cart: BaysideShoppingCart, pace: float) -> void:
	if not actor in _staff:
		_staff.append(actor)
	actor.set_prop("", Color.WHITE)
	_plan(actor, _support_spot(actor, cart, OPEN + (_staff.size() - 1) * 0.12), pace)
	actor.look_at_node(_dex)


func _find_witness(candidate: BaysideCartPrankCast.Customer) -> BaysideShoppers.Shopper:
	var best := 4.1
	var witness: BaysideShoppers.Shopper
	for other in _take._shoppers.people.values():
		if other == candidate.person or other.cart or other.actor.walking() or other.visit:
			continue
		if not other.voice in ["shopper_female", "shopper_male"] or other.routine == "stock":
			continue
		var distance: float = other.actor.position.distance_to(candidate.person.cart.position)
		if distance < best and _sight(other.actor.head(), candidate.person.actor.head()):
			witness = other
			best = distance
	return witness


func _support_spot(actor: BaysideCastActor, cart: BaysideShoppingCart, distance: float) -> Vector3:
	var origin := cart.behind(0.56)
	var heading := (actor.position - origin).normalized()
	if heading.is_zero_approx():
		heading = cart.global_basis.x
	for angle in [0.0, 0.95, -0.95, 1.65, -1.65, 2.45, -2.45, PI]:
		var offset := heading.rotated(Vector3.UP, angle) * distance
		var point := origin + offset
		if not _clear(point, actor):
			continue
		if _cast_marks.any(func(mark: Vector3) -> bool: return mark.distance_to(point) < 0.85):
			continue
		if _sight(point + Vector3.UP * 1.42, origin + Vector3.UP * 1.40):
			_cast_marks.append(point)
			return point
	return origin + cart.global_basis.z * (distance + 0.62)


func _space() -> PhysicsDirectSpaceState3D:
	return _take.get_world_3d().direct_space_state


func _clear(point: Vector3, actor: BaysideCastActor) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _capsule
	query.transform = Transform3D(Basis.IDENTITY, point + Vector3.UP * 0.83)
	query.collision_mask = NpcWalker.WORLD_LAYER | NpcWalker.CART_LAYER | NpcWalker.ACTOR_LAYER
	query.exclude = [actor.get_rid()]
	return _space().intersect_shape(query, 1).is_empty()


func _sight(from: Vector3, to: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to, NpcWalker.WORLD_LAYER)
	return _space().intersect_ray(query).is_empty()


func _path(actor: BaysideCastActor, to: Vector3) -> PackedVector3Array:
	return _path_from(actor.position, to)


func _path_from(from: Vector3, to: Vector3) -> PackedVector3Array:
	var path := _routes.route(_space(), _take._site.store.doors, from, to)
	if not path.is_empty() and path[-1].distance_to(to) < 0.58:
		path[-1] = to
	return path


func _plan(actor: BaysideCastActor, point: Vector3, pace: float) -> void:
	var path := _path(actor, point)
	if not path.is_empty():
		actor.route(path, pace)


func _walk_length(actor: BaysideCastActor, path: PackedVector3Array) -> float:
	var previous := actor.position
	var length := 0.0
	for point in path:
		length += point.distance_to(previous)
		previous = point
	return length


func _switch(next: Stage) -> void:
	stage = next
	_age = 0.0
	_timeout = 0.0
