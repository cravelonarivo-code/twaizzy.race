class_name Weather
extends Node3D
## Ciel, lumière, brouillard, pluie et neige selon l'heure et la météo de la spéciale.

var env: Environment
var sun: DirectionalLight3D
var particles: CPUParticles3D
var is_night := false
var is_dark := false


func setup(stage: Dictionary, camera: Camera3D, quality: int) -> void:
	var time := String(stage["time"])
	var weather := String(stage["weather"])
	is_night = time == "night"
	is_dark = time != "day" or weather == "rain"
	var sky_top := Color(0.16, 0.38, 0.80)
	var horizon := Color(0.62, 0.75, 0.90)
	var sun_color := Color(1.0, 0.95, 0.86)
	var sun_energy := 1.75
	var sun_elev := 42.0
	var ambient := 0.55
	var clouds := 0.36
	var cloud_light := Color(1.0, 1.0, 1.0)
	var cloud_dark := Color(0.64, 0.69, 0.78)
	var sun_glow := 0.35
	var sun_disc := 1.0
	match time:
		"dusk":
			sky_top = Color(0.14, 0.17, 0.40)
			horizon = Color(0.98, 0.56, 0.32)
			sun_color = Color(1.0, 0.62, 0.36)
			sun_energy = 1.5
			sun_elev = 9.0
			ambient = 0.55
			clouds = 0.48
			cloud_light = Color(1.0, 0.72, 0.52)
			cloud_dark = Color(0.36, 0.30, 0.42)
			sun_glow = 0.9
		"night":
			sky_top = Color(0.008, 0.012, 0.035)
			horizon = Color(0.035, 0.045, 0.085)
			sun_color = Color(0.55, 0.65, 1.0)
			sun_energy = 0.14
			sun_elev = 40.0
			ambient = 0.4
			clouds = 0.3
			cloud_light = Color(0.07, 0.08, 0.12)
			cloud_dark = Color(0.025, 0.03, 0.05)
			sun_glow = 0.05
	var fog_begin := 90.0
	var fog_end := 560.0
	match weather:
		"cloudy":
			if time == "day":
				sky_top = Color(0.42, 0.48, 0.57)
				horizon = Color(0.70, 0.73, 0.78)
				cloud_light = Color(0.86, 0.88, 0.92)
				cloud_dark = Color(0.48, 0.51, 0.57)
			sun_energy *= 0.55
			ambient *= 1.25
			clouds = 0.78
			sun_disc = 0.0
			fog_begin = 70.0
			fog_end = 430.0
		"rain":
			if time == "day":
				sky_top = Color(0.30, 0.33, 0.39)
				horizon = Color(0.52, 0.55, 0.60)
				cloud_light = Color(0.55, 0.57, 0.62)
				cloud_dark = Color(0.28, 0.30, 0.34)
			sun_energy *= 0.4
			ambient *= 1.2
			clouds = 0.95
			sun_disc = 0.0
			sun_glow *= 0.2
			fog_begin = 35.0
			fog_end = 260.0
		"fog":
			if time == "day":
				sky_top = Color(0.62, 0.65, 0.69)
				horizon = Color(0.74, 0.75, 0.78)
				cloud_light = Color(0.8, 0.82, 0.85)
				cloud_dark = Color(0.6, 0.62, 0.66)
			sun_energy *= 0.4
			ambient *= 1.2
			clouds = 0.9
			sun_disc = 0.0
			fog_begin = 6.0
			fog_end = 115.0
		"snow":
			if time == "day":
				sky_top = Color(0.58, 0.62, 0.69)
				horizon = Color(0.78, 0.81, 0.86)
				cloud_light = Color(0.88, 0.9, 0.94)
				cloud_dark = Color(0.6, 0.63, 0.69)
			sun_energy *= 0.5
			ambient *= 0.95
			clouds = 0.9
			sun_disc = 0.0
			fog_begin = 25.0
			fog_end = 210.0
	if is_night:
		fog_begin = minf(fog_begin, 40.0)
		fog_end = minf(fog_end, 320.0)
	# Ciel
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	sky_mat.set_shader_parameter("top_color", sky_top)
	sky_mat.set_shader_parameter("horizon_color", horizon)
	sky_mat.set_shader_parameter("ground_color", horizon.darkened(0.45))
	sky_mat.set_shader_parameter("sun_tint", sun_color)
	sky_mat.set_shader_parameter("sun_glow", sun_glow)
	sky_mat.set_shader_parameter("sun_disc", sun_disc)
	sky_mat.set_shader_parameter("cloud_cover", clouds)
	sky_mat.set_shader_parameter("cloud_light", cloud_light)
	sky_mat.set_shader_parameter("cloud_dark", cloud_dark)
	sky_mat.set_shader_parameter("stars", 1.0 if is_night and weather != "rain" else 0.0)
	sky_mat.set_shader_parameter("moon", 1.0 if is_night else 0.0)
	sky_mat.set_shader_parameter("noise_tex", TexKit.noise())
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = ambient
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	if is_night:
		# L'ACES écrase les basses lumières : la nuit garde un rendu « film » plus lisible
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		env.tonemap_exposure = 1.4
	else:
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_exposure = 0.95
		env.tonemap_white = 6.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.03
	env.adjustment_contrast = 1.06
	if quality >= 2:
		env.glow_enabled = true
		env.glow_intensity = 0.35
		env.glow_strength = 0.9
		env.glow_bloom = 0.04
		env.glow_hdr_threshold = 1.1
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = horizon
	env.fog_depth_begin = fog_begin
	env.fog_depth_end = fog_end
	env.fog_depth_curve = 1.4
	env.fog_density = 1.0
	env.fog_sky_affect = 0.2
	env.fog_sun_scatter = 0.25 if time == "dusk" else 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	# Soleil / lune
	sun = DirectionalLight3D.new()
	sun.light_color = sun_color
	sun.light_energy = sun_energy
	sun.rotation_degrees = Vector3(-sun_elev, -35.0, 0.0)
	sun.shadow_enabled = quality > 0 and not is_night
	sun.shadow_blur = 1.5
	sun.shadow_bias = 0.04
	sun.directional_shadow_max_distance = 55.0 if quality < 2 else 80.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)
	# Précipitations attachées à la caméra
	if weather == "rain" or weather == "snow":
		particles = CPUParticles3D.new()
		var rain := weather == "rain"
		particles.amount = [300, 500, 800][clampi(quality, 0, 2)] if rain else [350, 550, 850][clampi(quality, 0, 2)]
		particles.lifetime = 0.9 if rain else 3.2
		particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		particles.emission_box_extents = Vector3(16, 1, 20)
		particles.position = Vector3(0, 9, -10)
		particles.local_coords = false
		particles.direction = Vector3(0.05, -1, 0)
		particles.spread = 3.0 if rain else 25.0
		particles.gravity = Vector3(0, -6, 0) if rain else Vector3(0.3, -0.6, 0)
		particles.initial_velocity_min = 16.0 if rain else 1.5
		particles.initial_velocity_max = 20.0 if rain else 3.0
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if rain:
			var bm := BoxMesh.new()
			bm.size = Vector3(0.015, 0.55, 0.015)
			mat.albedo_color = Color(0.75, 0.8, 0.9, 0.45)
			bm.material = mat
			particles.mesh = bm
		else:
			var qm := QuadMesh.new()
			qm.size = Vector2(0.09, 0.09)
			mat.albedo_color = Color(1, 1, 1, 0.9)
			mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			qm.material = mat
			particles.mesh = qm
		camera.add_child(particles)
