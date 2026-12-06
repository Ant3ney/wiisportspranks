class_name BaysideTraffic
extends Node3D

const PARKING_LANES := Rect2(7, 89.5, 226, 20.5)
const ARTERIAL_LANES := Rect2(-17.25, -17.25, 274.5, 234.5)
const CAR_SOUND := preload("res://assets/audio/bayside/plaza_car.ogg")
const CAR_SOUND_RANGE := 55.0


class Car:
	var body: AnimatableBody3D
	var sound: AudioStreamPlayer3D
	var route: Curve3D
	var distance: float
	var cruise_speed: float
	var speed: float


var _vehicles: Array[Car] = []
var _car_loop: AudioStreamOggVorbis


func _ready() -> void:
	_car_loop = CAR_SOUND.duplicate() as AudioStreamOggVorbis
	_car_loop.loop = true
	var parking := circuit(PARKING_LANES, 4.4)
	var arterial := circuit(ARTERIAL_LANES, 10.0)
	_spawn(parking, 319.0, 6.3, BaysideProps.Vehicle.SEDAN, Color("#3f8cdc"))
	_spawn(arterial, 182.0, 12.0, BaysideProps.Vehicle.SUV, Color("#efb458"))
	_spawn(arterial, 635.0, 12.0, BaysideProps.Vehicle.SEDAN, Color("#f0c9c4"))


func drive(delta: float, player: Vector3, outside := 1.0) -> void:
	for car in _vehicles:
		var front := car.route.sample_baked(
			fposmod(car.distance + 5.5, car.route.get_baked_length())
		)
		var yielding := player.distance_squared_to(front) < 11.56
		car.speed = move_toward(car.speed, 0.0 if yielding else car.cruise_speed, delta * 7.2)
		car.distance = fposmod(car.distance + car.speed * delta, car.route.get_baked_length())
		_place(car)
		_update_sound(car, player, outside)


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
	car.sound = _attach_sound(body)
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


func _attach_sound(body: AnimatableBody3D) -> AudioStreamPlayer3D:
	var sound := AudioStreamPlayer3D.new()
	sound.name = "TiresAndEngine"
	sound.stream = _car_loop
	sound.position.y = 0.62
	sound.volume_db = -80.0
	sound.max_distance = CAR_SOUND_RANGE
	sound.unit_size = 7.0
	sound.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP
	body.add_child(sound)
	sound.tree_exiting.connect(sound.stop)
	return sound


func _update_sound(car: Car, listener: Vector3, outside: float) -> void:
	var audible := (
		outside > 0.02
		and (
			car.body.global_position.distance_squared_to(listener)
			< CAR_SOUND_RANGE * CAR_SOUND_RANGE
		)
	)
	if not audible:
		if car.sound.playing:
			car.sound.stop()
		return
	var pace := clampf(car.speed / 12.0, 0.0, 1.0)
	car.sound.pitch_scale = lerpf(0.78, 1.08, pace)
	car.sound.volume_db = lerpf(-21.0, -9.0, pace) + linear_to_db(outside)
	if not car.sound.playing:
		car.sound.play(fposmod(car.distance * 0.21, _car_loop.get_length()))
