class_name Kaiju
extends Monkey
## Финальный босс раунда 6 — кайдзю ГРОМОЗАВР: огромный ящер с энергетическими кристаллами
## на спине (наш собственный монстр). Вылезает из залива и идёт к площади, круша дома.
##
## Фазы (по здоровью):
## 1. Топот: поднимает лапу (красный круг) и бьёт — по земле бежит ударная волна, её надо
##    перепрыгнуть. Удар хвостом (оранжевая дуга вокруг). Рывок к тоботу.
## 2. (с 66%) Энергетическое дыхание: голова светится, на земле — линия, куда пойдёт луч.
##    Зовёт мини-монстров.
## 3. (с 33%) Ярость: всё быстрее, двойной топот, снова мини-монстры.
## Слабое место — кристалл на груди. После топота и после дыхания он вспыхивает:
## удары и выстрелы по нему наносят в 2,5 раза больше урона. В остальное время шкура крепкая.

const GLB := "res://assets/models/city/kaiju.glb"
const HEIGHT := 6.5

var intro := true
var stage := 1
var weak_t := 0.0
var _act := ""
var _act_t := 0.0
var _next_t := 2.5
var _summons := 0
var _goal := Vector3.ZERO
var _wave_r := -1.0
var _wave_hit := {}
var _wave_center := Vector3.ZERO
var _beam: MeshInstance3D
var _beam_dir := 0.0
var _beam_warn: MeshInstance3D
var _crystals: Array = []
var _core: MeshInstance3D
var _core_mat: StandardMaterial3D
var _cry_mat: StandardMaterial3D
var _rig := {}           # узлы своей модели: body, head, jaw, tail[], leg_l, leg_r
var _anim: AnimationPlayer = null
var _weak_label: Label3D
var _stomp_side := 1
var smash: Callable      # уровень ломает дома, на которые наступил кайдзю


func setup(_k: String) -> void:
	kind = "kaiju"
	size = 3.0
	max_hp = 1500.0 * float(Game.diff().boss_hp)
	if Game.players.size() > 1:
		max_hp *= 1.0 + 0.35 * (Game.players.size() - 1)
	hp = max_hp
	speed = 2.6
	reach = 3.2
	dmg = 16.0
	points = 8000
	heavy = true


func is_boss() -> bool:
	return true


func laugh(_t: float) -> void:
	pass


func _build(inner: Node3D) -> Dictionary:
	if ResourceLoader.exists(GLB):
		_build_glb(inner)
	else:
		_build_own(inner)
	# кристалл-сердце на груди — слабое место
	_core_mat = Models.glow(Color("7af0ff"), 1.0)
	_core = MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.9, 1.2, 0.5)
	_core.mesh = pm
	_core.material_override = _core_mat
	_core.position = Vector3(0, 3.0, 1.55)
	_core.rotation.x = 0.3
	inner.add_child(_core)
	_weak_label = Label3D.new()
	_weak_label.text = "▼ БЕЙ В КРИСТАЛЛ! ▼"
	_weak_label.font = UiKit.title_font()
	_weak_label.font_size = 64
	_weak_label.pixel_size = 0.01
	_weak_label.modulate = Color("7af0ff")
	_weak_label.outline_size = 16
	_weak_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_weak_label.no_depth_test = true
	_weak_label.position = Vector3(0, 7.8, 0)
	_weak_label.visible = false
	add_child(_weak_label)
	return {}


## Своя модель из деталей (пока нет kaiju.glb): тело, толстые лапы, хвост из сегментов,
## голова с открывающейся пастью и ряд светящихся кристаллов на спине.
func _build_own(inner: Node3D) -> void:
	var skin := Models.mat(Color("2f6a5a"), 0.15, 0.6)
	var skin2 := Models.mat(Color("244e44"), 0.15, 0.65)
	var belly := Models.mat(Color("b8d08a"), 0.05, 0.7)
	var claw := Models.mat(Color("e8e0c8"), 0.2, 0.4)
	_cry_mat = Models.glow(Color("4ad8ff"), 2.5)
	var body := Models.pivot(inner, Vector3(0, 2.6, 0), "body")
	_rig.body = body
	Models.sph(body, 1.6, Vector3(0, 0.2, 0), skin, Vector3(1.1, 1.25, 1.45))
	Models.sph(body, 1.25, Vector3(0, 0.0, 0.55), belly, Vector3(0.9, 1.15, 0.9))
	# пластины-чешуйки на боках
	for i in 5:
		for s in [-1, 1]:
			Models.box(body, Vector3(0.12, 0.5, 0.6), Vector3(1.6 * s, 0.6 - i * 0.35, -0.6 + i * 0.3), skin2, Vector3(0, 0, 0.3 * s))
	# шея и голова
	var neck := Models.pivot(body, Vector3(0, 1.6, 0.9), "neck")
	Models.sph(neck, 0.9, Vector3(0, 0.3, 0.3), skin, Vector3(1, 1.2, 1.1))
	var head := Models.pivot(neck, Vector3(0, 1.0, 0.7), "head")
	_rig.head = head
	Models.box(head, Vector3(1.3, 0.9, 1.7), Vector3(0, 0.15, 0.5), skin, Vector3.ZERO, 0.35)
	Models.box(head, Vector3(1.1, 0.25, 1.2), Vector3(0, -0.05, 1.0), skin2, Vector3.ZERO, 0.1)
	for s in [-1, 1]:
		Models.sph(head, 0.16, Vector3(0.48 * s, 0.4, 0.95), Models.glow(Color("ffe14a"), 4.0))
		Models.box(head, Vector3(0.12, 0.45, 0.12), Vector3(0.4 * s, 0.75, 0.0), _cry_mat, Vector3(-0.5, 0, 0.3 * s))
		# зубы
		for k in 3:
			Models.box(head, Vector3(0.08, 0.18, 0.08), Vector3((0.15 + k * 0.15) * s, -0.2, 1.25 - k * 0.15), claw)
	var jaw := Models.pivot(head, Vector3(0, -0.2, 0.1), "jaw")
	_rig.jaw = jaw
	Models.box(jaw, Vector3(1.1, 0.3, 1.4), Vector3(0, -0.15, 0.7), skin, Vector3.ZERO, 0.12)
	Models.box(jaw, Vector3(0.9, 0.1, 1.1), Vector3(0, 0.02, 0.7), Models.mat(Color("c84a5a"), 0.0, 0.6))
	# мощные задние лапы
	for s in [-1, 1]:
		var leg := Models.pivot(body, Vector3(1.1 * s, -0.6, -0.1), "leg_l" if s < 0 else "leg_r")
		_rig["leg_l" if s < 0 else "leg_r"] = leg
		Models.sph(leg, 0.85, Vector3(0, -0.3, 0), skin, Vector3(1, 1.3, 1.2))
		Models.cyl(leg, 0.5, 1.4, Vector3(0, -1.3, 0.1), skin)
		Models.box(leg, Vector3(1.0, 0.35, 1.3), Vector3(0, -1.95, 0.35), skin2, Vector3.ZERO, 0.12)
		for k in 3:
			Models.box(leg, Vector3(0.16, 0.16, 0.35), Vector3(-0.3 + k * 0.3, -2.0, 1.05), claw, Vector3(0.3, 0, 0))
		# маленькие передние лапки
		var arm := Models.pivot(body, Vector3(1.0 * s, 0.8, 1.1), "arm")
		Models.cyl(arm, 0.22, 0.9, Vector3(0, -0.3, 0.2), skin, Vector3(0.6, 0, 0))
		for k in 3:
			Models.box(arm, Vector3(0.07, 0.07, 0.25), Vector3(-0.1 + k * 0.1, -0.7, 0.45), claw)
	# хвост из сегментов (каждый качается чуть позже предыдущего)
	var tail_nodes := []
	var parent: Node3D = body
	var at := Vector3(0, -0.4, -1.8)
	for i in 7:
		var seg := Models.pivot(parent, at, "tail%d" % i)
		var r := 0.9 * (1.0 - i * 0.12)
		Models.sph(seg, r, Vector3(0, 0, -r * 0.7), skin, Vector3(1, 0.9, 1.4))
		if i < 6:
			var c := Models.box(seg, Vector3(0.12, 0.6 * (1.0 - i * 0.1), 0.35), Vector3(0, r * 0.85, -r * 0.5), _cry_mat, Vector3(-0.4, 0, 0))
			_crystals.append(c)
		tail_nodes.append(seg)
		parent = seg
		at = Vector3(0, 0, -r * 1.35)
	_rig.tail = tail_nodes
	# ряд больших кристаллов вдоль спины
	for i in 5:
		var c := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.6, 1.1 - absf(i - 2) * 0.15, 0.35)
		c.mesh = pm
		c.material_override = _cry_mat
		c.position = Vector3(0, 1.8 - absf(i - 2) * 0.15, 0.7 - i * 0.55)
		c.rotation.x = -0.35
		body.add_child(c)
		_crystals.append(c)


## Готовая модель (assets/models/city/kaiju.glb): масштабируем под нужный рост.
func _build_glb(inner: Node3D) -> void:
	var inst: Node3D = (load(GLB) as PackedScene).instantiate()
	inner.add_child(inst)
	var aabb := AABB()
	var first := true
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var a := (inst.global_transform.affine_inverse() * m.global_transform) * m.get_aabb() if m.is_inside_tree() else m.get_aabb()
		aabb = a if first else aabb.merge(a)
		first = false
	var k := HEIGHT / maxf(0.1, aabb.size.y)
	inst.scale = Vector3.ONE * k
	inst.position.y = -aabb.position.y * k
	_anim = inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _anim:
		for n in _anim.get_animation_list():
			if String(n).to_lower() in ["idle", "walk"]:
				_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	_cry_mat = Models.glow(Color("4ad8ff"), 2.5)
	_play("idle")


func _play(what: String) -> void:
	if _anim == null:
		return
	for n in _anim.get_animation_list():
		if what in String(n).to_lower():
			if _anim.current_animation != n:
				_anim.play(n, 0.2)
			return


func chest() -> Vector3:
	return global_position + Vector3(0, 3.0, 0)


func hit_center(_p: Vector3) -> Vector3:
	return global_position + Vector3(0, 2.6, 0)


func hit_radius() -> float:
	return 2.3


## Слабое место открыто: урон ×2,5; закрыто — шкура держит часть урона.
func _mult(at: Vector3) -> float:
	if weak_t > 0.0 and at.distance_to(_core.global_position) < 2.6:
		return 2.5
	return 0.6 if weak_t <= 0.0 else 1.0


func shot_hit(_s: Node, at: Vector3, d: float) -> void:
	_damage(d * _mult(at), at)


func take_hit(attacker: Node, d: float, _knock: Vector3, _launch: bool, _stun: float = 0.3) -> bool:
	if intro or hp <= 0.0 or invuln > 0.0:
		return false
	var at: Vector3 = (attacker as Node3D).global_position + Vector3(0, 1.4, 0) if attacker is Node3D else chest()
	var k := 2.5 if weak_t > 0.0 else 0.6
	if attacker is Hero and (attacker as Hero).state == S.SUPER:
		k = maxf(k, 1.0)
	_damage(d * k, at)
	return true


func _damage(d: float, at: Vector3) -> void:
	if intro or hp <= 0.0:
		return
	hp -= d
	flash_t = 0.08
	if d >= 18.0 and weak_t > 0.0:
		Fx.text(level, at + Vector3(0, 1.0, 0), "СЛАБОЕ МЕСТО!", Color("7af0ff"), 56, 0.6)
	level.on_boss_hp(self)
	if hp <= 0.0:
		hp = 0.0
		_defeat()
		return
	var st := 1 if hp > max_hp * 0.66 else (2 if hp > max_hp * 0.33 else 3)
	if st > stage:
		stage = st
		_start("roar")
		level.on_kaiju_stage(stage)


func _defeat() -> void:
	set_state(S.DEAD)
	_act = "fall"
	_act_t = 0.0
	_end_beam()
	Sfx.play("roar", 0.0)
	level.shake(1.0)
	for i in 6:
		get_tree().create_timer(i * 0.25, false).timeout.connect(func():
			if is_instance_valid(self):
				Fx.explosion(level, global_position + Vector3(randf_range(-2, 2), randf_range(1, 5), randf_range(-2, 2)), 2.5)
				Fx.debris(level, global_position + Vector3(0, 3, 0), Color("2f6a5a"), 10, 2.0)
				Sfx.play("boom", 0.1))
	get_tree().create_timer(1.6, false).timeout.connect(func():
		if is_instance_valid(self):
			Fx.burst(level, chest(), Color("7af0ff"), 8.0, 0.8)
			if level:
				level.on_enemy_died(self)
			queue_free())


func _start(a: String) -> void:
	_act = a
	_act_t = 0.0
	_hit_done = false
	vel = Vector3.ZERO


func _tick(dt: float) -> void:
	weak_t = maxf(0.0, weak_t - dt)
	_core_mat.emission_energy_multiplier = (4.0 + sin(anim_t * 12.0) * 2.0) if weak_t > 0.0 else 0.6
	_core.scale = Vector3.ONE * (1.25 if weak_t > 0.0 else 0.9)
	_weak_label.visible = weak_t > 0.0 and int(anim_t * 4.0) % 2 == 0
	if _cry_mat:
		_cry_mat.emission_energy_multiplier = 2.5 + sin(anim_t * 3.0) * 0.8 + (2.0 if stage == 3 else 0.0)
		_cry_mat.emission = Color("4ad8ff") if stage < 3 else Color("ff5a3a")
	_wave_tick(dt)
	if state == S.DEAD:
		_pose(dt)
		return
	if intro:
		# идёт к площади, круша дома на пути
		var to := _goal - global_position
		to.y = 0
		if to.length() > 0.5:
			vel = to.normalized() * 6.0
			model.rotation.y = lerp_angle(model.rotation.y, atan2(to.x, to.z), dt * 3.0)
			if smash.is_valid():
				smash.call(global_position, 3.2)
			if int(anim_t * 1.5) != int((anim_t - dt) * 1.5):
				level.shake(0.25)
				Sfx.play("land", 0.0, -2.0)
		else:
			vel = Vector3.ZERO
		_pose(dt)
		return
	_act_t += dt
	var tgt: Fighter = level.nearest_hero(self)
	var fast := 1.35 if stage == 3 else 1.0
	match _act:
		"":
			_next_t -= dt * fast
			if tgt:
				var to := tgt.global_position - global_position
				to.y = 0
				var dist := to.length()
				model.rotation.y = lerp_angle(model.rotation.y, atan2(to.x, to.z), dt * 2.0)
				vel = to.normalized() * speed * fast if dist > 5.0 else Vector3.ZERO
				if _next_t <= 0.0:
					_next_t = randf_range(1.6, 2.6) / fast
					_pick_attack(dist)
			else:
				vel = Vector3.ZERO
		"stomp":
			_stomp(dt, tgt)
		"tail":
			_tail(dt)
		"breath":
			_breath(dt, tgt)
		"charge":
			_charge(dt, tgt)
		"roar":
			vel = Vector3.ZERO
			if _act_t < 0.05:
				Sfx.play("roar", 0.0)
				level.shake(0.8)
			if _act_t > 0.8 and not _hit_done:
				_hit_done = true
				if stage >= 2:
					var n := 3 if stage == 2 else 4
					level.kaiju_summon(n)
			if _act_t > 1.8:
				_act = ""
	if smash.is_valid() and vel.length() > 0.5:
		smash.call(global_position, 2.6)
	_pose(dt)


func _pick_attack(dist: float) -> void:
	var opts := ["stomp", "stomp", "tail"]
	if dist > 7.0:
		opts.append("charge")
	if stage >= 2:
		opts.append("breath")
		opts.append("breath")
	if stage >= 2 and _summons < stage - 1 and randf() < 0.35:
		_summons += 1
		_start("roar")
		return
	_start(opts[randi() % opts.size()])


## Топот: лапа вверх (круг-предупреждение), удар — по земле бежит ударная волна.
func _stomp(_dt: float, _tgt: Fighter) -> void:
	vel = Vector3.ZERO
	var wind := 0.9 if stage < 3 else 0.65
	if _act_t < 0.05:
		Fx.warn_circle(level, global_position, 4.0, wind)
		_stomp_side = -_stomp_side
	if _act_t >= wind and not _hit_done:
		_hit_done = true
		level.shake(0.9)
		Sfx.play("boom", 0.0)
		Fx.dust(level, global_position, 30, 0.6)
		Fx.ring(level, global_position, Color("ffb050"), 4.0, 0.4)
		for h in level.heroes_in_radius(global_position, 3.6):
			if h.on_ground():
				h.take_hit(self, dmg * float(Game.diff().enemy_dmg), Vector3(signf(h.global_position.x - global_position.x + 0.01) * 9.0, 8.0, 0), true)
		_wave_r = 3.0
		_wave_center = global_position
		_wave_hit.clear()
		weak_t = 3.0
		if stage == 3 and _act_t < 2.0:
			# в ярости — второй удар через полсекунды
			_hit_done = false
			_act_t = wind - 0.55
			return
	if _act_t > wind + 1.4:
		_act = ""


## Ударная волна бежит кольцом — тоботы на земле должны её перепрыгнуть.
func _wave_tick(dt: float) -> void:
	if _wave_r < 0.0:
		return
	_wave_r += dt * 9.0
	if int(_wave_r * 3.0) != int((_wave_r - dt * 9.0) * 3.0):
		Fx.ring(level, _wave_center + Vector3(0, 0.05, 0), Color("ff9a3a"), _wave_r, 0.22)
	for h in level._targets():
		if _wave_hit.has(h):
			continue
		var d: float = Vector2(h.global_position.x - _wave_center.x, h.global_position.z - _wave_center.z).length()
		if absf(d - _wave_r) < 0.6 and h.global_position.y < 0.5:
			_wave_hit[h] = true
			h.take_hit(self, 9.0 * float(Game.diff().enemy_dmg), Vector3(signf(h.global_position.x - _wave_center.x + 0.01) * 6.0, 7.0, 0), true)
	if _wave_r > 12.0:
		_wave_r = -1.0


## Удар хвостом: оранжевая дуга-предупреждение, потом разворот на месте.
func _tail(_dt: float) -> void:
	vel = Vector3.ZERO
	if _act_t < 0.05:
		Fx.warn_circle(level, global_position, 5.5, 0.8)
		Fx.text(level, global_position + Vector3(0, 7.0, 0), "ХВОСТ!", Color("ffb050"), 64, 0.7)
	if _act_t > 0.8 and _act_t < 1.4:
		model.rotation.y += get_physics_process_delta_time() * TAU / 0.6
		if not _hit_done and _act_t > 1.0:
			_hit_done = true
			Sfx.play("whoosh", 0.0)
			level.shake(0.4)
			for h in level.heroes_in_radius(global_position, 5.5):
				if h.global_position.y < 1.2:
					h.take_hit(self, 12.0 * float(Game.diff().enemy_dmg), Vector3(signf(h.global_position.x - global_position.x + 0.01) * 10.0, 7.0, 0), true)
	if _act_t > 1.9:
		_act = ""


## Энергетическое дыхание: голова светится, на земле — линия-предупреждение, потом луч
## медленно ведёт вдоль линии.
func _breath(dt: float, tgt: Fighter) -> void:
	vel = Vector3.ZERO
	var charge := 1.1 if stage < 3 else 0.8
	if _act_t < 0.05:
		var to := (tgt.global_position - global_position) if tgt else Vector3(0, 0, 1)
		_beam_dir = atan2(to.x, to.z) - 0.35
		model.rotation.y = _beam_dir
		Sfx.play("energy", 0.0)
		Fx.text(level, global_position + Vector3(0, 7.5, 0), "ЛУЧ! ПРЯЧЬСЯ!", Color("7af0ff"), 64, 1.0)
		_beam_warn = MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.4, 0.02, 16.0)
		_beam_warn.mesh = bm
		_beam_warn.material_override = Models.glow(Color(1.0, 0.2, 0.15, 0.35), 1.5)
		level.add_child(_beam_warn)
	var mouth := global_position + Vector3(sin(model.rotation.y) * 2.6, 4.6, cos(model.rotation.y) * 2.6)
	if _act_t < charge:
		if _beam_warn:
			var dir := Vector3(sin(_beam_dir + 0.35), 0, cos(_beam_dir + 0.35))
			_beam_warn.global_position = global_position + dir * 9.0 + Vector3(0, 0.04, 0)
			_beam_warn.rotation.y = _beam_dir + 0.35
		if int(_act_t * 20.0) % 2 == 0:
			Fx.particles(level, mouth, Color("7af0ff"), 3, 2.0, 0.3, 0.12, 0.0)
		return
	if _beam_warn:
		_beam_warn.queue_free()
		_beam_warn = null
	var sweep := 1.8
	var k := clampf((_act_t - charge) / sweep, 0.0, 1.0)
	var ang := _beam_dir + k * 0.7
	model.rotation.y = ang
	var dir2 := Vector3(sin(ang), 0, cos(ang))
	var end := global_position + dir2 * 17.0
	if _beam == null:
		_beam = Fx.beam(level, Color("7af0ff"))
		_beam.scale = Vector3(3.0, 1.0, 3.0)
	Fx.place_beam(_beam, mouth, end + Vector3(0, 0.3, 0))
	if int(_act_t * 15.0) % 2 == 0:
		Fx.particles(level, end + Vector3(0, 0.4, 0), Color("bff8ff"), 4, 4.0, 0.3, 0.1)
		level.shake(0.12)
	for h in level._targets():
		var p: Vector3 = h.global_position - global_position
		p.y = 0
		var along := p.dot(dir2)
		var side := (p - dir2 * along).length()
		if along > 1.0 and along < 17.0 and side < 1.1 and h.invuln <= 0.0:
			h.take_hit(self, 10.0 * float(Game.diff().enemy_dmg), dir2 * 8.0 + Vector3(0, 6, 0), true)
	if smash.is_valid():
		smash.call(end, 2.0)
	if _act_t > charge + sweep:
		_end_beam()
		weak_t = 3.5
		_act = ""


func _end_beam() -> void:
	if _beam:
		_beam.queue_free()
		_beam = null
	if _beam_warn:
		_beam_warn.queue_free()
		_beam_warn = null


func _charge(_dt: float, tgt: Fighter) -> void:
	if _act_t < 0.6:
		vel = Vector3.ZERO
		if _act_t < 0.05:
			Fx.text(level, global_position + Vector3(0, 7.0, 0), "РЫВОК!", Color("ff7a5a"), 64, 0.6)
			if tgt:
				var to := tgt.global_position - global_position
				_goal = global_position + to.normalized() * minf(to.length() + 3.0, 14.0)
		return
	var to2 := _goal - global_position
	to2.y = 0
	if to2.length() < 0.8 or _act_t > 3.0:
		_act = ""
		vel = Vector3.ZERO
		level.shake(0.4)
		return
	vel = to2.normalized() * 9.0
	model.rotation.y = atan2(to2.x, to2.z)
	for h in level.heroes_in_radius(global_position, 2.6):
		if h.invuln <= 0.0 and h.global_position.y < 1.5:
			h.take_hit(self, 13.0 * float(Game.diff().enemy_dmg), vel.normalized() * 9.0 + Vector3(0, 7, 0), true)


## Анимация своей модели: шаги, качание хвоста, пасть, наклоны.
func _pose(dt: float) -> void:
	if _anim:
		match _act:
			"stomp", "charge":
				_play("attack")
			"breath", "roar":
				_play("roar")
			_:
				_play("walk" if vel.length() > 0.5 else "idle")
		return
	if _rig.is_empty():
		return
	var walk := vel.length() > 0.5
	var t := anim_t * (3.0 if _act == "charge" else 1.8)
	var body: Node3D = _rig.body
	var head: Node3D = _rig.head
	var jaw: Node3D = _rig.jaw
	var ll: Node3D = _rig.leg_l
	var lr: Node3D = _rig.leg_r
	var sw := sin(t) * (0.35 if walk else 0.0)
	ll.rotation.x = lerpf(ll.rotation.x, sw, dt * 8.0)
	lr.rotation.x = lerpf(lr.rotation.x, -sw, dt * 8.0)
	body.position.y = 2.6 + (absf(sin(t)) * 0.15 if walk else sin(anim_t * 1.5) * 0.05)
	var jaw_open := 0.05
	var head_x := 0.0
	var body_x := 0.0
	match _act:
		"stomp":
			var up := clampf(_act_t / 0.6, 0.0, 1.0) if not _hit_done else 0.0
			var leg := ll if _stomp_side > 0 else lr
			leg.rotation.x = -up * 0.9
			body_x = -up * 0.12
		"breath":
			jaw_open = 0.7
			head_x = 0.35
			body_x = 0.12
		"roar":
			jaw_open = 0.8 if _act_t < 1.4 else 0.1
			head_x = -0.4
		"tail":
			body_x = 0.1
	if state == S.DEAD:
		body.rotation.z = lerpf(body.rotation.z, 1.3, dt * 2.0)
		body.position.y = lerpf(body.position.y, 1.2, dt * 2.0)
	jaw.rotation.x = lerpf(jaw.rotation.x, jaw_open, dt * 10.0)
	head.rotation.x = lerpf(head.rotation.x, head_x, dt * 6.0)
	body.rotation.x = lerpf(body.rotation.x, body_x, dt * 6.0)
	var tail: Array = _rig.tail
	for i in tail.size():
		(tail[i] as Node3D).rotation.y = sin(anim_t * 1.6 - i * 0.6) * 0.18
		(tail[i] as Node3D).rotation.x = 0.06


func _integrate(dt: float) -> void:
	position += Vector3(vel.x, 0, vel.z) * dt
	position.y = 0.0
	if level and not intro:
		level.clamp_fighter(self)


func _visuals(dt: float) -> void:
	if flash_t > 0.0:
		flash_t -= dt
		for m in _meshes:
			m.material_overlay = _flash_mat
	elif _meshes.size() > 0 and _meshes[0].material_overlay != null:
		for m in _meshes:
			m.material_overlay = null
	if shadow:
		shadow.scale = Vector3(4.0, 1, 5.0)
	if laugh_label:
		laugh_label.visible = false


func _exit_tree() -> void:
	_end_beam()
