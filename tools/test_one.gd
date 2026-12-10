extends SceneTree
func _init():
	var rally = RallyData.RALLIES[0]
	var st = rally["stages"][0]
	var b := StageBuilder.new()
	b.stage = st; b.difficulty = rally["difficulty"]; b.surface = st["surface"]; b._rng.seed = int(st["seed"])
	var t := Time.get_ticks_msec()
	b._generate_2d(float(st["length"])); print("gen2d ", Time.get_ticks_msec()-t, "ms pts=", b._p2.size()); t = Time.get_ticks_msec()
	b._build_samples(); b._build_elevation(); b._build_ice(false); b._build_notes(); print("samples/elev/notes ", Time.get_ticks_msec()-t); t = Time.get_ticks_msec()
	b._build_terrain_fields(); print("fields ", Time.get_ticks_msec()-t, " fine ", b.fine_w, "x", b.fine_h); t = Time.get_ticks_msec()
	b._build_speed_profile(); print("profile ", Time.get_ticks_msec()-t); t = Time.get_ticks_msec()
	var w := StageWorld.new(); root.add_child(w)
	w.b = b; w.noise_tex = NoiseTexture2D.new(); w.props_mat = MeshKit.vertex_color_material(); w.obstacles = StaticBody3D.new(); w.add_child(w.obstacles)
	w._build_road(); print("road ", Time.get_ticks_msec()-t); t = Time.get_ticks_msec()
	w._build_terrain(); print("terrain ", Time.get_ticks_msec()-t); t = Time.get_ticks_msec()
	w._make_prop_meshes(); w._place_trees(); print("trees ", Time.get_ticks_msec()-t); t = Time.get_ticks_msec()
	w._place_roadside(); w._place_landmarks(); w._flush_instances(); w._build_far_mountains(); print("rest ", Time.get_ticks_msec()-t)
	quit()
