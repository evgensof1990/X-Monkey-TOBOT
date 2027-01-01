class_name Traffic
extends Node
## Движение на улицах: машины ездят по правой полосе, стоят на красный и перед поездом,
## тормозят и сигналят, если кто-то мешает.

var list: Array = []        # {car, a: перекрёсток откуда, b: куда, stuck, honk}
var t := 0.0
var rng := RandomNumberGenerator.new()


static func node(i: int, j: int) -> Vector3:
	return Vector3(Layout.XS[i], 0, Layout.ZS[j])


## Зелёный ли свет тем, кто едет вдоль z.
func green(along_z: bool) -> bool:
	var k := fmod(t, 18.0)
	return k < 7.5 if along_z else k > 9.0 and k < 16.5


func spawn(n: int) -> void:
	rng.seed = 77
	for q in n:
		var a := Vector2i(rng.randi() % 5, rng.randi() % 6)
		var b := _next(a, a)
		var car := Game.world.add_car(Game.world.random_kind(true), _lane(a, b, 0.5)) as Car
		car.set_meta("ai", true)
		car.set_active(true)
		list.append({"car": car, "a": a, "b": b, "stuck": 0.0, "honk": 0.0, "c": Vector2i(-1, -1)})


func _lane(a: Vector2i, b: Vector2i, k: float) -> Transform3D:
	var pa := node(a.x, a.y)
	var pb := node(b.x, b.y)
	var d := (pb - pa).normalized()
	var r := d.cross(Vector3.UP)
	return Transform3D(Basis.looking_at(d, Vector3.UP), pa.lerp(pb, k) + r * Layout.LANE + Vector3.UP * 0.05)


func _next(a: Vector2i, from: Vector2i) -> Vector2i:
	var opts: Array[Vector2i] = []
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var c: Vector2i = a + d
		if c.x >= 0 and c.x < 5 and c.y >= 0 and c.y < 6 and c != from:
			opts.append(c)
	return opts[rng.randi() % opts.size()]


func _physics_process(dt: float) -> void:
	t += dt
	for e in list.duplicate():
		var car: Car = e.car
		if not is_instance_valid(car):
			list.erase(e)
			continue
		if car.driver != null or car.carrier != null:
			# угнали: больше не управляем
			car.remove_meta("ai")
			list.erase(e)
			continue
		_steer(e, car, dt)


func _steer(e: Dictionary, car: Car, dt: float) -> void:
	var c := car.ctl
	if car.damage > 60.0 or car.in_water or car.global_basis.y.y < 0.4:
		c.gas = 0.0
		c.brake = 1.0 if car.speed() > 1.0 else 0.0
		c.hand = true
		e.stuck += dt
		if e.stuck > 30.0 and Game.world.nobody_near(car.global_position, 90.0):
			_respawn(e, car)
		return
	var pa := node(e.a.x, e.a.y)
	var pb := node(e.b.x, e.b.y)
	var d := (pb - pa).normalized()
	var r := d.cross(Vector3.UP)
	var p := car.global_position
	var left := (pb - p).dot(d)
	if e.c.x < 0:
		e.c = _next(e.b, e.a)
	# цель: точка впереди на полосе, у перекрёстка — уже на следующей улице
	var v := car.speed()
	var aim: Vector3
	var look := 6.0 + v * 0.5
	var nd := (node(e.c.x, e.c.y) - pb).normalized()
	var nr := nd.cross(Vector3.UP)
	var turn := d.dot(nd) < 0.5
	var enter_at := 3.0 if not turn else (Layout.LANE + 1.5 if d.cross(nd).y < 0.0 else 1.0)
	if left > enter_at + 1.0 and (not turn or left > look * 0.6):
		aim = pb - d * maxf(left - look, -2.0 if not turn else Layout.LANE) + r * Layout.LANE
	else:
		aim = pb + nd * (7.0 if turn else 12.0) + nr * Layout.LANE
	if left < (0.5 if not turn else Layout.LANE + 0.5):
		e.a = e.b
		e.b = e.c
		e.c = Vector2i(-1, -1)
	var l := car.to_local(aim)
	c.steer = clampf(atan2(l.x, -l.z) * 2.2, -1.0, 1.0)
	var want := 11.5
	if turn and left < 18.0:
		want = 5.5
	if absf(c.steer) > 0.5:
		want = minf(want, 5.5)
	# светофор
	var stop_d := left - Layout.HW - 5.0
	if stop_d > -1.5 and stop_d < 22.0 and not green(absf(d.z) > 0.5):
		want = minf(want, clampf(stop_d * 0.7, 0.0, 11.5))
	# препятствие впереди
	var f := -car.global_basis.z
	var o := p + Vector3.UP * 0.8 + f * (car.size.z * 0.5 + 0.1)
	var q := PhysicsRayQueryParameters3D.create(o, o + (f + car.global_basis.x * float(c.steer) * 0.25) * (4.0 + v * 1.3), 3)
	q.exclude = [car.get_rid()]
	var h := car.get_world_3d().direct_space_state.intersect_ray(q)
	var blocked := false
	if not h.is_empty() and not (h.collider is Prop):
		var gap: float = (h.position - o).length()
		want = minf(want, clampf((gap - 2.0) * 0.9, 0.0, 11.5))
		blocked = gap < 4.0
	if blocked and v < 1.0 and green(absf(d.z) > 0.5):
		e.stuck += dt
		e.honk -= dt
		if e.stuck > 3.0 and e.honk < 0.0:
			e.honk = rng.randf_range(3.0, 7.0)
			car.horn(true)
			var ref: WeakRef = weakref(car)
			get_tree().create_timer(0.5).timeout.connect(func(): if ref.get_ref(): ref.get_ref().horn(false))
	elif v > 2.0:
		e.stuck = 0.0
	elif want > 2.0:
		e.stuck += dt
	c.gas = clampf((want - v) * 0.35, 0.0, 0.65)
	c.brake = clampf((v - want - 0.4) * 0.3, 0.0, 1.0) if v > 0.3 else 0.0
	c.hand = want < 0.3 and v < 0.5
	if e.stuck > 14.0:
		# объезжаем: сдаём назад, потом пробуем снова; если никто не видит — переезжаем на другую улицу
		if Game.world.nobody_near(p, 90.0):
			_respawn(e, car)
		elif fmod(e.stuck, 6.0) < 2.0:
			c.gas = 0.0
			c.brake = 0.7
			c.steer = -float(c.steer)
			c.hand = false
	if p.y < -20.0 or Vector2(p.x - 90, p.z - 10).length() > 420.0:
		_respawn(e, car)


func _respawn(e: Dictionary, car: Car) -> void:
	for k in 12:
		var a := Vector2i(rng.randi() % 5, rng.randi() % 6)
		var b := _next(a, a)
		var tr := _lane(a, b, rng.randf_range(0.3, 0.6))
		if Game.world.nobody_near(tr.origin, 60.0) and Game.world.free_at(tr.origin, 6.0):
			car.repair(car.color)
			car.sunk = false
			car.global_transform = tr
			car.linear_velocity = Vector3.ZERO
			car.angular_velocity = Vector3.ZERO
			car.set_active(true)
			e.a = a
			e.b = b
			e.c = Vector2i(-1, -1)
			e.stuck = 0.0
			return
