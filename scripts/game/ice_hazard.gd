class_name IceHazard
extends Node3D
## Ледяные опасности пятого уровня (Антарктида).
## * icicle  — с неба падает ледяная глыба-сосулька (перед ней синий круг-предупреждение);
## * iceball — ледяной шар летит по дуге (его бросает ледяная обезьяна), попадание замораживает героя;
## * spike   — из льда вырастает острый ледяной шип (их ставит босс рядами и йети вокруг себя);
## * prison  — под героем светится круг, и если не убежать, героя на две секунды вмораживает в глыбу.
## Попадает только по героям. Перед каждой опасностью есть предупреждение, чтобы успеть отбежать.

const ICE := Color("9ee8ff")

var level: Node
var kind := "icicle"
var target := Vector3.ZERO
var start := Vector3.ZERO
var warn := 1.0
var flight := 1.0
var radius := 1.3
var dmg := 12.0
var t := 0.0
var _done := false
var _ball: Node3D
var _spike: Node3D

static var _ice_mat: StandardMaterial3D
static var _block_mat: StandardMaterial3D


static func spawn(lv: Node, k: String, at: Vector3, opts: Dictionary = {}) -> IceHazard:
	var h := IceHazard.new()
	h.level = lv
	h.kind = k
	h.target = Vector3(at.x, 0.0, at.z)
	h.start = opts.get("from", at + Vector3(randf_range(-2.0, 2.0), 16, -3.0))
	h.warn = float(opts.get("warn", 0.9 if k == "spike" else 1.6))
	h.flight = float(opts.get("flight", 1.1))
	h.radius = float(opts.get("radius", 1.3))
	h.dmg = float(opts.get("dmg", 12.0)) * float(Game.diff().enemy_dmg)
	h._decor_only = bool(opts.get("decor", false))
	h.process_mode = Node.PROCESS_MODE_PAUSABLE
	lv.add_child(h)
	h.global_position = h.target
	h._begin()
	return h


## Кольцо ледяных шипов вокруг точки (удар йети, «ледниковый разлом» босса).
static func spike_ring(lv: Node, at: Vector3, r: float, n: int) -> void:
	for i in n:
		var a := TAU * i / n + randf() * 0.3
		var p := at + Vector3(cos(a) * r, 0, sin(a) * r * 0.8)
		if absf(p.z) > Stage.PLAY_Z:
			continue
		spawn(lv, "spike", p, {"warn": 0.05, "radius": 0.6, "dmg": 0.0, "decor": true})


var _decor_only := false


## Полупрозрачный голубой лёд.
static func ice_mat() -> StandardMaterial3D:
	if _ice_mat == null:
		_ice_mat = StandardMaterial3D.new()
		_ice_mat.albedo_color = Color(0.72, 0.9, 1.0, 0.82)
		_ice_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ice_mat.metallic = 0.1
		_ice_mat.roughness = 0.08
		_ice_mat.rim_enabled = true
		_ice_mat.rim = 0.8
		_ice_mat.emission_enabled = true
		_ice_mat.emission = Color("4aa8ff")
		_ice_mat.emission_energy_multiplier = 0.35
	return _ice_mat


static func block_mat() -> StandardMaterial3D:
	if _block_mat == null:
		_block_mat = ice_mat().duplicate()
		_block_mat.albedo_color = Color(0.7, 0.9, 1.0, 0.45)
		_block_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _block_mat


## Вморозить бойца в ледяную глыбу на dur секунд (он не может двигаться).
static func freeze(lv: Node, f: Fighter, dmg_v: float, dur: float) -> void:
	if not is_instance_valid(f) or f.is_dead():
		return
	if not f.take_hit(null, dmg_v, Vector3.ZERO, false, dur):
		return
	if f.has_node("IceBlock"):
		return
	var b := Node3D.new()
	b.name = "IceBlock"
	f.add_child(b)
	var s := f.size
	var m := Models.box(b, Vector3(1.3, 2.3, 1.2) * s, Vector3(0, 1.15 * s, 0), block_mat(), Vector3(0.0, 0.3, 0.05), 0.12)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 4:
		var c := Models.box(b, Vector3(0.35, 0.6, 0.3) * s, Vector3(randf_range(-0.6, 0.6) * s, randf_range(0.2, 2.1) * s, 0.55 * s), ice_mat(), Vector3(randf(), randf(), randf()), 0.05)
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Fx.particles(lv, f.chest(), Color("dff6ff"), 14, 5.0, 0.5, 0.1)
	Fx.text(lv, f.chest() + Vector3(0, 1.4, 0), "ЗАМОРОЖЕН!", Color("9ee8ff"), 64, 0.9)
	Sfx.play("hit", 0.1, -2.0)
	b.scale = Vector3(0.6, 0.2, 0.6)
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector3.ONE, 0.12)
	tw.tween_interval(maxf(0.1, dur - 0.3))
	tw.tween_callback(func():
		if is_instance_valid(lv) and is_instance_valid(f):
			Fx.particles(lv, f.chest(), Color("dff6ff"), 16, 6.0, 0.5, 0.12)
			Sfx.play("whoosh", 0.2, -6.0))
	tw.tween_callback(b.queue_free)


func _begin() -> void:
	match kind:
		"icicle":
			Fx.warn_circle(level, target, radius, flight)
			_ball = Node3D.new()
			add_child(_ball)
			Models.cyl(_ball, 0.02, 1.8, Vector3(0, 0.9, 0), ice_mat(), Vector3.ZERO, 0.45)
			Models.box(_ball, Vector3(0.7, 0.4, 0.7), Vector3(0, 1.8, 0), ice_mat(), Vector3(0, 0.5, 0), 0.1)
			_ball.global_position = start
		"iceball":
			Fx.warn_circle(level, target, radius, flight)
			_ball = Node3D.new()
			add_child(_ball)
			Models.sph(_ball, 0.3, Vector3.ZERO, ice_mat())
			Models.sph(_ball, 0.42, Vector3.ZERO, Models.glow(Color(0.5, 0.85, 1.0, 0.35), 1.8))
			_ball.global_position = start
		"spike", "prison":
			if not _decor_only:
				Fx.warn_circle(level, target, radius, warn)
			Fx.particles(level, target + Vector3(0, 0.1, 0), Color("dff6ff"), 5, 2.0, warn, 0.07, 2.0)


func _physics_process(dt: float) -> void:
	t += dt
	match kind:
		"icicle", "iceball":
			var k := clampf(t / flight, 0.0, 1.0)
			if not _done:
				var p := start.lerp(target, k * k if kind == "icicle" else k)
				if kind == "iceball":
					p.y += sin(k * PI) * 3.0
					_ball.rotate_x(dt * 8.0)
				_ball.global_position = p
				if int(t * 40.0) % 2 == 0:
					Fx.particles(level, p, Color("cfefff"), 2, 1.2, 0.35, 0.08, 1.0)
				if k >= 1.0:
					_done = true
					_impact()
			elif t > flight + 1.6:
				queue_free()
			elif kind == "icicle" and t > flight + 1.2:
				_ball.scale = _ball.scale.move_toward(Vector3.ZERO, dt * 3.0)
		"spike", "prison":
			if t >= warn and not _done:
				_done = true
				_erupt()
			if _spike:
				var k := clampf((t - warn) / 0.12, 0.0, 1.0)
				var out := clampf((t - warn - 0.9) / 0.35, 0.0, 1.0)
				_spike.scale = Vector3.ONE * maxf(0.01, k * (1.0 - out))
			if t > warn + 1.3:
				queue_free()


func _impact() -> void:
	Sfx.play("boom", 0.1, -6.0 if kind == "iceball" else -3.0)
	Fx.burst(level, target + Vector3(0, 0.3, 0), ICE, radius * 1.1, 0.35)
	Fx.particles(level, target + Vector3(0, 0.4, 0), Color("e8f8ff"), 16, 6.0, 0.6, 0.12)
	if kind == "iceball":
		_ball.visible = false
		for h in level.heroes_in_radius(target, radius):
			if h.on_ground():
				IceHazard.freeze(level, h, dmg * 0.7, 1.1)
	else:
		level.shake(0.25)
		# глыба втыкается в снег и остаётся торчать
		_ball.global_position = target + Vector3(0, -0.5, 0)
		_ball.rotation = Vector3(randf_range(-0.2, 0.2), randf(), randf_range(-0.2, 0.2))
		for h in level.heroes_in_radius(target, radius):
			if h.on_ground():
				h.take_hit(self, dmg, Vector3(sign(h.global_position.x - target.x + 0.001) * 5.0, 8.0, 0), true)


func _erupt() -> void:
	_spike = Node3D.new()
	add_child(_spike)
	if kind == "prison":
		Fx.ring(level, target + Vector3(0, 0.05, 0), ICE, radius * 1.2, 0.4)
		Sfx.play("boom", 0.1, -5.0)
		for h in level.heroes_in_radius(target, radius):
			IceHazard.freeze(level, h, dmg, 2.0)
		return
	var hgt := snappedf(randf_range(1.3, 1.9) * (1.0 if not _decor_only else 0.8), 0.1)
	var br := snappedf(radius * 0.5, 0.05)
	var c := Models.cyl(_spike, br, hgt, Vector3(0, hgt * 0.5, 0), ice_mat(), Vector3(randf_range(-0.25, 0.25), 0, randf_range(-0.25, 0.25)), 0.02)
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 2:
		var s2 := Models.cyl(_spike, br * 0.5, snappedf(hgt * 0.55, 0.1), Vector3((i * 2 - 1) * radius * 0.35, hgt * 0.25, 0.1), ice_mat(), Vector3(0, 0, (i * 2 - 1) * -0.5), 0.02)
		s2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Fx.particles(level, target + Vector3(0, 0.4, 0), Color("e8f8ff"), 8, 5.0, 0.4, 0.1)
	if _decor_only:
		return
	Sfx.play("hit", 0.15, -8.0)
	for h in level.heroes_in_radius(target, radius):
		if h.on_ground():
			h.take_hit(self, dmg, Vector3(sign(h.global_position.x - target.x + 0.001) * 4.0, 11.0, 0), true)
