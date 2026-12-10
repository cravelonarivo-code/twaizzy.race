class_name Showroom
extends Node3D
## Décor 3D des menus : la voiture tourne lentement sur un plateau.

var cam: Camera3D
var pivot: Node3D
var model: CarModel
var car_id := ""
var light: DirectionalLight3D
var we: WorldEnvironment


func _ready() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.10, 0.12, 0.22)
	sky_mat.sky_horizon_color = Color(0.85, 0.48, 0.30)
	sky_mat.ground_horizon_color = Color(0.85, 0.48, 0.30)
	sky_mat.ground_bottom_color = Color(0.1, 0.08, 0.08)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.55, 0.38, 0.32)
	env.fog_depth_begin = 20.0
	env.fog_depth_end = 140.0
	we = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	light = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, -40, 0)
	light.light_color = Color(1.0, 0.82, 0.68)
	light.light_energy = 1.3
	light.shadow_enabled = true
	add_child(light)
	var fill := OmniLight3D.new()
	fill.position = Vector3(-4, 3, 4)
	fill.omni_range = 14.0
	fill.light_energy = 0.8
	fill.light_color = Color(0.6, 0.75, 1.0)
	add_child(fill)
	# Plateau et sol
	var k := MeshKit.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 4.2
	disc.bottom_radius = 4.4
	disc.height = 0.2
	disc.radial_segments = 40
	k.add_primitive(disc, Transform3D(Basis(), Vector3(0, 0.0, 0)), Color(0.16, 0.16, 0.18))
	var ring := CylinderMesh.new()
	ring.top_radius = 4.45
	ring.bottom_radius = 4.45
	ring.height = 0.06
	ring.radial_segments = 40
	k.add_primitive(ring, Transform3D(Basis(), Vector3(0, -0.06, 0)), UiKit.ACCENT)
	var ground := PlaneMesh.new()
	ground.size = Vector2(400, 400)
	k.add_primitive(ground, Transform3D(Basis(), Vector3(0, -0.1, 0)), Color(0.22, 0.2, 0.18))
	# Sapins autour
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 60:
		var a := rng.randf() * TAU
		var d := rng.randf_range(14.0, 60.0)
		var sc := rng.randf_range(1.2, 2.6)
		var tr := Transform3D(Basis().scaled(Vector3(sc, sc, sc)), Vector3(cos(a) * d, -0.1, sin(a) * d))
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 1.4
		cone.height = 4.5
		cone.radial_segments = 6
		k.add_primitive(cone, tr * Transform3D(Basis(), Vector3(0, 2.8, 0)), Color(0.12, 0.2, 0.12))
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit(MeshKit.vertex_color_material(0.85))
	add_child(mi)
	pivot = Node3D.new()
	add_child(pivot)
	cam = Camera3D.new()
	cam.fov = 45.0
	add_child(cam)
	_place_camera()
	get_viewport().size_changed.connect(_place_camera)
	show_car(CarData.CARS[1]["id"])


func _place_camera() -> void:
	# Voiture décalée à droite de l'écran (le menu occupe la gauche)
	var vs := get_viewport().get_visible_rect().size
	var aspect := vs.x / maxf(1.0, vs.y)
	cam.position = Vector3(-2.6 - (aspect - 1.6) * 1.2, 2.6, 10.5)
	cam.look_at(Vector3(-2.5 - (aspect - 1.6) * 1.2, 0.7, 0.0), Vector3.UP)


func show_car(id: String) -> void:
	if id == car_id:
		return
	car_id = id
	if model:
		model.queue_free()
	model = CarModel.new()
	pivot.add_child(model)
	model.build(CarData.get_car(id))
	model.position.y = 0.36 + float(CarData.get_car(id)["wheel_radius"]) + 0.1


func set_active(on: bool) -> void:
	visible = on
	process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	cam.current = on
	# Un seul WorldEnvironment doit être actif à la fois
	if on and we.get_parent() == null:
		add_child(we)
	elif not on and we.get_parent() == self:
		remove_child(we)
	light.visible = on
	if on:
		cam.make_current()


func _process(dt: float) -> void:
	pivot.rotate_y(dt * 0.35)
