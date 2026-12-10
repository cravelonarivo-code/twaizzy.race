class_name CarInput
extends Node
## Lit les commandes : inclinaison du téléphone (gyroscope / accéléromètre),
## boutons tactiles, clavier ou manette.

var steer := 0.0
var throttle := 0.0
var brake := 0.0
var handbrake := 0.0
var touch_steer := 0.0
var has_tilt := false
var tilt_raw := 0.0
var _smoothed := 0.0


## Valeur brute d'inclinaison : sinus de l'angle de roulis (-1..1), positive = penché à droite.
static func read_tilt() -> float:
	var g := Input.get_gravity()
	if g.length() < 1.0:
		g = Input.get_accelerometer()
	if g.length() < 1.0:
		return NAN
	# Sur Android, Godot donne les valeurs dans le repère de l'écran (x vers la droite).
	# Penché à droite => x négatif.
	return -g.x / g.length()


static func tilt_to_steer(raw: float) -> float:
	var s: Dictionary = Game.settings
	var v := (raw - float(s["tilt_offset"])) / sin(deg_to_rad(float(s["tilt_range"])))
	if bool(s["tilt_invert"]):
		v = -v
	var a := absf(v)
	a = maxf(0.0, (a - 0.03) / 0.97)
	return clampf(signf(v) * pow(a, 1.2), -1.0, 1.0)


func update(dt: float) -> void:
	var key_steer := Input.get_axis("steer_left", "steer_right")
	var raw := read_tilt()
	has_tilt = not is_nan(raw)
	var mode := String(Game.settings["steer_mode"])
	var target := 0.0
	if absf(key_steer) > 0.05:
		target = key_steer
		_smoothed = target
	elif mode == "tilt" and has_tilt and touch_steer == 0.0:
		tilt_raw = raw
		var v := tilt_to_steer(raw)
		_smoothed = lerpf(_smoothed, v, 1.0 - exp(-dt * 16.0))
		target = _smoothed
	else:
		# Boutons gauche/droite : montée progressive pour rester contrôlable
		_smoothed = move_toward(_smoothed, touch_steer, dt * (3.5 if absf(touch_steer) > 0.0 else 6.0))
		target = _smoothed
	steer = clampf(target, -1.0, 1.0)
	throttle = Input.get_action_strength("accelerate")
	brake = Input.get_action_strength("brake")
	handbrake = Input.get_action_strength("handbrake")
	if bool(Game.settings["auto_throttle"]) and brake < 0.1 and handbrake < 0.5:
		throttle = 1.0
