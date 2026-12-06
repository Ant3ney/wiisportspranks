class_name CrowdSpawner
extends Node3D

const CLEARANCE := 0.47
const FOOT_OFFSET := 0.035
const NEIGHBOR_RANGE := 4.0
const LOOK_SAMPLES := 7

var layout: CrowdLayout
var level_id := ""
var player_start := Vector3.ZERO
var actors: Array[NpcActor] = []

var _kit: NpcKit
var _bounds := CapsuleShape3D.new()
var _used_looks := {}


func _ready() -> void:
	_bounds.radius = CLEARANCE
	_bounds.height = 1.94
	set_physics_process(layout != null)


func _physics_process(_delta: float) -> void:
	set_physics_process(false)
	_kit = NpcKit.starter()
	for zone in layout.zones:
		if zone and zone.count > 0:
			_populate(zone)


func _populate(zone: CrowdZone) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%s/%d/%s/%d" % [level_id, layout.seed, zone.id, zone.seed]).hash()
	var placement := RandomNumberGenerator.new()
	placement.seed = rng.randi()
	var presets := _role_order(zone, rng)
	if presets.is_empty():
		push_warning("Crowd zone '%s' needs at least one preset." % zone.id)
		return

	var spawned := 0
	for _attempt in range(zone.count * 28):
		if spawned == zone.count:
			break
		var floor_point: Variant = _find_position(zone, placement)
		if floor_point == null:
			continue
		var preset := presets[spawned]
		var recipe := _distinct_look(floor_point, preset, rng)
		if recipe == null:
			break
		_add_actor(zone, floor_point, preset, recipe, rng)
		spawned += 1
	if spawned < zone.count:
		push_warning("Crowd zone '%s' placed %d of %d NPCs." % [zone.id, spawned, zone.count])


func _role_order(zone: CrowdZone, rng: RandomNumberGenerator) -> Array[NpcPreset]:
	var choices: Array[CrowdRole] = []
	var total := 0.0
	for entry in zone.roles:
		if entry and entry.preset and entry.weight > 0:
			choices.append(entry)
			total += entry.weight
	var order: Array[NpcPreset] = []
	if choices.is_empty():
		return order

	# Spreading the draws across the weight range keeps small zones close to their authored mix.
	for index in range(zone.count):
		var ticket := (index + rng.randf()) * total / zone.count
		for entry in choices:
			ticket -= entry.weight
			if ticket <= 0.0:
				order.append(entry.preset)
				break
	for last in range(order.size() - 1, 0, -1):
		var index := rng.randi_range(0, last)
		var swap := order[last]
		order[last] = order[index]
		order[index] = swap
	return order


func _find_position(zone: CrowdZone, rng: RandomNumberGenerator) -> Variant:
	var local := zone.center + Vector3(
		rng.randf_range(-0.5, 0.5) * zone.size.x, 0.0,
		rng.randf_range(-0.5, 0.5) * zone.size.y,
	)
	var anchor := to_global(local)
	var state := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(
		anchor + Vector3.UP * (zone.floor_tolerance + _bounds.height),
		anchor - Vector3.UP * zone.floor_tolerance,
		layout.placement_mask,
	)
	ray.hit_from_inside = true
	var hit := state.intersect_ray(ray)
	if hit.is_empty() or hit.normal.dot(Vector3.UP) < 0.85:
		return null
	var floor_point: Vector3 = hit.position + Vector3.UP * FOOT_OFFSET
	if absf(floor_point.y - anchor.y) > zone.floor_tolerance:
		return null
	local = to_local(floor_point)
	for area in layout.keep_clear:
		if area.grow(CLEARANCE).has_point(local):
			return null
	if local.distance_squared_to(player_start) < 2.25:
		return null
	for actor in actors:
		var spacing := maxf(zone.spacing, float(actor.get_meta(&"spacing")))
		if floor_point.distance_squared_to(actor.global_position) < spacing * spacing:
			return null
	var fit := PhysicsShapeQueryParameters3D.new()
	fit.shape = _bounds
	fit.transform.origin = floor_point + Vector3.UP * (_bounds.height * 0.5)
	fit.collision_mask = layout.placement_mask
	if not state.intersect_shape(fit, 1).is_empty():
		return null
	return floor_point


func _distinct_look(point: Vector3, preset: NpcPreset, rng: RandomNumberGenerator) -> NpcLook:
	var neighbors: Array[NpcLook] = []
	for actor in actors:
		if actor.global_position.distance_squared_to(point) < NEIGHBOR_RANGE * NEIGHBOR_RANGE:
			neighbors.append(actor.look)
	var best: NpcLook
	var best_score := -1
	for _attempt in LOOK_SAMPLES:
		var candidate := _kit.generator.make_look(rng, preset)
		if not _kit.can_build(candidate):
			continue
		var score := _variety(candidate, neighbors)
		if _used_looks.has(candidate.signature()):
			score -= 24
		if best == null or score > best_score:
			best = candidate
			best_score = score
	return best


func _variety(look: NpcLook, neighbors: Array[NpcLook]) -> int:
	var nearest := 18
	for other in neighbors:
		var difference := 0
		for slot: StringName in [&"head", &"face", &"skin", &"hair_color", &"shoes"]:
			difference += int(look.parts[slot] != other.parts[slot])
		for slot: StringName in [&"body", &"hair", &"top", &"bottom", &"accessory", &"outfit"]:
			difference += 2 * int(look.parts[slot] != other.parts[slot])
		nearest = mini(nearest, difference)
	return nearest


func _add_actor(
	zone: CrowdZone, point: Vector3, preset: NpcPreset, recipe: NpcLook, rng: RandomNumberGenerator
) -> void:
	var actor := NpcActor.new()
	actor.name = "%s_%02d" % [zone.id, actors.size() + 1]
	actor.set_meta(&"zone", zone.id)
	actor.set_meta(&"spacing", zone.spacing)
	actor.look = recipe
	actor.role = preset.role
	actor.kit = _kit
	actor.motion = preset.animation
	actor.phase = rng.randf()
	actor.blocks_player = zone.blocks_player
	actor.position = to_local(point)
	var aim := zone.face_toward - actor.position
	actor.rotation.y = atan2(aim.x, aim.z) + rng.randf_range(-0.34, 0.34)
	actors.append(actor)
	_used_looks[recipe.signature()] = true
	add_child(actor)
