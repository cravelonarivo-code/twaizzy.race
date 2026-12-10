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
	var sky_top := Color(0.24, 0.45, 0.85)
	var horizon := Color(0.66, 0.76, 0.88)
	var sun_color := Color(1.0, 0.96, 0.9)
	var sun_energy := 1.2
	var sun_elev := 48.0
	var ambient := 1.0
	match time:
		"dusk":
			sky_top = Color(0.17, 0.2, 0.42)
			horizon = Color(0.95, 0.56, 0.34)
			sun_color = Color(1.0, 0.62, 0.38)
			sun_energy = 0.95
			sun_elev = 9.0
			ambient = 0.8
		"night":
			sky_top = Color(0.01, 0.015, 0.04)
			horizon = Color(0.035, 0.045, 0.08)
			sun_color = Color(0.55, 0.65, 1.0)
			sun_energy = 0.1
			sun_elev = 40.0
			ambient = 0.35
	var fog_begin := 90.0
	var fog_end := 560.0
	match weather:
		"cloudy":
			if time == "day":
				sky_top = Color(0.46, 0.51, 0.58)
				horizon = Color(0.70, 0.73, 0.77)
			sun_energy *= 0.6
			fog_begin = 70.0
			fog_end = 430.0
		"rain":
			if time == "day":
				sky_top = Color(0.33, 0.36, 0.41)
				horizon = Color(0.52, 0.55, 0.59)
			sun_energy *= 0.45
			fog_begin = 35.0
			fog_end = 260.0
		"fog":
			if time == "day":
				sky_top = Color(0.66, 0.68, 0.71)
				horizon = Color(0.74, 0.75, 0.77)
			sun_energy *= 0.4
			ambient *= 0.8
			fog_begin = 6.0
			fog_end = 115.0
		"snow":
			if time == "day":
				sky_top = Color(0.62, 0.66, 0.72)
				horizon = Color(0.80, 0.83, 0.87)
			sun_energy *= 0.55
			ambient *= 0.72
			fog_begin = 25.0
			fog_end = 210.0
	if is_night:
		fog_begin = minf(fog_begin, 40.0)
		fog_end = minf(fog_end, 320.0)
	# Ciel
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = sky_top
	sky_mat.sky_horizon_color = horizon
	sky_mat.ground_horizon_color = horizon
	sky_mat.ground_bottom_color = horizon * 0.6
	sky_mat.sun_angle_max = 20.0
	sky_mat.sky_energy_multiplier = 1.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = ambient
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0 if not is_night else 1.3
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = horizon
	env.fog_depth_begin = fog_begin
	env.fog_depth_end = fog_end
	env.fog_depth_curve = 1.4
	env.fog_density = 1.0
	env.fog_sky_affect = 0.25
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	# Soleil / lune
	sun = DirectionalLight3D.new()
	sun.light_color = sun_color
	sun.light_energy = sun_energy
	sun.rotation_degrees = Vector3(-sun_elev, -35.0, 0.0)
	sun.shadow_enabled = quality > 0 and not is_night
	sun.directional_shadow_max_distance = 60.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)
	# Précipitations attachées à la caméra
	if weather == "rain" or weather == "snow":
		particles = CPUParticles3D.new()
		var rain := weather == "rain"
		particles.amount = (650 if rain else 800) if quality > 0 else (320 if rain else 400)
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
