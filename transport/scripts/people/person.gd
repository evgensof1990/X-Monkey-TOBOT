class_name Person
extends Node3D
## Тело персонажа: модель со скелетом и готовыми движениями.

const LOOK := {
	"blue": ["twin", Color(0.05, 0.24, 0.85)], "red": ["twin", Color(0.85, 0.07, 0.05)],
	"cowgirl": ["cowgirl", Color(0.75, 0.35, 0.10)], "robot": ["d_light", Color(0.10, 0.55, 0.40)], "robot2": ["d_light", Color(0.75, 0.55, 0.08)],
	"chimp": ["chimp", Color.WHITE], "simio": ["simio", Color.WHITE], "trooper": ["trooper", Color.WHITE],
}
const LOOPS := ["idle", "walk", "run", "sprint", "cheer", "dance", "scratch", "down"]

static var _fixed := {}
static var _mats := {}
var ap: AnimationPlayer
var cur := ""


static func make(look: String) -> Person:
	var p := Person.new()
	var file: String = LOOK[look][0]
	var inst: Node3D = load("res://assets/people/%s.glb" % file).instantiate()
	p.add_child(inst)
	inst.rotation.y = PI               # лицом вперёд (−Z)
	p.ap = inst.find_child("AnimationPlayer", true, false)
	if not _fixed.has(file):
		_fixed[file] = true
		for n in p.ap.get_animation_list():
			var a := p.ap.get_animation(n)
			if n in LOOPS:
				a.loop_mode = Animation.LOOP_LINEAR
			for ti in a.get_track_count():
				if a.track_get_type(ti) == Animation.TYPE_POSITION_3D and String(a.track_get_path(ti)).ends_with(":Hips"):
					var p0: Vector3 = a.track_get_key_value(ti, 0)
					for k in a.track_get_key_count(ti):
						var q: Vector3 = a.track_get_key_value(ti, k)
						a.track_set_key_value(ti, k, Vector3(p0.x, q.y, p0.z))
	if file in ["twin", "d_light", "cowgirl"]:
		_paint(inst, look, file)
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).visibility_range_end = 260.0
		(m as MeshInstance3D).extra_cull_margin = 1.0
	p.play("idle")
	return p


static func _paint(inst: Node, look: String, file: String) -> void:
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if src == null:
				continue
			var key := "%s|%s|%d" % [look, mi.name, i]
			if not _mats.has(key):
				var m := ShaderMaterial.new()
				m.shader = load("res://shaders/robot_recolor.gdshader")
				var c: Color = LOOK[look][1]
				m.set_shader_parameter("albedo", src.albedo_color)
				m.set_shader_parameter("albedo_tex", src.albedo_texture)
				if src.normal_enabled and src.normal_texture:
					m.set_shader_parameter("use_normal", true)
					m.set_shader_parameter("normal_tex", src.normal_texture)
				if src.metallic_texture:
					m.set_shader_parameter("use_mr", true)
					m.set_shader_parameter("mr_tex", src.metallic_texture)
				m.set_shader_parameter("metallic", src.metallic)
				m.set_shader_parameter("roughness", src.roughness)
				m.set_shader_parameter("primary", c)
				m.set_shader_parameter("white_tint", c.lerp(Color.WHITE, 0.45))
				if file == "twin":
					m.set_shader_parameter("white_amount", 0.5)
					m.set_shader_parameter("lum_ref", 0.35)
					m.set_shader_parameter("sat_lo", 0.05)
					m.set_shader_parameter("sat_hi", 0.16)
				elif file == "cowgirl":
					m.set_shader_parameter("lum_ref", 0.3)
				_mats[key] = m
			mi.set_surface_override_material(i, _mats[key])


func play(n: String, speed: float = 1.0, from: float = -1.0) -> void:
	if not ap.has_animation(n):
		n = "idle"
	if cur != n:
		cur = n
		ap.play(n, 0.18, speed)
		if from >= 0.0:
			ap.seek(from)
	ap.speed_scale = 1.0 if speed == 0.0 else absf(speed)
	if speed == 0.0:
		ap.speed_scale = 0.0
