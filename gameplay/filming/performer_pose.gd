class_name FilmingPerformerPose
extends SkeletonModifier3D

var gaze_at := Vector3.ZERO
var gaze_enabled := false
var gaze := Vector2.ZERO
var gesture := ""
var gesture_weight := 0.0
var gesture_time := 0.0
var gesture_at := Vector3.ZERO
var reach: Node3D
var reach_weight := 0.0
var reach_both := true
var carrying_basket := false
var palms: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]

var _head: int
var _spine: int
var _arms: Array[Vector3i] = []


func setup(rig: Skeleton3D) -> void:
	_head = _bone(rig, "Head")
	_spine = _bone(rig, "Spine1")
	for side in ["Left", "Right"]:
		_arms.append(
			Vector3i(
				_bone(rig, side + "Arm"), _bone(rig, side + "ForeArm"), _bone(rig, side + "Hand")
			)
		)


func _process_modification_with_delta(delta: float) -> void:
	var rig := get_skeleton()
	if not rig or _arms.is_empty():
		return
	var target := rig.to_local(gaze_at) - rig.get_bone_global_pose(_head).origin
	var yaw := atan2(target.x, target.z)
	if absf(yaw) > 2.83 and absf(gaze.x) > 0.35:
		yaw = absf(yaw) * signf(gaze.x)
	var pitch := atan2(target.y, Vector2(target.x, target.z).length())
	var angles := Vector2(clampf(yaw, -1.16, 1.16), clampf(pitch, -0.54, 0.45))
	gaze = gaze.lerp(angles if gaze_enabled else Vector2.ZERO, 1.0 - exp(-delta * 9.0))

	var tilt := 0.0
	match gesture:
		"present", "shirt", "sigh":
			tilt = 0.14 * gesture_weight
		"laugh":
			tilt = (0.18 + absf(sin(gesture_time * 13.0)) * 0.12) * gesture_weight
		"flinch":
			tilt = -0.24 * gesture_weight
		"push_back", "swing":
			tilt = 0.24 * gesture_weight * sin(clampf(gesture_time * 3.6, 0.0, 1.0) * PI * 0.5)
	tilt += reach_weight * 0.14
	var glance := gaze.x * 0.22
	_rotate(rig, _spine, Quaternion(Vector3.UP, glance) * Quaternion(Vector3.RIGHT, tilt))
	var emphasis := 0.0
	match gesture:
		"nod":
			emphasis = sin(gesture_time * 8.0) * 0.12 * gesture_weight
		"shake":
			glance -= sin(gesture_time * 12.0) * 0.22 * gesture_weight
		"laugh", "smirk":
			emphasis = sin(gesture_time * 10.0) * 0.09 * gesture_weight
		"sigh":
			emphasis = -0.22 * gesture_weight
	_rotate(
		rig,
		_head,
		Quaternion(Vector3.UP, gaze.x - glance) * Quaternion(Vector3.RIGHT, -gaze.y - emphasis)
	)

	for index in _arms.size():
		var arm := _arms[index]
		var side := signf(rig.get_bone_global_rest(arm.x).origin.x)
		var hand := rig.get_bone_global_pose(arm.z).origin
		var target_hand := hand
		if gesture_weight > 0.001:
			target_hand = hand.lerp(_gesture_hand(rig, arm.x, target_hand, side), gesture_weight)
		if carrying_basket and side > 0.0:
			target_hand = Vector3(0.34, 0.70, 0.10)
		var gesture_hand := (
			gesture in ["push_back", "swing", "detain"]
			or (side < 0.0 and gesture in ["radio", "call"])
		)
		if (
			not (gesture_hand and gesture_weight > 0.01)
			and is_instance_valid(reach)
			and reach_weight > 0.001
			and (reach_both or side > 0.0)
		):
			var grip := rig.to_local(reach.to_global(Vector3(-side * 0.17, 0.04, 0.025)))
			target_hand = target_hand.lerp(grip, reach_weight)
		if not hand.is_equal_approx(target_hand):
			_reach_hand(rig, arm, target_hand, side)
		palms[index] = rig.to_global(rig.get_bone_global_pose(arm.z).origin)


func _gesture_hand(rig: Skeleton3D, upper: int, hand: Vector3, side: float) -> Vector3:
	match gesture:
		"wave":
			if side < 0.0:
				return Vector3(-0.45 + 0.12 * sin(gesture_time * 9.0), 1.5, 0.14)
		"present":
			return Vector3(side * (0.39 + 0.09 * sin(gesture_time * 6.0 + side)), 1.10, 0.30)
		"open", "shrug":
			return Vector3(side * 0.39, 1.06 if gesture == "shrug" else 0.84, 0.24)
		"shirt":
			return Vector3(side * 0.16, 0.72 + 0.12 * sin(gesture_time * 5.0), 0.20)
		"beckon", "stop":
			if side < 0.0:
				return Vector3(-0.24, 1.05 + 0.12 * sin(gesture_time * 6.0), 0.34)
		"point", "indicate":
			var shoulder := rig.get_bone_global_pose(upper).origin
			var target := rig.to_local(gesture_at)
			var point_side := 1.0 if target.x > 0.10 else -1.0
			if side == point_side:
				if gesture == "indicate" or target.z < shoulder.z + 0.12:
					return shoulder + Vector3(side * 0.23, 0.10, 0.17)
				var direction := (target - shoulder).normalized()
				direction.x = side * maxf(direction.x * side, 0.05)
				direction.y = clampf(direction.y, -0.50, 0.44)
				direction.z = maxf(direction.z, 0.28)
				return shoulder + direction.normalized() * 0.32
		"radio":
			if side < 0.0:
				return Vector3(-0.15, 1.30, 0.24)
		"call":
			if side < 0.0:
				return Vector3(-0.19, 1.46, 0.08)
		"laugh":
			if side < 0.0:
				return Vector3(-0.10, 1.08 + sin(gesture_time * 8.0) * 0.05, 0.24)
		"fold":
			return Vector3(-side * 0.11, 0.94 + side * 0.045, 0.20)
		"flinch":
			return Vector3(side * 0.27, 1.16, 0.25)
		"push_back", "detain":
			var reach_amount := smoothstep(0.04, 0.22, gesture_time)
			return Vector3(side * 0.22, 1.08, lerpf(0.20, 0.46, reach_amount))
		"swing":
			if side < 0.0:
				var arc := smoothstep(0.07, 0.26, gesture_time)
				return Vector3(lerpf(-0.43, -0.03, arc), lerpf(1.44, 1.11, arc), 0.15 + arc * 0.33)
			return Vector3(0.20, 1.02, 0.22)
		"browse", "stock", "phone", "compare":
			if side < 0.0:
				if gesture == "stock":
					var shelf := rig.to_local(gesture_at)
					return Vector3(
						clampf(shelf.x, -0.52, -0.13),
						clampf(shelf.y, 0.83, 1.38),
						clampf(shelf.z, 0.16, 0.38)
					)
				return Vector3(-0.15, 1.04 + 0.09 * sin(gesture_time * 2.7), 0.24)
			if gesture == "compare":
				return Vector3(0.18, 0.98 + 0.09 * cos(gesture_time * 2.7), 0.29)
	return hand


func _reach_hand(rig: Skeleton3D, arm: Vector3i, at: Vector3, side: float) -> void:
	var shoulder := rig.get_bone_global_pose(arm.x).origin
	var elbow := rig.get_bone_global_pose(arm.y).origin
	var wrist := rig.get_bone_global_pose(arm.z).origin
	var length_upper := shoulder.distance_to(elbow)
	var length_lower := elbow.distance_to(wrist)
	var reach_vector := at - shoulder
	if reach_vector.length_squared() < 0.0001:
		return
	var direction := reach_vector.normalized()
	var distance := clampf(
		reach_vector.length(),
		absf(length_upper - length_lower) + 0.001,
		length_upper + length_lower - 0.001
	)
	var along := (
		(length_upper * length_upper - length_lower * length_lower + distance * distance)
		/ (2.0 * distance)
	)
	var pole := Vector3(side * 0.67, -0.83, -0.11)
	var bend := (pole - direction * pole.dot(direction)).normalized()
	var joint := shoulder + direction * along
	joint += bend * sqrt(maxf(0.0, length_upper * length_upper - along * along))
	_rotate(
		rig, arm.x, Quaternion((elbow - shoulder).normalized(), (joint - shoulder).normalized())
	)
	elbow = rig.get_bone_global_pose(arm.y).origin
	wrist = rig.get_bone_global_pose(arm.z).origin
	var lower_direction := (shoulder + direction * distance - elbow).normalized()
	_rotate(rig, arm.y, Quaternion((wrist - elbow).normalized(), lower_direction))


static func _rotate(rig: Skeleton3D, index: int, rotation: Quaternion) -> void:
	var parent := rig.get_bone_global_pose(rig.get_bone_parent(index))
	var parent_rotation := parent.basis.orthonormalized().get_rotation_quaternion()
	rig.set_bone_pose_rotation(
		index,
		parent_rotation.inverse() * rotation * parent_rotation * rig.get_bone_pose_rotation(index)
	)


static func _bone(rig: Skeleton3D, name: String) -> int:
	var index := rig.find_bone("mixamorig_" + name)
	return index if index >= 0 else rig.find_bone("mixamorig:" + name)
