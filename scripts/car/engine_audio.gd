class_name EngineAudio
extends Node
## Sons générés en temps réel : moteur, turbo, crissement / gravier, vent.
## Plus de petits sons (bips, chocs) générés au démarrage.

const RATE := 22050.0

var car: RallyCar
var player: AudioStreamPlayer
var playback: AudioStreamGeneratorPlayback
var fx: AudioStreamPlayer
var beep_low: AudioStreamWAV
var beep_high: AudioStreamWAV
var crash: AudioStreamWAV
var _p1 := 0.0
var _p2 := 0.0
var _p3 := 0.0
var _lp := 0.0
var _tire_lp := 0.0
var _wind_lp := 0.0
var _rpm_s := 900.0
var _load_s := 0.0
var _vol := 1.0
var active := true


func setup(p_car: RallyCar) -> void:
	car = p_car
	player = AudioStreamPlayer.new()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = RATE
	gen.buffer_length = 0.12
	player.stream = gen
	add_child(player)
	player.play()
	playback = player.get_stream_playback()
	fx = AudioStreamPlayer.new()
	add_child(fx)
	beep_low = make_tone(660.0, 0.18)
	beep_high = make_tone(1320.0, 0.45)
	crash = make_noise_burst(0.35)
	_vol = float(Game.settings["engine_volume"])


static func make_tone(freq: float, dur: float) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := i / RATE
		var env := minf(1.0, t * 80.0) * minf(1.0, (dur - t) * 20.0)
		var v := sin(TAU * freq * t) * 0.45 * env
		data.encode_s16(i * 2, int(v * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = int(RATE)
	w.data = data
	return w


static func make_noise_burst(dur: float) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var lp := 0.0
	for i in n:
		var t := i / RATE
		lp += (randf() * 2.0 - 1.0 - lp) * 0.25
		var env := exp(-t * 11.0)
		var thump := sin(TAU * 55.0 * t) * exp(-t * 18.0)
		var v := clampf((lp * 1.6 + thump) * env, -1.0, 1.0) * 0.8
		data.encode_s16(i * 2, int(v * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = int(RATE)
	w.data = data
	return w


func play_fx(stream: AudioStream, volume := 1.0) -> void:
	fx.stream = stream
	fx.volume_db = linear_to_db(maxf(0.001, volume))
	fx.play()


func _process(dt: float) -> void:
	if not car or not playback:
		return
	var frames := playback.get_frames_available()
	if frames <= 0:
		return
	_rpm_s = lerpf(_rpm_s, car.rpm, 1.0 - exp(-dt * 20.0))
	_load_s = lerpf(_load_s, car.engine_load, 1.0 - exp(-dt * 10.0))
	var f0 := _rpm_s / 30.0  # fréquence d'allumage d'un 4 cylindres
	var load := _load_s
	var turbo := car.boost if car.data.get("turbo", false) else 0.0
	var spd := car.linear_velocity.length()
	var slip := car.slip_amount
	var on_road := car.on_road_ratio
	var gravel := 0.0
	if car.wheels_on_ground > 0:
		if car.stage_surface != "tarmac" or on_road < 0.5:
			gravel = clampf(spd / 25.0, 0.0, 1.0) * 0.5
	var tire_amp := clampf(slip * 1.6, 0.0, 1.0) * (0.55 if car.stage_surface == "tarmac" else 0.3) + gravel * 0.35
	var wind_amp := clampf(spd / 55.0, 0.0, 1.0) * 0.18
	var eng_amp := (0.32 + 0.4 * load) * _vol
	if not active:
		eng_amp = 0.0
		tire_amp = 0.0
		wind_amp = 0.0
	var tire_tone := 0.18 if car.stage_surface == "tarmac" and on_road > 0.5 else 0.55
	var inc1 := f0 / RATE
	var inc3 := (2400.0 + 1800.0 * turbo) / RATE
	for i in frames:
		_p1 = fmod(_p1 + inc1, 1.0)
		_p2 = fmod(_p2 + inc1 * 0.5, 1.0)
		_p3 = fmod(_p3 + inc3, 1.0)
		var saw := _p1 * 2.0 - 1.0
		var pulse := 1.0 if _p1 < 0.3 else -0.35
		var e := saw * 0.35 + pulse * 0.3 + sin(_p2 * TAU) * 0.35
		var nz := randf() * 2.0 - 1.0
		_lp += (nz - _lp) * 0.12
		e += _lp * 0.6 * (0.2 + load)
		var s := e * eng_amp
		s += sin(_p3 * TAU) * turbo * 0.035 * _vol
		_tire_lp += (nz - _tire_lp) * tire_tone
		s += _tire_lp * tire_amp
		_wind_lp += (nz - _wind_lp) * 0.03
		s += _wind_lp * wind_amp * 3.0
		s = clampf(s, -1.0, 1.0)
		playback.push_frame(Vector2(s, s))
