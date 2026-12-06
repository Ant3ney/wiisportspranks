class_name FilmingHighlights
extends RefCounted

enum Kind { PRANK, REACTION, SECURITY, POLICE }

const PRANK_VIEWS := 3000
const ENDING_VIEWS := 12000
const VIEW_LIMITS := {
	Kind.PRANK: PRANK_VIEWS,
	Kind.REACTION: 600,
	Kind.SECURITY: 5000,
	Kind.POLICE: PRANK_VIEWS * 3,
}
const CLIP_SECONDS := {
	Kind.PRANK: 8.0,
	Kind.REACTION: 2.0,
	Kind.SECURITY: 7.0,
	Kind.POLICE: 5.5,
}

var _coverage: Dictionary[String, float] = {}
var _views := 0.0


func capture(event: String, kind: Kind, usable_seconds: float) -> void:
	var duration: float = CLIP_SECONDS[kind]
	var before := seconds_for(event)
	var after := minf(duration, before + usable_seconds)
	_coverage[event] = after
	_views += (after - before) * float(VIEW_LIMITS[kind]) / duration


func seconds_for(event: String) -> float:
	return _coverage.get(event, 0.0)


func capture_ending() -> void:
	_views += ENDING_VIEWS


func views() -> int:
	return roundi(_views)
