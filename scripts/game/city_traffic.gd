class_name CityTraffic
extends Node3D
## Мирная жизнь Искрограда: машины ездят по своим полосам и останавливаются на красный,
## роботы-жители гуляют по тротуарам. Их нельзя обижать: за сбитого жителя — штраф к очкам.
## Машины пропускают тоботов, а если в них врезаться — бибикают и отскакивают.

const CAR_SPEED := 6.5
const CAR_KINDS := ["minivan", "mini", "cross", "suv", "sport", "lambo"]
const CAR_COLORS := [Color("e8e8e4"), Color("1e2024"), Color("9aa0a6"), Color("24365a"), Color("6a1e22"), Color("2a4a36"), Color("e0b020"), Color("b8ad96")]
const PED_RIGS := ["patrol", "medic", "d_light", "pi_warrior"]
const PED_COLORS := [Color("8ad8ff"), Color("ffb0d8"), Color("b8ff8a"), Color("ffe08a"), Color("c8a8ff")]

var level: Node
var map: CityMap
var cars: Array = []        # {node, axis, dir, k, pos, speed, beep_t, turn_k}
var peds: Array = []        # {node, parts, b, t, speed, hurt_t, scared}
var calm := true            # во время боя с кайдзю жители прячутся
var _rng := RandomNumberGenerator.new()


func setup(lv: Node, m: CityMap, n_cars: int, n_peds: int) -> void:
	level = lv
	map = m
	_rng.seed = 11
	for i in n_cars:
		_add_car(i)
	for i in n_peds:
		_add_ped(i)


func _add_car(i: int) -> void:
	var node := Node3D.new()
	add_child(node)
	var d := {"car": CAR_KINDS[i % CAR_KINDS.size()], "primary": CAR_COLORS[_rng.randi() % CAR_COLORS.size()],
		"secondary": Color("2a2e36"), "glass": Color("9fd0ff"), "rim": Color("c9ced6")}
	var inner := Node3D.new()
	node.add_child(inner)
	Models.build_car(inner, d)
	inner.scale = Vector3.ONE * 0.95
	var axis := i % 2
	var dir := 1 if (i / 2) % 2 == 0 else -1
	var k := 1 + (i % (CityMap.N - 1))
	var along := _rng.randf_range(10.0, CityMap.SIZE - 10.0)
	var c := {"node": node, "axis": axis, "dir": dir, "k": k, "along": along, "speed": CAR_SPEED, "beep_t": 0.0, "last_cross": -1}
	cars.append(c)
	_place_car(c)


func _lane(c: Dictionary) -> float:
	var center := CityMap.road_center(int(c.k))
	if int(c.axis) == 0:
		return center + 2.0 * float(c.dir)
	return center - 2.0 * float(c.dir)


func _place_car(c: Dictionary) -> void:
	var n: Node3D = c.node
	var lane := _lane(c)
	if int(c.axis) == 0:
		n.position = Vector3(float(c.along), 0, lane)
		n.rotation.y = PI / 2 if int(c.dir) > 0 else -PI / 2
	else:
		n.position = Vector3(lane, 0, float(c.along))
		n.rotation.y = 0.0 if int(c.dir) > 0 else PI


func _add_ped(i: int) -> void:
	var node := Node3D.new()
	add_child(node)
	var inner := Node3D.new()
	node.add_child(inner)
	var d := {"id": "ped%d" % (i % 5), "rig": PED_RIGS[i % PED_RIGS.size()], "primary": PED_COLORS[i % PED_COLORS.size()], "scale": 0.62}
	var parts := MechRig.build(inner, d)
	var blocks: Array = []
	for bx in CityMap.N:
		for bz in CityMap.N:
			if Vector2i(bx, bz) != CityMap.PLAZA:
				blocks.append(Vector2i(bx, bz))
	var b: Vector2i = blocks[(i * 7 + 3) % blocks.size()]
	var p := {"node": node, "parts": parts, "b": b, "t": _rng.randf(), "speed": _rng.randf_range(0.9, 1.4) * (1 if i % 2 == 0 else -1),
		"hurt_t": 0.0, "hop": 0.0, "anim": _rng.randf() * 3.0}
	peds.append(p)
	_place_ped(p, 0.0)
	# над жителем маленький значок «мирный»
	var tag := Label3D.new()
	tag.text = "♥"
	tag.font_size = 48
	tag.pixel_size = 0.006
	tag.modulate = Color("7dffb0")
	tag.outline_size = 10
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.position = Vector3(0, 1.7, 0)
	node.add_child(tag)


## Тротуар вокруг квартала — прямоугольная «петля»; t от 0 до 1 — место на ней.
func _ped_pos(b: Vector2i, t: float) -> Array:
	var c := CityMap.block_center(b)
	var half := (CityMap.PERIOD - CityMap.ROAD) * 0.5 - CityMap.WALK * 0.5
	var side := int(floor(fposmod(t, 1.0) * 4.0))
	var f := fposmod(t, 1.0) * 4.0 - side
	var a := Vector3.ZERO
	var dir := Vector3.ZERO
	match side:
		0:
			a = c + Vector3(-half + f * half * 2.0, 0, -half)
			dir = Vector3(1, 0, 0)
		1:
			a = c + Vector3(half, 0, -half + f * half * 2.0)
			dir = Vector3(0, 0, 1)
		2:
			a = c + Vector3(half - f * half * 2.0, 0, half)
			dir = Vector3(-1, 0, 0)
		_:
			a = c + Vector3(-half, 0, half - f * half * 2.0)
			dir = Vector3(0, 0, -1)
	return [a, dir]


func _place_ped(p: Dictionary, _dt: float) -> void:
	var r := _ped_pos(p.b, p.t)
	var n: Node3D = p.node
	n.position = r[0] + Vector3(0, float(p.hop), 0)
	var dir: Vector3 = r[1] * signf(float(p.speed))
	n.rotation.y = atan2(dir.x, dir.z)


func tick(dt: float) -> void:
	map.update_lights(dt)
	var movers: Array = level._targets() + level.enemies
	for c in cars:
		_car_tick(c, dt, movers)
	for p in peds:
		_ped_tick(p, dt)


func _car_tick(c: Dictionary, dt: float, movers: Array) -> void:
	var n: Node3D = c.node
	var axis := int(c.axis)
	var dir := int(c.dir)
	var fwd := Vector3(dir, 0, 0) if axis == 0 else Vector3(0, 0, dir)
	var want := CAR_SPEED
	var along := float(c.along)
	# светофор: перед перекрёстком на красный — стоп-линия
	var next_k := int(floor((along - CityMap.ROAD * 0.5) / CityMap.PERIOD)) + (1 if dir > 0 else 0)
	var cross := CityMap.road_center(next_k)
	var to_line := (cross - dir * (CityMap.ROAD * 0.5 + 0.9) - along) * dir
	var red := map.green_axis() != axis or map.is_yellow()
	if red and to_line > -0.2 and to_line < 3.5:
		want = 0.0 if to_line < 1.2 else want * (to_line / 3.5)
	# не наезжаем на машину впереди и на героев/врагов
	for o in cars:
		if o == c or int(o.axis) != axis or int(o.dir) != dir or int(o.k) != int(c.k):
			continue
		var gap := (float(o.along) - along) * dir
		if gap > 0.0 and gap < 5.0:
			want = minf(want, maxf(0.0, (gap - 3.2) * 2.0))
	var pos := n.position
	var blocked_by_hero := false
	for m in movers:
		if not is_instance_valid(m):
			continue
		var d: Vector3 = (m as Node3D).global_position - pos
		var ahead := d.dot(fwd)
		var side := (d - fwd * ahead).length()
		if ahead > 0.0 and ahead < 3.6 and side < 1.4:
			want = 0.0
			blocked_by_hero = m is Hero or m is GiantTobot
		# тобот-машина врезалась — отскок и «БИП!»
		if m is Hero and (m as Hero).state == Fighter.S.CAR and d.length() < 1.7:
			var h := m as Hero
			var away := (h.global_position - pos)
			away.y = 0
			h.vel = away.normalized() * 6.0
			h.global_position += away.normalized() * 0.3
			c.beep_t = 0.0
			blocked_by_hero = true
	c.beep_t = float(c.beep_t) - dt
	if blocked_by_hero and float(c.beep_t) <= 0.0:
		c.beep_t = 2.5
		Fx.text(level, pos + Vector3(0, 2.0, 0), "БИП-БИП!", Color("ffe14a"), 48, 0.6)
		Sfx.play("horn", 0.1, -8.0)
	c.speed = move_toward(float(c.speed), want, dt * 9.0)
	var prev := along
	along += float(c.speed) * dt * dir
	c.along = along
	# доехали до центра перекрёстка — выбираем, куда дальше
	if (prev - cross) * (along - cross) <= 0.0 and int(c.last_cross) != next_k * 10 + axis:
		c.last_cross = next_k * 10 + axis
		_turn(c, next_k)
	_place_car(c)


func _turn(c: Dictionary, cross_k: int) -> void:
	var axis := int(c.axis)
	var opts: Array = []
	# прямо — если не край города
	var nk := cross_k + int(c.dir)
	if nk >= 0 and nk <= CityMap.N:
		opts.append([axis, int(c.dir), int(c.k), CityMap.road_center(cross_k)])
		opts.append([axis, int(c.dir), int(c.k), CityMap.road_center(cross_k)])
	# повороты: машина переходит на перпендикулярную улицу cross_k
	for nd in [-1, 1]:
		var nk2: int = int(c.k) + int(nd)
		if nk2 >= 0 and nk2 <= CityMap.N:
			opts.append([1 - axis, nd, cross_k, CityMap.road_center(int(c.k))])
	if opts.is_empty():
		c.dir = -int(c.dir)
		return
	var o: Array = opts[_rng.randi() % opts.size()]
	if int(o[0]) == axis:
		return
	c.axis = int(o[0])
	c.dir = int(o[1])
	c.k = int(o[2])
	c.along = float(o[3]) + 0.6 * float(o[1])


func _ped_tick(p: Dictionary, dt: float) -> void:
	var n: Node3D = p.node
	n.visible = calm
	if not calm:
		return
	p.anim = float(p.anim) + dt
	p.hurt_t = maxf(0.0, float(p.hurt_t) - dt)
	var stop := false
	var pos := n.position
	# жители пугаются тоботов-машин и врагов: отпрыгивают
	for h in level._targets():
		var d: Vector3 = (h as Node3D).global_position - pos
		d.y = 0
		if h is Hero and (h as Hero).state == Fighter.S.CAR and d.length() < 2.6 and float(p.hop) <= 0.0:
			p.hop = 0.01
			Fx.text(level, pos + Vector3(0, 2.0, 0), "ОЙ!", Color("ffffff"), 48, 0.5)
		if d.length() < 1.2:
			stop = true
	if float(p.hop) > 0.0:
		p.hop = float(p.hop) + dt
		var hy := sin(clampf(float(p.hop) / 0.5, 0.0, 1.0) * PI) * 0.8
		if float(p.hop) > 0.5:
			p.hop = 0.0
			hy = 0.0
		n.position.y = hy
	if not stop:
		var perim := (CityMap.PERIOD - CityMap.ROAD - CityMap.WALK) * 4.0
		p.t = fposmod(float(p.t) + float(p.speed) * dt / perim, 1.0)
	_place_ped(p, dt)
	if float(p.hop) > 0.0:
		n.position.y = sin(clampf(float(p.hop) / 0.5, 0.0, 1.0) * PI) * 0.8
	Models.pose(p.parts, "walk" if not stop else "idle", float(p.anim))


## Попал ли удар/выстрел/машина по жителю. Возвращает true и наказывает, если да.
func hurt_ped_at(pos: Vector3, r: float, by: Node) -> bool:
	if not calm:
		return false
	for p in peds:
		var n: Node3D = p.node
		var d := n.position - pos
		d.y = 0
		if d.length() < r and float(p.hurt_t) <= 0.0:
			p.hurt_t = 2.0
			p.hop = 0.01
			Fx.text(level, n.position + Vector3(0, 2.2, 0), "НЕ ОБИЖАЙ ЖИТЕЛЕЙ!  −150", Color("ff7a7a"), 52, 1.2)
			Fx.spark(level, n.position + Vector3(0, 1.0, 0), Color("ffffff"), 0.7)
			Sfx.play("hurt", 0.2, -2.0)
			if by is Hero:
				(by as Hero).score = maxi(0, (by as Hero).score - 150)
			if level.has_method("on_ped_hurt"):
				level.on_ped_hurt()
			return true
	return false


## Позиции для мини-карты.
func car_points() -> Array:
	return cars.map(func(c): return (c.node as Node3D).position)
