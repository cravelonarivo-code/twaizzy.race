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
	body_mat = MeshKit.vertex_color_material(0.32)
	body_mat.metallic = 0.3
	body_mat.metallic_specular = 0.6
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.05, 0.07, 0.09)
	glass_mat.roughness = 0.06
	glass_mat.metallic = 0.5
	glass_mat.metallic_specular = 0.9
	var main: Color = data["color_main"]
	var acc: Color = data["color_accent"]
	var dark := Color(0.05, 0.05, 0.06)
	var style := String(data["style"])
	var wide := 0.06 if style == "proto" else 0.0
	var wb := float(data["wheelbase"])
	var wr := float(data["wheel_radius"])
	var body := MeshKit.new()
	var glass := MeshKit.new()
	_build_shell(body, wb, wr, wide, main, acc, dark)
	_build_cabin(body, glass, style, wide, main, acc)
	# Rétroviseurs, écope de toit, bavettes
	for sx: float in [-1.0, 1.0]:
		body.add_box(Vector3(sx * (0.92 + wide), 0.6, -0.5), Vector3(0.15, 0.1, 0.12), main)
		body.add_box(Vector3(sx * (0.85 + wide), 0.55, -0.5), Vector3(0.08, 0.05, 0.05), dark)
		body.add_box(Vector3(sx * 0.76, -0.3, wb * 0.5 + 0.44), Vector3(0.3, 0.3, 0.02), Color(0.9, 0.1, 0.1) if style != "proto" else acc)
		# Plaque de numéro blanche sur la portière
		body.add_box(Vector3(sx * (0.905 + wide), 0.06, 0.12), Vector3(0.012, 0.3, 0.5), Color(0.96, 0.96, 0.96))
	var roof_y := _roof_height(style)
	body.add_tapered(roof_y, 0.16, -0.05, 0.3, roof_y + 0.07, 0.12, 0.0, 0.27, acc)
	# Aileron
	if style == "proto" or String(data["drive"]) == "AWD":
		var wy := 0.78 if style != "proto" else 0.86
		var wz := 1.78
		for sx: float in [-1.0, 1.0]:
			body.add_box(Vector3(sx * 0.55, wy - 0.15, wz), Vector3(0.05, 0.3, 0.14), dark)
			body.add_box(Vector3(sx * (0.8 if style == "proto" else 0.7), wy + 0.02, wz + 0.02), Vector3(0.03, 0.2, 0.42), acc)
		body.add_tapered(wy - 0.02, 0.82 if style == "proto" else 0.72, wz - 0.2, wz + 0.22, wy + 0.04, 0.82 if style == "proto" else 0.72, wz - 0.16, wz + 0.24, acc)
	var body_mi := MeshInstance3D.new()
	body_mi.mesh = body.commit(body_mat)
	add_child(body_mi)
	var glass_mi := MeshInstance3D.new()
	glass_mi.mesh = glass.commit(glass_mat)
	add_child(glass_mi)
	# Pare-chocs (déformés avec les dégâts)
	var kb := MeshKit.new()
	kb.add_box(Vector3(0, 0, 0), Vector3(1.55 + wide * 2.0, 0.17, 0.14), dark)
	bumper_front = MeshInstance3D.new()
	bumper_front.mesh = kb.commit(body_mat)
	bumper_front.position = Vector3(0, -0.13, -2.05)
	add_child(bumper_front)
	bumper_rear = MeshInstance3D.new()
	bumper_rear.mesh = bumper_front.mesh
	bumper_rear.position = Vector3(0, -0.07, 2.05)
	add_child(bumper_rear)
	# Phares, calandre, feux arrière
	light_mat = MeshKit.emissive_material(Color(1.0, 0.97, 0.85), 1.2)
	brake_mat = MeshKit.emissive_material(Color(0.9, 0.05, 0.05), 0.6)
	var grille := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.62, 0.12, 0.04)
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.03, 0.03, 0.035)
	gmat.roughness = 0.6
	gm.material = gmat
	grille.mesh = gm
	grille.position = Vector3(0, 0.07, -2.035)
	add_child(grille)
	for sx: float in [-1.0, 1.0]:
		var hl := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.3, 0.12, 0.05)
		bm.material = light_mat
		hl.mesh = bm
		hl.position = Vector3(sx * 0.5, 0.08, -2.02)
		add_child(hl)
		var tl := MeshInstance3D.new()
		var tm := BoxMesh.new()
		tm.size = Vector3(0.34, 0.1, 0.05)
		tm.material = brake_mat
		tl.mesh = tm
		tl.position = Vector3(sx * 0.56, 0.24, 2.015)
		add_child(tl)
		# Phares longue portée (rallye)
		var spot := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.top_radius = 0.1
		sm.bottom_radius = 0.11
		sm.height = 0.07
		sm.radial_segments = 10
		sm.material = light_mat
		spot.mesh = sm
		spot.rotation.x = PI * 0.5
		spot.position = Vector3(sx * 0.24, -0.02, -2.15)
		add_child(spot)
	# Numéro de course
	for sx: float in [-1.0, 1.0]:
		var lbl := Label3D.new()
		lbl.text = String(data["number"])
		lbl.font_size = 64
		lbl.pixel_size = 0.0042
		lbl.outline_size = 0
		lbl.modulate = Color(0.05, 0.05, 0.05)
		lbl.position = Vector3(sx * (0.913 + wide), 0.06, 0.12)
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
	tire.radial_segments = 16
	tire.rings = 1
	wk.add_primitive(tire, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3.ZERO), Color(0.08, 0.08, 0.08))
	var rim_col := Color(0.85, 0.85, 0.88) if style != "coupe" else Color(0.9, 0.75, 0.2)
	if style == "proto":
		rim_col = Color(0.12, 0.12, 0.13)
	var hub := CylinderMesh.new()
	hub.top_radius = r * 0.64
	hub.bottom_radius = r * 0.64
	hub.height = 0.25
	hub.radial_segments = 12
	hub.rings = 1
	wk.add_primitive(hub, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3.ZERO), rim_col)
	# Rayons et moyeu
	var spoke := BoxMesh.new()
	spoke.size = Vector3(0.262, r * 0.5, r * 0.12)
	for sp in 5:
		var a := TAU * sp / 5.0
		var sb := Basis(Vector3.RIGHT, a)
		wk.add_primitive(spoke, Transform3D(sb, sb * Vector3(0, r * 0.3, 0)), rim_col.darkened(0.5))
	var cap := CylinderMesh.new()
	cap.top_radius = r * 0.15
	cap.bottom_radius = r * 0.15
	cap.height = 0.27
	cap.radial_segments = 8
	cap.rings = 1
	wk.add_primitive(cap, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3.ZERO), Color(0.1, 0.1, 0.1))
	var wmesh := wk.commit(wheel_mat)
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


static func _roof_height(style: String) -> float:
	match style:
		"coupe":
			return 0.9
		"proto":
			return 0.93
		"hatch":
			return 0.99
	return 0.97


## Hauteur du haut de caisse (capot, ceinture de caisse, coffre) le long de la voiture.
static func _body_top(z: float) -> float:
	var zs := [-2.05, -1.98, -1.75, -1.2, -0.6, 0.0, 0.8, 1.4, 1.85, 1.99, 2.04]
	var ys := [0.16, 0.29, 0.37, 0.42, 0.46, 0.47, 0.48, 0.49, 0.47, 0.42, 0.33]
	return _interp(zs, ys, z)


static func _body_half_width(z: float) -> float:
	var zs := [-2.05, -1.98, -1.75, -1.2, 1.4, 1.85, 1.99, 2.04]
	var ws := [0.68, 0.81, 0.87, 0.9, 0.9, 0.87, 0.81, 0.7]
	return _interp(zs, ws, z)


static func _interp(zs: Array, vs: Array, z: float) -> float:
	if z <= zs[0]:
		return vs[0]
	for i in zs.size() - 1:
		if z <= zs[i + 1]:
			return lerpf(vs[i], vs[i + 1], (z - zs[i]) / (zs[i + 1] - zs[i]))
	return vs[vs.size() - 1]


## Ajoute un triangle lissé en l'orientant selon ses normales.
static func _smooth_tri(k: MeshKit, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, col: Color) -> void:
	if (c - a).cross(b - a).dot(na + nb + nc) < 0.0:
		k.add_raw_tri(a, c, b, na, nc, nb, col, col, col)
	else:
		k.add_raw_tri(a, b, c, na, nb, nc, col, col, col)


## Normales d'une grille de sections (rings[s][i]), en pointant vers l'extérieur.
static func _grid_normals(rings: Array, closed: bool, centers: Array) -> Array:
	var out := []
	var ns := rings.size()
	for si in ns:
		var ring: Array = rings[si]
		var n := ring.size()
		var row := []
		for i in n:
			var i0 := i - 1
			var i1 := i + 1
			if closed:
				i0 = (i - 1 + n - 1) % (n - 1)
				i1 = (i + 1) % (n - 1)
			else:
				i0 = maxi(i0, 0)
				i1 = mini(i1, n - 1)
			var tu: Vector3 = ring[i1] - ring[i0]
			var pa: Vector3 = rings[maxi(si - 1, 0)][i]
			var pb: Vector3 = rings[mini(si + 1, ns - 1)][i]
			var tv: Vector3 = pb - pa
			var nrm := tu.cross(tv)
			if nrm.length_squared() < 1e-10:
				nrm = Vector3(0, 0, -1.0 if si == 0 else 1.0)
			nrm = nrm.normalized()
			if nrm.dot(ring[i] - (centers[si] as Vector3)) < 0.0:
				nrm = -nrm
			row.append(nrm)
		out.append(row)
	return out


## Caisse : sections arrondies du bouclier avant au bouclier arrière, passages de roue découpés.
func _build_shell(k: MeshKit, wb: float, wr: float, wide: float, main: Color, acc: Color, dark: Color) -> void:
	var yb_base := -0.22
	var yb_arch := -0.36 + wr + 0.06
	var base_z := [-2.05, -1.98, -1.75, -1.2, -0.6, 0.0, 0.8, 1.4, 1.85, 1.99, 2.04]
	var st := []  # [z, yb]
	for z: float in base_z:
		var inside := false
		for zc: float in [-wb * 0.5, wb * 0.5]:
			if absf(z - zc) < 0.52:
				inside = true
		if not inside:
			var yb := yb_base
			if z < -1.95:
				yb = -0.13
			elif z > 1.95:
				yb = -0.1
			st.append([z, yb])
	for zc: float in [-wb * 0.5, wb * 0.5]:
		st.append([zc - 0.5, yb_base])
		st.append([zc - 0.42, yb_arch - 0.08])
		st.append([zc - 0.3, yb_arch])
		st.append([zc + 0.3, yb_arch])
		st.append([zc + 0.42, yb_arch - 0.08])
		st.append([zc + 0.5, yb_base])
	st.sort_custom(func(a, b): return a[0] < b[0])
	var rings := []
	var centers := []
	for e in st:
		var z: float = e[0]
		var yb: float = e[1]
		var yt := _body_top(z)
		var hw := _body_half_width(z) + wide
		var ym := lerpf(maxf(yb, yb_base) , yt, 0.5)
		var half := [
			Vector2(0, yb), Vector2(hw * 0.9, yb), Vector2(hw * 0.99, yb + 0.06), Vector2(hw, yb + 0.14),
			Vector2(hw, ym), Vector2(hw * 0.985, yt - 0.07), Vector2(hw * 0.9, yt - 0.005), Vector2(0.24, yt + 0.02), Vector2(0, yt + 0.025)]
		var ring := []
		for i in range(8, 0, -1):
			ring.append(Vector3(-half[i].x, half[i].y, z))
		for i in 9:
			ring.append(Vector3(half[i].x, half[i].y, z))
		rings.append(ring)
		centers.append(Vector3(0, (yb + yt) * 0.5, z))
	var normals := _grid_normals(rings, true, centers)
	var strip_cols := [dark, dark, acc, main, main, main, main, acc]
	for si in rings.size() - 1:
		var za: float = st[si][0]
		var zb: float = st[si + 1][0]
		var zmid := (za + zb) * 0.5
		var r0: Array = rings[si]
		var r1: Array = rings[si + 1]
		for i in 16:
			var strip := 7 - i if i < 8 else i - 8
			var col: Color = strip_cols[strip]
			# Bande centrale seulement sur le capot et le coffre
			if strip == 7 and zmid > -0.7 and zmid < 1.5:
				col = main
			_smooth_tri(k, r0[i], r0[i + 1], r1[i + 1], normals[si][i], normals[si][i + 1], normals[si + 1][i + 1], col)
			_smooth_tri(k, r0[i], r1[i + 1], r1[i], normals[si][i], normals[si + 1][i + 1], normals[si + 1][i], col)
	# Faces avant et arrière
	for end_i in [0, rings.size() - 1]:
		var ring: Array = rings[end_i]
		var c: Vector3 = centers[end_i]
		var nz := Vector3(0, 0, -1.0 if end_i == 0 else 1.0)
		for i in 16:
			var a: Vector3 = ring[i]
			var bb: Vector3 = ring[i + 1]
			var col := main if (a.y + bb.y) * 0.5 > c.y + 0.05 else dark
			_smooth_tri(k, a, bb, c, nz, nz, nz, col)


## Habitacle : pare-brise, vitres latérales, montants, toit et lunette arrière.
func _build_cabin(k: MeshKit, gk: MeshKit, style: String, wide: float, main: Color, _acc: Color) -> void:
	var roof := _roof_height(style)
	var st := []  # [z, hauteur du toit (ou -1 = ceinture), type du segment suivant]
	match style:
		"hatch":
			st = [[-0.72, -1.0, "ws"], [-0.1, roof, "side"], [0.4, roof, "pillar"], [0.5, roof, "side"], [1.42, roof, "rear"], [1.9, -0.92, ""]]
		"coupe":
			st = [[-0.62, -1.0, "ws"], [0.0, roof, "side"], [0.34, roof, "pillar"], [0.42, roof, "side"], [0.72, roof, "rear"], [1.66, -1.0, ""]]
		"proto":
			st = [[-0.8, -1.0, "ws"], [-0.12, roof, "side"], [0.38, roof, "pillar"], [0.46, roof, "side"], [0.86, roof, "rear"], [1.62, -1.0, ""]]
		_:
			st = [[-0.78, -1.0, "ws"], [-0.14, roof, "side"], [0.36, roof, "pillar"], [0.45, roof, "side"], [0.98, roof, "rear"], [1.52, -1.0, ""]]
	var bw := 0.8 + wide
	var tw := 0.6 + wide * 0.5
	var rings := []
	var centers := []
	for e in st:
		var z: float = e[0]
		var belt := _body_top(z) - 0.005
		# Valeur négative = hauteur relative à la ceinture de caisse (-1 = au ras de la caisse)
		var r: float = e[1]
		if r < 0.0:
			r = belt + (r + 1.0)
		var h := r - belt
		var pts := [Vector2(bw, belt), Vector2(lerpf(bw, tw, 0.88), belt + h * 0.9), Vector2(tw * 0.88, belt + h), Vector2(0, belt + h + 0.012)]
		# Anneau : gauche (centre -> ceinture) puis droite (ceinture -> centre)
		var full := []
		for i in range(3, -1, -1):
			full.append(Vector3(-pts[i].x, pts[i].y, z))
		for i in 4:
			full.append(Vector3(pts[i].x, pts[i].y, z))
		rings.append(full)
		centers.append(Vector3(0, belt, z))
	var normals := _grid_normals(rings, false, centers)
	for si in rings.size() - 1:
		var kind := String(st[si][2])
		var r0: Array = rings[si]
		var r1: Array = rings[si + 1]
		for i in 7:
			if i == 3:
				continue  # passage gauche -> droite sous l'habitacle
			var strip := 2 - i if i < 3 else i - 4  # 0 = vitre latérale, 1 = montant, 2 = toit
			var is_glass := false
			match kind:
				"ws", "rear":
					is_glass = strip != 1
				"side":
					is_glass = strip == 0
			var target := gk if is_glass else k
			_smooth_tri(target, r0[i], r0[i + 1], r1[i + 1], normals[si][i], normals[si][i + 1], normals[si + 1][i + 1], main)
			_smooth_tri(target, r0[i], r1[i + 1], r1[i], normals[si][i], normals[si + 1][i + 1], normals[si + 1][i], main)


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
