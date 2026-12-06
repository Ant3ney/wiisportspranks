class_name BaysideStoreVisits
extends RefCounted

signal item_scanned

enum Stage { PLAZA, SHOP, APPROACHING_SHELF, SELECTING, TO_CHECKOUT, QUEUE, LEAVING }

const CROSS_AISLE := 135.55
const PLAZA_WALK := 115.80
const ENTRANCE := 167.55
const EXIT := 173.53
const REGISTER := Vector2(177.05, 129.65)
const PRODUCTS: Dictionary[StringName, Vector2] = {
	&"fruit": Vector2(156.65, 141.0),
	&"greens": Vector2(159.80, 144.6),
	&"cereal": Vector2(187.75, 142.8),
	&"bread": Vector2(192.58, 143.4),
	&"milk": Vector2(191.6, 159.15),
}


class Visit:
	var actor: BaysideCastActor
	var home: Vector2
	var goods: Array[StringName]
	var stage: Stage
	var wait: float
	var pace: float
	var picked := 0
	var queue_slot := -1
	var scanned := 0
	var completed := 0


var _queue: Array[Visit] = []
var _rng := RandomNumberGenerator.new()


func _init(seed_value: int) -> void:
	_rng.seed = seed_value


func assign(
	actor: BaysideCastActor, home: Vector2, goods: Array[StringName], stage: Stage, delay: float
) -> Visit:
	var visit := Visit.new()
	visit.actor = actor
	visit.home = home
	visit.goods = goods
	visit.stage = stage
	visit.wait = delay
	visit.pace = _rng.randf_range(1.26, 1.58)
	if stage == Stage.TO_CHECKOUT:
		visit.picked = goods.size()
		actor.set_prop("box", Color("#a8ba75"))
	elif stage == Stage.LEAVING:
		_leave(visit)
	return visit


func advance(visit: Visit, delta: float) -> void:
	if visit.stage == Stage.QUEUE:
		_serve(visit, delta)
		return
	if visit.actor.walking():
		return
	visit.wait -= delta
	if visit.wait > 0.0:
		return
	match visit.stage:
		Stage.PLAZA:
			_enter(visit)
		Stage.SHOP:
			_to_shelf(visit)
		Stage.APPROACHING_SHELF:
			_inspect(visit)
		Stage.SELECTING:
			_take_item(visit)
		Stage.TO_CHECKOUT:
			visit.stage = Stage.QUEUE
			_queue.append(visit)
		Stage.LEAVING:
			visit.completed += 1
			visit.stage = Stage.PLAZA
			visit.wait = _rng.randf_range(54.0, 96.0)
			visit.actor.look_at_point(visit.actor.head() + visit.actor.global_basis.z)


func _enter(visit: Visit) -> void:
	visit.picked = 0
	visit.scanned = 0
	visit.actor.set_prop("", Color.WHITE)
	visit.stage = Stage.SHOP
	_walk(
		visit,
		[
			Vector2(visit.actor.position.x, PLAZA_WALK),
			Vector2(ENTRANCE, PLAZA_WALK),
			Vector2(ENTRANCE, 126.4),
			Vector2(ENTRANCE, CROSS_AISLE),
		]
	)


func _to_shelf(visit: Visit) -> void:
	var product := PRODUCTS[visit.goods[visit.picked]]
	visit.stage = Stage.APPROACHING_SHELF
	_walk(
		visit,
		[Vector2(visit.actor.position.x, CROSS_AISLE), Vector2(product.x, CROSS_AISLE), product]
	)


func _inspect(visit: Visit) -> void:
	var item := visit.goods[visit.picked]
	var at := _point(PRODUCTS[item])
	var shelf := at + (Vector3.FORWARD if item == &"milk" else Vector3.RIGHT) * 1.0
	visit.actor.face(shelf, 0.88)
	visit.actor.look_at_point(shelf + Vector3.UP * 1.1)
	visit.wait = _rng.randf_range(2.4, 4.8)
	visit.actor.gesture("compare", visit.wait)
	visit.stage = Stage.SELECTING


func _take_item(visit: Visit) -> void:
	visit.picked += 1
	visit.actor.set_prop("box", Color("#83aa71") if visit.picked == 1 else Color("#d39c62"))
	if visit.picked < visit.goods.size():
		_to_shelf(visit)
		return
	visit.stage = Stage.TO_CHECKOUT
	_walk(
		visit,
		[
			Vector2(visit.actor.position.x, CROSS_AISLE),
			Vector2(REGISTER.x, CROSS_AISLE),
			Vector2(REGISTER.x, 134.85),
		]
	)


func _serve(visit: Visit, delta: float) -> void:
	var slot := _queue.find(visit)
	var stop := REGISTER + Vector2(0.0, 1.25 * slot)
	var walking := visit.actor.walking()
	if (
		visit.queue_slot != slot
		or (not walking and visit.actor.position.distance_to(_point(stop)) > 0.65)
	):
		visit.queue_slot = slot
		_walk(visit, [stop])
		return
	if walking or slot != 0:
		return
	visit.wait -= delta
	if visit.wait > 0.0:
		return
	if visit.scanned < visit.picked:
		visit.scanned += 1
		visit.wait = _rng.randf_range(0.70, 1.08)
		visit.actor.face(BaysideSupermarket.checkout_at(0), 0.82)
		visit.actor.look_at_point(BaysideSupermarket.checkout_at(0) + Vector3.UP)
		visit.actor.gesture("open", 0.55)
		item_scanned.emit()
		return
	_queue.pop_front()
	visit.queue_slot = -1
	_leave(visit)


func _leave(visit: Visit) -> void:
	visit.stage = Stage.LEAVING
	visit.actor.set_prop("bag", Color("#c49c73"))
	_walk(
		visit,
		[
			Vector2(175.7, 128.1),
			Vector2(EXIT, 126.35),
			Vector2(EXIT, PLAZA_WALK),
			Vector2(visit.home.x, PLAZA_WALK),
			visit.home,
		]
	)


func _walk(visit: Visit, points: Array[Vector2]) -> void:
	var path := PackedVector3Array()
	for point in points:
		path.append(_point(point))
	visit.actor.look_at_point(path[-1] + Vector3.UP * 1.25)
	visit.actor.route(path, visit.pace)


static func _point(point: Vector2) -> Vector3:
	return BaysideMeshes.point(point.x, point.y, BaysideMeshes.FLOOR)
