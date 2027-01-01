extends Node
## Снимки настоящей игры: -- shot=start,river,... out=/tmp/s  (рендер идёт только на последних кадрах)
var play: Play
var P: Player
var Q: Player
func _ready() -> void:
	play = load("res://scenes/main.tscn").instantiate(); add_child(play)
	var list := String(Game.args.get("shot", "city")).split(",")
	if list[0] == "title":
		await sim(0.3); await snap("title"); get_tree().quit(); return
	Pads.virt = {100: {}, 101: {}}
	await sim(0.1)
	play.start([100, 101] if not Game.args.has("one") else [100])
	P = play.players[0]; Q = play.players[1] if play.players.size() > 1 else null
	for s in list:
		var t0 := Time.get_ticks_msec(); await call("s_" + s); print("sim ", s, " ", Time.get_ticks_msec() - t0); await snap(s); print("t ", Time.get_ticks_msec() - t0)
	get_tree().quit()
func sim(t: float) -> void:
	# снимаем только нужные кадры: запускать с --fixed-fps 60
	RenderingServer.render_loop_enabled = false
	views(true)
	for i in int(t * 60): await get_tree().physics_frame
func views(off: bool) -> void:
	# под Vulkan кадры рисуются и при выключенном цикле: прячем 3D на время симуляции
	get_viewport().disable_3d = off
	for v in get_tree().root.find_children("*", "SubViewport", true, false): v.disable_3d = off
func snap(n: String) -> void:
	if DisplayServer.get_name() == "headless": return
	RenderingServer.render_loop_enabled = true
	views(false)
	for i in int(Game.args.get("frames", "4")): await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [Game.args.get("out", "/tmp/s"), n]); print("saved ", n)
func find(k: String, near := Vector3.ZERO) -> Node:
	var best: Node = null; var bd := 1e18
	for r in play.rides:
		if r.kind == k and not r.has_meta("ai") and r.global_position.distance_to(near) < bd: bd = r.global_position.distance_to(near); best = r
	return best
func put(v: Vehicle, p: Vector3, yaw: float, vel := Vector3.ZERO) -> void:
	v.global_transform = Transform3D(Basis(Vector3.UP, yaw), p); v.linear_velocity = vel; v._prev_v = vel; v.angular_velocity = Vector3.ZERO; v.sleeping = false; await sim(0.05)
func ride(p: Player, v: Node) -> void:
	if p.ride: p.leave()
	p.enter(v); await sim(0.15)
func pad(d: Dictionary, n := 0) -> void: Pads.virt[100 + n] = d
func s_city() -> void:
	var c: Car = find("lambo"); await ride(P, c); await put(c, Vector3(92.3, 0.1, 110), 0, Vector3(0, 0, -25)); pad({"rt": 1.0}); await sim(1.2)
func s_start() -> void:
	await sim(1.0)
func s_wreck() -> void:
	var c: Car = find("suv"); await ride(P, c); await put(c, Vector3(104, 0.1, 0), PI)
	c.take_hit(Vector3(-0.6, 0.7, -2.3), 12); c.take_hit(Vector3(0.8, 0.6, -2.3), 10); c.take_hit(Vector3(1, 0.9, 0.4), 11); c.take_hit(Vector3(0, 1.8, 0), 8); c.dirt = 0.5; c.refresh_skin()
	P.yaw = 0.7; pad({"look": Vector2(0.001, 0)}); P.leave(); P.global_position = Vector3(101.5, 0.2, 6); await sim(2.2); P.yaw = -0.35; P.pitch = 0.25; P._look_t = 9
	if Q:
		var a := play.owners[0]; await ride(Q, c); await put(c, a.spot.origin + Vector3.UP * 0.1, a.spot.basis.get_euler().y); await sim(0.3); await put(a.car as Vehicle, Vector3(130, 0.1, -5), 0); a.car.last_driver = Q; Q.leave(); a.check(); a.t = 15.0
		await sim(9.0); Q.global_position = a.spot.origin + Vector3(6, 0.2, -signf(a.door.z - a.spot.origin.z) * 5); await sim(0.4); Q._look_t = 9; var d := a.spot.origin - Q.global_position; Q.yaw = atan2(-d.x, -d.z); Q.pitch = 0.2
func s_sea() -> void:
	var b: Node = find("speedboat", Vector3(20, 0, 320)); await ride(P, b); await put(b, Vector3(60, -3, 370), -1.9); pad({"rt": 1.0}); await sim(3.0)
	if Q: var f: Node = find("ferry"); await ride(Q, f); await sim(1.5)
func s_river() -> void:
	var c: Car = find("cross", Vector3(118, 0, 275)); await ride(P, c); await put(c, Vector3(Layout.river_x(-80) + 32, 0.3, -80), PI / 2, Vector3(-14, 2, 0)); pad({"rt": 1.0})
	if Q: var j: Node = find("jet"); await ride(Q, j); await put(j, Vector3(-60, 70, 260), 0.25, Vector3(-10, 0, -50)); j.set_active(true); pad({"rt": 0.8, "move": Vector2(0.4, 0)}, 1)
	await sim(3.6)
func s_air() -> void:
	await ride(P, play.cargo); await sim(1.0)
	if Q: await ride(Q, find("heli")); var c: Node = find("mini"); Q.ride.global_position = c.global_position + Vector3(0, 9, 0); await sim(0.3); pad({"x": true}, 1); await sim(0.1); pad({"rt": 1.0}, 1); await sim(3); pad({}, 1)
func s_train() -> void:
	await ride(P, play.train); pad({"rt": 1.0}); await sim(7.0)
	if Q: Q.global_position = Vector3(4, 0.3, -236); Q.yaw = 0.3; await sim(0.3)
func s_dusk() -> void:
	var c: Car = find("sport"); await ride(P, c); await put(c, Vector3(-140, 0.1, -27.5), PI / 2 + 0.2, Vector3(-22, 0, 2)); pad({"rt": 1.0}); await sim(0.5)
func s_forest() -> void:
	var c: Car = find("suv"); await ride(P, c); await put(c, Vector3(-292.5, 0.1, -330), 0, Vector3(0, 0, -24)); pad({"rt": 1.0}); await sim(0.8)
	if Q: Q.global_position = Vector3(-290, 0.2, -395); Q.yaw = 0.3; await sim(0.3)

func s_garage() -> void:
	# крупный план колёс и кузова
	P.global_position = Vector3(125, 0.2, -6); P.yaw = 0.15; P.pitch = 0.12; P._look_t = 9
	if Q: Q.global_position = Vector3(135, 0.2, -7); Q.yaw = -0.3; Q.pitch = 0.12; Q._look_t = 9
	await sim(0.3)

func s_deep() -> void:
	# подлодка и утонувшая машина под водой
	var b: Node = find("sub"); await ride(P, b); await sim(0.3); pad({"rb": true}); await sim(5.0); pad({"rt": 0.5}); await sim(1.0)
	if Q: var c: Car = find("cross", Vector3(118, 0, 275)); await ride(Q, c); await put(c, Vector3(Layout.river_x(-80) + 32, 0.3, -80), PI / 2, Vector3(-14, 2, 0)); pad({"rt": 1.0}, 1); await sim(2.6)
