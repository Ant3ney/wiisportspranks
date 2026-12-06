class_name BaysideGround
extends RefCounted

const CORE := Rect2(-480, -500, 1200, 1200)


class Patch:
	var area: Rect2
	var color: Color

	func _init(region: Rect2, tint: Color) -> void:
		area = region
		color = tint


var _patches: Array[Patch] = [Patch.new(CORE, BaysideMeshes.GRASS)]


func cover(area: Rect2, color: Color) -> void:
	var region := area.intersection(CORE)
	if not region.has_area():
		return

	var remaining: Array[Patch] = []
	for patch in _patches:
		var overlap := patch.area.intersection(region)
		if not overlap.has_area():
			remaining.append(patch)
			continue
		var old := patch.area
		_add(remaining, old.position.x, overlap.position.x, old.position.y, old.end.y, patch.color)
		_add(remaining, overlap.end.x, old.end.x, old.position.y, old.end.y, patch.color)
		_add(
			remaining,
			overlap.position.x,
			overlap.end.x,
			old.position.y,
			overlap.position.y,
			patch.color
		)
		_add(remaining, overlap.position.x, overlap.end.x, overlap.end.y, old.end.y, patch.color)
	remaining.append(Patch.new(region, color))
	_patches = remaining


func build(parent: Node3D) -> void:
	var geometry := BaysideMeshes.new(parent)
	for patch in _patches:
		geometry.flat(patch.area, 0.0, patch.color)
	geometry.collider(BaysideMeshes.point(120, 100, -0.5), Vector3(1200, 1, 1200))
	geometry.finish()


func _add(
	patches: Array[Patch], west: float, east: float, south: float, north: float, color: Color
) -> void:
	if east > west and north > south:
		patches.append(Patch.new(BaysideMeshes.bounds(west, east, south, north), color))
