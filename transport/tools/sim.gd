extends Node
## Автопроверка без картинки: настоящая игра, два «виртуальных» джойстика, сценарии по очереди.
## godot --headless --fixed-fps 60 --path . res://tools/sim.tscn -- test=drive,swap traffic=0
var play: Play
var P: Player
var Q: Player
var fails := 0

func _ready() -> void:
	play = load("res://scenes/main.tscn").instantiate()
	add_child(play)
	Pads.virt = {100: {}, 101: {}}
	await wait(0.3)
	play.start([100, 101])
	P = play.players[0]; Q = play.players[1]
	await wait(0.5)
	for t in String(Game.args.get("test", "drive")).split(","):
		var t0 := Time.get_ticks_msec()
		await call("t_" + t)
		print("   (%s: %.1f s)" % [t, (Time.get_ticks_msec() - t0) / 1000.0])
	print("DONE fails=", fails)
	get_tree().quit(1 if fails else 0)

func wait(s: float) -> void:
	for i in int(s * 60): await get_tree().physics_frame
func pad(d: Dictionary, n: int = 0) -> void: Pads.virt[100 + n] = d
func tap(k: String, n: int = 0) -> void:
	pad({k: true}, n); await wait(0.1); pad({}, n); await wait(0.1)
func ok(c: bool, s: String) -> void:
	print(("ok   " if c else "FAIL ") + s)
	if not c: fails += 1
func find(k: String, near := Vector3.INF) -> Node:
	var best: Node = null; var bd := 1e18
	for r in play.rides:
		if r.kind == k and not r.has_meta("ai"):
			var d: float = 0.0 if near == Vector3.INF else r.global_position.distance_to(near)
			if d < bd: bd = d; best = r
	return best
func put(v: Vehicle, p: Vector3, yaw: float, vel := Vector3.ZERO) -> void:
	v.global_transform = Transform3D(Basis(Vector3.UP, yaw), p); v.linear_velocity = vel; v.angular_velocity = Vector3.ZERO
	v._prev_v = vel; v.sleeping = false
	await wait(0.05)
func out() -> void:
	if P.ride: P.leave()
	P.global_position = Vector3(113, 0.2, -3); P.velocity = Vector3.ZERO; pad({}); await wait(0.2)
func inn(r: Node) -> void:
	await out(); P.enter(r); await wait(0.2)
func v3(v: Vector3) -> String: return "(%.1f %.1f %.1f)" % [v.x, v.y, v.z]

func t_idle() -> void:
	var b := {}
	for r in play.rides:
		if r is Vehicle: b[r] = r.global_position
	await wait(6)
	for r in b:
		var d: float = r.global_position.distance_to(b[r])
		if not r.has_meta("ai") and d > 0.7: ok(false, "сдвинулся %s %s -> %s" % [r.kind, v3(b[r]), v3(r.global_position)])
		if not r.has_meta("ai") and r.damage > 0: ok(false, "повреждён стоя %s %.1f" % [r.kind, r.damage])
	ok(true, "стоянка проверена, спят %d из %d" % [play.rides.filter(func(r): return r is Vehicle and r.sleeping).size(), play.rides.size()])

func t_walk() -> void:
	await out()
	var a := P.global_position
	pad({"move": Vector2(0, -1)}); await wait(1); pad({})
	ok(P.global_position.distance_to(a) > 3.5, "идёт: %.1f м" % P.global_position.distance_to(a))
	P.global_position = find("lambo").global_position + Vector3(0, 0.1, 4.0); P.velocity = Vector3.ZERO
	await wait(0.3)
	ok(P.near != null, "рядом " + (P.near.title if P.near else "нет"))
	await tap("y"); ok(P.ride is Car, "сел")
	await tap("y"); ok(P.ride == null, "вышел")

func t_drive() -> void:
	for k in Car.SPEC:
		var c: Car = find(k)
		await inn(c); await put(c, Vector3(-290, 0.1, 100), 0)
		await wait(0.6)
		var y := c.global_position.y
		pad({"rt": 1.0}); await wait(4); var v4 := c.speed(); await wait(4)
		var z := c.global_position
		ok(c.speed() > 9 and absf(z.x + 290) < 4 and c.global_basis.y.y > 0.95, "%s: y0=%.2f v4=%.0f v8=%.0f км/ч, пос %s, урон %.0f" % [k, y, v4 * 3.6, c.speed() * 3.6, v3(z), c.damage])
		pad({"lt": 1.0})
		var t := 0.0
		while c.speed() > 0.5 and t < 8: await wait(0.1); t += 0.1
		ok(t < 7, "  тормоз %.1f с" % t)
		await put(c, Vector3(-470, 0.1, 0), 0, Vector3(0, 0, -14)); pad({"rt": 0.5, "move": Vector2(1, 0)}); await wait(2.5)
		ok(c.global_position.x > -466 and c.global_basis.y.y > 0.8, "  поворот вправо x=%.1f крен %.2f" % [c.global_position.x, c.global_basis.y.y])
		await put(c, c.home.origin, PI); pad({}); await wait(0.3); await out()

func t_crash() -> void:
	var c: Car = find("sport")
	await inn(c); await put(c, Vector3(-345, 0.1, -95), PI, Vector3(0, 0, 0))
	await put(c, Vector3(-342, 0.1, 10), PI, Vector3(0, 0, 25)); pad({"rt": 1.0}); await wait(1.5)
	ok(c.damage > 20 and c.dents.size() > 0, "стена 90 км/ч: урон %.0f вмятин %d" % [c.damage, c.dents.size()])
	for i in 6:
		await put(c, Vector3(-342, 0.1, 10), PI, Vector3(0, 0, 25)); await wait(1.2)
	ok(c.damage >= 100 and P.done.has("wreck"), "разбита: %.0f" % c.damage)
	await put(c, Vector3(122, 0.1, 29), -PI / 2, Vector3(4, 0, 0)); pad({}); await wait(1.5)
	ok(c.damage == 0 and P.done.has("paint"), "мастерская: %.0f" % c.damage)

func t_swap() -> void:
	var o: CarOwner = play.owners[0]
	var mine: Car = find("mini")
	await inn(mine); mine.set_damage(85)
	var theirs: Vehicle = o.car
	await put(theirs, Vector3(200, 0.1, 90), 0); theirs.last_driver = P
	await put(mine, o.spot.origin + Vector3.UP * 0.1, 0); await wait(0.5); P.leave(); P.global_position = Vector3(113, 0.2, -3)
	var t := 0.0
	while o.verdict == "" and t < 60: await wait(0.5); t += 0.5
	ok(o.verdict == "swap" and P.done.has("swap"), "подмена: '%s' за %.0f с, %s" % [o.verdict, t, o.bubble.text])
	var o2: CarOwner = play.owners[1]
	await put(o2.car, Vector3(210, 0.1, 100), 0); o2.car.last_driver = Q
	t = 0
	while o2.verdict == "" and t < 70: await wait(0.5); t += 0.5
	ok(o2.verdict == "stolen" and Q.done.has("steal"), "угон: '%s' %.0f с" % [o2.verdict, t])

func t_drown() -> void:
	var c: Car = find("cross", Vector3(118, 0, 275))
	await inn(c); await put(c, Vector3(Layout.river_x(-80) + 32, 0.3, -80), PI / 2, Vector3(-14, 2, 0)); pad({"rt": 1.0})
	var t := 0.0
	while not c.sunk and t < 30: await wait(0.25); t += 0.25
	ok(c.sunk and P.done.has("drown"), "утонула за %.1f с, y=%.1f" % [t, c.global_position.y])
	await wait(3); ok(P.ride == null, "водитель выбрался, y=%.1f плывёт=%s" % [P.global_position.y, P.swim])
	for i in 300:
		var d := Basis(Vector3.UP, P.yaw).inverse() * Vector3(1, 0, 0); pad({"move": Vector2(d.x, d.z)}); await wait(0.05)
	ok(not P.swim and P.global_position.y > -1.5, "вышел на берег %s" % v3(P.global_position))

func t_jet() -> void:
	var a: Airplane = find("jet")
	await inn(a); await put(a, Vector3(-470, 0.1, -200), PI); pad({"rt": 1.0}); await wait(6)
	print("   разбег v=%.0f y=%.1f" % [a.speed(), a.global_position.y])
	pad({"rt": 1.0, "move": Vector2(0, -0.6)}); await wait(4)
	ok(a.global_position.y > 15 and a.damage < 5, "взлёт y=%.0f v=%.0f урон %.0f" % [a.global_position.y, a.speed(), a.damage])
	pad({"move": Vector2(-1, 0)}); var y0 := a.global_rotation.y; await wait(4)
	ok(wrapf(a.global_rotation.y - y0, -PI, PI) > 0.4 and a.global_position.y > 20, "левый вираж %.2f рад y=%.0f крен %.2f" % [wrapf(a.global_rotation.y - y0, -PI, PI), a.global_position.y, a.global_basis.x.y])
	pad({}); await wait(5)
	pad({}); await wait(3); ok(absf(a.global_basis.x.y) < 0.15 and P.done.has("fly"), "сам выровнялся, крен %.2f y=%.0f v=%.0f" % [a.global_basis.x.y, a.global_position.y, a.speed()])
	await tap("y"); ok(P.chute and P.done.has("chute"), "парашют"); var t := 0.0
	while P.chute and t < 90: await wait(0.5); t += 0.5
	ok(not P.chute, "приземлился за %.0f с %s" % [t, v3(P.global_position)])

func t_land() -> void:
	var a: Airplane = find("jet")
	await inn(a); await put(a, Vector3(-470, 40, 560), 0, Vector3(0, 0, -45)); a.set_active(true)
	for i in 400:
		var want := clampf((a.global_position.z - 170) * 0.09, 0.6, 60)
		pad({"lt": 0.0 if a.speed() < 34 and a.global_position.y > 9 else 1.0, "move": Vector2(0, -clampf((clampf((want - a.global_position.y) * 0.5, -7, 5) - a.linear_velocity.y) * 0.045, -0.5, 0.5))})
		await wait(0.1)
		if i % 10 == 0: print("   z=%.0f y=%.1f v=%.0f vy=%.1f pitch=%.2f gr=%s dmg=%.0f" % [a.global_position.z, a.global_position.y, a.speed(), a.linear_velocity.y, -a.global_basis.z.y, a.grounded, a.damage])
		if a.grounded and a.speed() < 1: break
	ok(a.damage < 15 and a.speed() < 2 and a.grounded, "посадка %s v=%.0f урон %.0f" % [v3(a.global_position), a.speed(), a.damage])

func t_cargo() -> void:
	# машина заезжает по рампе сама, рейс улетает с ней и возвращается
	var a: Airplane = play.cargo
	var c: Car = find("mini", Vector3(-360, 0, 48))
	await inn(c)
	var bk := a.global_basis.z
	await put(c, a.global_position + bk * 27 + Vector3.UP * 0.1, a.global_rotation.y); await wait(0.3)
	for i in 150:
		var l := a.to_local(c.global_position)
		if l.z < 3: break
		pad({"rt": 0.7 if c.speed() < 5 else 0.0}); await wait(0.1)
	pad({"lt": 1.0}); await wait(1.0); pad({"a": true}); await wait(0.5)
	var l := a.to_local(c.global_position)
	ok(a.bay.box.has_point(l + Vector3.UP * 0.5), "заехал в отсек: %s" % v3(l))
	print("   урон %.0f" % c.damage)
	P.leave(); P.global_position = a.to_global(Vector3(14, 1, 14)); pad({})
	c.crashed.connect(func(p, w): print("   удар %.1f %s %s ramp %.2f car %s" % [p, w, v3(a.to_local(c.global_position)), a.ramp, c.carrier]))
	a.route.wait = 5.0
	if Game.args.has("short"): await wait(9); return
	var t := 0.0
	while not a.route.flying and t < 20: await wait(0.25); t += 0.25
	ok(a.bay.items.size() == 1 and P.done.has("secret"), "тайный груз: %d, %.0f с" % [a.bay.items.size(), t])
	t = 0; var ymax := 0.0; c.crashed.connect(func(p, w): print("   удар %.1f %s z=%.1f ramp %.2f" % [p, w, a.to_local(c.global_position).z, a.ramp]))
	while a.route.flying and t < 200:
		await wait(0.25); t += 0.25; ymax = maxf(ymax, a.global_position.y)
	ok(not a.route.flying and ymax > 90, "рейс вернулся за %.0f с, высота %.0f" % [t, ymax])
	print("   до выгрузки урон %.0f" % c.damage); await wait(4); ok(c.carrier == null and not c.freeze and c.damage < 5, "выгружена, урон %.0f, %s" % [c.damage, v3(a.to_local(c.global_position))])

func t_cargofly() -> void:
	var a: Airplane = play.cargo
	var c: Car = find("mini", Vector3(-360, 0, 48))
	await put(c, a.to_global(Vector3(0, 1.75, -3)), a.global_rotation.y); await wait(0.5)
	await inn(a); ok(a.route == null, "угнал рейс")
	await tap("x"); await wait(3); ok(a.bay.items.size() == 1, "груз закрыт")
	a.global_transform = Transform3D(Basis(Vector3.UP, PI), Vector3(-470, 0.1, -330)); a.linear_velocity = Vector3.ZERO; await wait(0.5)
	pad({"rt": 1.0}); await wait(10); print("   v=%.0f" % a.speed())
	pad({"rt": 1.0, "move": Vector2(0, -0.7)}); await wait(8)
	ok(a.global_position.y > 15 and a.damage < 5, "взлёт y=%.0f v=%.0f урон %.0f" % [a.global_position.y, a.speed(), a.damage])
	await tap("x"); pad({"rt": 1.0, "move": Vector2(0, -0.3)}); await wait(6)
	ok(P.done.has("airdrop") and c.carrier == null, "сброс: машина y=%.0f, самолёт y=%.0f, до неё %.0f м" % [c.global_position.y, a.global_position.y, c.global_position.distance_to(a.global_position)])
	ok(c.global_position.distance_to(a.global_position) > 20, "выпала из отсека")

func t_heli() -> void:
	var h: Heli = find("heli", Vector3(150, 0, 3)); var c: Car = find("lambo")
	await inn(h); pad({"rt": 1.0}); await wait(4)
	ok(h.global_position.y > 8 and h.global_basis.y.y > 0.95, "вверх y=%.1f" % h.global_position.y)
	var y0 := h.global_rotation.y; pad({"move": Vector2(0, -1)}); await wait(3)
	ok(h.speed() > 12, "вперёд %.0f м/с, наклон %.2f" % [h.speed(), h.global_basis.y.y])
	pad({}); await wait(3); ok(h.linear_velocity.length() < 1.5, "завис %.1f" % h.linear_velocity.length())
	h.global_position = c.global_position + Vector3(0, 9, 1); h.linear_velocity = Vector3.ZERO; await wait(0.3)
	await tap("x"); ok(h.load_v != null, "магнит: " + (h.load_v.kind if h.load_v else "-"))
	pad({"rt": 1.0}); await wait(4); var v := h.load_v
	ok(v != null and v.global_position.y > 5 and P.done.has("magnet"), "поднял y=%.1f вертолёт %.1f" % [v.global_position.y if v else 0.0, h.global_position.y])
	pad({}); await tap("x"); await wait(3); ok(v.global_position.y < 3, "отпустил, урон %.0f" % v.damage)

func t_boat() -> void:
	for k in ["speedboat", "sub"]:
		var b: Boat = find(k, Vector3(24, 0, 325)); await inn(b); print("   %s y=%.2f" % [k, b.global_position.y])
		await put(b, Vector3(60, b.global_position.y, 400), PI); pad({"rt": 1.0}); await wait(6)
		ok(b.speed() > 8 and b.global_basis.y.y > 0.85, "%s v=%.0f y=%.1f крен %.2f" % [k, b.speed(), b.global_position.y, b.global_basis.y.y])
		var y0 := b.global_rotation.y; pad({"rt": 1.0, "move": Vector2(1, 0)}); await wait(3)
		ok(wrapf(b.global_rotation.y - y0, -PI, PI) < -0.5, "  вправо %.2f" % wrapf(b.global_rotation.y - y0, -PI, PI))
		if k == "sub":
			pad({"rb": true}); await wait(5); ok(b.global_position.y < -8 and P.done.has("dive"), "  погружение y=%.1f" % b.global_position.y)
			pad({"lb": true}); await wait(5); ok(b.global_position.y > -6, "  всплытие y=%.1f" % b.global_position.y)
		await put(b, b.home.origin, PI)

func t_ferry() -> void:
	var f: Boat = find("ferry"); await wait(1)
	print("   паром y=%.2f палуба %.2f нос z=%.1f крен %.3f" % [f.global_position.y, f.global_position.y + 5.2, f.to_global(Vector3(0, 5, -22.5)).z, f.global_basis.y.y])
	var c: Car = find("suv", Vector3(108, 0, -13)); await inn(c); await put(c, Vector3(95, 0.1, 282), PI)
	for i in 120:
		if c.global_position.z > 332: break
		pad({"rt": 0.6 if c.speed() < 6 else 0.0}); await wait(0.1)
	pad({"lt": 1.0}); await wait(1); pad({"a": true}); await wait(0.5)
	ok(f.bay.inside().has(c), "заехал на паром %s урон %.0f" % [v3(f.to_local(c.global_position)), c.damage])
	P.leave(); await wait(0.2); P.enter(f); await wait(0.2)
	await tap("x"); await wait(4); ok(f.bay.items.size() == 1 and P.done.has("cruise"), "закреплена")
	pad({"lt": 1.0}); await wait(12); ok(f.global_position.z > 345, "отплыл z=%.0f v=%.1f" % [f.global_position.z, f.speed()])
	ok(c.global_position.distance_to(f.global_position) < 20 and f.global_basis.y.y > 0.97, "машина на борту, крен %.3f" % f.global_basis.y.y)

func t_train() -> void:
	var t: Train = play.train
	print("   голова %s хвост %s" % [v3(t.head().global_position), v3(t.cars[3].body.global_position)])
	var c: Car = find("mini", Vector3(4, 0, -228)); await inn(c)
	await put(c, Vector3(12, 0.1, -229), 0); await wait(0.2)
	for i in 120:
		if c.global_position.z < -249.5: break
		pad({"rt": 0.7 if c.speed() < 4 else 0.0}); await wait(0.1)
	pad({"lt": 1.0}); await wait(0.4); pad({"a": true}); await wait(0.5)
	ok(t.bay.inside().has(c) or t.bay.items.has(c), "на платформе поезда %s (вагон %s) урон %.0f" % [v3(c.global_position), v3(t.cars[3].body.global_position), c.damage])
	t.wait = 1.0; await wait(12)
	ok(c.carrier != null and P.done.has("rider"), "едет на поезде v=%.0f %s" % [t.v, v3(c.global_position)])
	await out()
	P.enter(t); await wait(0.1); ok(P.ride == t, "в кабине"); pad({"rt": 1.0}); await wait(9)
	ok(t.v > 25, "разогнал поезд %.0f" % t.v)
	var s: Car = find("suv", Vector3(108, 0, -13)); var p := t._at(t.d + 150); var p2 := t._at(t.d + 151)
	await put(s, p + Vector3.UP * 0.2, atan2(p.x - p2.x, p.z - p2.z) + PI / 2); await wait(5)
	ok(P.done.has("ram") and s.damage > 50 and s.global_position.distance_to(p) > 8, "таран: урон %.0f отлетела на %.0f м, y=%.1f" % [s.damage, s.global_position.distance_to(p), s.global_position.y])
	P.leave(); pad({}); var w := 0.0
	while not (t.wait > 15 and absf(t.v) < 0.01) and w < 150: await wait(0.5); w += 0.5
	ok(absf(t.d - Train.STOP) < 2.5, "сам вернулся на станцию d=%.1f за %.0f с" % [t.d, w])

func t_traffic() -> void:
	var n: int = play.traffic.list.size(); var tot := {}; var last := {}
	for e in play.traffic.list: tot[e.car] = 0.0; last[e.car] = e.car.global_position
	for i in 90:
		await wait(1)
		for e in play.traffic.list:
			if last.has(e.car):
				var d: float = e.car.global_position.distance_to(last[e.car]); last[e.car] = e.car.global_position
				if d < 40: tot[e.car] += d
	var s := 0.0; var dm := 0.0; var bad := 0; var off := 0
	for c in tot:
		s += tot[c]; dm += c.damage
		if tot[c] < 60: bad += 1; print("   стоит: %s %s урон %.0f" % [c.kind, v3(c.global_position), c.damage])
		if Layout.road_d(c.global_position.x, c.global_position.z) > 0.5: off += 1
	ok(bad <= n / 5 and off <= 1, "%d машин: средний путь %.0f м за 90 с, застряли %d, вне дороги %d, средний урон %.0f" % [n, s / n, bad, off, dm / n])

func t_jump() -> void:
	var c: Car = find("sport"); await inn(c); await put(c, Vector3(210, 0.1, 128), 0, Vector3(0, 0, -20)); pad({"rt": 1.0})
	var ym := 0.0
	for i in 30: await wait(0.1); ym = maxf(ym, c.global_position.y)
	ok(ym > 2.5, "трамплин: высота %.1f, проказа %s, урон %.0f" % [ym, P.done.has("jump"), c.damage])
func t_bridge() -> void:
	var c: Car = find("suv", Vector3(108, 0, -13)); await inn(c); await put(c, Vector3(Layout.river_x(-30), 0.1, -30), 0.6 + PI, Vector3(14, 0, 20)); pad({"rt": 1.0}); await wait(3)
	ok(c.global_position.y < -1.5, "пробил перила и упал в реку y=%.1f" % c.global_position.y)

func t_lambo() -> void:
	var c: Car = find("lambo"); await inn(c)
	for w in c.wheels: print("   ", w.pos, " r=", w.r)
	await put(c, Vector3(-290, 0.1, 100), 0); await wait(0.6); pad({"rt": 1.0})
	for i in 16:
		await wait(0.5); print("   x=%.2f z=%.0f yaw=%.4f w=%.3f gr=%d v=%.0f steer=%.3f" % [c.global_position.x, c.global_position.z, c.global_rotation.y, c.angular_velocity.y, c.grounded, c.speed(), c.steer])

func t_clean() -> void:
	var o: CarOwner = play.owners[0]; var mine: Car = find("mini")
	await inn(mine); await put(o.car, Vector3(200, 0.1, 90), 0); o.car.last_driver = P
	await put(mine, o.spot.origin + Vector3.UP * 0.1, 0); await wait(0.5); P.leave(); P.global_position = Vector3(113, 0.2, -3)
	var t := 0.0
	while o.verdict == "" and t < 60: await wait(0.5); t += 0.5
	ok(o.verdict == "clean" and P.done.has("clean"), "целая подмена: '%s' %.0f с, %s" % [o.verdict, t, o.bubble.text])
