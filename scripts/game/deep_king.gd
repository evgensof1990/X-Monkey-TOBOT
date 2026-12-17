class_name DeepKing
extends Monkey
## Финальный босс игры — ДРЕВНИЙ ГЛУБИННЫЙ ЦАРЬ, огромная древняя рыба (раунд 7).
## Каждая атака заранее ПРЕДУПРЕЖДАЕТ: подсветка, полоса или столб на экране, звук.
## Слабое место — светящиеся жабры: после рывка или водоворота рыба устаёт,
## жабры загораются, и удары по ней сильнее в 2,2 раза.
##   Фаза 1: рывок с раскрытой пастью через всю арену, пузыри-плевки, удар хвостом.
##   Фаза 2: + водоворот в центре — затягивает, надо отплывать.
##   Фаза 3: + электрические разряды (столбы молний) и стая пираний.
##   Фаза 4: рыба уходит в тёмную глубину — видно только глаза и фонарик;
##           фонарик мигает перед броском.
## После каждой фазы — контрольная точка (уровень подлечивает тоботов и даёт воздух).

const GLB := "res://assets/models/sea/ancient_fish.glb"
const HEAD := 4.6
const TAIL := 5.2

var stage := 1
var intro := true
var weak_t := 0.0
var act := ""
var act_t := 0.0
var next_t := 2.0
var dash_dir := 1.0
var dash_y := 8.0
var whirl_c := Vector3.ZERO
var bolts: Array = []
var _eyes_mat: StandardMaterial3D
var _gill_mat: StandardMaterial3D
var _lure_mat: StandardMaterial3D
var _jaw: Node3D
var _tail_p: Node3D
var _fins: Array = []
var _warn_band: MeshInstance3D
var _warn_cols: Array = []
var _whirl: Node3D
var _weak_label: Label3D
var _glow_node: Node3D        # глаза и фонарик: видны даже в темноте
var _hit_cd := 0.0
var _away_t := -1.0
var _stage_hp := 1.0           # здоровье в начале фазы (для контрольной точки)
var _anim: AnimationPlayer = null
var _lamp: Node3D = null


func setup(_k: String) -> void:
	kind = "deepking"
	size = 4.2
	max_hp = 2200.0 * float(Game.diff().boss_hp)
	if Game.players.size() > 1:
		max_hp *= 1.0 + 0.35 * (Game.players.size() - 1)
	hp = max_hp
	_stage_hp = max_hp
	dmg = 15.0 * float(Game.diff().enemy_dmg)
	speed = 3.0
	points = 15000
	heavy = true
	flying = true


func is_boss() -> bool:
	return true


func laugh(_t: float) -> void:
	pass


func _ready() -> void:
	super._ready()
	if shadow:
		shadow.visible = false
	_weak_label = Label3D.new()
	_weak_label.text = "▼ БЕЙ ПО ЖАБРАМ! ▼"
	_weak_label.font = UiKit.title_font()
	_weak_label.font_size = 96
	_weak_label.pixel_size = 0.012
	_weak_label.modulate = Color("7dffea")
	_weak_label.outline_size = 18
	_weak_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_weak_label.no_depth_test = true
	_weak_label.position = Vector3(0, 3.4, 0)
	_weak_label.visible = false
	add_child(_weak_label)
	# полоса-предупреждение для рывка и столбы для молний
	_warn_band = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(30.0, 2.6, 0.1)
	_warn_band.mesh = bm
	var wm := StandardMaterial3D.new()
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.albedo_color = Color(1.0, 0.15, 0.15, 0.3)
	_warn_band.material_override = wm
	_warn_band.visible = false
	_warn_band.top_level = true
	add_child(_warn_band)
	for i in 3:
		var col := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(2.0, 18.0, 0.1)
		col.mesh = cm
		var m2 := wm.duplicate() as StandardMaterial3D
		m2.albedo_color = Color(0.6, 0.85, 1.0, 0.3)
		col.material_override = m2
		col.top_level = true
		col.visible = false
		add_child(col)
		_warn_cols.append(col)
	_whirl = Node3D.new()
	_whirl.top_level = true
	_whirl.visible = false
	add_child(_whirl)
	for i in 4:
		var tor := Models.torus(_whirl, 1.0 + i * 0.9, 1.15 + i * 0.9, Vector3(0, 0, -0.2 - i * 0.1), Models.glow(Color(0.6, 0.9, 1.0, 1.0), 1.2), Vector3(PI / 2, 0, 0))
		tor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build(inner: Node3D) -> Dictionary:
	_eyes_mat = Models.glow(Color("ffe14a"), 3.0)
	_gill_mat = Models.glow(Color("3affd0"), 0.4)
	_lure_mat = Models.glow(Color("9fffe0"), 3.0)
	_glow_node = Node3D.new()
	inner.add_child(_glow_node)
	if ResourceLoader.exists(GLB):
		var inst: Node3D = (load(GLB) as PackedScene).instantiate()
		inner.add_child(inst)
		var aabb := AABB()
		var first := true
		for mi in inst.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			var a := (inst.global_transform.affine_inverse() * m.global_transform) * m.get_aabb() if m.is_inside_tree() else m.get_aabb()
			aabb = a if first else aabb.merge(a)
			first = false
		# модель вытянута вдоль X, голова смотрит в +X (если нет — поверните её в Blender)
		var k := (HEAD + TAIL) / maxf(0.1, maxf(aabb.size.x, aabb.size.z))
		inst.scale = Vector3.ONE * k
		inst.position = -aabb.get_center() * k
		_anim = inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if _anim and _anim.get_animation_list().size() > 0:
			var an: StringName = _anim.get_animation_list()[0]
			_anim.get_animation(an).loop_mode = Animation.LOOP_LINEAR
			_anim.play(an)
		for s in [-1.0, 1.0]:
			# жабры: тонкие щели, загораются, когда царь устал (туда и надо бить)
			for i in 3:
				var g := Models.box(inner, Vector3(0.06, 1.1 - i * 0.15, 0.04), Vector3(2.0 + i * 0.32, 0.05, 1.35 * s), _gill_mat, Vector3(0, 0, 0.18))
				g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_attach_lure(inst)
		return {}
	var skin := Models.mat(Color("1f4a5a"), 0.25, 0.45)
	var belly := Models.mat(Color("8ab8a8"), 0.1, 0.6)
	var plate := Models.mat(Color("2a3a48"), 0.6, 0.35)
	var bone := Models.mat(Color("f0ead8"), 0.0, 0.4)
	# туловище и брюхо
	Models.sph(inner, 1.0, Vector3(0, 0, 0), skin, Vector3(3.1, 1.55, 1.3))
	Models.sph(inner, 0.95, Vector3(0.2, -0.35, 0), belly, Vector3(2.7, 1.1, 1.15))
	# панцирные пластины и шипы на спине
	for i in 6:
		var x := 1.8 - i * 0.75
		Models.box(inner, Vector3(0.7, 0.18, 1.6 - i * 0.12), Vector3(x, 1.38 - absf(x) * 0.12, 0), plate, Vector3(0, 0, 0.15))
		Models.cyl(inner, 0.14, 0.7, Vector3(x - 0.1, 1.75 - absf(x) * 0.12, 0), plate, Vector3(0, 0, 0.3), 0.0)
	# голова
	Models.sph(inner, 1.0, Vector3(2.5, 0.15, 0), skin, Vector3(1.4, 1.25, 1.15))
	Models.box(inner, Vector3(1.1, 0.25, 1.4), Vector3(2.5, 1.15, 0), plate, Vector3(0, 0, -0.2))
	# верхние зубы
	for i in 7:
		Models.cyl(inner, 0.07, 0.35, Vector3(2.4 + i * 0.17, -0.45, 0.55 - absf(i - 3) * 0.05), bone, Vector3(PI, 0, 0), 0.0)
		Models.cyl(inner, 0.07, 0.35, Vector3(2.4 + i * 0.17, -0.45, -0.55 + absf(i - 3) * 0.05), bone, Vector3(PI, 0, 0), 0.0)
	# нижняя челюсть (открывается)
	_jaw = Models.pivot(inner, Vector3(1.9, -0.45, 0), "jaw")
	Models.sph(_jaw, 0.9, Vector3(0.9, -0.2, 0), skin, Vector3(1.3, 0.45, 1.05))
	for i in 6:
		Models.cyl(_jaw, 0.06, 0.3, Vector3(0.6 + i * 0.2, 0.18, 0.5), bone, Vector3.ZERO, 0.0)
		Models.cyl(_jaw, 0.06, 0.3, Vector3(0.6 + i * 0.2, 0.18, -0.5), bone, Vector3.ZERO, 0.0)
	# глаза и фонарик-удочка на лбу (светятся и в темноте)
	for s in [-1.0, 1.0]:
		Models.sph(inner, 0.28, Vector3(3.05, 0.5, 0.72 * s), Models.mat(Color("101418"), 0.3, 0.2))
		Models.sph(_glow_node, 0.18, Vector3(3.15, 0.52, 0.82 * s), _eyes_mat)
	Models.cyl(inner, 0.05, 1.1, Vector3(3.0, 1.8, 0), plate, Vector3(0, 0, -0.5))
	Models.cyl(inner, 0.05, 0.8, Vector3(3.6, 2.35, 0), plate, Vector3(0, 0, -1.3))
	Models.sph(_glow_node, 0.3, Vector3(4.1, 2.25, 0), _lure_mat)
	# жабры — слабое место
	for s in [-1.0, 1.0]:
		for i in 3:
			Models.box(inner, Vector3(0.12, 0.9 - i * 0.1, 0.05), Vector3(1.25 + i * 0.3, 0.0, 1.18 * s), _gill_mat, Vector3(0, 0, 0.2))
	# плавники
	Models.box(inner, Vector3(1.6, 1.2, 0.08), Vector3(-0.6, 1.7, 0), skin, Vector3(0, 0, 0.5))
	for s in [-1.0, 1.0]:
		var fin := Models.pivot(inner, Vector3(1.0, -0.5, 1.1 * s))
		Models.box(fin, Vector3(1.2, 0.08, 0.8), Vector3(-0.5, 0, 0.3 * s), skin, Vector3(0.4 * s, 0, -0.3))
		_fins.append(fin)
	# хвост
	_tail_p = Models.pivot(inner, Vector3(-2.7, 0, 0), "tail")
	Models.sph(_tail_p, 0.7, Vector3(-0.5, 0, 0), skin, Vector3(1.4, 0.8, 0.7))
	Models.box(_tail_p, Vector3(0.18, 1.9, 0.1), Vector3(-1.3, 0.7, 0), skin, Vector3(0, 0, -0.55))
	Models.box(_tail_p, Vector3(0.18, 1.6, 0.1), Vector3(-1.3, -0.6, 0), skin, Vector3(0, 0, 0.55))
	return {}


# ------------------------------------------------------------------ ПОПАДАНИЯ

## Удильник с фонариком, как у глубоководного удильщика: растёт со лба,
## изгибается вперёд, на конце на крючке качается маленький фонарь.
## Всё прикреплено к кости головы — двигается вместе с рыбой.
func _attach_lure(inst: Node3D) -> void:
	var sk := inst.find_child("Skeleton3D", true, false) as Skeleton3D
	var holder: Node3D = _glow_node
	var base_t := Transform3D.IDENTITY
	if sk and sk.find_bone("b0") >= 0:
		var att := BoneAttachment3D.new()
		att.bone_name = "b0"
		sk.add_child(att)
		var anchor := Node3D.new()
		anchor.transform = sk.get_bone_global_rest(sk.find_bone("b0")).affine_inverse()
		att.add_child(anchor)
		holder = anchor
	else:
		# без скелета — в координатах модели
		holder = Node3D.new()
		inst.add_child(holder)
	# координаты — в единицах модели рыбы (нос у x≈4.4, макушка y≈0.9)
	_lantern(holder, Vector3(3.3, 0.35, 0), Vector3(5.0, 0.95, 0))


func _lantern(parent: Node3D, from: Vector3, tip: Vector3) -> void:
	var stalk := Models.mat(Color("7c9a92"), 0.1, 0.5)
	stalk.emission_enabled = true
	stalk.emission = Color("2f6e66")
	stalk.emission_energy_multiplier = 0.8
	var metal := Models.mat(Color("a8823a"), 0.85, 0.3)
	metal.emission_enabled = true
	metal.emission = Color("5a3e10")
	metal.emission_energy_multiplier = 0.4
	var ctrl := (from + tip) * 0.5 + Vector3(-0.2, 0.9, 0)
	var prev := from
	const N := 12
	for i in range(1, N + 1):
		var t := float(i) / N
		var p := from.lerp(ctrl, t).lerp(ctrl.lerp(tip, t), t)
		var seg := p - prev
		var c := Models.cyl(parent, lerpf(0.13, 0.05, t), seg.length() + 0.03, (p + prev) * 0.5, stalk)
		# ось цилиндра (Y) — вдоль отрезка; считаем без look_at: узел ещё не в дереве
		c.basis = Basis(Quaternion(Vector3.UP, seg.normalized()))
		c.set_meta("glow", true)
		prev = p
	# фонарь висит на крючке и качается (точка подвеса — конец удильника)
	_lamp = Node3D.new()
	_lamp.position = tip
	parent.add_child(_lamp)
	var k := 0.6
	var parts: Array[MeshInstance3D] = []
	parts.append(Models.torus(_lamp, 0.05 * k, 0.1 * k, Vector3(0, -0.06 * k, 0), metal, Vector3(PI / 2, 0, 0)))
	parts.append(Models.cyl(_lamp, 0.02, 0.25 * k, Vector3(0, -0.22 * k, 0), metal))
	parts.append(Models.cyl(_lamp, 0.5 * k, 0.32 * k, Vector3(0, -0.5 * k, 0), metal, Vector3.ZERO, 0.12 * k))
	parts.append(Models.cyl(_lamp, 0.54 * k, 0.08 * k, Vector3(0, -0.68 * k, 0), metal))
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(1.0, 0.95, 0.75, 0.4)
	glass.emission_enabled = true
	glass.emission = Color("ffd77a")
	glass.emission_energy_multiplier = 2.0
	glass.roughness = 0.05
	var body := Models.cyl(_lamp, 0.4 * k, 1.05 * k, Vector3(0, -1.28 * k, 0), glass, Vector3.ZERO, 0.44 * k)
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parts.append(body)
	for i in 4:
		var a := i * TAU / 4.0 + PI / 4
		parts.append(Models.box(_lamp, Vector3(0.06 * k, 1.1 * k, 0.06 * k), Vector3(cos(a) * 0.43 * k, -1.28 * k, sin(a) * 0.43 * k), metal, Vector3(0, -a, 0)))
	parts.append(Models.cyl(_lamp, 0.48 * k, 0.1 * k, Vector3(0, -1.85 * k, 0), metal))
	parts.append(Models.cyl(_lamp, 0.25 * k, 0.18 * k, Vector3(0, -1.98 * k, 0), metal, Vector3.ZERO, 0.42 * k))
	# огонёк внутри (краснеет перед атакой)
	var core := Models.sph(_lamp, 0.2 * k, Vector3(0, -1.3 * k, 0), _eyes_mat, Vector3(1, 1.5, 1))
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parts.append(core)
	for m in parts:
		m.set_meta("glow", true)
	var light := OmniLight3D.new()
	light.light_color = Color("ffe2a0")
	light.light_energy = 2.2
	light.omni_range = 7.0
	light.position = Vector3(0, -1.3 * k, 0)
	_lamp.add_child(light)


func _ends() -> Array:
	var f := float(facing)
	return [global_position + Vector3(HEAD * f, 0.1, 0), global_position + Vector3(-TAIL * f, 0, 0)]


func hit_center(p: Vector3) -> Vector3:
	var e := _ends()
	var a: Vector3 = e[0]
	var b: Vector3 = e[1]
	var ab := b - a
	var k := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return a + ab * k


func hit_radius() -> float:
	return 2.1


func chest() -> Vector3:
	return global_position + Vector3(facing * 1.8, 0.3, 0)


func shot_hit(_s: Node, at: Vector3, d: float) -> void:
	_damage(d, at)


func take_hit(_attacker: Node, d: float, _knock: Vector3, _launch: bool, _stun: float = 0.3) -> bool:
	if hp <= 0.0 or intro or invuln > 0.0 or _away_t >= 0.0:
		return false
	_damage(d, chest())
	return true


func _damage(d: float, at: Vector3) -> void:
	if hp <= 0.0 or intro or _away_t >= 0.0:
		return
	var k := 2.2 if weak_t > 0.0 else 0.5
	hp -= d * k
	flash_t = 0.08
	if weak_t > 0.0:
		Fx.spark(level, at, Color("7dffea"), 1.2)
	elif randf() < 0.3:
		Fx.text(level, at + Vector3(0, 1.0, 0), "ПАНЦИРЬ!", Color("c8d8e8"), 40, 0.5)
	if level:
		level.on_boss_hp(self)
	var next_stage := 1
	if hp < max_hp * 0.75:
		next_stage = 2
	if hp < max_hp * 0.5:
		next_stage = 3
	if hp < max_hp * 0.25:
		next_stage = 4
	if next_stage > stage and hp > 0.0:
		stage = next_stage
		_stage_hp = hp
		_start("roar")
		invuln = 2.0
		if level.has_method("on_deep_stage"):
			level.on_deep_stage(stage)
	if hp <= 0.0:
		hp = 0.0
		_defeat()


## Контрольная точка: после поражения тоботов фаза начинается заново.
func restore_stage() -> void:
	hp = maxf(hp, _stage_hp)
	_start("")
	_end_warns()


func _defeat() -> void:
	set_state(S.DEAD)
	_end_warns()
	_away_t = 0.0
	weak_t = 0.0
	Sfx.play("roar", 0.0)
	level.shake(1.0)
	Fx.text(level, global_position + Vector3(0, 4, 0), "★ ★ ★", Color("ffe14a"), 110, 2.0)
	for i in 6:
		get_tree().create_timer(i * 0.3, false).timeout.connect(func():
			if is_instance_valid(self):
				Fx.burst(level, global_position + Vector3(randf_range(-3, 3), randf_range(-1, 2), 0), Color("7dffea"), 3.0, 0.5)
				Fx.particles(level, global_position, Color(0.85, 0.97, 1.0), 20, 5.0, 0.8, 0.12, 2.0))
	get_tree().create_timer(2.4, false).timeout.connect(func():
		if is_instance_valid(self) and level:
			level.on_enemy_died(self))


func _end_warns() -> void:
	_warn_band.visible = false
	for c in _warn_cols:
		(c as Node3D).visible = false
	_whirl.visible = false
	if _jaw:
		_jaw.rotation.z = 0.0


# ------------------------------------------------------------------ ПОВЕДЕНИЕ

func _start(a: String) -> void:
	act = a
	act_t = 0.0
	_hit_done = false


func _arena() -> Rect2:
	return level.boss_arena() if level.has_method("boss_arena") else Rect2(level.cam_x - 13.0, 0.5, 26.0, 16.0)


func _tick(dt: float) -> void:
	weak_t = maxf(0.0, weak_t - dt)
	_hit_cd -= dt
	_gill_mat.emission_energy_multiplier = (5.0 + sin(anim_t * 14.0) * 2.0) if weak_t > 0.0 else 0.4
	_weak_label.visible = weak_t > 0.0 and int(anim_t * 4.0) % 2 == 0
	_lure_mat.emission_energy_multiplier = 3.0 + sin(anim_t * 3.0)
	if _away_t >= 0.0:
		_away_t += dt
		vel = Vector3(facing * 2.0, -3.0, -2.0)
		model.rotation.z = sin(_away_t * 3.0) * 0.1
		if _away_t > 4.0:
			queue_free()
		return
	if state == S.DEAD:
		return
	if intro:
		var to := Vector3(_arena().get_center().x + 5.0, _arena().get_center().y, 0) - global_position
		vel = to.limit_length(5.0)
		if to.length() < 0.5:
			vel = Vector3.ZERO
		return
	act_t += dt
	var tgt: Fighter = level.nearest_hero(self)
	var fast := 1.0 + (stage - 1) * 0.12
	match act:
		"":
			_swim_idle(dt, tgt)
			next_t -= dt * fast
			if next_t <= 0.0 and tgt:
				next_t = randf_range(1.2, 2.0) / fast
				_pick(tgt)
		"dash":
			_dash(dt, tgt, false)
		"lunge":
			_dash(dt, tgt, true)
		"tired":
			vel = vel.move_toward(Vector3(0, -0.3, 0), dt * 4.0)
			if act_t < 0.05:
				Fx.text(level, global_position + Vector3(0, 3, 0), "УСТАЛ!", Color("7dffea"), 72, 1.0)
			if act_t > 2.4:
				_start("")
		"bubbles":
			vel = vel.move_toward(Vector3.ZERO, dt * 6.0)
			if _jaw:
				_jaw.rotation.z = -minf(0.6, act_t * 1.2)
			if act_t > 0.6 and not _hit_done and tgt:
				_hit_done = true
				var d: Vector3 = (tgt.chest() - _ends()[0]).normalized()
				for i in 5:
					Shot.fire(level, _ends()[0], d.rotated(Vector3(0, 0, 1), (i - 2) * 0.22), {"kind": "bubble_ball", "team": 1, "dmg": dmg * 0.7, "speed": 6.5, "col": Color("9fe8ff"), "owner": self, "life": 3.0, "water": true})
				Sfx.play("bubble", 0.0)
			if act_t > 1.2:
				_start("")
		"tail":
			vel = Vector3.ZERO
			if act_t < 0.6:
				if _tail_p:
					_tail_p.rotation.y = -act_t * 1.2
			elif not _hit_done:
				_hit_done = true
				Fx.ring(level, _ends()[1], Color("aef0ff"), 3.5, 0.3, true)
				Sfx.play("whoosh", 0.0)
				for h in level._targets():
					if ((h as Fighter).chest() - _ends()[1]).length() < 3.6:
						(h as Fighter).take_hit(self, dmg, Vector3(-facing * 9.0, 3.0, 0), false)
			if act_t > 1.0:
				_start("")
		"whirl":
			_whirlpool(dt)
		"bolts":
			_lightning(dt, tgt)
		"roar":
			vel = Vector3.ZERO
			_end_warns()
			if act_t < 0.05:
				Sfx.play("roar", 0.0)
				level.shake(0.8)
				Fx.ring(level, chest(), Color("7dffea"), 7.0, 0.6, true)
			if _jaw:
				_jaw.rotation.z = -0.5
			if act_t > 1.6:
				if stage >= 3 and level.has_method("deep_summon"):
					level.deep_summon(4 if stage == 3 else 3)
				_start("")
	# касание пасти — больно
	if tgt and _hit_cd <= 0.0 and act in ["", "dash", "lunge"]:
		if (tgt.chest() - _ends()[0]).length() < 1.9:
			_hit_cd = 1.0
			tgt.take_hit(self, dmg * (1.0 if act != "" else 0.6), Vector3(facing * 9.0, 2.0, 0), false)


func _swim_idle(dt: float, tgt: Fighter) -> void:
	var r := _arena()
	var want := Vector3(r.get_center().x, r.get_center().y, 0)
	if tgt:
		var side := -signf(tgt.global_position.x - r.get_center().x + 0.01)
		want = Vector3(r.get_center().x + side * 6.0, clampf(tgt.chest().y, r.position.y + 2.0, r.end.y - 2.0), 0)
		facing = 1 if tgt.global_position.x > global_position.x else -1
	if stage == 4:
		want.x = r.get_center().x + (r.size.x * 0.5 + 6.0) * (1.0 if sin(anim_t * 0.3) > 0.0 else -1.0)
	vel = vel.move_toward((want - global_position).limit_length(3.5), dt * 4.0)


func _pick(tgt: Fighter) -> void:
	if stage == 4:
		_start("lunge")
		return
	var opts := ["dash", "dash", "bubbles"]
	if (tgt.chest() - _ends()[1]).length() < 4.5:
		opts.append("tail")
		opts.append("tail")
	if stage >= 2:
		opts.append("whirl")
	if stage >= 3:
		opts.append("bolts")
		opts.append("bolts")
	_start(String(opts[randi() % opts.size()]))


## Рывок через арену. Перед рывком — красная полоса и открытая пасть.
func _dash(dt: float, tgt: Fighter, dark: bool) -> void:
	var r := _arena()
	if act_t < 0.05:
		dash_dir = 1.0 if (tgt and tgt.global_position.x > r.get_center().x) else -1.0
		if randf() < 0.3:
			dash_dir = -dash_dir
		dash_y = clampf(tgt.chest().y if tgt else r.get_center().y, r.position.y + 1.5, r.end.y - 1.5)
	var start_x := r.get_center().x - dash_dir * (r.size.x * 0.5 + (4.0 if dark else 1.0))
	var prep := 2.0 if dark else 1.4
	if act_t < prep:
		# заплываем на край и предупреждаем
		var want := Vector3(start_x, dash_y, 0)
		global_position = global_position.move_toward(want, dt * 12.0)
		facing = int(dash_dir)
		vel = Vector3.ZERO
		var warn := act_t > prep - 1.2
		_warn_band.visible = warn and int(act_t * 8.0) % 2 == 0
		_warn_band.global_position = Vector3(r.get_center().x, dash_y, 1.2)
		if _jaw:
			_jaw.rotation.z = -0.7 if warn else 0.0
		_eyes_mat.emission = Color("ff3a3a") if warn else Color("ffe14a")
		if dark:
			_lure_mat.emission_energy_multiplier = 10.0 if int(act_t * 6.0) % 2 == 0 else 1.0
		if warn and not _hit_done:
			_hit_done = true
			Sfx.play("sonar" if dark else "alarm", 0.0)
		return
	_warn_band.visible = false
	vel = Vector3(dash_dir * 20.0, 0, 0)
	if (dash_dir > 0 and global_position.x > r.end.x + (3.0 if dark else 0.0)) or (dash_dir < 0 and global_position.x < r.position.x - (3.0 if dark else 0.0)) or act_t > prep + 2.5:
		_eyes_mat.emission = Color("ffe14a")
		if _jaw:
			_jaw.rotation.z = 0.0
		global_position.x = clampf(global_position.x, r.position.x + 2.0, r.end.x - 2.0)
		vel = Vector3.ZERO
		weak_t = 2.6
		_start("tired")


## Водоворот: тянет тоботов к центру, в центре больно. После него рыба устаёт.
func _whirlpool(dt: float) -> void:
	var r := _arena()
	whirl_c = Vector3(r.get_center().x, r.get_center().y - 1.0, 0)
	global_position = global_position.move_toward(whirl_c + Vector3(0, 0, -2.5), dt * 8.0)
	vel = Vector3.ZERO
	_whirl.visible = true
	_whirl.global_position = whirl_c
	_whirl.rotation.z += dt * (2.0 + act_t)
	model.rotation.z += dt * 4.0
	if act_t < 1.2:
		_whirl.scale = Vector3.ONE * (0.3 + act_t * 0.4)
		if act_t < 0.05:
			Sfx.play("alarm", 0.0)
			Fx.text(level, whirl_c + Vector3(0, 4, 0), "ВОДОВОРОТ! ОТПЛЫВАЙ!", Color("9fe8ff"), 72, 1.4)
		return
	_whirl.scale = Vector3.ONE
	for h in level._targets():
		var hh := h as Fighter
		var d := whirl_c - hh.global_position
		d.z = 0.0
		if d.length() < 12.0:
			hh.global_position += d.normalized().rotated(Vector3(0, 0, 1), 0.6) * 2.6 * dt
		if d.length() < 2.3 and _hit_cd <= 0.0:
			_hit_cd = 0.6
			hh.take_hit(self, dmg * 0.4, Vector3.ZERO, false)
	if randf() < dt * 20.0:
		var a := randf() * TAU
		Fx.particles(level, whirl_c + Vector3(cos(a), sin(a), 0) * 5.0, Color(0.85, 0.97, 1.0), 2, 2.0, 0.6, 0.08, 0.0)
	if act_t > 6.0:
		_whirl.visible = false
		model.rotation.z = 0.0
		weak_t = 2.6
		_start("tired")


## Молнии: сначала светлые столбы-предупреждения, через секунду удар.
func _lightning(_dt: float, tgt: Fighter) -> void:
	var r := _arena()
	vel = Vector3.ZERO
	if act_t < 0.05:
		bolts.clear()
		var x0 := tgt.global_position.x if tgt else r.get_center().x
		bolts.append(x0)
		bolts.append(clampf(x0 + randf_range(5.0, 8.0) * (1 if randf() < 0.5 else -1), r.position.x + 1.0, r.end.x - 1.0))
		bolts.append(clampf(x0 + randf_range(-10.0, 10.0), r.position.x + 1.0, r.end.x - 1.0))
		Sfx.play("zap", 0.0, -6.0)
		_eyes_mat.emission = Color("aef0ff")
	for i in 3:
		var c: MeshInstance3D = _warn_cols[i]
		c.visible = act_t < 1.3 and int(act_t * 8.0) % 2 == 0
		c.global_position = Vector3(float(bolts[i]), r.get_center().y, 1.2)
	if act_t > 1.3 and not _hit_done:
		_hit_done = true
		_eyes_mat.emission = Color("ffe14a")
		Sfx.play("zap", 0.0)
		level.shake(0.4)
		for x in bolts:
			Fx.laser(level, Vector3(float(x), r.end.y + 1.0, 0.5), Vector3(float(x), r.position.y - 0.5, 0.5), Color("c8f0ff"), 3.0, 0.35)
			for h in level._targets():
				if absf((h as Node3D).global_position.x - float(x)) < 1.2:
					(h as Fighter).take_hit(self, dmg, Vector3(0, 4.0, 0), false)
	if act_t > 1.8:
		for c in _warn_cols:
			(c as Node3D).visible = false
		_start("")


func _integrate(dt: float) -> void:
	position += vel * dt
	position.z = move_toward(position.z, 0.0 if act != "whirl" else -2.5, dt * 3.0)


func _visuals(dt: float) -> void:
	if not model:
		return
	if act != "whirl" and _away_t < 0.0:
		model.rotation.y = lerp_angle(model.rotation.y, 0.0 if facing > 0 else PI, minf(1.0, dt * 4.0))
		model.rotation.z = lerp_angle(model.rotation.z, clampf(vel.y * 0.04, -0.3, 0.3) * facing, minf(1.0, dt * 4.0))
	var t := anim_t
	if _tail_p and act != "tail":
		_tail_p.rotation.y = sin(t * (8.0 if act in ["dash", "lunge"] else 2.5)) * 0.35
	for i in _fins.size():
		(_fins[i] as Node3D).rotation.x = sin(t * 2.0 + i) * 0.3
	if _lamp:
		_lamp.rotation.z = sin(t * 1.7) * 0.22
		_lamp.rotation.x = sin(t * 1.3 + 1.0) * 0.12
	if _jaw and act == "":
		_jaw.rotation.z = -0.08 - sin(t * 1.2) * 0.06
	# в темноте видны только глаза и фонарик
	var dark: float = level.get("darkness") if level.get("darkness") != null else 0.0
	var hidden := stage == 4 and dark > 0.5 and act in ["", "lunge"] and act_t < (2.0 if act == "lunge" else 99.0)
	for m in _meshes:
		if not _glow_node.is_ancestor_of(m) and not m.has_meta("glow"):
			(m as MeshInstance3D).visible = not hidden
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
		model.scale = Vector3.ONE * maxf(0.3, 1.0 - _away_t * 0.15)


func pose_name() -> String:
	return "idle"
