class_name Shot
extends Node3D
## Снаряды оружия (раунды 6 и 7): заряд бластера, ракета, плазма, ледяной заряд,
## торпеда, гарпун, струя воды — и вражеские выстрелы (турели, дроны, бандиты).
## team 0 — летит во врагов, team 1 — в героев.
##
## Снаряд сам двигается и проверяет попадания. Чтобы игра не тормозила,
## сетки и материалы создаются один раз и потом используются всеми снарядами.

var level: Node
var kind := "bolt"
var team := 0
var vel := Vector3.ZERO
var dmg := 10.0
var life := 1.6
var radius := 0.5          # радиус попадания
var blast := 0.0           # радиус взрыва (ракета, плазма, торпеда)
var pierce := 0            # сколько врагов можно пробить насквозь (гарпун)
var freeze := 0.0          # заморозка, секунд
var homing := 0.0          # сила самонаведения (торпеда)
var col := Color.WHITE
var owner_n: Node = null
var water := false         # под водой: пузырьковый след
var _hit := {}
var _t := 0.0
var _trail_t := 0.0
var _target: Node3D = null

static var _meshes := {}
static var _mats := {}


static func _mesh(key: String) -> Mesh:
	if _meshes.has(key):
		return _meshes[key]
	var m: Mesh
	match key:
		"bolt":
			var c := CapsuleMesh.new()
			c.radius = 0.09
			c.height = 0.75
			m = c
		"ball":
			var s := SphereMesh.new()
			s.radius = 0.5
			s.height = 1.0
			s.radial_segments = 16
			s.rings = 8
			m = s
		"rocket":
			var c2 := CylinderMesh.new()
			c2.top_radius = 0.07
			c2.bottom_radius = 0.11
			c2.height = 0.6
			m = c2
		"harpoon":
			var c3 := CylinderMesh.new()
			c3.top_radius = 0.02
			c3.bottom_radius = 0.05
			c3.height = 1.1
			m = c3
	_meshes[key] = m
	return m


static func _mat(c: Color, energy: float = 3.5) -> Material:
	var key := c.to_html() + str(energy)
	if not _mats.has(key):
		_mats[key] = Models.glow(c, energy)
	return _mats[key]


## Выпустить снаряд. opts: kind, dmg, speed, life, blast, pierce, freeze, homing, col, team, owner, water.
static func fire(lv: Node, from: Vector3, dir: Vector3, opts: Dictionary) -> Shot:
	var s := Shot.new()
	s.level = lv
	s.kind = String(opts.get("kind", "bolt"))
	s.team = int(opts.get("team", 0))
	s.dmg = float(opts.get("dmg", 10.0))
	s.life = float(opts.get("life", 1.4))
	s.blast = float(opts.get("blast", 0.0))
	s.pierce = int(opts.get("pierce", 0))
	s.freeze = float(opts.get("freeze", 0.0))
	s.homing = float(opts.get("homing", 0.0))
	s.col = opts.get("col", Color.WHITE)
	s.owner_n = opts.get("owner", null)
	s.water = bool(opts.get("water", false))
	s.radius = float(opts.get("radius", 0.55))
	s.vel = dir.normalized() * float(opts.get("speed", 22.0))
	s.process_mode = Node.PROCESS_MODE_PAUSABLE
	lv.add_child(s)
	s.global_position = from
	s._build()
	return s


func _build() -> void:
	var mi := MeshInstance3D.new()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	match kind:
		"rocket", "torpedo":
			mi.mesh = _mesh("rocket")
			mi.material_override = Models.mat(Color("d8dce4") if kind == "rocket" else Color("ffd23a"), 0.7, 0.3)
			mi.rotation.x = -PI / 2
			var fl := MeshInstance3D.new()
			fl.mesh = _mesh("ball")
			fl.material_override = _mat(col, 5.0)
			fl.scale = Vector3(0.18, 0.18, 0.4)
			fl.position = Vector3(0, 0, -0.38)
			fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(fl)
		"plasma":
			mi.mesh = _mesh("ball")
			mi.material_override = _mat(col, 4.0)
			mi.scale = Vector3.ONE * 0.7
			var halo := MeshInstance3D.new()
			halo.mesh = _mesh("ball")
			halo.material_override = _mat(Color(col.r, col.g, col.b, 0.35), 2.0)
			halo.scale = Vector3.ONE * 1.3
			halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(halo)
		"harpoon":
			mi.mesh = _mesh("harpoon")
			mi.material_override = _mat(col, 3.0)
			mi.rotation.x = -PI / 2
		"water", "bubble_ball":
			mi.mesh = _mesh("ball")
			mi.material_override = _mat(col, 1.6)
			mi.scale = Vector3.ONE * (0.35 if kind == "water" else 0.45)
		"orb":
			mi.mesh = _mesh("ball")
			mi.material_override = _mat(col, 4.0)
			mi.scale = Vector3.ONE * 0.42
		_:
			mi.mesh = _mesh("bolt")
			mi.material_override = _mat(col, 4.0)
			mi.rotation.x = -PI / 2
			if freeze > 0.0:
				mi.scale = Vector3(1.6, 1.0, 1.6)
	_orient()


func _orient() -> void:
	if vel.length() > 0.01:
		var up := Vector3.UP if absf(vel.normalized().y) < 0.95 else Vector3.FORWARD
		look_at(global_position + vel, up)


func _physics_process(dt: float) -> void:
	_t += dt
	# стрелок мог погибнуть, пока снаряд летит
	if owner_n != null and not is_instance_valid(owner_n):
		owner_n = null
	life -= dt
	if life <= 0.0:
		if blast > 0.0:
			_explode()
		queue_free()
		return
	if homing > 0.0:
		_home(dt)
	if kind == "water":
		vel.y -= 9.0 * dt
		scale = Vector3.ONE * (1.0 + _t * 2.5)
	global_position += vel * dt
	_orient()
	_trail_t -= dt
	if _trail_t <= 0.0:
		_trail_t = 0.05
		if water and kind in ["torpedo", "harpoon", "rocket", "plasma"]:
			Fx.particles(level, global_position, Color(0.8, 0.95, 1.0, 0.6), 2, 1.0, 0.5, 0.06, 2.0)
		elif kind == "rocket":
			Fx.dust(level, global_position, 2, 0.12)
	if global_position.y < -0.2 and not water:
		_land()
		return
	if team == 0:
		_check_enemies()
	else:
		_check_heroes()


func _home(dt: float) -> void:
	if _target == null or not is_instance_valid(_target) or (_target is Fighter and (_target as Fighter).is_dead()):
		_target = null
		var best := 12.0
		for e in level.enemies:
			if not is_instance_valid(e) or e.is_dead():
				continue
			var d: Vector3 = e.chest() - global_position
			if d.length() < best and d.normalized().dot(vel.normalized()) > 0.2:
				best = d.length()
				_target = e
	if _target:
		var want: Vector3 = ((_target as Fighter).chest() - global_position).normalized() * vel.length()
		vel = vel.lerp(want, minf(1.0, homing * dt))


func _check_enemies() -> void:
	if level.has_method("shot_probe") and level.shot_probe(self):
		_spend()
		return
	for e in level.enemies:
		if not is_instance_valid(e) or e.is_dead() or _hit.has(e):
			continue
		var r: float = radius + 0.55 * e.size
		var c: Vector3 = e.chest()
		if e.has_method("hit_center"):
			c = e.hit_center(global_position)
			r = radius + float(e.hit_radius())
		if c.distance_to(global_position) < r:
			_hit[e] = true
			_hit_enemy(e)
			if pierce > 0:
				pierce -= 1
				continue
			_spend()
			return


func _hit_enemy(e: Fighter) -> void:
	if blast > 0.0:
		return   # урон нанесёт взрыв
	var knock := Vector3(vel.x, 0, vel.z).normalized() * (6.0 if dmg > 15.0 else 2.5)
	knock.y = 4.0 if dmg > 15.0 else 0.0
	if e.has_method("shot_hit"):
		e.shot_hit(self, global_position, dmg)
	else:
		e.take_hit(owner_n, dmg, knock, dmg > 15.0, 0.3)
	Fx.spark(level, global_position, col.lerp(Color.WHITE, 0.4), 0.7)
	if freeze > 0.0 and is_instance_valid(e) and not e.is_dead() and not e.is_boss():
		IceHazard.freeze(level, e, 0.0, freeze)
	if owner_n and owner_n.has_method("add_super"):
		owner_n.add_super(2.0)
		owner_n.score += 10


func _check_heroes() -> void:
	for h in level._targets():
		if _hit.has(h):
			continue
		var big: float = 0.0 if h != level.giant else 1.0
		if (h as Fighter).chest().distance_to(global_position) < radius + 0.6 + big:
			_hit[h] = true
			if blast > 0.0:
				_explode()
			else:
				h.take_hit(owner_n if is_instance_valid(owner_n) else null, dmg * float(Game.diff().enemy_dmg), Vector3(vel.x, 0, vel.z).normalized() * 3.0, false, 0.3)
				if freeze > 0.0 and h is Hero:
					IceHazard.freeze(level, h, 0.0, freeze)
				Fx.spark(level, global_position, col, 0.6)
			queue_free()
			return


## Снаряд израсходован: взрыв (если есть) и исчезновение.
func _spend() -> void:
	if blast > 0.0:
		_explode()
	queue_free()


func _land() -> void:
	if blast > 0.0:
		_explode()
	elif kind == "water":
		Fx.particles(level, Vector3(global_position.x, 0.1, global_position.z), Color(0.6, 0.85, 1.0), 4, 2.0, 0.3, 0.07)
	queue_free()


func _explode() -> void:
	var p := global_position
	if water:
		Fx.burst(level, p, col, blast * 0.8, 0.35)
		Fx.particles(level, p, Color(0.85, 0.95, 1.0), 18, 5.0, 0.7, 0.1, 4.0)
		Fx.ring(level, p, col, blast, 0.4, true)
	elif kind == "plasma":
		Fx.burst(level, p, col, blast, 0.4)
		Fx.ring(level, Vector3(p.x, 0.05, p.z), col, blast * 1.2, 0.4)
		Fx.particles(level, p, col, 20, 7.0, 0.5, 0.1)
	else:
		Fx.explosion(level, p, blast * 0.9, p.y < 1.5)
	Sfx.play("boom", 0.15, -4.0 if blast < 2.5 else 0.0)
	if level.has_method("shake"):
		level.shake(0.15 + blast * 0.05)
	if team == 0:
		if level.has_method("blast_probe"):
			level.blast_probe(p, blast, self)
		for e in level.enemies.duplicate():
			if not is_instance_valid(e) or e.is_dead():
				continue
			var c: Vector3 = e.chest()
			var r: float = blast + 0.4 * e.size
			if e.has_method("hit_center"):
				c = e.hit_center(p)
				r = blast + float(e.hit_radius())
			if c.distance_to(p) < r:
				var away: Vector3 = (e.global_position - p)
				away.y = 0
				var kn := away.normalized() * 8.0 + Vector3(0, 7.0, 0)
				if e.has_method("shot_hit"):
					e.shot_hit(self, p, dmg)
				else:
					e.take_hit(owner_n, dmg, kn, true)
		if owner_n and owner_n.has_method("add_super"):
			owner_n.add_super(3.0)
	else:
		for h in level.heroes_in_radius(p, blast):
			h.take_hit(owner_n, dmg * float(Game.diff().enemy_dmg), Vector3(signf(h.global_position.x - p.x + 0.01) * 6.0, 6.0, 0), true)
