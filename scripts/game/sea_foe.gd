class_name SeaFoe
extends Monkey
## Морские враги (раунд 7 «Подводный мир»). Вид сбоку, все плавают в плоскости z = 0.
## Перед каждой атакой враг ПРЕДУПРЕЖДАЕТ: мигает, над ним «!», звучит сигнал.
##   shark  — акула: кружит, затем разгоняется рывком на тобота.
##   moray  — мурена: сидит в норе в скале и выскакивает, если подплыть близко.
##   ray    — электрический скат: скользит волной и бьёт кольцом тока.
##   jelly  — медуза: медленно дрейфует, жжётся при касании.
##   crab   — робо-краб: ходит по дну и стреляет пузырями.
##   mine   — морская мина на цепи: мигает и взрывается рядом с тоботом (её можно подстрелить издалека).
##   piranha — пиранья из стаи босса: маленькая и быстрая.
## Побеждённые рыбы не умирают: у них кружится голова, и они уплывают прочь.
## Робо-краб рассыпается на детали, мина просто лопается.

const STATS := {
	"shark": {"hp": 70.0, "size": 1.3, "points": 400, "dmg": 12.0},
	"moray": {"hp": 45.0, "size": 1.0, "points": 300, "dmg": 10.0},
	"ray": {"hp": 55.0, "size": 1.2, "points": 350, "dmg": 10.0},
	"jelly": {"hp": 20.0, "size": 0.9, "points": 150, "dmg": 6.0},
	"crab": {"hp": 60.0, "size": 1.1, "points": 350, "dmg": 9.0},
	"mine": {"hp": 8.0, "size": 0.9, "points": 50, "dmg": 18.0},
	"piranha": {"hp": 12.0, "size": 0.55, "points": 80, "dmg": 5.0},
	"rover": {"hp": 80.0, "size": 1.0, "points": 450, "dmg": 8.0},
}

var home := Vector3.ZERO
var act := ""
var act_t := 0.0
var cd := 2.0
var dir := Vector3(1, 0, 0)
var touch_cd := 0.0
var harmless := false
var _warn: Label3D
var _glow_mat: StandardMaterial3D
var _tail: Node3D
var _legs: Array = []
var _fins: Array = []
var _bell: Node3D
var _tent: Array = []
var _chain: MeshInstance3D
var _away_t := -1.0
var _model_glb: Node3D = null
const GLB := {
	"shark": "res://assets/models/sea/shark.glb",
	"moray": "res://assets/models/sea/moray.glb",
	"ray": "res://assets/models/sea/ray.glb",
	"crab": "res://assets/models/sea/crab.glb",
	"piranha": "res://assets/models/sea/piranha.glb",
}
var rover := {}


func setup(k: String) -> void:
	super.setup("small")
	kind = k
	var st: Dictionary = STATS[k]
	var d := Game.diff()
	max_hp = float(st.hp) * float(d.enemy_hp)
	hp = max_hp
	size = float(st.size)
	points = int(st.points)
	dmg = float(st.dmg) * float(d.enemy_dmg)
	heavy = true
	flying = true
	dodge_chance = 0.0
	leap_chance = 0.0
	cd = randf_range(1.5, 3.0)


func _ready() -> void:
	super._ready()
	home = position
	if shadow:
		shadow.visible = false
	_warn = Label3D.new()
	_warn.text = "!"
	_warn.font = UiKit.title_font()
	_warn.font_size = 140
	_warn.pixel_size = 0.01
	_warn.modulate = Color("ff4a4a")
	_warn.outline_size = 20
	_warn.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_warn.no_depth_test = true
	_warn.position = Vector3(0, 1.6 * size + 0.4, 0)
	_warn.visible = false
	add_child(_warn)


func is_boss() -> bool:
	return false


func hit_center(_p: Vector3) -> Vector3:
	return chest()


func hit_radius() -> float:
	return {"shark": 1.0, "moray": 0.6, "ray": 0.9, "jelly": 0.6, "crab": 0.7, "rover": 0.9, "mine": 0.6, "piranha": 0.35}.get(kind, 0.6)


func chest() -> Vector3:
	if kind == "crab":
		return global_position + Vector3(0, 0.5, 0)
	if kind == "rover":
		return global_position + Vector3(0, 1.0, 0)
	return global_position


# ------------------------------------------------------------------ МОДЕЛИ

func _build(inner: Node3D) -> Dictionary:
	# готовые модели (assets/models/sea, авторы — в CREDITS.md); если файла нет — рисуем сами
	if kind in GLB and ResourceLoader.exists(GLB[kind]):
		_model_glb = Models.glb(inner, GLB[kind], 1.0 if kind != "piranha" else 1.6)
		match kind:
			"shark":
				_glow_mat = Models.glow(Color("ff3a3a"), 0.0)
			"ray":
				_glow_mat = Models.glow(Color("6ad8ff"), 1.0)
				for i in 5:
					Models.sph(_model_glb, 0.07, Vector3(-0.35 + i * 0.15, 0.12, 0.35 * sin(i * 1.3)), _glow_mat)
			"crab":
				# красные глаза-огоньки и пушка остаются игровыми подсказками
				_glow_mat = Models.glow(Color("ff3a3a"), 3.0)
		return {}
	match kind:
		"rover":
			rover = RoverModel.build(inner, Color("2a7a8a"), true)
		"shark":
			_fish(inner, Color("6a7e92"), Color("e8eef2"), Vector3(2.6, 0.8, 0.8), true)
		"piranha":
			_fish(inner, Color("6a5a8a"), Color("ff6a4a"), Vector3(0.9, 0.55, 0.35), false)
		"moray":
			var m := Models.mat(Color("5a7a3a"), 0.1, 0.6)
			_tail = Models.pivot(inner, Vector3.ZERO, "body")
			for i in 6:
				var s := Models.sph(_tail, 0.32 - i * 0.03, Vector3(-i * 0.45, 0, 0), m, Vector3(1.4, 1, 1))
				s.name = "seg%d" % i
			Models.sph(_tail, 0.34, Vector3(0.35, 0.05, 0), m, Vector3(1.3, 0.9, 0.9))
			Models.sph(_tail, 0.07, Vector3(0.55, 0.22, 0.2), Models.glow(Color("ffe14a"), 2.0))
			Models.sph(_tail, 0.07, Vector3(0.55, 0.22, -0.2), Models.glow(Color("ffe14a"), 2.0))
			Models.box(_tail, Vector3(0.4, 0.05, 0.3), Vector3(0.55, -0.15, 0), Models.mat(Color("d84a4a"), 0.0, 0.7))
		"ray":
			var m2 := Models.mat(Color("3a4a6a"), 0.2, 0.5)
			Models.sph(inner, 0.9, Vector3.ZERO, m2, Vector3(1.0, 0.18, 1.3))
			for s in [-1.0, 1.0]:
				var fin := Models.pivot(inner, Vector3(0, 0, 0.6 * s))
				Models.sph(fin, 0.6, Vector3(0, 0, 0.4 * s), m2, Vector3(0.9, 0.12, 1.0))
				_fins.append(fin)
			_tail = Models.pivot(inner, Vector3(-0.85, 0, 0), "tail")
			Models.cyl(_tail, 0.05, 1.4, Vector3(-0.7, 0, 0), m2, Vector3(0, 0, PI / 2))
			_glow_mat = Models.glow(Color("6ad8ff"), 1.0)
			for i in 5:
				Models.sph(inner, 0.08, Vector3(-0.3 + i * 0.15, 0.17, 0.4 * sin(i * 1.3)), _glow_mat)
			Models.sph(inner, 0.08, Vector3(0.6, 0.15, 0.25), Models.glow(Color("ffffff"), 1.5))
			Models.sph(inner, 0.08, Vector3(0.6, 0.15, -0.25), Models.glow(Color("ffffff"), 1.5))
		"jelly":
			# полупрозрачная медуза: «дышащий» купол, светящиеся лепестки, колышущиеся щупальца
			var cols := [Color("ff7ad0"), Color("a08aff"), Color("6ae0ff"), Color("ffa86a")]
			var jc: Color = cols[absi(int(position.x * 7.0 + position.y)) % cols.size()]
			var j := SeaArt.jelly(inner, jc)
			_bell = j.bell
		"crab":
			var shell := Models.mat(Color("d8542a"), 0.6, 0.35)
			var steel := Models.mat(Color("6a6e78"), 0.85, 0.3)
			Models.sph(inner, 0.6, Vector3(0, 0.55, 0), shell, Vector3(1.3, 0.6, 1.0))
			Models.box(inner, Vector3(0.7, 0.12, 0.6), Vector3(0, 0.85, 0), steel)
			for s in [-1.0, 1.0]:
				Models.cyl(inner, 0.04, 0.35, Vector3(0.35, 0.95, 0.18 * s), steel)
				Models.sph(inner, 0.09, Vector3(0.35, 1.15, 0.18 * s), Models.glow(Color("ff3a3a"), 3.0))
				for i in 3:
					var leg := Models.pivot(inner, Vector3(-0.35 + i * 0.35, 0.45, 0.5 * s))
					Models.cyl(leg, 0.05, 0.6, Vector3(0, -0.15, 0.2 * s), steel, Vector3(0.6 * s, 0, 0))
					_legs.append(leg)
				var claw := Models.pivot(inner, Vector3(0.75, 0.6, 0.45 * s))
				Models.sph(claw, 0.22, Vector3(0.2, 0, 0), shell, Vector3(1.4, 0.7, 0.8))
				Models.box(claw, Vector3(0.3, 0.08, 0.12), Vector3(0.45, 0.08, 0), steel)
				_fins.append(claw)
			# пушка-пузырёмёт на спине
			Models.cyl(inner, 0.1, 0.6, Vector3(0.25, 1.0, 0), steel, Vector3(0, 0, -1.2))
		"mine":
			var dark := Models.mat(Color("2a2e36"), 0.8, 0.4)
			Models.sph(inner, 0.55, Vector3.ZERO, dark)
			for i in 8:
				var a := i * TAU / 8.0
				var p := Vector3(cos(a) * 0.55, sin(a) * 0.55, 0)
				Models.cyl(inner, 0.06, 0.3, p, dark, Vector3(0, 0, a - PI / 2))
			for s in [-1.0, 1.0]:
				Models.cyl(inner, 0.06, 0.3, Vector3(0, 0, 0.55 * s), dark, Vector3(PI / 2, 0, 0))
			_glow_mat = Models.glow(Color("ff3a3a"), 1.0)
			Models.sph(inner, 0.12, Vector3(0, 0.45, 0.3), _glow_mat)
			_chain = Models.cyl(inner, 0.03, 1.0, Vector3(0, -0.5, 0), Models.mat(Color("5a5e68"), 0.8, 0.4))
	return {}


func _fish(inner: Node3D, back: Color, belly: Color, sz: Vector3, shark: bool) -> void:
	var m := Models.mat(back, 0.15, 0.45)
	var b := Models.mat(belly, 0.05, 0.6)
	Models.sph(inner, 0.5, Vector3.ZERO, m, sz)
	Models.sph(inner, 0.48, Vector3(0.05, -0.1, 0), b, Vector3(sz.x * 0.9, sz.y * 0.75, sz.z * 0.92))
	# хвост
	_tail = Models.pivot(inner, Vector3(-sz.x * 0.45, 0, 0), "tail")
	Models.box(_tail, Vector3(0.1, sz.y * 0.9, 0.05), Vector3(-0.15, sz.y * 0.25, 0), m, Vector3(0, 0, -0.6))
	Models.box(_tail, Vector3(0.1, sz.y * 0.7, 0.05), Vector3(-0.15, -sz.y * 0.2, 0), m, Vector3(0, 0, 0.6))
	# плавники
	Models.box(inner, Vector3(0.35 * sz.y, 0.5 * sz.y, 0.05), Vector3(0, sz.y * 0.5, 0), m, Vector3(0, 0, -0.5))
	for s in [-1.0, 1.0]:
		var fin := Models.pivot(inner, Vector3(sz.x * 0.12, -sz.y * 0.2, sz.z * 0.4 * s))
		Models.box(fin, Vector3(0.35, 0.05, 0.25 * sz.z), Vector3(-0.1, 0, 0.1 * s), m, Vector3(0.4 * s, 0, 0))
		_fins.append(fin)
		# глаза
		Models.sph(inner, 0.07 * sz.y * 2.0, Vector3(sz.x * 0.36, sz.y * 0.12, sz.z * 0.3 * s), Models.mat(Color("101010"), 0.0, 0.2))
	if shark:
		# улыбка с зубками — мультяшная, не страшная
		for i in 5:
			Models.box(inner, Vector3(0.06, 0.1, 0.05), Vector3(sz.x * 0.38 - i * 0.07, -sz.y * 0.2, sz.z * 0.34), Models.mat(Color.WHITE, 0.0, 0.3), Vector3(0, 0, 0.3))
		_glow_mat = Models.glow(Color("ff3a3a"), 0.0)
	else:
		Models.box(inner, Vector3(0.12, 0.08, 0.1), Vector3(sz.x * 0.45, -0.05, 0), Models.mat(Color.WHITE, 0.0, 0.3))


# ------------------------------------------------------------------ ПОВЕДЕНИЕ

func take_hit(attacker: Node, d: float, knock: Vector3, _launch: bool, _stun: float = 0.3) -> bool:
	if hp <= 0.0 or invuln > 0.0 or _away_t >= 0.0:
		return false
	hp -= d
	flash_t = 0.1
	if kind not in ["mine", "crab", "rover"]:
		vel += knock.normalized() * minf(knock.length(), 8.0) * (0.3 if kind == "shark" else 0.6)
	if act == "dash":
		act = ""
		vel *= 0.3
	if hp <= 0.0:
		hp = 0.0
		_defeated(attacker)
	return true


func _defeated(_by: Node) -> void:
	_drop_token()
	_warn.visible = false
	match kind:
		"mine":
			_explode()
			return
		"crab", "rover":
			set_state(S.DEAD)
			Fx.explosion(level, chest(), 1.4, false)
			Fx.debris(level, chest(), Color("d8542a"), 12, 0.9)
			Sfx.play("boom", 0.1, -3.0)
			level.on_enemy_died(self)
			visible = false
			get_tree().create_timer(0.1, false).timeout.connect(queue_free)
		_:
			# у рыбы кружится голова — она уплывает прочь
			set_state(S.DEAD)
			_away_t = 0.0
			Fx.text(level, global_position + Vector3(0, 1.4, 0), "★ ★ ★", Color("ffe14a"), 52, 1.0)
			Fx.particles(level, global_position, Color(0.85, 0.97, 1.0), 10, 3.0, 0.5, 0.08, 2.0)
			Sfx.play("bubble", 0.2)
			level.on_enemy_died(self)


func _explode() -> void:
	set_state(S.DEAD)
	Fx.explosion(level, global_position, 2.2, false)
	Fx.particles(level, global_position, Color(0.85, 0.97, 1.0), 16, 5.0, 0.6, 0.1, 2.0)
	Sfx.play("boom", 0.1)
	level.shake(0.3)
	for h in level._targets():
		if (h as Node3D).global_position.distance_to(global_position) < 3.0:
			(h as Fighter).take_hit(self, dmg, ((h as Node3D).global_position - global_position).normalized() * 8.0, false)
	level.on_enemy_died(self)
	visible = false
	get_tree().create_timer(0.1, false).timeout.connect(queue_free)


func _warn_on(on: bool) -> void:
	_warn.visible = on and int(anim_t * 8.0) % 2 == 0
	if on and act_t < 0.05:
		Sfx.play("alarm", 0.0, -10.0)


func _tick(dt: float) -> void:
	touch_cd -= dt
	if _away_t >= 0.0:
		_away_t += dt
		var away := Vector3(signf(global_position.x - level.cam_x + 0.01), 0.6, 0)
		vel = vel.move_toward(away * 9.0, dt * 10.0)
		model.rotation.z = sin(_away_t * 10.0) * 0.4
		if _away_t > 2.5:
			queue_free()
		return
	if state == S.DEAD:
		return
	act_t += dt
	cd -= dt
	var tgt: Fighter = level.nearest_hero(self)
	var to := Vector3.ZERO
	var dist := 99.0
	if tgt:
		to = tgt.chest() - chest()
		to.z = 0.0
		dist = to.length()
	match kind:
		"shark":
			_shark(dt, tgt, to, dist)
		"piranha":
			if tgt:
				vel = vel.move_toward(to.normalized() * 6.5 + Vector3(0, sin(anim_t * 5.0 + phase) * 1.5, 0), dt * 9.0)
		"moray":
			_moray(dt, tgt, to, dist)
		"ray":
			_ray(dt, tgt, to, dist)
		"jelly":
			vel = Vector3(sin(anim_t * 0.5 + phase) * 0.6, sin(anim_t * 1.4 + phase) * 0.9, 0)
			if tgt and dist < 6.0:
				vel += to.normalized() * 0.5
		"crab", "rover":
			_crab(dt, tgt, to, dist)
		"mine":
			vel = Vector3(0, sin(anim_t * 1.2 + phase) * 0.25, 0)
			if act == "" and tgt and dist < 2.4:
				act = "fuse"
				act_t = 0.0
				Sfx.play("alarm", 0.0, -4.0)
			if act == "fuse":
				_glow_mat.emission_energy_multiplier = 6.0 if int(act_t * 10.0) % 2 == 0 else 0.5
				_warn_on(true)
				if act_t > 0.8:
					hp = 0.0
					_explode()
					return
			else:
				_glow_mat.emission_energy_multiplier = 1.0 + sin(anim_t * 4.0)
	# касание: жжётся / кусается
	if tgt and touch_cd <= 0.0 and kind in ["jelly", "piranha", "shark", "ray"]:
		var r := hit_radius() + 0.6
		if dist < r:
			touch_cd = 0.9
			var k := 1.0 if kind != "shark" or act == "dash" else 0.6
			tgt.take_hit(self, dmg * k, to.normalized() * 6.0, false)
			if kind == "jelly":
				Fx.spark(level, tgt.chest(), Color("ff8ad8"), 0.8)


func _shark(dt: float, tgt: Fighter, to: Vector3, dist: float) -> void:
	match act:
		"":
			# кружит вокруг своей точки, а заметив тобота — плывёт к нему
			var want := Vector3(sin(anim_t * 0.6 + phase) * 4.0, cos(anim_t * 0.9 + phase) * 1.2, 0) + home - global_position
			if tgt and dist < 12.0:
				want = to + Vector3(-signf(to.x) * 4.0, 0.5, 0)
			vel = vel.move_toward(want.limit_length(3.5), dt * 5.0)
			if tgt and dist < 10.0 and cd <= 0.0:
				act = "aim"
				act_t = 0.0
				dir = to.normalized()
		"aim":
			# предупреждение: глаза краснеют, акула пятится
			vel = vel.move_toward(-dir * 1.5, dt * 8.0)
			if tgt:
				dir = dir.lerp(to.normalized(), dt * 2.0).normalized()
			_glow_mat.emission_energy_multiplier = 4.0
			_warn_on(true)
			if act_t > 0.75:
				act = "dash"
				act_t = 0.0
				Sfx.play("whoosh", 0.0)
		"dash":
			_warn_on(false)
			vel = dir * 13.0
			if act_t > 0.8:
				act = ""
				cd = randf_range(2.0, 3.5)
				_glow_mat.emission_energy_multiplier = 0.0
	if act != "aim":
		_warn.visible = false


func _moray(dt: float, tgt: Fighter, to: Vector3, dist: float) -> void:
	var out_k := 0.0
	match act:
		"":
			vel = (home - global_position) * 4.0
			if tgt and dist < 4.2 and cd <= 0.0:
				act = "warn"
				act_t = 0.0
				dir = Vector3(signf(to.x), clampf(to.y * 0.3, -0.5, 0.5), 0).normalized()
		"warn":
			_warn_on(true)
			vel = Vector3.ZERO
			if act_t > 0.5:
				act = "bite"
				act_t = 0.0
				Sfx.play("whoosh", 0.1)
		"bite":
			_warn.visible = false
			out_k = sin(clampf(act_t / 0.6, 0.0, 1.0) * PI)
			global_position = home + dir * out_k * 2.6
			vel = Vector3.ZERO
			if tgt and act_t > 0.15 and act_t < 0.45 and touch_cd <= 0.0 and tgt.chest().distance_to(global_position) < 1.2:
				touch_cd = 1.0
				tgt.take_hit(self, dmg, dir * 7.0, false)
			if act_t > 0.6:
				act = ""
				cd = randf_range(1.2, 2.0)
	if act != "warn":
		_warn.visible = false


func _ray(dt: float, tgt: Fighter, to: Vector3, dist: float) -> void:
	match act:
		"":
			var want := home + Vector3(sin(anim_t * 0.4 + phase) * 5.0, sin(anim_t * 1.1 + phase) * 1.0, 0) - global_position
			if tgt and dist < 9.0:
				want = to * 0.4
			vel = vel.move_toward(want.limit_length(2.5), dt * 4.0)
			_glow_mat.emission_energy_multiplier = 1.0
			if tgt and dist < 5.0 and cd <= 0.0:
				act = "charge"
				act_t = 0.0
		"charge":
			vel = vel.move_toward(Vector3.ZERO, dt * 6.0)
			_glow_mat.emission_energy_multiplier = 2.0 + act_t * 8.0
			_warn_on(true)
			if randf() < dt * 12.0:
				Fx.spark(level, global_position + Vector3(randf_range(-1, 1), randf_range(-0.3, 0.3), 0), Color("aef0ff"), 0.4)
			if act_t > 0.9:
				act = "zap"
				act_t = 0.0
				_warn.visible = false
				Fx.ring(level, global_position, Color("aef0ff"), 3.6, 0.35, true)
				Sfx.play("zap", 0.0)
				for h in level._targets():
					if ((h as Fighter).chest() - global_position).length() < 3.6:
						(h as Fighter).take_hit(self, dmg, ((h as Fighter).chest() - global_position).normalized() * 6.0, false)
		"zap":
			if act_t > 0.6:
				act = ""
				cd = randf_range(3.0, 4.5)
	if act != "charge":
		_warn.visible = false


func _crab(dt: float, tgt: Fighter, to: Vector3, dist: float) -> void:
	# ходит по дну боком
	var floor_y: float = level.floor_at(global_position.x) if level.has_method("floor_at") else 0.0
	global_position.y = floor_y
	match act:
		"":
			var want := 0.0
			if tgt and dist < 12.0:
				want = signf(to.x) * (1.0 if absf(to.x) > 5.0 else -0.6)
			else:
				want = sin(anim_t * 0.5 + phase)
			vel = Vector3(move_toward(vel.x, want * 2.2, dt * 6.0), 0, 0)
			if tgt and dist < 10.0 and cd <= 0.0:
				act = "aim"
				act_t = 0.0
		"aim":
			vel = Vector3.ZERO
			_warn_on(true)
			if act_t > 0.6:
				act = ""
				cd = randf_range(2.2, 3.2)
				_warn.visible = false
				if tgt:
					var d := (tgt.chest() - (chest() + Vector3(0, 0.6, 0))).normalized()
					for i in 2:
						Shot.fire(level, chest() + Vector3(0, 0.6, 0), d.rotated(Vector3(0, 0, 1), (i - 0.5) * 0.25), {"kind": "bubble_ball", "team": 1, "dmg": dmg, "speed": 6.0, "col": Color("9fe8ff"), "owner": self, "life": 2.5, "water": true})
					Sfx.play("bubble", 0.1)
	if act != "aim":
		_warn.visible = false


func _integrate(dt: float) -> void:
	if state == S.DEAD and _away_t < 0.0:
		return
	position += vel * dt
	position.z = move_toward(position.z, 0.0, dt * 2.0)
	if level and _away_t < 0.0 and kind != "moray":
		level.clamp_fighter(self)


func _visuals(dt: float) -> void:
	if not model:
		return
	var face := signf(vel.x) if absf(vel.x) > 0.3 else float(facing)
	if kind in ["shark", "piranha", "moray", "ray"] and absf(face) > 0.0:
		facing = int(face)
	if kind == "moray" and act == "bite":
		facing = 1 if dir.x > 0 else -1
	if not rover.is_empty():
		var tgt: Fighter = level.nearest_hero(self) if level else null
		var look := 0.0
		if tgt:
			var l: Vector3 = model.global_transform.basis.inverse() * (tgt.global_position - global_position)
			look = atan2(-l.z, l.x)
		RoverModel.animate(rover, dt, vel.x * facing, look)
		if absf(vel.x) > 0.2:
			facing = 1 if vel.x > 0 else -1
	if kind == "crab":
		# краб поворачивается к герою (или туда, куда идёт) и шагает ногами
		var tg: Fighter = level.nearest_hero(self) if level else null
		if absf(vel.x) > 0.3:
			facing = 1 if vel.x > 0 else -1
		elif tg:
			facing = 1 if tg.global_position.x > global_position.x else -1
		if _model_glb:
			var ap := _model_glb.find_child("AnimationPlayer", true, false) as AnimationPlayer
			if ap:
				var want := "walk" if absf(vel.x) > 0.25 else "idle"
				if ap.has_animation(want) and ap.current_animation != want:
					ap.get_animation(want).loop_mode = Animation.LOOP_LINEAR
					ap.play(want, 0.2)
				ap.speed_scale = clampf(absf(vel.x) * 0.8, 0.8, 2.2) if want == "walk" else 1.0
	if kind in ["shark", "piranha", "moray", "ray", "crab", "rover"]:
		model.rotation.y = lerp_angle(model.rotation.y, 0.0 if facing > 0 else PI, minf(1.0, dt * 8.0))
	var t := anim_t
	if _tail:
		_tail.rotation.y = sin(t * (9.0 if act == "dash" else 5.0)) * 0.45
	match kind:
		"ray":
			if _model_glb:
				# скат плоский: наклоняем его к камере, чтобы было видно спину
				_model_glb.rotation.x = 0.65 * float(facing)
			for i in _fins.size():
				(_fins[i] as Node3D).rotation.x = sin(t * 3.0) * 0.35 * (1 if i == 0 else -1)
		"jelly":
			# пульсирует сам шейдер; тут — лёгкий наклон по ходу движения
			_bell.rotation.z = lerpf(_bell.rotation.z, -vel.x * 0.25 + sin(t * 0.7 + phase) * 0.08, minf(1.0, dt * 3.0))
			_bell.rotation.x = sin(t * 0.5 + phase) * 0.1
		"crab":
			for i in _legs.size():
				(_legs[i] as Node3D).rotation.z = sin(t * 12.0 * absf(vel.x) * 0.3 + i * 1.3) * 0.4
			for c in _fins:
				(c as Node3D).rotation.z = 0.5 if act == "aim" else sin(t * 2.0) * 0.15
		"mine":
			if _chain:
				_chain.visible = true
		"moray":
			if _tail == null:
				if _model_glb:
					# готовая мурена извивается целиком
					_model_glb.rotation.z = sin(t * 3.0) * 0.08 + (0.25 if act == "bite" else 0.0)
					_model_glb.position.y = sin(t * 2.0) * 0.08
			for i in (6 if _tail else 0):
				var seg := _tail.get_node_or_null("seg%d" % i) as Node3D
				if seg:
					seg.position.y = sin(t * 4.0 - i * 0.8) * 0.12
	if flash_t > 0.0:
		flash_t -= dt
		for m in _meshes:
			m.material_overlay = _flash_mat
	elif _meshes.size() > 0 and _meshes[0].material_overlay != null:
		for m in _meshes:
			m.material_overlay = null
	if laugh_label:
		laugh_label.visible = false
	if _away_t >= 0.0:
		model.scale = Vector3.ONE * maxf(0.2, 1.0 - _away_t * 0.3)


func pose_name() -> String:
	return "idle"
