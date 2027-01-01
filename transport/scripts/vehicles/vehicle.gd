class_name Vehicle
extends RigidBody3D
## Общее для всего транспорта: водитель, повреждения и вмятины, вода, груз внутри.

signal crashed(power: float, other: Node)

var kind := ""
var title := ""
var driver: Node = null              # Player за рулём
var ctl := {}                        # что нажимает водитель
var damage := 0.0                    # 0..100
var flood := 0.0                     # сколько воды внутри, 0..1
var in_water := false
var sunk := false
var carrier: Node3D = null           # в чьём грузовом отсеке стоит
var bay: CargoBay = null             # свой грузовой отсек
var owner_ped: Node = null           # житель, чья это машина
var cam := [7.0, 2.6, 1.1]           # камера: дальше, выше, куда смотреть
var size := Vector3(2, 1.5, 4.5)
var color := Color.WHITE
var last_driver: Node = null
var dents: Array[Vector4] = []
var meshes: Array[MeshInstance3D] = []
var model: Dictionary = {}
var dirt := 0.1
var wetness := 0.0
var toughness := 1.0                 # во сколько раз крепче легковой
var home := Transform3D()
var idle_t := 0.0

var _seed := randf()
var _prev_v := Vector3.ZERO
var _smoke: CPUParticles3D
var _hit_cd := 0.0
var _horn: AudioStreamPlayer3D
var _engine: AudioStreamPlayer3D


func _init() -> void:
	contact_monitor = true
	max_contacts_reported = 6
	collision_layer = 1
	continuous_cd = true
	can_sleep = true
	add_to_group("rides")


func setup_common() -> void:
	home = global_transform
	body_entered.connect(_on_body)
	refresh_skin()


func speed() -> float:
	return -linear_velocity.dot(global_basis.z)


func hint() -> String:
	return ""


func can_enter() -> bool:
	return driver == null and carrier == null and not sunk


func enter(p: Node) -> void:
	driver = p
	last_driver = p
	ctl = {}
	sleeping = false
	idle_t = 0.0


func leave() -> void:
	driver = null
	ctl = {}


func exit_pos() -> Vector3:
	# слева от машины; если там занято — справа, сзади, сверху
	var sp := get_world_3d().direct_space_state
	var sh := SphereShape3D.new()
	sh.radius = 0.45
	for o in [Vector3(-size.x * 0.5 - 0.8, 0, 0), Vector3(size.x * 0.5 + 0.8, 0, 0), Vector3(0, 0, size.z * 0.5 + 1.0), Vector3(0, 0, -size.z * 0.5 - 1.0)]:
		var p: Vector3 = global_position + Basis(Vector3.UP, global_rotation.y) * o + Vector3.UP * 0.9
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = sh
		q.transform.origin = p
		if sp.intersect_shape(q, 1).is_empty():
			return p - Vector3.UP * 0.7
	return global_position + Vector3.UP * (size.y + 0.4)


func horn(on: bool) -> void:
	if _horn == null:
		_horn = Snd.loop(self, _horn_sound(), 16.0)
	if on and not _horn.playing:
		_horn.volume_db = -2.0
		_horn.play()
	elif not on and _horn.playing:
		_horn.stop()


func _horn_sound() -> String:
	return "beep"


func _physics_process(dt: float) -> void:
	_hit_cd = maxf(0.0, _hit_cd - dt)
	if carrier != null:
		return
	_water(dt)
	drive(dt)
	if driver:
		horn(bool(ctl.get("horn", false)))
	elif _horn and _horn.playing and not has_meta("ai"):
		horn(false)
	_prev_v = linear_velocity


func drive(_dt: float) -> void:
	pass


# ---------- вода ----------
func _water(dt: float) -> void:
	var lv := Water.level(global_position.x, global_position.z)
	var deep := lv - global_position.y
	var was := in_water
	in_water = deep > 0.15 and global_position.y < lv
	if in_water and not was:
		if linear_velocity.length() > 3.0:
			Fx.burst(get_parent(), Vector3(global_position.x, lv + 0.2, global_position.z), "splash", clampf(mass / 1200.0, 0.5, 3.0))
			Snd.at("splash", global_position, 2.0)
	if in_water:
		dirt = maxf(0.0, dirt - dt * 0.2)
		if wetness < 1.0:
			wetness = minf(1.0, wetness + dt)
			refresh_skin()
		float_in_water(dt, deep)
	elif wetness > 0.0:
		wetness = maxf(0.0, wetness - dt * 0.05)
		if Engine.get_physics_frames() % 30 == 0:
			refresh_skin()


## По умолчанию — тонем: сначала держимся на плаву, потом вода заливает салон.
func float_in_water(dt: float, deep: float) -> void:
	flood = minf(1.0, flood + dt / 8.0)
	var k := clampf(deep / size.y, 0.0, 1.0)
	var buoy := lerpf(1.9, 0.62, smoothstep(0.0, 0.9, flood))
	apply_central_force(Vector3.UP * mass * 9.8 * buoy * k)
	apply_central_force(-linear_velocity * mass * 1.3 * k)
	apply_torque(-angular_velocity * mass * 2.0 * k)
	# нос (мотор) тяжелее — тонет носом вперёд
	apply_force(Vector3.DOWN * mass * 1.3 * flood * k, -global_basis.z * size.z * 0.35)
	if flood < 1.0 and randf() < dt * 4.0 and deep > 0.5:
		Fx.burst(get_parent(), global_position + Vector3.UP * size.y * 0.6, "bubbles")
	if not sunk and deep > size.y + 0.3 and flood > 0.6:
		sunk = true
		Snd.at("bubble", global_position, 0.0)
		if Game.world:
			Game.world.on_sunk(self)


# ---------- удары ----------
func _integrate_forces(s: PhysicsDirectBodyState3D) -> void:
	if _hit_cd > 0.0 or carrier != null:
		return
	var best := 0.0
	var at := Vector3.ZERO
	var who: Object = null
	for i in s.get_contact_count():
		var j := s.get_contact_impulse(i).length() / mass
		if j > best and not s.get_contact_collider_object(i) is CharacterBody3D:
			best = j
			at = s.get_contact_local_position(i)
			who = s.get_contact_collider_object(i)
	if best > 2.2:
		_hit_cd = 0.12
		_hit.call_deferred(at, best, who)


func _hit(at: Vector3, dv: float, who: Object) -> void:
	take_hit(to_local(at), dv, who as Node)


## local — точка удара, dv — на сколько м/с удар изменил скорость.
func take_hit(local: Vector3, dv: float, who: Node = null) -> void:
	var pw := dv / toughness
	var gp := to_global(local)
	if pw > 1.6:
		Snd.at("crash" if pw > 5.0 else "hit", gp, clampf(-12.0 + pw * 1.3, -12.0, 4.0), 0.9 if size.z > 6 else 1.05)
		Fx.burst(get_parent(), gp, "spark", clampf(pw / 9.0, 0.2, 1.4))
	if pw < 2.2:
		return
	add_dent(local, clampf(pw * 0.035, 0.06, 0.5))
	set_damage(damage + (pw - 1.5) * 3.2)
	crashed.emit(pw, who)
	if driver and driver.has_method("shake"):
		driver.shake(clampf(pw * 0.05, 0.1, 0.9))
	if Game.world:
		Game.world.on_crash(self, pw, who)


func add_dent(local: Vector3, k: float) -> void:
	local.x = clampf(local.x, -size.x * 0.5, size.x * 0.5)
	local.y = clampf(local.y, 0.15, size.y)
	local.z = clampf(local.z, -size.z * 0.5, size.z * 0.5)
	for i in dents.size():
		if Vector3(dents[i].x, dents[i].y, dents[i].z).distance_to(local) < 0.7:
			dents[i].w = minf(0.75, dents[i].w + k * 0.7)
			refresh_skin()
			return
	if dents.size() >= 6:
		var lo := 0
		for i in 6:
			if dents[i].w < dents[lo].w:
				lo = i
		dents.remove_at(lo)
	dents.append(Vector4(local.x, local.y, local.z, k))
	refresh_skin()


func set_damage(v: float) -> void:
	damage = clampf(v, 0.0, 100.0)
	if damage > 55.0 and _smoke == null:
		_smoke = Fx.smoke(self, Vector3(0, size.y * 0.55, -size.z * 0.36))
	if _smoke:
		_smoke.emitting = damage > 55.0 and not in_water
		_smoke.color = Color(0.45, 0.45, 0.46, 0.4) if damage < 80 else Color(0.06, 0.06, 0.07, 0.7)
	refresh_skin()


func repair(new_color: Color) -> void:
	dents.clear()
	flood = 0.0
	dirt = 0.0
	color = new_color
	set_damage(0.0)


func refresh_skin() -> void:
	if model.is_empty():
		return
	var inv: Transform3D = (model.root as Node3D).transform.affine_inverse()
	for m in meshes:
		if not is_instance_valid(m):
			continue
		m.set_instance_shader_parameter("paint", color)
		m.set_instance_shader_parameter("state", Vector4(damage / 100.0, dirt, wetness, _seed))
		for i in 6:
			var v := Vector4.ZERO
			if i < dents.size():
				var p := inv * Vector3(dents[i].x, dents[i].y, dents[i].z)
				v = Vector4(p.x, p.y, p.z, dents[i].w)
			m.set_instance_shader_parameter("d%d" % i, v)


func _on_body(b: Node) -> void:
	# сбиваем уличные предметы почти без потери скорости
	if b is Prop and not (b as Prop).loose:
		if (b as Prop).knock(_prev_v):
			linear_velocity = _prev_v * clampf(1.0 - b.mass / mass * 0.8, 0.5, 0.97)
			_hit_cd = 0.15
			if _prev_v.length() > 8.0 and b.mass > 50.0:
				take_hit(to_local(b.global_position + Vector3.UP * 0.5), minf(4.5, _prev_v.length() * 0.25), b)


func engine_sound(n: String, rate: float, vol: float, unit: float = 9.0) -> void:
	if _engine == null:
		_engine = Snd.loop(self, n, unit)
	if vol <= 0.01:
		if _engine.playing:
			_engine.stop()
		return
	if not _engine.playing:
		_engine.play(randf() * 0.5)
	_engine.pitch_scale = clampf(rate, 0.3, 3.0)
	_engine.volume_db = linear_to_db(vol)
