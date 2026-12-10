class_name RallyCar
extends RigidBody3D
## Voiture de rallye "semi-simulation" : suspension par rayons, modèle de pneu simple
## avec cercle d'adhérence, boîte automatique, turbo, frein à main et dégâts.

signal impact(strength: float, local_dir: Vector3)

const GRAV := 9.81
## Adhérence et résistance selon la surface touchée
const SURFACES := {
	"road": {"grip": 1.0, "roll": 0.015},
	"offroad": {"grip": 0.62, "roll": 0.07},
	"obstacle": {"grip": 0.5, "roll": 0.05},
}

var data: Dictionary
var stage_surface := "gravel"
var wet := false
var assist := true
var controls_enabled := false

var steer_input := 0.0
var throttle_input := 0.0
var brake_input := 0.0
var handbrake_input := 0.0

var gear := 1
var rpm := 900.0
var speed_kmh := 0.0
var forward_speed := 0.0
var boost := 0.0
var steer_angle := 0.0
var shift_timer := 0.0
var reverse_timer := 0.0
var slip_amount := 0.0
var wheels_on_ground := 0
var on_road_ratio := 1.0
var current_surface := "road"
var ice_factor := 0.0  # fourni par la course (verglas sous la voiture)
var engine_load := 0.0

var damage := {"engine": 0.0, "steering": 0.0, "suspension": 0.0, "body": 0.0}
var steer_pull_sign := 1.0

var model: CarModel
var wheels: Array = []

var _prev_velocity := Vector3.ZERO
var _impact_cooldown := 0.0
var _redline := 7000.0
var _idle := 900.0
var _gears: Array = []
var _final := 4.5
var _radius := 0.32
var _torque := 400.0
var _drive := "AWD"
var _front_split := 0.5

const REST := 0.36
const SPRING := 26000.0
const DAMP_BUMP := 2300.0
const DAMP_REBOUND := 2900.0
const ARB := 14000.0


func setup(p_data: Dictionary, p_surface: String, p_wet: bool) -> void:
	data = p_data
	stage_surface = p_surface
	wet = p_wet
	mass = float(data["mass"])
	_redline = float(data["redline"])
	_gears = data["gears"]
	_final = float(data["final"])
	_radius = float(data["wheel_radius"])
	_torque = float(data["torque"])
	_drive = String(data["drive"])
	_front_split = float(data["front_split"])
	steer_pull_sign = -1.0 if randf() < 0.5 else 1.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, -0.12, 0.0)
	inertia = Vector3(mass * 1.45, mass * 1.75, mass * 0.5)
	angular_damp = 0.4
	linear_damp = 0.0
	continuous_cd = true
	can_sleep = false
	var pm := PhysicsMaterial.new()
	pm.friction = 0.35
	pm.bounce = 0.05
	physics_material_override = pm
	# Caisse
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.72, 0.62, 3.95)
	cs.shape = box
	cs.position = Vector3(0, 0.12, 0)
	add_child(cs)
	var cs2 := CollisionShape3D.new()
	var box2 := BoxShape3D.new()
	box2.size = Vector3(1.35, 0.5, 2.0)
	cs2.shape = box2
	cs2.position = Vector3(0, 0.62, 0.25)
	add_child(cs2)
	# Modèle
	model = CarModel.new()
	add_child(model)
	model.build(data)
	# Roues
	var wb := float(data["wheelbase"])
	var tr := float(data["track"]) * 0.5
	for i in 4:
		var front := i < 2
		var left := i % 2 == 0
		var mount := Vector3(-tr if left else tr, 0.0, -wb * 0.5 if front else wb * 0.5)
		var ray := RayCast3D.new()
		ray.position = mount
		ray.target_position = Vector3(0, -(REST + _radius), 0)
		ray.add_exception(self)
		ray.enabled = true
		add_child(ray)
		wheels.append({
			"front": front, "left": left, "mount": mount, "ray": ray,
			"comp": 0.0, "prev_comp": 0.0, "contact": false, "point": Vector3.ZERO,
			"normal": Vector3.UP, "surface": "road", "load": 0.0, "spin": 0.0, "slip": 0.0,
		})


func is_driven(w: Dictionary) -> bool:
	match _drive:
		"FWD":
			return w["front"]
		"RWD":
			return not w["front"]
	return true


func drive_share(w: Dictionary) -> float:
	match _drive:
		"FWD":
			return 0.5 if w["front"] else 0.0
		"RWD":
			return 0.0 if w["front"] else 0.5
	return _front_split * 0.5 if w["front"] else (1.0 - _front_split) * 0.5


func torque_shape(x: float) -> float:
	return 0.55 + 0.45 * sin(clampf(x, 0.0, 1.05) * PI * 0.8)


func total_damage() -> float:
	return (float(damage["engine"]) + float(damage["steering"]) + float(damage["suspension"]) + float(damage["body"])) * 0.25


func _physics_process(dt: float) -> void:
	var xf := global_transform
	var bas := xf.basis
	var fwd := -bas.z
	var up := bas.y
	var right := bas.x
	var lv := linear_velocity
	forward_speed = lv.dot(fwd)
	speed_kmh = lv.length() * 3.6
	_impact_cooldown = maxf(0.0, _impact_cooldown - dt)

	var throttle := throttle_input
	var brake := brake_input
	var handbrake := handbrake_input
	if not controls_enabled:
		throttle = 0.0
		brake = 1.0
		handbrake = 1.0

	# ---- Direction
	var lock: float = float(data["steer_lock"]) * (1.0 - 0.25 * float(damage["steering"]))
	var max_lock := lerpf(lock, lock * 0.32, clampf(absf(forward_speed) / 42.0, 0.0, 1.0))
	var target: float = steer_input * max_lock + float(damage["steering"]) * 0.05 * steer_pull_sign
	steer_angle = move_toward(steer_angle, target, dt * 3.2)

	# ---- Marche arrière (frein maintenu à l'arrêt)
	if controls_enabled:
		if gear > 0 and brake > 0.5 and throttle < 0.1 and forward_speed < 0.8:
			reverse_timer += dt
			if reverse_timer > 0.45:
				gear = -1
		else:
			reverse_timer = 0.0
		if gear == -1 and throttle > 0.3 and forward_speed > -1.0:
			gear = 1
	var drive_cmd := throttle
	var brake_cmd := brake
	if gear == -1:
		drive_cmd = brake
		brake_cmd = throttle

	# ---- Moteur et boîte
	shift_timer = maxf(0.0, shift_timer - dt)
	var ratio: float = 0.0
	if gear == -1:
		ratio = -3.2
	else:
		ratio = _gears[gear - 1]
	var wheel_rpm := absf(forward_speed) / _radius * absf(ratio) * _final * 9.549
	if gear > 0 and shift_timer <= 0.0:
		if wheel_rpm > _redline * 0.93 and gear < _gears.size() and drive_cmd > 0.1:
			gear += 1
			shift_timer = 0.28
		elif gear > 1:
			var down_ratio: float = _gears[gear - 2]
			var rpm_if_down := absf(forward_speed) / _radius * down_ratio * _final * 9.549
			if rpm_if_down < _redline * (0.78 if drive_cmd > 0.5 else 0.62):
				gear -= 1
				shift_timer = 0.22
	var clutch_rpm := _idle + drive_cmd * (_redline * 0.55 - _idle)
	var target_rpm := maxf(wheel_rpm, clutch_rpm if (gear == 1 or gear == -1) else _idle)
	if wheels_on_ground == 0:
		target_rpm = _idle + drive_cmd * _redline * 0.9
	rpm = lerpf(rpm, minf(target_rpm, _redline * 1.03), 1.0 - exp(-dt * 14.0))
	var boost_target := 0.0
	if data.get("turbo", false):
		boost_target = drive_cmd * smoothstep(0.28, 0.5, rpm / _redline)
	boost = move_toward(boost, boost_target, dt * (2.2 if boost_target > boost else 4.0))
	var torque := _torque * torque_shape(rpm / _redline)
	if data.get("turbo", false):
		torque *= 0.62 + 0.38 * boost
	torque *= 1.0 - 0.45 * float(damage["engine"])
	var engine_force := 0.0
	if shift_timer < 0.14 and wheel_rpm < _redline * 1.02:
		engine_force = torque * absf(ratio) * _final * 0.86 / _radius * drive_cmd
		if gear == -1:
			engine_force = -engine_force * 0.6
	engine_load = drive_cmd

	# ---- Suspension
	var com_global := xf * center_of_mass
	wheels_on_ground = 0
	var road_count := 0
	for w in wheels:
		var ray: RayCast3D = w["ray"]
		ray.force_raycast_update()
		w["prev_comp"] = w["comp"]
		if ray.is_colliding():
			var pt := ray.get_collision_point()
			var mount_g: Vector3 = xf * (w["mount"] as Vector3)
			var dist := mount_g.distance_to(pt)
			w["comp"] = clampf(REST + _radius - dist, 0.0, REST)
			w["contact"] = true
			w["point"] = pt
			w["normal"] = ray.get_collision_normal()
			var col := ray.get_collider()
			var surf := "offroad"
			if col and col.has_meta("surface"):
				surf = String(col.get_meta("surface"))
			w["surface"] = surf
			wheels_on_ground += 1
			if surf == "road":
				road_count += 1
		else:
			w["comp"] = 0.0
			w["contact"] = false
	on_road_ratio = float(road_count) / maxf(1.0, float(wheels_on_ground))
	current_surface = "road" if road_count * 2 >= wheels_on_ground else "offroad"

	var susp_soft: float = 1.0 - 0.15 * float(damage["suspension"])
	for i in 4:
		var w: Dictionary = wheels[i]
		if not w["contact"]:
			w["load"] = 0.0
			continue
		var comp: float = w["comp"]
		var vel: float = (comp - float(w["prev_comp"])) / dt
		var damp := DAMP_BUMP if vel > 0.0 else DAMP_REBOUND
		var f: float = SPRING * susp_soft * comp + damp * vel
		# Barre antiroulis
		var other: Dictionary = wheels[i + 1 if i % 2 == 0 else i - 1]
		f += (comp - float(other["comp"])) * ARB
		f = clampf(f, 0.0, mass * GRAV * 2.5)
		w["load"] = f
		apply_force(up * f, (xf * (w["mount"] as Vector3)) - xf.origin)

	# ---- Pneus
	var base_grip: float = _surface_grip() * float(data["tire_grip"]) * (1.0 - 0.12 * float(damage["suspension"]))
	var m_share := mass * 0.25
	var total_slip := 0.0
	var drag_cmd := 0.0
	for w in wheels:
		if not w["contact"]:
			continue
		var n: Vector3 = w["normal"]
		var pt: Vector3 = w["point"]
		var load: float = w["load"]
		var wf := fwd
		if w["front"]:
			wf = fwd.rotated(up, -steer_angle)
		wf = (wf - n * wf.dot(n)).normalized()
		var side := wf.cross(n).normalized()
		var v := lv + angular_velocity.cross(pt - com_global)
		var v_long := v.dot(wf)
		var v_lat := v.dot(side)
		var surf: Dictionary = SURFACES.get(w["surface"], SURFACES["offroad"])
		var mu: float = base_grip
		if w["surface"] != "road":
			mu = minf(base_grip, float(surf["grip"]) * _offroad_grip())
		var max_f := mu * load * 1.05
		# Longitudinal
		var fx := 0.0
		var demand := engine_force * drive_share(w)
		fx += demand
		var brake_bias := 0.6 if w["front"] else 0.4
		var stop_cap := absf(v_long) * m_share / dt
		var fb := brake_cmd * float(data["brake_force"]) * brake_bias
		if not w["front"]:
			fb += handbrake * float(data["brake_force"]) * 0.55
		if absf(v_long) > 0.05:
			fx -= signf(v_long) * minf(fb, stop_cap)
		elif fb > 0.0 and absf(demand) < 1.0:
			fx -= v_long * m_share / dt
		# Frein moteur et résistance au roulement
		if drive_cmd < 0.05 and is_driven(w) and gear != -1:
			fx -= clampf(v_long * 30.0, -350.0, 350.0)
		var roll: float = float(surf["roll"])
		if stage_surface == "snow" and w["surface"] != "road":
			roll = 0.16
		fx -= signf(v_long) * minf(roll * load, stop_cap)
		# Maintien à l'arrêt
		if absf(v_long) < 0.6 and absf(drive_cmd) < 0.05:
			fx = -v_long * m_share / dt * 0.8
		var spinning := absf(fx) > max_f
		fx = clampf(fx, -max_f, max_f)
		# Latéral
		var alpha := atan2(absf(v_lat), maxf(absf(v_long), 1.5))
		var peak := 0.15
		var curve := 0.0
		if alpha < peak:
			curve = sin(alpha / peak * PI * 0.5)
		else:
			curve = lerpf(1.0, 0.78, clampf((alpha - peak) / 0.7, 0.0, 1.0))
		var lat_mult := 1.0
		if not w["front"]:
			lat_mult = 1.04 if _drive != "RWD" else 0.98
			lat_mult *= lerpf(1.0, 0.38, handbrake)
		var fy := -signf(v_lat) * curve * mu * load * lat_mult
		fy = clampf(fy, -absf(v_lat) * m_share / dt, absf(v_lat) * m_share / dt)
		var lat_max := sqrt(maxf(max_f * max_f - fx * fx, 0.0))
		if spinning:
			lat_max *= 0.65
		lat_max = maxf(lat_max, max_f * 0.2)
		fy = clampf(fy, -lat_max, lat_max)
		w["slip"] = clampf(alpha * 2.5 + (0.6 if spinning else 0.0) + (handbrake * 0.5 if not w["front"] else 0.0), 0.0, 1.0) * clampf(v.length() / 6.0, 0.0, 1.0)
		total_slip += w["slip"]
		var app := pt + up * 0.28
		apply_force(wf * fx + side * fy, app - xf.origin)
		# Rotation visuelle
		w["spin"] = float(w["spin"]) + v_long / _radius * dt
	slip_amount = total_slip / 4.0

	# ---- Aérodynamique
	var spd := lv.length()
	apply_central_force(-lv * spd * 0.42)
	if wheels_on_ground > 0:
		apply_central_force(-up * spd * spd * 0.25)

	# ---- Aides
	if wheels_on_ground == 0:
		# Stabilisation en l'air pour retomber sur les roues
		var axis := up.cross(Vector3.UP)
		apply_torque(axis * mass * 3.0 - angular_velocity * mass * 0.4)
	elif assist and spd > 6.0:
		var vel_dir := Vector3(lv.x, 0, lv.z).normalized()
		var f_flat := Vector3(fwd.x, 0, fwd.z).normalized()
		var beta := acos(clampf(vel_dir.dot(f_flat), -1.0, 1.0))
		if beta > 0.3 and forward_speed > 0.0:
			var yaw := angular_velocity.dot(up)
			var wb := float(data["wheelbase"])
			var r_des := forward_speed * tan(steer_angle) / wb * -1.0
			var k := clampf((beta - 0.3) / 0.45, 0.0, 1.0)
			apply_torque(up * -(yaw - r_des) * mass * 1.3 * k)

	_detect_impacts(dt)
	if model:
		model.update_visual(self, dt)


func _surface_grip() -> float:
	var g := 0.8
	match stage_surface:
		"tarmac":
			g = 0.80 if wet else 1.0
		"snow":
			g = 0.56
		_:
			g = 0.72 if wet else 0.80
	return g * lerpf(1.0, 0.5, ice_factor)


func _offroad_grip() -> float:
	if stage_surface == "snow":
		return 0.72
	return 1.0


func _detect_impacts(dt: float) -> void:
	var lv := linear_velocity
	var dv := lv - _prev_velocity
	_prev_velocity = lv
	var dv_h := Vector3(dv.x, 0, dv.z)
	var strength := dv_h.length()
	# Les forces des pneus n'excèdent pas ~0.3 m/s par image : au-delà c'est un choc
	if strength > 2.2 and _impact_cooldown <= 0.0:
		_impact_cooldown = 0.25
		var local := global_transform.basis.inverse() * (-dv_h.normalized())
		var amount := clampf((strength - 2.0) * 0.032, 0.0, 0.6)
		if absf(local.z) > absf(local.x):
			damage["engine"] = minf(1.0, damage["engine"] + amount * (0.9 if local.z < 0.0 else 0.4))
			damage["body"] = minf(1.0, damage["body"] + amount)
		else:
			damage["steering"] = minf(1.0, damage["steering"] + amount * 0.8)
			damage["suspension"] = minf(1.0, damage["suspension"] + amount * 0.8)
			damage["body"] = minf(1.0, damage["body"] + amount * 0.7)
		if model:
			model.set_damage(total_damage(), local)
		impact.emit(strength, local)


func reset_to(p: Vector3, dir: Vector3) -> void:
	var xf := Transform3D(Basis.looking_at(dir, Vector3.UP), p)
	global_transform = xf
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_prev_velocity = Vector3.ZERO
	gear = 1
	rpm = _idle
	steer_angle = 0.0
	for w in wheels:
		w["comp"] = 0.0
		w["prev_comp"] = 0.0
	if is_inside_tree():
		reset_physics_interpolation()


func gear_label() -> String:
	if gear == -1:
		return "R"
	return str(gear)
