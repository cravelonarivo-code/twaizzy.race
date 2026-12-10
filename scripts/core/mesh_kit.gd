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
