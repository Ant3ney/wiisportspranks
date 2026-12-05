extends StaticBody3D

const SKIN := Color("#ffc887")
const HAIR := Color("#6c3a24")
const SHIRT := Color("#f45348")
const PANTS := Color("#333b48")
const SHOES := Color("#fff9ed")
const FACE := Color("#29212a")


func _ready() -> void:
	var model := SetGeometry.new(self)
	model.disc(Vector3(0, 0.033, 0), 0.84, 0.012, Color("#9ba094"))
	model.sphere(Vector3(0, 1.00, 0), Vector3(0.65, 0.71, 0.42), SHIRT)
	model.sphere(Vector3(0, 1.30, 0), Vector3(0.24, 0.27, 0.24), SKIN)

	for side in [-1.0, 1.0]:
		model.sphere(Vector3(side * 0.16, 0.44, 0), Vector3(0.26, 0.72, 0.26), PANTS)
		model.sphere(Vector3(side * 0.16, 0.10, 0.07), Vector3(0.28, 0.19, 0.39), SHOES)
		var sleeve := model.sphere(Vector3(side * 0.31, 1.12, 0), Vector3(0.25, 0.34, 0.28), SHIRT)
		sleeve.rotation.z = side * 0.32
		var arm := model.sphere(Vector3(side * 0.41, 0.90, 0.02), Vector3(0.15, 0.35, 0.16), SKIN)
		arm.rotation.z = side * 0.35

	model.sphere(Vector3(0, 1.66, 0.015), Vector3(0.74, 0.77, 0.64), SKIN)
	model.sphere(Vector3(0, 1.78, -0.095), Vector3(0.75, 0.74, 0.57), HAIR)
	for index in range(3):
		var tuft := model.sphere(
			Vector3(-0.20 + 0.17 * index, 1.97 + 0.038 * index, 0.06),
			Vector3(0.28, 0.44, 0.47),
			HAIR
		)
		tuft.rotation.z = 0.38
	for side in [-1.0, 1.0]:
		model.sphere(Vector3(side * 0.355, 1.63, 0), Vector3(0.15, 0.18, 0.14), SKIN)
		model.sphere(Vector3(side * 0.137, 1.70, 0.308), Vector3(0.068, 0.109, 0.043), FACE)
		var brow := model.sphere(
			Vector3(side * 0.142, 1.786, 0.290), Vector3(0.137, 0.031, 0.040), HAIR
		)
		brow.rotation.z = side * 0.25
	model.sphere(Vector3(0, 1.62, 0.328), Vector3(0.10, 0.10, 0.10), SKIN)
	model.sphere(Vector3(0.026, 1.534, 0.295), Vector3(0.219, 0.089, 0.058), FACE)
	model.sphere(Vector3(0.026, 1.553, 0.317), Vector3(0.172, 0.035, 0.029), SHOES)
