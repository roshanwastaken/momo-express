extends Node3D
## Street dressing around the playable city: perimeter lamps, parked Kenney CC0
## vehicles, procedural props/trees and a few small fixtures.

const LAMP_SCENE := preload("res://scenes/modules/street_lamp.tscn")
const TREE_SCENE := preload("res://scenes/modules/tree.tscn")
const VEHICLE_SCENE := preload("res://scenes/modules/parked_vehicle.tscn")
const PROP_SCENE := preload("res://scenes/modules/prop.tscn")


func _ready() -> void:
	_build_perimeter_lamps()
	_build_parked_vehicles()
	_build_props()
	_build_trees()


func _spawn(scene: PackedScene, pos: Vector3, yaw: float, node_name: String, props: Dictionary = {}) -> Node3D:
	var node := scene.instantiate() as Node3D
	node.name = node_name
	for key in props.keys():
		node.set(key, props[key])
	node.position = pos
	node.rotation_degrees = Vector3(0.0, yaw, 0.0)
	add_child(node)
	return node


func _build_perimeter_lamps() -> void:
	var idx := 0
	# Along the west and east boundary walls.
	for z in [-52.0, -26.0, 0.0, 26.0, 52.0]:
		_spawn(LAMP_SCENE, Vector3(-71.8, 0.0, z), 0.0, "PerimLampW%d" % idx, {"style": 0, "height": 4.7})
		idx += 1
		_spawn(LAMP_SCENE, Vector3(71.8, 0.0, z), 180.0, "PerimLampE%d" % idx, {"style": 0, "height": 4.7})
		idx += 1
	# Along the north and south boundary walls.
	for x in [-34.0, 0.0, 34.0]:
		_spawn(LAMP_SCENE, Vector3(x, 0.0, -55.8), -90.0, "PerimLampN%d" % idx, {"style": 0, "height": 4.7})
		idx += 1
		_spawn(LAMP_SCENE, Vector3(x, 0.0, 55.8), 90.0, "PerimLampS%d" % idx, {"style": 0, "height": 4.7})
		idx += 1


func _build_parked_vehicles() -> void:
	# Parked in bays / corners so the AI racing line on road centres stays clear.
	_spawn(VEHICLE_SCENE, Vector3(-27.1, 0.0, -10.8), 0.0, "ParkedVanMahal", {"model": "van"})
	_spawn(VEHICLE_SCENE, Vector3(7.5, 0.0, 17.6), 0.0, "ParkedTaxiChowk", {"model": "taxi"})
	_spawn(VEHICLE_SCENE, Vector3(26.3, 0.0, 8.5), 180.0, "ParkedSuvChowk", {"model": "suv"})
	_spawn(VEHICLE_SCENE, Vector3(-45.5, 0.0, -55.0), 90.0, "ParkedTaxiNorth", {"model": "taxi"})
	_spawn(VEHICLE_SCENE, Vector3(-25.8, 0.0, 27.9), 90.0, "ParkedDeliveryChai", {"model": "delivery", "model_scale": 0.95})


func _build_props() -> void:
	# Dumpster and delivery clutter in the side lane beside Momo Mahal.
	var dumpster_path := "res://assets/third_party/kenney/city-kit-roads/dumpster.glb"
	_spawn(PROP_SCENE, Vector3(-27.9, 0.0, -16.2), 0.0, "DumpsterMahal", {"model_path": dumpster_path, "model_scale": 3.6})
	_spawn(PROP_SCENE, Vector3(-6.3, 0.0, -11.4), 0.0, "MahalBarrelA", {"kind": "barrel", "seed": 1})
	_spawn(PROP_SCENE, Vector3(-5.9, 0.0, -12.5), 20.0, "MahalBarrelB", {"kind": "barrel", "seed": 3})
	_spawn(PROP_SCENE, Vector3(-6.4, 0.0, -14.6), 10.0, "MahalCrateA", {"kind": "crate", "seed": 2})
	_spawn(PROP_SCENE, Vector3(-5.9, 0.0, -15.35), -12.0, "MahalCrateB", {"kind": "crate", "seed": 4})
	# A small stack of tyres and milk cans by the flyover houses.
	_spawn(PROP_SCENE, Vector3(-47.15, 0.0, -39.6), 0.0, "FlyoverTyres", {"kind": "tyrestack"})
	_spawn(PROP_SCENE, Vector3(-55.1, 0.0, -37.2), 0.0, "FlyoverMilkcanA", {"kind": "milkcan"})
	_spawn(PROP_SCENE, Vector3(-55.1, 0.0, -36.4), 0.0, "FlyoverMilkcanB", {"kind": "milkcan"})
	# Tea corner clutter near Chai Stop (on the sidewalk edge of the block).
	_spawn(PROP_SCENE, Vector3(-20.9, 0.0, 30.8), 0.0, "ChaiSign", {"kind": "signpost", "sign_text": "CHAI STOP"})
	_spawn(PROP_SCENE, Vector3(-13.0, 0.0, 30.78), 0.0, "ChaiMilkcan", {"kind": "milkcan"})


func _build_trees() -> void:
	# Blossom trees framing the temple square.
	var t1 := _spawn(TREE_SCENE, Vector3(5.35, 0.0, -42.0), 0.0, "TempleBlossomW", {"variant": 2, "size": 0.78, "seed": 4})
	t1.scale = Vector3.ONE
	_spawn(TREE_SCENE, Vector3(28.65, 0.0, -42.0), 120.0, "TempleBlossomE", {"variant": 2, "size": 0.78, "seed": 7})
	# Two street trees in planters along the outer ring (inside boundary corners).
	_spawn(TREE_SCENE, Vector3(-75.6, 0.0, 59.8), 40.0, "CornerTreeSW", {"variant": 1, "size": 0.85, "seed": 2, "has_collider": false})
	_spawn(TREE_SCENE, Vector3(75.6, 0.0, -59.8), 200.0, "CornerTreeNE", {"variant": 1, "size": 0.85, "seed": 3, "has_collider": false})
