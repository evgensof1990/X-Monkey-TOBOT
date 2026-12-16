extends "res://scripts/game/level.gd"
## РАУНД 7 «ПОДВОДНЫЙ МИР» — самый трудный, финал игры. Вид сбоку, плыть можно куда угодно.
## Тоботы плавают (X — превратиться в подлодку), у каждого есть ВОЗДУХ: он кончается,
## пополняют его пузыри (всплывают со дна) и станции. Без воздуха теряется здоровье.
##
## Задания слева направо (после каждого — контрольная точка):
##   1. Найти сундук в затонувшем корабле (в сундуке — 1-я жемчужина-ключ).
##   2. Починить станцию: собрать 4 детали и привезти к станции (станция даёт воздух).
##   3. Освободить дельфинят из сетей (мама-дельфин дарит 2-ю жемчужину).
##   4. Тёмная пещера: светить фонарём и найти 3-ю жемчужину.
##   5. Уплыть от гигантского кальмара (он застрянет в узкой расщелине).
##   6. Открыть ворота тремя жемчужинами — за ними Древний Глубинный Царь.

const SeaFoeScript := preload("res://scripts/game/sea_foe.gd")
const KingScript := preload("res://scripts/game/deep_king.gd")
const TOP := 18.0
const CAM_DIST := 14.5
const LEASH := 12.0
const ARENA := Rect2(381.0, 0.6, 28.0, 16.4)
const GATE_X := 376.0
const CAVE := Vector2(244.0, 303.0)
const CAVE_ROOF := 8.5

const MISSIONS := [
	{"title": "НАЙДИ СУНДУК В ЗАТОНУВШЕМ КОРАБЛЕ", "radio": "Под водой! Полоска ВОЗДУХА вверху убывает. Пополнить: лови большие пузыри со дна или стой у светящейся станции. Плыви к затонувшему кораблю, там сундук!"},
	{"title": "ПОЧИНИ СТАНЦИЮ", "radio": "Станция сломана! Собери 4 детали и подплыви к ней — она снова даст воздух."},
	{"title": "ОСВОБОДИ ДЕЛЬФИНЯТ", "radio": "Дельфинята запутались в сетях! Бей по сетям, чтобы их освободить. Осторожно, мины!"},
	{"title": "ТЁМНАЯ ПЕЩЕРА", "radio": "В пещере темно — у тебя есть фонарь. Найди там третью жемчужину!"},
	{"title": "УПЛЫВАЙ ОТ КАЛЬМАРА!", "radio": "ОГРОМНЫЙ КАЛЬМАР! Плыви вправо изо всех сил, в подлодке (X) быстрее!"},
	{"title": "ОТКРОЙ ВОРОТА ЖЕМЧУЖИНАМИ", "radio": "Три жемчужины у нас! Подплыви к воротам — они откроются."},
	{"title": "ПОБЕДИ ГЛУБИННОГО ЦАРЯ!", "radio": "Древний Глубинный Царь! Перед атакой он светится и подаёт сигнал. Бей по жабрам, когда он устанет!"},
]

var mission := -1
var m_t := 0.0
var cp_pos := Vector3(6, 7, 0)
var focus := Vector3(10, 8, 0)
var water_top := TOP
var darkness := 0.0
var air := {}                 # Hero -> 0..100
var _air_hurt := {}
var _air_warn_t := 0.0
var rocks: Array = []         # Rect2 в плоскости x-y (скалы, стены)
var stations: Array = []      # {pos, ok, node, light}
var vents: Array = []         # x отдушин с пузырями
var _vent_t := 0.0
var pearls := 0
var parts_got := 0
var nets: Array = []          # {node, pos, hp, calf, done}
var squid: Node3D = null
var squid_x := 0.0
var _squid_hit := 0.0
var gate: Node3D = null
var gate_rect := -1
var gate_t := -1.0
var king: DeepKing = null
var env: Environment
var fm: ShaderMaterial
var sun: DirectionalLight3D
var objective: Label
var counter_l: Label
var radio_l: Label
var _radio_t := 0.0
var air_ui: Control
var weapon_huds: Array = []
var _schools: Array = []
var _rays: Array = []
var _snow: CPUParticles3D
var backdrop_m: ShaderMaterial
var _assist_t := 0.0
var _boss_intro_t := 0.0
var _mama := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	level_id = 7
	underwater = true
	weapons_on = true
	boss_top = true
	cfg = {"name": "РАУНД 7\nПОДВОДНЫЙ МИР", "end": 99999.0, "waves": []}
	continues_left = int(Game.diff().continues)
	_env()
	_build_world()
	cam = Camera3D.new()
	cam.fov = 50.0
	cam.far = 200.0
	add_child(cam)
	cam.current = true
	for i in Game.players.size():
		make_hero(i, cp_pos + Vector3(i * 1.6, i * 1.2, 0))
	for h in heroes + partners:
		_board(h)
	_update_camera(1.0)
	hud = HudScript.new()
	hud.level = self
	add_child(hud)
	hud.combine_box.visible = false
	_build_ui()
	_build_pause()
	hud.banner(String(cfg.name), 2.5)
	_place_loot()
	_spawn_foes()
	Sfx.music("music_level7")
	phase = "sea"
	var first := clampi(start_wave - 1, 0, MISSIONS.size() - 1) if start_wave > 0 else 0
	if start_at_boss:
		first = MISSIONS.size() - 1
	if first > 0:
		_skip_to(first)
	get_tree().create_timer(1.6, false).timeout.connect(func(): _start_mission(first))


func _board(h: Hero) -> void:
	if h.pilot:
		return
	var p := SwimPilot.new()
	h.pilot = p
	h.add_child(p)
	p.setup(h, self)
	h.flying = true
	var ring := h.get_node_or_null("ring")
	if ring:
		ring.visible = false
	air[h] = 100.0


func twin_changed(h: Hero) -> void:
	super.twin_changed(h)
	for p in partners:
		if is_instance_valid(p):
			_board(p)


func try_combine(_h: Hero) -> void:
	pass


# ------------------------------------------------------------------ МИР

func _env() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0a3a5a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("6ab8d8")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.08
	env.fog_enabled = true
	env.fog_light_color = Color("0a4560")
	env.fog_density = 0.035
	env.fog_sky_affect = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = Stage.make_sun(self, Vector3(deg_to_rad(-70), deg_to_rad(-20), 0), 0.75, Color("b8f0ff"))
	sun.directional_shadow_max_distance = 40.0


func _build_world() -> void:
	# морское дно
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(560.0, 150.0)
	floor_mi.mesh = pm
	fm = ShaderMaterial.new()
	fm.shader = load("res://shaders/seafloor.gdshader")
	floor_mi.material_override = fm
	floor_mi.position = Vector3(200.0, 0.0, -53.0)
	floor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(floor_mi)
	# поверхность воды снизу — светлое мерцающее «небо»
	var top := MeshInstance3D.new()
	var tp := PlaneMesh.new()
	tp.size = Vector2(560.0, 150.0)
	top.mesh = tp
	var tm := StandardMaterial3D.new()
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.albedo_color = Color(0.3, 0.62, 0.78)
	tm.cull_mode = BaseMaterial3D.CULL_DISABLED
	top.material_override = tm
	top.position = Vector3(200.0, TOP + 0.6, -55.0)
	top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(top)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	_backdrop()
	_light_rays(rng)
	_reef(rng)
	_wreck()
	_build_station(Vector3(8.0, 0, -1.5), true)
	_build_station(Vector3(122.0, 0, -1.5), false)
	_build_station(Vector3(366.0, 0, -1.5), true)
	_build_nets()
	_cave(rng)
	_chase_rocks()
	_build_gate()
	_fish_schools(rng)
	vents = [30.0, 58.0, 104.0, 150.0, 200.0, 236.0, 262.0, 288.0, 320.0, 350.0, 384.0, 405.0]
	for x in vents:
		var v := Models.cyl(self, 0.5, 0.4, Vector3(float(x), 0.2, -0.6), Models.mat(Color("4a4a52"), 0.2, 0.8), Vector3.ZERO, 0.25)
		v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Дальний фон-градиент, тёмные силуэты скал вдали и «морской снег» вокруг камеры.
func _backdrop() -> void:
	var bd := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(700.0, 70.0)
	bd.mesh = q
	backdrop_m = ShaderMaterial.new()
	backdrop_m.shader = load("res://shaders/sea_backdrop.gdshader")
	bd.material_override = backdrop_m
	bd.position = Vector3(200.0, 10.0, -125.0)
	bd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bd)
	# скалы-силуэты: несколько рядов вглубь — даёт ощущение объёма
	var r := RandomNumberGenerator.new()
	r.seed = 4242
	var rm := Models.mat(Color("2c3e4c"), 0.0, 0.95)
	for row in 3:
		var z := -24.0 - row * 16.0
		var x := -40.0
		while x < 460.0:
			var w := r.randf_range(5.0, 14.0)
			var h := r.randf_range(3.0, 9.0) * (1.0 + row * 0.5)
			var rock := Models.sph(self, 1.0, Vector3(x, h * 0.25, z + r.randf_range(-4.0, 4.0)), rm, Vector3(w, h, r.randf_range(3.0, 6.0)))
			rock.rotation.y = r.randf_range(-0.5, 0.5)
			rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			x += w * r.randf_range(0.9, 1.6)
	# морской снег: медленно плывущие светлые крупинки рядом с камерой
	var snow := CPUParticles3D.new()
	snow.amount = 420
	snow.lifetime = 9.0
	snow.preprocess = 9.0
	snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	snow.emission_box_extents = Vector3(22.0, 10.0, 9.0)
	snow.direction = Vector3(0.3, -1.0, 0.0)
	snow.spread = 25.0
	snow.gravity = Vector3.ZERO
	snow.initial_velocity_min = 0.15
	snow.initial_velocity_max = 0.45
	snow.scale_amount_min = 0.5
	snow.scale_amount_max = 1.4
	snow.local_coords = false
	var sq := QuadMesh.new()
	sq.size = Vector2(0.045, 0.045)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_color = Color(0.85, 0.95, 1.0, 0.5)
	sq.material = sm
	snow.mesh = sq
	snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(snow)
	_snow = snow


func _light_rays(rng: RandomNumberGenerator) -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(0.5, 0.85, 1.0, 0.07)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in 40:
		var x := rng.randf_range(-10.0, 420.0)
		if x > CAVE.x - 4.0 and x < CAVE.y + 4.0:
			continue
		var r := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(rng.randf_range(1.5, 4.0), 30.0)
		r.mesh = q
		r.material_override = m
		r.position = Vector3(x, TOP - 10.0, rng.randf_range(-12.0, -2.0))
		r.rotation = Vector3(0, 0, rng.randf_range(0.15, 0.35))
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(r)
		_rays.append(r)


## Кораллы, водоросли, камни, анемоны — по всему дну (больше на рифе в начале).
func _reef(rng: RandomNumberGenerator) -> void:
	# большие готовые коралловые рифы на заднем плане (своя случайность, чтобы не сдвинуть уровень)
	var cr := RandomNumberGenerator.new()
	cr.seed = 7707
	for i in 22:
		var reef := Models.glb(self, "res://assets/models/sea/coral.glb")
		if reef == null:
			break
		reef.position = Vector3(-8.0 + i * 19.0 + cr.randf_range(-5.0, 5.0), 0.0, cr.randf_range(-11.0, -5.0))
		reef.rotation.y = cr.randf_range(-PI, PI)
		reef.scale = Vector3.ONE * cr.randf_range(1.0, 1.9)
	var kelp_m := ShaderMaterial.new()
	kelp_m.shader = load("res://shaders/kelp.gdshader")
	var rock_m := Models.mat(Color("4a4e58"), 0.05, 0.9)
	var colors := [Color("ff6a8a"), Color("ff9a3a"), Color("b86aff"), Color("ffd23a"), Color("4ad8c8"), Color("ff5a5a")]
	for i in 150:
		var x := rng.randf_range(-12.0, 425.0)
		var z := rng.randf_range(-14.0, -1.2) if i % 5 != 0 else rng.randf_range(1.5, 3.5)
		var dense := x < 60.0
		if not dense and rng.randf() < 0.35:
			continue
		var p := Vector3(x, 0, z)
		match i % 4:
			0:
				# ветвистый коралл
				var c: Color = colors[rng.randi() % colors.size()]
				var cm := Models.mat(c, 0.0, 0.6, 0.15)
				var h := rng.randf_range(0.8, 2.2)
				Models.cyl(self, 0.12, h, p + Vector3(0, h * 0.5, 0), cm)
				for k in 4:
					var a := k * TAU / 4.0 + rng.randf()
					var br := Models.cyl(self, 0.08, h * 0.6, p + Vector3(cos(a) * 0.3, h * 0.55, sin(a) * 0.3), cm, Vector3(sin(a) * 0.6, 0, cos(a) * 0.6))
					br.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			1:
				# «мозговой» коралл и анемон
				var c2: Color = colors[rng.randi() % colors.size()]
				Models.sph(self, rng.randf_range(0.5, 1.0), p + Vector3(0, 0.3, 0), Models.mat(c2.darkened(0.2), 0.0, 0.8), Vector3(1, 0.7, 1))
				for k in 6:
					var a2 := k * TAU / 6.0
					Models.cyl(self, 0.05, 0.6, p + Vector3(cos(a2) * 0.3 + 1.0, 0.3, sin(a2) * 0.3), Models.mat(c2.lightened(0.3), 0.0, 0.5, 0.3), Vector3(sin(a2) * 0.4, 0, cos(a2) * 0.4))
			2:
				# водоросли
				var h2 := rng.randf_range(3.0, 9.0)
				var kel := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.25, h2, 0.08)
				bm.subdivide_height = 8
				kel.mesh = bm
				kel.material_override = kelp_m
				kel.position = p + Vector3(0, h2 * 0.5, 0)
				kel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(kel)
			_:
				Models.sph(self, rng.randf_range(0.6, 1.6), p + Vector3(0, 0.2, 0), rock_m, Vector3(1.4, 0.6, 1.0))


func _wreck() -> void:
	# затонувший грузовой корабль: корпус с ржавчиной и водорослями, рубка, труба, сломанная мачта
	var hull := ShaderMaterial.new()
	hull.shader = load("res://shaders/wreck.gdshader")
	var deckm := ShaderMaterial.new()
	deckm.shader = hull.shader
	deckm.set_shader_parameter("paint", Color("4a3a2a"))
	deckm.set_shader_parameter("plates", 0.0)
	var rust := Models.mat(Color("6a3a22"), 0.4, 0.75)
	var glass := Models.mat(Color("0a1a22"), 0.6, 0.15)
	var root := Node3D.new()
	add_child(root)
	root.position = Vector3(84.0, -0.6, -6.8)
	root.rotation = Vector3(0.22, 0.0, 0.06)
	var hm := MeshInstance3D.new()
	hm.mesh = SeaArt.hull_mesh(40.0, 7.5, 7.0)
	hm.material_override = hull
	root.add_child(hm)
	# рубка на корме: два яруса с тёмными окнами
	Models.box(root, Vector3(7.0, 3.2, 5.6), Vector3(-12.5, 9.1, 0), hull)
	Models.box(root, Vector3(5.0, 2.4, 4.6), Vector3(-13.0, 11.9, 0), hull)
	for i in 5:
		Models.box(root, Vector3(0.7, 0.8, 0.1), Vector3(-15.0 + i * 1.1, 12.0, 2.32), glass)
		Models.box(root, Vector3(0.9, 0.9, 0.1), Vector3(-15.6 + i * 1.5, 9.4, 2.82), glass)
	Models.box(root, Vector3(5.4, 0.15, 5.0), Vector3(-13.0, 13.2, 0), rust)
	# дымовая труба и сломанная мачта
	Models.cyl(root, 1.0, 4.0, Vector3(-17.0, 11.5, 0), hull, Vector3(0, 0, 0.12))
	Models.cyl(root, 1.05, 0.4, Vector3(-17.25, 13.4, 0), rust, Vector3(0, 0, 0.12))
	Models.cyl(root, 0.32, 9.0, Vector3(4.0, 11.5, 0), rust, Vector3(0, 0, 0.35))
	Models.cyl(root, 0.18, 5.0, Vector3(2.6, 14.6, 0), rust, Vector3(PI / 2, 0, 0.35))
	Models.cyl(root, 0.3, 3.5, Vector3(9.5, 8.0, 0.5), rust, Vector3(0.4, 0, 1.25))
	# грузовые люки на палубе и леера по борту
	for i in 3:
		Models.box(root, Vector3(4.0, 0.5, 4.2), Vector3(-4.0 + i * 6.0, 7.7, 0), deckm)
	for i in 16:
		var x := -18.0 + i * 2.2
		if x > 14.0:
			break
		Models.cyl(root, 0.06, 1.1, Vector3(x, 8.0, 3.3), rust)
	Models.cyl(root, 0.05, 33.0, Vector3(-1.5, 8.5, 3.3), rust, Vector3(0, 0, PI / 2))
	# иллюминаторы светятся тускло-жёлтым
	for i in 8:
		Models.cyl(root, 0.32, 0.2, Vector3(-15.0 + i * 3.6, 5.2, 3.45), Models.glow(Color("ffe8a0"), 0.5), Vector3(PI / 2, 0, 0))
	# кораллы и анемоны поселились на палубе
	var cr := RandomNumberGenerator.new()
	cr.seed = 99
	for i in 5:
		var co := Models.glb(root, "res://assets/models/sea/coral.glb")
		if co == null:
			break
		co.position = Vector3(-8.0 + i * 5.5 + cr.randf_range(-1.0, 1.0), 7.6, cr.randf_range(-2.0, 2.0))
		co.scale = Vector3.ONE * cr.randf_range(0.35, 0.6)
		co.rotation.y = cr.randf() * TAU
	for m in root.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# каюта с сундуком (открыта к камере)
	Models.box(self, Vector3(7.0, 0.4, 3.0), Vector3(88.0, 0.2, -0.5), deckm)
	Models.box(self, Vector3(7.0, 0.4, 3.0), Vector3(88.0, 4.6, -0.5), deckm)
	Models.box(self, Vector3(0.4, 4.8, 1.0), Vector3(84.7, 2.4, -1.5), hull)
	Models.box(self, Vector3(0.4, 4.8, 1.0), Vector3(91.3, 2.4, -1.5), hull)
	Models.box(self, Vector3(7.0, 4.8, 0.3), Vector3(88.0, 2.4, -2.0), hull)
	rocks.append(Rect2(84.5, 4.4, 7.0, 0.6))
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("ffd27a")
	lamp.omni_range = 6.0
	lamp.light_energy = 1.2
	lamp.position = Vector3(88.0, 3.0, 0.8)
	add_child(lamp)
	# рыбацкие норы мурен в скалах у корабля
	for x in [70.0, 100.0, 160.0, 270.0]:
		Models.sph(self, 1.6, Vector3(x, 1.0, -1.2), Models.mat(Color("4a4e58"), 0.05, 0.9), Vector3(1.3, 1.0, 1.0))
		Models.sph(self, 0.5, Vector3(x + 0.2, 1.4, 0.3), Models.mat(Color("101418"), 0.0, 1.0), Vector3(1, 0.8, 0.3))


func _build_station(at: Vector3, ok: bool) -> void:
	var node := Node3D.new()
	add_child(node)
	node.position = at
	var m := Models.mat(Color("c8ccd6"), 0.8, 0.3)
	var y := Models.paint(Color("e0b020"))
	Models.cyl(node, 1.4, 0.6, Vector3(0, 0.3, 0), m)
	Models.cyl(node, 0.5, 4.0, Vector3(0, 2.6, 0), m)
	Models.sph(node, 1.3, Vector3(0, 5.0, 0), Models.glow(Color(0.6, 0.95, 1.0), 0.8), Vector3(1, 0.8, 1))
	Models.torus(node, 1.2, 1.45, Vector3(0, 5.0, 0), y)
	for s in [-1.0, 1.0]:
		Models.box(node, Vector3(1.6, 0.25, 0.25), Vector3(0.9 * s, 3.0, 0), y)
	var light := OmniLight3D.new()
	light.light_color = Color("7dffea")
	light.omni_range = 7.0
	light.position = Vector3(0, 5.0, 1.0)
	node.add_child(light)
	var lbl := Label3D.new()
	lbl.font = UiKit.title_font()
	lbl.font_size = 72
	lbl.pixel_size = 0.01
	lbl.outline_size = 14
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0, 7.2, 0)
	node.add_child(lbl)
	var st := {"pos": at + Vector3(0, 4.0, 1.5), "ok": ok, "node": node, "light": light, "label": lbl}
	stations.append(st)
	_station_look(st)


func _station_look(st: Dictionary) -> void:
	var lbl: Label3D = st.label
	(st.light as OmniLight3D).light_energy = 2.0 if st.ok else 0.0
	lbl.text = "ВОЗДУХ" if st.ok else "СЛОМАНА"
	lbl.modulate = Color("7dffea") if st.ok else Color("ff8a8a")


func _build_nets() -> void:
	nets.clear()
	for p in [Vector3(190.0, 9.0, 0), Vector3(206.0, 3.5, 0), Vector3(222.0, 11.0, 0)]:
		var node := Node3D.new()
		add_child(node)
		node.position = p
		var calf := _dolphin(node, 0.55)
		var nm := Models.mat(Color("d8d0b8"), 0.0, 0.9)
		for i in 6:
			Models.cyl(node, 0.03, 2.6, Vector3(-1.25 + i * 0.5, 0, 0.6), nm)
			Models.cyl(node, 0.03, 2.6, Vector3(0, -1.25 + i * 0.5, 0.6), nm, Vector3(0, 0, PI / 2))
		Models.cyl(node, 0.04, TOP - p.y, Vector3(0, (TOP - p.y) * 0.5 + 1.2, 0.6), nm)
		var lbl := Label3D.new()
		lbl.font = UiKit.title_font()
		lbl.text = "ПОМОГИ!"
		lbl.font_size = 64
		lbl.pixel_size = 0.01
		lbl.modulate = Color("ffe14a")
		lbl.outline_size = 14
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.position = Vector3(0, 2.0, 0)
		node.add_child(lbl)
		nets.append({"node": node, "pos": p, "hp": 30.0, "calf": calf, "done": false, "label": lbl})


## Дельфин (детёныш в сети или мама-дельфин).
func _dolphin(parent: Node3D, k: float) -> Node3D:
	var d := Node3D.new()
	parent.add_child(d)
	d.scale = Vector3.ONE * k
	# готовая модель дельфина (плавает сама); пустой «хвост» оставляем для старого кода
	if Models.glb(d, "res://assets/models/sea/dolphin.glb", 1.2):
		Models.pivot(d, Vector3(-1.6, 0, 0), "tail")
		return d
	var skin := Models.mat(Color("7a9ab8"), 0.2, 0.35)
	var belly := Models.mat(Color("e8eef2"), 0.0, 0.5)
	Models.sph(d, 0.7, Vector3.ZERO, skin, Vector3(2.4, 1.0, 0.95))
	Models.sph(d, 0.62, Vector3(0.1, -0.15, 0), belly, Vector3(2.1, 0.7, 0.85))
	Models.sph(d, 0.25, Vector3(1.75, -0.1, 0), skin, Vector3(1.6, 0.6, 0.7))
	Models.box(d, Vector3(0.5, 0.7, 0.08), Vector3(-0.1, 0.75, 0), skin, Vector3(0, 0, -0.5))
	var tail := Models.pivot(d, Vector3(-1.6, 0, 0), "tail")
	Models.box(tail, Vector3(0.2, 0.08, 1.2), Vector3(-0.2, 0, 0), skin)
	for s in [-1.0, 1.0]:
		Models.sph(d, 0.09, Vector3(1.2, 0.15, 0.52 * s), Models.mat(Color("101010"), 0.0, 0.2))
	return d


func _cave(rng: RandomNumberGenerator) -> void:
	var m := Models.mat(Color("2a2e36"), 0.05, 0.95)
	# свод пещеры — от CAVE_ROOF до поверхности
	var roof_h := TOP + 1.0 - CAVE_ROOF
	Models.box(self, Vector3(CAVE.y - CAVE.x, roof_h, 14.0), Vector3((CAVE.x + CAVE.y) * 0.5, CAVE_ROOF + roof_h * 0.5, -4.0), m)
	rocks.append(Rect2(CAVE.x, CAVE_ROOF, CAVE.y - CAVE.x, roof_h + 2.0))
	# сосульки-сталактиты и камни на дне
	for i in 18:
		var x := rng.randf_range(CAVE.x + 2.0, CAVE.y - 2.0)
		var h := rng.randf_range(0.8, 2.4)
		Models.cyl(self, 0.35, h, Vector3(x, CAVE_ROOF - h * 0.5, rng.randf_range(-3.0, -0.5)), m, Vector3(PI, 0, 0), 0.0)
	for x in [258.0, 276.0, 292.0]:
		Models.sph(self, 1.6, Vector3(x, 0.6, 0), m, Vector3(1.4, 1.0, 1.0))
		rocks.append(Rect2(x - 1.8, 0.0, 3.6, 1.8))
	# светящиеся грибы-кораллы — немного света в темноте
	for i in 10:
		var x2 := rng.randf_range(CAVE.x + 3.0, CAVE.y - 3.0)
		Models.sph(self, 0.25, Vector3(x2, 0.25, rng.randf_range(-3.0, -1.0)), Models.glow(Color("7dffb0"), 1.5), Vector3(1, 0.5, 1))


func _chase_rocks() -> void:
	var m := Models.mat(Color("3a3e48"), 0.05, 0.9)
	for r in [Rect2(326.0, 0.0, 4.0, 7.5), Rect2(340.0, 9.5, 4.0, 9.5), Rect2(354.0, 0.0, 4.0, 6.5), Rect2(362.0, 11.0, 3.0, 8.0)]:
		var rr: Rect2 = r
		Models.box(self, Vector3(rr.size.x, rr.size.y, 6.0), Vector3(rr.get_center().x, rr.get_center().y, -1.0), m)
		rocks.append(rr)


func _build_gate() -> void:
	gate = Node3D.new()
	add_child(gate)
	gate.position = Vector3(GATE_X, 0, 0)
	var stone := Models.mat(Color("5a5e6a"), 0.1, 0.85)
	var gold := Models.mat(Color("e0b020"), 0.8, 0.3)
	Models.box(gate, Vector3(2.0, TOP + 1.0, 4.0), Vector3(0, (TOP + 1.0) * 0.5, -0.5), stone)
	for i in 3:
		var slot := Models.sph(gate, 0.45, Vector3(1.05, 5.0 + i * 3.0, 0.8), Models.mat(Color("2a2e36"), 0.3, 0.5))
		slot.name = "slot%d" % i
		Models.torus(gate, 0.45, 0.6, Vector3(1.05, 5.0 + i * 3.0, 0.8), gold, Vector3(0, 0, PI / 2))
	var lbl := Label3D.new()
	lbl.font = UiKit.title_font()
	lbl.text = "ВОРОТА ГЛУБИНЫ"
	lbl.font_size = 80
	lbl.pixel_size = 0.012
	lbl.modulate = Color("ffe14a")
	lbl.outline_size = 16
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(-1.0, 15.0, 1.0)
	gate.add_child(lbl)
	rocks.append(Rect2(GATE_X - 1.0, -1.0, 2.0, TOP + 3.0))
	gate_rect = rocks.size() - 1
	# за воротами — тёмная арена с древними колоннами
	var m := Models.mat(Color("2a3a48"), 0.05, 0.9)
	for x in [384.0, 396.0, 408.0]:
		Models.cyl(self, 0.9, 14.0, Vector3(x, 7.0, -7.0), m)


## Стаи рыбок: много рыбок в одной MultiMesh (дёшево для видеокарты).
## Рыбка — настоящая (тело, хвост, плавники, глаз), виляет хвостом в шейдере.
func _fish_schools(rng: RandomNumberGenerator) -> void:
	# [основной цвет, узор (0 серебро, 1 клоун, 2 жёлтый, 3 неон), сколько, размер]
	var kinds := [
		[Color("8ab4d0"), 0, 60, 0.9], [Color("ff7a1a"), 1, 14, 1.1], [Color("ffd21a"), 2, 26, 1.25],
		[Color("2a6aff"), 3, 40, 0.75], [Color("9ac8e0"), 0, 70, 0.8], [Color("ffd21a"), 2, 20, 1.3],
		[Color("2a6aff"), 3, 36, 0.8], [Color("ff7a1a"), 1, 12, 1.0], [Color("8ab4d0"), 0, 50, 0.95],
	]
	for s in kinds.size():
		var kd: Array = kinds[s]
		var n: int = kd[2]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = SeaArt.fish_mesh()
		mm.instance_count = n
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = SeaArt.fish_material()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		var c := Vector3(10.0 + s * 41.0 + rng.randf_range(-8.0, 8.0), rng.randf_range(5.0, 14.0), rng.randf_range(-7.0, -2.5))
		if c.x > CAVE.x and c.x < CAVE.y:
			c.y = 4.0
		var offs: Array = []
		var sc: Array = []
		var spread := sqrt(float(n)) * 0.32
		for i in n:
			offs.append(Vector3(rng.randf_range(-1.0, 1.0) * spread, rng.randf_range(-0.5, 0.5) * spread * 0.6, rng.randf_range(-1.0, 1.0) * spread * 0.6))
			sc.append(float(kd[3]) * rng.randf_range(0.85, 1.15))
			var col: Color = kd[0]
			col = col.lightened(rng.randf_range(-0.08, 0.12))
			mm.set_instance_custom_data(i, Color(col.r, col.g, col.b, float(kd[1]) / 3.0))
		_schools.append({"mi": mi, "c": c, "offs": offs, "sc": sc, "ph": rng.randf() * TAU, "r": rng.randf_range(4.0, 7.0),
			"dir": Vector3.LEFT})


func _schools_tick() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var dt := get_physics_process_delta_time()
	for s in _schools:
		var mm: MultiMesh = (s.mi as MultiMeshInstance3D).multimesh
		var a := t * 0.3 + float(s.ph)
		var r: float = s.r
		var center: Vector3 = s.c + Vector3(cos(a) * r, sin(a * 1.7) * 1.2, sin(a) * 2.0)
		var want := Vector3(-sin(a) * r, cos(a * 1.7) * 1.7 * 1.2, cos(a) * 2.0).normalized()
		# рыбки разбегаются от тоботов
		for h in heroes:
			var d: Vector3 = center - (h as Node3D).global_position
			if d.length() < 4.5:
				s.c = (s.c as Vector3) + d.normalized() * 0.18
		var dir: Vector3 = (s.dir as Vector3).slerp(want, minf(1.0, dt * 2.5)).normalized()
		s.dir = dir
		var basis := Basis.looking_at(dir, Vector3.UP)
		for i in mm.instance_count:
			var o: Vector3 = s.offs[i]
			var p := center + o + Vector3(sin(t * 1.3 + i) * 0.12, sin(t * 1.9 + i * 0.7) * 0.08, cos(t * 1.1 + i * 1.3) * 0.12)
			var b := basis.rotated(Vector3.UP, sin(t * 1.5 + i * 2.1) * 0.12).scaled(Vector3.ONE * float(s.sc[i]))
			mm.set_instance_transform(i, Transform3D(b, p))


func _place_loot() -> void:
	Pickup.spawn(self, "weapon", Vector3(14.0, 4.0, 0), {"weapon": "torpedo"})
	Pickup.spawn(self, "weapon", Vector3(46.0, 10.0, 0), {"weapon": "harpoon"})
	Pickup.spawn(self, "weapon", Vector3(110.0, 12.0, 0), {"weapon": "sonic"})
	Pickup.spawn(self, "weapon", Vector3(168.0, 2.5, 0), {"weapon": "freeze"})
	Pickup.spawn(self, "weapon", Vector3(238.0, 6.0, 0), {"weapon": "shock"})
	Pickup.spawn(self, "weapon", Vector3(280.0, 5.0, 0), {"weapon": "torpedo"})
	Pickup.spawn(self, "weapon", Vector3(368.0, 9.0, 0), {"weapon": "harpoon"})
	Pickup.spawn(self, "weapon", Vector3(370.0, 13.0, 0), {"weapon": "sonic"})
	for b in [["shield", 60.0, 14.0], ["medkit", 96.0, 9.0], ["speed", 140.0, 14.0], ["medkit", 182.0, 2.0], ["magnet", 214.0, 15.0],
			["charge", 250.0, 3.0], ["medkit", 300.0, 6.5], ["shield", 318.0, 9.0], ["medkit", 364.0, 4.0], ["charge", 372.0, 15.0]]:
		Pickup.spawn(self, String(b[0]), Vector3(float(b[1]), float(b[2]), 0))
	# дуги монеток и тайники
	for c in [Vector3(24, 9, 0), Vector3(132, 7, 0), Vector3(196, 15, 0), Vector3(268, 4, 0), Vector3(334, 9, 0)]:
		for i in 7:
			var a := PI * i / 6.0
			Pickup.spawn(self, "coin", (c as Vector3) + Vector3(cos(a) * 3.0, sin(a) * 2.0, 0))
	Pickup.spawn(self, "chest", Vector3(36.0, 16.5, 0), {"tag": "secret"})
	Pickup.spawn(self, "chest", Vector3(300.0, 7.5, 0), {"tag": "secret"})
	Pickup.spawn(self, "chest", Vector3(4.0, 1.0, 0), {"tag": "secret"})


func _spawn_foes() -> void:
	# риф и корабль
	spawn_foe("jelly", Vector3(40, 11, 0))
	spawn_foe("jelly", Vector3(52, 6, 0))
	spawn_foe("moray", Vector3(70.2, 1.4, 0.3))
	spawn_foe("moray", Vector3(100.2, 1.4, 0.3))
	spawn_foe("shark", Vector3(80, 10, 0))
	spawn_foe("jelly", Vector3(92, 8, 0))
	# станция
	spawn_foe("jelly", Vector3(116, 10, 0))
	spawn_foe("jelly", Vector3(134, 5, 0))
	spawn_foe("ray", Vector3(146, 9, 0))
	spawn_foe("crab", Vector3(156, 0, 0))
	spawn_foe("rover", Vector3(128, 0, 0))
	spawn_foe("moray", Vector3(160.2, 1.4, 0.3))
	spawn_foe("jelly", Vector3(170, 12, 0))
	# сети
	spawn_foe("mine", Vector3(186, 4, 0))
	spawn_foe("mine", Vector3(198, 12, 0))
	spawn_foe("mine", Vector3(214, 7, 0))
	spawn_foe("mine", Vector3(228, 4, 0))
	spawn_foe("crab", Vector3(195, 0, 0))
	spawn_foe("crab", Vector3(218, 0, 0))
	spawn_foe("rover", Vector3(232, 0, 0))
	spawn_foe("shark", Vector3(210, 13, 0))
	# пещера
	spawn_foe("ray", Vector3(262, 4, 0))
	spawn_foe("jelly", Vector3(270, 6, 0))
	spawn_foe("moray", Vector3(270.2, 1.4, 0.3))
	spawn_foe("ray", Vector3(286, 5, 0))
	spawn_foe("rover", Vector3(282, 0, 0))
	spawn_foe("jelly", Vector3(296, 3, 0))
	if Game.difficulty > 0:
		spawn_foe("shark", Vector3(120, 14, 0))
		spawn_foe("jelly", Vector3(280, 7, 0))


func _skip_to(first: int) -> void:
	# для проверки (--wave=N): сразу к нужному заданию
	var xs := [6.0, 108.0, 176.0, 238.0, 306.0, 366.0, 382.0]
	cp_pos = Vector3(float(xs[first]), 7.0, 0)
	pearls = [0, 1, 1, 2, 3, 3, 3][first]
	if first >= 2:
		stations[1].ok = true
		_station_look(stations[1])
	for e in enemies.duplicate():
		if is_instance_valid(e) and (e as Node3D).global_position.x < cp_pos.x - 4.0:
			enemies.erase(e)
			(e as Node).queue_free()
	if first >= 3:
		for n in nets:
			n.done = true
			(n.node as Node3D).visible = false
	for h in heroes + partners:
		(h as Node3D).global_position = cp_pos + Vector3(h.player_index * 1.5, 0, 0)
	focus = cp_pos


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 6
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	objective = UiKit.label("", 32, Color("ffe14a"), 10)
	objective.set_anchors_preset(Control.PRESET_CENTER_TOP)
	objective.size = Vector2(1000, 44)
	objective.position = Vector2(-500, 54 if heroes.size() < 3 else 96)
	root.add_child(objective)
	counter_l = UiKit.label("", 26, Color("ffffff"), 8)
	counter_l.set_anchors_preset(Control.PRESET_CENTER_TOP)
	counter_l.size = Vector2(1000, 36)
	counter_l.position = Vector2(-500, objective.position.y + 40)
	root.add_child(counter_l)
	radio_l = UiKit.label("", 24, Color("aef0ff"), 8)
	radio_l.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	radio_l.size = Vector2(1100, 70)
	radio_l.position = Vector2(-550, -170)
	radio_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(radio_l)
	air_ui = AirBars.new()
	air_ui.level = self
	air_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	air_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(air_ui)
	for i in heroes.size():
		var wh := WeaponHud.new()
		root.add_child(wh)
		wh.setup(heroes[i], i)
		weapon_huds.append(wh)


## Полоски воздуха под панелями игроков.
class AirBars extends Control:
	var level: Node
	var _t := 0.0

	func _process(dt: float) -> void:
		_t += dt
		queue_redraw()

	func _draw() -> void:
		var n: int = level.heroes.size()
		for i in n:
			var h: Hero = level.heroes[i]
			var v: float = float(level.air.get(h, 100.0)) / 100.0
			var w := 262.0
			var x := 16.0
			if i == 1:
				x = size.x - 16.0 - w
			elif i == 2:
				x = size.x * 0.5 - w * 0.5
			var y := 82.0
			draw_rect(Rect2(x, y, w, 20), Color(0.02, 0.05, 0.12, 0.75))
			var c := Color("6ad8ff") if v > 0.25 else (Color("ff5a5a") if int(_t * 6.0) % 2 == 0 else Color("ffd23a"))
			draw_rect(Rect2(x + 3, y + 3, (w - 6) * clampf(v, 0, 1), 14), c)
			draw_string(get_theme_default_font(), Vector2(x + 8, y + 15), "ВОЗДУХ: лови пузыри" if v > 0.25 else "МАЛО ВОЗДУХА! ЛОВИ ПУЗЫРИ!", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)


func radio(text: String, t: float = 5.0) -> void:
	radio_l.text = "ШТАБ: " + text
	radio_l.modulate.a = 1.0
	_radio_t = t
	Sfx.play("sonar", 0.0, -8.0)


# ------------------------------------------------------------------ КАДР

func _physics_process(dt: float) -> void:
	_pause_input()
	if paused:
		return
	loot = loot.filter(func(p): return is_instance_valid(p))
	if _radio_t > 0.0:
		_radio_t -= dt
		radio_l.modulate.a = clampf(_radio_t, 0.0, 1.0)
	_air_tick(dt)
	_vents_tick(dt)
	_schools_tick()
	_darkness_tick(dt)
	match phase:
		"sea":
			m_t += dt
			_mission_tick(dt)
		"boss":
			_boss_tick(dt)
		"win":
			win_t += dt
			if win_t > 5.0:
				_finish(true)
		"over":
			_over_phase(dt)
	if smoke:
		_smoke_assist(dt)
	_update_camera(dt)


func _update_camera(dt: float) -> void:
	var c := focus
	if phase == "boss" or (phase == "win" and king):
		c = Vector3(ARENA.get_center().x, ARENA.get_center().y, 0)
	else:
		var pts: Array = []
		for h in _targets():
			pts.append((h as Node3D).global_position)
		if not pts.is_empty():
			c = Vector3.ZERO
			for p in pts:
				c += p
			c /= pts.size()
		c.y = clampf(c.y, 6.5, 11.0)
		c.z = 0.0
		if squid:
			c.x = maxf(c.x, squid_x + 9.0)
	focus = focus.lerp(c, minf(1.0, dt * 4.0)) if dt < 1.0 else c
	cam_x = focus.x
	zoom = move_toward(zoom, 0.0, dt * 2.0)
	var target := focus + Vector3(0, 0.8, CAM_DIST - zoom * 2.0)
	cam.position = cam.position.lerp(target, minf(1.0, dt * 6.0)) if dt < 1.0 else target
	var off := Vector3.ZERO
	if shake_t > 0.0:
		shake_t -= dt
		off = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake_amp * (shake_t / 0.3)
	cam.look_at(focus + off * 0.4, Vector3.UP)
	if _snow:
		_snow.global_position = Vector3(cam.global_position.x, 9.0, -3.0)
	for r in _rays:
		(r as MeshInstance3D).rotation.z += sin(Time.get_ticks_msec() * 0.0004 + (r as Node3D).position.x) * 0.0006


## Темнота: в пещере и в последней фазе босса.
func _darkness_tick(dt: float) -> void:
	var want := 0.0
	if focus.x > CAVE.x - 2.0 and focus.x < CAVE.y + 2.0:
		want = 0.85
	if king and is_instance_valid(king) and king.stage == 4 and king.hp > 0.0:
		want = 0.8
	darkness = move_toward(darkness, want, dt * 0.8)
	env.ambient_light_energy = lerpf(0.55, 0.05, darkness)
	sun.light_energy = lerpf(0.75, 0.05, darkness)
	env.background_color = Color("0a3a5a").lerp(Color("01060c"), darkness)
	env.fog_light_color = Color("0a4560").lerp(Color("010508"), darkness)
	fm.set_shader_parameter("caustics", 0.45 * (1.0 - darkness * 0.85))
	if backdrop_m:
		backdrop_m.set_shader_parameter("dark", darkness)


# ------------------------------------------------------------------ ВОЗДУХ

func add_air(h: Node, v: float) -> void:
	if h is Hero and (h as Hero).twin_leader and is_instance_valid((h as Hero).twin_leader):
		h = (h as Hero).twin_leader
	if air.has(h):
		air[h] = minf(100.0, float(air[h]) + v)
		if v >= 20.0 and v < 100.0:
			Fx.text(self, (h as Node3D).global_position + Vector3(0, 2.2, 0), "+ВОЗДУХ", Color("bff2ff"), 44, 0.6)


func _air_tick(dt: float) -> void:
	if phase in ["win", "over"]:
		return
	var drain: float = [0.9, 1.3, 1.7][Game.difficulty] * dt
	_air_warn_t -= dt
	for h in air.keys():
		if not is_instance_valid(h):
			air.erase(h)
			continue
		var hh := h as Hero
		# второй брат Твинс (им управляет компьютер) дышит вместе с братом игрока:
		# у них общий запас воздуха, и он не задыхается сам по себе
		if hh.twin_leader and is_instance_valid(hh.twin_leader):
			air[h] = float(air.get(hh.twin_leader, 100.0))
			continue
		if not hh.is_active() or hh.twin_away > 0.0:
			continue
		var v: float = float(air[h]) - drain
		for st in stations:
			if st.ok and hh.global_position.distance_to(st.pos) < 3.5:
				v += 30.0 * dt
				if randf() < dt * 6.0:
					Fx.particles(self, hh.chest(), Color(0.85, 0.97, 1.0), 2, 1.5, 0.5, 0.08, 2.0)
		v = clampf(v, 0.0, 100.0)
		air[h] = v
		if v <= 0.0:
			_air_hurt[h] = float(_air_hurt.get(h, 0.0)) - dt
			if float(_air_hurt[h]) <= 0.0:
				_air_hurt[h] = 1.0
				hh.invuln = 0.0
				hh.take_hit(null, 7.0, Vector3.ZERO, false)
				Fx.text(self, hh.global_position + Vector3(0, 2.4, 0), "НУЖЕН ВОЗДУХ!", Color("ff8a8a"), 48, 0.8)
		elif v < 30.0 and _air_warn_t <= 0.0 and not hh.bot:
			_air_warn_t = 6.0
			Sfx.play("alarm", 0.0, -8.0)
			Fx.text(self, hh.global_position + Vector3(0, 2.6, 0), "ЛОВИ ПУЗЫРИ!", Color("bff2ff"), 60, 1.2)
			radio("Мало воздуха! Лови большие пузыри (они поднимаются со дна) или постой у светящейся станции.", 4.0)
			# пузырь-подсказка появляется рядом, чтобы было видно, что ловить
			Pickup.spawn(self, "air", Vector3(hh.global_position.x + 2.5 * hh.facing, maxf(0.8, hh.global_position.y), 0), {"life": 20.0})


func _vents_tick(dt: float) -> void:
	_vent_t -= dt
	if _vent_t > 0.0:
		return
	_vent_t = 1.2
	for x in vents:
		if absf(float(x) - focus.x) < 22.0 and randf() < 0.35:
			Pickup.spawn(self, "air", Vector3(float(x), 0.8, 0), {"life": 30.0})
	# в бою с боссом пузыри появляются по краям арены
	if phase == "boss" and randf() < 0.6:
		var x2 := ARENA.position.x + 1.5 if randf() < 0.5 else ARENA.end.x - 1.5
		Pickup.spawn(self, "air", Vector3(x2, 1.0, 0), {"life": 25.0})


# ------------------------------------------------------------------ ДВИЖЕНИЕ И ГРАНИЦЫ

func _push_rocks(p: Vector3, r: float) -> Vector3:
	for rr in rocks:
		var g := (rr as Rect2).grow(r)
		if g.has_point(Vector2(p.x, p.y)):
			var left := p.x - g.position.x
			var right := g.end.x - p.x
			var down := p.y - g.position.y
			var up := g.end.y - p.y
			var m := minf(minf(left, right), minf(up, down))
			if m == left:
				p.x = g.position.x
			elif m == right:
				p.x = g.end.x
			elif m == down:
				p.y = g.position.y
			else:
				p.y = g.end.y
	return p


func swim_clamp(h: Hero, p: Vector3) -> Vector3:
	p.y = clampf(p.y, 0.2, TOP - 1.2)
	p.x = maxf(p.x, -4.0)
	p = _push_rocks(p, 0.5)
	if phase == "boss" or (phase == "win" and king):
		p.x = clampf(p.x, ARENA.position.x, ARENA.end.x)
		p.y = clampf(p.y, ARENA.position.y, ARENA.end.y)
	elif not h.twin_leader and heroes.size() > 1:
		var d := p - focus
		d.z = 0.0
		if d.length() > LEASH:
			p = focus + d.normalized() * LEASH
	return p


func clamp_fighter(f: Fighter) -> void:
	if f is DeepKing:
		return
	f.position.y = clampf(f.position.y, 0.0, TOP - 1.0)
	f.position = _push_rocks(f.position, 0.4 * f.size)
	if phase == "boss":
		f.position.x = clampf(f.position.x, ARENA.position.x, ARENA.end.x)


func floor_at(_x: float) -> float:
	return 0.0


## Течение в узкой расщелине у ворот (подталкивает вперёд во время погони).
func current_at(p: Vector3) -> Vector3:
	if squid and p.x > 320.0 and p.x < 366.0:
		return Vector3(1.2, 0, 0)
	return Vector3.ZERO


func respawn_pos(h: Hero) -> Vector3:
	var p := cp_pos
	if phase == "boss":
		p = Vector3(ARENA.position.x + 3.0, 8.0 + h.player_index * 1.5, 0)
	else:
		for o in heroes:
			if o != h and o.is_active():
				p = o.global_position + Vector3(-1.5, 1.0, 0)
				break
		if squid:
			p.x = maxf(p.x, squid_x + 10.0)
	return _push_rocks(p, 0.6)


func boss_arena() -> Rect2:
	return ARENA


# ------------------------------------------------------------------ ЗАДАНИЯ

func _start_mission(i: int) -> void:
	mission = i
	m_t = 0.0
	var m: Dictionary = MISSIONS[i]
	objective.text = String(m.title)
	counter_l.text = ""
	radio(String(m.radio), 7.0)
	hud.banner(("ЗАДАНИЕ %d\n%s" % [i + 1, m.title]) if i < MISSIONS.size() - 1 else "ФИНАЛ!\n" + String(m.title), 2.5)
	var alive := _alive_heroes()
	if not alive.is_empty():
		cp_pos = _push_rocks((alive[0] as Hero).global_position, 0.6)
	match i:
		0:
			Pickup.spawn(self, "chest", Vector3(88.0, 1.0, 0.3), {"tag": "wreck"})
		1:
			parts_got = 0
			for p in [Vector3(112, 15, 0), Vector3(138, 2, 0), Vector3(158, 12, 0), Vector3(174, 6, 0)]:
				Pickup.spawn(self, "part", p, {"tag": "station"})
		3:
			Pickup.spawn(self, "pearl", Vector3(299.0, 2.0, 0), {"tag": "cave"})
		4:
			_start_squid()
		6:
			_start_boss_fight()


func _mission_done() -> void:
	Sfx.play("win", 0.0, -4.0)
	hud.banner("ЗАДАНИЕ ВЫПОЛНЕНО!", 2.0)
	for h in heroes:
		if not h.out:
			h.score += 1200
			h.add_super(30.0)
			add_air(h, 100.0)
			h.hp = minf(h.max_hp, h.hp + h.max_hp * 0.3)
	counter_l.text = ""
	var next := mission + 1
	mission = -1
	get_tree().create_timer(2.5, false).timeout.connect(func(): _start_mission(next))


func _mission_tick(dt: float) -> void:
	match mission:
		0:
			counter_l.text = "Сундук в каюте корабля (жёлтый свет)"
		1:
			if parts_got < 4:
				counter_l.text = "Детали для станции: %d / 4" % parts_got
			else:
				counter_l.text = "Подплыви к сломанной станции!"
				for h in _targets():
					if (h as Node3D).global_position.distance_to(stations[1].pos) < 4.0:
						stations[1].ok = true
						_station_look(stations[1])
						Fx.burst(self, stations[1].pos, Color("7dffea"), 4.0, 0.6)
						Fx.text(self, (stations[1].pos as Vector3) + Vector3(0, 3, 0), "СТАНЦИЯ РАБОТАЕТ!", Color("7dffea"), 72, 1.5)
						_mission_done()
						break
		2:
			_nets_tick(dt)
		3:
			counter_l.text = "Жемчужины: %d / 3" % pearls
		4:
			_squid_tick(dt)
		5:
			_gate_tick(dt)


func _nets_tick(dt: float) -> void:
	var left := 0
	for n in nets:
		if n.done:
			continue
		left += 1
		var calf: Node3D = n.calf
		calf.rotation.z = sin(m_t * 6.0) * 0.15
		(calf.get_node("tail") as Node3D).rotation.z = sin(m_t * 10.0) * 0.4
	if _mama:
		return
	counter_l.text = "Дельфинята в сетях: %d" % left
	if left == 0 and m_t > 0.5:
		_mama = true
		# мама-дельфин приплывает и дарит жемчужину
		var mama := Node3D.new()
		add_child(mama)
		var d := _dolphin(mama, 1.2)
		mama.position = Vector3(focus.x - 16.0, 12.0, 0)
		var tw := create_tween()
		tw.tween_property(mama, "position", focus + Vector3(-1.0, 3.0, 0), 2.2).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func():
			Fx.text(self, mama.position + Vector3(0, 2.5, 0), "СПАСИБО! ВОТ ЖЕМЧУЖИНА!", Color("7dffb0"), 64, 2.0)
			Pickup.spawn(self, "pearl", mama.position + Vector3(1.5, -1.0, 0), {"tag": "dolphin"}))
		tw.tween_interval(2.0)
		tw.tween_property(mama, "position", focus + Vector3(30.0, 8.0, -6.0), 3.0)
		tw.tween_callback(mama.queue_free)
		d.rotation.y = 0.0
		counter_l.text = "Возьми жемчужину у мамы-дельфина!"


func _hit_net(p: Vector3, r: float, d: float) -> bool:
	for n in nets:
		if n.done:
			continue
		if (n.pos as Vector3).distance_to(Vector3(p.x, p.y, 0)) < 1.6 + r:
			n.hp = float(n.hp) - d
			Fx.particles(self, n.pos, Color("e8e0c8"), 4, 3.0, 0.3, 0.06, 1.0)
			if float(n.hp) <= 0.0:
				_free_calf(n)
			return true
	return false


func _free_calf(n: Dictionary) -> void:
	n.done = true
	var node: Node3D = n.node
	for c in node.get_children():
		if c != n.calf:
			(c as Node3D).visible = false
	Fx.debris(self, n.pos, Color("e8e0c8"), 10, 0.6)
	Fx.text(self, (n.pos as Vector3) + Vector3(0, 2.0, 0), "СВОБОДА! +800", Color("7dffb0"), 64, 1.3)
	Sfx.play("powerup", 0.0)
	for h in heroes:
		h.score += 800
	var calf: Node3D = n.calf
	var tw := create_tween()
	tw.tween_property(calf, "position", Vector3(6.0, 6.0, -4.0), 2.5)
	tw.tween_callback(node.queue_free)


func _start_squid() -> void:
	squid = Node3D.new()
	add_child(squid)
	squid_x = maxf(focus.x - 16.0, 290.0)
	squid.position = Vector3(squid_x, 9.0, -1.0)
	var skin := Models.mat(Color("c84a6a"), 0.1, 0.5)
	var spots := Models.mat(Color("8a2a4a"), 0.1, 0.6)
	Models.sph(squid, 2.2, Vector3(-3.0, 0, 0), skin, Vector3(2.0, 1.0, 1.0))
	Models.cyl(squid, 0.1, 3.0, Vector3(-7.0, 0, 0), skin, Vector3(0, 0, PI / 2), 1.2)
	for i in 6:
		Models.sph(squid, 0.4, Vector3(-4.0 + i * 0.6, 1.5 - absf(i - 2.5) * 0.2, 1.4), spots)
	for s in [-1.0, 1.0]:
		Models.sph(squid, 0.75, Vector3(0.2, 0.8, 1.2 * s), Models.mat(Color.WHITE, 0.0, 0.3))
		Models.sph(squid, 0.38, Vector3(0.55, 0.8, 1.45 * s), Models.mat(Color("101418"), 0.0, 0.2))
	for i in 8:
		var t := Models.pivot(squid, Vector3(1.2, -0.6 + (i % 4) * 0.4, (i / 4 - 0.5) * 1.2), "t%d" % i)
		for k in 5:
			Models.sph(t, 0.35 - k * 0.05, Vector3(0.6 + k * 0.7, 0, 0), skin)
	radio("ОГРОМНЫЙ КАЛЬМАР! Он слишком большой для узкой расщелины — плыви туда!", 5.0)
	shake(0.6)
	Sfx.play("roar", 0.0)


func _squid_tick(dt: float) -> void:
	if squid == null:
		return
	var sp := 3.2 + Game.difficulty * 0.6 + minf(m_t * 0.03, 1.2)
	squid_x += sp * dt
	var ty := 9.0
	var alive := _alive_heroes()
	if not alive.is_empty():
		ty = clampf((alive[0] as Hero).global_position.y, 3.0, 14.0)
	squid.position = Vector3(squid_x, lerpf(squid.position.y, ty, dt * 1.5), -1.0)
	for i in 8:
		var t := squid.get_node("t%d" % i) as Node3D
		t.rotation.z = sin(m_t * 3.0 + i * 0.8) * 0.5
		t.rotation.y = cos(m_t * 2.0 + i) * 0.3
	_squid_hit -= dt
	var lead := 0.0
	for h in _targets():
		var hp := (h as Node3D).global_position
		lead = maxf(lead, hp.x)
		if hp.x < squid_x + 5.0 and _squid_hit <= 0.0:
			_squid_hit = 0.8
			(h as Fighter).take_hit(null, 10.0, Vector3(9, 0, 0), false)
			(h as Node3D).global_position.x = squid_x + 6.0
			Fx.text(self, hp + Vector3(0, 2, 0), "ЩУПАЛЬЦЕ!", Color("ff8ab0"), 52, 0.7)
	var all_safe := true
	for h in alive:
		if (h as Node3D).global_position.x < 364.0:
			all_safe = false
	counter_l.text = "До расщелины: %d м" % int(maxf(0.0, 364.0 - lead))
	if all_safe and not alive.is_empty():
		Fx.text(self, squid.position + Vector3(0, 4, 0), "ЗАСТРЯЛ!", Color("ffe14a"), 90, 1.5)
		Sfx.play("roar", 0.0)
		var sq := squid
		squid = null
		var tw := create_tween()
		tw.tween_property(sq, "position", sq.position + Vector3(-30.0, -4.0, -8.0), 3.0)
		tw.tween_callback(sq.queue_free)
		_mission_done()


func _gate_tick(dt: float) -> void:
	counter_l.text = "Жемчужины: %d / 3 — подплыви к воротам" % pearls
	if gate_t < 0.0:
		for h in _targets():
			if (h as Node3D).global_position.x > GATE_X - 5.0 and pearls >= 3:
				gate_t = 0.0
				break
		return
	gate_t += dt
	for i in 3:
		var slot := gate.get_node("slot%d" % i) as MeshInstance3D
		if gate_t > 0.5 + i * 0.6 and slot.material_override == null:
			slot.material_override = Models.glow(Color("fff2f8"), 3.0)
			Sfx.play("coin", 0.0)
			Fx.burst(self, slot.global_position, Color("fff2f8"), 1.4, 0.3)
	if gate_t > 2.6 and gate_rect >= 0:
		rocks[gate_rect] = Rect2(-999, -999, 0, 0)
		gate_rect = -1
		Sfx.play("boom", 0.0)
		shake(0.8)
		var tw := create_tween()
		tw.tween_property(gate, "position:y", -TOP - 2.0, 2.5).set_ease(Tween.EASE_IN)
		hud.banner("ВОРОТА ОТКРЫТЫ!", 2.0)
		_mission_done()


func _start_boss_fight() -> void:
	phase = "boss"
	Sfx.music("music_boss7")
	objective.text = "ПОБЕДИ ГЛУБИННОГО ЦАРЯ!"
	counter_l.text = "Бей по жабрам, когда он УСТАЛ!"
	for e in enemies.duplicate():
		if is_instance_valid(e) and not (e as Fighter).is_dead():
			(e as Node).queue_free()
	enemies.clear()
	for h in heroes + partners:
		if is_instance_valid(h) and not h.out:
			(h as Node3D).global_position = Vector3(ARENA.position.x + 3.0, 7.0 + h.player_index * 1.5, 0)
			(h as Hero).vel = Vector3.ZERO
	king = KingScript.new()
	king.setup("deepking")
	king.level = self
	king.process_mode = Node.PROCESS_MODE_PAUSABLE
	king.position = Vector3(ARENA.end.x + 10.0, 6.0, 0)
	king.facing = -1
	add_child(king)
	enemies.append(king)
	boss = king
	_boss_intro_t = 0.0
	Sfx.play("roar", 0.0)
	shake(0.6)
	Pickup.spawn(self, "weapon", Vector3(ARENA.position.x + 2.0, 14.0, 0), {"weapon": "torpedo"})
	Pickup.spawn(self, "weapon", Vector3(ARENA.position.x + 2.0, 2.0, 0), {"weapon": "harpoon"})


func _boss_tick(dt: float) -> void:
	if king == null or not is_instance_valid(king):
		return
	if king.intro:
		_boss_intro_t += dt
		if _boss_intro_t > 3.0:
			king.intro = false
			hud.banner("БОСС\nДРЕВНИЙ ГЛУБИННЫЙ ЦАРЬ", 2.5)
			hud.show_boss(king, "ДРЕВНИЙ ГЛУБИННЫЙ ЦАРЬ")
			Sfx.play("roar", 0.0)


func deep_summon(n: int) -> void:
	for i in n:
		var x := ARENA.position.x - 1.0 if i % 2 == 0 else ARENA.end.x + 1.0
		var f := spawn_foe("piranha", Vector3(x, randf_range(3.0, 14.0), 0))
		f.facing = 1 if i % 2 == 0 else -1
	Fx.text(self, king.global_position + Vector3(0, 4, 0), "ПИРАНЬИ!", Color("ff8a6a"), 72, 1.2)


func on_deep_stage(st: int) -> void:
	hud.banner("ФАЗА %d!" % st, 1.8)
	radio(["", "", "Он закручивает ВОДОВОРОТ — отплывай от центра!", "Молнии! Светлые столбы — туда не плавай!", "Он ушёл в темноту! Следи за светящимся фонариком — он мигает перед броском!"][st], 5.0)
	for h in heroes:
		if h.is_active():
			h.hp = minf(h.max_hp, h.hp + h.max_hp * 0.4)
			add_air(h, 100.0)
	Fx.text(self, Vector3(ARENA.get_center().x, ARENA.end.y - 2.0, 1.0), "КОНТРОЛЬНАЯ ТОЧКА", Color("7dffb0"), 60, 1.5)


func on_boss_hp(_b: Fighter) -> void:
	pass


func _boss_defeated() -> void:
	phase = "win"
	win_t = 0.0
	for e in enemies.duplicate():
		if is_instance_valid(e) and e != king and not e.is_dead():
			(e as Fighter).take_hit(null, 999, Vector3.ZERO, false)
	hud.banner("ПОБЕДА!\nОКЕАН СПАСЁН!", 4.5)
	Sfx.stop_music()
	Sfx.play("win", 0.0)
	darkness = 0.0
	for h in heroes:
		if not h.out:
			h.score += 5000


# ------------------------------------------------------------------ ВРАГИ И ПОПАДАНИЯ

func spawn_foe(kind: String, at: Vector3) -> SeaFoe:
	var f: SeaFoe = SeaFoeScript.new()
	f.setup(kind)
	f.level = self
	f.process_mode = Node.PROCESS_MODE_PAUSABLE
	f.position = at
	add_child(f)
	enemies.append(f)
	return f


func spawn_monkey(kind: String, at: Vector3 = Vector3.INF) -> Monkey:
	if at == Vector3.INF:
		at = focus + Vector3(14.0, randf_range(-4, 4), 0)
	return spawn_foe(kind if kind in SeaFoe.STATS else "piranha", at)


func boss_summon(n: int, _kind: String = "small") -> void:
	deep_summon(n)


func melee_probe(p: Vector3, r: float, _by: Node) -> void:
	_hit_net(p, r, 12.0)


func shot_probe(s: Node) -> bool:
	var p: Vector3 = (s as Node3D).global_position
	if mission == 2 and _hit_net(p, 0.2, maxf(6.0, float(s.dmg))):
		return true
	if _push_rocks(p, 0.0).distance_to(p) > 0.01 and p.z > -2.0:
		return true
	return false


func blast_probe(p: Vector3, r: float, _s: Node) -> void:
	if mission == 2:
		_hit_net(p, r, 20.0)


func ray_probe(from: Vector3, dir: Vector3, length: float, _by: Node) -> void:
	if mission != 2:
		return
	var t := 1.0
	while t < length:
		if _hit_net(from + dir * t, 0.3, 15.0):
			return
		t += 1.0


func on_pickup(p: Node, h: Node) -> bool:
	match String(p.kind):
		"chest":
			if String(p.tag) == "wreck":
				pearls += 1
				Fx.text(self, (p as Node3D).global_position + Vector3(0, 2.0, 0), "СУНДУК! ЖЕМЧУЖИНА 1/3", Color("fff2f8"), 64, 1.8)
				(h as Hero).score += 1500
				Sfx.play("powerup", 0.0)
				if mission == 0:
					_mission_done()
				return true
			Fx.text(self, (p as Node3D).global_position + Vector3(0, 1.8, 0), "ТАЙНИК! +1000", Color("ffe14a"), 64, 1.4)
			(h as Hero).score += 1000
			for i in 6:
				var a := i * TAU / 6.0
				Pickup.spawn(self, "coin", (p as Node3D).global_position + Vector3(cos(a), sin(a), 0) * 1.6)
			return true
		"part":
			parts_got += 1
			Fx.text(self, (p as Node3D).global_position + Vector3(0, 1.5, 0), "ДЕТАЛЬ %d/4" % parts_got, Color("7dffea"), 56, 0.9)
			Sfx.play("coin", 0.0)
			(h as Hero).score += 200
			return true
		"pearl":
			pearls += 1
			Fx.text(self, (p as Node3D).global_position + Vector3(0, 1.8, 0), "ЖЕМЧУЖИНА %d/3" % pearls, Color("fff2f8"), 64, 1.5)
			Sfx.play("powerup", 0.0)
			(h as Hero).score += 1000
			if mission in [2, 3]:
				_mission_done()
			return true
	return false


func on_enemy_died(m: Monkey) -> void:
	super.on_enemy_died(m)
	if m is SeaFoe and randf() < 0.3:
		Pickup.spawn(self, ["air", "coin", "medkit", "weapon"][randi() % 4], m.global_position,
			{"weapon": ["torpedo", "harpoon", "sonic", "freeze", "shock"][randi() % 5], "life": 20.0})


func swap_twins(h: Hero) -> void:
	super.swap_twins(h)
	for i in weapon_huds.size():
		if i < heroes.size():
			(weapon_huds[i] as WeaponHud).hero = heroes[i]
	for p in heroes + partners:
		if is_instance_valid(p) and not air.has(p):
			air[p] = 100.0


# ------------------------------------------------------------------ ПРОИГРЫШ / ПРОВЕРКА

func _over_phase(dt: float) -> void:
	over_t += dt
	var left := 10.0 - over_t
	hud.update_continue(left, continues_left)
	if continues_left != 0 and over_t > 0.6:
		for h in heroes:
			if Pads.just(h.device, "confirm") or Pads.just(h.device, "start") or (smoke and over_t > 1.0):
				if continues_left > 0:
					continues_left -= 1
				for hh in heroes:
					hh.revive()
				if king and is_instance_valid(king):
					king.restore_stage()
					phase = "boss"
				else:
					phase = "sea"
				hud.hide_continue()
				return
	if left <= 0.0 or continues_left == 0 and over_t > 3.0:
		_finish(false)


func bot_goal(h: Hero) -> Vector3:
	if phase == "boss":
		return Vector3(ARENA.get_center().x - 6.0, 8.0, 0)
	var g := _goals()
	if g.is_empty():
		return Vector3(focus.x + 6.0, 8.0, 0)
	var best: Vector3 = g[0]
	for p in g:
		if (p as Vector3).distance_to(h.global_position) < best.distance_to(h.global_position):
			best = p
	return best


## Бот стоит у сети — бить вправо (сеть всегда правее точки подхода).
func bot_punch_dir(h: Hero) -> int:
	if mission != 2:
		return 0
	for n in nets:
		if not n.done and (n.pos as Vector3).distance_to(h.global_position) < 3.0:
			return 1 if (n.pos as Vector3).x > h.global_position.x else -1
	return 0


func _goals() -> Array:
	var g: Array = []
	for p in loot:
		if is_instance_valid(p) and String(p.kind) in ["part", "pearl"] or (is_instance_valid(p) and String(p.kind) == "chest" and String(p.tag) == "wreck"):
			g.append((p as Node3D).global_position)
	match mission:
		1:
			if parts_got >= 4:
				g.append(stations[1].pos)
		2:
			for n in nets:
				if not n.done:
					g.append((n.pos as Vector3) + Vector3(-1.5, 0, 0))
		4:
			g.append(Vector3(368.0, 9.0, 0))
		5:
			g.append(Vector3(GATE_X - 3.0, 9.0, 0))
	return g


func _smoke_assist(dt: float) -> void:
	_assist_t += dt
	if Engine.get_physics_frames() % 900 == 0:
		print("SMOKE sea mission=%d phase=%s pearls=%d enemies=%d x=%.0f t=%.0f" % [mission, phase, pearls, enemies.size(), focus.x, Engine.get_physics_frames() / 30.0])
		for h in heroes:
			print("  hero %s pos=%s vel=%s move=%s hp=%.0f air=%.0f st=%d" % [h.hero_id, h.global_position, h.vel, Pads.virtual[h.device].get("move"), h.hp, float(air.get(h, -1)), h.state])
	# боты не тонут в автотесте: воздух им добавляется понемногу
	for h in heroes:
		if h.bot:
			add_air(h, dt * 0.8)
	if _assist_t < 8.0 or phase != "sea":
		return
	_assist_t = 0.0
	for h in heroes:
		if not h.bot or not h.is_active():
			continue
		var g := bot_goal(h)
		if g.distance_to(h.global_position) > 6.0:
			var to := g + Vector3(-2.0, 0.5, 0)
			if squid:
				to.x = maxf(to.x, squid_x + 8.0)
			h.global_position = _push_rocks(to, 0.8)
			h.vel = Vector3.ZERO

