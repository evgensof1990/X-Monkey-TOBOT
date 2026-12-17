class_name WeaponKit
extends Node
## Оружие тобота в раундах 6 и 7. Оружие лежит на уровне (светящиеся ящики с иконкой):
## подошёл — подобрал. У каждого оружия свой эффект, звук и счётчик зарядов.
## Кнопки: RT / U / Num4 — выстрел, RB / Q / Num7 — переключить оружие.
## Стреляет туда, куда смотрит или идёт тобот; если рядом есть враг — чуть доводит прицел.

## city — оружие города (раунд 6), sea — подводное (раунд 7).
const DEFS := {
	"blaster": {"name": "БЛАСТЕР", "short": "Бластер", "ammo": 40, "max": 80, "cd": 0.16, "col": Color("ff4a7a"), "snd": "blaster"},
	"rocket": {"name": "РАКЕТНИЦА", "short": "Ракеты", "ammo": 6, "max": 12, "cd": 0.75, "col": Color("ff8a2a"), "snd": "rocket"},
	"laser": {"name": "ЛАЗЕР", "short": "Лазер", "ammo": 12, "max": 24, "cd": 0.45, "col": Color("3affd0"), "snd": "laser"},
	"plasma": {"name": "ПЛАЗМЕННАЯ ПУШКА", "short": "Плазма", "ammo": 8, "max": 16, "cd": 0.9, "col": Color("b26aff"), "snd": "plasma"},
	"freeze": {"name": "ЗАМОРАЖИВАЮЩИЙ ЛУЧ", "short": "Мороз", "ammo": 10, "max": 20, "cd": 0.55, "col": Color("8fe8ff"), "snd": "freeze"},
	"bubble": {"name": "ПУЗЫРЕМЁТ", "short": "Пузыри", "ammo": 8, "max": 16, "cd": 0.7, "col": Color("ff8ad8"), "snd": "bubble"},
	"torpedo": {"name": "ТОРПЕДЫ", "short": "Торпеды", "ammo": 8, "max": 16, "cd": 0.7, "col": Color("ffd23a"), "snd": "rocket"},
	"sonic": {"name": "ЗВУКОВАЯ ПУШКА", "short": "Звук", "ammo": 12, "max": 24, "cd": 0.6, "col": Color("7ad8ff"), "snd": "sonic"},
	"harpoon": {"name": "ГАРПУН-БЛАСТЕР", "short": "Гарпун", "ammo": 20, "max": 40, "cd": 0.35, "col": Color("ffe8a0"), "snd": "blaster"},
	"shock": {"name": "ЭЛЕКТРОРАЗРЯД", "short": "Молния", "ammo": 10, "max": 20, "cd": 0.6, "col": Color("c8f0ff"), "snd": "zap"},
	"cannon": {"name": "ПУШКА ТОБОТА", "short": "Пушка", "ammo": -1, "max": -1, "cd": 0.24, "col": Color("ffd23a"), "snd": "blaster"},
	"hose": {"name": "ПОЖАРНЫЙ ВОДОМЁТ", "short": "Вода", "ammo": -1, "max": -1, "cd": 0.06, "col": Color("8ad0ff"), "snd": ""},
}

var hero: Hero
var level: Node
var ammo := {}        # id -> заряды (-1 — бесконечно)
var order: Array = [] # в каком порядке подобрано
var cur := ""
var cd := 0.0
var _empty_t := 0.0


func setup(h: Hero, lv: Node) -> void:
	hero = h
	level = lv
	name = "weapons"


func has_any() -> bool:
	return cur != ""


func give(id: String, n: int = -2) -> void:
	var d: Dictionary = DEFS[id]
	var add: int = int(d.ammo) if n == -2 else n
	if not ammo.has(id):
		ammo[id] = 0
		order.append(id)
	if int(d.max) < 0:
		ammo[id] = -1
	else:
		ammo[id] = mini(int(d.max), int(ammo[id]) + add)
	cur = id


func take_away(id: String) -> void:
	ammo.erase(id)
	order.erase(id)
	if cur == id:
		cur = order[0] if not order.is_empty() else ""


func next() -> void:
	if order.size() < 2:
		return
	var i := order.find(cur)
	cur = order[(i + 1) % order.size()]
	Sfx.play("select", 0.0)
	Fx.text(level, hero.global_position + Vector3(0, 2.6, 0), String(DEFS[cur].short), DEFS[cur].col, 56, 0.6)


func tick(dt: float) -> void:
	cd -= dt
	_empty_t -= dt
	if Pads.just(hero.device, "weapon"):
		next()
	if cur == "" or cd > 0.0:
		return
	var want: bool = Pads.held(hero.device, "fire") if cur in ["blaster", "hose", "harpoon", "cannon"] else Pads.just(hero.device, "fire")
	if not want:
		return
	if int(ammo.get(cur, 0)) == 0:
		if _empty_t <= 0.0:
			_empty_t = 0.8
			Fx.text(level, hero.global_position + Vector3(0, 2.6, 0), "НЕТ ЗАРЯДОВ", Color("ff9a9a"), 48, 0.6)
			Sfx.play("select", 0.0, -6.0)
		_drop_empty()
		return
	shoot()


## Если заряды кончились — оружие пропадает и включается следующее.
func _drop_empty() -> void:
	if int(ammo.get(cur, 0)) == 0:
		take_away(cur)


## Направление стрельбы с лёгкой доводкой на ближайшего врага впереди.
func aim_dir() -> Vector3:
	var base: Vector3 = hero.aim
	if base.length() < 0.1:
		base = Vector3(hero.facing, 0, 0)
	var from: Vector3 = hero.chest()
	var best: Fighter = null
	var best_score := 999.0
	for e in level.enemies:
		if not is_instance_valid(e) or e.is_dead():
			continue
		var d: Vector3 = e.chest() - from
		var dist := d.length()
		var far := 20.0 if cur == "cannon" else 16.0
		if dist > far or dist < 0.3:
			continue
		var cosv := d.normalized().dot(base.normalized())
		if cosv < (0.55 if cur == "cannon" else 0.8):
			continue
		var sc := dist * (2.0 - cosv)
		if sc < best_score:
			best_score = sc
			best = e
	if best:
		var d2: Vector3 = best.chest() - from
		if not level.get("underwater"):
			d2.y = 0.0
		return d2.normalized()
	return base.normalized()


func shoot() -> void:
	var d: Dictionary = DEFS[cur]
	cd = float(d.cd)
	if int(ammo[cur]) > 0:
		ammo[cur] = int(ammo[cur]) - 1
	var dir := aim_dir()
	var from: Vector3 = hero.chest() + dir * 0.7
	var mz: Vector3 = hero.gun_muzzle()
	if mz != Vector3.INF:
		from = mz
	var wet: bool = bool(level.get("underwater"))
	var col: Color = d.col
	var snd := String(d.snd)
	if snd != "":
		Sfx.play(snd, 0.08, -3.0)
	if abs(dir.x) > 0.2:
		hero.facing = 1 if dir.x > 0 else -1
	var pw: float = hero.power()
	match cur:
		"cannon":
			# пушка тобота: стреляет и из машины (с капота), и роботом
			var muzzle := from
			if hero.state == Fighter.S.CAR:
				muzzle = hero.global_position + Vector3(0, 0.8, 0) + dir * 1.6
			Shot.fire(level, muzzle, dir, {"kind": "bolt", "dmg": 13.0 * pw, "speed": 30.0, "col": col, "owner": hero, "water": wet, "life": 0.8})
		"blaster":
			Shot.fire(level, from, dir, {"kind": "bolt", "dmg": 7.0 * pw, "speed": 26.0, "col": col, "owner": hero, "water": wet})
		"rocket":
			Shot.fire(level, from, dir, {"kind": "rocket", "dmg": 34.0 * pw, "speed": 15.0, "blast": 2.4, "col": col, "owner": hero, "life": 1.6})
		"plasma":
			Shot.fire(level, from, dir, {"kind": "plasma", "dmg": 45.0 * pw, "speed": 9.0, "blast": 2.0, "radius": 0.8, "col": col, "owner": hero, "life": 2.0})
		"freeze":
			Shot.fire(level, from, dir, {"kind": "bolt", "dmg": 6.0, "speed": 22.0, "freeze": 2.6, "col": col, "owner": hero, "water": wet})
			Fx.laser(level, from, from + dir * 2.5, col, 0.6, 0.12)
		"bubble":
			if wet:
				Shot.fire(level, from, dir, {"kind": "bubble_ball", "dmg": 4.0, "speed": 8.0, "freeze": 3.0, "col": col, "owner": hero, "water": true, "radius": 0.7})
			else:
				level.spawn_bubble(hero, from, dir * 7.0 + Vector3(0, 0.6, 0))
		"laser":
			_laser(from, dir, col, 24.0 * pw)
		"torpedo":
			Shot.fire(level, from, dir, {"kind": "torpedo", "dmg": 30.0 * pw, "speed": 11.0, "blast": 2.0, "homing": 4.0, "col": col, "owner": hero, "water": true, "life": 2.4})
		"harpoon":
			Shot.fire(level, from, dir, {"kind": "harpoon", "dmg": 11.0 * pw, "speed": 24.0, "pierce": 2, "col": col, "owner": hero, "water": wet})
		"sonic":
			_sonic(from, dir, col, 16.0 * pw)
		"shock":
			_shock(from, dir, col, 18.0 * pw)
		"hose":
			for i in 2:
				var sp := dir + Vector3(randf_range(-0.08, 0.08), randf_range(0.05, 0.18), randf_range(-0.08, 0.08))
				Shot.fire(level, from + Vector3(0, -0.3, 0), sp, {"kind": "water", "dmg": 0.0, "speed": 13.0, "col": Color(0.6, 0.85, 1.0, 0.8), "owner": hero, "life": 0.55, "radius": 0.6})
	if int(ammo.get(cur, -1)) == 0:
		Fx.text(level, hero.global_position + Vector3(0, 2.6, 0), "%s: ПУСТО" % d.short, Color("ffb0b0"), 44, 0.7)
		_drop_empty()


## Лазер бьёт мгновенно по всем врагам на линии.
func _laser(from: Vector3, dir: Vector3, col: Color, dmg: float) -> void:
	var to := from + dir * 16.0
	Fx.laser(level, from, to, col, 1.4, 0.25)
	for e in level.enemies.duplicate():
		if not is_instance_valid(e) or e.is_dead():
			continue
		var c: Vector3 = e.chest()
		if e.has_method("hit_center"):
			c = e.hit_center(from + dir * clampf((c - from).dot(dir), 0.0, 16.0))
		var t := clampf((c - from).dot(dir), 0.0, 16.0)
		var closest := from + dir * t
		if closest.distance_to(c) < 0.7 + 0.4 * e.size:
			if e.has_method("shot_hit"):
				e.shot_hit(null, closest, dmg)
			else:
				e.take_hit(hero, dmg, Vector3(dir.x, 0, dir.z) * 5.0 + Vector3(0, 3, 0), false, 0.4)
			Fx.spark(level, c, col, 0.9)
			hero.add_super(2.0)
	if level.has_method("ray_probe"):
		level.ray_probe(from, dir, 16.0, hero)


## Звуковая пушка: волна-конус отбрасывает всех врагов впереди.
func _sonic(from: Vector3, dir: Vector3, col: Color, dmg: float) -> void:
	for i in 3:
		var p := from + dir * (1.2 + i * 1.6)
		var r := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.85
		tm.outer_radius = 1.0
		r.mesh = tm
		r.material_override = Models.glow(Color(col.r, col.g, col.b, 0.6), 3.0)
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		level.add_child(r)
		r.global_position = p
		r.look_at(p + dir, Vector3.UP if absf(dir.y) < 0.9 else Vector3.FORWARD)
		r.rotate_object_local(Vector3.RIGHT, PI / 2)
		r.scale = Vector3.ONE * (0.4 + i * 0.3)
		var tw := r.create_tween()
		tw.tween_interval(i * 0.05)
		tw.tween_property(r, "scale", Vector3.ONE * (1.2 + i * 0.6), 0.3)
		tw.tween_callback(r.queue_free)
	for e in level.enemies.duplicate():
		if not is_instance_valid(e) or e.is_dead():
			continue
		var d: Vector3 = e.chest() - from
		if d.length() < 6.5 and d.normalized().dot(dir) > 0.6:
			if e.has_method("shot_hit"):
				e.shot_hit(null, e.chest(), dmg)
			else:
				e.take_hit(hero, dmg, dir * 11.0 + Vector3(0, 4, 0), true)
			hero.add_super(2.0)
	if level.has_method("blast_probe"):
		level.blast_probe(from + dir * 3.0, 3.0, null)


## Электроразряд: молния прыгает от врага к врагу (до 4).
func _shock(from: Vector3, dir: Vector3, col: Color, dmg: float) -> void:
	var p := from
	var used := {}
	var first := true
	for k in 4:
		var best: Fighter = null
		var bd := 7.0 if first else 5.0
		for e in level.enemies:
			if not is_instance_valid(e) or e.is_dead() or used.has(e):
				continue
			var d: Vector3 = e.chest() - p
			if first and d.normalized().dot(dir) < 0.5:
				continue
			if d.length() < bd:
				bd = d.length()
				best = e
		if best == null:
			if first:
				_zigzag(p, p + dir * 5.0, col)
			break
		_zigzag(p, best.chest(), col)
		used[best] = true
		if best.has_method("shot_hit"):
			best.shot_hit(null, best.chest(), dmg)
		else:
			best.take_hit(hero, dmg, Vector3(0, 2, 0), false, 0.8)
		Fx.spark(level, best.chest(), col, 1.0)
		hero.add_super(2.0)
		p = best.chest()
		first = false


func _zigzag(a: Vector3, b: Vector3, col: Color) -> void:
	var prev := a
	var n := 5
	for i in range(1, n + 1):
		var t := float(i) / n
		var q := a.lerp(b, t)
		if i < n:
			q += Vector3(randf_range(-0.35, 0.35), randf_range(-0.35, 0.35), randf_range(-0.2, 0.2))
		Fx.laser(level, prev, q, col, 0.7, 0.18)
		prev = q
