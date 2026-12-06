class_name BaysideSite
extends Node3D

var parcel := BaysideParcel.new()
var store := BaysideSupermarket.new()


func _ready() -> void:
	var ground := BaysideGround.new()
	BaysideDistrict.new().build(BaysideMeshes.raised(self, "Neighborhood", Vector3.ZERO), ground)
	parcel.build(BaysideMeshes.raised(self, "ShoppingCenter", Vector3.ZERO), ground)
	store.build(BaysideMeshes.raised(self, "Supermarket", Vector3.ZERO))
	ground.build(BaysideMeshes.raised(self, "Ground", Vector3.ZERO))
