class_name FilmingAwareness
extends RefCounted

enum State {
	SHOPPING,
	NOTICING,
	OBSERVING,
	CONFUSED,
	IRRITATED,
	CONFRONTING,
	OBJECTING,
	RETRIEVING,
	REPORTING,
	RESUMING
}

var state := State.SHOPPING
var witnessed: Dictionary[String, bool] = {}
var heard: Dictionary[String, bool] = {}
var _attitudes: Dictionary[String, int] = {}
var _remembered: Dictionary[String, bool] = {}
var _turn_delay := 0.0
var _watch_time := 0.0


func register(event: String, visible: bool, audible: bool) -> bool:
	if visible:
		witnessed[event] = true
	if audible:
		heard[event] = true
	return visible or audible


func remember(event: String, subject: String, change: int) -> void:
	if _remembered.has(event) or not (witnessed.has(event) or heard.has(event)):
		return
	_remembered[event] = true
	_attitudes[subject] = clampi(attitude(subject) + change, -6, 4)


func attitude(subject: String) -> int:
	return _attitudes.get(subject, 0)


func notice(delay: float, duration: float) -> void:
	_turn_delay = delay
	_watch_time = duration
	state = State.NOTICING


func advance(delta: float) -> bool:
	var previous := state
	if state == State.NOTICING:
		_turn_delay -= delta
		if _turn_delay <= 0.0:
			state = State.OBSERVING
	elif state == State.OBSERVING:
		_watch_time -= delta
		if _watch_time <= 0.0:
			state = State.RESUMING
	return previous != state
