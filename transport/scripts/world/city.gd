class_name City
extends Node3D
## Город: дома по кварталам, парк, парковка с мастерской, площадка для трюков, улица.

const GREEN := [Vector2i(1, 2), Vector2i(0, 0), Vector2i(3, 1), Vector2i(0, 3), Vector2i(2, 4)]
const PARK_B := Vector2i(1, 2)
const LOT_B := Vector2i(2, 2)
const STUNT_B := Vector2i(3, 3)
const TOWERS := [Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 3), Vector2i(2, 3)]

var rng := RandomNumberGenerator.new()
var doors: Array[Vector3] = []      # подъезды: отсюда выходят хозяева машин
var tree_spots: Array = []          # [позиция, вид, размер]
var garage_pos := Vector3(130, 0, 29)


static func block_rect(b: Vector2i) -> Rect2:
	return Rect2(Layout.XS[b.x], Layout.ZS[b.y], 80, 80)


func build() -> void:
	rng.seed = 21
	for j in 5:
		for i in 4:
			var b := Vector2i(i, j)
			if b == PARK_B:
				_park(block_rect(b))
			elif b == LOT_B:
				_lot(block_rect(b))
			elif b == STUNT_B:
				_stunt(block_rect(b))
			else:
				_block(b)
	_street()


func _palette(style: int) -> Color:
	match style:
		0: return [Color(0.46, 0.20, 0.14), Color(0.55, 0.30, 0.20), Color(0.38, 0.19, 0.15), Color(0.62, 0.43, 0.30)][rng.randi() % 4]
		1: return [Color(0.72, 0.62, 0.48), Color(0.58, 0.62, 0.64), Color(0.74, 0.70, 0.62), Color(0.62, 0.46, 0.38)][rng.randi() % 4]
		2: return [Color(0.20, 0.24, 0.27), Color(0.30, 0.31, 0.32)][rng.randi() % 2]
	return [Color(0.70, 0.66, 0.58), Color(0.62, 0.60, 0.55), Color(0.76, 0.70, 0.58)][rng.randi() % 3]


func _block(b: Vector2i) -> void:
	var r := block_rect(b).grow(-(Layout.HW + Layout.WALK + 0.6))
	var c := r.get_center()
	var st := Kit.begin()
	var body := StaticBody3D.new()
	add_child(body)
	var tower := b in TOWERS
	var pat := rng.randi() % 3
	if tower:
		_house(st, body, Vector2(c.x - 13, c.y - 12), Vector2(28, 30), rng.randi_range(15, 24), 2)
		_house(st, body, Vector2(c.x + 17, c.y - 14), Vector2(20, 26), rng.randi_range(8, 12), 3)
		_house(st, body, Vector2(c.x - 15, c.y + 17), Vector2(24, 18), rng.randi_range(6, 9), 0)
		_house(st, body, Vector2(c.x + 14, c.y + 16), Vector2(26, 20), rng.randi_range(9, 14), 1)
	elif pat == 0:
		for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var s := Vector2(rng.randf_range(20, 24), rng.randf_range(18, 23))
			_house(st, body, c + Vector2((r.size.x - s.x) * 0.5 * q.x, (r.size.y - s.y) * 0.5 * q.y), s, rng.randi_range(3, 8), [0, 0, 1, 3][rng.randi() % 4])
	else:
		for side in [-1, 1]:
			var x := r.position.x
			for k in 3:
				var w := r.size.x / 3.0
				var d := rng.randf_range(14, 18)
				_house(st, body, Vector2(x + w * 0.5, c.y + (r.size.y - d) * 0.5 * side), Vector2(w - (0.1 if pat == 1 else 3.0), d), rng.randi_range(3, 7), [0, 1, 3, 0][rng.randi() % 4])
				x += w
	Kit.commit(st, self, Kit.building_mat())
	# двор: деревья, коробки
	for k in 7:
		var p := Vector3(c.x + rng.randf_range(-24, 24), 0, c.y + rng.randf_range(-6, 6))
		if _free(body, p, 2.5):
			if b in GREEN or k < 2:
				tree_spots.append([p, 1, rng.randf_range(0.7, 1.0)])
			else:
				_put("boxes", p, rng.randf() * TAU)


func _free(body: StaticBody3D, p: Vector3, pad: float) -> bool:
	for c in body.get_children():
		if c is CollisionShape3D:
			var s: Vector3 = (c.shape as BoxShape3D).size
			if absf(p.x - c.position.x) < s.x * 0.5 + pad and absf(p.z - c.position.z) < s.z * 0.5 + pad:
				return false
	return true


func _house(st: SurfaceTool, body: Node3D, c: Vector2, s: Vector2, floors: int, style: int) -> void:
	var col := _palette(style)
	var seed := rng.randf() * 50.0
	var g := 4.2
	var fh := 3.2 if style != 2 else 3.6
	var H := g + floors * fh
	Kit.st_box(st, Vector3(c.x, g * 0.5, c.y), Vector3(s.x, g, s.y), col * 0.82, seed, 10 + style, 0.0, 4.2, g)
	Kit.st_box(st, Vector3(c.x, g + 0.12, c.y), Vector3(s.x + 0.5, 0.28, s.y + 0.5), col.lightened(0.25), seed, 20)
	var top := Vector2(s.x, s.y)
	if style == 2 and floors > 14:
		# небоскрёб сужается
		var f1 := int(floors * 0.65)
		Kit.st_box(st, Vector3(c.x, g + f1 * fh * 0.5, c.y), Vector3(s.x, f1 * fh, s.y), col, seed, style, 1.0, 1.7, fh)
		var s2 := s * 0.74
		Kit.st_box(st, Vector3(c.x, g + (f1 + floors) * fh * 0.5, c.y), Vector3(s2.x, (floors - f1) * fh, s2.y), col, seed, style, 1.0 + f1, 1.7, fh)
		Kit.st_box(st, Vector3(c.x, g + f1 * fh + 0.4, c.y), Vector3(s.x + 0.2, 0.8, s.y + 0.2), col.lightened(0.1), seed, 20)
		Kit.st_box(st, Vector3(c.x, H + 7, c.y), Vector3(0.4, 14, 0.4), Color(0.5, 0.5, 0.5), seed, 20)
		top = s2
		Kit.col_box(body, Vector3(s.x, g + f1 * fh, s.y), Vector3(c.x, (g + f1 * fh) * 0.5, c.y))
		Kit.col_box(body, Vector3(s2.x, H, s2.y), Vector3(c.x, H * 0.5, c.y))
	else:
		Kit.st_box(st, Vector3(c.x, g + floors * fh * 0.5, c.y), Vector3(s.x, floors * fh, s.y), col, seed, style, 1.0, 1.7 if style == 2 else 3.0, fh)
		Kit.col_box(body, Vector3(s.x, H, s.y), Vector3(c.x, H * 0.5, c.y))
	# карниз, парапет, надстройки на крыше
	var tc := col.lightened(0.2) if style != 2 else col
	if style != 2:
		Kit.st_box(st, Vector3(c.x, H - 0.25, c.y), Vector3(top.x + 0.7, 0.5, top.y + 0.7), tc, seed, 20)
	for q in [[0, 1], [0, -1], [1, 0], [-1, 0]]:
		var sz := Vector3(top.x + 0.1, 0.9, 0.3) if q[0] == 0 else Vector3(0.3, 0.9, top.y + 0.1)
		Kit.st_box(st, Vector3(c.x + q[0] * (top.x * 0.5 - 0.1), H + 0.4, c.y + q[1] * (top.y * 0.5 - 0.1)), sz, tc, seed, 20)
	Kit.st_box(st, Vector3(c.x + top.x * 0.2, H + 1.4, c.y - top.y * 0.15), Vector3(4.2, 2.8, 3.6), col * 0.8, seed, 20)
	for k in rng.randi_range(2, 5):
		Kit.st_box(st, Vector3(c.x + rng.randf_range(-0.36, 0.12) * top.x, H + 0.6, c.y + rng.randf_range(0.05, 0.36) * top.y), Vector3(rng.randf_range(1.2, 2.4), 1.2, 1.4), Color(0.55, 0.56, 0.56), seed, 20)
	# балконы
	if style in [0, 1] and rng.randf() < 0.75:
		for side in [1, -1]:
			var n := int(s.x / 3.0)
			for f in range(1, floors):
				for k in range(1, n - 1, 3):
					var x := c.x - s.x * 0.5 + (k + 0.5) * s.x / n
					var z: float = c.y + side * (s.y * 0.5 + 0.55)
					var y := g + f * fh
					Kit.st_box(st, Vector3(x, y + 0.06, z), Vector3(2.5, 0.14, 1.15), tc, seed, 20)
					Kit.st_box(st, Vector3(x, y + 0.6, z + side * 0.53), Vector3(2.5, 0.95, 0.06), Color(0.14, 0.15, 0.16) if style == 0 else tc, seed, 20)
					for e in [-1.22, 1.22]:
						Kit.st_box(st, Vector3(x + e, y + 0.6, z), Vector3(0.06, 0.95, 1.1), Color(0.14, 0.15, 0.16) if style == 0 else tc, seed, 20)
	doors.append(Vector3(c.x, 0, c.y + signf(c.y - _bz(c.y)) * (s.y * 0.5 + 1.0)))


func _bz(z: float) -> float:
	return Layout.ZS[0] + (floorf((z - Layout.ZS[0]) / 80.0) + 0.5) * 80.0


func _put(k: String, p: Vector3, yaw: float) -> Prop:
	var q := Prop.make(k)
	q.position = p
	q.rotation.y = yaw
	add_child(q)
	return q


func _park(r: Rect2) -> void:
	var c := r.get_center()
	var stone := Kit.tmat("concrete", Color(1.1, 1.05, 0.95), 0.3)
	# фонтан
	var s := StaticBody3D.new()
	s.position = Vector3(c.x, 0, c.y)
	add_child(s)
	Kit.cyl(s, 13, 0.06, Vector3(0, 0.03, 0), stone, Vector3.ZERO, 13, 48)
	for i in 24:
		var a := TAU * i / 24
		Kit.box(s, Vector3(1.75, 0.65, 0.45), Vector3(sin(a) * 6.4, 0.32, cos(a) * 6.4), stone, Vector3(0, a, 0))
		if i % 2 == 0:
			Kit.col_box(s, Vector3(3.5, 0.65, 0.45), Vector3(sin(a) * 6.4, 0.32, cos(a) * 6.4), Vector3(0, a, 0))
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.03, 0.11, 0.12)
	wm.roughness = 0.03
	wm.metallic_specular = 0.8
	wm.normal_enabled = true
	wm.normal_texture = Kit.tex("waves_n")
	wm.normal_scale = 0.25
	Kit.cyl(s, 6.3, 0.02, Vector3(0, 0.45, 0), wm, Vector3.ZERO, 6.3, 40)
	Kit.cyl(s, 0.5, 2.0, Vector3(0, 1.0, 0), stone, Vector3.ZERO, 0.3)
	Kit.cyl(s, 0.2, 0.35, Vector3(0, 2.1, 0), stone, Vector3.ZERO, 1.7, 28)
	Kit.col_box(s, Vector3(1, 2.2, 1), Vector3(0, 1.1, 0))
	Fx.fountain(self, Vector3(c.x, 2.1, c.y), true)
	for q in 4:
		var d := Vector2.from_angle(q * PI / 2)
		Kit.box(self, Vector3(4.0 if d.x == 0 else 20.0, 0.05, 20.0 if d.x == 0 else 4.0), Vector3(c.x + d.x * 21, 0.025, c.y + d.y * 21), stone)
		for e in [-3.0, 3.0]:
			_put("bench", Vector3(c.x + d.x * 20 + d.y * e, 0, c.y + d.y * 20 + d.x * e), atan2(d.y * e, d.x * e))
	for k in 46:
		var p := Vector3(c.x + rng.randf_range(-26, 26), 0, c.y + rng.randf_range(-26, 26))
		var l := Vector2(p.x - c.x, p.z - c.y)
		if l.length() > 15 and absf(l.x) > 5 and absf(l.y) > 5:
			tree_spots.append([p, 1, rng.randf_range(0.8, 1.25)])


func _lot(r: Rect2) -> void:
	# разметка мест
	var white := Kit.mat(Color(0.75, 0.75, 0.72), 0.6)
	for i in 15:
		Kit.box(self, Vector3(0.1, 0.012, 5.0), Vector3(107 + i * 3.1, 0.008, -13.5), white)
		if i < 15:
			Kit.box(self, Vector3(0.1, 0.012, 5.0), Vector3(107 + i * 3.1, 0.008, 6.5), white)
	# мастерская: проезжаешь насквозь — машина целая и другого цвета
	var g := garage_pos
	var wall := Kit.tmat("concrete", Color(0.95, 0.9, 0.82), 0.3)
	var red := Kit.mat(Color(0.65, 0.06, 0.04), 0.35, 0.3)
	Kit.static_box(self, Vector3(16, 5.2, 0.4), g + Vector3(0, 2.6, -3.9), wall)
	Kit.static_box(self, Vector3(16, 5.2, 0.4), g + Vector3(0, 2.6, 3.9), wall)
	Kit.static_box(self, Vector3(16.8, 0.5, 8.8), g + Vector3(0, 5.4, 0), red)
	for s in [-1.0, 1.0]:
		Kit.box(self, Vector3(0.12, 1.0, 8.6), g + Vector3(s * 8.3, 5.5, 0), red)
		Kit.label(self, "РЕМОНТ И ПОКРАСКА", g + Vector3(s * 8.4, 5.5, 0), 0.85, Color(1, 0.95, 0.8)).rotation.y = s * PI / 2
		for k in 3:
			Kit.box(self, Vector3(0.1, 4.6, 0.1), g + Vector3(s * 7.4 - 2 + k * 2, 2.5, 3.5 * s), Kit.mat(Color(0.3, 0.9, 1.0), 0.4, 0, 4.0))
	var l := OmniLight3D.new()
	l.light_color = Color(0.6, 0.9, 1.0)
	l.light_energy = 2.5
	l.omni_range = 11
	l.position = g + Vector3(0, 3.8, 0)
	add_child(l)
	for x in [104.0, 156.0]:
		for z in [-16.0, 34.0]:
			_put("lamp", Vector3(x, 0, z), 0 if z > 0 else PI)
	for k in 10:
		_put("cone", Vector3(118, 0, 17 + k * 2.0) if k < 6 else Vector3(142 + k, 0, 20), 0)
	for p in [Vector3(97, 0, -23), Vector3(163, 0, -23), Vector3(97, 0, 43), Vector3(163, 0, 43), Vector3(130, 0, 43)]:
		tree_spots.append([p, 1, 0.9])


func _ramp(pos: Vector3, size: Vector3, yaw: float) -> void:
	var s := StaticBody3D.new()
	s.position = pos
	s.rotation.y = yaw
	add_child(s)
	var pr := PrismMesh.new()
	pr.size = Vector3(size.z, size.y, size.x)
	pr.left_to_right = 1.0
	var mi := Kit.mesh(s, pr, Kit.tmat("concrete", Color(1.0, 0.55, 0.15), 0.3), Vector3(0, size.y * 0.5, 0))
	mi.rotation.y = PI / 2
	var c := CollisionShape3D.new()
	c.shape = pr.create_convex_shape()
	c.position = mi.position
	c.rotation = mi.rotation
	s.add_child(c)


func _stunt(r: Rect2) -> void:
	var c := r.get_center()
	_ramp(Vector3(c.x - 12, 0, c.y - 15), Vector3(6, 2.2, 11), PI / 2)
	_ramp(Vector3(c.x + 14, 0, c.y - 15), Vector3(6, 2.2, 11), -PI / 2)
	_ramp(Vector3(c.x, 0, c.y + 14), Vector3(7, 3.4, 14), 0)
	for i in 6:
		for j in 5 - i:
			_put("boxes", Vector3(c.x + 17 + j * 0.95 + i * 0.47, i * 0.81, c.y + 18), 0)
	for i in 12:
		_put("cone", Vector3(c.x - 22 + i * 4, 0, c.y), 0)
	Kit.static_box(self, Vector3(0.6, 1.0, 50), Vector3(c.x + 28, 0.5, c.y), Kit.tmat("concrete", Color(0.9, 0.3, 0.2)))
	Kit.label(self, "ПЛОЩАДКА ДЛЯ ТРЮКОВ", Vector3(c.x, 4.6, c.y - 27.6), 1.6, Color(1, 0.8, 0.3))
	for s in [-12.0, 12.0]:
		Kit.cyl(self, 0.12, 5, Vector3(c.x + s, 2.5, c.y - 27.8), Kit.mat(Color(0.3, 0.3, 0.3), 0.4, 0.8))


func _street() -> void:
	var off := Layout.HW + 0.7
	for x in Layout.XS:
		for j in 5:
			for k in 2:
				var z: float = Layout.ZS[j] + 24 + k * 32
				_put("lamp", Vector3(x + off, 0, z), PI / 2)
				_put("lamp", Vector3(x - off, 0, z + 12 - k * 8), -PI / 2)
				if rng.randf() < 0.7:
					_put(["bin", "hydrant", "bench"][rng.randi() % 3], Vector3(x + off + 0.1, 0, z + 5), -PI / 2)
				if x < 200 and rng.randf() < 0.8:
					tree_spots.append([Vector3(x - off - 0.3, 0, z - 6), 1, rng.randf_range(0.55, 0.75)])
	for z in Layout.ZS:
		for i in 4:
			for k in 2:
				var x: float = Layout.XS[i] + 22 + k * 34
				_put("lamp", Vector3(x, 0, z + off), 0)
				_put("lamp", Vector3(x + 8, 0, z - off), PI)
				if rng.randf() < 0.6:
					_put(["bin", "hydrant", "bench"][rng.randi() % 3], Vector3(x + 5, 0, z - off - 0.1), 0)
				if rng.randf() < 0.7:
					tree_spots.append([Vector3(x - 7, 0, z + off + 0.3), 1, rng.randf_range(0.55, 0.75)])
