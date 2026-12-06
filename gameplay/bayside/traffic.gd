class_name BaysideTraffic
extends Node3D

const PARKING_LANES := Rect2(7, 89.5, 226, 20.5)
const ARTERIAL_LANES := Rect2(-17.25, -17.25, 274.5, 234.5)


class Car:
	var body: AnimatableBody3D
	var route: Curve3D
	var distance: float
	var cruise_speed: float
	var speed: float


var _vehicles: Array[Car] = []


func _ready() -> void:
	var parking := circuit(PARKING_LANES, 4.4)
	var arterial := circuit(ARTERIAL_LANES, 10.0)
	_spawn(parking, 319.0, 6.3, BaysideProps.Vehicle.SEDAN, Color("#3f8cdc"))
	_spawn(arterial, 182.0, 12.0, BaysideProps.Vehicle.SUV, Color("#efb458"))
	_spawn(arterial, 635.0, 12.0, BaysideProps.Vehicle.SEDAN, Color("#f0c9c4"))


func drive(delta: float, player: Vector3) -> void:
	for car in _vehicles:
		var front := car.route.sample_baked(
			fposmod(car.distance + 5.5, car.route.get_baked_length())
		)
		var yielding := player.distance_squared_to(front) < 11.56
		car.speed = move_toward(car.speed, 0.0 if yielding else car.cruise_speed, delta * 7.2)
		car.distance = fposmod(car.distance + car.speed * delta, car.route.get_baked_length())
		_place(car)


static func circuit(lanes: Rect2, radius: float) -> Curve3D:
	var route := Curve3D.new()
	route.bake_interval = 0.25
	var centers := [
		Vector2(lanes.end.x - radius, lanes.position.y + radius),
		lanes.end - Vector2.ONE * radius,
		Vector2(lanes.position.x + radius, lanes.end.y - radius),
		lanes.position + Vector2.ONE * radius
	]
	for corner in range(4):
		for step in range(13):
			var angle := (corner - 1) * PI * 0.5 + step * PI / 24.0
			var at: Vector2 = centers[corner] + Vector2.from_angle(angle) * radius
			route.add_point(BaysideMeshes.point(at.x, at.y))
	route.add_point(route.get_point_position(0))
	return route


func _spawn(
	route: Curve3D, offset: float, speed: float, kind: BaysideProps.Vehicle, paint: Color
) -> void:
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	add_child(body)
	var size := BaysideProps.vehicle_size(kind)
	var collider := CollisionShape3D.new()
	var hull := BoxShape3D.new()
	hull.size = size - Vector3.UP * 0.20
	collider.shape = hull
	collider.position.y = size.y * 0.5 + 0.10
	body.add_child(collider)
	BaysideMeshes.new(body).add_mesh(BaysideProps.vehicle_mesh(kind, paint))

	var car := Car.new()
	car.body = body
	car.route = route
	car.distance = offset
	car.cruise_speed = speed
	car.speed = speed
	_vehicles.append(car)
	_place(car)


func _place(car: Car) -> void:
	var span := car.route.get_baked_length()
	var front := car.route.sample_baked(fposmod(car.distance + 0.20, span))
	var back := car.route.sample_baked(fposmod(car.distance - 0.20, span))
	car.body.position = car.route.sample_baked(car.distance)
	var heading := front - back
	car.body.rotation.y = atan2(-heading.x, -heading.z)
