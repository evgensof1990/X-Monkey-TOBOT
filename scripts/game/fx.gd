class_name Fx
## Эффекты: искры от ударов, взрывы, всплывающие надписи.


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


static func ring(parent: Node, pos: Vector3, color: Color, radius: float, dur: float = 0.5) -> void:
	var r := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.9
	tm.outer_radius = 1.0
	r.mesh = tm
	r.material_override = Models.glow(color, 3.0)
	parent.add_child(r)
	r.global_position = pos + Vector3(0, 0.1, 0)
	r.scale = Vector3(0.2, 1, 0.2)
	_tween_free(r, dur, Vector3(radius, 1, radius))


static func text(parent: Node, pos: Vector3, msg: String, color: Color = Color("ffe14a"), size: int = 96, dur: float = 0.9) -> void:
	var l := Label3D.new()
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
