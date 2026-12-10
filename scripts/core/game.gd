extends Node
## Autoload "Game" : réglages, sauvegarde, progression du championnat,
## rallye en cours et temps des pilotes IA.

signal settings_changed

const SAVE_PATH := "user://twaizzy_save.cfg"
## Facteur de calibrage entre le profil de vitesse théorique et un bon pilote humain.
const AI_PACE := 1.18

var settings := {
	"tilt_range": 24.0,
	"tilt_invert": false,
	"tilt_offset": 0.0,
	"steer_mode": "tilt",
	"auto_throttle": false,
	"assist": true,
	"camera": 0,
	"master_volume": 0.85,
	"engine_volume": 0.8,
	"codriver_volume": 1.0,
	"codriver_on": true,
	"codriver_rate": 1.15,
	"quality": 1,
	"show_notes": true,
	"show_fps": false,
}

## Hauteur de rendu 3D visée (pixels) pour chaque qualité : Basse, Moyenne, Haute.
## L'interface reste toujours nette ; seule la 3D est calculée en plus petit.
const RENDER_HEIGHT := [520.0, 720.0, 960.0]

var progress := {
	"unlocked": 1,
	"best": {},
	"stage_best": {},
}

var session := {}
var main: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	load_game()
	apply_audio()
	Engine.max_fps = 60
	get_viewport().size_changed.connect(apply_graphics)
	apply_graphics()


# ---------------------------------------------------------------- entrées

func _add_key(action: String, keys: Array) -> void:
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


func _add_joy_axis(action: String, axis: int, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	InputMap.action_add_event(action, ev)


func _add_joy_button(action: String, button: int) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)


func _setup_input() -> void:
	var actions := ["accelerate", "brake", "steer_left", "steer_right", "handbrake", "pause", "camera", "reset_car"]
	for a in actions:
		if not InputMap.has_action(a):
			InputMap.add_action(a, 0.15)
	_add_key("accelerate", [KEY_UP, KEY_W])
	_add_key("brake", [KEY_DOWN, KEY_S])
	_add_key("steer_left", [KEY_LEFT, KEY_A])
	_add_key("steer_right", [KEY_RIGHT, KEY_D])
	_add_key("handbrake", [KEY_SPACE])
	_add_key("pause", [KEY_ESCAPE, KEY_P])
	_add_key("camera", [KEY_C])
	_add_key("reset_car", [KEY_R])
	_add_joy_axis("accelerate", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_add_joy_axis("brake", JOY_AXIS_TRIGGER_LEFT, 1.0)
	_add_joy_axis("steer_left", JOY_AXIS_LEFT_X, -1.0)
	_add_joy_axis("steer_right", JOY_AXIS_LEFT_X, 1.0)
	_add_joy_button("accelerate", JOY_BUTTON_A)
	_add_joy_button("handbrake", JOY_BUTTON_B)
	_add_joy_button("handbrake", JOY_BUTTON_X)
	_add_joy_button("pause", JOY_BUTTON_START)
	_add_joy_button("camera", JOY_BUTTON_Y)
	_add_joy_button("reset_car", JOY_BUTTON_BACK)


# ---------------------------------------------------------------- sauvegarde

func save_game() -> void:
	var cf := ConfigFile.new()
	for k in settings.keys():
		cf.set_value("settings", k, settings[k])
	for k in progress.keys():
		cf.set_value("progress", k, progress[k])
	cf.set_value("session", "data", session)
	cf.save(SAVE_PATH)


func load_game() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) != OK:
		return
	for k in settings.keys():
		settings[k] = cf.get_value("settings", k, settings[k])
	for k in progress.keys():
		progress[k] = cf.get_value("progress", k, progress[k])
	session = cf.get_value("session", "data", {})


func set_setting(key: String, value) -> void:
	settings[key] = value
	save_game()
	if key.ends_with("volume"):
		apply_audio()
	if key == "quality":
		apply_graphics()
	settings_changed.emit()


func quality() -> int:
	return clampi(int(settings["quality"]), 0, 2)


func apply_graphics() -> void:
	var vp := get_viewport()
	var q := quality()
	var h := float(vp.get_visible_rect().size.y)
	var win_h := float(DisplayServer.window_get_size().y) if DisplayServer.get_name() != "headless" else h
	var scale := clampf(RENDER_HEIGHT[q] / maxf(win_h, 1.0), 0.4, 1.0)
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = scale
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][q]


func apply_audio() -> void:
	var idx := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(0.0001, float(settings["master_volume"]))))


# ---------------------------------------------------------------- progression

func rally(i: int) -> Dictionary:
	return RallyData.RALLIES[i]


func is_rally_unlocked(i: int) -> bool:
	return i < int(progress["unlocked"])


func best_result(rally_id: String) -> Dictionary:
	var best: Dictionary = progress["best"]
	return best.get(rally_id, {})


func is_car_unlocked(car: Dictionary) -> bool:
	match String(car["unlock"]):
		"win_rally":
			for r in RallyData.RALLIES:
				var b := best_result(r["id"])
				if not b.is_empty() and int(b["pos"]) == 1:
					return true
			return false
		"all_podiums":
			for r in RallyData.RALLIES:
				var b := best_result(r["id"])
				if b.is_empty() or int(b["pos"]) > 3:
					return false
			return true
	return true


func has_active_session() -> bool:
	return not session.is_empty() and bool(session.get("active", false))


func start_rally(rally_index: int, car_id: String) -> void:
	var ai := []
	for d in RallyData.DRIVERS:
		ai.append(0.0)
	session = {
		"active": true,
		"rally": rally_index,
		"car": car_id,
		"stage": 0,
		"player_total": 0.0,
		"ai_totals": ai,
		"results": [],
		"damage": {"engine": 0.0, "steering": 0.0, "suspension": 0.0, "body": 0.0},
		"retired": false,
	}
	save_game()


func current_stage() -> Dictionary:
	var r := rally(int(session["rally"]))
	return r["stages"][int(session["stage"])]


## Temps des pilotes IA pour une spéciale (déterministes).
func ai_stage_times(rally_index: int, stage: Dictionary, ref_time: float) -> Array:
	var r := rally(rally_index)
	var rally_factor := 1.0 + (1.0 - float(r["ai_skill"])) * 0.07
	var times := []
	var rng := RandomNumberGenerator.new()
	for i in RallyData.DRIVERS.size():
		var d: Dictionary = RallyData.DRIVERS[i]
		rng.seed = int(stage["seed"]) * 101 + i * 7919
		var t := ref_time * AI_PACE * rally_factor * (1.0 + (1.0 - float(d["skill"])) * 0.16)
		t *= 1.0 + rng.randfn(0.0, 0.012)
		if rng.randf() < 0.05:
			t += rng.randf_range(8.0, 30.0)
		times.append(t)
	return times


## Enregistre le résultat d'une spéciale. Retourne le classement de la spéciale et le cumul.
func record_stage(player_time: float, ai_times: Array, damage: Dictionary) -> Dictionary:
	var totals: Array = session["ai_totals"]
	for i in totals.size():
		totals[i] = float(totals[i]) + float(ai_times[i])
	session["ai_totals"] = totals
	session["player_total"] = float(session["player_total"]) + player_time
	session["damage"] = damage.duplicate()
	var st := current_stage()
	var res := {"stage": st["name"], "player": player_time, "ai": ai_times.duplicate()}
	var results: Array = session["results"]
	results.append(res)
	session["results"] = results
	var stage_best: Dictionary = progress["stage_best"]
	var key := String(st["id"]) + "_" + String(session["car"])
	if not stage_best.has(key) or player_time < float(stage_best[key]):
		stage_best[key] = player_time
	progress["stage_best"] = stage_best
	session["stage"] = int(session["stage"]) + 1
	save_game()
	return res


func standings(stage_times_player: float, ai_times: Array) -> Array:
	var car := CarData.get_car(String(session["car"]))
	var rows := [{"name": "Toi", "car": car["name"], "time": stage_times_player, "player": true}]
	for i in RallyData.DRIVERS.size():
		var d: Dictionary = RallyData.DRIVERS[i]
		rows.append({"name": d["name"], "car": d["car"], "time": float(ai_times[i]), "player": false})
	rows.sort_custom(func(a, b): return float(a["time"]) < float(b["time"]))
	return rows


func overall_standings() -> Array:
	return standings(float(session["player_total"]), session["ai_totals"])


func player_position(rows: Array) -> int:
	for i in rows.size():
		if rows[i]["player"]:
			return i + 1
	return rows.size()


func is_rally_finished() -> bool:
	var r := rally(int(session["rally"]))
	return int(session["stage"]) >= r["stages"].size()


## Clôture le rallye : met à jour la progression et retourne ce qui a été débloqué.
func finish_rally() -> Dictionary:
	var rows := overall_standings()
	var pos := player_position(rows)
	var ri := int(session["rally"])
	var r := rally(ri)
	var unlocked_cars_before := []
	for c in CarData.CARS:
		if is_car_unlocked(c):
			unlocked_cars_before.append(c["id"])
	var best: Dictionary = progress["best"]
	var prev: Dictionary = best.get(r["id"], {})
	if prev.is_empty() or pos < int(prev["pos"]) or (pos == int(prev["pos"]) and float(session["player_total"]) < float(prev["time"])):
		best[r["id"]] = {"pos": pos, "time": float(session["player_total"])}
	progress["best"] = best
	var new_rally := ""
	if pos <= 3 and ri + 1 < RallyData.RALLIES.size() and int(progress["unlocked"]) <= ri + 1:
		progress["unlocked"] = ri + 2
		new_rally = rally(ri + 1)["name"]
	var new_cars := []
	for c in CarData.CARS:
		if is_car_unlocked(c) and not unlocked_cars_before.has(c["id"]):
			new_cars.append(c["name"])
	session["active"] = false
	save_game()
	return {"pos": pos, "rows": rows, "new_rally": new_rally, "new_cars": new_cars}


func abandon_rally() -> void:
	session = {}
	save_game()


# ---------------------------------------------------------------- utilitaires

static func format_time(t: float) -> String:
	if t < 0.0:
		t = 0.0
	var m := int(t / 60.0)
	var s := t - m * 60.0
	return ("%d:%05.2f" % [m, s]).replace(".", ",")


static func format_gap(t: float) -> String:
	var sign_txt := "+" if t >= 0.0 else "-"
	t = absf(t)
	if t >= 60.0:
		return sign_txt + format_time(t)
	return (sign_txt + "%.2f" % t).replace(".", ",")
