class_name BaysideReturningShoppers
extends BaysideShoppers

const RICKY := preload("res://assets/bayside/ricky_mercer.glb")

var _basket: Node3D


func _seed() -> int:
	return 421730


func _populate() -> void:
	var ricky := _place("ricky", at(183.1, 118.86), "", "", -1.2, RICKY)
	_basket = BaysideHandBasket.make(ricky.actor)
	ricky.actor.basket = _basket
	var cal := _place("cal", at(172.13, 142.94), "seafoam", "compare", -1.42)
	cal.actor.set_prop("box", Color("#b3795b"))
	attach_cart(cal, at(173.28, 143.10), 0.0)
	attach_cart(ricky, at(182.31, 144.19), PI)
	var tariq := _place("tariq", at(183.24, 144.28), "lemon", "browse", -0.73)
	tariq.actor.set_prop("box", Color("#8aa86f"))
	attach_cart(tariq, at(183.03, 142.17), PI)
	var mara := _place("mara", at(164.79, 140.74), "lavender", "compare", -1.30)
	attach_cart(mara, at(165.87, 141.19), 0.0)
	_bag_in_cart(mara.cart)
	var leila := _place("leila", at(164.70, 142.39), "plum", "browse", -1.14)
	leila.actor.set_prop("box", Color("#65a766"))
	encounters.assign([cal, ricky, mara])

	var clerk := _place("clerk", at(181.04, 136.53), "pine", "stock", 2.08)
	clerk.actor.set_prop("box", Color("#e4ba7c"))
	var guard := _place("guard", at(170.55, 131.59), "pool", "", 0.53)
	_badge(guard.actor)
	_place("manager", at(175.53, 129.16), "linen", "chat", 1.65)
	_place("aisle_customer", at(177.18, 134.95), "pool", "compare", 2.06)
	for id in ["ricky", "cal", "tariq", "mara", "leila", "clerk", "guard", "manager"]:
		people[id].automatic = false

	_place("PlazaPhone", at(178.95, 118.55), "plum", "phone", -0.66)
	_place("LunchBreak", at(176.56, 118.33), "seafoam", "chat", 1.43)
	_place("PlazaWalker", at(187.2, 115.70), "lavender", "", -1.57)
	_visit("PlazaWalker", Vector2(197.0, 115.35), [&"bread", &"milk"], VISIT.PLAZA, 3.6)
	_place("CoffeeCustomer", at(160.95, 118.18), "lemon", "phone", 0.62)
	_visit("CoffeeCustomer", Vector2(154.65, 116.2), [&"greens"], VISIT.PLAZA, 9.5)
	_place("FrontWindow", at(154.4, 127.48), "plum", "browse", PI)
	_place("ProduceShopper", at(162.98, 144.26), "lemon", "compare", -1.56)
	_visit("ProduceShopper", Vector2(159.20, 115.15), [&"fruit", &"cereal"], VISIT.SHOP, 6.8)
	var fruit_cart := _place("ProduceCart", at(163.0, 136.10), "pool", "", -PI * 0.5)
	attach_cart(fruit_cart, at(162.03, 136.10), PI * 0.5)
	_patrol(fruit_cart, route([Vector2(163.0, 136.10), Vector2(154.0, 136.10)]), true)
	_place("PantryBrowser", at(186.00, 143.83), "linen", "browse", -1.57)
	_visit("PantryBrowser", Vector2(190.7, 116.3), [&"cereal", &"milk"], VISIT.SHOP, 15.5)
	_place("BackShelfShopper", at(172.08, 151.09), "lavender", "compare", -1.57)
	_place("CrossAisleShopper", at(181.54, 134.87), "plum", "", -PI * 0.5)
	_visit("CrossAisleShopper", Vector2(181.7, 115.5), [&"bread"], VISIT.SHOP, 7.1)
	var stocker := _place("PantryStocker", at(195.10, 139.85), "pine", "stock", -PI * 0.5)
	stocker.actor.set_prop("box", Color("#ddaa72"))
	_patrol(stocker, route([Vector2(195.10, 139.85), Vector2(195.10, 145.30)]))
	_place("Cashier", at(179.73, 129.48), "pine", "stock", -PI * 0.5)
	_place("CheckoutCustomer", at(177.05, 133.80), "lemon", "chat", 1.54)
	_visit(
		"CheckoutCustomer", Vector2(185.85, 116.2), [&"greens", &"bread"], VISIT.TO_CHECKOUT, 2.4
	)
	var checkout := _place("CheckoutQueue", at(184.74, 132.75), "seafoam", "phone", PI)
	attach_cart(checkout, at(184.74, 131.76), PI)
	_place("LineCustomer", at(180.76, 132.41), "plum", "compare", 0.35)
	_place("BaggedGroceries", at(176.15, 128.28), "lavender", "", -1.42)
	_visit("BaggedGroceries", Vector2(176.8, 114.95), [&"milk"], VISIT.LEAVING, 0.0)


func basket_to_cart() -> void:
	actor("ricky").basket = null
	_basket.reparent(people["ricky"].cart, false)
	_basket.position = Vector3(0.0, 0.92, -0.10)
	_basket.rotation = Vector3.ZERO


func basket_to_hand() -> void:
	_basket.reparent(actor("ricky"))
	actor("ricky").basket = _basket


func pass_cart(owner: String, collector: String, steps: PackedVector3Array) -> void:
	people[collector].cart = people[owner].cart
	people[owner].cart = null
	retrieve(collector, steps)


func remember_exchange(
	id: String, event: String, speaker: BaysideCastActor, opinion_of: String, change: int
) -> void:
	var person := people[id]
	var audible := person.actor.hears(speaker.head(), 8.0)
	person.awareness.register(event, false, audible)
	person.awareness.remember(event, opinion_of, change)


func _badge(guard: BaysideCastActor) -> void:
	var geo := BaysideMeshes.new(guard)
	geo.rounded_box(Vector3(-0.122, 1.02, 0.164), Vector3(0.116, 0.06, 0.025), Color("#f2d28e"))
	geo.finish()
