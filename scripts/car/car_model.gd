class_name CarModel
extends Node3D
## Modèle 3D low-poly de la voiture, construit par le code (avant = -Z).

var body_mat: StandardMaterial3D
var light_mat: StandardMaterial3D
var brake_mat: StandardMaterial3D
var wheel_nodes: Array = []  # [pivot, spin]
var headlights: Array = []
var dust: Array = []
var sparks: CPUParticles3D
var bumper_front: MeshInstance3D
var bumper_rear: MeshInstance3D
var _data: Dictionary
var _dust_color := Color(0.6, 0.5, 0.35, 0.5)


func build(data: Dictionary) -> void:
	_data = data
	body_mat = MeshKit.vertex_color_material(0.45)
	body_mat.metallic = 0.25
	var main: Color = data["color_main"]
	var acc: Color = data["color_accent"]
	var glass := Color(0.08, 0.1, 0.13)
	var dark := Color(0.07, 0.07, 0.08)
	var style := String(data["style"])
	var k := MeshKit.new()
	var wide := 0.0
	if style == "proto":
		wide = 0.06
	# Bas de caisse
	k.add_tapered(-0.22, 0.86 + wide, -1.98, 1.95, 0.30, 0.89 + wide, -1.9, 1.92, main)
	# Capot plongeant
	k.add_tapered(0.30, 0.86 + wide, -1.88, -0.62, 0.42, 0.80, -1.65, -0.6, main)
	# Habitacle
	match style:
		"hatch":
			k.add_tapered(0.30, 0.82, -0.62, 1.88, 0.92, 0.66, -0.15, 1.55, glass)
			k.add_tapered(0.92, 0.66, -0.15, 1.55, 0.96, 0.64, -0.1, 1.5, main)
		"coupe":
			k.add_tapered(0.30, 0.82, -0.55, 1.1, 0.82, 0.64, -0.05, 0.9, glass)
			k.add_tapered(0.82, 0.64, -0.05, 0.9, 0.86, 0.62, 0.0, 0.85, main)
			k.add_tapered(0.30, 0.86, 1.1, 1.92, 0.44, 0.84, 1.1, 1.88, main)
		_:
			k.add_tapered(0.30, 0.82, -0.6, 1.3, 0.9, 0.66, -0.1, 1.05, glass)
			k.add_tapered(0.9, 0.66, -0.1, 1.05, 0.94, 0.64, -0.05, 1.0, main)
			k.add_tapered(0.30, 0.86, 1.3, 1.92, 0.46, 0.84, 1.3, 1.9, main)
	# Bandes de déco
	k.add_box(Vector3(0, 0.43, -1.15), Vector3(0.36, 0.02, 1.0), acc)
	k.add_box(Vector3(0, 0.955, 0.7), Vector3(0.36, 0.02, 1.0), acc)
	for sx: float in [-1.0, 1.0]:
		k.add_box(Vector3(sx * (0.895 + wide), 0.05, 0.0), Vector3(0.02, 0.16, 3.6), acc)
		# Passages de roue
		k.add_box(Vector3(sx * (0.9 + wide), 0.22, -float(data["wheelbase"]) * 0.5), Vector3(0.08, 0.12, 0.9), dark)
		k.add_box(Vector3(sx * (0.9 + wide), 0.22, float(data["wheelbase"]) * 0.5), Vector3(0.08, 0.12, 0.9), dark)
		# Bavettes
		k.add_box(Vector3(sx * 0.75, -0.25, float(data["wheelbase"]) * 0.5 + 0.42), Vector3(0.3, 0.3, 0.02), Color(0.9, 0.1, 0.1) if style != "proto" else acc)
		# Rétroviseurs
		k.add_box(Vector3(sx * 0.92, 0.6, -0.45), Vector3(0.14, 0.1, 0.08), main)
	# Écope de toit
	k.add_tapered(0.96, 0.18, -0.05, 0.35, 1.04, 0.14, 0.0, 0.32, acc)
	# Aileron
	if style == "proto" or String(data["drive"]) == "AWD":
		var wy := 1.02 if style != "proto" else 1.12
		k.add_box(Vector3(-0.55, wy - 0.12, 1.75), Vector3(0.06, 0.24, 0.12), dark)
		k.add_box(Vector3(0.55, wy - 0.12, 1.75), Vector3(0.06, 0.24, 0.12), dark)
		k.add_box(Vector3(0, wy, 1.8), Vector3(1.7 if style == "proto" else 1.45, 0.05, 0.38), acc)
	var body := MeshInstance3D.new()
	body.mesh = k.commit(body_mat)
	add_child(body)
	# Pare-chocs (amovibles visuellement avec les dégâts)
	var kb := MeshKit.new()
	kb.add_box(Vector3(0, -0.12, 0), Vector3(1.8 + wide * 2.0, 0.2, 0.16), dark)
	bumper_front = MeshInstance3D.new()
	bumper_front.mesh = kb.commit(body_mat)
	bumper_front.position = Vector3(0, 0, -2.02)
	add_child(bumper_front)
	bumper_rear = MeshInstance3D.new()
	bumper_rear.mesh = bumper_front.mesh
	bumper_rear.position = Vector3(0, 0, 2.0)
	add_child(bumper_rear)
	# Phares
	light_mat = MeshKit.emissive_material(Color(1.0, 0.97, 0.85), 1.2)
	brake_mat = MeshKit.emissive_material(Color(0.9, 0.05, 0.05), 0.6)
	for sx: float in [-1.0, 1.0]:
		var hl := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.32, 0.12, 0.04)
		bm.material = light_mat
		hl.mesh = bm
		hl.position = Vector3(sx * 0.58, 0.2, -1.99)
		add_child(hl)
		var tl := MeshInstance3D.new()
		var tm := BoxMesh.new()
		tm.size = Vector3(0.3, 0.1, 0.04)
		tm.material = brake_mat
		tl.mesh = tm
		tl.position = Vector3(sx * 0.6, 0.22, 1.97)
		add_child(tl)
		# Phares longue portée (rallye)
		var spot := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.top_radius = 0.1
		sm.bottom_radius = 0.1
		sm.height = 0.06
		sm.radial_segments = 8
		sm.material = light_mat
		spot.mesh = sm
		spot.rotation.x = PI * 0.5
		spot.position = Vector3(sx * 0.22, 0.12, -2.11)
		add_child(spot)
	# Numéro de course
	for sx: float in [-1.0, 1.0]:
		var lbl := Label3D.new()
		lbl.text = String(data["number"])
		lbl.font_size = 72
		lbl.pixel_size = 0.005
		lbl.outline_size = 14
		lbl.modulate = Color(1, 1, 1)
		lbl.outline_modulate = Color(0, 0, 0)
		lbl.position = Vector3(sx * 0.905, 0.12, 0.05)
		lbl.rotation.y = sx * PI * 0.5
		lbl.double_sided = false
		add_child(lbl)
	# Roues
	var wheel_mat := MeshKit.vertex_color_material(0.8)
	var r := float(data["wheel_radius"])
	var wk := MeshKit.new()
	var tire := CylinderMesh.new()
	tire.top_radius = r
	tire.bottom_radius = r
	tire.height = 0.24
	tire.radial_segments = 12
	tire.rings = 1
	wk.add_primitive(tire, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3.ZERO), Color(0.08, 0.08, 0.08))
	var hub := CylinderMesh.new()
	hub.top_radius = r * 0.62
	hub.bottom_radius = r * 0.62
	hub.height = 0.25
	hub.radial_segments = 6
	hub.rings = 1
	wk.add_primitive(hub, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3.ZERO), Color(0.85, 0.85, 0.88) if style != "coupe" else Color(0.9, 0.75, 0.2))
	var wmesh := wk.commit(wheel_mat)
	var wb := float(data["wheelbase"])
	var tr := float(data["track"]) * 0.5
	for i in 4:
		var front := i < 2
		var left := i % 2 == 0
		var pivot := Node3D.new()
		pivot.position = Vector3(-tr if left else tr, -0.36, -wb * 0.5 if front else wb * 0.5)
		add_child(pivot)
		var spin := MeshInstance3D.new()
		spin.mesh = wmesh
		pivot.add_child(spin)
		wheel_nodes.append([pivot, spin])
	# Poussière / gerbes derrière les roues arrière
	for sx: float in [-1.0, 1.0]:
		var p := CPUParticles3D.new()
		p.amount = 36
		p.lifetime = 1.3
		p.local_coords = false
		p.emitting = false
		p.position = Vector3(sx * tr, -0.6, wb * 0.5 + 0.3)
		p.direction = Vector3(0, 0.6, 1)
		p.spread = 25.0
		p.initial_velocity_min = 1.5
		p.initial_velocity_max = 4.0
		p.gravity = Vector3(0, -1.5, 0)
		p.damping_min = 1.0
		p.damping_max = 2.0
		p.scale_amount_min = 0.6
		p.scale_amount_max = 1.6
		var curve := Curve.new()
		curve.add_point(Vector2(0, 0.4))
		curve.add_point(Vector2(1, 1.6))
		p.scale_amount_curve = curve
		var q := QuadMesh.new()
		q.size = Vector2(0.9, 0.9)
		var pm := StandardMaterial3D.new()
		pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		pm.vertex_color_use_as_albedo = true
		pm.albedo_texture = _puff_texture()
		q.material = pm
		p.mesh = q
		var grad := Gradient.new()
		grad.set_color(0, Color(1, 1, 1, 0.55))
		grad.set_color(1, Color(1, 1, 1, 0.0))
		p.color_ramp = grad
		add_child(p)
		dust.append(p)
	# Étincelles de choc
	sparks = CPUParticles3D.new()
	sparks.amount = 24
	sparks.lifetime = 0.5
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.emitting = false
	sparks.local_coords = false
	sparks.direction = Vector3(0, 1, 0)
	sparks.spread = 70.0
	sparks.initial_velocity_min = 3.0
	sparks.initial_velocity_max = 7.0
	var sq := BoxMesh.new()
	sq.size = Vector3(0.04, 0.04, 0.04)
	sq.material = MeshKit.emissive_material(Color(1.0, 0.7, 0.2), 4.0)
	sparks.mesh = sq
	add_child(sparks)


static var _puff: ImageTexture


func _puff_texture() -> ImageTexture:
	if _puff:
		return _puff
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for x in 32:
		for y in 32:
			var d := Vector2(x - 15.5, y - 15.5).length() / 15.5
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	_puff = ImageTexture.create_from_image(img)
	return _puff


func set_surface_color(surface: String, theme: String) -> void:
	match surface:
		"snow":
			_dust_color = Color(0.95, 0.97, 1.0)
		"tarmac":
			_dust_color = Color(0.75, 0.75, 0.75)
		_:
			_dust_color = Color(0.62, 0.5, 0.36) if theme != "volcans" else Color(0.25, 0.23, 0.22)
	for p in dust:
		(p as CPUParticles3D).color = _dust_color


func set_headlights(on: bool) -> void:
	for l in headlights:
		l.queue_free()
	headlights.clear()
	light_mat.emission_energy_multiplier = 3.0 if on else 1.2
	if not on:
		return
	for sx: float in [-1.0, 1.0]:
		var sl := SpotLight3D.new()
		sl.position = Vector3(sx * 0.55, 0.25, -2.1)
		sl.rotation.x = -0.06
		sl.spot_range = 85.0
		sl.spot_angle = 32.0
		sl.spot_attenuation = 0.7
		sl.light_energy = 5.0
		sl.light_color = Color(1.0, 0.96, 0.88)
		add_child(sl)
		headlights.append(sl)
	var fill := OmniLight3D.new()
	fill.position = Vector3(0, 1.0, -4.5)
	fill.omni_range = 12.0
	fill.light_energy = 0.8
	add_child(fill)
	headlights.append(fill)


func update_visual(car: RallyCar, _dt: float) -> void:
	for i in 4:
		var w: Dictionary = car.wheels[i]
		var pivot: Node3D = wheel_nodes[i][0]
		var spin: Node3D = wheel_nodes[i][1]
		var y := -(RallyCar.REST + float(_data["wheel_radius"])) + float(_data["wheel_radius"])
		if w["contact"]:
			y += float(w["comp"])
		pivot.position.y = lerpf(pivot.position.y, y, 0.5)
		if w["front"]:
			pivot.rotation.y = -car.steer_angle
		spin.rotation.x = -float(w["spin"])
	var fast := car.speed_kmh > 25.0
	for i in 2:
		var p: CPUParticles3D = dust[i]
		var w: Dictionary = car.wheels[2 + i]
		var on_dusty: bool = w["contact"] and (car.stage_surface != "tarmac" or float(w["slip"]) > 0.45 or w["surface"] != "road")
		p.emitting = on_dusty and (fast or float(w["slip"]) > 0.3)
	brake_mat.emission_energy_multiplier = 3.0 if car.brake_input > 0.1 and car.gear != -1 else 0.6


func set_damage(level: float, local_dir: Vector3) -> void:
	var dark := 1.0 - level * 0.35
	body_mat.albedo_color = Color(dark, dark, dark)
	body_mat.roughness = 0.45 + level * 0.4
	if local_dir.z < -0.3 or level > 0.3:
		bumper_front.rotation.z = level * 0.35
		bumper_front.position.y = -level * 0.12
	if local_dir.z > 0.3:
		bumper_rear.rotation.z = -level * 0.3
	sparks.restart()
	sparks.emitting = true


func reset_damage() -> void:
	body_mat.albedo_color = Color(1, 1, 1)
	body_mat.roughness = 0.45
	bumper_front.rotation = Vector3.ZERO
	bumper_front.position = Vector3(0, 0, -2.02)
	bumper_rear.rotation = Vector3.ZERO
