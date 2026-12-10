class_name StageBuilder
extends RefCounted
## Génère une spéciale de façon déterministe à partir d'une graine :
## tracé (lignes droites + virages), relief, plaques de verglas, notes du copilote,
## champs de hauteur du terrain et profil de vitesse de référence.

const STEP := 2.0
## Rayon des virages selon la cotation (1 = épingle, 6 = très rapide)
const RADII := [0.0, 12.0, 21.0, 33.0, 50.0, 78.0, 120.0]
const HEADING_LIMIT := 1.75
const MIN_SEP := 38.0
const HASH_CELL := 40.0
const START_S := 30.0
const SPAWN_S := 22.0
const FINISH_RUNOUT := 110.0

const FINE_CELL := 4.0
const FINE_R := 22.0
const COARSE_CELL := 32.0
const COARSE_R := 230.0
const BIG := 1.0e9

var stage: Dictionary
var surface := "gravel"
var half_width := 3.5
var difficulty := 0.3

# Échantillons du tracé (un tous les STEP mètres)
var pos := PackedVector3Array()
var dirs := PackedVector3Array()
var rights := PackedVector3Array()
var curv := PackedFloat32Array()
var ice := PackedFloat32Array()
var count := 0
var length := 0.0
var finish_s := 0.0
var split_s: Array = [0.0, 0.0]
var notes: Array = []
var speed_profile := PackedFloat32Array()
var bumps: Array = []
var ice_zones: Array = []

# Génération 2D
var _p2 := PackedVector2Array()
var _h := PackedFloat32Array()
var _k := PackedFloat32Array()
var _hash := {}
var _turns: Array = []
var _straights: Array = []
var _rng := RandomNumberGenerator.new()

# Terrain
var origin := Vector2.ZERO
var fine_w := 0
var fine_h := 0
var fine_dist := PackedFloat32Array()
var fine_rh := PackedFloat32Array()
var coarse_w := 0
var coarse_h := 0
var coarse_dist := PackedFloat32Array()
var coarse_rh := PackedFloat32Array()
var hills := FastNoiseLite.new()
var detail := FastNoiseLite.new()
var hill_amp := 14.0
var bbox_min := Vector2.ZERO
var bbox_max := Vector2.ZERO


func build(p_stage: Dictionary, p_difficulty: float) -> void:
	stage = p_stage
	difficulty = p_difficulty
	surface = String(stage["surface"])
	half_width = 3.9 if surface == "tarmac" else 3.6
	_rng.seed = int(stage["seed"])
	_generate_2d(float(stage["length"]))
	_build_samples()
	_build_elevation()
	_build_ice(bool(stage.get("ice", false)))
	_build_notes()
	_build_terrain_fields()
	_build_speed_profile()


# ---------------------------------------------------------------- tracé 2D

func _cur_s() -> float:
	return float(_p2.size() - 1) * STEP


func _generate_2d(target: float) -> void:
	_p2 = PackedVector2Array([Vector2.ZERO])
	_h = PackedFloat32Array([0.0])
	_k = PackedFloat32Array([0.0])
	_hash.clear()
	_turns.clear()
	_straights.clear()
	_hash_add(0)
	_commit_straight_only(80.0)
	var stack: Array = []  # états avant chaque bloc, pour revenir en arrière
	var guard := 0
	var fails := 0
	while _cur_s() < target - 180.0 and guard < 600:
		guard += 1
		var ok := false
		for attempt in 16:
			var plan := _random_plan(attempt)
			var state := [_p2.size(), _turns.size(), _straights.size()]
			if _try_plan(plan):
				stack.append(state)
				ok = true
				break
		if not ok:
			fails += 1
			# Retour en arrière de 2 blocs
			for b in 2:
				if stack.size() > 1:
					var st: Array = stack.pop_back()
					_truncate(int(st[0]), int(st[1]), int(st[2]))
			if fails > 40:
				break
	# Ligne droite finale (arrivée + zone de freinage)
	_commit_straight_only(60.0 + FINISH_RUNOUT)


func _truncate(n: int, nt: int, ns: int) -> void:
	_p2.resize(n)
	_h.resize(n)
	_k.resize(n)
	_turns.resize(nt)
	_straights.resize(ns)
	_hash.clear()
	for i in range(0, n, 4):
		_hash_add(i)


func _hash_key(p: Vector2) -> Vector2i:
	return Vector2i(int(floor(p.x / HASH_CELL)), int(floor(p.y / HASH_CELL)))


func _hash_add(i: int) -> void:
	var k := _hash_key(_p2[i])
	if not _hash.has(k):
		_hash[k] = PackedInt32Array()
	var arr: PackedInt32Array = _hash[k]
	arr.append(i)
	_hash[k] = arr


func _conflict(p: Vector2, max_index: int) -> bool:
	var k := _hash_key(p)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var kk := Vector2i(k.x + dx, k.y + dz)
			if not _hash.has(kk):
				continue
			var arr: PackedInt32Array = _hash[kk]
			for idx in arr:
				if idx < max_index and _p2[idx].distance_to(p) < MIN_SEP:
					return true
	return false


func _pick_severity() -> int:
	var d := difficulty
	var w := [0.0, 0.05 + 0.07 * d, 0.11 + 0.07 * d, 0.2 + 0.03 * d, 0.25, 0.22 - 0.08 * d, 0.17 - 0.09 * d]
	var total := 0.0
	for x in w:
		total += x
	var r := _rng.randf() * total
	for i in range(1, 7):
		r -= w[i]
		if r <= 0.0:
			return i
	return 4


func _random_plan(attempt: int) -> Dictionary:
	var h: float = _h[_h.size() - 1]
	var straight: float
	var r := _rng.randf()
	if r < 0.24:
		straight = _rng.randf_range(4.0, 22.0)
	elif r < 0.76:
		straight = _rng.randf_range(26.0, 90.0)
	else:
		straight = _rng.randf_range(90.0, 170.0)
	var sev := _pick_severity()
	if attempt > 8:
		sev = _rng.randi_range(3, 5)
		straight = _rng.randf_range(10.0, 50.0)
	var hairpin := false
	if sev == 1:
		if absf(h) > 0.9 and _rng.randf() < 0.8:
			hairpin = true
		else:
			sev = 2
	var reduce_dir := 1 if h > 0.0 else -1
	var dir := reduce_dir
	var angle := 0.0
	if hairpin:
		angle = _rng.randf_range(2.5, minf(3.1, absf(h) + HEADING_LIMIT - 0.05))
	else:
		match sev:
			2, 3:
				angle = _rng.randf_range(0.6, 1.9)
			4:
				angle = _rng.randf_range(0.45, 1.6)
			_:
				angle = _rng.randf_range(0.3, 1.1)
		var p_reduce := 0.5 + 0.4 * absf(h) / HEADING_LIMIT
		if attempt > 8:
			p_reduce = 0.9
		dir = reduce_dir if _rng.randf() < p_reduce else -reduce_dir
		if absf(h - dir * angle) > HEADING_LIMIT:
			dir = -dir
		if absf(h - dir * angle) > HEADING_LIMIT:
			dir = reduce_dir
			angle = minf(angle, HEADING_LIMIT + absf(h) - 0.05)
	var tight := false
	var opens := false
	var arcs: Array = []
	var r0: float = RADII[sev] * _rng.randf_range(0.92, 1.12)
	if not hairpin and sev >= 2:
		var rr := _rng.randf()
		if rr < 0.15:
			tight = true
		elif rr < 0.25 and sev < 6:
			opens = true
	if tight:
		var r1: float = RADII[maxi(sev - 1, 1)]
		arcs = [[r0, angle * 0.5], [r1, angle * 0.5]]
	elif opens:
		var r2: float = RADII[mini(sev + 1, 6)]
		arcs = [[r0, angle * 0.5], [r2, angle * 0.5]]
	else:
		arcs = [[r0, angle]]
	return {
		"straight": straight, "arcs": arcs, "dir": dir, "sev": sev, "hairpin": hairpin,
		"tight": tight, "opens": opens, "long": angle > 1.75 and not hairpin,
	}


func _try_plan(plan: Dictionary) -> bool:
	var start_n := _p2.size()
	var p: Vector2 = _p2[start_n - 1]
	var h: float = _h[start_n - 1]
	var np := PackedVector2Array()
	var nh := PackedFloat32Array()
	var nk := PackedFloat32Array()
	var n_st := int(round(float(plan["straight"]) / STEP))
	for i in n_st:
		p += Vector2(sin(h), cos(h)) * STEP
		np.append(p)
		nh.append(h)
		nk.append(0.0)
	var dir: int = plan["dir"]
	for arc in plan["arcs"]:
		var rad: float = arc[0]
		var ang: float = arc[1]
		var n := maxi(1, int(round(ang * rad / STEP)))
		var dh := STEP / rad
		for i in n:
			var hm := h - dir * dh * 0.5
			p += Vector2(sin(hm), cos(hm)) * STEP
			h -= dir * dh
			np.append(p)
			nh.append(h)
			nk.append(dir / rad)
	if absf(h) > HEADING_LIMIT + 0.15:
		return false
	var max_index := start_n - 1 - int(50.0 / STEP)
	for j in range(0, np.size(), 2):
		if _conflict(np[j], max_index):
			return false
	# Validation
	var s_start := float(start_n - 1) * STEP
	var s_turn := s_start + n_st * STEP
	_p2.append_array(np)
	_h.append_array(nh)
	_k.append_array(nk)
	for i in range(start_n, _p2.size()):
		if i % 4 == 0:
			_hash_add(i)
	_straights.append([s_start, s_turn])
	_turns.append({
		"s0": s_turn, "s1": _cur_s(), "dir": dir, "sev": plan["sev"], "hairpin": plan["hairpin"],
		"tight": plan["tight"], "opens": plan["opens"], "long": plan["long"],
	})
	return true


func _commit_straight_only(length_m: float) -> void:
	var start_n := _p2.size()
	var p: Vector2 = _p2[start_n - 1]
	var h: float = _h[start_n - 1]
	var s0 := _cur_s()
	for i in int(round(length_m / STEP)):
		p += Vector2(sin(h), cos(h)) * STEP
		_p2.append(p)
		_h.append(h)
		_k.append(0.0)
		if (_p2.size() - 1) % 4 == 0:
			_hash_add(_p2.size() - 1)
	_straights.append([s0, _cur_s()])


# ---------------------------------------------------------------- échantillons 3D

func _build_samples() -> void:
	count = _p2.size()
	length = float(count - 1) * STEP
	finish_s = length - FINISH_RUNOUT
	split_s = [finish_s * 0.36, finish_s * 0.70]
	pos.resize(count)
	dirs.resize(count)
	rights.resize(count)
	curv.resize(count)
	ice.resize(count)
	for i in count:
		var h: float = _h[i]
		pos[i] = Vector3(_p2[i].x, 0.0, _p2[i].y)
		dirs[i] = Vector3(sin(h), 0.0, cos(h))
		rights[i] = Vector3(-cos(h), 0.0, sin(h))
		ice[i] = 0.0
	# Courbure lissée
	for i in count:
		var acc := 0.0
		var n := 0
		for j in range(maxi(0, i - 2), mini(count, i + 3)):
			acc += _k[j]
			n += 1
		curv[i] = acc / n


func _build_elevation() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = int(stage["seed"]) * 7 + 3
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 1.0 / 430.0
	noise.fractal_octaves = 2
	var amp := 30.0
	var grade := 0.085
	match surface:
		"tarmac":
			amp = 48.0
			grade = 0.10
		"snow":
			amp = 26.0
			grade = 0.075
	var y := PackedFloat32Array()
	y.resize(count)
	for i in count:
		y[i] = noise.get_noise_1d(i * STEP) * amp
	# Limite de pente (aller-retour)
	var dmax := grade * STEP
	for i in range(1, count):
		y[i] = clampf(y[i], y[i - 1] - dmax, y[i - 1] + dmax)
	for i in range(count - 2, -1, -1):
		y[i] = clampf(y[i], y[i + 1] - dmax, y[i + 1] + dmax)
	# Lissage
	for pass_i in 3:
		var y2 := y.duplicate()
		for i in count:
			var acc := 0.0
			var n := 0
			for j in range(maxi(0, i - 5), mini(count, i + 6)):
				acc += y[j]
				n += 1
			y2[i] = acc / n
		y = y2
	# Départ et arrivée à plat
	var flat_start := int(60.0 / STEP)
	for i in flat_start:
		y[i] = y[flat_start]
	var fin_i := int(finish_s / STEP) - 10
	for i in range(fin_i, count):
		y[i] = lerpf(y[fin_i], y[fin_i], 0.0)
	# Bosses et sauts sur les lignes droites assez longues
	bumps.clear()
	for st in _straights:
		var s0: float = st[0]
		var s1: float = st[1]
		if s1 - s0 < 80.0 or s0 < 120.0 or s1 > finish_s - 60.0:
			continue
		if _rng.randf() > 0.45:
			continue
		var c := (s0 + s1) * 0.5
		var height := _rng.randf_range(0.8, 1.9)
		var sigma := _rng.randf_range(6.0, 8.5)
		bumps.append({"s": c, "height": height, "sigma": sigma})
		var i0 := maxi(0, int((c - sigma * 3.5) / STEP))
		var i1 := mini(count - 1, int((c + sigma * 3.5) / STEP))
		for i in range(i0, i1 + 1):
			var ds := i * STEP - c
			y[i] += height * exp(-(ds * ds) / (2.0 * sigma * sigma))
	for i in count:
		pos[i].y = y[i]


func _build_ice(enabled: bool) -> void:
	ice_zones.clear()
	if not enabled:
		return
	var n := _rng.randi_range(3, 5)
	var span := finish_s - 500.0
	for z in n:
		var s0 := 300.0 + span * (float(z) + _rng.randf_range(0.1, 0.6)) / n
		var zlen := _rng.randf_range(50.0, 120.0)
		ice_zones.append([s0, s0 + zlen])
		for i in count:
			var s := i * STEP
			var f := clampf(minf(s - s0, s0 + zlen - s) / 10.0, 0.0, 1.0)
			ice[i] = maxf(ice[i], f)


# ---------------------------------------------------------------- notes du copilote

func _build_notes() -> void:
	notes.clear()
	for t in _turns:
		var n: Dictionary = t.duplicate()
		n["kind"] = "turn"
		n["s"] = t["s0"]
		n["end"] = t["s1"]
		notes.append(n)
	for b in bumps:
		var c: float = b["s"]
		notes.append({"kind": "jump" if float(b["height"]) > 1.3 else "crest", "s": c - 18.0, "end": c + 10.0})
	for z in ice_zones:
		notes.append({"kind": "ice", "s": z[0], "end": z[0]})
	notes.append({"kind": "finish", "s": finish_s, "end": finish_s})
	notes.sort_custom(func(a, b): return float(a["s"]) < float(b["s"]))
	for i in notes.size():
		var nd: Dictionary = notes[i]
		if i < notes.size() - 1:
			nd["gap"] = float(notes[i + 1]["s"]) - float(nd["end"])
		else:
			nd["gap"] = 999.0


# ---------------------------------------------------------------- champs du terrain

func _build_terrain_fields() -> void:
	hills.seed = int(stage["seed"]) * 13 + 1
	hills.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	hills.frequency = 1.0 / 190.0
	hills.fractal_octaves = 3
	detail.seed = int(stage["seed"]) * 17 + 5
	detail.noise_type = FastNoiseLite.TYPE_SIMPLEX
	detail.frequency = 1.0 / 22.0
	match surface:
		"tarmac":
			hill_amp = 22.0
		"snow":
			hill_amp = 12.0
		_:
			hill_amp = 14.0
	var mn := Vector2(BIG, BIG)
	var mx := Vector2(-BIG, -BIG)
	for p in pos:
		mn.x = minf(mn.x, p.x)
		mn.y = minf(mn.y, p.z)
		mx.x = maxf(mx.x, p.x)
		mx.y = maxf(mx.y, p.z)
	var margin := 260.0
	origin = Vector2(floor((mn.x - margin) / 128.0) * 128.0, floor((mn.y - margin) / 128.0) * 128.0)
	var size := (mx + Vector2(margin, margin)) - origin
	bbox_min = origin
	bbox_max = mx + Vector2(margin, margin)
	fine_w = int(ceil(size.x / FINE_CELL)) + 2
	fine_h = int(ceil(size.y / FINE_CELL)) + 2
	fine_dist = PackedFloat32Array()
	fine_dist.resize(fine_w * fine_h)
	fine_dist.fill(BIG)
	fine_rh = PackedFloat32Array()
	fine_rh.resize(fine_w * fine_h)
	coarse_w = int(ceil(size.x / COARSE_CELL)) + 2
	coarse_h = int(ceil(size.y / COARSE_CELL)) + 2
	coarse_dist = PackedFloat32Array()
	coarse_dist.resize(coarse_w * coarse_h)
	coarse_dist.fill(BIG)
	coarse_rh = PackedFloat32Array()
	coarse_rh.resize(coarse_w * coarse_h)

	# Champ fin : distance exacte aux segments du tracé
	var rc := int(ceil(FINE_R / FINE_CELL))
	for i in range(0, count - 1, 2):
		var a := pos[i]
		var b := pos[mini(i + 2, count - 1)]
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var ab2 := maxf(ab.length_squared(), 0.0001)
		var cx := int(round((a.x - origin.x) / FINE_CELL))
		var cz := int(round((a.z - origin.y) / FINE_CELL))
		for iz in range(maxi(0, cz - rc), mini(fine_h, cz + rc + 2)):
			var wz := origin.y + iz * FINE_CELL
			for ix in range(maxi(0, cx - rc), mini(fine_w, cx + rc + 2)):
				var wx := origin.x + ix * FINE_CELL
				var t := clampf(((wx - a.x) * ab.x + (wz - a.z) * ab.y) / ab2, 0.0, 1.0)
				var px := a.x + ab.x * t
				var pz := a.z + ab.y * t
				var d := sqrt((wx - px) * (wx - px) + (wz - pz) * (wz - pz))
				var idx := iz * fine_w + ix
				if d < fine_dist[idx]:
					fine_dist[idx] = d
					fine_rh[idx] = lerpf(a.y, b.y, t)
	# Champ grossier
	var rcc := int(ceil(COARSE_R / COARSE_CELL))
	for i in range(0, count, 4):
		var a := pos[i]
		var cx := int(round((a.x - origin.x) / COARSE_CELL))
		var cz := int(round((a.z - origin.y) / COARSE_CELL))
		for iz in range(maxi(0, cz - rcc), mini(coarse_h, cz + rcc + 1)):
			var wz := origin.y + iz * COARSE_CELL
			for ix in range(maxi(0, cx - rcc), mini(coarse_w, cx + rcc + 1)):
				var wx := origin.x + ix * COARSE_CELL
				var d := Vector2(wx - a.x, wz - a.z).length()
				var idx := iz * coarse_w + ix
				if d < coarse_dist[idx]:
					coarse_dist[idx] = d
					coarse_rh[idx] = a.y
	# Remplit les trous éventuels du champ grossier
	var avg := 0.0
	for p in pos:
		avg += p.y
	avg /= maxf(1.0, float(count))
	for idx in coarse_dist.size():
		if coarse_dist[idx] >= BIG:
			coarse_dist[idx] = COARSE_R + 50.0
			coarse_rh[idx] = avg


func _coarse_at(x: float, z: float) -> Vector2:
	var fx := clampf((x - origin.x) / COARSE_CELL, 0.0, coarse_w - 1.001)
	var fz := clampf((z - origin.y) / COARSE_CELL, 0.0, coarse_h - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var i00 := iz * coarse_w + ix
	var i10 := i00 + 1
	var i01 := i00 + coarse_w
	var i11 := i01 + 1
	var d := lerpf(lerpf(coarse_dist[i00], coarse_dist[i10], tx), lerpf(coarse_dist[i01], coarse_dist[i11], tx), tz)
	var h := lerpf(lerpf(coarse_rh[i00], coarse_rh[i10], tx), lerpf(coarse_rh[i01], coarse_rh[i11], tx), tz)
	return Vector2(d, h)


## Hauteur du terrain à un nœud de la grille fine.
func node_height(ix: int, iz: int) -> float:
	ix = clampi(ix, 0, fine_w - 1)
	iz = clampi(iz, 0, fine_h - 1)
	var x := origin.x + ix * FINE_CELL
	var z := origin.y + iz * FINE_CELL
	var c := _coarse_at(x, z)
	var idx := iz * fine_w + ix
	var df := fine_dist[idx]
	var d: float
	var road_h: float
	var base: float
	if df < FINE_R:
		d = df
		road_h = fine_rh[idx]
		base = lerpf(road_h, c.y, smoothstep(8.0, FINE_R, d))
	else:
		d = maxf(c.x, FINE_R)
		road_h = c.y
		base = c.y
	var hw := half_width
	var natural := base
	natural += hills.get_noise_2d(x, z) * hill_amp * clampf((d - 8.0) / 60.0, 0.0, 1.0)
	natural += detail.get_noise_2d(x, z) * 0.9 * clampf((d - 6.0) / 18.0, 0.0, 1.0)
	natural += maxf(d - 12.0, 0.0) * 0.04
	return lerpf(road_h - 0.16, natural, smoothstep(hw + 1.0, hw + 13.0, d))


## Hauteur du terrain en un point quelconque (interpolation bilinéaire).
func terrain_height(x: float, z: float) -> float:
	var fx := (x - origin.x) / FINE_CELL
	var fz := (z - origin.y) / FINE_CELL
	var ix := int(floor(fx))
	var iz := int(floor(fz))
	var tx := fx - ix
	var tz := fz - iz
	var h00 := node_height(ix, iz)
	var h10 := node_height(ix + 1, iz)
	var h01 := node_height(ix, iz + 1)
	var h11 := node_height(ix + 1, iz + 1)
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)


## Distance approximative à la route (tous tronçons confondus).
func road_distance(x: float, z: float) -> float:
	var ix := int(round((x - origin.x) / FINE_CELL))
	var iz := int(round((z - origin.y) / FINE_CELL))
	if ix >= 0 and iz >= 0 and ix < fine_w and iz < fine_h:
		var df := fine_dist[iz * fine_w + ix]
		if df < FINE_R:
			return df
	return maxf(_coarse_at(x, z).x, FINE_R)


# ---------------------------------------------------------------- utilitaires

func index_at_s(s: float) -> int:
	return clampi(int(round(s / STEP)), 0, count - 1)


## Index de l'échantillon le plus proche, recherche locale autour de "hint".
func nearest_index(p: Vector3, hint: int) -> int:
	if hint < 0:
		var best := 0
		var bd := BIG
		for i in range(0, count, 4):
			var d := Vector2(pos[i].x - p.x, pos[i].z - p.z).length_squared()
			if d < bd:
				bd = d
				best = i
		hint = best
	var best_i := hint
	var best_d := BIG
	for i in range(maxi(0, hint - 30), mini(count, hint + 31)):
		var d := Vector2(pos[i].x - p.x, pos[i].z - p.z).length_squared()
		if d < best_d:
			best_d = d
			best_i = i
	return best_i


func surface_grip(wet: bool) -> float:
	match surface:
		"tarmac":
			return 0.80 if wet else 1.0
		"snow":
			return 0.56
	return 0.72 if wet else 0.80


func _build_speed_profile() -> void:
	var mu := surface_grip(String(stage["weather"]) == "rain")
	speed_profile.resize(count)
	for i in count:
		var k := 0.0
		for j in range(maxi(0, i - 4), mini(count, i + 5)):
			k = maxf(k, absf(curv[j]))
		var m := mu * lerpf(1.0, 0.45, ice[i])
		var v := 52.0
		if k > 0.0001:
			var r := 1.0 / k + 3.0
			v = minf(v, sqrt(m * 9.81 * r))
		speed_profile[i] = v
	# Accélération (avant) et freinage (arrière)
	var spawn_i := index_at_s(SPAWN_S)
	speed_profile[spawn_i] = 0.0
	for i in range(spawn_i + 1, count):
		var v0: float = speed_profile[i - 1]
		var a := maxf(1.0, 6.5 * (1.0 - v0 / 58.0)) * minf(mu * 1.1, 1.0)
		speed_profile[i] = minf(speed_profile[i], sqrt(v0 * v0 + 2.0 * a * STEP))
	for i in range(count - 2, -1, -1):
		var v1: float = speed_profile[i + 1]
		var b := 7.0 * mu
		speed_profile[i] = minf(speed_profile[i], sqrt(v1 * v1 + 2.0 * b * STEP))


## Temps de référence (profil de vitesse idéal) entre deux abscisses.
func reference_time(s_from: float, s_to: float) -> float:
	var t := 0.0
	for i in range(index_at_s(s_from), index_at_s(s_to)):
		var v := maxf(1.0, (speed_profile[i] + speed_profile[i + 1]) * 0.5)
		t += STEP / v
	return t
