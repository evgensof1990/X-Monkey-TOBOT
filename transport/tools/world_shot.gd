extends Node3D
## Снимки мира без игры: -- view=0,1,2 gfx=1
const V := [
	[Vector3(86, 2.2, 92), Vector3(92, 6, 20)], [Vector3(40, 60, 330), Vector3(70, 0, 100)],
	[Vector3(-170, 3, 30), Vector3(-130, 0, -40)], [Vector3(-400, 14, 160), Vector3(-370, 0, 0)],
	[Vector3(92, 3, -300), Vector3(70, 3, -240)], [Vector3(150, 9, 320), Vector3(60, 2, 290)],
	[Vector3(92, 12, 60), Vector3(130, 0, 10)], [Vector3(-292, 3, -330), Vector3(-288, 4, -400)],
	[Vector3(-300, 260, 420), Vector3(0, 0, -60)], [Vector3(35, 5, 22), Vector3(55, 3, 2)]]
var f := 0
var list := [0]
var cam: Camera3D
var w: World
func _ready() -> void:
	if Game.args.has("view"):
		list = Array(Game.args.view.split(",")).map(func(s): return int(s))
	var t := Time.get_ticks_msec()
	w = World.new(); add_child(w); w.build(1)
	print("build ms ", Time.get_ticks_msec() - t)
	cam = Camera3D.new(); cam.far = 4000; cam.fov = 65; add_child(cam); _aim()
func _aim(): cam.look_at_from_position(V[list[0]][0], V[list[0]][1])
func _process(_d):
	f += 1
	if f >= 5:
		f = 0
		get_viewport().get_texture().get_image().save_png("/tmp/w%d.png" % list[0]); list.pop_front()
		if list.is_empty(): get_tree().quit()
		else: _aim()
