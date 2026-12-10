extends Node
## Point d'entrée : navigation entre les écrans et lancement des spéciales.
## Options de test (ligne de commande, après "--") :
##   --autotest --rally=0 --stage=0 --car=vortex --pace=0.95   pilote automatique
##   --shots=/chemin   captures d'écran pendant le test
##   --screen=nom      ouvre directement un écran (pour les captures)

var ui: CanvasLayer
var screen: Control
var showroom: Showroom
var race: Race
var args := {}
var _shot_dir := ""
var _shot_times: Array = []
var _frames := 0


func _ready() -> void:
	Game.main = self
	get_tree().root.theme = UiKit.theme()
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	showroom = Showroom.new()
	add_child(showroom)
	ui = CanvasLayer.new()
	ui.layer = 10
	add_child(ui)
	_shot_dir = String(args.get("shots", ""))
	if args.has("autotest"):
		_start_autotest()
	elif args.has("render_car"):
		_render_car(String(args["render_car"]))
	elif args.has("screen"):
		_open_test_screen(String(args["screen"]))
	else:
		goto("title")


func goto(name: String, params := {}) -> void:
	if screen:
		screen.queue_free()
		screen = null
	var s: BaseScreen
	match name:
		"title":
			s = TitleScreen.new()
		"championship":
			s = ChampionshipScreen.new()
		"car_select":
			s = CarSelectScreen.new()
		"rally":
			s = RallyScreen.new()
		"stage_results":
			s = StageResultsScreen.new()
		"service":
			s = ServiceScreen.new()
		"rally_results":
			s = RallyResultsScreen.new()
		"settings":
			s = SettingsScreen.new()
		"howto":
			s = HowToScreen.new()
		_:
			s = TitleScreen.new()
	ui.add_child(s)
	s.setup(params)
	screen = s


func start_stage() -> void:
	if screen:
		screen.queue_free()
		screen = null
	showroom.set_active(false)
	var st := Game.current_stage()
	race = Race.new()
	race.setup(int(Game.session["rally"]), st, String(Game.session["car"]), Game.session["damage"])
	add_child(race)
	race.finished.connect(_on_stage_finished.bind(String(st["name"])))
	race.restart_requested.connect(_restart_stage)
	race.abandon_requested.connect(_abandon)


func _end_race() -> void:
	if race:
		race.queue_free()
		race = null
	showroom.set_active(true)


func _on_stage_finished(result: Dictionary, stage_name: String) -> void:
	if args.has("autotest"):
		_autotest_done(result)
		return
	var ai: Array = result["ai_times"]
	var rows := Game.standings(float(result["time"]), ai)
	Game.record_stage(float(result["time"]), ai, result["damage"])
	_end_race()
	goto("stage_results", {"result": result, "rows": rows, "stage_name": stage_name})


func _restart_stage() -> void:
	_end_race()
	start_stage()


func _abandon() -> void:
	_end_race()
	Game.abandon_rally()
	goto("championship")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if race:
			race.toggle_pause()
		elif screen and screen is BaseScreen:
			(screen as BaseScreen).go_back()
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		if race and not race.paused:
			race.toggle_pause()


# ---------------------------------------------------------------- tests automatiques

func _start_autotest() -> void:
	var ri := int(args.get("rally", "0"))
	var si := int(args.get("stage", "0"))
	showroom.set_active(false)
	race = Race.new()
	race.setup(ri, RallyData.RALLIES[ri]["stages"][si], String(args.get("car", "vortex")), {}, not args.has("manual"))
	add_child(race)
	race.finished.connect(_on_stage_finished.bind(""))
	if args.has("touch"):
		race.hud.touch.visible = true
	if args.has("nohud"):
		race.hud.visible = false
	if args.has("shot_at"):
		_shot_times = []
		for x in String(args["shot_at"]).split(","):
			_shot_times.append(float(x))
	elif _shot_dir != "":
		_shot_times = [4.0, 12.0, 22.0]


func _open_test_screen(name: String) -> void:
	match name:
		"rally", "service":
			Game.start_rally(0, "vortex")
		"stage_results":
			Game.start_rally(0, "vortex")
	if name == "stage_results":
		var ai := Game.ai_stage_times(0, RallyData.RALLIES[0]["stages"][0], 120.0)
		var rows := Game.standings(139.5, ai)
		Game.record_stage(139.5, ai, {"engine": 0.2, "steering": 0.1, "suspension": 0.3, "body": 0.4})
		goto(name, {"result": {"time": 139.5, "penalty": 5.0}, "rows": rows, "stage_name": "Col de la Résine"})
	elif name == "car_select":
		goto(name, {"rally": 0})
	else:
		goto(name)
	if _shot_dir != "":
		_shot_times = [1.5]


func _process(_dt: float) -> void:
	_frames += 1
	if race and race.auto and args.has("pace"):
		race.auto.pace = float(args["pace"])
	if race and race.car and args.has("autotest") and _frames % 600 == 0:
		print("t=%.1f s=%.0f/%.0f v=%.0f km/h rapport=%s pen=%.0f dmg=%.2f" % [race.race_time, race.car_s, race.b.finish_s, race.car.speed_kmh, race.car.gear_label(), race.penalty, race.car.total_damage()])
		print("  perf: draw=%d objets=%d prims=%dk process=%.2fms physique=%.2fms" % [
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0),
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0])
	if _shot_dir != "" and not _shot_times.is_empty():
		var t := race.race_time + (3.0 if race.state >= Race.State.RACING else 0.0) if race else _frames / 60.0
		if race and race.state == Race.State.LOADING:
			return
		if race and race.state == Race.State.INTRO:
			t = 0.0
		if t >= float(_shot_times[0]):
			_shot_times.pop_front()
			var img := get_viewport().get_texture().get_image()
			var path := "%s/%s_%02d.png" % [_shot_dir, args.get("tag", "shot"), 9 - _shot_times.size()]
			img.save_png(path)
			print("capture : ", path)
			if _shot_times.is_empty() and not args.has("autotest"):
				get_tree().quit()
	if args.has("maxtime") and _frames > int(args["maxtime"]) * 60:
		print("TEMPS MAX ATTEINT")
		get_tree().quit()


func _autotest_done(r: Dictionary) -> void:
	var best := 1e9
	for t in r["ai_times"]:
		best = minf(best, float(t))
	print("ARRIVEE temps=%.2f penalites=%.0f ref=%.2f ratio=%.3f construction=%dms degats=%.2f meilleur_IA=%.2f dernier_IA=%.2f" % [
		float(r["time"]), float(r["penalty"]), float(r["ref"]), float(r["time"]) / float(r["ref"]), race.build_ms,
		race.car.total_damage(), best, (r["ai_times"] as Array).max()])
	get_tree().quit()


## Rendu de la voiture sur fond transparent (pour l'icône et les visuels du Play Store).
func _render_car(path: String) -> void:
	showroom.set_active(false)
	var vp := SubViewport.new()
	vp.size = Vector2i(1024, 1024)
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.75, 0.8)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, -30, 0)
	sun.light_energy = 1.4
	vp.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, 150, 0)
	fill.light_energy = 0.5
	fill.light_color = Color(0.7, 0.8, 1.0)
	vp.add_child(fill)
	var model := CarModel.new()
	vp.add_child(model)
	model.build(CarData.get_car(String(args.get("car", "proto"))))
	model.rotation_degrees = Vector3(0, float(args.get("yaw", "-35")), 0)
	var cam := Camera3D.new()
	cam.fov = 30.0
	vp.add_child(cam)
	cam.position = Vector3(0, 2.4, 9.8)
	cam.look_at(Vector3(0, 0.05, 0), Vector3.UP)
	cam.current = true
	for i in 8:
		await get_tree().process_frame
	var img := vp.get_texture().get_image()
	img.save_png(path)
	print("rendu : ", path)
	get_tree().quit()
