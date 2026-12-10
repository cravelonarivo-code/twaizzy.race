class_name StageWorld
extends Node3D
## Construit la partie visible et physique d'une spéciale à partir d'un StageBuilder :
## route, terrain, arbres, rochers, balises, arches de départ et d'arrivée.

const CHUNK := 128.0
const CHUNK_CELLS := 32

var b: StageBuilder
var theme := "pins"
var wet := false
var quality := 1
var noise_tex: NoiseTexture2D
var props_mat: StandardMaterial3D
var obstacles: StaticBody3D
var _rng := RandomNumberGenerator.new()
var _instances := {}  # clé de bloc -> { type -> [transforms, couleurs] }
var _meshes := {}


func build(builder: StageBuilder, p_theme: String, p_wet: bool, p_quality: int) -> void:
	b = builder
	theme = p_theme
	wet = p_wet
	quality = p_quality
	_rng.seed = int(b.stage["seed"]) * 31 + 7
	noise_tex = NoiseTexture2D.new()
	noise_tex.width = 256
	noise_tex.height = 256
	noise_tex.seamless = true
	var fn := FastNoiseLite.new()
	fn.frequency = 0.02
	fn.fractal_octaves = 3
	noise_tex.noise = fn
	props_mat = MeshKit.vertex_color_material(0.9)
	obstacles = StaticBody3D.new()
	obstacles.name = "Obstacles"
	obstacles.set_meta("surface", "obstacle")
	add_child(obstacles)
	_build_road()
	_build_terrain()
	_make_prop_meshes()
	_place_trees()
	_place_roadside()
	_place_landmarks()
	_flush_instances()
	_build_far_mountains()


# ---------------------------------------------------------------- couleurs

func _road_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/road.gdshader")
	m.set_shader_parameter("noise_tex", noise_tex)
	m.set_shader_parameter("wetness", 0.85 if wet else 0.0)
	match b.surface:
		"tarmac":
			m.set_shader_parameter("base_color", Color(0.23, 0.23, 0.24))
			m.set_shader_parameter("alt_color", Color(0.30, 0.30, 0.31))
			m.set_shader_parameter("rut_color", Color(0.17, 0.17, 0.18))
			m.set_shader_parameter("rut_strength", 0.35)
			m.set_shader_parameter("lines", 1.0)
			m.set_shader_parameter("shoulder_color", Color(0.42, 0.39, 0.32))
			m.set_shader_parameter("roughness_base", 0.75)
		"snow":
			m.set_shader_parameter("base_color", Color(0.46, 0.49, 0.56))
			m.set_shader_parameter("alt_color", Color(0.40, 0.43, 0.50))
			m.set_shader_parameter("rut_color", Color(0.27, 0.26, 0.27))
			m.set_shader_parameter("rut_strength", 0.9)
			m.set_shader_parameter("shoulder_color", Color(0.95, 0.97, 1.0))
			m.set_shader_parameter("roughness_base", 0.7)
		_:
			if theme == "volcans":
				m.set_shader_parameter("base_color", Color(0.30, 0.27, 0.26))
				m.set_shader_parameter("alt_color", Color(0.22, 0.20, 0.20))
				m.set_shader_parameter("rut_color", Color(0.15, 0.13, 0.13))
				m.set_shader_parameter("shoulder_color", Color(0.25, 0.23, 0.22))
			else:
				m.set_shader_parameter("base_color", Color(0.56, 0.44, 0.31))
				m.set_shader_parameter("alt_color", Color(0.47, 0.37, 0.26))
				m.set_shader_parameter("rut_color", Color(0.38, 0.29, 0.20))
				m.set_shader_parameter("shoulder_color", Color(0.38, 0.40, 0.22))
			m.set_shader_parameter("rut_strength", 0.6)
	return m


func _terrain_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/terrain.gdshader")
	m.set_shader_parameter("noise_tex", noise_tex)
	m.set_shader_parameter("wetness", 0.6 if wet else 0.0)
	if b.surface == "snow":
		m.set_shader_parameter("snow_cover", 1.0)
		m.set_shader_parameter("rock", Color(0.40, 0.40, 0.42))
	elif theme == "volcans":
		m.set_shader_parameter("grass_a", Color(0.20, 0.19, 0.18))
		m.set_shader_parameter("grass_b", Color(0.28, 0.30, 0.18))
		m.set_shader_parameter("dirt", Color(0.16, 0.14, 0.13))
		m.set_shader_parameter("rock", Color(0.12, 0.11, 0.11))
	elif b.surface == "tarmac":
		m.set_shader_parameter("grass_a", Color(0.24, 0.40, 0.15))
		m.set_shader_parameter("grass_b", Color(0.34, 0.46, 0.19))
		m.set_shader_parameter("rock", Color(0.52, 0.50, 0.47))
	return m


# ---------------------------------------------------------------- route

func _build_road() -> void:
	var mat := _road_material()
	var hw := b.half_width
	var sh := 1.4
	var per := 150
	var i0 := 0
	while i0 < b.count - 1:
		var i1 := mini(i0 + per, b.count - 1)
		var verts := PackedVector3Array()
		var norms := PackedVector3Array()
		var uvs := PackedVector2Array()
		var colors := PackedColorArray()
		var ind := PackedInt32Array()
		for i in range(i0, i1 + 1):
			var p := b.pos[i]
			var r := b.rights[i]
			var v := i * b.STEP / 8.0
			var c := Color(b.ice[i], 0, 0)
			var pts := [
				p - r * (hw + sh) + Vector3(0, -0.16, 0),
				p - r * hw,
				p + r * hw,
				p + r * (hw + sh) + Vector3(0, -0.16, 0),
			]
			var us := [-sh / (hw * 2.0), 0.0, 1.0, 1.0 + sh / (hw * 2.0)]
			# Normale approchée à partir de la pente
			var fwd := (b.pos[mini(i + 1, b.count - 1)] - b.pos[maxi(i - 1, 0)]).normalized()
			var n := fwd.cross(r).normalized()
			if n.y < 0.0:
				n = -n
			for k in 4:
				verts.append(pts[k])
				norms.append(n)
				uvs.append(Vector2(us[k], v))
				colors.append(c)
		for row in range(i1 - i0):
			var a := row * 4
			var nxt := a + 4
			for k in 3:
				var l0 := a + k
				var r0 := a + k + 1
				var l1 := nxt + k
				var r1 := nxt + k + 1
				ind.append_array([l0, l1, r0, r0, l1, r1])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = ind
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, mat)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		var body := StaticBody3D.new()
		body.set_meta("surface", "road")
		var cs := CollisionShape3D.new()
		cs.shape = mesh.create_trimesh_shape()
		body.add_child(cs)
		add_child(body)
		i0 = i1


# ---------------------------------------------------------------- terrain

func _build_terrain() -> void:
	var mat := _terrain_material()
	var chunks := {}
	var reach := 160.0
	for i in range(0, b.count, 5):
		var p := b.pos[i]
		var cx0 := int(floor((p.x - reach - b.origin.x) / CHUNK))
		var cx1 := int(floor((p.x + reach - b.origin.x) / CHUNK))
		var cz0 := int(floor((p.z - reach - b.origin.y) / CHUNK))
		var cz1 := int(floor((p.z + reach - b.origin.y) / CHUNK))
		for cz in range(cz0, cz1 + 1):
			for cx in range(cx0, cx1 + 1):
				if cx >= 0 and cz >= 0:
					chunks[Vector2i(cx, cz)] = true
	var n := CHUNK_CELLS + 1
	var ind := PackedInt32Array()
	for z in CHUNK_CELLS:
		for x in CHUNK_CELLS:
			var a := z * n + x
			ind.append_array([a, a + 1, a + n, a + 1, a + n + 1, a + n])
	var cell := b.FINE_CELL
	for key in chunks.keys():
		var ck: Vector2i = key
		var bx := ck.x * CHUNK_CELLS
		var bz := ck.y * CHUNK_CELLS
		if bx >= b.fine_w - 1 or bz >= b.fine_h - 1:
			continue
		# Hauteurs avec une bordure d'un nœud pour les normales
		var m := n + 2
		var hs := PackedFloat32Array()
		hs.resize(m * m)
		for z in m:
			for x in m:
				hs[z * m + x] = b.node_height(bx + x - 1, bz + z - 1)
		var verts := PackedVector3Array()
		var norms := PackedVector3Array()
		verts.resize(n * n)
		norms.resize(n * n)
		for z in n:
			for x in n:
				var hc := hs[(z + 1) * m + x + 1]
				var hl := hs[(z + 1) * m + x]
				var hr := hs[(z + 1) * m + x + 2]
				var hd := hs[z * m + x + 1]
				var hu := hs[(z + 2) * m + x + 1]
				var vi := z * n + x
				verts[vi] = Vector3(b.origin.x + (bx + x) * cell, hc, b.origin.y + (bz + z) * cell)
				norms[vi] = Vector3(hl - hr, 2.0 * cell, hd - hu).normalized()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_INDEX] = ind
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, mat)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 900.0
		add_child(mi)
		var body := StaticBody3D.new()
		body.set_meta("surface", "offroad")
		var cs := CollisionShape3D.new()
		cs.shape = mesh.create_trimesh_shape()
		body.add_child(cs)
		add_child(body)


# ---------------------------------------------------------------- objets

func _make_prop_meshes() -> void:
	var trunk := Color(0.35, 0.24, 0.15)
	var leaf := Color(0.16, 0.32, 0.14)
	var snow := b.surface == "snow"
	if snow:
		leaf = Color(0.80, 0.86, 0.88)
	# Sapin
	var k := MeshKit.new()
	k.add_primitive(_cyl(0.16, 0.2, 1.4, 5), Transform3D(Basis(), Vector3(0, 0.7, 0)), trunk)
	k.add_primitive(_cyl(0.0, 1.7, 2.6, 6), Transform3D(Basis(), Vector3(0, 2.3, 0)), leaf)
	k.add_primitive(_cyl(0.0, 1.3, 2.2, 6), Transform3D(Basis(), Vector3(0, 3.6, 0)), leaf * 1.08)
	k.add_primitive(_cyl(0.0, 0.85, 1.9, 6), Transform3D(Basis(), Vector3(0, 4.8, 0)), leaf * 1.15)
	_meshes["pine"] = k.commit(props_mat)
	if snow:
		# Sapin enneigé : base verte et sommets blancs
		k = MeshKit.new()
		k.add_primitive(_cyl(0.16, 0.2, 1.4, 5), Transform3D(Basis(), Vector3(0, 0.7, 0)), trunk)
		k.add_primitive(_cyl(0.0, 1.7, 2.6, 6), Transform3D(Basis(), Vector3(0, 2.3, 0)), Color(0.18, 0.30, 0.20))
		k.add_primitive(_cyl(0.0, 1.3, 2.2, 6), Transform3D(Basis(), Vector3(0, 3.6, 0)), Color(0.85, 0.9, 0.93))
		k.add_primitive(_cyl(0.0, 0.85, 1.9, 6), Transform3D(Basis(), Vector3(0, 4.8, 0)), Color(0.95, 0.97, 1.0))
		_meshes["pine2"] = k.commit(props_mat)
	# Feuillu
	k = MeshKit.new()
	k.add_primitive(_cyl(0.17, 0.24, 2.2, 5), Transform3D(Basis(), Vector3(0, 1.1, 0)), trunk)
	k.add_primitive(_sphere(1.7, 6, 4), Transform3D(Basis(), Vector3(0, 3.2, 0)), Color(0.22, 0.42, 0.16))
	k.add_primitive(_sphere(1.2, 6, 4), Transform3D(Basis(), Vector3(0.6, 4.2, 0.3)), Color(0.26, 0.47, 0.18))
	_meshes["leafy"] = k.commit(props_mat)
	# Rocher
	k = MeshKit.new()
	var rock_c := Color(0.5, 0.48, 0.45)
	if theme == "volcans":
		rock_c = Color(0.16, 0.15, 0.15)
	k.add_primitive(_sphere(1.0, 5, 3), Transform3D(Basis(), Vector3(0, 0.25, 0)), rock_c)
	_meshes["rock"] = k.commit(props_mat)
	# Buisson
	k = MeshKit.new()
	k.add_primitive(_sphere(0.8, 5, 3), Transform3D(Basis(), Vector3(0, 0.35, 0)), Color(0.2, 0.36, 0.14))
	_meshes["bush"] = k.commit(props_mat)
	# Congère
	k = MeshKit.new()
	k.add_primitive(_sphere(1.0, 8, 5), Transform3D(Basis(), Vector3(0, 0.0, 0)), Color(0.88, 0.92, 0.98))
	_meshes["snowbank"] = k.commit(props_mat)
	# Balise de bord de route : poteau blanc + catadioptre
	k = MeshKit.new()
	k.add_box(Vector3(0, 0.55, 0), Vector3(0.12, 1.1, 0.12), Color(0.95, 0.95, 0.95))
	k.add_box(Vector3(0, 0.82, 0), Vector3(0.13, 0.12, 0.13), Color(0.1, 0.1, 0.1))
	var post := k.commit(props_mat)
	var k2 := MeshKit.new()
	k2.add_box(Vector3(0, 0.98, 0), Vector3(0.14, 0.1, 0.14), Color(1, 1, 1))
	var arr2 := []
	arr2.resize(Mesh.ARRAY_MAX)
	arr2[Mesh.ARRAY_VERTEX] = k2.verts
	arr2[Mesh.ARRAY_NORMAL] = k2.norms
	arr2[Mesh.ARRAY_COLOR] = k2.cols
	arr2[Mesh.ARRAY_INDEX] = k2.idx
	post.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr2)
	post.surface_set_material(1, MeshKit.emissive_material(Color(1.0, 0.45, 0.1), 1.5))
	_meshes["post"] = post
	# Spectateur
	k = MeshKit.new()
	k.add_primitive(_cyl(0.2, 0.24, 1.15, 6), Transform3D(Basis(), Vector3(0, 0.58, 0)), Color(1, 1, 1))
	k.add_primitive(_sphere(0.16, 6, 4), Transform3D(Basis(), Vector3(0, 1.33, 0)), Color(0.85, 0.68, 0.55))
	_meshes["person"] = k.commit(props_mat)


func _cyl(top: float, bottom: float, h: float, seg: int) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


func _sphere(r: float, seg: int, rings: int) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = seg
	s.rings = rings
	return s


func _add_instance(type: String, xf: Transform3D, color := Color(1, 1, 1)) -> void:
	var key := Vector2i(int(floor(xf.origin.x / CHUNK)), int(floor(xf.origin.z / CHUNK)))
	if not _instances.has(key):
		_instances[key] = {}
	var d: Dictionary = _instances[key]
	if not d.has(type):
		d[type] = [[], []]
	d[type][0].append(xf)
	d[type][1].append(color)


func _flush_instances() -> void:
	var ranges := {"pine": 420.0, "pine2": 420.0, "leafy": 420.0, "rock": 250.0, "bush": 160.0, "snowbank": 220.0, "post": 200.0, "person": 160.0}
	if quality == 0:
		for k in ranges.keys():
			ranges[k] = ranges[k] * 0.7
	for key in _instances.keys():
		var d: Dictionary = _instances[key]
		for type in d.keys():
			var xfs: Array = d[type][0]
			var cols: Array = d[type][1]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = _meshes[type]
			mm.instance_count = xfs.size()
			for i in xfs.size():
				mm.set_instance_transform(i, xfs[i])
				mm.set_instance_color(i, cols[i])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.visibility_range_end = ranges.get(type, 300.0)
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mmi)


func _place_trees() -> void:
	var density := 1.0
	var tries := 5
	match b.surface:
		"tarmac":
			density = 0.7
		"snow":
			density = 1.0
	if theme == "volcans":
		density = 0.35
	if quality == 0:
		tries = 3
	var hw := b.half_width
	for i in range(0, b.count, 3):
		var p := b.pos[i]
		var r := b.rights[i]
		var f := b.dirs[i]
		for side: float in [-1.0, 1.0]:
			for t in tries:
				var off := hw + 3.0 + pow(_rng.randf(), 0.8) * 150.0
				var q := p + r * side * off + f * _rng.randf_range(-3.0, 3.0)
				var d := b.road_distance(q.x, q.z)
				if d < hw + 3.0:
					continue
				var keep := density * (0.25 + 0.75 * clampf((d - 5.0) / 35.0, 0.0, 1.0))
				if _rng.randf() > keep * 0.55:
					continue
				var y := b.terrain_height(q.x, q.z)
				var sc := _rng.randf_range(0.8, 1.45)
				var type := "pine"
				if b.surface == "tarmac" and _rng.randf() < 0.55:
					type = "leafy"
				elif b.surface == "snow" and _rng.randf() < 0.5:
					type = "pine2"
				var basis := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc, sc * _rng.randf_range(0.9, 1.2), sc))
				var tint := _rng.randf_range(0.8, 1.1)
				_add_instance(type, Transform3D(basis, Vector3(q.x, y - 0.2, q.z)), Color(tint, tint, tint))
				if d < 16.0:
					var cs := CollisionShape3D.new()
					var cyl := CylinderShape3D.new()
					cyl.radius = 0.3 * sc
					cyl.height = 4.0
					cs.shape = cyl
					cs.position = Vector3(q.x, y + 1.8, q.z)
					obstacles.add_child(cs)
			# Rochers et buissons près du bord
			if _rng.randf() < 0.18:
				var off2 := hw + 2.5 + _rng.randf() * 18.0
				var q2 := p + r * side * off2
				if b.road_distance(q2.x, q2.z) > hw + 2.0:
					var y2 := b.terrain_height(q2.x, q2.z)
					var sc2 := _rng.randf_range(0.4, 1.3)
					var type2 := "rock"
					if b.surface != "snow" and theme != "volcans" and _rng.randf() < 0.5:
						type2 = "bush"
					var bs := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc2 * 1.3, sc2 * 0.8, sc2))
					_add_instance(type2, Transform3D(bs, Vector3(q2.x, y2, q2.z)))


func _place_roadside() -> void:
	var hw := b.half_width
	# Balises tous les 50 m de chaque côté
	for i in range(0, b.count, 25):
		for side: float in [-1.0, 1.0]:
			var q := b.pos[i] + b.rights[i] * side * (hw + 1.0)
			if b.road_distance(q.x, q.z) < hw + 0.6:
				continue
			_add_instance("post", Transform3D(Basis(Vector3.UP, atan2(b.dirs[i].x, b.dirs[i].z)), q + Vector3(0, -0.12, 0)))
	# Congères sur la neige
	if b.surface == "snow":
		for i in range(0, b.count, 2):
			for side: float in [-1.0, 1.0]:
				var q := b.pos[i] + b.rights[i] * side * (hw + 2.0 + _rng.randf() * 0.6)
				if b.road_distance(q.x, q.z) < hw + 1.2:
					continue
				var yaw := atan2(b.dirs[i].x, b.dirs[i].z)
				var bs := Basis(Vector3.UP, yaw).scaled(Vector3(0.9, _rng.randf_range(0.35, 0.6), 1.9))
				_add_instance("snowbank", Transform3D(bs, Vector3(q.x, b.pos[i].y - 0.15, q.z)))
	# Panneaux à chevrons dans les virages serrés
	var tex_r := _chevron_texture(1)
	var tex_l := _chevron_texture(-1)
	for nd in b.notes:
		if nd["kind"] != "turn" or int(nd["sev"]) > 2:
			continue
		var dir: int = nd["dir"]
		var s_mid := (float(nd["s"]) + float(nd["end"])) * 0.5
		var entry_i := b.index_at_s(float(nd["s"]) - 25.0)
		for k in 2:
			var s := lerpf(float(nd["s"]), s_mid, 0.5 + 0.5 * k)
			var i := b.index_at_s(s)
			var q := b.pos[i] - b.rights[i] * dir * (hw + 2.4)
			if b.road_distance(q.x, q.z) < hw + 1.5:
				continue
			var board := _make_sign(tex_r if dir > 0 else tex_l, Vector2(2.2, 0.55))
			add_child(board)
			board.position = q + Vector3(0, 0.9, 0)
			var target := b.pos[entry_i] + Vector3(0, 0.9, 0)
			var look := (target - board.position)
			look.y = 0.0
			if look.length() > 0.1:
				board.basis = Basis.looking_at(-look.normalized(), Vector3.UP)
	# Spectateurs au départ, à l'arrivée et dans les épingles
	var spots: Array = [b.START_S + 25.0, b.finish_s - 30.0]
	for nd in b.notes:
		if nd["kind"] == "turn" and bool(nd["hairpin"]):
			spots.append((float(nd["s"]) + float(nd["end"])) * 0.5)
		elif nd["kind"] == "jump":
			spots.append(float(nd["end"]) - 6.0)
	for s in spots:
		var i := b.index_at_s(s)
		for side: float in [-1.0, 1.0]:
			if _rng.randf() < 0.3:
				continue
			for n in _rng.randi_range(4, 9):
				var q := b.pos[i] + b.rights[i] * side * (hw + 7.0 + _rng.randf() * 5.0) + b.dirs[i] * _rng.randf_range(-10.0, 10.0)
				if b.road_distance(q.x, q.z) < hw + 6.0:
					continue
				var y := b.terrain_height(q.x, q.z)
				var col := Color.from_hsv(_rng.randf(), 0.7, _rng.randf_range(0.5, 1.0))
				var bs := Basis(Vector3.UP, _rng.randf() * TAU)
				_add_instance("person", Transform3D(bs, Vector3(q.x, y, q.z)), col)


func _chevron_texture(dir: int) -> ImageTexture:
	var img := Image.create(128, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.08, 0.08, 0.08))
	for x in 128:
		for y in 32:
			var lx := float(x % 32)
			var ly := absf(float(y) - 15.5)
			var v := lx + ly * 0.9
			if dir < 0:
				v = (31.0 - lx) + ly * 0.9
			if v > 16.0 and v < 26.0:
				img.set_pixel(x, y, Color(1.0, 0.82, 0.05))
	return ImageTexture.create_from_image(img)


func _make_sign(tex: Texture2D, size: Vector2) -> Node3D:
	var root := Node3D.new()
	var q := QuadMesh.new()
	q.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.emission_enabled = true
	mat.emission_texture = tex
	mat.emission_energy_multiplier = 0.35
	q.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.position = Vector3(0, 0.4, 0)
	root.add_child(mi)
	for x: float in [-size.x * 0.4, size.x * 0.4]:
		var post := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.08, 1.0, 0.08)
		post.mesh = bm
		post.position = Vector3(x, -0.2, -0.05)
		root.add_child(post)
	return root


# ---------------------------------------------------------------- arches et panneaux

func _place_landmarks() -> void:
	_arch(b.START_S, "DÉPART", Color(0.1, 0.35, 0.85))
	_arch(b.finish_s, "ARRIVÉE", Color(0.85, 0.1, 0.1))
	_board(b.split_s[0], "INTER 1", Color(0.95, 0.75, 0.1))
	_board(b.split_s[1], "INTER 2", Color(0.95, 0.75, 0.1))
	_board(b.finish_s + 85.0, "STOP", Color(0.85, 0.05, 0.05))
	_board(b.finish_s - 200.0, "ARRIVÉE 200 m", Color(0.95, 0.95, 0.95))


func _arch(s: float, text: String, color: Color) -> void:
	var i := b.index_at_s(s)
	var p := b.pos[i]
	var r := b.rights[i]
	var f := b.dirs[i]
	var w := b.half_width + 1.6
	var root := Node3D.new()
	add_child(root)
	root.position = p
	root.basis = Basis.looking_at(f, Vector3.UP)
	var k := MeshKit.new()
	k.add_box(Vector3(-w, 2.6, 0), Vector3(0.35, 5.2, 0.35), Color(0.9, 0.9, 0.9))
	k.add_box(Vector3(w, 2.6, 0), Vector3(0.35, 5.2, 0.35), Color(0.9, 0.9, 0.9))
	k.add_box(Vector3(0, 4.7, 0), Vector3(w * 2.0 + 0.4, 1.1, 0.25), color)
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit(props_mat)
	root.add_child(mi)
	for z_side: float in [1.0, -1.0]:
		var lbl := Label3D.new()
		lbl.text = text
		lbl.font_size = 96
		lbl.pixel_size = 0.009
		lbl.outline_size = 12
		lbl.modulate = Color(1, 1, 1)
		lbl.position = Vector3(0, 4.7, 0.14 * z_side)
		if z_side < 0.0:
			lbl.rotation.y = PI
		root.add_child(lbl)
	# Poteaux solides
	for x: float in [-w, w]:
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(0.35, 5.2, 0.35)
		cs.shape = bx
		cs.position = p + r * x * -1.0 + Vector3(0, 2.6, 0)
		obstacles.add_child(cs)


func _board(s: float, text: String, color: Color) -> void:
	var i := b.index_at_s(s)
	var p := b.pos[i] + b.rights[i] * (b.half_width + 1.8)
	var root := Node3D.new()
	add_child(root)
	root.position = Vector3(p.x, b.terrain_height(p.x, p.z), p.z)
	root.basis = Basis.looking_at(b.dirs[i], Vector3.UP)
	var k := MeshKit.new()
	k.add_box(Vector3(0, 1.1, 0), Vector3(0.1, 2.2, 0.1), Color(0.6, 0.6, 0.6))
	k.add_box(Vector3(0, 2.3, 0.0), Vector3(1.9, 0.7, 0.08), color)
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit(props_mat)
	root.add_child(mi)
	var lbl := Label3D.new()
	lbl.text = text
	lbl.font_size = 64
	lbl.pixel_size = 0.006
	lbl.outline_size = 10
	lbl.modulate = Color(0.05, 0.05, 0.05) if color.v > 0.8 and color.s < 0.3 else Color(1, 1, 1)
	lbl.outline_modulate = Color(1, 1, 1, 0.0) if color.v > 0.8 and color.s < 0.3 else Color(0, 0, 0, 1)
	lbl.position = Vector3(0, 2.3, 0.05)
	root.add_child(lbl)


# ---------------------------------------------------------------- montagnes lointaines

func _build_far_mountains() -> void:
	var center := (b.bbox_min + b.bbox_max) * 0.5
	var radius := (b.bbox_max - b.bbox_min).length() * 0.5 + 500.0
	var col := Color(0.32, 0.38, 0.42)
	if b.surface == "snow":
		col = Color(0.85, 0.88, 0.93)
	elif theme == "volcans":
		col = Color(0.18, 0.17, 0.18)
	var k := MeshKit.new()
	var avg_y := 0.0
	for i in range(0, b.count, 10):
		avg_y += b.pos[i].y
	avg_y /= ceilf(b.count / 10.0)
	for m in 26:
		var ang := m * TAU / 26.0 + _rng.randf() * 0.2
		var dist := radius + _rng.randf_range(0.0, 400.0)
		var h := _rng.randf_range(180.0, 420.0)
		var rr := _rng.randf_range(260.0, 520.0)
		var c := Vector3(center.x + cos(ang) * dist, avg_y - 60.0 + h * 0.5, center.y + sin(ang) * dist)
		k.add_primitive(_cyl(rr * 0.08, rr, h, 7), Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), c), col * _rng.randf_range(0.85, 1.1))
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit(props_mat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
