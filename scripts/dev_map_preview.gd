extends Node3D
## Dev-only preview scene: builds the world and aims a camera at a named view.
## Usage: MAP_VIEW=temple godot --path . scenes/dev_map_preview.tscn

const VIEWS := {
	"overview": [Vector3(-42.0, 74.0, 88.0), Vector3(0.0, 0.0, -8.0), 58.0],
	"top": [Vector3(0.0, 165.0, 2.0), Vector3(0.0, 0.0, 0.0), 50.0],
	"temple": [Vector3(17.0, 2.7, -23.4), Vector3(17.4, 4.2, -40.0), 68.0],
	"temple_side": [Vector3(2.0, 8.0, -30.0), Vector3(17.5, 4.5, -38.0), 64.0],
	"chowk": [Vector3(2.5, 2.9, 1.5), Vector3(17.5, 3.4, 13.0), 68.0],
	"bazaar": [Vector3(35.5, 4.6, 27.0), Vector3(52.0, 2.4, 39.5), 68.0],
	"bazaar_in": [Vector3(52.0, 3.0, 36.0), Vector3(52.5, 2.6, 45.0), 74.0],
	"mahal": [Vector3(-3.0, 3.6, 0.0), Vector3(-17.0, 3.8, -19.0), 66.0],
	"gate": [Vector3(-17.0, 2.6, -47.6), Vector3(-17.0, 4.8, -56.5), 70.0],
	"gully": [Vector3(-17.75, 2.5, 1.0), Vector3(-17.75, 2.8, 24.0), 70.0],
	"flyover": [Vector3(-35.6, 4.6, -21.5), Vector3(-51.0, 2.6, -39.0), 68.0],
	"street": [Vector3(-2.5, 2.3, 44.0), Vector3(0.0, 3.4, -12.0), 66.0],
	"street2": [Vector3(2.5, 2.3, -20.0), Vector3(-4.0, 3.0, 30.0), 66.0],
	"outskirts": [Vector3(104.0, 18.0, 92.0), Vector3(10.0, 4.0, -10.0), 58.0],
	"ramp_north": [Vector3(-51.0, 2.4, -53.5), Vector3(-51.0, 2.4, -40.0), 68.0],
	"ramp_side": [Vector3(-43.5, 3.4, -27.5), Vector3(-51.0, 1.6, -39.0), 68.0],
	"parked": [Vector3(4.5, 2.0, 13.0), Vector3(8.2, 0.8, 17.4), 60.0],
	"roadblock": [Vector3(-34.0, 3.0, 8.0), Vector3(-34.0, 3.2, 24.0), 68.0],
}

func _ready() -> void:
	var world := Node3D.new()
	world.name = "World"
	world.set_script(WorldBuilder)
	add_child(world)
	var cam := Camera3D.new()
	cam.name = "PreviewCam"
	cam.current = true
	cam.near = 0.1
	cam.far = 900.0
	add_child(cam)
	var view_name := OS.get_environment("MAP_VIEW")
	if view_name == "":
		view_name = "overview"
	var v: Array = VIEWS.get(view_name, VIEWS["overview"])
	cam.fov = v[2]
	cam.look_at_from_position(v[0], v[1], Vector3.UP)
	if OS.get_environment("MAP_SHOW_HUD") == "1":
		var layer := CanvasLayer.new()
		var label := Label.new()
		label.text = "VIEW: " + view_name
		label.position = Vector2(24, 20)
		label.add_theme_font_size_override("font_size", 28)
		layer.add_child(label)
		add_child(layer)
