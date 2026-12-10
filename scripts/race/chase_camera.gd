class_name ChaseCamera
extends Camera3D
## Caméra poursuite (suit la glisse de la voiture) et caméra capot.

var target: RallyCar
var mode := 0
var shake := 0.0
var _pos := Vector3.ZERO
var _dir := Vector3.FORWARD
var _ready_once := false


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	near = 0.08
	far = 2200.0
	fov = 70.0
	current = true


func snap() -> void:
	_ready_once = false


func _process(dt: float) -> void:
	if not target:
		return
	var xf := target.get_global_transform_interpolated()
	var fwd := -xf.basis.z
	fwd.y = 0.0
	if fwd.length() < 0.01:
		fwd = _dir
	fwd = fwd.normalized()
	var vel := target.linear_velocity
	vel.y = 0.0
	var dir := fwd
	if vel.length() > 4.0 and vel.normalized().dot(fwd) > -0.2:
		dir = fwd.lerp(vel.normalized(), 0.4).normalized()
	if not _ready_once:
		_dir = dir
	_dir = _dir.slerp(dir, 1.0 - exp(-dt * 3.5)).normalized()
	var spd := target.linear_velocity.length()
	shake = maxf(0.0, shake - dt * 2.5)
	var sh := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * shake * 0.12
	if mode == 0:
		var dist := 5.8 + clampf(spd / 40.0, 0.0, 1.0) * 1.2
		var desired := xf.origin - _dir * dist + Vector3.UP * 2.05
		if not _ready_once:
			_pos = desired
			_ready_once = true
		var k := 1.0 - exp(-dt * 9.0)
		_pos = Vector3(lerpf(_pos.x, desired.x, k), lerpf(_pos.y, desired.y, 1.0 - exp(-dt * 6.0)), lerpf(_pos.z, desired.z, k))
		# Ne pas passer sous le terrain
		var from := xf.origin + Vector3.UP * 1.2
		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(from, _pos + Vector3.UP * 0.3)
		q.exclude = [target.get_rid()]
		var hit := space.intersect_ray(q)
		var p := _pos
		if not hit.is_empty():
			p = hit["position"] + Vector3.UP * 0.2 + (from - hit["position"]).normalized() * 0.3
		global_position = p + sh
		look_at(xf.origin + _dir * 3.5 + Vector3.UP * 0.85, Vector3.UP)
		fov = lerpf(fov, 68.0 + clampf(spd / 45.0, 0.0, 1.0) * 12.0, 1.0 - exp(-dt * 2.0))
	else:
		var hood := xf * Transform3D(Basis(), Vector3(0, 0.82, -0.55))
		global_transform = Transform3D(hood.basis.orthonormalized(), hood.origin + sh * 0.5)
		fov = lerpf(fov, 74.0 + clampf(spd / 45.0, 0.0, 1.0) * 8.0, 1.0 - exp(-dt * 2.0))
		_ready_once = false
