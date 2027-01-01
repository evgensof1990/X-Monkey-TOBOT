extends Node3D
## Все модели рядом: нос должен смотреть вправо (стрелка — ось -Z).
var f := 0
func _ready() -> void:
	var i := 0
	for n in ["cross","firetruck","ioniq","lambo","mini","moped","sport","suv","tank","tractor","plane","heli","griffon","train","sub"]:
		var s: Node3D = load("res://assets/cars/%s.glb" % n).instantiate()
		add_child(s)
		s.position = Vector3((i % 4) * 6.0, 0, (i / 4) * 5.0)
		s.rotation.y = -PI / 2
		i += 1
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("5f7f9f")
	e.ambient_light_color = Color.WHITE
	e.ambient_light_energy = 0.8
	var we := WorldEnvironment.new(); we.environment = e; add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, 30, 0); add_child(sun)
	var cam := Camera3D.new(); add_child(cam)
	cam.position = Vector3(9, 14, 24); cam.fov = 50; cam.look_at(Vector3(9, 0, 8))
func _process(_d): 
	f += 1
	if f == 6:
		get_viewport().get_texture().get_image().save_png("/tmp/models.png"); get_tree().quit()
