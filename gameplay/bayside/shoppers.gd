class_name BaysideShoppers
extends Node3D

signal item_scanned
signal disturbance(event: String, at: Vector3, radius: float, source: RID)

const NPC := preload("res://gameplay/npc/npc_actor.tscn")
const NINA := preload("res://assets/bayside/nina_cole.glb")
const RESIDENTS := preload("res://data/npc/presets/residents.tres")
const MANAGER_LOOK := preload("res://data/npc/looks/bayside_manager.tres")
const AUTHORED_VOICES := [
	"marcos",
	"renee",
	"owen",
	"lena",
	"nina",
	"clerk",
	"manager",
	"cal",
	"tariq",
	"mara",
	"leila",
	"guard"
]
const ATTENTION := FilmingAwareness.State
const VISIT := BaysideStoreVisits.Stage
const CAST_PARTS := {
	"marcos": {&"body": &"regular", &"hair": &"crop"},
	"renee": {&"hair": &"bob", &"accessory": &"square_glasses"},
	"owen": {&"head": &"round", &"hair": &"sweep"},
	"lena": {&"hair": &"pony", &"accessory": &"none"},
	"cal": {&"head": &"square", &"hair": &"quiff", &"accessory": &"none"},
	"tariq": {&"hair": &"curls", &"accessory": &"beard"},
	"mara": {&"body": &"lean", &"head": &"round", &"hair": &"bob", &"accessory": &"none"},
	"leila": {&"hair": &"curls", &"accessory": &"round_glasses"},
	"clerk": {&"hair": &"crop"},
	"guard": {&"body": &"broad", &"hair": &"bald"}
}


class Shopper:
	var actor: BaysideCastActor
	var voice := "shopper_male"
	var cart: BaysideShoppingCart
	var visit: BaysideStoreVisits.Visit
	var awareness := FilmingAwareness.new()
	var automatic := true
	var routine := ""
	var focus := Vector3.ZERO
	var noticed_at := Vector3.ZERO
	var reaction := ""
	var curiosity := 0.5
	var timer := 0.0
	var home_route := PackedVector3Array()
	var reverse := false
	var driving := false
	var recover_at := PackedVector3Array()
	var collecting := false
	var collect_time := 0.0

	func _init(performer: BaysideCastActor) -> void:
		actor = performer


var people: Dictionary[String, Shopper] = {}
var encounters: Array[Shopper] = []
var _rng := RandomNumberGenerator.new()
var _visits: BaysideStoreVisits


func _ready() -> void:
	_rng.seed = _seed()
	_visits = BaysideStoreVisits.new(_seed())
	_visits.item_scanned.connect(item_scanned.emit)
	_populate()


func _seed() -> int:
	return 190240


func _populate() -> void:
	var marcos := _place("marcos", at(172.05, 141.48), "lemon", "compare", -PI * 0.5)
	var renee := _place("renee", at(178.22, 145.78), "plum", "browse", 2.78)
	var owen := _place("owen", at(164.80, 138.22), "pool", "browse", PI)
	encounters.assign([marcos, renee, owen])
	attach_cart(marcos, at(173.15, 141.24), 0.0)
	marcos.actor.set_prop("box", Color("#9db473"))
	attach_cart(renee, at(177.61, 145.0), PI)
	attach_cart(owen, at(165.31, 139.10), 0.0)
	_bag_in_cart(owen.cart)
	renee.actor.reach_for(renee.cart.grip, false)
	owen.actor.reach_for(owen.cart.grip, false)
	_place("lena", at(164.38, 140.38), "lavender", "compare", -1.22)
	_place("nina", at(177.06, 142.77), "", "browse", 2.54, NINA)
	var clerk := _place("clerk", at(174.45, 137.35), "pine", "stock", 2.43)
	clerk.actor.set_prop("box", Color("#ebad55"))
	_place("manager", at(171.0, 129.97), "linen", "phone", 0.22)
	for id in ["marcos", "renee", "owen", "lena", "clerk", "manager"]:
		people[id].automatic = false
	_place("Malik", at(174.53, 118.45), "pool", "chat", 1.6)
	_place("Robyn", at(175.58, 118.55), "linen", "chat", -1.6)
	var phone := _place("PhoneShopper", at(180.62, 118.5), "lavender", "phone", 0.46)
	phone.actor.set_prop("phone", Color("#3a4b6b"))
	_place("PlazaWalker", at(184.0, 115.60), "pine", "", -1.57)
	_visit("PlazaWalker", Vector2(205.4, 115.4), [&"cereal", &"milk"], VISIT.PLAZA, 2.6)
	var plaza_cart := _place("PlazaCart", at(197, 117.0), "lemon", "", -PI * 0.5)
	attach_cart(plaza_cart, at(196.03, 117.0), PI * 0.5)
	_patrol(plaza_cart, route([Vector2(197, 117.0), Vector2(186.0, 117.0)]), true)
	_place("CafeShopper", at(160.2, 116.38), "pine", "chat", 0.1)
	_visit("CafeShopper", Vector2(157.0, 116.30), [&"fruit"], VISIT.PLAZA, 14.3)
	var cereal := _place("CerealBrowser", at(174.12, 145.25), "seafoam", "compare", PI * 0.5)
	cereal.actor.set_prop("box", Color("#e6ab52"))
	_visit("CerealBrowser", Vector2(189.9, 116.55), [&"cereal", &"bread"], VISIT.SHOP, 12.0)
	var stocker := _place("PantryStocker", at(181.32, 138.80), "pine", "stock", -PI * 0.5)
	stocker.actor.set_prop("box", Color("#dc8a64"))
	_patrol(stocker, route([Vector2(181.32, 138.80), Vector2(181.32, 142.20)]))
	_place("CrossAisleShopper", at(181.7, 135.22), "lemon", "", -PI * 0.5)
	_visit("CrossAisleShopper", Vector2(181.65, 115.15), [&"milk"], VISIT.SHOP, 9.0)
	_place("ProduceBrowser", at(160.10, 140.25), "pool", "browse", 0.91)
	_visit("ProduceBrowser", Vector2(148.4, 115.8), [&"greens", &"fruit"], VISIT.SHOP, 4.0)
	_place("ProduceNeighbor", at(162.92, 141.24), "lavender", "browse", -1.44)
	var produce_cart := _place("ProduceCart", at(155.64, 136.59), "plum", "", PI * 0.5)
	attach_cart(produce_cart, at(156.61, 136.59), -PI * 0.5)
	_patrol(produce_cart, route([Vector2(155.64, 136.59), Vector2(162.56, 136.59)]), true)
	_place("Cashier", at(179.55, 128.25), "pine", "stock", -PI * 0.5)
	_place("CheckoutCustomer", at(177.05, 133.80), "seafoam", "chat", 1.28)
	_visit("CheckoutCustomer", Vector2(184.3, 116.45), [&"fruit", &"bread"], VISIT.TO_CHECKOUT, 1.7)
	_place("LineCustomer", at(180.72, 130.65), "linen", "phone", PI)
	var drinks := _place("BackAisleCart", at(184.75, 150.6), "lemon", "", 1.57)
	attach_cart(drinks, at(185.72, 150.6), -PI * 0.5)
	_patrol(drinks, route([Vector2(184.75, 150.6), Vector2(193.75, 150.6)]), true)


func advance(delta: float, held: Array[BaysideCastActor] = []) -> void:
	for person: Shopper in people.values():
		if person.actor in held:
			continue
		if person.actor.using_device():
			person.actor.stand()
			continue
		var cart := (
			person.cart if person.driving and person.cart and not person.cart.rolling() else null
		)
		if person.cart:
			person.cart.set_driver(person.actor if cart else null)
		person.actor.advance_walk(delta, cart)
		if person.collecting:
			_collect(person, delta)
		if person.automatic and person.awareness.advance(delta):
			if person.awareness.state == ATTENTION.OBSERVING:
				person.actor.look_at_point(person.noticed_at)
				person.actor.mood(person.reaction)
			else:
				_resume(person)
		if person.awareness.state in [ATTENTION.SHOPPING, ATTENTION.RESUMING]:
			if person.visit:
				person.awareness.state = ATTENTION.SHOPPING
				_visits.advance(person.visit, delta)
			else:
				_shop(person, delta)


func disturb(event: String, source: Vector3, radius: float, body := RID()) -> void:
	var space := get_world_3d().direct_space_state
	var excluded: Array[RID] = []
	if body.is_valid():
		excluded.append(body)
	for person: Shopper in people.values():
		var actor := person.actor
		var offset := source - actor.head()
		var distance := offset.length()
		if distance > maxf(radius, 9.0):
			continue
		var forward := actor.global_basis.z.dot(offset.normalized())
		var visible := distance < 9.0 and forward > -0.13
		if visible:
			var ray := PhysicsRayQueryParameters3D.create(
				actor.head(), source, NpcWalker.WORLD_LAYER | NpcWalker.CART_LAYER, excluded
			)
			visible = space.intersect_ray(ray).is_empty()
		var audible := actor.hears(source, radius)
		if not person.awareness.register(event, visible, audible):
			continue
		if person.automatic and _rng.randf() < person.curiosity:
			_notice(
				person,
				source,
				"amused" if person.curiosity < 0.45 else "confused",
				_rng.randf_range(0.18, 1.48),
				_rng.randf_range(1.1, 4.6)
			)
	disturbance.emit(event, source, radius, body)


func presenter_reactions(dex: Vector3, camera: Vector3) -> void:
	disturb("intro", dex, 13.0)
	_notice(people["PhoneShopper"], dex, "confused", 1.18, 2.78)
	_notice(people["Robyn"], people["Malik"].actor.head(), "confused", 0.84, 2.2)
	_notice(people["Malik"], camera, "confused", 1.75, 2.2)


func _notice(
	person: Shopper, source: Vector3, reaction: String, delay: float, duration: float
) -> void:
	if person.visit and person.awareness.state == ATTENTION.SHOPPING:
		person.focus = person.actor.target()
	person.noticed_at = source
	person.reaction = reaction
	person.awareness.notice(delay, duration)


func witnessed(id: String, event: String) -> bool:
	return people[id].awareness.witnessed.has(event)


func story_state(id: String, state: int) -> void:
	var person := people[id]
	person.awareness.state = state as FilmingAwareness.State
	if state not in [ATTENTION.SHOPPING, ATTENTION.OBSERVING]:
		person.automatic = false
		person.actor.set_prop("", Color.WHITE)
		person.actor.release()


func retrieve(id: String, exit_route: PackedVector3Array) -> void:
	var person := people[id]
	story_state(id, ATTENTION.RETRIEVING)
	person.recover_at = exit_route
	person.collecting = true
	person.collect_time = 0.0


func resume(id: String) -> void:
	_resume(people[id])


func actor(id: String) -> BaysideCastActor:
	return people[id].actor


static func at(x: float, north: float) -> Vector3:
	return BaysideMeshes.point(x, north, BaysideMeshes.FLOOR)


static func route(points: Array[Vector2]) -> PackedVector3Array:
	var path := PackedVector3Array()
	for point in points:
		path.append(at(point.x, point.y))
	return path


func attach_cart(person: Shopper, at_point: Vector3, heading: float) -> void:
	person.cart = BaysideShoppingCart.place(self, at_point, heading)
	person.cart.name = "%sCart" % person.actor.name


func _place(
	id: String,
	at_point: Vector3,
	outfit: String,
	routine: String,
	yaw: float,
	scene := NPC,
	parts: Dictionary = {}
) -> Shopper:
	var look: NpcLook
	if scene == NPC:
		var kit := NpcKit.starter()
		var choices := {&"outfit": StringName(outfit)}
		choices.merge(parts)
		if id in ["clerk", "manager", "guard", "Cashier", "PantryStocker"]:
			choices[&"top"] = &"polo"
			choices[&"bottom"] = &"chinos"
			choices[&"accessory"] = &"none"
		look = kit.generator.make_look(_rng, RESIDENTS, choices)
		if id == "manager":
			look = MANAGER_LOOK
		elif CAST_PARTS.has(id):
			var cast_rng := RandomNumberGenerator.new()
			cast_rng.seed = (_seed() + id.hash())
			choices.merge(CAST_PARTS[id], true)
			look = kit.generator.make_look(cast_rng, RESIDENTS, choices, look.parts)
	var performer := BaysideCastActor.place(self, id, scene, at_point, look)
	performer.rotation.y = yaw
	var person := Shopper.new(performer)
	if id in AUTHORED_VOICES:
		person.voice = id
	elif look and look.parts.get(&"hair", &"") in [&"bob", &"pony"]:
		person.voice = "shopper_female"
	person.routine = routine
	person.focus = at_point + performer.global_basis.z * 0.48 + Vector3.UP * 1.12
	person.curiosity = _rng.randf_range(0.25, 0.95)
	person.timer = _rng.randf_range(0.30, 2.40)
	people[id] = person
	return person


func _patrol(person: Shopper, path: PackedVector3Array, with_cart := false) -> void:
	person.home_route = path
	person.driving = with_cart
	person.timer = _rng.randf_range(1.4, 6.9)
	if with_cart:
		person.actor.reach_for(person.cart.grip)


func _visit(
	id: String,
	home: Vector2,
	goods: Array[StringName],
	stage: BaysideStoreVisits.Stage,
	delay: float
) -> void:
	var person := people[id]
	person.visit = _visits.assign(person.actor, home, goods, stage, delay)


func _shop(person: Shopper, delta: float) -> void:
	if person.actor.walking():
		return
	person.timer -= delta
	if person.timer > 0.0:
		if (
			person.routine == "stock"
			and not person.home_route.is_empty()
			and not person.actor.gesture_active()
		):
			var shelf := person.actor.position + Vector3.LEFT + Vector3.UP * 1.1
			person.actor.face(shelf, 0.67)
			person.actor.look_at_point(shelf)
			person.actor.gesture("stock", minf(2.2, person.timer))
		return
	person.timer = _rng.randf_range(2.4, 5.7)
	person.awareness.state = ATTENTION.SHOPPING
	if not person.home_route.is_empty():
		var walk := person.home_route.duplicate()
		if person.reverse:
			walk.reverse()
		person.actor.route(walk, _rng.randf_range(0.78, 1.35))
		person.reverse = not person.reverse
		return
	if person.routine == "chat":
		person.actor.gesture("open" if _rng.randf() > 0.56 else "nod", _rng.randf_range(1.0, 1.75))
	elif not person.routine.is_empty():
		person.actor.gesture(person.routine, _rng.randf_range(1.5, 2.75))
	person.actor.look_at_point(person.focus)


func _resume(person: Shopper) -> void:
	person.awareness.state = ATTENTION.RESUMING
	person.actor.mood("plain")
	person.actor.look_at_point(person.focus)
	if not person.actor.walking():
		person.timer = _rng.randf_range(0.8, 2.9)


func _collect(person: Shopper, delta: float) -> void:
	person.collect_time += delta
	if person.collect_time < 14.0 and (person.cart.rolling() or person.actor.walking()):
		return
	if person.driving or person.collect_time >= 14.0:
		if person.collect_time >= 14.0:
			person.actor.halt()
		person.collecting = false
		person.driving = false
		person.actor.release()
		person.focus = person.actor.global_position + person.actor.global_basis.z + Vector3.UP * 1.1
		_resume(person)
		return
	var handle := person.cart.behind(0.46)
	if person.actor.position.distance_to(handle) > 0.12:
		person.actor.look_at_point(person.cart.grip.global_position)
		person.actor.route(PackedVector3Array([handle]), 1.30)
		return
	person.actor.face(person.cart.center())
	person.actor.reach_for(person.cart.grip)
	person.driving = true
	person.actor.route(person.recover_at, 1.28)


func _bag_in_cart(cart: BaysideShoppingCart) -> void:
	var paper := Color("#c5a275")
	var geo := BaysideMeshes.new(cart)
	geo.rounded_box(Vector3(0, 0.69, -0.13), Vector3(0.27, 0.35, 0.19), paper)
	for side in [-1.0, 1.0]:
		var z: float = -0.13 + side * 0.077
		geo.tube(Vector3(-0.074, 0.851, z), Vector3(-0.06, 0.935, z), 0.013, paper)
		geo.tube(Vector3(0.074, 0.851, z), Vector3(0.06, 0.935, z), 0.013, paper)
		geo.tube(Vector3(-0.06, 0.935, z), Vector3(0.06, 0.935, z), 0.013, paper)
	geo.finish()
