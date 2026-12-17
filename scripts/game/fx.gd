class_name Fx
## Эффекты: искры от ударов, взрывы, всплывающие надписи.

# Готовые сетки и кривые используются повторно, чтобы не создавать их на каждый удар.
static var _balls := {}
static var _curve: Curve
static var _dust_curve: Curve
static var _dust_mat: StandardMaterial3D
# Модели эффектов (assets/models/fx, авторы — в CREDITS.md)
static var _fx_mesh := {}
static var _fire_mat: ShaderMaterial
static var _add_mats := {}


## Сетка из модели эффекта (берём первую MeshInstance3D из .glb).
static func fx_mesh(name: String) -> Mesh:
	if not _fx_mesh.has(name):
		var inst: Node = (load("res://assets/models/fx/%s.glb" % name) as PackedScene).instantiate()
		var mi := inst.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		_fx_mesh[name] = mi.mesh
		var src := mi.mesh.surface_get_material(0) as BaseMaterial3D
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/fx_add.gdshader")
		if src and src.albedo_texture:
			sm.set_shader_parameter("tex", src.albedo_texture)
		_add_mats[name] = sm
		inst.free()
	return _fx_mesh[name]


static func add_mat(name: String) -> ShaderMaterial:
	fx_mesh(name)
	return _add_mats[name]


## Огненный шар из модели взрыва: раздувается, крутится и тает в дым.
static func fireball(parent: Node, pos: Vector3, radius: float = 1.5, dur: float = 0.75) -> void:
	if _fire_mat == null:
		_fire_mat = ShaderMaterial.new()
		_fire_mat.shader = load("res://shaders/fx_fire.gdshader")
	var m := MeshInstance3D.new()
	m.mesh = fx_mesh("boom")
	m.material_override = _fire_mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	m.global_position = pos
	m.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
	m.set_instance_shader_parameter("seed", randf() * 50.0)
	m.scale = Vector3.ONE * radius * 0.35
	var tw := m.create_tween()
	tw.set_parallel(true)
	tw.tween_property(m, "scale", Vector3.ONE * radius * 1.25, dur).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "rotation:y", m.rotation.y + 1.2, dur)
	tw.tween_property(m, "global_position:y", pos.y + radius * 0.35, dur)
	tw.tween_method(func(v: float): m.set_instance_shader_parameter("t", v), 0.0, 1.0, dur)
	tw.chain().tween_callback(m.queue_free)


## Вспышка искр от модели sparksexplosion — для ударов.
static func hit_flash(parent: Node, pos: Vector3, color: Color, size: float = 1.0) -> void:
	var m := MeshInstance3D.new()
	m.mesh = fx_mesh("sparks")
	m.material_override = add_mat("sparks")
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	m.global_position = pos
	m.rotation = Vector3(randf_range(-0.5, 0.5), randf() * TAU, randf() * TAU)
	m.set_instance_shader_parameter("col", color)
	m.scale = Vector3.ONE * size * 0.5
	var tw := m.create_tween()
	tw.set_parallel(true)
	tw.tween_property(m, "scale", Vector3.ONE * size * 1.6, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float): m.set_instance_shader_parameter("fade", v), 1.0, 0.0, 0.22)
	tw.chain().tween_callback(m.queue_free)


## Лазерный луч (модель laser_shot) от a до b, гаснет за dur секунд.
static func laser(parent: Node, a: Vector3, b: Vector3, color: Color, width: float = 1.0, dur: float = 0.25) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = fx_mesh("laser_shot")
	m.material_override = add_mat("laser_shot")
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	var len := maxf(0.01, a.distance_to(b))
	var y := (b - a) / len
	var x := y.cross(Vector3.UP)
	if x.length() < 0.1:
		x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	var z := x.cross(y).normalized()
	# у модели луч вытянут вдоль оси Z
	m.global_transform = Transform3D(Basis(x * width * 4.0, z * width * 4.0, y * len / 2.0), (a + b) * 0.5)
	m.set_instance_shader_parameter("col", color)
	if dur > 0.0:
		var tw := m.create_tween()
		tw.tween_method(func(v: float): m.set_instance_shader_parameter("fade", v), 1.0, 0.0, dur)
		tw.tween_callback(m.queue_free)
	return m


static func _fade_curve() -> Curve:
	if _curve == null:
		_curve = Curve.new()
		_curve.add_point(Vector2(0, 1))
		_curve.add_point(Vector2(1, 0))
	return _curve


static func _ball(size: float) -> SphereMesh:
	var k := snappedf(size, 0.01)
	if not _balls.has(k):
		var sm := SphereMesh.new()
		sm.radius = k
		sm.height = k * 2.0
		sm.radial_segments = 6
		sm.rings = 3
		_balls[k] = sm
	return _balls[k]


static func _tween_free(node: Node3D, dur: float, end_scale: Vector3) -> void:
	var tw := node.create_tween()
	tw.set_parallel(true)
	tw.tween_property(node, "scale", end_scale, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(node.queue_free)


static func spark(parent: Node, pos: Vector3, color: Color = Color("fff27a"), size: float = 1.0) -> void:
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = pos
	var m := Models.glow(color, 4.0)
	for i in 7:
		var a := i * TAU / 7.0 + randf() * 0.4
		var b := Models.box(root, Vector3(0.06, 0.06, 0.5) * size, Vector3(cos(a), sin(a), 0) * 0.25 * size, m)
		b.look_at_from_position(b.position, b.position * 2.0 + Vector3(0, 0, 0.01), Vector3.FORWARD)
	Models.sph(root, 0.22 * size, Vector3.ZERO, Models.glow(Color.WHITE, 4.0))
	root.scale = Vector3.ONE * 0.4
	_tween_free(root, 0.18, Vector3.ONE * 1.4)


static func burst(parent: Node, pos: Vector3, color: Color, radius: float = 2.0, dur: float = 0.45) -> void:
	var s := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	s.mesh = sm
	s.material_override = Models.glow(Color(color.r, color.g, color.b, 0.55), 3.0)
	parent.add_child(s)
	s.global_position = pos
	s.scale = Vector3.ONE * 0.2
	_tween_free(s, dur, Vector3.ONE * radius)
	for i in 10:
		var bit := Models.box(parent as Node3D, Vector3(0.16, 0.16, 0.16), pos, Models.glow(color, 3.0))
		var dir := Vector3(randf_range(-1, 1), randf_range(0, 1.2), randf_range(-1, 1)).normalized()
		var tw := bit.create_tween()
		tw.tween_property(bit, "position", pos + dir * radius * 1.3, dur).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(bit, "scale", Vector3.ZERO, dur)
		tw.tween_callback(bit.queue_free)


static func ring(parent: Node, pos: Vector3, color: Color, radius: float, dur: float = 0.5, vertical: bool = false) -> void:
	var r := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.9
	tm.outer_radius = 1.0
	r.mesh = tm
	r.material_override = Models.glow(color, 3.0)
	parent.add_child(r)
	r.global_position = pos + Vector3(0, 0.1, 0)
	r.scale = Vector3(0.2, 1, 0.2)
	if vertical:
		r.rotation.x = PI / 2  # кольцо смотрит в камеру (космос — вид сбоку)
	_tween_free(r, dur, Vector3(radius, 1, radius))


static func text(parent: Node, pos: Vector3, msg: String, color: Color = Color("ffe14a"), size: int = 96, dur: float = 0.9) -> void:
	var l := Label3D.new()
	l.font = UiKit.title_font()
	l.text = msg
	l.font_size = size
	l.pixel_size = 0.006
	l.modulate = color
	l.outline_size = 18
	l.outline_modulate = Color("1a0a2a")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = false
	parent.add_child(l)
	l.global_position = pos
	l.scale = Vector3.ONE * 0.5
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "position:y", l.position.y + 1.2, dur)
	tw.tween_property(l, "modulate:a", 0.0, 0.25)
	tw.tween_callback(l.queue_free)


## Светящийся «луч» между двумя точками (для Терра-зуба).
static func beam(parent: Node3D, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.12
	cm.bottom_radius = 0.2
	cm.height = 1.0
	mi.mesh = cm
	mi.material_override = Models.glow(Color(color.r, color.g, color.b, 0.75), 4.0)
	parent.add_child(mi)
	return mi


static func place_beam(b: MeshInstance3D, a: Vector3, c: Vector3) -> void:
	if b == null or not is_instance_valid(b):
		return
	var mid := (a + c) * 0.5
	var len := a.distance_to(c)
	if len < 0.01:
		return
	b.global_position = mid
	var up := (c - a).normalized()
	var side := up.cross(Vector3.FORWARD)
	if side.length() < 0.01:
		side = up.cross(Vector3.RIGHT)
	side = side.normalized()
	var fwd := side.cross(up)
	b.global_basis = Basis(side, up * len, fwd)


## Полупрозрачная копия-«след» для быстрых движений.
static func afterimage(parent: Node, pos: Vector3, color: Color, height: float = 2.0) -> void:
	var b := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.7, height, 0.5)
	b.mesh = bm
	b.material_override = Models.glow(Color(color.r, color.g, color.b, 0.4), 1.5)
	parent.add_child(b)
	b.global_position = pos + Vector3(0, height / 2, 0)
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector3(0.2, 1.0, 0.2), 0.3)
	tw.tween_callback(b.queue_free)


## Красный круг-предупреждение на полу (куда сейчас ударит босс).
static func warn_circle(parent: Node, pos: Vector3, radius: float, dur: float) -> void:
	var c := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 0.02
	c.mesh = cm
	c.material_override = Models.glow(Color(1.0, 0.15, 0.1, 0.35), 1.5)
	parent.add_child(c)
	c.global_position = Vector3(pos.x, 0.03, pos.z)
	c.scale = Vector3(radius * 0.3, 1, radius * 0.3)
	var tw := c.create_tween()
	tw.tween_property(c, "scale", Vector3(radius, 1, radius), dur)
	tw.tween_callback(c.queue_free)


## Разлёт частиц (искры, пыль, конфетти).
static func particles(parent: Node, pos: Vector3, color: Color, amount: int = 16, speed: float = 6.0, life: float = 0.5, size: float = 0.12, gravity: float = -12.0) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = amount
	p.lifetime = life
	p.explosiveness = 0.95
	p.direction = Vector3(0, 1, 0)
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, gravity, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	p.scale_amount_curve = _fade_curve()
	p.mesh = _ball(size)
	p.material_override = Models.glow(color, 3.0)
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.get_tree().create_timer(life + 0.2).timeout.connect(p.queue_free)


## Облачко пыли у ног (шаги, приземление).
static func dust(parent: Node, pos: Vector3, amount: int = 6, size: float = 0.18) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = amount
	p.lifetime = 0.45
	p.explosiveness = 1.0
	p.direction = Vector3(0, 0.3, 0)
	p.spread = 80.0
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 2.2
	p.gravity = Vector3(0, 0.5, 0)
	p.damping_min = 3.0
	p.damping_max = 4.0
	if _dust_curve == null:
		_dust_curve = Curve.new()
		_dust_curve.add_point(Vector2(0, 0.6))
		_dust_curve.add_point(Vector2(0.3, 1.0))
		_dust_curve.add_point(Vector2(1, 0))
		_dust_mat = StandardMaterial3D.new()
		_dust_mat.albedo_color = Color(0.85, 0.88, 0.95, 0.5)
		_dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p.scale_amount_curve = _dust_curve
	p.mesh = _ball(size)
	p.material_override = _dust_mat
	parent.add_child(p)
	p.global_position = pos + Vector3(0, 0.1, 0)
	p.emitting = true
	p.get_tree().create_timer(0.7).timeout.connect(p.queue_free)


## Дуга-«свист» от удара.
static func swoosh(parent: Node, pos: Vector3, facing: int, color: Color = Color(1, 1, 1), radius: float = 0.9, up: bool = false) -> void:
	var r := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.86
	tm.outer_radius = 1.0
	tm.rings = 24
	tm.ring_segments = 4
	r.mesh = tm
	r.material_override = Models.glow(Color(color.r, color.g, color.b, 0.55), 2.5)
	r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(r)
	r.global_position = pos
	r.rotation = Vector3(PI / 2 if not up else 0.0, 0, 0.3 * facing)
	r.scale = Vector3(radius * 0.5, 0.15, radius * 0.5)
	var tw := r.create_tween()
	tw.tween_property(r, "scale", Vector3(radius * 1.25, 0.15, radius * 1.25), 0.16).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(r, "rotation:y", r.rotation.y + 1.2 * facing, 0.16)
	tw.tween_callback(r.queue_free)


## Большой взрыв: вспышка, кольцо, обломки, дым.
static func explosion(parent: Node, pos: Vector3, radius: float = 2.5, ground: bool = true) -> void:
	fireball(parent, pos, radius * 0.9, 0.8)
	fireball(parent, pos + Vector3(randf_range(-0.3, 0.3), 0.2, 0.1), radius * 0.6, 0.55)
	hit_flash(parent, pos, Color("ffb03a"), radius * 0.9)
	burst(parent, pos, Color("fff2a0"), radius * 0.6, 0.2)
	particles(parent, pos, Color("ff8a2a"), 24, 9.0, 0.7, 0.14, -14.0 if ground else 0.0)
	if ground:
		ring(parent, Vector3(pos.x, 0.05, pos.z), Color("ff7a2a"), radius * 1.3, 0.45)
		dust(parent, Vector3(pos.x, 0, pos.z), 10, 0.35)
	else:
		ring(parent, pos, Color("ff7a2a"), radius * 1.2, 0.45, true)


## Робот рассыпается на детальки: шестерёнки и пластинки разлетаются и исчезают.
static func debris(parent: Node, pos: Vector3, color: Color, n: int = 12, size: float = 1.0) -> void:
	var m := Models.mat(color, 0.8, 0.3)
	var m2 := Models.mat(Color("ffd23a"), 0.8, 0.3)
	for i in n:
		var bit: MeshInstance3D
		if i % 3 == 0:
			bit = Models.cyl(parent as Node3D, 0.12 * size, 0.06 * size, pos, m2, Vector3(PI / 2, 0, 0))
		else:
			bit = Models.box(parent as Node3D, Vector3(0.18, 0.1, 0.14) * size, pos, m)
		bit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var dir := Vector3(randf_range(-1, 1), randf_range(0.4, 1.4), randf_range(-1, 1)).normalized()
		var end := pos + dir * randf_range(1.2, 2.6) * size
		end.y = maxf(0.05, end.y - 1.0)
		var tw := bit.create_tween()
		tw.set_parallel(true)
		tw.tween_property(bit, "position", end, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(bit, "rotation", Vector3(randf() * 8, randf() * 8, randf() * 8), 0.6)
		tw.chain().tween_interval(0.5)
		tw.chain().tween_property(bit, "scale", Vector3.ZERO, 0.3)
		tw.chain().tween_callback(bit.queue_free)
