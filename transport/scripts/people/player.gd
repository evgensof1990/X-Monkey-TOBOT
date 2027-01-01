class_name Player
extends CharacterBody3D
## Игрок: ходит, пинает, садится в любой транспорт, плавает, спускается на парашюте.

var idx := 0
var dev := -1
var body: Person
var ride: Node = null               # транспорт, в котором сидим
var cam: Camera3D
var hud: Hud
var post: ShaderMaterial
var refl_cam: Camera3D
var refl_vp: SubViewport
var water_mat: ShaderMaterial
var done := {}                      # выполненные проказы
var near: Node = null

var yaw := 0.0
var pitch := 0.22
var _look_t := 0.0
var _shake := 0.0
var _cam_pos := Vector3.ZERO
var _blur := 0.0
var _act := ""
var _act_t := 0.0
var chute := false
var _chute: Node3D
var swim := false
var air_t := 0.0
var fly_t := 0.0
var _cam_fov := 65.0
var _under := 0.0
var _last_yaw := 0.0
var cam_far := 0
var env_under: Environment
var respawn_t := 0.0


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	var c := CollisionShape3D.new()
	var s := CapsuleShape3D.new()
	s.radius = 0.36
	s.height = 1.75
	c.shape = s
	c.position.y = 0.9
	add_child(c)
	floor_snap_length = 0.4
	floor_max_angle = 0.9
	body = Person.make("blue" if idx == 0 else "red")
	add_child(body)
	yaw = rotation.y
	rotation.y = 0
	body.rotation.y = yaw
	_last_yaw = yaw
	_cam_pos = global_position + Vector3(0, 3, 6)


func color() -> Color:
	return Color(0.25, 0.55, 1.0) if idx == 0 else Color(1.0, 0.35, 0.25)


func shake(k: float) -> void:
	_shake = maxf(_shake, k)
	Pads.rumble(dev, k)


func _physics_process(dt: float) -> void:
	if Game.world == null or not Game.world.running:
		return
	var I: Dictionary = Pads.state(dev)
	if ride:
		_drive(I, dt)
		return
	_find_near()
	if Pads.just(dev, "y") and near:
		enter(near)
		return
	_walk(I, dt)


func _find_near() -> void:
	near = null
	var bd := 1e9
	for r in get_tree().get_nodes_in_group("rides"):
		if not r.can_enter():
			continue
		var o: Node3D = r.head() if r is Train else r
		var l: Vector3 = o.to_local(global_position)
		var s: Vector3 = r.size
		var d := Vector3(maxf(absf(l.x) - s.x * 0.5, 0), maxf(absf(l.y - s.y * 0.5) - s.y * 0.5 - 1.5, 0), maxf(absf(l.z) - s.z * 0.5, 0)).length()
		# в большие машины садимся через нос (кабину)
		if r is Airplane and r.kind == "cargo":
			d = Vector2(maxf(absf(l.x) - 3.0, 0), maxf(absf(l.z + 12.0) - 5.0, 0)).length()
		if r is Boat and r.kind == "ferry":
			d = 0.0 if d <= 0.0 else d
		var reach := 2.4 if not r is Boat else 4.5
		if d < reach and d < bd:
			# машина внутри парома ближе, чем сам паром
			bd = d + (0.5 if r is Boat and r.kind == "ferry" else 0.0)
			near = r


func enter(r: Node) -> void:
	ride = r
	r.enter(self)
	visible = false
	collision_layer = 0
	collision_mask = 0
	near = null
	chute = false
	_close_chute()
	var o: Node3D = r.head() if r is Train else r
	yaw = o.global_rotation.y
	pitch = 0.16
	air_t = 0.0
	fly_t = 0.0
	Snd.ui("land", -8.0, 1.3)
	Game.world.on_enter(self, r)


func leave(forced: bool = false) -> void:
	var r := ride
	if r == null:
		return
	var p: Vector3 = r.exit_pos()
	var v := Vector3.ZERO
	if r is RigidBody3D:
		v = r.linear_velocity
	r.horn(false)
	r.leave()
	ride = null
	visible = true
	collision_layer = 2
	collision_mask = 1
	global_position = p
	velocity = v * 0.6
	if forced:
		velocity.y = maxf(velocity.y, 4.0)
	air_t = 0.0
	var g := _ground_dist()
	if g > 9.0:
		chute = true
		_open_chute()
		Game.world.prank(self, "chute")
	Snd.ui("land", -8.0)


func _ground_dist() -> float:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP, global_position + Vector3.DOWN * 400.0, 1)
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	var g: float = 400.0 if h.is_empty() else global_position.y - h.position.y
	return minf(g, global_position.y - Water.level(global_position.x, global_position.z) if g > 2.0 else g)


func _open_chute() -> void:
	_chute = Node3D.new()
	add_child(_chute)
	var m := Kit.mat(color(), 0.7).duplicate() as StandardMaterial3D
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var s := SphereMesh.new()
	s.radius = 3.0
	s.height = 3.4
	s.is_hemisphere = true
	s.radial_segments = 16
	s.rings = 6
	Kit.mesh(_chute, s, m, Vector3(0, 5.0, 0))
	for i in 8:
		var a := TAU * i / 8
		var e := Vector3(cos(a) * 2.9, 5.0, sin(a) * 2.9)
		var c := Kit.cyl(_chute, 0.012, 1.0, Vector3.ZERO, Kit.mat(Color(0.9, 0.9, 0.9)), Vector3.ZERO, -1, 4)
		var b := Vector3(0, 1.6, 0)
		var y := (e - b)
		var x := y.cross(Vector3.FORWARD).normalized()
		c.transform = Transform3D(Basis(x, y, x.cross(y).normalized()), (e + b) * 0.5)
	Snd.at("whoosh", global_position, 2.0)


func _close_chute() -> void:
	if _chute:
		_chute.queue_free()
		_chute = null


func _walk(I: Dictionary, dt: float) -> void:
	var mv: Vector2 = I.move
	var F := Basis(Vector3.UP, yaw)
	var dir := F * Vector3(mv.x, 0, mv.y)
	var lv := Water.level(global_position.x, global_position.z)
	swim = global_position.y + 1.15 < lv and not is_on_floor() or global_position.y + 1.4 < lv
	_act_t = maxf(0.0, _act_t - dt)
	var sp := 3.0 if mv.length() < 0.6 else (8.5 if I.rt > 0.3 else 6.0)
	if chute:
		velocity.y = move_toward(velocity.y, -4.5, dt * 30.0)
		velocity.x = move_toward(velocity.x, dir.x * 9.0, dt * 9.0)
		velocity.z = move_toward(velocity.z, dir.z * 9.0, dt * 9.0)
	elif swim:
		var t := lv - 1.35 - global_position.y
		velocity.y = lerpf(velocity.y, clampf(t * 3.0, -3.0, 4.0), 1.0 - exp(-4.0 * dt))
		velocity.x = move_toward(velocity.x, dir.x * 4.2, dt * 9.0)
		velocity.z = move_toward(velocity.z, dir.z * 4.2, dt * 9.0)
		# у берега и причала помогаем выбраться
		if is_on_wall() and mv.length() > 0.3:
			velocity.y = 5.0
	else:
		if is_on_floor():
			air_t = 0.0
			if Pads.just(dev, "a"):
				velocity.y = 6.4
				Snd.at("jump", global_position, -8.0)
		else:
			air_t += dt
			velocity.y -= 16.0 * dt
			if air_t > 0.8 and velocity.y < -14.0 and _ground_dist() > 9.0:
				chute = true
				_open_chute()
		if _act_t <= 0.0 or _act == "hurt_run":
			velocity.x = move_toward(velocity.x, dir.x * sp, dt * 40.0)
			velocity.z = move_toward(velocity.z, dir.z * sp, dt * 40.0)
		else:
			velocity.x = move_toward(velocity.x, 0, dt * 20.0)
			velocity.z = move_toward(velocity.z, 0, dt * 20.0)
		if Pads.just(dev, "x") and _act_t <= 0.0:
			_kick()
	move_and_slide()
	if chute and (is_on_floor() or global_position.y < lv - 0.5):
		chute = false
		_close_chute()
	# толкаем лёгкие предметы
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var o := c.get_collider()
		if o is RigidBody3D and not o.freeze and o.mass < 120.0:
			o.apply_impulse(-c.get_normal() * 2.0 * minf(o.mass, 20.0) * 0.2, c.get_position() - o.global_position)
		elif o is Prop and o.kind in ["cone", "boxes"]:
			o.knock(-c.get_normal() * 3.0)
	if mv.length() > 0.15 and _act_t <= 0.0:
		body.rotation.y = lerp_angle(body.rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-12.0 * dt))
	_hit_by_cars()
	# движения
	var h := Vector2(velocity.x, velocity.z).length()
	if _act_t > 0.0:
		pass
	elif chute:
		body.play("airpose" if body.ap.has_animation("airpose") else "jump", 0.6)
	elif swim:
		body.play("run", 0.5)
	elif not is_on_floor() and air_t > 0.12:
		body.play("jump", 0.0, 0.8)
	elif h > 6.8:
		body.play("sprint", 1.0)
	elif h > 3.6:
		body.play("run", h / 5.2)
	elif h > 0.3:
		body.play("walk", h / 1.9)
	else:
		body.play("idle")
	body.position.y = 0.0
	body.rotation.x = lerp_angle(body.rotation.x, -1.0 if swim and h > 0.5 else 0.0, 1.0 - exp(-6.0 * dt))
	if global_position.y < -60.0:
		global_position = Vector3(130, 1, 0)


func act(n: String, t: float, speed: float = 1.0) -> void:
	_act = n
	_act_t = t
	body.cur = ""
	body.play(n, speed)


func _kick() -> void:
	act("kick", 0.55, 1.9)
	await get_tree().create_timer(0.22).timeout
	if ride:
		return
	var f := -Basis(Vector3.UP, body.rotation.y).z
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.7, global_position + Vector3.UP * 0.7 + f * 1.7, 1)
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty():
		return
	Snd.at("kick", h.position, 0.0)
	if h.collider is Vehicle:
		var v: Vehicle = h.collider
		v.sleeping = false
		v.last_driver = self
		v.take_hit(v.to_local(h.position), 3.4 * v.toughness, self)
		v.apply_impulse(f * minf(v.mass * 0.7, 1800.0), h.position - v.global_position)
		shake(0.15)
	elif h.collider is Prop:
		(h.collider as Prop).knock(f * 7.0 + Vector3.UP * 1.5)


func _hit_by_cars() -> void:
	if _act == "knockback" and _act_t > 0.0 or swim or chute:
		return
	for r in get_tree().get_nodes_in_group("rides"):
		if r is Vehicle and r.linear_velocity.length() > 4.5:
			var l: Vector3 = r.to_local(global_position)
			if absf(l.x) < r.size.x * 0.5 + 0.45 and absf(l.z) < r.size.z * 0.5 + 0.6 and l.y > -1.0 and l.y < 1.2:
				var v: Vector3 = r.linear_velocity
				velocity = v * 0.7 + Vector3.UP * clampf(v.length() * 0.35, 3.0, 8.0)
				act("knockback", 1.5)
				shake(0.6)
				Snd.at("hurt", global_position, 0.0)
				return


func _drive(I: Dictionary, dt: float) -> void:
	var r := ride
	if not is_instance_valid(r):
		ride = null
		visible = true
		return
	var mv: Vector2 = I.move
	var kb: bool = I.kb
	var fly: bool = r is Airplane or r is Heli
	var c: Dictionary = r.ctl
	c.steer = mv.x
	c.gas = I.rt
	c.brake = I.lt
	if kb and not fly:
		c.gas = maxf(I.rt, -mv.y)
		c.brake = maxf(I.lt, mv.y)
	if r is Airplane:
		c.pitch = -mv.y * (-1.0 if Game.invert else 1.0)
	else:
		c.pitch = mv.y
	c.hand = I.a
	c.act = I.x
	c.act_just = Pads.just(dev, "x")
	c.horn = I.b
	c.flip = I.rb
	c.yaw = float(I.rb) - float(I.lb)
	c.down = float(I.rb)
	c.up = float(I.lb)
	var o: Node3D = r.head() if r is Train else r
	global_position = o.global_position
	# достижения в пути
	if r is Car:
		if r.grounded == 0 and not r.in_water and r.carrier == null and r.damage < 100.0:
			air_t += dt
			if air_t > 1.3:
				Game.world.prank(self, "jump")
		else:
			air_t = 0.0
		if absf(r.speed()) > 50.0:
			Game.world.prank(self, "speed")
	elif r is Airplane:
		fly_t = fly_t + dt if not r.grounded and r.global_position.y > 15.0 else 0.0
		if fly_t > 12.0:
			Game.world.prank(self, "fly")
	elif r is Boat and r.kind == "sub" and r.global_position.y < -8.0:
		Game.world.prank(self, "dive")
	elif r is Heli:
		pass
	if r is Vehicle and not r is Boat and r.flood > 0.93:
		leave(true)
		return
	if Pads.just(dev, "y"):
		leave()
	if Pads.just(dev, "back"):
		cam_far = (cam_far + 1) % 3


# ---------- камера ----------
func _process(dt: float) -> void:
	if cam == null or Game.world == null or not Game.world.running:
		return
	var I: Dictionary = Pads.state(dev)
	var lk: Vector2 = I.look
	if lk.length() > 0.1:
		_look_t = 1.6
		yaw -= lk.x * dt * 2.8
		pitch = clampf(pitch + lk.y * dt * 1.8, -0.5, 1.2)
	_look_t = maxf(0.0, _look_t - dt)
	var tgt: Vector3
	var dist := 4.6
	var sp := 0.0
	var ex := [get_rid()]
	if ride and is_instance_valid(ride):
		var o: Node3D = ride.head() if ride is Train else ride
		if ride is Vehicle and ride.carrier != null:
			o = ride.carrier if not ride.carrier is AnimatableBody3D else ride.carrier
		var k: Array = ride.cam if not (ride is Vehicle and ride.carrier is Airplane) else ride.carrier.cam
		dist = Vector2(k[0], k[1]).length() * [1.0, 1.45, 0.72][cam_far]
		sp = absf(ride.speed())
		tgt = o.global_position + Vector3.UP * float(k[2])
		var want_p := atan2(float(k[1]) - float(k[2]) * 0.55, float(k[0]))
		if ride is Airplane and not ride.grounded:
			want_p = clampf(0.16 - asin(clampf(-o.global_basis.z.y, -1, 1)) * 0.75, -0.9, 1.1)
		if _look_t <= 0.0:
			var oy := o.global_rotation.y
			var back: bool = ride is Car and ride.speed() < -2.5
			if ride is Car and sp > 5.0 and ride.linear_velocity.length() > 5.0 and not back:
				# в заносе камера смотрит по ходу движения
				var v: Vector3 = ride.linear_velocity
				oy = lerp_angle(oy, atan2(-v.x, -v.z), 0.5)
			yaw = lerp_angle(yaw, oy, 1.0 - exp(-(4.2 if ride is Car else 2.6) * dt))
			pitch = lerpf(pitch, want_p, 1.0 - exp(-3.0 * dt))
		if ride is PhysicsBody3D:
			ex.append(ride.get_rid())
		if ride is Train:
			for c in ride.cars:
				ex.append(c.body.get_rid())
		for r in get_tree().get_nodes_in_group("rides"):
			if r is Vehicle and (r.carrier != null or r == (ride.carrier if ride is Vehicle else null)):
				ex.append(r.get_rid())
	else:
		tgt = global_position + Vector3.UP * 1.55
		if _look_t <= 0.0 and Vector2(velocity.x, velocity.z).length() > 1.0:
			yaw = lerp_angle(yaw, body.rotation.y, 1.0 - exp(-0.9 * dt))
			pitch = lerpf(pitch, 0.20, 1.0 - exp(-0.8 * dt))
		if chute:
			dist = 9.0
	var dir := Basis.from_euler(Vector3(-pitch, yaw, 0)) * Vector3.BACK
	var q := PhysicsRayQueryParameters3D.create(tgt, tgt + dir * (dist + 0.4), 1)
	q.exclude = ex
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if not h.is_empty() and not h.collider is Prop:
		dist = maxf(0.8, (h.position - tgt).length() - 0.4)
	_cam_pos = tgt + dir * dist
	var g := Layout.height(_cam_pos.x, _cam_pos.z)
	if _cam_pos.y < g + 0.4:
		_cam_pos.y = g + 0.4
	# поверхность воды не должна резать камеру пополам
	var lv := Water.level(_cam_pos.x, _cam_pos.z)
	var deep_ok: bool = (ride is Boat and ride.kind == "sub" and ride.depth_to > 2.0) or tgt.y < lv - 0.5
	if not deep_ok and _cam_pos.y < lv + 0.5:
		_cam_pos.y = lv + 0.5
	elif deep_ok and absf(_cam_pos.y - lv) < 0.4:
		_cam_pos.y = lv - 0.4
	_shake = move_toward(_shake, 0.0, dt * 1.6)
	var sh := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * _shake * 0.25
	cam.look_at_from_position(_cam_pos + sh, tgt + sh * 0.4)
	if ride is Airplane:
		cam.rotate_object_local(Vector3.BACK, clampf(atan2(ride.global_basis.x.y, ride.global_basis.y.y), -1.0, 1.0) * 0.28)
	# ощущение скорости: угол обзора и размытие
	var fast := clampf((sp - 9.0) / 45.0, 0.0, 1.0)
	var nitro: bool = ride is Car and bool(ride.ctl.get("act", false)) and ride.nitro > 0.05
	_cam_fov = lerpf(_cam_fov, 62.0 + 16.0 * fast + (7.0 if nitro else 0.0), 1.0 - exp(-4.0 * dt))
	cam.fov = _cam_fov
	_blur = lerpf(_blur, minf(fast * 1.1 + (0.25 if nitro else 0.0), 1.0), 1.0 - exp(-5.0 * dt))
	var dy := clampf(wrapf(yaw - _last_yaw, -PI, PI) / maxf(dt, 0.004) * 0.25, -1, 1)
	_last_yaw = yaw
	var is_under := cam.global_position.y < lv
	_under = move_toward(_under, 1.0 if is_under else 0.0, dt * 6.0)
	cam.environment = env_under if is_under else null
	if post:
		post.set_shader_parameter("speed", _blur)
		post.set_shader_parameter("dir", Vector2(dy, 0))
		post.set_shader_parameter("under", _under)
	_reflect(is_under)


## Зеркальная камера под водой снимает мир для отражения (planar reflection).
func _reflect(is_under: bool) -> void:
	if refl_vp == null:
		return
	var p := cam.global_position
	var near_w := p.z > 180.0 or absf(p.x - Layout.river_x(p.z)) < 150.0 or p.y > 30.0
	var on := Game.quality >= 1 and not is_under and near_w and p.y < 160.0
	refl_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	water_mat.set_shader_parameter("refl_on", 1.0 if on else 0.0)
	if not on:
		return
	var b := cam.global_basis
	var m := func(v: Vector3) -> Vector3: return Vector3(v.x, -v.y, v.z)
	refl_cam.global_transform = Transform3D(Basis(m.call(b.x), -m.call(b.y), m.call(b.z)), Vector3(p.x, 2.0 * Layout.WATER - p.y, p.z))
	refl_cam.fov = cam.fov
