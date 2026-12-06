class_name BaysideCartPrankCast
extends RefCounted

const FIRST_TAKE := {"passive": "marcos", "aggressive": "owen", "authoritative": "renee"}
const SECOND_TAKE := {"confused": "cal", "impatient": "mara", "argumentative": "tariq"}
const TEMPERAMENTS := {
	"passive": FilmingAngerRules.Temperament.PATIENT,
	"confused": FilmingAngerRules.Temperament.EVEN,
	"impatient": FilmingAngerRules.Temperament.IRRITABLE,
	"friendly": FilmingAngerRules.Temperament.PATIENT,
	"easily_offended": FilmingAngerRules.Temperament.IRRITABLE,
	"argumentative": FilmingAngerRules.Temperament.IRRITABLE,
	"aggressive": FilmingAngerRules.Temperament.VOLATILE,
	"authoritative": FilmingAngerRules.Temperament.IRRITABLE,
	"sarcastic": FilmingAngerRules.Temperament.EVEN,
	"indifferent": FilmingAngerRules.Temperament.PATIENT
}
const BROWSERS := {
	"passive": ["leon", "lemon", "crop"],
	"confused": ["bennett", "pool", "quiff"],
	"impatient": ["bea", "plum", "bob"],
	"friendly": ["jo", "seafoam", "pony"],
	"easily_offended": ["ivy", "pine", "bob"],
	"argumentative": ["hugo", "linen", "crop"],
	"aggressive": ["grant", "pool", "sweep"],
	"authoritative": ["celia", "lavender", "bob"],
	"sarcastic": ["drew", "plum", "quiff"],
	"indifferent": ["miles", "seafoam", "crop"]
}
# Cross-aisles and department entrances leave space for a witness or an employee to step in.
const CART_PARKING := [
	[166.08, 142.10, 0.0, "produce", "eggs", true],
	[163.72, 135.52, -PI * 0.5, "produce", "bag", true],
	[173.06, 141.35, 0.0, "cereal", "receipt", false],
	[177.70, 145.48, PI, "beverages", "", false],
	[182.34, 140.03, 0.0, "pantry", "receipt", false],
	[186.99, 144.20, PI, "baking", "bag", false],
	[191.61, 142.05, 0.0, "cereal", "", false],
	[194.65, 150.02, -PI * 0.5, "dairy", "receipt", true],
	[176.68, 149.60, PI * 0.5, "dairy", "eggs", true],
	[191.18, 135.70, -PI * 0.5, "pantry", "", true],
	[167.80, 133.14, 0.0, "checkout", "", true],
	[167.45, 147.04, 0.0, "produce", "bag", true]
]


class Customer:
	var id: String
	var person: BaysideShoppers.Shopper
	var profile: String
	var voice: String
	var department: String
	var loadout: String
	var room: bool

	func _init(
		name_id: String,
		shopper: BaysideShoppers.Shopper,
		kind: String,
		recording: String,
		mark: Array
	) -> void:
		id = name_id
		person = shopper
		profile = kind
		voice = recording
		department = mark[3]
		loadout = "bag" if id in ["owen", "mara"] and mark[4] == "" else mark[4]
		room = mark[5]


static func arrange(
	shoppers: BaysideShoppers, rng: RandomNumberGenerator, returning: bool, voices: Dictionary
) -> Array[Customer]:
	var existing := SECOND_TAKE if returning else FIRST_TAKE
	var spots := CART_PARKING.duplicate()
	for index in range(spots.size() - 1, 0, -1):
		var other := rng.randi_range(0, index)
		var spot: Array = spots[index]
		spots[index] = spots[other]
		spots[other] = spot
	var cast: Array[Customer] = []
	for profile: String in voices:
		var details: Array = BROWSERS[profile]
		var id: String = existing.get(profile, details[0])
		var spot: Array = spots.pop_back()
		var origin := BaysideShoppers.at(spot[0], spot[1])
		var yaw: float = spot[2]
		var side := Vector3.RIGHT.rotated(Vector3.UP, yaw)
		var position := origin + side * 0.83 - Vector3.BACK.rotated(Vector3.UP, yaw) * 0.34
		var person: BaysideShoppers.Shopper = shoppers.people.get(id)
		if person:
			person.actor.position = position
			person.actor.release()
		else:
			person = shoppers._place(
				id,
				position,
				details[1],
				"browse",
				yaw,
				BaysideShoppers.NPC,
				{&"hair": StringName(details[2])}
			)
		# Let the eye and shoulder turn sell the browse before Dex comes up to the handle.
		person.actor.face(position + side)
		person.focus = position + side * 0.65 + Vector3.UP * 1.2
		person.actor.look_at_point(person.focus)
		person.automatic = true
		if person.cart:
			person.cart.position = origin
			person.cart.rotation.y = yaw
		else:
			shoppers.attach_cart(person, origin, yaw)
		var customer := Customer.new(id, person, profile, voices[profile], spot)
		_load_cart(shoppers, customer)
		cast.append(customer)
	shoppers._place(
		"Sasha",
		BaysideShoppers.at(164.7, 136.86),
		"linen",
		"compare",
		PI,
		BaysideShoppers.NPC,
		{&"hair": &"bob"}
	)
	shoppers._place(
		"Ellis",
		BaysideShoppers.at(178.28, 151.13),
		"pine",
		"browse",
		PI * 0.5,
		BaysideShoppers.NPC,
		{&"hair": &"crop"}
	)
	shoppers._place(
		"Robin",
		BaysideShoppers.at(164.48, 147.68),
		"seafoam",
		"browse",
		0.9,
		BaysideShoppers.NPC,
		{&"hair": &"pony"}
	)
	if returning:
		shoppers.people["ricky"].cart.queue_free()
		shoppers.people["ricky"].cart = null
	return cast


static func _load_cart(shoppers: BaysideShoppers, customer: Customer) -> void:
	var cart := customer.person.cart
	if customer.loadout == "bag" and customer.id not in ["owen", "mara"]:
		shoppers._bag_in_cart(cart)
	elif customer.loadout in ["eggs", "receipt"]:
		var geo := BaysideMeshes.new(cart)
		if customer.loadout == "eggs":
			geo.rounded_box(
				Vector3(0.08, 0.62, -0.16), Vector3(0.30, 0.084, 0.16), Color("#eee5d1")
			)
		else:
			geo.box(Vector3(-0.06, 0.58, -0.09), Vector3(0.075, 0.005, 0.20), Color("#fbf8e5"))
		geo.finish()
