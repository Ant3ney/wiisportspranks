class_name BaysideEscalationDebug
extends CanvasLayer

var _take: BaysideTake
var _panel := PanelContainer.new()
var _readout := Label.new()
var _refresh := 0.0


func _init(take: BaysideTake) -> void:
	_take = take


func _ready() -> void:
	layer = 20
	_panel.position = Vector2(26.0, 73.0)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var backing := StyleBoxFlat.new()
	backing.bg_color = Color(0.04, 0.08, 0.13, 0.96)
	backing.set_corner_radius_all(6)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		backing.set_content_margin(side, 12.0)
	_panel.add_theme_stylebox_override("panel", backing)
	var font := SystemFont.new()
	font.font_names = ["monospace"]
	_readout.add_theme_font_override("font", font)
	_readout.add_theme_font_size_override("font_size", 13)
	_readout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_readout)
	add_child(_panel)
	_panel.hide()


func _unhandled_key_input(event: InputEvent) -> void:
	if (
		event is InputEventKey
		and event.pressed
		and not event.echo
		and event.physical_keycode == KEY_F7
	):
		_panel.visible = not _panel.visible
		_refresh = 0.0
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not _panel.visible:
		return
	_refresh -= delta
	if _refresh > 0.0:
		return
	_refresh = 0.24
	var store := _take._escalation
	var stage := "%s / %s" % [_take._story_phase(), _take._dialogue.scene]
	if _take._dialogue.suspended:
		stage += " (paused)"
	var header := (
		"F7  Incident inspector\nStory  %s\n%s\nPlayer  %s   Local tension %.1f\n"
		% [
			stage,
			_take._intervention.debug_status(),
			BaysidePlayerConflict.Stage.keys()[_take._conflict.stage],
			store.tension_at(_take._player.position)
		]
	)
	var columns := "\nNPC                 ANGER  HEAT  PAT.  TEMPER    BUMPS  REACTION       AWARENESS\n"
	_readout.text = header + columns + "\n".join(store.debug_rows())
