class_name BaysideCartShove
extends RefCounted

var _actor: BaysideCastActor
var _cart: BaysideShoppingCart
var _age := 0.0
var _released := 0.0
var _contact := false


func begin(actor: BaysideCastActor, cart: BaysideShoppingCart) -> void:
	_actor = actor
	_cart = cart
	_age = 0.0
	_contact = false
	_released = 0.0
	_actor.look_at_node(cart.grip)
	_actor.face(cart.center())
	_actor.reach_for(cart.grip)
	_actor.route(PackedVector3Array([cart.behind(0.29)]), 0.63)


func advance(delta: float) -> bool:
	if not _actor:
		return false
	_age += delta
	if _contact:
		_released += delta
		if _released >= 0.17:
			_actor.release()
			_actor = null
		return false
	if _age >= 0.30 and _cart.hands_on_handle(_actor.pose.palms):
		_cart.shove()
		_contact = true
		return true
	return false
