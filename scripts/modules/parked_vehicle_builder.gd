class_name ParkedVehicleBuilder
extends StaticBody3D
## Wrapper around the CC0 Kenney car-kit GLB vehicles parked as street dressing.
## Model names: van, taxi, delivery, suv. Origin is at ground level, vehicle length along Z.

@export_enum("van", "taxi", "delivery", "suv") var model := "van"
@export var model_scale := 1.0
@export var tint := Color.WHITE
@export var has_collider := true

const PATHS := {
	"van": "res://assets/third_party/kenney/car-kit/van.glb",
	"taxi": "res://assets/third_party/kenney/car-kit/taxi.glb",
	"delivery": "res://assets/third_party/kenney/car-kit/delivery.glb",
	"suv": "res://assets/third_party/kenney/car-kit/suv.glb",
}
## Approximate local collider half extents (Kenney kit models are ~1.5 m wide, 2.7-3.3 m long).
const SIZES := {
	"van": Vector3(1.55, 1.5, 2.85),
	"taxi": Vector3(1.55, 1.7, 2.85),
	"delivery": Vector3(1.6, 2.55, 3.35),
	"suv": Vector3(1.6, 1.45, 2.65),
}


func _ready() -> void:
	var res: PackedScene = load(PATHS.get(model, PATHS["van"])) as PackedScene
	if res != null:
		var inst := res.instantiate() as Node3D
		if inst != null:
			inst.name = "Model"
			inst.scale = Vector3.ONE * model_scale
			# Kenney vehicles have their origin below ground (wheels at -Y), so lift to y = 0.
			var aabb := _model_aabb(inst, Transform3D.IDENTITY)
			inst.position = Vector3(-(aabb.position.x + aabb.size.x * 0.5), -aabb.position.y, -(aabb.position.z + aabb.size.z * 0.5))
			add_child(inst)
	var dims: Vector3 = SIZES.get(model, SIZES["van"]) * model_scale
	if has_collider:
		var shape := BoxShape3D.new()
		shape.size = dims
		var col := CollisionShape3D.new()
		col.name = "Collider"
		col.shape = shape
		col.position = Vector3(0.0, dims.y * 0.5, 0.0)
		add_child(col)


func _model_aabb(node: Node, xf: Transform3D) -> AABB:
	var out := AABB()
	var has := false
	var local := xf
	if node is Node3D:
		local = xf * (node as Node3D).transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		out = local * (node as MeshInstance3D).mesh.get_aabb()
		has = true
	for child in node.get_children():
		var ca := _model_aabb(child, local)
		if ca.size != Vector3.ZERO:
			if not has:
				out = ca
				has = true
			else:
				out = out.merge(ca)
	return out
