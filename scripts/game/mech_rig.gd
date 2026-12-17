class_name MechRig
extends Node3D
## Детальный робот со скелетом и настоящими анимациями движения.
## Модель: "X-12 Mech" (https://skfb.ly/FFIp) автора DroneMaster, лицензия CC BY 4.0.
## Скелет и движения сделаны в Mixamo, каждая деталь привязана к одной кости целиком,
## поэтому броня не гнётся и не растягивается.
##
## Игра по-прежнему зовёт Models.pose(parts, имя_позы, ...): здесь имя позы
## превращается в нужный кусок анимации. Удары не проигрываются «как есть»,
## а растягиваются под длительность удара в игре, чтобы кулак попадал ровно в момент урона.

const SCENES := {
	"x12": "res://assets/models/x12_mech.glb",
	"x12_noshield": "res://assets/models/x12_mech_noshield.glb",   # тот же робот без щита (тобот Y)
	# готовые модели со Sketchfab (авторы и лицензии — в assets/models/CREDITS.md);
	# скелет из Mixamo, движения перенесены с X-12, цвет меняет шейдер robot_recolor
	"t_heavy": "res://assets/models/robots/t_heavy.glb",
	"x_armor": "res://assets/models/robots/x_armor.glb",
	"z_bulky": "res://assets/models/robots/z_bulky.glb",
	"pi_warrior": "res://assets/models/robots/pi_warrior.glb",
	"h_winged": "res://assets/models/robots/h_winged.glb",
	"d_light": "res://assets/models/robots/d_light.glb",
	"patrol": "res://assets/models/robots/patrol.glb",
	"medic": "res://assets/models/robots/medic.glb",
	"b_tank": "res://assets/models/robots/b_tank.glb",
	"r_train": "res://assets/models/robots/r_train.glb",
	"cowgirl": "res://assets/models/robots/cowgirl.glb",
	# Тобот Твинс: братья-близнецы — один и тот же робот (Battle Mech, Nilo AI) в синем и красном
	"twin_blue": "res://assets/models/robots/twin.glb",
	"twin_red": "res://assets/models/robots/twin.glb",
	# Большой тобот (интеграция). Пока своей модели нет — детальный робот X-12 в цветах команды.
	# Когда появится assets/models/giant/giant_mech.glb (со скелетом и клипами Mixamo:
	# idle, walk, run, punch, punch2, kick, jump, hurt, down, getup, cheer) — он подхватится сам.
	"giant": "res://assets/models/robots/centurion.glb",
	# соединённые братья Твинс — тот же тяжёлый Centurion, левая половина синяя, правая красная
	"twins_combo": "res://assets/models/robots/centurion.glb",
	# Тобот A (Robot Police Unit, Jungle Jim): чёрная модель, красится «градиентом» в тёмно-синий и белый
	"a_sleek": "res://assets/models/robots/a_sleek.glb",
	# злодеи: обезьяны и лавовый монстр (свои текстуры, движения те же, что у роботов)
	"m_chimp": "res://assets/models/monkeys/chimp.glb",
	"m_simio": "res://assets/models/monkeys/simio.glb",
	"m_macaque": "res://assets/models/monkeys/macaque.glb",
	"m_trooper": "res://assets/models/monkeys/trooper.glb",
	"m_orangutan": "res://assets/models/monkeys/orangutan.glb",
	"m_muscular": "res://assets/models/monkeys/muscular.glb",
	"m_lava": "res://assets/models/monkeys/lava_monster.glb",
}
## Насколько подкрашивать белые и серые детали вторым цветом героя (0 — не трогать).
## Порог «цветности» текстуры, с которого деталь перекрашивается (для блёклых моделей ниже).
const SAT := {"twin_blue": [0.05, 0.16], "twin_red": [0.05, 0.16], "twins_combo": [0.08, 0.22], "giant": [0.08, 0.22]}
## Чёрные модели: тёмное -> основной цвет героя, светлое -> второй цвет.
## [сила, порог от, порог до, делить по шероховатости]
const GRAD := {"a_sleek": [0.9, 0.305, 0.315, true]}
const WHITE_TINT := {"twin_blue": 0.5, "twin_red": 0.5, "twins_combo": 0.3, "giant": 0.3, "pi_warrior": 0.55, "d_light": 0.0, "h_winged": 0.0, "b_tank": 0.5, "patrol": 0.35}
## Какая яркость текстуры станет «чистым» цветом героя (для светлых пастельных моделей).
const LUM_REF := {"z_bulky": 0.62, "cowgirl": 0.3, "twin_blue": 0.35, "twin_red": 0.35, "twins_combo": 0.3, "giant": 0.3}
const FPS := 30.0
const BLEND := 0.12
const MODEL_SCALE := 1.3

# поза -> [анимация, режим, параметры]
#  loop  — играет по кругу со своей скоростью
#  prog  — кадр зависит от прогресса действия: [начало, кадр удара, конец]
#  hold  — замереть на кадре
const MAP := {
	"idle": ["idle", "loop", 1.0],
	"walk": ["walk", "loop", 1.6],
	"run": ["run", "loop", 1.3],
	"punch": ["punch", "prog", [4, 16, 30]],
	"punch2": ["punch2", "prog", [21, 35, 50]],
	"kick": ["kick", "prog", [6, 20, 36]],
	"throw": ["punch2", "prog", [21, 35, 50]],
	"uppercut": ["punch2", "prog", [21, 35, 50]],
	"airkick": ["kick", "hold", 20],
	"spin": ["kick", "hold", 20],
	"jump": ["jump", "prog", [16, 18, 22]],
	"fall": ["jump", "hold", 25],
	"hurt": ["hurt", "prog", [2, 10, 26]],
	"air": ["down", "prog", [6, 14, 22]],
	"down": ["down", "prog", [18, 30, 46]],
	"crouch": ["getup", "prog", [34, 55, 72]],
	"cheer": ["cheer", "loop", 1.0],
	# позы злодеев
	"windup": ["punch2", "hold", 26],
	"slam": ["punch", "prog", [4, 16, 30]],
	"laugh": ["cheer", "loop", 1.4],
}
const LOOPS := ["idle", "walk", "run", "cheer"]

static var _scenes := {}
static var _fixed := {}

var ap: AnimationPlayer
var sk: Skeleton3D
var _cur := ""
var _carry_arms := []   # [[индекс кости, поворот]] — руки подняты над головой (держит бомбу)
var _last_us := 0


static func build(root: Node3D, d: Dictionary) -> Dictionary:
	var r := MechRig.new()
	root.add_child(r)
	r._setup(d)
	return {"mech": r, "chest": r, "hand_r": r, "hips": r}


func _setup(d: Dictionary) -> void:
	var key: String = d.get("rig", "x12")
	if not _scenes.has(key):
		_scenes[key] = load(SCENES[key])
	var inst: Node = (_scenes[key] as PackedScene).instantiate()
	add_child(inst)
	inst.scale = Vector3.ONE * MODEL_SCALE * float(d.get("scale", 1.0))
	ap = inst.find_child("AnimationPlayer", true, false)
	sk = inst.find_child("Skeleton3D", true, false)
	if not _fixed.has(SCENES[key]):
		_fixed[SCENES[key]] = true
		_fix_clips()
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_recolor(inst, d)
	_prepare_carry()
	_last_us = Time.get_ticks_usec()
	pose("idle", 0.0, 0.0)


## Готовим клипы один раз: зацикливание и убираем лишние сдвиги тела,
## потому что прыжок и отлёт при ударе игра делает сама.
func _fix_clips() -> void:
	for n in LOOPS:
		ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	for n in ["down", "jump", "hurt", "getup", "punch", "kick"]:
		var a := ap.get_animation(n)
		for ti in a.get_track_count():
			if a.track_get_type(ti) != Animation.TYPE_POSITION_3D:
				continue
			if not String(a.track_get_path(ti)).ends_with(":Hips"):
				continue
			var p0: Vector3 = a.track_get_key_value(ti, 0)
			for k in a.track_get_key_count(ti):
				var p: Vector3 = a.track_get_key_value(ti, k)
				if n == "down" or n == "hurt" or n == "getup":
					p.x = p0.x
					p.z = p0.z
				elif n == "jump":
					p.x = p0.x
					p.z = p0.z
					p.y = minf(p.y, p0.y)
				else:
					# короткий выпад вперёд оставляем, но вполовину
					p.x = lerpf(p0.x, p.x, 0.5)
					p.z = lerpf(p0.z, p.z, 0.5)
				a.track_set_key_value(ti, k, p)


static var _recolor_cache := {}


## Новые модели: каждый материал меняем на шейдер, который перекрашивает яркие места
## текстуры в основной цвет героя, а чёрное/серое/белое оставляет.
func _recolor_shader(inst: Node, d: Dictionary, key: String) -> void:
	var sh: Shader = load("res://shaders/robot_recolor.gdshader")
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for i in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(i) as BaseMaterial3D
			if src == null:
				continue
			var ck := "%s|%s|%d|%s|%s|%s|%s|%d" % [key, m.name, i, String(d.id), (d.primary as Color).to_html(),
				(d.get("secondary", Color.WHITE) as Color).to_html(), (d.get("accent", Color.WHITE) as Color).to_html(), int(d.get("split", 0))]
			if not _recolor_cache.has(ck):
				var sm := ShaderMaterial.new()
				sm.shader = sh
				sm.set_shader_parameter("albedo", src.albedo_color)
				if src.albedo_texture:
					sm.set_shader_parameter("albedo_tex", src.albedo_texture)
				if src.normal_enabled and src.normal_texture:
					sm.set_shader_parameter("use_normal", true)
					sm.set_shader_parameter("normal_tex", src.normal_texture)
				if src.metallic_texture:
					sm.set_shader_parameter("use_mr", true)
					sm.set_shader_parameter("mr_tex", src.metallic_texture)
				sm.set_shader_parameter("metallic", src.metallic)
				sm.set_shader_parameter("roughness", src.roughness)
				sm.set_shader_parameter("primary", d.primary)
				sm.set_shader_parameter("white_tint", (d.primary as Color).lerp(Color.WHITE, 0.45))
				sm.set_shader_parameter("white_amount", float(WHITE_TINT.get(key, 0.0)))
				sm.set_shader_parameter("lum_ref", float(LUM_REF.get(key, -1.0)))
				if GRAD.has(key):
					sm.set_shader_parameter("grad_amount", float(GRAD[key][0]))
					sm.set_shader_parameter("grad_dark", d.primary)
					sm.set_shader_parameter("grad_light", d.get("secondary", Color.WHITE))
					sm.set_shader_parameter("grad_lo", float(GRAD[key][1]))
					sm.set_shader_parameter("grad_hi", float(GRAD[key][2]))
					sm.set_shader_parameter("grad_by_rough", GRAD[key].size() > 3 and bool(GRAD[key][3]))
				if int(d.get("split", 0)) > 0:
					sm.set_shader_parameter("split_mode", int(d.split))
					sm.set_shader_parameter("color_b", d.get("secondary", d.primary))
					sm.set_shader_parameter("color_c", d.get("accent", d.primary))
				if SAT.has(key):
					sm.set_shader_parameter("sat_lo", float(SAT[key][0]))
					sm.set_shader_parameter("sat_hi", float(SAT[key][1]))
				_recolor_cache[ck] = sm
			m.set_surface_override_material(i, _recolor_cache[ck])


## Злодеи оставляют свои текстуры; огненные варианты подкрашиваются и светятся.
func _tint(inst: Node, d: Dictionary, key: String) -> void:
	if d.has("frost"):
		_frost(inst, d, key)
		return
	if not d.has("tint"):
		return
	var tint: Color = d.tint
	var glow: Color = d.get("glow", Color.BLACK)
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for i in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(i) as BaseMaterial3D
			if src == null:
				continue
			var ck := "%s|%s|%d|%s" % [key, m.name, i, tint.to_html()]
			if not _recolor_cache.has(ck):
				var t := src.duplicate() as BaseMaterial3D
				t.albedo_color = src.albedo_color * tint
				if glow != Color.BLACK:
					t.emission_enabled = true
					t.emission = glow
					t.emission_energy_multiplier = 0.22
				_recolor_cache[ck] = t
			m.set_surface_override_material(i, _recolor_cache[ck])


## Ледяные злодеи (уровень 5): шерсть светлеет до снежно-голубой, края светятся холодом.
func _frost(inst: Node, d: Dictionary, key: String) -> void:
	var sh: Shader = load("res://shaders/frost_tint.gdshader")
	var amount := float(d.frost)
	var fc: Color = d.get("frost_color", Color(0.82, 0.93, 1.0))
	var glow: Color = d.get("glow", Color(0.25, 0.6, 1.0))
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for i in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(i) as BaseMaterial3D
			if src == null:
				continue
			var ck := "frost|%s|%s|%d|%s|%s" % [key, m.name, i, amount, fc.to_html()]
			if not _recolor_cache.has(ck):
				var sm := ShaderMaterial.new()
				sm.shader = sh
				sm.set_shader_parameter("albedo", src.albedo_color)
				if src.albedo_texture:
					sm.set_shader_parameter("albedo_tex", src.albedo_texture)
					sm.set_shader_parameter("has_tex", true)
				sm.set_shader_parameter("frost", fc)
				sm.set_shader_parameter("amount", amount)
				sm.set_shader_parameter("glow", glow)
				sm.set_shader_parameter("glow_energy", float(d.get("glow_energy", 0.4)))
				_recolor_cache[ck] = sm
			m.set_surface_override_material(i, _recolor_cache[ck])


func _recolor(inst: Node, d: Dictionary) -> void:
	var rig_key: String = d.get("rig", "x12")
	if rig_key.begins_with("m_"):
		_tint(inst, d, rig_key)
		return
	if not rig_key.begins_with("x12"):
		_recolor_shader(inst, d, rig_key)
		return
	var P: Color = d.primary
	var S: Color = d.secondary
	var A: Color = d.get("accent", S)
	var by_name := {
		"Mater01": Models.paint(P), "Corroga": Models.paint(P), "FrontCol": Models.paint(P),
		"Materia": Models.paint(S),
		"Mater03": Models.paint(A),
		"Mater02": Models.mat(Color("5a606a"), 0.75, 0.38),
		"Corro01": Models.mat(Color("6c727c"), 0.8, 0.34),
		"Mater04": Models.mat(Color("2a2d33"), 0.8, 0.3),
		"Black": Models.mat(Color("1c1e22"), 0.7, 0.35),
		"Black_1": Models.mat(Color("23262c"), 0.8, 0.3),
		"Foregrou": Models.mat(Color("1c1e22"), 0.7, 0.35),
		"Low_E_G": Models.glow(d.eye, 1.2),
		"Purple": Models.glow(d.eye, 1.2),
	}
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for i in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(i)
			var key := src.resource_name if src else ""
			if by_name.has(key):
				m.set_surface_override_material(i, by_name[key])


## Поза рук «несёт бомбу над головой»: берём руки из кадра победы (руки вверх),
## а ногами робот в это время идёт или стоит как обычно — не скользит.
func _prepare_carry() -> void:
	if sk == null or not ap.has_animation("cheer"):
		return
	var a := ap.get_animation("cheer")
	for b in ["LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand", "RightShoulder", "RightArm", "RightForeArm", "RightHand"]:
		var bi := sk.find_bone(b)
		if bi < 0:
			continue
		for ti in a.get_track_count():
			if a.track_get_type(ti) == Animation.TYPE_ROTATION_3D and String(a.track_get_path(ti)).ends_with(":" + b):
				_carry_arms.append([bi, a.rotation_track_interpolate(ti, 40.0 / FPS)])
				break


## t — время или фаза шага, p — прогресс действия 0..1 (как у остальных моделей).
func pose(pname: String, t: float, p: float, _k: float = 1.0) -> void:
	if pname == "carry" or pname == "carry_walk":
		_pose_clip("walk" if pname == "carry_walk" else "idle", t, p)
		for ba in _carry_arms:
			sk.set_bone_pose_rotation(ba[0], ba[1])
		return
	_pose_clip(pname, t, p)


func _pose_clip(pname: String, t: float, p: float) -> void:
	var now := Time.get_ticks_usec()
	var dt := clampf((now - _last_us) / 1000000.0, 0.0, 0.1)
	_last_us = now
	var m: Array = MAP.get(pname, MAP["idle"])
	var clip: String = m[0]
	var a := ap.get_animation(clip)
	var time := 0.0
	match String(m[1]):
		"loop":
			time = fposmod(t * float(m[2]), a.length)
		"hold":
			time = float(m[2]) / FPS
		"prog":
			var f: Array = m[2]
			# кадр удара приходится примерно на 37% длительности действия в игре
			var fr := 0.0
			if p < 0.37:
				fr = lerpf(f[0], f[1], p / 0.37)
			else:
				fr = lerpf(f[1], f[2], (p - 0.37) / 0.63)
			time = fr / FPS
	time = clampf(time, 0.0, a.length)
	if clip != _cur:
		ap.play(clip, BLEND if _cur != "" else 0.0, 0.0)
		_cur = clip
	ap.seek(time, false)
	ap.advance(dt)


## Для робота-слияния: высота «пояса» в мире (ниже — ноги цвета третьего героя).
func set_split_height(y: float) -> void:
	for mi in find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for i in m.mesh.get_surface_count():
			var sm := m.get_surface_override_material(i) as ShaderMaterial
			if sm:
				sm.set_shader_parameter("split_y_world", y)
