extends Node3D
## Снимки Искрограда для сравнения графики (без игры, только город и свет):
## godot --path . --rendering-driver vulkan --resolution 1600x900 res://tools/preview/city_shot.tscn -- gfx=3
## Сохраняет /tmp/city_g<gfx>_v<вид>.png для видов: 0 — как в игре (сверху),
## 1 — с улицы, 2 — с улицы против солнца, 3 — над городом, 4 — площадь и лужи.
const SETTLE := 45   # кадров на вид: SDFGI, туман и TAA успевают «сойтись»
var f := 0
var view := 0
var gfx := 3
var views: Array = []
var only := []      # only=0,2 — снять только эти виды
var cam: Camera3D


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("gfx="):
			gfx = int(a.substr(4))
		if a.begins_with("only="):
			for v in a.substr(5).split(","):
				only.append(int(v))
	Game.gfx = gfx
	Game.apply_gfx()
	var map := CityMap.new()
	map.look_max = Game.gfx_max()
	map.build(self)
	CityLook.setup(self, Game.gfx_max())
	Game.tune_scene(self)
	var r1 := CityMap.road_center(1)
	var r2 := CityMap.road_center(2)
	# пара тоботов-машин на улице для масштаба
	for k in 3:
		var n := Node3D.new()
		add_child(n)
		n.position = Vector3(r1 + 1.0 + k * 0.2, 0, r2 - 6.0 - k * 5.0)
		n.rotation.y = PI * (0.0 if k != 1 else 1.0)
		Models.build_car(n, Heroes.data(["Y", "X", "Z"][k]))
	cam = Camera3D.new()
	cam.fov = 50.0
	cam.far = 400.0
	add_child(cam)
	cam.current = true
	var focus := Vector3(r1, 0, r1)
	views = [
		[focus + Vector3(0, 16.5, 11.0), focus + Vector3(0, 0.5, 0)],
		[Vector3(r1 + 1.5, 1.6, r2 + 2.0), Vector3(r1 + 0.5, 2.6, r1 - 30.0)],
		[Vector3(r1 + 2.5, 1.5, r2 - 24.0), Vector3(r1 + 0.5, 3.5, r2 + 40.0)],
		[Vector3(-14.0, 42.0, CityMap.SIZE + 14.0), Vector3(CityMap.SIZE * 0.5, 0.0, CityMap.SIZE * 0.45)],
		[Vector3(r2 + 4.0, 7.0, r2 + 4.0 + 26.0), Vector3(r2 + 4.0, 0.0, r2 + 4.0)],
	]
	if not only.is_empty():
		view = only[0]
	_set_view()


func _set_view() -> void:
	cam.position = views[view][0]
	cam.look_at(views[view][1], Vector3.UP)


func _process(_d: float) -> void:
	f += 1
	if f < SETTLE:
		return
	get_viewport().get_texture().get_image().save_png("/tmp/city_g%d_v%d.png" % [gfx, view])
	print("SAVED view ", view)
	f = 0
	view += 1
	if not only.is_empty():
		var i := only.find(view - 1) + 1
		view = only[i] if i < only.size() else views.size()
	if view >= views.size():
		get_tree().quit()
		return
	_set_view()
