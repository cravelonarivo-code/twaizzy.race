class_name MeshKit
extends RefCounted
## Petit assembleur de maillages low-poly avec couleurs par sommet.

var verts := PackedVector3Array()
var norms := PackedVector3Array()
var cols := PackedColorArray()
var idx := PackedInt32Array()


func add_primitive(prim: PrimitiveMesh, xf: Transform3D, color: Color) -> void:
	var arr := prim.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var ind: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var base := verts.size()
	var nb := xf.basis.inverse().transposed()
	for i in v.size():
		verts.append(xf * v[i])
		norms.append((nb * n[i]).normalized())
		cols.append(color)
	for i in ind:
		idx.append(base + i)


## Quadrilatère a-b-c-d (dans l'ordre du contour), orienté vers l'extérieur de "center".
func add_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, center: Vector3, color: Color) -> void:
	var n := (c - a).cross(b - a)
	var fc := (a + b + c + d) * 0.25
	if n.dot(fc - center) < 0.0:
		var t := b
		b = d
		d = t
		n = -n
	n = n.normalized()
	var base := verts.size()
	for p in [a, b, c, d]:
		verts.append(p)
		norms.append(n)
		cols.append(color)
	idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])


func add_tri(a: Vector3, b: Vector3, c: Vector3, center: Vector3, color: Color) -> void:
	var n := (c - a).cross(b - a)
	var fc := (a + b + c) / 3.0
	if n.dot(fc - center) < 0.0:
		var t := b
		b = c
		c = t
		n = -n
	n = n.normalized()
	var base := verts.size()
	for p in [a, b, c]:
		verts.append(p)
		norms.append(n)
		cols.append(color)
	idx.append_array([base, base + 1, base + 2])


## Boîte biseautée : base (y0, demi-largeur w0, z de za0 à zb0), sommet (y1, w1, za1..zb1).
## Triangle avec normales et couleurs par sommet, sans réorientation
## (face visible quand (c-a)x(b-a) va dans le sens des normales).
func add_raw_tri(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	var base := verts.size()
	verts.append_array([a, b, c])
	norms.append_array([na, nb, nc])
	cols.append_array([ca, cb, cc])
	idx.append_array([base, base + 1, base + 2])


## Sapin stylisé : étages en étoile qui retombent (far = version simplifiée pour le lointain).
func add_pine(xf: Transform3D, snowy := false, far := false) -> void:
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.12
	trunk.bottom_radius = 0.2
	trunk.height = 1.6
	trunk.radial_segments = 5 if far else 6
	trunk.rings = 1
	add_primitive(trunk, xf * Transform3D(Basis(), Vector3(0, 0.8, 0)), Color(0.30, 0.21, 0.14))
	var layers := 2 if far else 5
	for i in layers:
		var f := float(i) / float(layers - 1)
		var y0 := lerpf(0.9, 4.6, f)
		var h := lerpf(2.4, 1.6, f) if not far else lerpf(3.6, 2.6, f)
		var r := lerpf(1.95, 0.75, f)
		var c := Color(0.08, 0.21, 0.11).lerp(Color(0.15, 0.31, 0.15), f)
		if snowy:
			c = c.lerp(Color(0.88, 0.92, 0.96), 0.35 + 0.55 * f)
		add_star_cone(xf, y0, h, r, 4 if far else 6, c, Color(0.05, 0.12, 0.07), f * 1.7)


func add_star_cone(xf: Transform3D, y0: float, h: float, r: float, pts: int, col: Color, under: Color, rot: float) -> void:
	var apex := xf * Vector3(0, y0 + h, 0)
	var n := pts * 2
	var ring: Array[Vector3] = []
	for i in n:
		var a := rot + TAU * float(i) / float(n)
		var tip := i % 2 == 0
		var rr := r if tip else r * 0.6
		var yy := y0 - (0.18 * r if tip else 0.0)
		ring.append(xf * Vector3(cos(a) * rr, yy, sin(a) * rr))
	var inside := xf * Vector3(0, y0 + h * 0.25, 0)
	var hub := xf * Vector3(0, y0 + h * 0.18, 0)
	var above := xf * Vector3(0, y0 + h * 2.0, 0)
	for i in n:
		var p0 := ring[i]
		var p1 := ring[(i + 1) % n]
		var shade := 0.92 if i % 2 == 0 else 1.08
		add_tri(p0, p1, apex, inside, Color(col.r * shade, col.g * shade, col.b * shade))
		add_tri(p0, p1, hub, above, under)


func add_tapered(y0: float, w0: float, za0: float, zb0: float, y1: float, w1: float, za1: float, zb1: float, color: Color, offset := Vector3.ZERO) -> void:
	var p := [
		Vector3(-w0, y0, za0), Vector3(w0, y0, za0), Vector3(w0, y0, zb0), Vector3(-w0, y0, zb0),
		Vector3(-w1, y1, za1), Vector3(w1, y1, za1), Vector3(w1, y1, zb1), Vector3(-w1, y1, zb1),
	]
	for i in p.size():
		p[i] += offset
	var c: Vector3 = Vector3(0, (y0 + y1) * 0.5, (za0 + zb0 + za1 + zb1) * 0.25) + offset
	add_quad(p[0], p[1], p[2], p[3], c, color)
	add_quad(p[4], p[5], p[6], p[7], c, color)
	add_quad(p[0], p[1], p[5], p[4], c, color)
	add_quad(p[1], p[2], p[6], p[5], c, color)
	add_quad(p[2], p[3], p[7], p[6], c, color)
	add_quad(p[3], p[0], p[4], p[7], c, color)


func add_box(center: Vector3, size: Vector3, color: Color) -> void:
	var h := size * 0.5
	add_tapered(-h.y, h.x, -h.z, h.z, h.y, h.x, -h.z, h.z, color, center)


func commit(material: Material = null) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if material:
		m.surface_set_material(0, material)
	return m


static func vertex_color_material(roughness := 0.85) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = roughness
	return mat


static func emissive_material(color: Color, energy := 2.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	return mat
