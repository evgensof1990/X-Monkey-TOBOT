class_name Hud
extends Control
## Экран одного игрока: скорость, подсказки, карта, сообщения и «камера наблюдения»
## за хозяином машины.

var player: Player
var play
var font: Font = load("res://assets/fonts/Exo2.ttf")
var bold: Font = load("res://assets/fonts/RussoOne-Regular.ttf")
var _toast := ["", "", Color.WHITE]
var _tt := 0.0
var _help := ""
var _ht := 0.0
var _ride_t := 0.0
var _pip: SubViewport
var _pip_cam: Camera3D
var _pip_to: Node3D
var _pt := 0.0
var _t := 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true


func toast(a: String, b: String, c: Color) -> void:
	_toast = [a, b, c]
	_tt = 4.5


func ride_changed(r: Node, extra: String) -> void:
	_ride_t = 9.0
	if extra != "":
		toast(r.title, extra, player.color())


func watch(n: Node3D) -> void:
	_pip_to = n
	_pt = 26.0
	if _pip == null:
		_pip = SubViewport.new()
		_pip.size = Vector2i(400, 250)
		_pip.world_3d = play.get_viewport().world_3d
		add_child(_pip)
		_pip_cam = Camera3D.new()
		_pip_cam.fov = 42.0
		_pip_cam.far = 500.0
		var e: Environment = play.world.env.duplicate()
		e.volumetric_fog_enabled = false
		e.ssao_enabled = false
		_pip_cam.environment = e
		_pip.add_child(_pip_cam)
		_pip_cam.current = true
	_pip.render_target_update_mode = SubViewport.UPDATE_ALWAYS


func _process(dt: float) -> void:
	_tt -= dt
	_ride_t -= dt
	_t += dt
	if _pip_to and is_instance_valid(_pip_to):
		_pt -= dt
		var far := _pip_to.global_position.distance_to(player.global_position) > 14.0
		if _pt < 0.0 or (_pip_to is CarOwner and _pip_to.phase in ["back", "gone", "home"]):
			_pip_to = null
			_pip.render_target_update_mode = SubViewport.UPDATE_DISABLED
		else:
			_pip.render_target_update_mode = SubViewport.UPDATE_ALWAYS if far else SubViewport.UPDATE_DISABLED
			var p := _pip_to.global_position
			var look := p + Vector3.UP * 1.3
			var from := p + Vector3(4.5, 2.6, 5.5)
			if _pip_to is CarOwner:
				# камера со стороны дороги: видно и хозяина, и машину
				var s: Vector3 = _pip_to.spot.origin
				var away := signf(s.z - _pip_to.door.z)
				from = s + Vector3(4.5, 3.0, away * 5.5)
				look = p.lerp(s, 0.35) + Vector3.UP * 1.3
			_pip_cam.look_at_from_position(from, look)
	elif _pip_to:
		_pip_to = null
	queue_redraw()


func _text(f: Font, p: Vector2, s: String, sz: int, c: Color, al: int = HORIZONTAL_ALIGNMENT_LEFT, w: float = -1.0) -> void:
	draw_string_outline(f, p, s, al, w, sz, maxi(4, sz / 5), Color(0, 0, 0, 0.55 * c.a))
	draw_string(f, p, s, al, w, sz, c)


func _draw() -> void:
	if player == null:
		return
	var S := size
	var pc := player.color()
	var dev := player.dev
	# игрок и счёт проказ
	draw_rect(Rect2(20, 20, 6, 42), pc)
	_text(bold, Vector2(36, 40), "Игрок %d" % (player.idx + 1), 20, Color.WHITE)
	_text(font, Vector2(36, 61), "Проказы: %d из %d" % [player.done.size(), play.PRANKS.size()], 16, Color(1, 1, 1, 0.85))
	# скорость
	var r = player.ride
	if r and is_instance_valid(r):
		var kmh := int(absf(r.speed()) * 3.6)
		_text(bold, Vector2(24, S.y - 44), str(kmh), 54, Color.WHITE)
		var w := bold.get_string_size(str(kmh), HORIZONTAL_ALIGNMENT_LEFT, -1, 54).x
		_text(font, Vector2(32 + w, S.y - 46), "км/ч", 19, Color(1, 1, 1, 0.8))
		_text(font, Vector2(26, S.y - 102), r.title, 20, Color(1, 1, 1, 0.95))
		var bx := Rect2(26, S.y - 30, 190, 7)
		draw_rect(bx.grow(2), Color(0, 0, 0, 0.45))
		var k: float = 1.0 - r.damage / 100.0
		draw_rect(Rect2(bx.position, Vector2(bx.size.x * k, 7)), Color(0.9, 0.25, 0.15).lerp(Color(0.35, 0.85, 0.45), k))
		if r is Car and not r.kind in ["tank", "tractor"]:
			draw_rect(Rect2(26, S.y - 19, 190 * r.nitro, 4), Color(0.3, 0.75, 1.0))
		if r is Airplane or r is Heli:
			_text(font, Vector2(130 + w, S.y - 46), "высота %d м" % int(maxf(0, r.global_position.y)), 19, Color(1, 1, 1, 0.8))
		elif r is Boat and r.kind == "sub":
			_text(font, Vector2(130 + w, S.y - 46), "глубина %d м" % int(maxf(0, r.depth_to)), 19, Color(1, 1, 1, 0.8))
	# подсказка по центру снизу
	var h := ""
	if r and is_instance_valid(r):
		h = _swap_keys(r.hint())
		if _ride_t > 0.0:
			h = _controls(r)
		if r is Vehicle and r.carrier != null:
			h = "Тебя везут! Жди, пока откроют рампу, или выходи: %s" % Pads.key(dev, "y")
		elif r is Vehicle and not r is Boat and r.flood > 0.1:
			h = "Тонем! %s — выпрыгнуть" % Pads.key(dev, "y")
	elif player.near:
		h = "%s — сесть: %s" % [Pads.key(dev, "y"), player.near.title]
	elif player.chute:
		h = "Парашют! Управляй стиком"
	elif _t < 14.0:
		h = "Подойди к транспорту и нажми %s.  %s — пнуть,  %s — прыжок" % [Pads.key(dev, "y"), Pads.key(dev, "x"), Pads.key(dev, "a")]
	if h != "":
		var lines := h.split("\n")
		for i in lines.size():
			_text(font, Vector2(0, S.y - 218 - (lines.size() - 1 - i) * 25), lines[i], 19, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, S.x)
	# сообщение
	if _tt > 0.0:
		var a := clampf(_tt, 0.0, 1.0) * clampf((4.5 - _tt) * 5.0, 0.0, 1.0)
		var c: Color = _toast[2]
		c.a = a
		var sz := 34 if S.x > 700 else 28
		_text(bold, Vector2(0, S.y * 0.2), _toast[0], sz, c, HORIZONTAL_ALIGNMENT_CENTER, S.x)
		_text(font, Vector2(0, S.y * 0.2 + 32), _toast[1], 20, Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER, S.x)
	# камера наблюдения
	if _pip_to and is_instance_valid(_pip_to) and _pip.render_target_update_mode == SubViewport.UPDATE_ALWAYS:
		var ps := Vector2(300, 188)
		var o := Vector2(S.x - ps.x - 20, 20)
		draw_rect(Rect2(o, ps).grow(3), Color(0.02, 0.02, 0.02, 0.85))
		draw_texture_rect(_pip.get_texture(), Rect2(o, ps), false)
		_text(font, o + Vector2(10, ps.y - 10), "Тем временем хозяин…" if _pip_to is CarOwner else "Тем временем в аэропорту…", 16, Color.WHITE)
		if int(_t * 2) % 2 == 0:
			draw_circle(o + Vector2(ps.x - 16, 16), 5, Color(1, 0.15, 0.1))
		if _pip_to.bubble.visible:
			var ls: PackedStringArray = _pip_to.bubble.text.split("\n")
			for i in ls.size():
				_text(bold, o + Vector2(0, ps.y + 26 + i * 23), ls[i], 18, Color(1, 0.9, 0.6), HORIZONTAL_ALIGNMENT_CENTER, ps.x)
	_map(Rect2(S.x - 186, S.y - 186, 166, 166))


func _swap_keys(h: String) -> String:
	if player.dev >= 0 or h == "":
		return h
	for b in ["RB", "LB"]:
		h = h.replace(b + " —", Pads.key(player.dev, b.to_lower()) + " —")
	for b in ["X", "B"]:
		if h.begins_with(b + " —"):
			h = Pads.key(player.dev, b.to_lower()) + h.substr(1)
	return h


func _controls(r: Node) -> String:
	var d := player.dev
	var K := func(b: String) -> String: return Pads.key(d, b)
	var go := "%s газ, %s тормоз" % [K.call("rt"), K.call("lt")]
	if d < 0:
		go = "вперёд и назад — газ и тормоз"
	if r is Airplane:
		return "%s газ, %s тормоз. Разгонись и тяни вверх\nстик: крен и высота, %s/%s — руль, %s — выйти" % [K.call("rt"), K.call("lt"), K.call("lb"), K.call("rb"), K.call("y")]
	if r is Heli:
		return "%s вверх, %s вниз, стик — лететь, %s/%s — поворот\n%s — магнит, %s — выйти" % [K.call("rt"), K.call("lt"), K.call("lb"), K.call("rb"), K.call("x"), K.call("y")]
	if r is Train:
		return "%s, %s — гудок\n%s — выйти" % [go, K.call("b"), K.call("y")]
	if r is Boat:
		return "%s, %s — гудок\n%s" % [go, K.call("b"), _swap_keys(r.hint()) if r.hint() != "" else K.call("y") + " — выйти"]
	return "%s, %s — ручник, %s — турбо\n%s — сигнал, %s — выйти" % [go, K.call("a"), K.call("x"), K.call("b"), K.call("y")]


var _ring := PackedVector2Array()


func _map(R: Rect2) -> void:
	var c := R.get_center()
	var rad := R.size.x * 0.5
	draw_circle(c, rad + 3, Color(0, 0, 0, 0.5))
	draw_circle(c, rad, Color(0.16, 0.22, 0.15, 0.85))
	var me := player.global_position
	var k := rad / 190.0
	if player.ride is Airplane or player.ride is Heli:
		k = rad / 420.0
	var a := player.yaw
	var tf := func(x: float, z: float) -> Vector2: return (Vector2(x - me.x, z - me.z) * k).rotated(a)
	var seg := func(p: Vector2, q: Vector2, col: Color, w: float) -> void:
		var r2 := Geometry2D.segment_intersects_circle(p, q, Vector2.ZERO, rad)
		var r3 := Geometry2D.segment_intersects_circle(q, p, Vector2.ZERO, rad)
		var pin := p.length() < rad
		var qin := q.length() < rad
		if not pin and r2 < 0.0:
			return
		var s := p if pin else p.lerp(q, r2)
		var e := q if qin else (q.lerp(p, r3) if r3 >= 0.0 else q)
		if (not pin and r2 < 0.0) or (not qin and r3 < 0.0):
			return
		draw_line(c + s, c + e, col, w)
	var blue := Color(0.16, 0.42, 0.56)
	# вода обрезается ровно по кругу карты
	if _ring.is_empty():
		for i in 40:
			_ring.append(Vector2.from_angle(TAU * i / 40))
	var ring := PackedVector2Array()
	for v in _ring:
		ring.append(v * rad)
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in 29:
		var z0 := -780.0 + i * 40
		if absf(z0 - me.z) > 420.0 * (rad / (190.0 * k)):
			continue
		left.append(tf.call(Layout.river_x(z0) - 23.0, z0))
		right.append(tf.call(Layout.river_x(z0) + 23.0, z0))
	var polys := [PackedVector2Array([tf.call(-1500, 305), tf.call(1500, 305), tf.call(1500, 1500), tf.call(-1500, 1500)])]
	for i in left.size() - 1:
		polys.append(PackedVector2Array([left[i], left[i + 1], right[i + 1], right[i]]))
	for q in polys:
		for cut in Geometry2D.intersect_polygons(ring, q):
			if cut.size() > 2:
				for i in cut.size():
					cut[i] += c
				draw_colored_polygon(cut, blue)
	for r in Layout.roads():
		seg.call(tf.call(r[0], r[1]), tf.call(r[2], r[3]), Color(0.72, 0.72, 0.70), maxf(2.0, r[4] * 1.5 * k))
	var rw := Layout.RUNWAY
	seg.call(tf.call(rw.get_center().x, rw.position.y), tf.call(rw.get_center().x, rw.end.y), Color(0.5, 0.5, 0.52), 40 * k)
	var L: float = play.train.L
	for i in 56:
		var p: Vector3 = play.train.curve.sample_baked(L * i / 56)
		var q: Vector3 = play.train.curve.sample_baked(L * (i + 1) / 56 if i < 55 else 0.0)
		seg.call(tf.call(p.x, p.z), tf.call(q.x, q.z), Color(0.75, 0.45, 0.25), 2.0)
	for r in play.rides:
		if not is_instance_valid(r) or r == player.ride:
			continue
		var o: Node3D = r.head() if r is Train else r
		var p: Vector2 = tf.call(o.global_position.x, o.global_position.z)
		if p.length() > rad - 4:
			continue
		var col := Color(1, 1, 1, 0.75)
		if r is Airplane or r is Heli:
			col = Color(1, 0.85, 0.3)
		elif r is Train:
			col = Color(1, 0.55, 0.2)
		elif r is Boat:
			col = Color(0.5, 0.9, 1)
		draw_circle(c + p, 2.4 if r is Car else 4.5, col)
	var g: Vector3 = play.world.city.garage_pos
	var gp: Vector2 = tf.call(g.x, g.z)
	if gp.length() < rad - 5:
		draw_circle(c + gp, 5, Color(0.9, 0.2, 0.15))
	for q in play.players:
		if q == player:
			continue
		var p: Vector2 = tf.call(q.global_position.x, q.global_position.z)
		draw_circle(c + p.limit_length(rad - 5), 6, Color(0, 0, 0, 0.6))
		draw_circle(c + p.limit_length(rad - 5), 4.5, q.color())
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -9), c + Vector2(6, 7), c + Vector2(0, 3), c + Vector2(-6, 7)]), player.color().lightened(0.3))
