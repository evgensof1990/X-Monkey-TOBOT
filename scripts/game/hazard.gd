class_name LavaHazard
extends Node3D
## Огненные опасности третьего уровня.
## * geyser   — из трещины в полу бьёт столб лавы (сначала мигает красный круг-предупреждение);
## * fireball — огненный шар летит по дуге (его бросает лавовая обезьяна) и взрывается;
## * meteor   — раскалённый камень падает с неба (вызывает босс).
## Попадает только по героям. Перед каждой опасностью есть предупреждение, чтобы успеть отбежать.

var level: Node
var kind := "geyser"
var target := Vector3.ZERO
var start := Vector3.ZERO
var warn := 1.1
var flight := 1.0
var radius := 1.4
var dmg := 12.0
var t := 0.0
var _done := false
var _ball: MeshInstance3D
var _column: MeshInstance3D


static func spawn(lv: Node, k: String, at: Vector3, opts: Dictionary = {}) -> LavaHazard:
	var h := LavaHazard.new()
	h.level = lv
	h.kind = k
	h.target = Vector3(at.x, 0.0, at.z)
	h.start = opts.get("from", at + Vector3(0, 18, 0))
	h.warn = float(opts.get("warn", 1.1))
	h.flight = float(opts.get("flight", 1.0))
	h.radius = float(opts.get("radius", 1.4))
	h.dmg = float(opts.get("dmg", 12.0)) * float(Game.diff().enemy_dmg)
	h.process_mode = Node.PROCESS_MODE_PAUSABLE
	lv.add_child(h)
	h.global_position = h.target
	h._begin()
	return h


func _begin() -> void:
	match kind:
		"geyser":
			Fx.warn_circle(level, target, radius, warn)
			# трещина в полу начинает светиться
			Fx.particles(level, target + Vector3(0, 0.1, 0), Color("ff7a1a"), 6, 2.0, warn, 0.08, 2.0)
		"fireball", "meteor":
			Fx.warn_circle(level, target, radius, flight)
			_ball = MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.28 if kind == "fireball" else 0.6
			sm.height = sm.radius * 2.0
			_ball.mesh = sm
			_ball.material_override = Models.glow(Color("ff8a1a"), 5.0)
			add_child(_ball)
			_ball.global_position = start
			if kind == "meteor":
				var core := MeshInstance3D.new()
				var cm := SphereMesh.new()
				cm.radius = 0.45
				cm.height = 0.9
				core.mesh = cm
				core.material_override = Models.magma_mat(4.0, 3.0, Color("ff6a10"))
				_ball.add_child(core)
				core.position = Vector3(0, 0, 0)
				_ball.material_override = Models.glow(Color(1.0, 0.45, 0.1, 0.6), 3.0)


func _physics_process(dt: float) -> void:
	t += dt
	match kind:
		"geyser":
			if t >= warn and not _done:
				_done = true
				_erupt()
			if _column:
				var k := clampf((t - warn) / 0.8, 0.0, 1.0)
				var h := sin(k * PI) * 5.0
				_column.scale = Vector3(1.0 - k * 0.5, maxf(h, 0.01), 1.0 - k * 0.5)
				_column.position.y = h * 0.5
				if int(t * 30.0) % 2 == 0:
					Fx.particles(level, target + Vector3(0, h, 0), Color("ffb020"), 3, 4.0, 0.5, 0.1, -10.0)
			if t > warn + 0.9:
				queue_free()
		"fireball", "meteor":
			var k := clampf(t / flight, 0.0, 1.0)
			if not _done:
				var p := start.lerp(target, k)
				if kind == "fireball":
					p.y += sin(k * PI) * 3.0
				_ball.global_position = p
				_ball.rotate_x(dt * 6.0)
				if int(t * 40.0) % 2 == 0:
					Fx.particles(level, p, Color("ff7a1a") if kind == "fireball" else Color("ffb030"), 2, 1.5, 0.4, 0.1 if kind == "fireball" else 0.2, 2.0)
				if k >= 1.0:
					_done = true
					_ball.visible = false
					_impact()
			elif t > flight + 0.5:
				queue_free()


func _erupt() -> void:
	_column = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius * 0.45
	cm.bottom_radius = radius * 0.7
	cm.height = 1.0
	cm.radial_segments = 16
	_column.mesh = cm
	_column.material_override = Models.glow(Color("ff7a1a"), 5.0)
	add_child(_column)
	Fx.burst(level, target + Vector3(0, 0.3, 0), Color("ff9a2a"), radius * 1.2, 0.4)
	Fx.particles(level, target + Vector3(0, 0.5, 0), Color("ffb020"), 20, 9.0, 0.8, 0.14, -12.0)
	Sfx.play("boom", 0.1, -4.0)
	if level:
		level.shake(0.2)
	_hurt(Vector3(0, 13.0, 0))


func _impact() -> void:
	Fx.explosion(level, target + Vector3(0, 0.3, 0), radius * 1.1)
	Sfx.play("boom", 0.1, -2.0 if kind == "meteor" else -6.0)
	if level:
		level.shake(0.35 if kind == "meteor" else 0.15)
	_hurt(Vector3(0, 8.0, 0))


func _hurt(up: Vector3) -> void:
	if not level:
		return
	for h in level.heroes_in_radius(target, radius):
		if h.on_ground() or kind == "geyser":
			var dx: float = h.global_position.x - target.x
			h.take_hit(self, dmg, Vector3(sign(dx + 0.001) * 5.0, up.y, 0), true)
