class_name CargoBay
## Грузовой отсек (самолёт, паром, платформа поезда): закрыли рампу — всё, что внутри,
## закреплено и едет вместе; открыли — стоит свободно и может выехать (или выпасть).

var host: Node3D
var box: AABB                 # в координатах хозяина
var items: Array[Vehicle] = []


func _init(h: Node3D, b: AABB) -> void:
	host = h
	box = b


func inside() -> Array[Vehicle]:
	var out: Array[Vehicle] = []
	for v in host.get_tree().get_nodes_in_group("rides"):
		if v is Vehicle and v != host and (v as Vehicle).carrier == null and box.has_point(host.to_local((v as Vehicle).global_position + Vector3.UP * 0.5)):
			out.append(v)
	return out


func stow() -> void:
	for v in inside():
		v.carrier = host
		v.freeze = true
		v.linear_velocity = Vector3.ZERO
		v.angular_velocity = Vector3.ZERO
		v.collision_layer = 0
		v.collision_mask = 0
		v.reparent(host, true)
		items.append(v)


func release() -> void:
	var vel := Vector3.ZERO
	var w := Vector3.ZERO
	if host is RigidBody3D:
		vel = (host as RigidBody3D).linear_velocity
		w = (host as RigidBody3D).angular_velocity
	if host.has_method("carry_velocity"):
		vel = host.carry_velocity()
	for v in items:
		if not is_instance_valid(v):
			continue
		v.reparent(Game.world, true)
		v.carrier = null
		v.collision_layer = 1
		v.collision_mask = 1
		v.freeze = false
		v.sleeping = false
		v.linear_velocity = vel + w.cross(v.global_position - host.global_position)
		v._prev_v = v.linear_velocity
		v._hit_cd = 0.3
	items.clear()
