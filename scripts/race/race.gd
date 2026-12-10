class_name Race
extends Node3D
## Une spéciale : construit le décor, la voiture, la caméra, la météo, le copilote
## et gère le déroulement (présentation, compte à rebours, course, arrivée).

signal finished(result: Dictionary)
signal restart_requested
signal abandon_requested

enum State { LOADING, INTRO, COUNTDOWN, RACING, FINISHED }

var rally_index := 0
var stage: Dictionary
var car_id := "fenix"
var start_damage: Dictionary = {}
var test_autopilot := false

var state := State.LOADING
var b: StageBuilder
var world: StageWorld
var car: RallyCar
var cam: ChaseCamera
var input: CarInput
var codriver: CoDriver
var hud: Hud
var weather: Weather
var audio: EngineAudio
var auto: Autopilot

var race_time := 0.0
var penalty := 0.0
var timer := 0.0
var last_count := -1
var car_index := 0
var car_s := 0.0
var ai_times: Array = []
var ref_total := 1.0
var split_ref: Array = [0.0, 0.0]
var splits_done := [false, false]
var flipped_timer := 0.0
var stuck_timer := 0.0
var finish_time := 0.0
var paused := false
var build_ms := 0


func setup(p_rally_index: int, p_stage: Dictionary, p_car_id: String, p_damage: Dictionary, p_autopilot := false) -> void:
	rally_index = p_rally_index
	stage = p_stage
	car_id = p_car_id
	start_damage = p_damage
	test_autopilot = p_autopilot


func _ready() -> void:
	hud = Hud.new()
	add_child(hud)
	hud.show_loading(String(stage["name"]))
	hud.pause_pressed.connect(toggle_pause)
	hud.resume_pressed.connect(toggle_pause)
	hud.camera_pressed.connect(toggle_camera)
	hud.reset_pressed.connect(reset_car)
	hud.restart_pressed.connect(func(): _unpause(); restart_requested.emit())
	hud.abandon_pressed.connect(func(): _unpause(); abandon_requested.emit())
	input = CarInput.new()
	add_child(input)
	hud.touch.input = input
	hud.touch.visible = not test_autopilot
	await get_tree().process_frame
	await get_tree().process_frame
	_build()


func _build() -> void:
	var t0 := Time.get_ticks_msec()
	var rally: Dictionary = RallyData.RALLIES[rally_index]
	var quality := Game.quality()
	var wet := String(stage["weather"]) == "rain"
	b = StageBuilder.new()
	b.build(stage, float(rally["difficulty"]))
	world = StageWorld.new()
	add_child(world)
	world.build(b, String(rally["id"]), wet, quality)
	car = RallyCar.new()
	car.setup(CarData.get_car(car_id), String(stage["surface"]), wet)
	car.assist = bool(Game.settings["assist"])
	add_child(car)
	for k in start_damage.keys():
		car.damage[k] = float(start_damage[k])
	if car.total_damage() > 0.01:
		car.model.set_damage(car.total_damage(), Vector3.ZERO)
		car.model.sparks.emitting = false
	var i := b.index_at_s(b.SPAWN_S)
	car_index = i
	car.reset_to(b.pos[i] + Vector3.UP * 0.6, b.dirs[i])
	car.impact.connect(_on_impact)
	cam = ChaseCamera.new()
	cam.target = car
	cam.mode = int(Game.settings["camera"])
	add_child(cam)
	weather = Weather.new()
	add_child(weather)
	weather.setup(stage, cam, quality)
	car.model.set_headlights(String(stage["time"]) != "day")
	car.model.set_surface_color(String(stage["surface"]), String(rally["id"]))
	codriver = CoDriver.new()
	add_child(codriver)
	codriver.setup(b)
	codriver.note_called.connect(hud.show_note)
	audio = EngineAudio.new()
	add_child(audio)
	audio.setup(car)
	auto = Autopilot.new(b)
	ref_total = b.reference_time(b.SPAWN_S, b.finish_s)
	split_ref = [b.reference_time(b.SPAWN_S, b.split_s[0]), b.reference_time(b.SPAWN_S, b.split_s[1])]
	ai_times = Game.ai_stage_times(rally_index, stage, ref_total)
	build_ms = Time.get_ticks_msec() - t0
	hud.hide_loading()
	state = State.INTRO
	timer = 2.2
	hud.show_center(String(stage["name"]).to_upper(), "%s  ·  %.1f km" % [RallyData.conditions_label(stage), b.finish_s / 1000.0], 2.2)
	if not codriver.use_tts and not codriver.use_samples and bool(Game.settings["codriver_on"]):
		hud.show_message("Voix du copilote indisponible : notes affichées à l'écran", UiKit.MUTED, 3.0)


var _no_tilt_time := 0.0


## Si la direction à l'inclinaison est choisie mais qu'aucun capteur ne répond,
## on passe aux flèches à l'écran pour que la voiture reste pilotable.
func _check_tilt_sensor(dt: float) -> void:
	if test_autopilot or hud.touch.force_buttons or not OS.has_feature("mobile"):
		return
	if String(Game.settings["steer_mode"]) != "tilt" or input.has_tilt:
		_no_tilt_time = 0.0
		return
	_no_tilt_time += dt
	if _no_tilt_time > 1.0:
		hud.touch.force_buttons = true
		hud.touch.relayout()
		hud.show_message("Capteur d'inclinaison introuvable : direction avec les flèches", UiKit.BAD, 4.0)


func _physics_process(dt: float) -> void:
	if state == State.LOADING or not car:
		return
	input.update(dt)
	car_index = b.nearest_index(car.global_position, car_index)
	car_s = car_index * b.STEP
	car.ice_factor = b.ice[car_index] if car.on_road_ratio > 0.5 else 0.0
	match state:
		State.INTRO:
			car.controls_enabled = false
			timer -= dt
			if timer <= 0.0:
				state = State.COUNTDOWN
				timer = 3.0
				last_count = -1
		State.COUNTDOWN:
			car.controls_enabled = false
			_check_tilt_sensor(dt)
			timer -= dt
			var n := int(ceil(timer))
			if n != last_count and n > 0:
				last_count = n
				hud.show_center(str(n), "", 0.9, UiKit.ACCENT)
				audio.play_fx(audio.beep_low, 0.8)
			if timer <= 0.0:
				state = State.RACING
				car.controls_enabled = true
				hud.show_center("GO !", "", 0.8, UiKit.GOOD)
				audio.play_fx(audio.beep_high, 0.9)
		State.RACING:
			race_time += dt
			_drive()
			codriver.update(car_s, car.linear_velocity.length())
			_check_splits()
			_check_recovery(dt)
			if car_s >= b.finish_s:
				_finish()
		State.FINISHED:
			var cmd := auto.drive(car, car_index)
			car.steer_input = cmd[0]
			car.throttle_input = 0.0
			car.brake_input = 0.7
			car.handbrake_input = 0.0
			timer -= dt
			if timer <= 0.0:
				state = State.LOADING
				finished.emit({
					"time": finish_time, "penalty": penalty, "ai_times": ai_times,
					"damage": car.damage.duplicate(), "ref": ref_total,
				})
	var st: Array = [b.split_s[0] / b.finish_s, b.split_s[1] / b.finish_s]
	hud.update_hud(car, race_time + penalty if state != State.FINISHED else finish_time, penalty, car_s / b.finish_s, st, input.steer)


func _drive() -> void:
	if test_autopilot:
		var cmd := auto.drive(car, car_index)
		car.steer_input = cmd[0]
		car.throttle_input = cmd[1]
		car.brake_input = cmd[2]
		car.handbrake_input = cmd[3]
		return
	car.steer_input = input.steer
	car.throttle_input = input.throttle
	car.brake_input = input.brake
	car.handbrake_input = input.handbrake
	if Input.is_action_just_pressed("reset_car"):
		reset_car()


func _check_splits() -> void:
	for k in 2:
		if splits_done[k] or car_s < float(b.split_s[k]):
			continue
		splits_done[k] = true
		var mine := race_time + penalty
		var best := 1e9
		for t in ai_times:
			best = minf(best, float(t))
		var leader := best * float(split_ref[k]) / ref_total
		var gap := mine - leader
		hud.show_message("INTER %d   %s" % [k + 1, Game.format_gap(gap)], UiKit.GOOD if gap <= 0.0 else UiKit.BAD, 2.6)
		audio.play_fx(audio.beep_low, 0.6)


func _check_recovery(dt: float) -> void:
	var road := b.pos[car_index]
	var off := Vector2(car.global_position.x - road.x, car.global_position.z - road.z).length()
	var upside := car.global_transform.basis.y.y < 0.3
	if upside:
		flipped_timer += dt
	else:
		flipped_timer = 0.0
	if car.linear_velocity.length() < 1.5 and (car.throttle_input > 0.5 or car.brake_input > 0.5):
		stuck_timer += dt
	else:
		stuck_timer = maxf(0.0, stuck_timer - dt * 2.0)
	hud.reset_btn.visible = flipped_timer > 0.6 or stuck_timer > 2.0 or off > b.half_width + 12.0
	if flipped_timer > 3.0 or stuck_timer > 7.0 or off > 60.0 or car.global_position.y < road.y - 40.0:
		reset_car()


func reset_car() -> void:
	if state != State.RACING:
		return
	var i := maxi(car_index - 2, b.index_at_s(b.SPAWN_S))
	car.reset_to(b.pos[i] + Vector3.UP * 0.6, b.dirs[i])
	car_index = i
	penalty += 5.0
	flipped_timer = 0.0
	stuck_timer = 0.0
	hud.reset_btn.visible = false
	hud.show_message("Voiture replacée  +5 s", UiKit.BAD, 2.0)
	codriver.reset_to(i * b.STEP)
	cam.snap()


func _finish() -> void:
	state = State.FINISHED
	finish_time = race_time + penalty
	timer = 3.2
	var pos := 1
	for t in ai_times:
		if float(t) < finish_time:
			pos += 1
	hud.show_center("ARRIVÉE", "%s  —  %s de la spéciale" % [Game.format_time(finish_time), UiKit.ordinal(pos)], 3.2, UiKit.ACCENT)
	audio.play_fx(audio.beep_high, 1.0)
	hud.touch.release_all()
	hud.touch.visible = false
	codriver.stop()


func _on_impact(strength: float, _local: Vector3) -> void:
	cam.shake = clampf(strength / 9.0, 0.3, 1.3)
	audio.play_fx(audio.crash, clampf(strength / 12.0, 0.25, 1.0))
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(int(clampf(strength * 18.0, 40.0, 300.0)))


func toggle_camera() -> void:
	cam.mode = 1 - cam.mode
	Game.set_setting("camera", cam.mode)


func toggle_pause() -> void:
	if state == State.LOADING or state == State.FINISHED:
		return
	paused = not paused
	get_tree().paused = paused
	hud.set_paused(paused)
	if paused:
		codriver.stop()
	else:
		car.assist = bool(Game.settings["assist"])


func _unpause() -> void:
	paused = false
	get_tree().paused = false


func _exit_tree() -> void:
	get_tree().paused = false
	if codriver:
		codriver.stop()
	if hud and hud.touch:
		hud.touch.release_all()
