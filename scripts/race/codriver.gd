class_name CoDriver
extends Node
## Copilote : annonce les notes de parcours en français.
## 1) Si des enregistrements existent dans res://audio/copilote/ (un fichier par mot),
##    ils sont enchaînés. 2) Sinon, la synthèse vocale du téléphone est utilisée.
##    Le texte de la note est aussi affiché à l'écran.

signal note_called(note: Dictionary, text: String)

const NUM := {1: "un", 2: "deux", 3: "trois", 4: "quatre", 5: "cinq", 6: "six"}
const DIST := {50: "cinquante", 100: "cent", 150: "cent cinquante", 200: "deux cents", 250: "deux cent cinquante", 300: "trois cents"}
const TOKENS := ["gauche", "droite", "epingle", "1", "2", "3", "4", "5", "6", "serre", "ouvre", "long",
	"et", "50", "100", "150", "200", "250", "300", "saut", "bosse", "verglas", "arrivee"]

var b: StageBuilder
var next_note := 0
var voice := ""
var use_tts := false
var use_samples := false
var samples := {}
var player: AudioStreamPlayer
var queue: Array = []
var enabled := true


func setup(builder: StageBuilder) -> void:
	b = builder
	next_note = 0
	enabled = bool(Game.settings["codriver_on"])
	player = AudioStreamPlayer.new()
	player.finished.connect(_play_next)
	add_child(player)
	# Enregistrements personnalisés ?
	var all_found := true
	for t in TOKENS:
		var found := false
		for ext in [".ogg", ".wav", ".mp3"]:
			var path: String = "res://audio/copilote/" + t + ext
			if ResourceLoader.exists(path):
				samples[t] = load(path)
				found = true
				break
		if not found:
			all_found = false
	use_samples = all_found
	if not use_samples and DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		var voices := DisplayServer.tts_get_voices_for_language("fr")
		if voices.size() > 0:
			voice = voices[0]
			use_tts = true


func reset_to(s: float) -> void:
	next_note = 0
	while next_note < b.notes.size() and float(b.notes[next_note]["s"]) < s + 20.0:
		next_note += 1
	if use_tts:
		DisplayServer.tts_stop()
	queue.clear()


func update(car_s: float, speed: float) -> void:
	var lead := clampf(speed * 3.3, 60.0, 160.0)
	while next_note < b.notes.size():
		var n: Dictionary = b.notes[next_note]
		if car_s > float(n["s"]) + 5.0:
			next_note += 1
			continue
		if car_s < float(n["s"]) - lead:
			break
		var words: Array = []
		var tokens: Array = []
		_describe(n, words, tokens)
		var shown := n
		next_note += 1
		# Enchaînement : "et" si la note suivante arrive tout de suite
		var chained := 0
		while chained < 2 and float(n["gap"]) < 25.0 and next_note < b.notes.size():
			n = b.notes[next_note]
			words.append("et")
			tokens.append("et")
			_describe(n, words, tokens)
			next_note += 1
			chained += 1
		_distance(n, words, tokens)
		_say(words, tokens)
		note_called.emit(shown, short_text(shown))
		break


func _describe(n: Dictionary, words: Array, tokens: Array) -> void:
	match String(n["kind"]):
		"turn":
			var side := "droite" if int(n["dir"]) > 0 else "gauche"
			if bool(n["hairpin"]):
				words.append("épingle " + side)
				tokens.append_array(["epingle", side])
			else:
				var sev := int(n["sev"])
				words.append(side + " " + NUM[sev])
				tokens.append_array([side, str(sev)])
				if bool(n["tight"]):
					words.append("serre")
					tokens.append("serre")
				elif bool(n["opens"]):
					words.append("ouvre")
					tokens.append("ouvre")
				if bool(n["long"]):
					words.append("long")
					tokens.append("long")
		"jump":
			words.append("saut")
			tokens.append("saut")
		"crest":
			words.append("bosse")
			tokens.append("bosse")
		"ice":
			words.append("attention verglas")
			tokens.append("verglas")
		"finish":
			words.append("arrivée, à fond !")
			tokens.append("arrivee")


func _distance(n: Dictionary, words: Array, tokens: Array) -> void:
	if String(n["kind"]) == "finish":
		return
	var gap := float(n["gap"])
	if gap < 35.0 or gap > 900.0:
		return
	var d := clampi(int(round(gap / 50.0)) * 50, 50, 300)
	words.append(DIST[d])
	tokens.append(str(d))


func _say(words: Array, tokens: Array) -> void:
	if not enabled:
		return
	if use_samples:
		for t in tokens:
			if samples.has(t):
				queue.append(samples[t])
		if not player.playing:
			_play_next()
	elif use_tts:
		var vol := int(clampf(float(Game.settings["codriver_volume"]) * float(Game.settings["master_volume"]), 0.0, 1.0) * 100.0)
		DisplayServer.tts_speak(", ".join(words), voice, vol, 1.0, float(Game.settings["codriver_rate"]), 0, false)


func _play_next() -> void:
	if queue.is_empty():
		return
	player.stream = queue.pop_front()
	player.volume_db = linear_to_db(maxf(0.001, float(Game.settings["codriver_volume"])))
	player.pitch_scale = float(Game.settings["codriver_rate"])
	player.play()


func stop() -> void:
	queue.clear()
	if player:
		player.stop()
	if use_tts:
		DisplayServer.tts_stop()


static func short_text(n: Dictionary) -> String:
	match String(n["kind"]):
		"turn":
			var s := ""
			if bool(n["hairpin"]):
				s = "ÉPINGLE"
			else:
				s = str(int(n["sev"]))
				if bool(n["tight"]):
					s += " SERRE"
				elif bool(n["opens"]):
					s += " OUVRE"
				if bool(n["long"]):
					s += " LONG"
			return s
		"jump":
			return "SAUT"
		"crest":
			return "BOSSE"
		"ice":
			return "VERGLAS"
		"finish":
			return "ARRIVÉE"
	return ""
