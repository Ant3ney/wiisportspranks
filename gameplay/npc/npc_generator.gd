@tool
class_name NpcGenerator
extends RefCounted

var catalog: NpcCatalog


func _init(source: NpcCatalog) -> void:
	catalog = source


func make_look(
	rng: RandomNumberGenerator,
	preset: NpcPreset = null,
	fixed: Dictionary = {},
	preferred: Dictionary = {},
) -> NpcLook:
	var pools := _choices(rng, preset, fixed, preferred)
	return _first(pools, _remaining_tags(pools), {})


func batch(
	rng: RandomNumberGenerator,
	count: int,
	preset: NpcPreset = null,
	fixed: Dictionary = {},
	geometry_only := false,
) -> Array[NpcLook]:
	if count <= 0:
		return []
	var found := {}
	for attempt in range(count * 2):
		var look := make_look(rng, preset, fixed)
		if look == null:
			break
		found[look.signature(geometry_only)] = look
		if found.size() == count:
			break
	if found.size() < count:
		var pools := _choices(rng, preset, fixed, {})
		_collect(pools, _remaining_tags(pools), {}, found, count, geometry_only)
	var looks: Array[NpcLook] = []
	looks.assign(found.values())
	return looks


func is_valid(look: NpcLook, preset: NpcPreset = null) -> bool:
	if look == null or look.parts.size() != NpcCatalog.SLOTS.size():
		return false
	var picked := {}
	for slot in NpcCatalog.SLOTS:
		var option := catalog.option_for(slot, look.parts.get(slot, &""))
		if option == null or not _permitted(option, preset):
			return false
		picked[slot] = option
	return _compatible(picked, {})


func _choices(
	rng: RandomNumberGenerator, preset: NpcPreset, fixed: Dictionary, preferred: Dictionary
) -> Array:
	var pools := []
	for slot in NpcCatalog.SLOTS:
		var pool: Array[NpcOption] = []
		for option in catalog.choices(slot):
			if _permitted(option, preset) and (not fixed.has(slot) or option.id == fixed[slot]):
				pool.append(option)
		for last in range(pool.size() - 1, 0, -1):
			var index := rng.randi_range(0, last)
			var swap := pool[last]
			pool[last] = pool[index]
			pool[index] = swap
		for index in range(pool.size()):
			if pool[index].id == preferred.get(slot):
				pool.push_front(pool.pop_at(index))
				break
		pools.append(pool)
	return pools


func _remaining_tags(pools: Array) -> Array:
	var suffix := []
	var tags := {}
	for index in range(pools.size() - 1, -1, -1):
		suffix.push_front(tags.duplicate())
		for option: NpcOption in pools[index]:
			for tag in option.tags:
				tags[tag] = true
	return suffix


func _first(pools: Array, suffix: Array, picked: Dictionary) -> NpcLook:
	var index := picked.size()
	if index == pools.size():
		return _recipe(picked)
	var slot: StringName = NpcCatalog.SLOTS[index]
	for option: NpcOption in pools[index]:
		picked[slot] = option
		if _compatible(picked, suffix[index]):
			var result := _first(pools, suffix, picked)
			if result:
				return result
	picked.erase(slot)
	return null


func _collect(
	pools: Array, suffix: Array, picked: Dictionary, found: Dictionary, limit: int, geometry_only: bool
) -> void:
	var index := picked.size()
	if index == pools.size():
		var look := _recipe(picked)
		found.get_or_add(look.signature(geometry_only), look)
		return
	var slot: StringName = NpcCatalog.SLOTS[index]
	for option: NpcOption in pools[index]:
		picked[slot] = option
		if _compatible(picked, suffix[index]):
			_collect(pools, suffix, picked, found, limit, geometry_only)
		if found.size() >= limit:
			break
	picked.erase(slot)


func _compatible(picked: Dictionary, remaining: Dictionary) -> bool:
	var tags := {}
	for option: NpcOption in picked.values():
		for tag in option.tags:
			tags[tag] = true
	for option: NpcOption in picked.values():
		if (
			picked.has(option.fit_slot)
			and not option.fit_meshes.has(picked[option.fit_slot].id)
		):
			return false
		for tag in option.excludes:
			if tags.has(tag):
				return false
		for tag in option.requires:
			if not tags.has(tag) and not remaining.has(tag):
				return false
	return true


func _recipe(picked: Dictionary) -> NpcLook:
	var look := NpcLook.new()
	for slot: StringName in picked:
		look.parts[slot] = picked[slot].id
	return look


func _permitted(option: NpcOption, preset: NpcPreset) -> bool:
	if preset == null or not preset.allowed.has(option.slot):
		return true
	return preset.allowed[option.slot].has(String(option.id))
