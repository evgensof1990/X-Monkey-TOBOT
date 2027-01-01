class_name CarSkin
## Загружает модель машины и переводит её материалы на шейдер с вмятинами и грязью.

static var _mats := {}


static func load_model(parent: Node3D, file: String, length: float, flip: bool, painted: bool) -> Dictionary:
	var inst: Node3D = load("res://assets/cars/%s.glb" % file).instantiate()
	var holder := Node3D.new()
	parent.add_child(holder)
	holder.add_child(inst)
	var bb := aabb(inst)
	var k := length / maxf(bb.size.z, 0.01)
	holder.scale = Vector3.ONE * k
	if flip:
		holder.rotation.y = PI
	var meshes: Array[MeshInstance3D] = []
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		meshes.append(mi)
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			if src is BaseMaterial3D:
				mi.set_surface_override_material(i, to_shader(src, painted, 1.0 / k))
	return {"root": holder, "inst": inst, "k": k, "size": bb.size * k, "aabb": bb, "meshes": meshes}


static func aabb(inst: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var t := Transform3D()
		var n: Node = m
		while n != inst and n is Node3D:
			t = (n as Node3D).transform * t
			n = n.get_parent()
		var a: AABB = t * (m as MeshInstance3D).get_aabb()
		out = a if first else out.merge(a)
		first = false
	return out


static func to_shader(src: BaseMaterial3D, painted: bool, unit: float) -> ShaderMaterial:
	var key := "%d|%s|%.4f" % [src.get_instance_id(), painted, unit]
	if _mats.has(key):
		return _mats[key]
	var nm := src.resource_name
	var low := nm.to_lower()
	var glass := ("glass" in low or "window" in low or "in_win" in low) and not "red" in low and not "light" in low and not "orange" in low
	var alpha := src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or glass
	var is_paint := painted and nm.begins_with("PAINT") and not nm.begins_with("PAINT2")
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/car_glass.gdshader" if alpha and not is_paint else "res://shaders/car.gdshader")
	m.set_shader_parameter("albedo", src.albedo_color)
	if src.albedo_texture:
		m.set_shader_parameter("albedo_tex", src.albedo_texture)
	if src.normal_enabled and src.normal_texture:
		m.set_shader_parameter("normal_tex", src.normal_texture)
	if src.roughness_texture:
		m.set_shader_parameter("mr_tex", src.roughness_texture)
	m.set_shader_parameter("metallic", src.metallic)
	m.set_shader_parameter("roughness", src.roughness)
	if src.emission_enabled:
		m.set_shader_parameter("emission", src.emission * minf(src.emission_energy_multiplier, 2.0))
		if src.emission_texture:
			m.set_shader_parameter("emission_tex", src.emission_texture)
	m.set_shader_parameter("noise_t", Kit.tex("noise"))
	m.set_shader_parameter("is_paint", 1.0 if is_paint else 0.0)
	m.set_shader_parameter("is_glass", 1.0 if glass else 0.0)
	m.set_shader_parameter("uv_s", unit)
	_mats[key] = m
	return m
