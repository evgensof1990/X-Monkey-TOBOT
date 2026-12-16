class_name Pickup
extends Node3D
## Предметы для подбора в раундах 6 и 7: оружие, бонусы, монетки и вещи для заданий.
## Подобрать — просто подойти (или подплыть). Над каждым предметом крутится понятная иконка.
##
## Бонусы:
## * medkit — аптечка (лечит), shield — щит на 10 секунд, speed — ускорение на 8 секунд,
## * magnet — магнит: монетки сами летят к тоботу 12 секунд,
## * charge — заряд интеграции: шкала соединения и суперудара заполняется,
## * coin — монетка (+50 очков), air — пузырь воздуха (кислород под водой).
## Вещи для заданий (part, pearl, key, chest...) сообщают уровню через on_pickup().

const BONUS := {
	"medkit": {"name": "АПТЕЧКА", "col": Color("5aff7a")},
	"shield": {"name": "ЩИТ", "col": Color("6ad8ff")},
	"speed": {"name": "УСКОРЕНИЕ", "col": Color("ffe14a")},
	"magnet": {"name": "МАГНИТ", "col": Color("ff5a5a")},
	"charge": {"name": "ЗАРЯД ИНТЕГРАЦИИ", "col": Color("ffb020")},
	"coin": {"name": "", "col": Color("ffd23a")},
	"air": {"name": "", "col": Color("bff2ff")},
}

var level: Node
var kind := "coin"          # "weapon", бонус или вещь задания
var weapon := ""
var t := 0.0
var base_y := 0.0
var radius := 1.1
var model: Node3D
var tag := ""               # для заданий: к какому заданию относится
var life := -1.0
var vel := Vector3.ZERO

static var _coin_mesh: CylinderMesh
static var _coin_mat: StandardMaterial3D


static func spawn(lv: Node, k: String, at: Vector3, opts: Dictionary = {}) -> Pickup:
	var p := Pickup.new()
	p.level = lv
	p.kind = k
	p.weapon = String(opts.get("weapon", ""))
	p.tag = String(opts.get("tag", ""))
	p.life = float(opts.get("life", -1.0))
	p.process_mode = Node.PROCESS_MODE_PAUSABLE
	lv.add_child(p)
	p.global_position = at
	p.base_y = at.y
	p._build()
	if lv.get("loot") != null:
		lv.loot.append(p)
	return p


func _build() -> void:
	model = Node3D.new()
	add_child(model)
	match kind:
		"weapon":
			var d: Dictionary = WeaponKit.DEFS[weapon]
			var c: Color = d.col
			Models.box(model, Vector3(0.9, 0.55, 0.6), Vector3(0, 0.5, 0), Models.mat(Color("2a2e38"), 0.7, 0.35), Vector3.ZERO, 0.08)
			Models.box(model, Vector3(0.94, 0.1, 0.64), Vector3(0, 0.5, 0), Models.glow(c, 3.0))
			_icon(model, weapon, c, Vector3(0, 1.25, 0))
			_label(String(d.short), c, 1.85)
		"medkit":
			Models.build_medkit(model)
		"shield":
			Models.sph(model, 0.42, Vector3(0, 0.8, 0), Models.glow(Color(0.4, 0.85, 1.0, 0.45), 2.0))
			Models.torus(model, 0.36, 0.46, Vector3(0, 0.8, 0), Models.glow(Color("6ad8ff"), 3.0), Vector3(PI / 2, 0, 0))
			_label("ЩИТ", BONUS.shield.col, 1.55)
		"speed":
			for i in 3:
				Models.box(model, Vector3(0.12, 0.5, 0.12), Vector3(-0.25 + i * 0.25, 0.8, 0), Models.glow(Color("ffe14a"), 3.0), Vector3(0, 0, -0.5))
			_label("СКОРОСТЬ", BONUS.speed.col, 1.55)
		"magnet":
			Models.torus(model, 0.25, 0.4, Vector3(0, 0.85, 0), Models.paint(Color("e83a3a")), Vector3(0, 0, 0))
			Models.box(model, Vector3(0.16, 0.22, 0.16), Vector3(-0.32, 0.62, 0), Models.mat(Color("d8dce4"), 0.9, 0.2))
			Models.box(model, Vector3(0.16, 0.22, 0.16), Vector3(0.32, 0.62, 0), Models.mat(Color("d8dce4"), 0.9, 0.2))
			_label("МАГНИТ", BONUS.magnet.col, 1.55)
		"charge":
			Models.box(model, Vector3(0.3, 0.6, 0.3), Vector3(0, 0.85, 0), Models.glow(Color("ffb020"), 3.0), Vector3(0, 0, 0.4))
			Models.box(model, Vector3(0.3, 0.6, 0.3), Vector3(0.05, 0.85, 0), Models.glow(Color("fff27a"), 3.0), Vector3(0, 0, -0.4))
			_label("ЗАРЯД", BONUS.charge.col, 1.55)
		"coin":
			if _coin_mesh == null:
				_coin_mesh = CylinderMesh.new()
				_coin_mesh.top_radius = 0.28
				_coin_mesh.bottom_radius = 0.28
				_coin_mesh.height = 0.07
				_coin_mesh.radial_segments = 16
				_coin_mat = Models.mat(Color("ffcf2a"), 0.9, 0.2, 0.4)
			var mi := MeshInstance3D.new()
			mi.mesh = _coin_mesh
			mi.material_override = _coin_mat
			mi.rotation.x = PI / 2
			mi.position.y = 0.7
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			model.add_child(mi)
			radius = 0.9
		"air":
			Models.sph(model, 0.4, Vector3(0, 0, 0), Models.glow(Color(0.75, 0.95, 1.0, 0.35), 1.5))
			Models.sph(model, 0.1, Vector3(-0.15, 0.18, 0.25), Models.glow(Color(1, 1, 1, 0.8), 2.0))
			radius = 1.0
		"part":
			Models.cyl(model, 0.3, 0.16, Vector3(0, 0.7, 0), Models.mat(Color("c8ccd6"), 0.9, 0.25), Vector3(PI / 2, 0, 0))
			for i in 6:
				var a := i * TAU / 6.0
				Models.box(model, Vector3(0.12, 0.12, 0.16), Vector3(cos(a) * 0.34, 0.7 + sin(a) * 0.34, 0), Models.mat(Color("c8ccd6"), 0.9, 0.25), Vector3(0, 0, a))
			Models.sph(model, 0.1, Vector3(0, 0.7, 0.1), Models.glow(Color("ffe14a"), 3.0))
			_label("ДЕТАЛЬ", Color("ffe14a"), 1.5)
		"pearl":
			Models.sph(model, 0.32, Vector3(0, 0, 0), Models.mat(Color("f4f0ff"), 0.4, 0.08, 0.6))
			Models.sph(model, 0.5, Vector3(0, 0, 0), Models.glow(Color(0.9, 0.8, 1.0, 0.3), 2.0))
			_label("ЖЕМЧУЖИНА", Color("e8d8ff"), 0.9)
		"chest":
			Models.box(model, Vector3(1.0, 0.6, 0.7), Vector3(0, 0.3, 0), Models.tex_mat("wood", Color(0.75, 0.5, 0.3)), Vector3.ZERO, 0.05)
			Models.box(model, Vector3(1.04, 0.3, 0.74), Vector3(0, 0.72, 0), Models.tex_mat("wood", Color(0.7, 0.45, 0.28)), Vector3.ZERO, 0.1)
			Models.box(model, Vector3(1.06, 0.08, 0.1), Vector3(0, 0.6, 0.33), Models.mat(Color("e0b030"), 0.9, 0.25))
			Models.box(model, Vector3(0.16, 0.2, 0.06), Vector3(0, 0.55, 0.38), Models.mat(Color("e0b030"), 0.9, 0.25))
			Models.sph(model, 0.7, Vector3(0, 0.5, 0), Models.glow(Color(1.0, 0.85, 0.3, 0.18), 2.0))
			_label("СУНДУК", Color("ffd23a"), 1.5)
			radius = 1.4
		_:
			Models.sph(model, 0.3, Vector3(0, 0.7, 0), Models.glow(Color("ffe14a"), 3.0))


static func _icon(parent: Node3D, id: String, c: Color, at: Vector3) -> void:
	var root := Models.pivot(parent, at, "icon")
	var g := Models.glow(c, 3.0)
	var m := Models.mat(Color("d8dce4"), 0.8, 0.25)
	match id:
		"rocket", "torpedo":
			Models.cyl(root, 0.1, 0.55, Vector3.ZERO, m, Vector3(0, 0, PI / 2))
			Models.cyl(root, 0.0, 0.18, Vector3(0.36, 0, 0), g, Vector3(0, 0, -PI / 2), 0.1)
			Models.box(root, Vector3(0.12, 0.25, 0.04), Vector3(-0.25, 0, 0), g)
		"laser", "harpoon":
			Models.box(root, Vector3(0.7, 0.07, 0.07), Vector3.ZERO, g)
			Models.box(root, Vector3(0.25, 0.18, 0.12), Vector3(-0.35, 0, 0), m)
		"plasma":
			Models.sph(root, 0.24, Vector3.ZERO, g)
			Models.torus(root, 0.28, 0.34, Vector3.ZERO, m, Vector3(PI / 2, 0, 0))
		"freeze":
			for i in 3:
				Models.box(root, Vector3(0.6, 0.07, 0.07), Vector3.ZERO, g, Vector3(0, 0, i * PI / 3))
		"bubble":
			Models.sph(root, 0.22, Vector3(-0.12, 0, 0), Models.glow(Color(c.r, c.g, c.b, 0.5), 2.0))
			Models.sph(root, 0.13, Vector3(0.2, 0.15, 0), Models.glow(Color(c.r, c.g, c.b, 0.5), 2.0))
		"sonic":
			for i in 3:
				Models.torus(root, 0.1 + i * 0.1, 0.13 + i * 0.1, Vector3(i * 0.1, 0, 0), g, Vector3(0, 0, PI / 2))
		"shock":
			Models.box(root, Vector3(0.1, 0.35, 0.06), Vector3(-0.05, 0.12, 0), g, Vector3(0, 0, -0.5))
			Models.box(root, Vector3(0.1, 0.35, 0.06), Vector3(0.05, -0.12, 0), g, Vector3(0, 0, -0.5))
		_:
			Models.box(root, Vector3(0.5, 0.18, 0.14), Vector3.ZERO, m)
			Models.box(root, Vector3(0.12, 0.25, 0.1), Vector3(-0.12, -0.18, 0), m)
			Models.sph(root, 0.07, Vector3(0.28, 0, 0), g)


func _label(text: String, c: Color, y: float) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = UiKit.title_font()
	l.font_size = 56
	l.pixel_size = 0.006
	l.modulate = c
	l.outline_size = 14
	l.outline_modulate = Color("120a26")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = Vector3(0, y, 0)
	add_child(l)


func _physics_process(dt: float) -> void:
	t += dt
	if life > 0.0:
		life -= dt
		if life <= 0.0:
			queue_free()
			return
		if life < 2.0:
			visible = int(life * 8.0) % 2 == 0
	model.rotation.y += dt * (3.0 if kind == "coin" else 1.4)
	var icon := model.get_node_or_null("icon") as Node3D
	if icon:
		icon.rotation.y = -model.rotation.y + sin(t * 2.0) * 0.6
	var wet: bool = bool(level.get("underwater"))
	if kind == "air":
		# пузырь воздуха медленно всплывает и покачивается
		global_position.y += dt * 0.6
		global_position.x += sin(t * 2.0) * dt * 0.3
		if global_position.y > float(level.get("water_top") if level.get("water_top") != null else 14.0):
			queue_free()
			return
	else:
		position.y = base_y + sin(t * 2.6) * 0.1
	if vel.length() > 0.01:
		global_position += vel * dt
		vel = vel.move_toward(Vector3.ZERO, dt * 6.0)
	var heroes: Array = level._targets()
	# магнит: монетки сами летят к тоботу
	if kind == "coin":
		for h in heroes:
			if h is Hero and (h as Hero).magnet_t > 0.0:
				var d: Vector3 = (h as Hero).chest() - global_position
				if d.length() < 9.0:
					global_position += d.normalized() * minf(d.length(), dt * 14.0)
					base_y = global_position.y - sin(t * 2.6) * 0.1
	for h in heroes:
		var hp: Vector3 = (h as Node3D).global_position
		var hit := false
		if wet:
			hit = ((h as Fighter).chest() - global_position).length() < radius + 0.5 * (h as Fighter).size
		else:
			hit = Vector2(hp.x - global_position.x, hp.z - global_position.z).length() < radius and absf(hp.y - global_position.y) < 2.2
		if hit:
			var who: Hero = h if h is Hero else ((h as GiantTobot).driver if h is GiantTobot else null)
			if who and _take(who):
				queue_free()
				return


## Подобрать предмет. Возвращает true, если предмет исчезает.
func _take(h: Hero) -> bool:
	var at := global_position + Vector3(0, 1.4, 0)
	match kind:
		"weapon":
			if h.weapons == null:
				return false
			h.weapons.give(weapon)
			var d: Dictionary = WeaponKit.DEFS[weapon]
			Fx.text(level, at, String(d.name) + "!", d.col, 60, 1.0)
			Sfx.play("powerup", 0.0)
		"medkit":
			h.hp = minf(h.max_hp, h.hp + h.max_hp * 0.5)
			Fx.text(level, at, "+ЗДОРОВЬЕ", BONUS.medkit.col, 60, 0.9)
			Fx.particles(level, h.chest(), Color("5aff7a"), 14, 4.0, 0.5, 0.08, 2.0)
			Sfx.play("powerup", 0.0)
		"shield":
			h.shield_t = 10.0
			Fx.text(level, at, "ЩИТ!", BONUS.shield.col, 64, 0.9)
			Sfx.play("powerup", 0.0)
		"speed":
			h.speed_t = 8.0
			Fx.text(level, at, "УСКОРЕНИЕ!", BONUS.speed.col, 64, 0.9)
			Sfx.play("powerup", 0.0)
		"magnet":
			h.magnet_t = 12.0
			Fx.text(level, at, "МАГНИТ!", BONUS.magnet.col, 64, 0.9)
			Sfx.play("powerup", 0.0)
		"charge":
			h.add_super(100.0)
			level.combine_meter = minf(100.0, float(level.combine_meter) + 50.0)
			Fx.text(level, at, "ЗАРЯД ИНТЕГРАЦИИ!", BONUS.charge.col, 60, 1.0)
			Fx.ring(level, h.global_position, BONUS.charge.col, 2.0, 0.4)
			Sfx.play("super", 0.0, -4.0)
		"coin":
			h.score += 50
			Sfx.play("coin", 0.1, -6.0)
			Fx.particles(level, global_position + Vector3(0, 0.7, 0), Color("ffd23a"), 6, 3.0, 0.3, 0.06)
		"air":
			if level.has_method("add_air"):
				level.add_air(h, 30.0)
			Sfx.play("bubble", 0.2, -6.0)
			Fx.particles(level, global_position, Color(0.85, 0.97, 1.0), 10, 2.5, 0.4, 0.07, 2.0)
	if level.has_method("on_pickup"):
		return bool(level.on_pickup(self, h)) or kind not in ["part", "pearl", "chest", "key"]
	return true
