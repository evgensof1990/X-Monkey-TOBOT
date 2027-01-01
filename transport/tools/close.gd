extends Node3D
## Крупный план героя и машин сбоку.
var f := 0
func _ready() -> void:
	var g := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(80, 1, 80); cs.shape = bs; g.add_child(cs); g.position.y = -0.5; add_child(g)
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = bs.size; mi.mesh = bm; g.add_child(mi)
	var x := 0.0
	for k in ["firetruck", "lambo", "tractor"]:
		var c := Car.make(k, Color.RED); c.position = Vector3(x, 0.1, 0); c.rotation.y = -PI / 2; add_child(c); c.set_active(true); x += 8.0
	x = 2.0
	for n in ["blue", "red", "cowgirl", "robot"]:
		var p := Person.make(n); p.position = Vector3(x, 0.1, 5); p.rotation.y = PI if n != "red" else 0.0; add_child(p); p.play("idle"); x += 3.0
	var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color("5f7f9f"); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color.WHITE; e.ambient_light_energy = 0.8
	var we := WorldEnvironment.new(); we.environment = e; add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, 30, 0); add_child(sun)
	var cam := Camera3D.new(); add_child(cam); cam.position = Vector3(8, 3.5, 15); cam.fov = 50; cam.look_at(Vector3(8, 1, 0))
func _process(_d) -> void:
	f += 1
	if f == 40: get_viewport().get_texture().get_image().save_png("/tmp/close.png"); get_tree().quit()
