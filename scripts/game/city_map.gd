class_name CityMap
extends RefCounted
## Карта города Искрограда (раунд 6): сетка 5×5 кварталов, между ними дороги
## с двумя полосами в каждую сторону. Тут строятся дома, светофоры, деревья и всё,
## что стоит на улицах, и тут же — проверка столкновений с домами (прямоугольники).
##
## Координаты: x — на восток, z — на юг. Дорога k идёт по x ∈ [k·28, k·28+8].
## Кварталы: (bx, bz) от 0 до 4, внутренность квартала x ∈ [bx·28+8, bx·28+28].

const PERIOD := 28.0
const ROAD := 8.0
const N := 5
const SIZE := N * PERIOD + ROAD     # 148 м
const WALK := 1.8
const PARK := Vector2i(1, 3)
const PLAZA := Vector2i(2, 2)

## Особые кварталы для заданий.
const FIRE_STATION := Vector2i(0, 1)
const BANK := Vector2i(3, 1)
const SECRET := Vector2i(4, 4)
const GARAGES := [Vector2i(0, 4), Vector2i(4, 0), Vector2i(3, 3)]
const DISTRICTS := {
	Vector2i(0, 0): "Старый город", Vector2i(4, 4): "Порт", Vector2i(1, 3): "Парк",
	Vector2i(2, 2): "Площадь Искр", Vector2i(4, 0): "Завод",
}

const WALLS := [Color("e8b07a"), Color("d8d0c0"), Color("9ab8d8"), Color("e89a8a"), Color("b8d89a"),
	Color("f0d890"), Color("c0a8d8"), Color("8ac8c0"), Color("f2f2ee"), Color("d8a868")]

var rects: Array = []          # [Rect2 (x, z), высота, узел дома]
var by_block := {}             # Vector2i -> [индексы rects]
var buildings: Array = []      # MeshInstance3D домов (для «прозрачности» у камеры)
var lights: Array = []         # материалы светофоров
var lots := {}                 # Vector2i -> Array свободных мест (Vector3) внутри квартала
var light_phase := 0.0         # 0..CYCLE: какая улица едет
const CYCLE := 14.0
var root: Node3D
var _bmat: ShaderMaterial
var _bmats := {}               # Color -> [обычный, «прозрачный»] материал стен
var _rng := RandomNumberGenerator.new()


static func road_center(k: int) -> float:
	return k * PERIOD + ROAD * 0.5


static func block_center(b: Vector2i) -> Vector3:
	return Vector3(b.x * PERIOD + ROAD + (PERIOD - ROAD) * 0.5, 0, b.y * PERIOD + ROAD + (PERIOD - ROAD) * 0.5)


static func block_of(p: Vector3) -> Vector2i:
	return Vector2i(int(floor((p.x - ROAD) / PERIOD)), int(floor((p.z - ROAD) / PERIOD)))


static func on_road(p: Vector3) -> bool:
	var qx := fposmod(p.x, PERIOD)
	var qz := fposmod(p.z, PERIOD)
	return qx < ROAD or qz < ROAD


## Ближайшая точка на дороге (для появления машин и врагов).
static func snap_to_road(p: Vector3) -> Vector3:
	var kx := clampi(int(round((p.x - ROAD * 0.5) / PERIOD)), 0, N)
	var kz := clampi(int(round((p.z - ROAD * 0.5) / PERIOD)), 0, N)
	var rx := road_center(kx)
	var rz := road_center(kz)
	if absf(p.x - rx) < absf(p.z - rz):
		return Vector3(rx, 0, clampf(p.z, 2.0, SIZE - 2.0))
	return Vector3(clampf(p.x, 2.0, SIZE - 2.0), 0, rz)


func build(parent: Node3D, seed_v: int = 7) -> void:
	root = Node3D.new()
	root.name = "City"
	parent.add_child(root)
	_rng.seed = seed_v
	_ground()
	_bmat = ShaderMaterial.new()
	_bmat.shader = load("res://shaders/building.gdshader")
	for bx in N:
		for bz in N:
			var b := Vector2i(bx, bz)
			by_block[b] = []
			lots[b] = []
			if b == PARK:
				_park(b)
			elif b == PLAZA:
				_plaza(b)
			else:
				_block(b)
	_traffic_lights()
	_bay()


func _ground() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(SIZE + 80.0, SIZE + 80.0)
	mi.mesh = pm
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/city_ground.gdshader")
	sm.set_shader_parameter("park", Vector2(PARK))
	sm.set_shader_parameter("plaza", Vector2(PLAZA))
	mi.material_override = sm
	mi.position = Vector3(SIZE * 0.5, 0, SIZE * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


## Обычный квартал: 2×2 участка, на каждом дом (иногда — двор с местом для предметов).
func _block(b: Vector2i) -> void:
	var c := block_center(b)
	var inner := PERIOD - ROAD - WALK * 2.0       # 16.4
	var lot := inner * 0.5
	var empty := _rng.randi() % 4
	if b in GARAGES or b == FIRE_STATION or b == SECRET or b == BANK:
		empty = -1
	for i in 2:
		for j in 2:
			var k := i * 2 + j
			var lc := c + Vector3((i - 0.5) * lot, 0, (j - 0.5) * lot)
			if k == empty:
				lots[b].append(lc)
				_courtyard(lc, lot)
				continue
			var w := lot - _rng.randf_range(0.8, 1.6)
			var d := lot - _rng.randf_range(0.8, 1.6)
			var h := _rng.randf_range(4.0, 11.0)
			if b == BANK and k == 0:
				h = 9.0
			if (b in GARAGES or b == SECRET) and k == 3:
				# гараж: низкое здание с воротами, рядом место для клетки
				lots[b].append(lc)
				_garage(lc, lot)
				continue
			if b == FIRE_STATION and k == 0:
				_fire_station(lc, lot)
				continue
			add_building(lc, Vector2(w, d), h, WALLS[_rng.randi() % WALLS.size()], b)
	# по углам квартала фонари
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_lamp(c + Vector3(sx * (inner * 0.5 + WALK * 0.5), 0, sz * (inner * 0.5 + WALK * 0.5)))


func add_building(at: Vector3, sz: Vector2, h: float, col: Color, b: Vector2i, collide: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(sz.x, h, sz.y)
	mi.mesh = bm
	mi.material_override = _bmat
	mi.position = at + Vector3(0, h * 0.5, 0)
	mi.set_instance_shader_parameter("wall", col)
	mi.set_meta("wall", col)
	mi.set_instance_shader_parameter("seed", _rng.randf() * 100.0)
	mi.set_instance_shader_parameter("fade", 1.0)
	root.add_child(mi)
	buildings.append(mi)
	# на крыше — короб вентиляции или водонапорный бак
	if h > 5.0 and _rng.randf() < 0.7:
		# короб — «дочка» дома: если кайдзю раздавит дом, короб упадёт вместе с ним
		var top := Models.box(mi, Vector3(1.4, 0.9, 1.2), Vector3(_rng.randf_range(-1, 1), h * 0.5 + 0.45, _rng.randf_range(-1, 1)), Models.mat(Color("8a8e96"), 0.6, 0.4))
		top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if collide:
		_add_rect(Rect2(at.x - sz.x * 0.5, at.z - sz.y * 0.5, sz.x, sz.y), h, mi, b)
	return mi


## Материал стен нужного цвета (общий для всех домов этого цвета).
func wall_mat(col: Color, faded: bool) -> ShaderMaterial:
	if not _bmats.has(col):
		var a := _bmat.duplicate() as ShaderMaterial
		a.set_shader_parameter("wall", col)
		var b := _bmat.duplicate() as ShaderMaterial
		b.set_shader_parameter("wall", col)
		b.set_shader_parameter("fade", 0.35)
		_bmats[col] = [a, b]
	return _bmats[col][1 if faded else 0]


func _add_rect(r: Rect2, h: float, node: Node3D, b: Vector2i) -> void:
	rects.append([r, h, node])
	if not by_block.has(b):
		by_block[b] = []
	by_block[b].append(rects.size() - 1)


func remove_rect_of(node: Node3D) -> void:
	for r in rects:
		if r[2] == node:
			r[0] = Rect2(-999, -999, 0, 0)


func _courtyard(at: Vector3, lot: float) -> void:
	# двор: скамейка, клумба, пара деревьев
	_tree(at + Vector3(-lot * 0.25, 0, -lot * 0.2))
	_tree(at + Vector3(lot * 0.25, 0, lot * 0.22))
	Models.box(root, Vector3(1.6, 0.4, 0.5), at + Vector3(0, 0.2, 0), Models.tex_mat("wood", Color(0.8, 0.6, 0.4)))


func _garage(at: Vector3, lot: float) -> void:
	var w := lot - 1.2
	var mat := Models.mat(Color("7a7e88"), 0.6, 0.5)
	# гараж: три стены и крыша, ворота открыты в сторону улицы
	var b := Vector2i(block_of(at))
	var h := 3.2
	Models.box(root, Vector3(w, h, 0.3), at + Vector3(0, h * 0.5, -w * 0.5), mat)
	Models.box(root, Vector3(0.3, h, w), at + Vector3(-w * 0.5, h * 0.5, 0), mat)
	Models.box(root, Vector3(0.3, h, w), at + Vector3(w * 0.5, h * 0.5, 0), mat)
	Models.box(root, Vector3(w + 0.4, 0.25, w + 0.4), at + Vector3(0, h, 0), Models.mat(Color("4a4e58"), 0.6, 0.5))
	Models.box(root, Vector3(w, 0.5, 0.2), at + Vector3(0, h - 0.4, w * 0.5), Models.paint(Color("e0b020")))
	_add_rect(Rect2(at.x - w * 0.5, at.z - w * 0.5 - 0.2, w, 0.5), h, null, b)
	_add_rect(Rect2(at.x - w * 0.5 - 0.2, at.z - w * 0.5, 0.5, w), h, null, b)
	_add_rect(Rect2(at.x + w * 0.5 - 0.3, at.z - w * 0.5, 0.5, w), h, null, b)


func _fire_station(at: Vector3, lot: float) -> void:
	var b := block_of(at)
	var w := lot - 1.0
	add_building(at + Vector3(0, 0, -1.0), Vector2(w, w - 2.0), 4.5, Color("d83a32"), b)
	for i in 2:
		Models.box(root, Vector3(2.2, 2.6, 0.1), at + Vector3(-1.4 + i * 2.8, 1.3, (w - 2.0) * 0.5 - 0.95), Models.mat(Color("f2f2f2"), 0.3, 0.5))
	var l := Label3D.new()
	l.text = "ПОЖАРНАЯ\nЧАСТЬ"
	l.font = UiKit.title_font()
	l.font_size = 120
	l.pixel_size = 0.012
	l.modulate = Color("fff2d0")
	l.outline_size = 18
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = at + Vector3(0, 6.5, -1.0)
	root.add_child(l)


func _park(b: Vector2i) -> void:
	var c := block_center(b)
	var inner := PERIOD - ROAD - WALK * 2.0
	for i in 9:
		var p := c + Vector3(_rng.randf_range(-inner * 0.45, inner * 0.45), 0, _rng.randf_range(-inner * 0.45, inner * 0.45))
		if absf(p.x - c.x) < 1.6 or absf(p.z - c.z) < 1.6:
			continue
		_tree(p)
	# фонтан в центре парка
	Models.cyl(root, 2.0, 0.5, c + Vector3(0, 0.25, 0), Models.mat(Color("c8c4bc"), 0.2, 0.6))
	Models.cyl(root, 1.8, 0.1, c + Vector3(0, 0.48, 0), Models.mat(Color("4aa8e0"), 0.1, 0.05))
	Models.cyl(root, 0.25, 1.4, c + Vector3(0, 0.9, 0), Models.mat(Color("c8c4bc"), 0.2, 0.6))
	lots[b] = [c + Vector3(-5, 0, -5), c + Vector3(5, 0, 5), c + Vector3(5, 0, -5), c + Vector3(-5, 0, 5)]
	_add_rect(Rect2(c.x - 2.0, c.z - 2.0, 4.0, 4.0), 0.6, null, b)


## Площадь Искр: здесь появится кайдзю. Вокруг — памятник-искра и клумбы.
func _plaza(b: Vector2i) -> void:
	var c := block_center(b)
	Models.cyl(root, 1.2, 0.6, c + Vector3(0, 0.3, 0), Models.mat(Color("a8a49c"), 0.3, 0.5))
	var spark := Models.box(root, Vector3(0.6, 3.0, 0.6), c + Vector3(0, 2.1, 0), Models.mat(Color("ffd23a"), 0.8, 0.2, 0.6), Vector3(0, PI / 4, 0))
	spark.name = "Monument"
	for k in 4:
		var a := k * TAU / 4.0 + PI / 4
		Models.cyl(root, 1.0, 0.4, c + Vector3(cos(a) * 7.0, 0.2, sin(a) * 7.0), Models.mat(Color("8a6a4a"), 0.0, 0.9))
		Models.sph(root, 0.9, c + Vector3(cos(a) * 7.0, 0.6, sin(a) * 7.0), Models.mat(Color([Color("ff6a8a"), Color("ffd23a"), Color("8a6aff"), Color("ff9a3a")][k]), 0.0, 0.8), Vector3(1, 0.5, 1))
	lots[b] = [c + Vector3(-6, 0, 0), c + Vector3(6, 0, 0), c + Vector3(0, 0, 6), c + Vector3(0, 0, -6)]
	_add_rect(Rect2(c.x - 1.2, c.z - 1.2, 2.4, 2.4), 3.0, null, b)


func _tree(p: Vector3) -> void:
	Models.cyl(root, 0.18, 1.4, p + Vector3(0, 0.7, 0), Models.mat(Color("6a4a2a"), 0.0, 0.9))
	var top := Models.sph(root, 1.1, p + Vector3(0, 2.0, 0), Models.mat(Color("3a9a3a").lerp(Color("6ac04a"), _rng.randf()), 0.0, 0.85), Vector3(1, 0.85, 1))
	top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _lamp(p: Vector3) -> void:
	var m := Models.mat(Color("3a3e48"), 0.7, 0.4)
	Models.cyl(root, 0.07, 3.2, p + Vector3(0, 1.6, 0), m)
	Models.sph(root, 0.18, p + Vector3(0, 3.25, 0), Models.glow(Color("fff2c8"), 1.5))


## Светофоры на каждом перекрёстке. Все работают вместе: то едут улицы «запад-восток»,
## то «север-юг». Цвета меняются через общие материалы — это почти бесплатно.
func _traffic_lights() -> void:
	var red := Models.glow(Color("ff2a2a"), 3.0)
	var yel := Models.glow(Color("ffc02a"), 3.0)
	var grn := Models.glow(Color("3aff5a"), 3.0)
	# по два комплекта материалов: для улиц вдоль x (ось 0) и вдоль z (ось 1)
	for axis in 2:
		var set_m := []
		for c in [red, yel, grn]:
			var m := (c as StandardMaterial3D).duplicate() as StandardMaterial3D
			set_m.append(m)
		lights.append(set_m)
	var pole := Models.mat(Color("2a2e36"), 0.7, 0.4)
	for kx in N + 1:
		for kz in N + 1:
			var cx := road_center(kx)
			var cz := road_center(kz)
			for corner in 2:
				var s := 1 if corner == 0 else -1
				var p := Vector3(cx + s * (ROAD * 0.5 + 0.5), 0, cz + s * (ROAD * 0.5 + 0.5))
				if p.x < 0.5 or p.z < 0.5 or p.x > SIZE - 0.5 or p.z > SIZE - 0.5:
					continue
				Models.cyl(root, 0.08, 3.0, p + Vector3(0, 1.5, 0), pole)
				for axis in 2:
					var box := Node3D.new()
					root.add_child(box)
					box.position = p + Vector3(0, 2.6, 0)
					box.rotation.y = (0.0 if axis == 0 else PI / 2) + (0.0 if s > 0 else PI)
					Models.box(box, Vector3(0.32, 0.9, 0.26), Vector3(0, 0, 0.2), pole)
					for li in 3:
						var lm := MeshInstance3D.new()
						var sm := SphereMesh.new()
						sm.radius = 0.1
						sm.height = 0.2
						lm.mesh = sm
						lm.material_override = lights[axis][li]
						lm.position = Vector3(0, 0.28 - li * 0.28, 0.34)
						lm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						box.add_child(lm)
	update_lights(0.0)


## Какая ось сейчас едет: 0 — вдоль x, 1 — вдоль z; yellow — жёлтый (тормозим).
func green_axis() -> int:
	return 0 if light_phase < CYCLE * 0.5 else 1


func is_yellow() -> bool:
	var t := fmod(light_phase, CYCLE * 0.5)
	return t > CYCLE * 0.5 - 1.6


func update_lights(dt: float) -> void:
	light_phase = fmod(light_phase + dt, CYCLE)
	var g := green_axis()
	var y := is_yellow()
	for axis in 2:
		var on := [axis != g, axis == g and y, axis == g and not y]
		for li in 3:
			var m: StandardMaterial3D = lights[axis][li]
			var base: Color = [Color("ff2a2a"), Color("ffc02a"), Color("3aff5a")][li]
			m.albedo_color = base if on[li] else base * 0.18
			m.emission = base if on[li] else Color.BLACK
			m.emission_energy_multiplier = 3.0 if on[li] else 0.0


## Вода залива вокруг города и набережная.
func _bay() -> void:
	var m := Models.mat(Color("b8b4ac"), 0.2, 0.7)
	for s in [-1.0, 1.0]:
		Models.box(root, Vector3(SIZE + 1.0, 0.5, 0.6), Vector3(SIZE * 0.5, 0.25, SIZE * 0.5 + s * (SIZE * 0.5 + 0.3)), m)
		Models.box(root, Vector3(0.6, 0.5, SIZE + 1.0), Vector3(SIZE * 0.5 + s * (SIZE * 0.5 + 0.3), 0.25, SIZE * 0.5), m)


## Вытолкнуть точку из домов. r — «толщина» бойца. Возвращает новую точку.
func push_out(p: Vector3, r: float, h: float = 0.0) -> Vector3:
	p.x = clampf(p.x, 0.6, SIZE - 0.6)
	p.z = clampf(p.z, 0.6, SIZE - 0.6)
	var b := block_of(p)
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			var bb := b + Vector2i(dx, dz)
			if not by_block.has(bb):
				continue
			for idx in by_block[bb]:
				var rr: Rect2 = rects[idx][0]
				if h > float(rects[idx][1]) + 0.2:
					continue
				var g := rr.grow(r)
				if g.has_point(Vector2(p.x, p.z)):
					var left := p.x - g.position.x
					var right := g.end.x - p.x
					var up := p.z - g.position.y
					var down := g.end.y - p.z
					var m := minf(minf(left, right), minf(up, down))
					if m == left:
						p.x = g.position.x
					elif m == right:
						p.x = g.end.x
					elif m == up:
						p.z = g.position.y
					else:
						p.z = g.end.y
	return p


func blocked(p: Vector3, r: float) -> bool:
	return push_out(p, r).distance_to(Vector3(p.x, p.y, p.z)) > 0.01


## «Прозрачность» домов между камерой и героями.
func fade_near(points: Array, cam_pos: Vector3) -> void:
	for mi in buildings:
		if not is_instance_valid(mi):
			continue
		var m := mi as MeshInstance3D
		var want := 1.0
		var top: float = m.position.y * 2.0
		for p in points:
			var q: Vector3 = p
			# дом ближе к камере, чем герой, и закрывает его по высоте
			var dz: float = m.position.z - q.z
			var dx: float = absf(m.position.x - q.x)
			var half := (m.mesh as BoxMesh).size
			if dz > -half.z * 0.5 and dz < half.z * 0.5 + top * 0.55 + 2.0 and dx < half.x * 0.5 + 2.5:
				want = 0.3
				break
		var faded := want < 1.0
		if bool(m.get_meta("faded", false)) != faded:
			m.set_meta("faded", faded)
			m.material_override = wall_mat(m.get_meta("wall"), faded)
