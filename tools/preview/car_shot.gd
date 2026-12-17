extends Node3D
## Машины героев рядом (проверка башенок): godot --path . --rendering-driver vulkan res://tools/preview/car_shot.tscn -- heroes=TB,TR,B,H,L
var f := 0


func _ready() -> void:
	var ids := ["TB", "TR", "B", "H", "L", "P"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("heroes="):
			ids = Array(a.substr(7).split(","))
	var x := 0.0
	for id in ids:
		var n := Node3D.new()
		add_child(n)
		n.position = Vector3(x, 0, 0)
		n.rotation.y = deg_to_rad(-60)
		Models.build_car(n, Heroes.data(id))
		x += 2.6
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("5f7f9f")
	e.ambient_light_color = Color.WHITE
	e.ambient_light_energy = 0.6
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sun)
	var cam := Camera3D.new()
	add_child(cam)
	var c := Vector3((x - 2.6) * 0.5, 0.4, 0)
	cam.position = c + Vector3(0, 2.6, 5.0 + x * 0.25)
	cam.fov = 40.0
	cam.look_at(c)


func _process(_d: float) -> void:
	f += 1
	if f == 10:
		get_viewport().get_texture().get_image().save_png("/tmp/cars.png")
		get_tree().quit()
