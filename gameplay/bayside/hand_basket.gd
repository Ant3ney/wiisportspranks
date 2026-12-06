class_name BaysideHandBasket
extends RefCounted


static func make(parent: Node3D) -> Node3D:
	var basket := BaysideMeshes.raised(parent, "Basket", Vector3.ZERO)
	var geo := BaysideMeshes.new(basket)
	var blue := Color("#338bd0")
	var rim := Color("#2466a2")
	geo.rounded_box(Vector3(0, -0.30, 0), Vector3(0.30, 0.035, 0.23), blue)
	for side in [-1.0, 1.0]:
		var x: float = 0.167 * side
		var z: float = 0.125 * side
		geo.rounded_box(Vector3(x, -0.155, 0), Vector3(0.026, 0.034, 0.268), rim)
		geo.rounded_box(Vector3(0, -0.155, z), Vector3(0.347, 0.034, 0.021), rim)
		for index in range(-2, 3):
			geo.tube(
				Vector3(0.148 * side, -0.291, 0.047 * index),
				Vector3(x, -0.169, 0.052 * index),
				0.021,
				blue,
				false
			)
		for index in [-1, 0, 1]:
			geo.tube(
				Vector3(0.074 * index, -0.292, 0.112 * side),
				Vector3(0.081 * index, -0.17, z),
				0.022,
				blue,
				false
			)
		geo.tube(Vector3(x, -0.16, 0), Vector3(0.092 * side, -0.015, 0), 0.025, rim)
	geo.tube(Vector3(-0.093, -0.015, 0), Vector3(0.093, -0.015, 0), 0.027, rim)
	geo.finish()
	return basket
