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
var grass_mat: StandardMaterial3D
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
	noise_tex = TexKit.noise()
	props_mat = MeshKit.vertex_color_material(0.9)
	grass_mat = MeshKit.vertex_color_material(1.0)
	grass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	grass_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	obstacles = StaticBody3D.new()
	obstacles.name = "Obstacles"
	obstacles.set_meta("surface", "obstacle")
	add_child(obstacles)
	_build_road()
	_build_terrain()
	_make_prop_meshes()
	_place_trees()
	_place_roadside()
	_place_grass()
	_place_landmarks()
	_flush_instances()
	_build_far_mountains()


# ---------------------------------------------------------------- couleurs

func _road_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/road.gdshader")
	m.set_shader_parameter("noise_tex", noise_tex)
	m.set_shader_parameter("detail_tex", TexKit.detail())
	m.set_shader_parameter("wetness", 0.85 if wet else 0.0)
	match b.surface:
		"tarmac":
			m.set_shader_parameter("base_color", Color(0.23, 0.23, 0.24))
			m.set_shader_parameter("alt_color", Color(0.30, 0.30, 0.31))
			m.set_shader_parameter("rut_color", Color(0.17, 0.17, 0.18))
			m.set_shader_parameter("rut_strength", 0.35)
			m.set_shader_parameter("lines", 1.0)
			m.set_shader_parameter("pebbles", 0.45)
			m.set_shader_parameter("shoulder_color", Color(0.42, 0.39, 0.32))
			m.set_shader_parameter("roughness_base", 0.75)
		"snow":
			m.set_shader_parameter("base_color", Color(0.46, 0.49, 0.56))
			m.set_shader_parameter("alt_color", Color(0.40, 0.43, 0.50))
			m.set_shader_parameter("rut_color", Color(0.27, 0.26, 0.27))
			m.set_shader_parameter("rut_strength", 0.9)
			m.set_shader_parameter("shoulder_color", Color(0.95, 0.97, 1.0))
			m.set_shader_parameter("roughness_base", 0.7)
			m.set_shader_parameter("pebbles", 0.5)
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
	m.set_shader_parameter("detail_tex", TexKit.detail())
	m.set_shader_parameter("wetness", 0.6 if wet else 0.0)
	if b.surface == "snow":
		m.set_shader_parameter("snow_cover", 1.0)
		m.set_shader_parameter("rock", Color(0.40, 0.40, 0.42))
	elif theme == "volcans":
		m.set_shader_parameter("grass_a", Color(0.20, 0.19, 0.18))
		m.set_shader_parameter("grass_b", Color(0.28, 0.30, 0.18))
		m.set_shader_parameter("grass_dry", Color(0.30, 0.27, 0.22))
		m.set_shader_parameter("dirt", Color(0.16, 0.14, 0.13))
		m.set_shader_parameter("rock", Color(0.12, 0.11, 0.11))
	elif b.surface == "tarmac":
		m.set_shader_parameter("grass_a", Color(0.16, 0.26, 0.09))
		m.set_shader_parameter("grass_b", Color(0.26, 0.34, 0.13))
		m.set_shader_parameter("dry_amount", 0.2)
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
	var trunk := Color(0.30, 0.21, 0.14)
	var snow := b.surface == "snow"
	var volc := theme == "volcans"
	# Sapin détaillé (près) et simplifié (loin)
	_meshes["pine"] = _pine_mesh(false, false)
	_meshes["pine_far"] = _pine_mesh(false, true)
	if snow:
		_meshes["pine2"] = _pine_mesh(true, false)
		_meshes["pine2_far"] = _pine_mesh(true, true)
	# Feuillu : plusieurs touffes de feuillage
	var k := MeshKit.new()
	k.add_primitive(_cyl(0.15, 0.24, 2.6, 6), Transform3D(Basis(), Vector3(0, 1.3, 0)), trunk)
	k.add_primitive(_cyl(0.05, 0.1, 1.4, 4), Transform3D(Basis(Vector3.FORWARD, 0.7), Vector3(0.45, 2.6, 0)), trunk)
	var lc := [Color(0.17, 0.33, 0.11), Color(0.21, 0.38, 0.13), Color(0.25, 0.42, 0.15), Color(0.19, 0.36, 0.12), Color(0.28, 0.45, 0.17)]
	var blobs := [Vector3(0, 3.3, 0), Vector3(0.9, 3.0, 0.4), Vector3(-0.8, 3.1, -0.3), Vector3(0.2, 4.2, -0.5), Vector3(-0.1, 3.9, 0.8)]
	var radii := [1.45, 1.05, 1.0, 1.0, 0.9]
	for i in blobs.size():
		k.add_primitive(_sphere(radii[i], 7, 5), Transform3D(Basis(), blobs[i]), lc[i])
	_meshes["leafy"] = k.commit(props_mat)
	k = MeshKit.new()
	k.add_primitive(_cyl(0.15, 0.24, 2.6, 4), Transform3D(Basis(), Vector3(0, 1.3, 0)), trunk)
	k.add_primitive(_sphere(1.9, 6, 4), Transform3D(Basis(), Vector3(0, 3.5, 0)), Color(0.2, 0.37, 0.13))
	_meshes["leafy_far"] = k.commit(props_mat)
	# Rocher facetté
	var rock_c := Color(0.48, 0.46, 0.43)
	if volc:
		rock_c = Color(0.17, 0.16, 0.16)
	elif snow:
		rock_c = Color(0.42, 0.42, 0.45)
	_meshes["rock"] = _rock_mesh(rock_c, 11)
	# Buisson : trois boules
	k = MeshKit.new()
	k.add_primitive(_sphere(0.75, 6, 4), Transform3D(Basis(), Vector3(0, 0.35, 0)), Color(0.17, 0.31, 0.11))
	k.add_primitive(_sphere(0.55, 6, 4), Transform3D(Basis(), Vector3(0.6, 0.3, 0.2)), Color(0.21, 0.36, 0.13))
	k.add_primitive(_sphere(0.5, 6, 4), Transform3D(Basis(), Vector3(-0.5, 0.28, -0.25)), Color(0.15, 0.28, 0.1))
	_meshes["bush"] = k.commit(props_mat)
	# Touffes d'herbe (et fleurs) au bord de la route
	_meshes["grass"] = _grass_mesh(false)
	_meshes["flowers"] = _grass_mesh(true)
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


func _pine_mesh(snowy: bool, far: bool) -> ArrayMesh:
	var k := MeshKit.new()
	k.add_pine(Transform3D.IDENTITY, snowy, far)
	return k.commit(props_mat)


## Rocher : sphère grossière déformée, facettes à plat.
func _rock_mesh(col: Color, seed_v: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var seg := 7
	var rings := 4
	var pts := {}
	for j in rings + 1:
		var v := float(j) / rings
		var phi := v * PI
		for i in seg:
			var th := TAU * float(i) / seg
			var rr := rng.randf_range(0.75, 1.15) if j > 0 and j < rings else 1.0
			var p := Vector3(sin(phi) * cos(th) * rr, cos(phi) * 0.75 * rr, sin(phi) * sin(th) * rr)
			pts[Vector2i(i, j)] = p + Vector3(0, 0.25, 0)
	var k := MeshKit.new()
	var center := Vector3(0, 0.25, 0)
	for j in rings:
		for i in seg:
			var a: Vector3 = pts[Vector2i(i, j)]
			var bb: Vector3 = pts[Vector2i((i + 1) % seg, j)]
			var c: Vector3 = pts[Vector2i(i, j + 1)]
			var d: Vector3 = pts[Vector2i((i + 1) % seg, j + 1)]
			var t := rng.randf_range(0.85, 1.12)
			var cc := Color(col.r * t, col.g * t, col.b * t)
			if j > 0:
				k.add_tri(a, bb, d, center, cc)
			if j < rings - 1:
				k.add_tri(a, d, c, center, cc)
	return k.commit(props_mat)


## Touffe d'herbe : brins pliés, sombres à la base et clairs au bout.
func _grass_mesh(with_flowers: bool) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5 if with_flowers else 3
	var k := MeshKit.new()
	var base_c := Color(0.1, 0.15, 0.05)
	var tip_c := Color(0.36, 0.42, 0.17)
	var up := Vector3.UP
	var blades := 14
	for i in blades:
		var a := rng.randf() * TAU
		var off := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.4)
		var dir := Vector3(cos(a + 1.3), 0, sin(a + 1.3))
		var lean := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.08, 0.25)
		var hgt := rng.randf_range(0.3, 0.6)
		var w := 0.035
		var b0 := off - dir * w
		var b1 := off + dir * w
		var m0 := off - dir * w * 0.7 + Vector3(0, hgt * 0.55, 0) + lean * 0.4
		var m1 := off + dir * w * 0.7 + Vector3(0, hgt * 0.55, 0) + lean * 0.4
		var tip := off + Vector3(0, hgt, 0) + lean
		var mid_c := base_c.lerp(tip_c, 0.55)
		k.add_raw_tri(b0, m1, b1, up, up, up, base_c, mid_c, base_c)
		k.add_raw_tri(b0, m0, m1, up, up, up, base_c, mid_c, mid_c)
		k.add_raw_tri(m0, tip, m1, up, up, up, mid_c, tip_c, mid_c)
	if with_flowers:
		var fcols := [Color(1.0, 0.85, 0.2), Color(0.95, 0.95, 1.0), Color(0.75, 0.45, 0.95)]
		for i in 4:
			var a := rng.randf() * TAU
			var c: Vector3 = Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.05, 0.3) + Vector3(0, rng.randf_range(0.35, 0.55), 0)
			var fc: Color = fcols[rng.randi() % fcols.size()]
			var s := 0.06
			k.add_raw_tri(c + Vector3(-s, 0, -s), c + Vector3(0, 0, s), c + Vector3(s, 0, -s), up, up, up, fc, fc, fc)
	return k.commit(grass_mat)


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


func _add_instance(type: String, xf: Transform3D, color := Color(1, 1, 1), chunk := CHUNK) -> void:
	var key := Vector3i(int(floor(xf.origin.x / chunk)), int(floor(xf.origin.z / chunk)), int(chunk))
	if not _instances.has(key):
		_instances[key] = {}
	var d: Dictionary = _instances[key]
	if not d.has(type):
		d[type] = [[], []]
	d[type][0].append(xf)
	d[type][1].append(color)


func _flush_instances() -> void:
	var ranges := {"pine": 420.0, "pine2": 420.0, "leafy": 420.0, "rock": 250.0, "bush": 160.0, "snowbank": 220.0, "post": 200.0, "person": 160.0, "grass": 55.0, "flowers": 45.0}
	if quality == 0:
		for k in ranges.keys():
			ranges[k] = ranges[k] * 0.7
	elif quality == 2:
		ranges["grass"] = 75.0
		ranges["flowers"] = 60.0
	# Arbres : modèle détaillé près de la caméra, simplifié au loin
	var lod := {"pine": "pine_far", "pine2": "pine2_far", "leafy": "leafy_far"}
	var lod_dist := 90.0 if quality == 0 else 130.0
	for key in _instances.keys():
		var d: Dictionary = _instances[key]
		for type in d.keys():
			var xfs: Array = d[type][0]
			var cols: Array = d[type][1]
			if lod.has(type):
				_make_mmi(_meshes[type], xfs, cols, 0.0, lod_dist)
				_make_mmi(_meshes[lod[type]], xfs, cols, lod_dist, ranges.get(type, 300.0))
			else:
				_make_mmi(_meshes[type], xfs, cols, 0.0, ranges.get(type, 300.0))


func _make_mmi(mesh: Mesh, xfs: Array, cols: Array, r_begin: float, r_end: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
		mm.set_instance_color(i, cols[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.visibility_range_begin = r_begin
	mmi.visibility_range_end = r_end
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


## Herbe et fleurs le long de la route (pas sur la neige).
func _place_grass() -> void:
	if quality == 0 or b.surface == "snow":
		return
	var per_side := 5 if quality == 1 else 9
	var hw := b.half_width
	var volc := theme == "volcans"
	var flowers_ok := not volc and b.surface != "tarmac"
	for i in range(0, b.count):
		var p := b.pos[i]
		var r := b.rights[i]
		var f := b.dirs[i]
		for side: float in [-1.0, 1.0]:
			for t in per_side:
				var off := hw + 0.5 + pow(_rng.randf(), 1.6) * 16.0
				var q := p + r * side * off + f * _rng.randf_range(-1.0, 1.0)
				if b.road_distance(q.x, q.z) < hw + 0.35:
					continue
				var y := b.terrain_height(q.x, q.z)
				var sc := _rng.randf_range(0.7, 1.35)
				var basis := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc, sc * _rng.randf_range(0.8, 1.3), sc))
				var tint := _rng.randf_range(0.75, 1.15)
				var col := Color(tint * _rng.randf_range(0.95, 1.15), tint, tint * 0.9)
				if volc:
					col = Color(0.75 * tint, 0.68 * tint, 0.5 * tint)
				var type := "flowers" if flowers_ok and _rng.randf() < 0.12 else "grass"
				_add_instance(type, Transform3D(basis, Vector3(q.x, y - 0.06, q.z)), col, 32.0)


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
				var tint := _rng.randf_range(0.78, 1.12)
				var tc := Color(tint * _rng.randf_range(0.9, 1.1), tint, tint * _rng.randf_range(0.85, 1.05))
				_add_instance(type, Transform3D(basis, Vector3(q.x, y - 0.2, q.z)), tc)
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
