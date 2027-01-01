class_name Play
extends Node3D
## Сцена игры: мир, транспорт, жители, два экрана и проказы.

const PRANKS := {
	"swap": ["Подмена!", "Поставь разбитую машину вместо чужой целой и подожди хозяина"],
	"clean": ["Ловкая рука", "Подмени чужую машину на другую, но целую"],
	"steal": ["Где моя машина?!", "Угони машину, чтобы хозяин это увидел"],
	"wreck": ["В лепёшку", "Разбей машину до конца"],
	"drown": ["Подводная парковка", "Утопи машину в реке или в море"],
	"secret": ["Тайный груз", "Спрячь машину в грузовом самолёте перед рейсом"],
	"airdrop": ["Машина с неба", "Открой рампу в полёте и сбрось машину"],
	"ram": ["Поезд-таран", "Врежься поездом в машину"],
	"rails": ["Опасный переезд", "Оставь машину на рельсах и дождись поезда"],
	"rider": ["Зайцем на поезде", "Загони машину на платформу поезда"],
	"cruise": ["Морской круиз", "Загрузи машину на паром и закрой рампу"],
	"magnet": ["Магнитная кража", "Подними машину вертолётом"],
	"fly": ["Первый полёт", "Продержись в воздухе на самолёте"],
	"chute": ["Прыжок с парашютом", "Выйди из самолёта или вертолёта в небе"],
	"dive": ["Морское дно", "Опустись на подводной лодке на глубину"],
	"jump": ["Полёт на машине", "Прыгни на машине с трамплина"],
	"speed": ["Молния", "Разгонись на машине до 180 км/ч"],
	"paint": ["Новый цвет", "Почини и перекрась машину в мастерской"],
}
const SPAWN := [Vector3(113, 0.1, -3), Vector3(118, 0.1, -3)]

var world: World
var players: Array[Player] = []
var rides: Array = []
var owners: Array[CarOwner] = []
var citizens: Array[Citizen] = []
var traffic: Traffic
var train: Train
var cargo: Airplane
var running := false
var ui: CanvasLayer
var screens: Array = []          # {box, vp}
var title: TitleUi
var pause: PauseUi
var demo_cam: Camera3D
var rng := RandomNumberGenerator.new()
var _sec := 0.0
var _demo := 0.0
var _garage_cd := {}
var _pips := {}


func _ready() -> void:
	Game.world = self
	rng.randomize()
	if Game.args.has("seed"):
		rng.seed = int(Game.args.seed)
	process_mode = Node.PROCESS_MODE_PAUSABLE
	world = World.new()
	add_child(world)
	world.build(2)
	_fleet()
	_people()
	ui = CanvasLayer.new()
	ui.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(ui)
	demo_cam = Camera3D.new()
	demo_cam.far = 3500.0
	demo_cam.fov = 58.0
	demo_cam.cull_mask = 0x3ff | (1 << 10)
	add_child(demo_cam)
	title = TitleUi.new()
	title.play = self
	ui.add_child(title)
	pause = PauseUi.new()
	pause.play = self
	ui.add_child(pause)
	Snd.music("music_title")
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), false)


# ---------- транспорт ----------
func add_car(k: String, tr: Transform3D, c: Variant = null) -> Car:
	var car := Car.make(k, c if c is Color else Car.COLORS[rng.randi() % Car.COLORS.size()])
	if k == "firetruck" and c == null:
		car.color = Car.COLORS[0]
	car.transform = tr
	add_child(car)
	rides.append(car)
	return car


func random_kind(traffic_only: bool = false) -> String:
	var l := ["cross", "suv", "mini", "ioniq", "cross", "suv", "mini", "ioniq", "sport", "lambo"]
	if traffic_only and rng.randf() < 0.08:
		return "firetruck"
	return l[rng.randi() % l.size()]


func remove_ride(r: Node) -> void:
	rides.erase(r)
	r.queue_free()


func _add(r: Node3D, p: Vector3, yaw: float) -> Node3D:
	r.position = p
	r.rotation.y = yaw
	add_child(r)
	rides.append(r)
	return r


func _fleet() -> void:
	# парковка у старта
	var lot := ["lambo", "suv", "mini", "sport", "firetruck", "ioniq", "tractor", "cross", "tank"]
	var x := 108.6
	for k in lot:
		var big: bool = k in ["firetruck", "tank"]
		if big:
			x += 1.2
		add_car(k, Transform3D(Basis(Vector3.UP, PI), Vector3(x, 0.05, -13.2)))
		x += 3.1 + (1.9 if big else 0.0)
	# аэродром
	cargo = _add(Airplane.make("cargo"), Vector3(-398, 0.05, 20), PI / 2) as Airplane
	cargo.route = FlightRoute.new(cargo)
	cargo.route.sign = Kit.label(self, "", Vector3(-378, 7.5, 20), 1.1, Color(1, 0.8, 0.2), true)
	_add(Airplane.make("jet"), Vector3(-405, 0.05, 64), PI / 2)
	_add(Airplane.make("jet"), Vector3(-405, 0.05, 84), PI / 2)
	_add(Heli.new(), Vector3(-372, 0.05, -48), PI / 2)
	_add(Heli.new(), Vector3(150, 0.05, 3), 0.4)
	add_car("suv", Transform3D(Basis(Vector3.UP, 0.3), Vector3(-362, 0.05, 8)))
	add_car("mini", Transform3D(Basis(Vector3.UP, 1.3), Vector3(-360, 0.05, 48)))
	# порт
	_add(Boat.make("ferry"), Vector3(95, Layout.WATER - 2.6, 332.5), 0.0)
	_add(Boat.make("speedboat"), Vector3(24.5, Layout.WATER - 0.4, 318), PI)
	_add(Boat.make("speedboat"), Vector3(15.2, Layout.WATER - 0.4, 322), PI)
	_add(Boat.make("sub"), Vector3(25.5, Layout.WATER - 2.2, 332), PI)
	_add(Boat.make("speedboat"), Vector3(Layout.river_x(40) + 8, Layout.WATER - 0.4, 40), 0.0)
	add_car("cross", Transform3D(Basis(Vector3.UP, 2.0), Vector3(118, 0.05, 275)))
	add_car("sport", Transform3D(Basis(Vector3.UP, 0.2), Vector3(70, 0.05, 282)))
	# вокзал
	train = Train.new()
	add_child(train)
	rides.append(train)
	add_car("mini", Transform3D(Basis(Vector3.UP, -0.4), Vector3(4, 0.05, -228)))
	# машины с хозяевами: напротив подъездов
	var doors := world.city.doors.duplicate()
	var n := 0
	for i in doors.size():
		var d: Vector3 = doors[(i * 7) % doors.size()]
		if n >= 16:
			break
		var zr: float = Layout.ZS[0]
		for z in Layout.ZS:
			if absf(z - d.z) < absf(zr - d.z):
				zr = z
		var side := signf(d.z - zr)
		var p := Vector3(d.x, 0.05, zr + side * Layout.PARK)
		if absf(d.z - zr) > 20.0 or not free_at(p, 8.0):
			continue
		# места размечены через 6.5 м
		p.x = roundf(p.x / 6.5) * 6.5
		var car := add_car(random_kind(), Transform3D(Basis(Vector3.UP, -PI / 2 if side > 0 else PI / 2), p))
		var o := CarOwner.new()
		o.look = ["chimp", "simio", "trooper", "cowgirl", "robot", "robot2"][n % 6]
		add_child(o)
		o.setup(car, d)
		owners.append(o)
		n += 1
	traffic = Traffic.new()
	add_child(traffic)
	traffic.spawn(int(Game.args.get("traffic", "12")))
	var tl := TrafficLight.new()
	add_child(tl)
	tl.build(traffic)


func _people() -> void:
	var looks := ["chimp", "robot", "simio", "cowgirl", "trooper", "robot2"]
	for i in 14:
		var c := Citizen.new()
		c.look = looks[i % looks.size()]
		c.spd = rng.randf_range(1.2, 1.8)
		var b := Vector2i(rng.randi() % 4, rng.randi() % 5)
		if i < 3:
			b = City.LOT_B if i == 0 else City.PARK_B
		var r := City.block_rect(b).grow(-(Layout.HW + 2.4))
		c.path = [Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, 0, r.position.y), Vector3(r.end.x, 0, r.end.y), Vector3(r.position.x, 0, r.end.y)]
		if i % 2 == 0:
			c.path.reverse()
		c.pi = rng.randi() % 4
		c.position = c.path[c.pi].lerp(c.path[(c.pi + 3) % 4], rng.randf())
		add_child(c)
		citizens.append(c)


func free_at(p: Vector3, r: float) -> bool:
	for q in rides:
		if is_instance_valid(q) and not q is Train and q.global_position.distance_to(p) < r:
			return false
	return true


func nobody_near(p: Vector3, r: float) -> bool:
	for q in players:
		if q.global_position.distance_to(p) < r:
			return false
	return true


# ---------- старт ----------
func start(devs: Array) -> void:
	Game.devs = devs
	Game.players = devs.size()
	title.visible = false
	demo_cam.current = false
	for i in devs.size():
		var pl := Player.new()
		pl.idx = i
		pl.dev = devs[i]
		pl.position = SPAWN[i]
		pl.rotation.y = 0.0
		add_child(pl)
		players.append(pl)
		_screen(pl, devs.size())
	get_viewport().disable_3d = true
	_layout()
	get_viewport().size_changed.connect(_layout)
	running = true
	Snd.music("music_level6")
	for pl in players:
		pl.hud.toast("Добро пожаловать в город!", "Садись в любой транспорт и делай что хочешь", pl.color())


func _screen(pl: Player, n: int) -> void:
	var box := SubViewportContainer.new()
	box.stretch = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(box)
	ui.move_child(box, 0)
	var vp := SubViewport.new()
	vp.world_3d = get_viewport().world_3d
	vp.audio_listener_enable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.positional_shadow_atlas_size = 2048
	box.add_child(vp)
	var pm := ShaderMaterial.new()
	pm.shader = load("res://shaders/post.gdshader")
	box.material = pm
	var cam := Camera3D.new()
	cam.far = 3500.0
	cam.near = 0.12
	cam.cull_mask = 0x3ff | (1 << (10 + pl.idx))
	vp.add_child(cam)
	cam.current = true
	pl.cam = cam
	pl.post = pm
	# зеркальный вид для отражений в воде
	var rv := SubViewport.new()
	rv.world_3d = get_viewport().world_3d
	rv.render_target_update_mode = SubViewport.UPDATE_DISABLED
	rv.positional_shadow_atlas_size = 0
	add_child(rv)
	var rc := Camera3D.new()
	rc.far = 1800.0
	rc.cull_mask = 0x3ff
	rv.add_child(rc)
	rc.current = true
	var re := world.env.duplicate() as Environment
	re.ssao_enabled = false
	re.ssil_enabled = false
	re.ssr_enabled = false
	re.glow_enabled = false
	re.volumetric_fog_enabled = false
	rc.environment = re
	pl.refl_vp = rv
	pl.refl_cam = rc
	pl.water_mat = world.water.surf[pl.idx].material_override
	pl.water_mat.set_shader_parameter("refl_tex", rv.get_texture())
	var ue := world.env.duplicate() as Environment
	ue.volumetric_fog_enabled = false
	ue.fog_light_color = Color(0.03, 0.20, 0.24)
	ue.fog_light_energy = 1.0
	ue.fog_density = 0.045
	ue.fog_sun_scatter = 0.0
	ue.fog_aerial_perspective = 0.0
	ue.fog_sky_affect = 1.0
	ue.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ue.ambient_light_color = Color(0.25, 0.6, 0.65)
	ue.ambient_light_energy = 0.7
	pl.env_under = ue
	var hud := Hud.new()
	hud.player = pl
	hud.play = self
	ui.add_child(hud)
	ui.move_child(hud, ui.get_child_count() - 3)
	pl.hud = hud
	screens.append({"box": box, "vp": vp, "hud": hud, "rv": rv})


func _layout() -> void:
	var s := get_viewport().get_visible_rect().size
	var n := screens.size()
	for i in n:
		var gap := 3.0 if n > 1 else 0.0
		var w := (s.x - gap) / n
		var r := Rect2(i * (w + gap), 0, w, s.y)
		screens[i].box.position = r.position
		screens[i].box.size = r.size
		screens[i].hud.position = r.position
		screens[i].hud.size = r.size
		var k: float = [0.3, 0.5, 0.75][Game.quality]
		screens[i].rv.size = Vector2i(r.size * k)
		var vp: SubViewport = screens[i].vp
		vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][Game.quality]
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if Game.quality == 0 else Viewport.SCREEN_SPACE_AA_DISABLED
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
		vp.scaling_3d_scale = [0.7, 1.0, 1.0][Game.quality]


func apply_quality() -> void:
	world.apply_quality()
	_layout()


func _process(dt: float) -> void:
	if not running:
		# облёт города в меню
		_demo += dt
		var a := _demo * 0.05 + 0.9
		var c := Vector3(90, 14, 90)
		demo_cam.look_at_from_position(c + Vector3(sin(a) * 210, 62 + 18 * sin(_demo * 0.11), cos(a) * 210), c)
		demo_cam.current = true


func _physics_process(dt: float) -> void:
	_sec += dt
	_trains()
	_garage(dt)
	if _sec > 1.0:
		_sec = 0.0
		if running:
			for o in owners:
				o.check()
			_rescue()
	if running:
		for p in players:
			if Pads.just(p.dev, "start"):
				pause.open(p.dev)
				return


func _trains() -> void:
	var d := train.d
	for i in world.infra.crossings.size():
		var q := train.curve.get_closest_offset(Layout.crossings()[i][0])
		var ahead := fposmod(q - d, train.L)
		var behind := fposmod(d - q, train.L)
		world.infra.crossings[i].closed = (ahead < 30.0 + maxf(train.v, 0) * 4.5 and train.v > 0.5) or behind < 84.0


func _garage(dt: float) -> void:
	for p in players:
		if p.ride is Car:
			var l: Vector3 = p.ride.global_position - world.city.garage_pos
			var cd := float(_garage_cd.get(p, 0.0)) - dt
			if absf(l.x) < 5.0 and absf(l.z) < 3.5 and cd <= 0.0:
				cd = 6.0
				var c: Color = p.ride.color
				while c == p.ride.color:
					c = Car.COLORS[rng.randi() % Car.COLORS.size()]
				p.ride.repair(c)
				Snd.at("powerup", p.ride.global_position, 2.0)
				Fx.burst(self, p.ride.global_position + Vector3.UP, "dust", 1.6)
				prank(p, "paint")
			_garage_cd[p] = cd


## Возвращаем технику, которую бросили далеко от места или утопили.
func _rescue() -> void:
	for r in rides:
		if not r is Vehicle or not is_instance_valid(r):
			continue
		if r.driver != null or r.carrier != null or r.has_meta("ai") or r.owner_ped != null:
			r.idle_t = 0.0
			continue
		var moved: bool = r.global_position.distance_to(r.home.origin) > 25.0
		var bad: bool = r.sunk or r.damage > 85.0 or r.global_position.y < -25.0
		if (moved or bad) and nobody_near(r.global_position, 80.0):
			r.idle_t += 1.0
			var lim := 45.0 if bad or not r is Car else 150.0
			if r.idle_t > lim and nobody_near(r.home.origin, 45.0) and free_at(r.home.origin, 4.0):
				r.idle_t = 0.0
				r.repair(r.color)
				r.sunk = false
				r.global_transform = r.home
				r.linear_velocity = Vector3.ZERO
				r.angular_velocity = Vector3.ZERO
				if r is Boat:
					r.moored = true
		else:
			r.idle_t = 0.0


# ---------- события и проказы ----------
func prank(p: Node, id: String) -> void:
	if not p is Player or p.done.has(id):
		return
	p.done[id] = true
	var d: Array = PRANKS[id]
	p.hud.toast("ПРОКАЗА: " + d[0], "%d из %d" % [p.done.size(), PRANKS.size()], Color(1, 0.82, 0.25))
	Snd.ui("win" if p.done.size() == PRANKS.size() else "powerup", -4.0)


func on_enter(p: Player, r: Node) -> void:
	var names := {"cargo": "Можно угнать рейс. Рампа открыта!"}
	p.hud.ride_changed(r, names.get(r.kind, ""))
	if r is Vehicle and r.owner_ped != null and r.owner_ped.phase == "home":
		p.hud.toast("Это чужая машина…", "Хозяин скоро выйдет. Может, поставить ему другую?", Color(1, 0.7, 0.4))


func on_crash(v: Vehicle, pw: float, _who: Object) -> void:
	if v.damage >= 100.0 and v is Car:
		prank(v.driver if v.driver else v.last_driver, "wreck")
	if v.has_meta("ai") and pw > 3.0:
		v.horn(true)
		var ref: WeakRef = weakref(v)
		get_tree().create_timer(0.8).timeout.connect(func(): if ref.get_ref(): ref.get_ref().horn(false))


func on_sunk(v: Vehicle) -> void:
	if v is Car:
		prank(v.last_driver, "drown")


func on_loaded(host: Node, items: Array) -> void:
	for v in items:
		var p: Node = v.driver if v.driver else v.last_driver
		if host is Train:
			prank(p, "rider")
		elif host is Boat:
			prank(p, "cruise")
			prank(host.driver, "cruise")
		if p is Player and p.hud and not host is Train:
			p.hud.toast("Груз закреплён", v.title + " внутри", p.color())


func on_takeoff(pl: Airplane) -> void:
	for v in pl.bay.items:
		prank(v.driver if v.driver else v.last_driver, "secret")


func on_landed(pl: Airplane) -> void:
	if pl.bay.items.is_empty():
		return
	var c := Citizen.new()
	c.look = "robot2"
	c.state = "script"
	c.position = Vector3(-377, 0, 26)
	add_child(c)
	c.rotation.y = PI / 2
	c.body.play("scratch")
	c.say("Откуда в самолёте\n%s?!" % pl.bay.items[0].title.to_lower(), 9.0)
	var who: Node = pl.bay.items[0].last_driver
	_pip(who if who is Player else null, c)
	get_tree().create_timer(11.0).timeout.connect(c.queue_free)


func on_airdrop(pl: Airplane, _n: int) -> void:
	prank(pl.driver, "airdrop")


func on_lifted(h: Heli, v: Vehicle) -> void:
	if v is Car:
		prank(h.driver, "magnet")


func on_train_hit(t: Train, v: Vehicle) -> void:
	if t.driver:
		prank(t.driver, "ram")
	prank(v.driver if v.driver else v.last_driver, "rails")
	if absf(t.v) > 8.0:
		Fx.burst(self, v.global_position + Vector3.UP, "spark", 2.0)


func show_owner(o: CarOwner) -> void:
	_pip(o.culprit, o)


func _pip(who: Player, target: Node3D) -> void:
	for p in players:
		if p == who or who == null:
			p.hud.watch(target)
