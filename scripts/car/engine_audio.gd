class_name EngineAudio
extends Node
## Sons de la voiture : moteur, turbo, pneus / gravier, vent.
## Les sons sont calculés une seule fois au démarrage sous forme de boucles,
## puis on ne fait que changer leur hauteur et leur volume à chaque image :
## presque aucun calcul pendant la course (important sur téléphone).

const RATE := 22050.0
const ENGINE_BASE_HZ := 50.0  # fréquence d'allumage de la boucle moteur enregistrée

var car: RallyCar
var engine_lo: AudioStreamPlayer
var engine_hi: AudioStreamPlayer
var tires: AudioStreamPlayer
var gravel: AudioStreamPlayer
var wind: AudioStreamPlayer
var turbo: AudioStreamPlayer
var fx: AudioStreamPlayer
var beep_low: AudioStreamWAV
var beep_high: AudioStreamWAV
var crash: AudioStreamWAV
var _rpm_s := 900.0
var _load_s := 0.0
var _vol := 1.0
var active := true

static var _cache := {}


func setup(p_car: RallyCar) -> void:
	car = p_car
	_vol = float(Game.settings["engine_volume"])
	if _cache.is_empty():
		_cache["engine_lo"] = _make_engine_loop(false)
		_cache["engine_hi"] = _make_engine_loop(true)
		_cache["tires"] = _make_noise_loop(0.16, 1.0, 900.0)
		_cache["gravel"] = _make_noise_loop(0.55, 1.0, 0.0, true)
		_cache["wind"] = _make_noise_loop(0.03, 1.5, 0.0)
		_cache["turbo"] = _make_tone_loop(2400.0)
		_cache["beep_low"] = make_tone(660.0, 0.18)
		_cache["beep_high"] = make_tone(1320.0, 0.45)
		_cache["crash"] = make_noise_burst(0.35)
	engine_lo = _player(_cache["engine_lo"])
	engine_hi = _player(_cache["engine_hi"])
	tires = _player(_cache["tires"])
	gravel = _player(_cache["gravel"])
	wind = _player(_cache["wind"])
	turbo = _player(_cache["turbo"])
	fx = AudioStreamPlayer.new()
	add_child(fx)
	beep_low = _cache["beep_low"]
	beep_high = _cache["beep_high"]
	crash = _cache["crash"]


func _player(stream: AudioStreamWAV) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = -80.0
	add_child(p)
	p.play()
	return p


static func _to_wav(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = int(RATE)
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w


## Boucle moteur 4 cylindres à 50 Hz d'allumage (0,4 s = 20 cycles, boucle parfaite).
## hi = version « en charge », plus riche et plus rauque.
static func _make_engine_loop(hi: bool) -> AudioStreamWAV:
	var n := int(RATE * 0.4)
	var fade := int(RATE * 0.04)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 if hi else 3
	var raw := PackedFloat32Array()
	raw.resize(n + fade)
	var lp := 0.0
	for i in n + fade:
		lp += (rng.randf() * 2.0 - 1.0 - lp) * (0.2 if hi else 0.1)
		var t := float(i) / RATE
		var ph := fmod(t * ENGINE_BASE_HZ, 1.0)
		var saw := ph * 2.0 - 1.0
		var pulse := 1.0 if ph < 0.28 else -0.35
		var sub := sin(TAU * ENGINE_BASE_HZ * 0.5 * t)
		var h2 := sin(TAU * ENGINE_BASE_HZ * 2.0 * t)
		var e: float
		if hi:
			e = saw * 0.38 + pulse * 0.34 + sub * 0.22 + h2 * 0.12 + lp * 0.7
		else:
			e = saw * 0.22 + pulse * 0.2 + sub * 0.45 + h2 * 0.05 + lp * 0.35
		raw[i] = tanh(e * 1.3) * 0.8
	# La partie périodique est identique en i et i+n : on fond seulement le bruit
	var out := raw.slice(0, n)
	for i in fade:
		var a := float(i) / fade
		out[i] = raw[i] * a + raw[n + i] * (1.0 - a)
	return _to_wav(out, true)


static func _make_noise_loop(tone: float, dur: float, squeal_hz: float, crunchy := false) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(tone * 1000.0) + n
	var lp := 0.0
	for i in n:
		var nz := rng.randf() * 2.0 - 1.0
		if crunchy and rng.randf() < 0.004:
			nz *= 6.0  # petits cailloux
		lp += (nz - lp) * tone
		var v := lp
		if squeal_hz > 0.0:
			var t := float(i) / RATE
			v = lp * 0.5 + sin(TAU * squeal_hz * t + sin(TAU * 7.0 * t) * 2.0) * 0.35
		out[i] = v
	# Fondu enchaîné début / fin pour une boucle sans clic
	var fade := int(RATE * 0.05)
	for i in fade:
		var a := float(i) / fade
		out[i] = out[i] * a + out[n - fade + i] * (1.0 - a)
	out.resize(n - fade)
	return _to_wav(out, true)


static func _make_tone_loop(freq: float) -> AudioStreamWAV:
	var cycles := 200
	var n := int(round(RATE * cycles / freq))
	var real_f := cycles * RATE / n
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = sin(TAU * real_f * i / RATE) * 0.6
	return _to_wav(out, true)


static func make_tone(freq: float, dur: float) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := i / RATE
		var env := minf(1.0, t * 80.0) * minf(1.0, (dur - t) * 20.0)
		out[i] = sin(TAU * freq * t) * 0.45 * env
	return _to_wav(out, false)


static func make_noise_burst(dur: float) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	for i in n:
		var t := i / RATE
		lp += (randf() * 2.0 - 1.0 - lp) * 0.25
		var env := exp(-t * 11.0)
		var thump := sin(TAU * 55.0 * t) * exp(-t * 18.0)
		out[i] = clampf((lp * 1.6 + thump) * env, -1.0, 1.0) * 0.8
	return _to_wav(out, false)


func play_fx(stream: AudioStream, volume := 1.0) -> void:
	fx.stream = stream
	fx.volume_db = linear_to_db(maxf(0.001, volume))
	fx.play()


static func _db(a: float) -> float:
	return linear_to_db(maxf(a, 0.0001))


func _process(dt: float) -> void:
	if not car or not engine_lo:
		return
	_rpm_s = lerpf(_rpm_s, car.rpm, 1.0 - exp(-dt * 20.0))
	_load_s = lerpf(_load_s, car.engine_load, 1.0 - exp(-dt * 10.0))
	var f0 := _rpm_s / 30.0  # fréquence d'allumage d'un 4 cylindres
	var pitch := clampf(f0 / ENGINE_BASE_HZ, 0.3, 4.0)
	var load := _load_s
	var boost: float = car.boost if car.data.get("turbo", false) else 0.0
	var spd := car.linear_velocity.length()
	var slip := car.slip_amount
	var on_road := car.on_road_ratio
	var grounded := car.wheels_on_ground > 0
	var loose := car.stage_surface != "tarmac" or on_road < 0.5
	var eng := (0.55 + 0.45 * load) * _vol
	var squeal := 0.0
	var crunch := 0.0
	if grounded:
		if loose:
			crunch = clampf(spd / 25.0, 0.0, 1.0) * 0.35 + clampf(slip * 1.6, 0.0, 1.0) * 0.4
		else:
			squeal = clampf((slip - 0.12) * 2.2, 0.0, 1.0) * 0.5
	var wind_amp := clampf(spd / 55.0, 0.0, 1.0) * 0.5
	if not active:
		eng = 0.0
		squeal = 0.0
		crunch = 0.0
		wind_amp = 0.0
	engine_lo.pitch_scale = pitch
	engine_hi.pitch_scale = pitch
	engine_lo.volume_db = _db(eng * (1.0 - load * 0.7))
	engine_hi.volume_db = _db(eng * (0.25 + load * 0.75))
	turbo.pitch_scale = 0.7 + boost * 0.8
	turbo.volume_db = _db(boost * 0.07 * _vol if active else 0.0)
	tires.volume_db = _db(squeal * _vol)
	tires.pitch_scale = 0.9 + clampf(spd / 40.0, 0.0, 0.3)
	gravel.volume_db = _db(crunch * _vol)
	gravel.pitch_scale = 0.8 + clampf(spd / 30.0, 0.0, 0.6)
	wind.volume_db = _db(wind_amp * _vol)
	wind.pitch_scale = 0.8 + clampf(spd / 50.0, 0.0, 0.6)
