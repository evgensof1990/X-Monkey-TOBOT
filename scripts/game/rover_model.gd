class_name RoverModel
## Детальный робот-ровер на шести колёсах (враг раундов 6 и 7):
## колёса на балансирной подвеске (каждое качается само по неровностям), мачта с камерой,
## которая поворачивается к тоботу, антенна, солнечные панели, фары и мигалки, пушка.
## Если положить готовую модель в assets/models/vehicles/rover.glb — возьмётся она
## (колёса тогда не качаются, но мигалки и камера останутся).

const GLB := "res://assets/models/vehicles/rover.glb"


static func build(root: Node3D, col: Color, sea: bool = false) -> Dictionary:
	var p := {"wheels": [], "arms": [], "lights": [], "t": 0.0}
	var body := Models.pivot(root, Vector3(0, 0.95, 0), "body")
	p.body = body
	var paint := Models.paint(col)
	var dark := Models.mat(Color("2a2d33"), 0.8, 0.35)
	var steel := Models.mat(Color("8a8e98"), 0.85, 0.3)
	var rubber := Models.mat(Color("1a1b1e"), 0.0, 0.9)
	var gold := Models.mat(Color("d8a82a"), 0.9, 0.3)
	if ResourceLoader.exists(GLB):
		var inst: Node3D = (load(GLB) as PackedScene).instantiate()
		body.add_child(inst)
		inst.position.y = -0.95
	else:
		# корпус: нижняя рама, верхний короб с панелями и заклёпками
		Models.box(body, Vector3(2.0, 0.3, 1.2), Vector3(0, 0, 0), dark)
		Models.box(body, Vector3(1.7, 0.5, 1.05), Vector3(0, 0.38, 0), paint, Vector3.ZERO, 0.08)
		for i in 4:
			Models.box(body, Vector3(0.36, 0.03, 0.9), Vector3(-0.6 + i * 0.4, 0.64, 0), Models.mat(col.darkened(0.25), 0.5, 0.4))
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				Models.sph(body, 0.035, Vector3(0.8 * sx, 0.5, 0.53 * sz), steel)
		# решётка радиатора и фары
		Models.box(body, Vector3(0.05, 0.25, 0.8), Vector3(0.87, 0.3, 0), dark)
		for i in 5:
			Models.box(body, Vector3(0.06, 0.2, 0.03), Vector3(0.89, 0.3, -0.3 + i * 0.15), steel)
		for sz in [-1.0, 1.0]:
			Models.sph(body, 0.09, Vector3(0.9, 0.42, 0.38 * sz), Models.glow(Color("fff2c0"), 3.0))
		# солнечные панели по бокам (раскрыты)
		for sz in [-1.0, 1.0]:
			var pan := Models.pivot(body, Vector3(-0.2, 0.62, 0.55 * sz))
			Models.box(pan, Vector3(1.1, 0.03, 0.55), Vector3(0, 0, 0.3 * sz), Models.mat(Color("1a3a7a"), 0.6, 0.2, 0.15), Vector3(0.25 * sz, 0, 0))
			for k in 3:
				Models.box(pan, Vector3(0.02, 0.035, 0.55), Vector3(-0.35 + k * 0.35, 0.0, 0.3 * sz), steel, Vector3(0.25 * sz, 0, 0))
		# выхлоп / баллоны сзади
		for sz in [-1.0, 1.0]:
			Models.cyl(body, 0.08, 0.5, Vector3(-0.9, 0.45, 0.3 * sz), steel, Vector3(0, 0, PI / 2))
		if sea:
			# под водой — винты-движители и баллон с воздухом
			Models.cyl(body, 0.18, 0.9, Vector3(-0.3, 0.75, 0), Models.paint(Color("e0b020")), Vector3(0, 0, PI / 2))
	# мачта с камерой (поворачивается к цели)
	var mast := Models.pivot(body, Vector3(0.45, 0.62, 0), "mast")
	Models.cyl(mast, 0.05, 0.7, Vector3(0, 0.35, 0), steel)
	var cam := Models.pivot(mast, Vector3(0, 0.75, 0), "cam")
	Models.box(cam, Vector3(0.22, 0.2, 0.42), Vector3.ZERO, paint)
	for sz in [-1.0, 1.0]:
		Models.cyl(cam, 0.06, 0.08, Vector3(0.12, 0.02, 0.1 * sz), dark, Vector3(0, 0, PI / 2))
		Models.sph(cam, 0.04, Vector3(0.16, 0.02, 0.1 * sz), Models.glow(Color("ff3a3a"), 3.0))
	p.mast = mast
	p.cam = cam
	# антенна-пружинка с огоньком
	var ant := Models.pivot(body, Vector3(-0.6, 0.62, 0.3), "ant")
	Models.cyl(ant, 0.015, 0.9, Vector3(0, 0.45, 0), steel)
	var tip := Models.sph(ant, 0.05, Vector3(0, 0.92, 0), Models.glow(Color("4aff6a"), 3.0))
	p.ant = ant
	p.lights.append(tip)
	# мигалка на крыше
	var beacon := Models.sph(body, 0.08, Vector3(-0.2, 0.7, -0.3), Models.glow(Color("ffb020"), 3.0))
	p.lights.append(beacon)
	# пушка
	var gun := Models.pivot(body, Vector3(0.1, 0.72, 0), "gun")
	Models.cyl(gun, 0.13, 0.2, Vector3.ZERO, dark)
	Models.cyl(gun, 0.05, 0.6, Vector3(0.3, 0.05, 0), steel, Vector3(0, 0, PI / 2))
	Models.torus(gun, 0.05, 0.07, Vector3(0.6, 0.05, 0), gold, Vector3(0, 0, PI / 2))
	p.gun = gun
	# балансирная подвеска: по 3 колеса с каждой стороны
	for sz in [-1.0, 1.0]:
		var rocker := Models.pivot(root, Vector3(0.0, 0.8, 0.68 * sz))
		Models.box(rocker, Vector3(1.6, 0.08, 0.08), Vector3(0, -0.1, 0), steel, Vector3(0, 0, 0.05))
		p.arms.append(rocker)
		for i in 3:
			var x := -0.75 + i * 0.75
			var strut := Models.pivot(rocker, Vector3(x, -0.1, 0))
			Models.cyl(strut, 0.04, 0.4, Vector3(0, -0.2, 0), steel)
			Models.cyl(strut, 0.06, 0.15, Vector3(0, -0.12, 0), Models.paint(Color("e0b020")))
			var wheel := Models.pivot(strut, Vector3(0, -0.45, 0.1 * sz))
			Models.cyl(wheel, 0.32, 0.26, Vector3.ZERO, rubber, Vector3(PI / 2, 0, 0))
			Models.cyl(wheel, 0.2, 0.28, Vector3.ZERO, steel, Vector3(PI / 2, 0, 0))
			for k in 6:
				var a := k * TAU / 6.0
				Models.box(wheel, Vector3(0.07, 0.07, 0.3), Vector3(cos(a) * 0.31, sin(a) * 0.31, 0), rubber)
			(p.wheels as Array).append({"wheel": wheel, "strut": strut, "x": x})
	return p


## Анимация: колёса крутятся, подвеска «играет» на неровностях, камера смотрит на цель,
## антенна качается, огоньки мигают.
static func animate(p: Dictionary, dt: float, speed: float, look_yaw: float) -> void:
	p.t = float(p.t) + dt
	var t: float = p.t
	for w in p.wheels:
		var wheel: Node3D = w.wheel
		var strut: Node3D = w.strut
		wheel.rotate_object_local(Vector3(0, 0, 1), -speed * dt / 0.32)
		# каждое колесо — на своей «кочке»
		strut.position.y = -0.1 + sin(t * (2.0 + absf(speed)) + float(w.x) * 3.1 + wheel.get_instance_id() % 7) * 0.06 * minf(1.0, absf(speed) * 0.4 + 0.2)
	for i in p.arms.size():
		(p.arms[i] as Node3D).rotation.z = sin(t * 2.3 + i) * 0.03 * minf(1.0, absf(speed))
	var body: Node3D = p.body
	body.position.y = 0.95 + sin(t * 9.0) * 0.015 * minf(1.0, absf(speed))
	body.rotation.z = -clampf(speed * 0.01, -0.06, 0.06)
	var cam: Node3D = p.cam
	cam.rotation.y = lerp_angle(cam.rotation.y, look_yaw, minf(1.0, dt * 5.0))
	(p.mast as Node3D).rotation.z = sin(t * 0.7) * 0.05
	(p.ant as Node3D).rotation.z = sin(t * 3.0) * 0.15 - speed * 0.02
	(p.ant as Node3D).rotation.x = cos(t * 2.4) * 0.08
	for i in p.lights.size():
		(p.lights[i] as Node3D).visible = int(t * (3.0 + i)) % 2 == 0
