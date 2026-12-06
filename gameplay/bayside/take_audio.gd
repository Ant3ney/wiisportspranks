class_name BaysideTakeAudio
extends Node3D

const STORE := preload("res://assets/audio/bayside/store_bed.ogg")
const WIND := preload("res://assets/audio/bayside/plaza_bed.ogg")
const MUSIC := preload("res://assets/audio/bayside/store_music.ogg")
const DOOR := preload("res://assets/audio/bayside/door.ogg")
const SCAN := preload("res://assets/audio/bayside/checkout_scan.ogg")
const AISLE_CHAT := preload("res://assets/audio/bayside/chatter_aisles.ogg")
const CHECKOUT_CHAT := preload("res://assets/audio/bayside/chatter_checkout.ogg")
const PLAZA_CHAT := preload("res://assets/audio/bayside/chatter_plaza.ogg")
const TILE_STEPS: Array[AudioStream] = [
	preload("res://assets/audio/bayside/step_tile.ogg"),
	preload("res://assets/audio/bayside/step_tile_alt.ogg")
]
const PLAZA_STEPS: Array[AudioStream] = [
	preload("res://assets/audio/bayside/step_plaza.ogg"),
	preload("res://assets/audio/bayside/step_plaza_alt.ogg")
]
const ROAD_STEP := preload("res://assets/audio/bayside/step_asphalt.ogg")
const BIRDS: Array[AudioStream] = [
	preload("res://assets/audio/bayside/plaza_birds.ogg"),
	preload("res://assets/audio/bayside/plaza_birds_alt.ogg")
]
const PA := [
	preload("res://assets/audio/bayside/pa_service.ogg"),
	preload("res://assets/audio/bayside/pa_pickup.ogg")
]
const EDITS: Dictionary[String, AudioStream] = {
	"bass": preload("res://assets/audio/bayside/edit_bass.ogg"),
	"bonk": preload("res://assets/audio/bayside/edit_bonk.ogg"),
	"block": preload("res://assets/audio/bayside/edit_block.ogg"),
	"ping": preload("res://assets/audio/bayside/edit_ping.ogg"),
	"static": preload("res://assets/audio/bayside/edit_static.ogg"),
	"scare": preload("res://assets/audio/bayside/edit_scare.ogg"),
	"brake": preload("res://assets/audio/bayside/edit_brake.ogg"),
	"pop": preload("res://assets/audio/bayside/edit_pop.ogg")
}
const IMPACTS: Dictionary[String, AudioStream] = {
	"thud": preload("res://assets/audio/bayside/authority/conflict_thud.ogg"),
	"whack": preload("res://assets/audio/bayside/authority/conflict_whack.ogg"),
	"cut": preload("res://assets/audio/bayside/authority/conflict_cut.ogg"),
	"report": preload("res://assets/audio/bayside/authority/conflict_report.ogg"),
	"cuffs": preload("res://assets/audio/bayside/authority/conflict_cuffs.ogg"),
}
const ROOM_LEVEL := -13.0
const WIND_LEVEL := -13.0
const MUSIC_LEVEL := -26.0
const STEP_RANGE := 19.0
const PICKUP_RANGE := 14.0
const SCENE_PICKUP_RANGE := 10.0


class PrankPickup:
	var source: AudioListener3D
	var viewport: SubViewport
	var listener: AudioListener3D


class AmbienceCue:
	var source: AudioStreamPlayer3D
	var clips: Array[AudioStream]
	var wait: float
	var interval: Vector2
	var inside: bool
	var level: float
	var duck: float


var _inside := 0.0
var _speech := 0.0
var _edit_duck := 0.0
var _announcement_at := 30.0
var _announcement := 0
var _step_index := 0
var _foot := 0
var _last_player := Vector3.ZERO
var _player_travel := 0.0
var _air_time := 0.0
var _listening := false
var _player_on_floor := false
var _cashier: BaysideCastActor
var _outdoors: AudioStreamPlayer
var _indoors: AudioStreamPlayer
var _music: AudioStreamPlayer
var _edit: AudioStreamPlayer
var _impact: AudioStreamPlayer3D
var _pa: AudioStreamPlayer3D
var _scanner: AudioStreamPlayer3D
var _steps: Array[AudioStreamPlayer3D] = []
var _player_steps: Array[AudioStreamPlayer3D] = []
var _cues: Array[AmbienceCue] = []
var _pickups: Array[PrankPickup] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 41679
	_outdoors = _bed("PlazaWind", WIND)
	_indoors = _bed("StoreAmbience", STORE)
	_music = _bed("StoreRadio", MUSIC)
	_edit = AudioStreamPlayer.new()
	_edit.name = "RecordingEffects"
	_edit.volume_db = -4.0
	add_child(_edit)
	_impact = _local_sound("ImpactFoley", 17.0, -7.0, 3.5)
	_pa = _local_sound("StoreAnnouncement", 19.0, -16.0, 5.0)
	_pa.position = Vector3(172.6, 4.9, -138.2)
	_scanner = _local_sound("CheckoutScanner", 21.0, -80.0, 4.4)
	_scanner.position = BaysideSupermarket.checkout_at(0) + Vector3.UP * 0.95
	_scanner.stream = SCAN
	for index in 2:
		_player_steps.append(_local_sound("CameramanStep%d" % index, 4.0, -9.5, 1.8))
	for index in 12:
		_steps.append(_local_sound("ShopperStep%d" % index, STEP_RANGE, -16.0, 3.8))

	for index in BaysideParcel.PLAZA_PLANTERS.size():
		var planter: Vector2 = BaysideParcel.PLAZA_PLANTERS[index]
		var bird := _local_sound("Birds%d" % index, 46.0, -80.0, 9.0)
		bird.position = BaysideMeshes.point(planter.x, planter.y, 2.8)
		var start := 2.3 + fposmod(index * 4.4, 9.0)
		_add_cue(bird, BIRDS, start, Vector2(11.0, 21.0), false, -12.5, 1.0)


func connect_door(door: BaysideDoor) -> void:
	var audio := _local_sound("SlidingDoor", 13.0, -18.0, 2.8)
	audio.global_position = door.global_position + Vector3.UP * 1.5
	audio.stream = DOOR
	door.sliding.connect(audio.play)


func connect_prankster(actor: BaysideCastActor) -> void:
	var pickup := PrankPickup.new()
	pickup.source = actor.listener
	pickup.viewport = SubViewport.new()
	pickup.viewport.name = "%sPickup" % actor.name
	pickup.viewport.size = Vector2i(2, 2)
	pickup.viewport.disable_3d = true
	pickup.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	pickup.viewport.world_3d = get_world_3d()
	add_child(pickup.viewport)
	# Godot discovers each shared-world listener through its viewport's current camera.
	var camera := Camera3D.new()
	camera.cull_mask = 0
	pickup.viewport.add_child(camera)
	camera.make_current()
	pickup.listener = AudioListener3D.new()
	pickup.viewport.add_child(pickup.listener)
	pickup.listener.global_transform = pickup.source.get_listener_transform()
	pickup.listener.make_current()
	_pickups.append(pickup)


func connect_shoppers(shoppers: BaysideShoppers) -> void:
	for person: BaysideShoppers.Shopper in shoppers.people.values():
		person.actor.footstep.connect(step)
	if shoppers.people.has("Cashier"):
		_cashier = shoppers.actor("Cashier")
	shoppers.item_scanned.connect(_scan_item)
	var aisle: BaysideShoppers.Shopper = shoppers.people.get(
		"CerealBrowser", shoppers.people.get("PantryBrowser")
	)
	var plaza: BaysideShoppers.Shopper = shoppers.people.get(
		"Malik", shoppers.people.get("LunchBreak")
	)
	_add_chatter(aisle, AISLE_CHAT, 3.6, Vector2(21.0, 34.0), true)
	_add_chatter(shoppers.people.get("Cashier"), CHECKOUT_CHAT, 7.5, Vector2(26.0, 41.0), true)
	_add_chatter(plaza, PLAZA_CHAT, 3.1, Vector2(24.0, 38.0), false)


func advance(delta: float, player: Cameraman, dialogue_active: bool) -> void:
	var at := player.global_position
	_advance_pickups(player.listener.global_position, dialogue_active)
	var room := BaysideSupermarket.interior_amount(at)
	if not _listening:
		_inside = room
		_listening = true
		_outdoors.play()
		_indoors.play()
		_music.play()

	_inside = move_toward(_inside, room, delta * 1.75)
	_speech = move_toward(_speech, 1.0 if dialogue_active else 0.0, delta * 2.5)
	var editing := _edit.playing
	_edit_duck = move_toward(
		_edit_duck, 1.0 if editing else 0.0, delta * (18.0 if editing else 3.6)
	)
	_outdoors.volume_db = _level(WIND_LEVEL - _speech - _edit_duck * 4.0, exterior_amount())
	_indoors.volume_db = _level(ROOM_LEVEL - _speech * 2.0 - _edit_duck * 6.0, _inside)
	_music.volume_db = _level(MUSIC_LEVEL - _speech * 5.5 - _edit_duck * 9.0, _inside)

	_advance_player_steps(delta, player)
	_advance_cues(delta)
	_scanner.volume_db = _level(-12.5 - _speech * 2.0, _inside)
	if _inside > 0.78:
		_announcement_at -= delta * (0.4 if dialogue_active else 1.0)
		if _announcement_at <= 0.0 and not dialogue_active:
			_pa.stream = PA[_announcement % PA.size()]
			_pa.play()
			_announcement += 1
			_announcement_at = 49.0


func play_edit(effect: String) -> void:
	var stream: AudioStream = EDITS.get(effect)
	if not stream:
		push_warning("Unknown recording effect: %s" % effect)
		return
	_edit.stream = stream
	_edit.play()


func play_impact(effect: String, at: Vector3) -> void:
	_impact.global_position = at
	_impact.stream = IMPACTS[effect]
	_impact.play()


func exterior_amount() -> float:
	return 1.0 - _inside


func _advance_pickups(camera_at: Vector3, dialogue_active: bool) -> void:
	if _pickups.is_empty():
		return
	var lead_at := _pickups[0].source.global_position
	for pickup in _pickups:
		var at := pickup.source.global_position
		var range_limit := PICKUP_RANGE + (2.0 if pickup.viewport.audio_listener_enable_3d else 0.0)
		var near_camera := at.distance_squared_to(camera_at) <= range_limit * range_limit
		var in_scene := (
			dialogue_active
			and at.distance_squared_to(lead_at) <= SCENE_PICKUP_RANGE * SCENE_PICKUP_RANGE
		)
		pickup.listener.global_transform = pickup.source.get_listener_transform()
		pickup.viewport.audio_listener_enable_3d = (
			pickup.source.is_visible_in_tree() and (near_camera or in_scene)
		)


func _nearest_listener_distance_squared(at: Vector3) -> float:
	var nearest := at.distance_squared_to(_last_player)
	for pickup in _pickups:
		if pickup.viewport.audio_listener_enable_3d:
			nearest = minf(nearest, at.distance_squared_to(pickup.listener.global_position))
	return nearest


func step(at: Vector3) -> void:
	if _nearest_listener_distance_squared(at) >= STEP_RANGE * STEP_RANGE:
		return
	var audio := _steps[_step_index % _steps.size()]
	_step_index += 1
	var separation := absf(_inside - BaysideSupermarket.interior_amount(at))
	_play_step(audio, at, -15.0 - separation * 12.0)


func _advance_player_steps(delta: float, player: Cameraman) -> void:
	var at := player.global_position
	var offset := at - _last_player
	var distance := Vector2(offset.x, offset.z).length()
	_last_player = at
	var grounded := player.is_on_floor()
	if not grounded:
		_air_time += delta
	elif not _player_on_floor:
		if _air_time > 0.18 and distance < 0.50:
			_play_player_step(player, -7.5, 0.89)
		_air_time = 0.0
		_player_travel = 0.0
	elif distance < 0.5:
		var speed := distance / maxf(delta, 0.001)
		var stride := clampf(0.54 + speed * 0.058, 0.62, 1.18)
		_player_travel += distance
		if _player_travel >= stride:
			_player_travel -= stride
			var level := lerpf(-13.0, -8.0, clampf(speed / Cameraman.SPRINT_SPEED, 0.0, 1.0))
			_play_player_step(player, level)
	_player_on_floor = grounded


func _play_player_step(player: Cameraman, level: float, pitch := 1.0) -> void:
	var side := -1.0 if _foot == 0 else 1.0
	var at := player.global_position + player.global_basis.x * (side * 0.14)
	_play_step(_player_steps[_foot], at, level, pitch)
	_foot = 1 - _foot


func _play_step(audio: AudioStreamPlayer3D, at: Vector3, level: float, pitch := 1.0) -> void:
	audio.global_position = at + Vector3.UP * 0.09
	if BaysideSupermarket.on_store_tile(at):
		audio.stream = _pick(TILE_STEPS)
	elif at.z < -113.50 and at.z > -120.0:
		audio.stream = _pick(PLAZA_STEPS)
	else:
		audio.stream = ROAD_STEP
	audio.volume_db = level + _rng.randf_range(-1.8, 1.0)
	audio.pitch_scale = pitch * _rng.randf_range(0.91, 1.10)
	audio.play()


func _scan_item() -> void:
	_scanner.pitch_scale = _rng.randf_range(0.98, 1.03)
	_scanner.play()
	if _cashier:
		_cashier.look_at_point(_scanner.global_position)
		_cashier.gesture("stock", 0.58)


func _add_chatter(
	person: BaysideShoppers.Shopper,
	clip: AudioStream,
	delay: float,
	interval: Vector2,
	inside: bool
) -> void:
	if not person:
		return
	var actor := person.actor
	var source := _local_sound("%sChatter" % actor.name, 22.0, -80.0, 4.5, actor)
	source.position.y = actor.head_height - 0.13
	_add_cue(source, [clip], delay, interval, inside, -14.0, 5.0)


func _add_cue(
	source: AudioStreamPlayer3D,
	clips: Array[AudioStream],
	wait: float,
	interval: Vector2,
	inside: bool,
	level: float,
	duck: float
) -> void:
	var cue := AmbienceCue.new()
	cue.source = source
	cue.clips = clips
	cue.wait = wait
	cue.interval = interval
	cue.inside = inside
	cue.level = level
	cue.duck = duck
	_cues.append(cue)


func _advance_cues(delta: float) -> void:
	for cue in _cues:
		var amount := _inside if cue.inside else exterior_amount()
		var source := cue.source
		source.volume_db = _level(cue.level - cue.duck * _speech, amount)
		if amount < 0.16 or not _in_range(source) or source.playing:
			continue
		cue.wait -= delta
		if cue.wait > 0.0:
			continue
		source.stream = _pick(cue.clips)
		source.pitch_scale = _rng.randf_range(0.96, 1.05)
		source.play()
		cue.wait = _rng.randf_range(cue.interval.x, cue.interval.y)


func _in_range(source: AudioStreamPlayer3D) -> bool:
	return (
		_nearest_listener_distance_squared(source.global_position)
		< source.max_distance * source.max_distance
	)


func _pick(clips: Array[AudioStream]) -> AudioStream:
	return clips[_rng.randi_range(0, clips.size() - 1)]


func _bed(label: String, stream: AudioStreamOggVorbis) -> AudioStreamPlayer:
	var loop := stream.duplicate() as AudioStreamOggVorbis
	loop.loop = true
	var audio := AudioStreamPlayer.new()
	audio.name = label
	audio.stream = loop
	audio.volume_db = -80.0
	add_child(audio)
	audio.tree_exiting.connect(audio.stop)
	return audio


func _local_sound(
	label: String, distance: float, level: float, unit: float, anchor: Node3D = null
) -> AudioStreamPlayer3D:
	var audio := AudioStreamPlayer3D.new()
	audio.name = label
	audio.max_distance = distance
	audio.volume_db = level
	audio.unit_size = unit
	audio.max_db = 0.0
	var parent := anchor if anchor else self
	parent.add_child(audio, true)
	audio.tree_exiting.connect(audio.stop)
	return audio


static func _level(db: float, amount: float) -> float:
	return maxf(-80.0, db + linear_to_db(maxf(0.0001, amount)))
