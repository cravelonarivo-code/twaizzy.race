class_name Autopilot
extends RefCounted
## Pilote automatique : sert aux tests, au calibrage des temps IA
## et à ramener la voiture à l'arrêt après l'arrivée.

var b: StageBuilder
var pace := 0.95


func _init(builder: StageBuilder) -> void:
	b = builder


## Retourne [direction, accélérateur, frein, frein à main].
func drive(car: RallyCar, idx: int) -> Array:
	var spd := car.linear_velocity.length()
	var look := clampf(spd * 0.5, 7.0, 22.0)
	var ti := mini(idx + int(look / b.STEP), b.count - 1)
	var local := car.global_transform.affine_inverse() * b.pos[ti]
	var ang := atan2(local.x, -local.z)
	var lock := float(car.data["steer_lock"])
	var max_lock := lerpf(lock, lock * 0.32, clampf(absf(car.forward_speed) / 42.0, 0.0, 1.0))
	var steer := clampf(ang * 1.6 / maxf(max_lock, 0.12), -1.0, 1.0)
	var ahead := mini(idx + int(spd * 0.35 / b.STEP) + 1, b.count - 1)
	var vt: float = minf(b.speed_profile[idx], b.speed_profile[ahead]) * pace
	vt = maxf(vt, 6.0)
	var throttle := clampf((vt - spd) * 0.45 + 0.25, 0.0, 1.0)
	var brake := clampf((spd - vt) * 0.35, 0.0, 1.0)
	if brake > 0.05:
		throttle = 0.0
	return [steer, throttle, brake, 0.0]
