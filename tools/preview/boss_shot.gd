extends Node3D
## Крупный план босса-рыбы (проверка фонаря): godot --path . --rendering-driver vulkan res://tools/preview/boss_shot.tscn -- yaw=40
var f := 0
var cam: Camera3D
var yaw := 0.0
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("yaw="): yaw = float(a.substr(4))
	var root := Node3D.new()
	add_child(root)
	var dk = DeepKing.new()
	var inner := Node3D.new()
	root.add_child(inner)
	dk._build(inner)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("1d4f6e")
	e.ambient_light_color = Color("8fc0d8")
	e.ambient_light_energy = 0.7
	env.environment = e
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60, 20, 0)
	root.add_child(sun)
	cam = Camera3D.new()
	root.add_child(cam)
	var d := Vector3(sin(deg_to_rad(yaw)), 0.2, cos(deg_to_rad(yaw))).normalized()
	cam.position = Vector3(2.5, 1.0, 0) + d * 9.0
	cam.look_at(Vector3(2.5, 1.0, 0))
func _process(_d: float) -> void:
	f += 1
	if f == 10:
		get_viewport().get_texture().get_image().save_png("/tmp/boss_%d.png" % int(yaw))
		get_tree().quit()

