extends SceneTree
## Снимок модели робота крупным планом: godot --path . -s tools/preview/rig_shot.gd -- rig=a_sleek hero=A out=/tmp/x.png [yaw=0] [anim=idle] [frame=0.3] [split=...]
func _init() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	await process_frame
	var root := Node3D.new()
	get_root().add_child(root)
	var env := WorldEnvironment.new()
	env.environment = Stage.make_env(Color("30343c"), Color("c8d0e0"), 0.6, Color("3a7ad8"), Color("bfe0ff"))
	root.add_child(env)
	Stage.make_sun(root, Vector3(deg_to_rad(-40), deg_to_rad(30), 0), 1.3, Color.WHITE)
	var d: Dictionary = Heroes.data(args.get("hero", "A")) if args.has("hero") else {"primary": Color.WHITE}
	d = d.duplicate()
	d["rig"] = args.get("rig", d.get("rig", "x12"))
	d["id"] = "shot"
	if args.has("c1"):
		d["primary"] = Color(args.c1)
	if args.has("c2"):
		d["secondary"] = Color(args.c2)
	if args.has("c3"):
		d["accent"] = Color(args.c3)
	if args.has("split"):
		d["split"] = int(args.split)
	var holder := Node3D.new()
	root.add_child(holder)
	holder.rotation.y = deg_to_rad(float(args.get("yaw", "0")))
	var p: Dictionary = MechRig.build(holder, d)
	var cam := Camera3D.new()
	root.add_child(cam)
	var h := float(args.get("h", "1.7"))
	cam.position = Vector3(0, h * 0.55, h * 1.5)
	cam.look_at(Vector3(0, h * 0.5, 0))
	cam.current = true
	var rig = p.get("mech")
	var an: String = args.get("anim", "idle")
	for i in 20:
		rig.call("pose", an, float(args.get("t", "0.3")), float(args.get("p", "0.4")))
		if args.has("split") and int(args.split) > 1:
			var hb: int = rig.sk.find_bone("Hips")
			rig.call("set_split_height", (rig.sk.global_transform * rig.sk.get_bone_global_pose(hb)).origin.y - 0.1)
		await process_frame
	get_root().get_texture().get_image().save_png(args.get("out", "/tmp/rig.png"))
	quit()
