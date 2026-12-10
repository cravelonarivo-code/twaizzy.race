class_name SettingsScreen
extends BaseScreen
## Réglages : direction (inclinaison), aides, caméra, graphismes, sons, copilote.

var overlay := false
var indicator: SteerIndicator
var tilt_info: Label
var reset_confirm := false
var rows_box: VBoxContainer


func setup(_params: Dictionary) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var m := UiKit.screen_root(self, 0.82 if overlay else 0.5)
	var v := header(m, "RÉGLAGES")
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	rows_box = UiKit.vbox(14)
	rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows_box)
	_build()


func _build() -> void:
	for c in rows_box.get_children():
		c.queue_free()
	var s: Dictionary = Game.settings
	_section("Direction")
	_choice("Mode de direction", "steer_mode", [["tilt", "Inclinaison"], ["buttons", "Boutons"]])
	_slider("Braquage maximal à (degrés d'inclinaison)", "tilt_range", 10.0, 40.0, 1.0)
	_toggle("Inverser l'inclinaison", "tilt_invert")
	var cal := UiKit.hbox(12)
	var cb := UiKit.button("Calibrer (position neutre)", _calibrate, 24)
	cal.add_child(cb)
	indicator = SteerIndicator.new()
	indicator.custom_minimum_size = Vector2(300, 34)
	indicator.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cal.add_child(indicator)
	tilt_info = UiKit.label("", 20, UiKit.MUTED)
	cal.add_child(tilt_info)
	rows_box.add_child(cal)
	_hint("Tiens le téléphone comme tu joues puis appuie sur Calibrer. Penche-le à droite : le curseur doit aller à droite, sinon active « Inverser ».")
	_section("Aides au pilotage")
	_toggle("Accélération automatique", "auto_throttle")
	_toggle("Aide anti-tête-à-queue", "assist")
	_section("Affichage")
	_choice("Caméra", "camera", [[0, "Poursuite"], [1, "Capot"]])
	_choice("Qualité graphique", "quality", [[0, "Basse"], [1, "Moyenne"], [2, "Haute"]])
	_hint("Si le jeu saccade, choisis Basse. Les changements s'appliquent à la prochaine spéciale.")
	_toggle("Afficher les images par seconde (FPS)", "show_fps")
	_toggle("Afficher les notes du copilote", "show_notes")
	_section("Son")
	_slider("Volume général", "master_volume", 0.0, 1.0, 0.05)
	_slider("Volume du moteur", "engine_volume", 0.0, 1.0, 0.05)
	_toggle("Copilote vocal", "codriver_on")
	_slider("Volume du copilote", "codriver_volume", 0.0, 1.0, 0.05)
	_slider("Débit de la voix", "codriver_rate", 0.8, 1.7, 0.05)
	if not overlay:
		_section("Progression")
		var rb := UiKit.button("Effacer la progression", _reset_progress, 24)
		rb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		rows_box.add_child(rb)


func _section(text: String) -> void:
	rows_box.add_child(UiKit.spacer(6))
	rows_box.add_child(UiKit.label(text.to_upper(), 24, UiKit.ACCENT, 4))


func _hint(text: String) -> void:
	var l := UiKit.label(text, 19, UiKit.MUTED)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows_box.add_child(l)


func _row(text: String) -> HBoxContainer:
	var h := UiKit.hbox(16)
	var l := UiKit.label(text, 24, UiKit.TEXT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.add_child(l)
	rows_box.add_child(h)
	return h


func _toggle(text: String, key: String) -> void:
	var h := _row(text)
	var b := Button.new()
	b.toggle_mode = true
	b.button_pressed = bool(Game.settings[key])
	b.text = "OUI" if b.button_pressed else "NON"
	b.custom_minimum_size = Vector2(150, 60)
	b.toggled.connect(func(on: bool):
		b.text = "OUI" if on else "NON"
		Game.set_setting(key, on))
	h.add_child(b)


func _choice(text: String, key: String, options: Array) -> void:
	var h := _row(text)
	var group := ButtonGroup.new()
	for o in options:
		var val = o[0]
		var b := Button.new()
		b.text = String(o[1])
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(170, 60)
		b.button_pressed = Game.settings[key] == val
		b.pressed.connect(func(): Game.set_setting(key, val))
		h.add_child(b)


func _slider(text: String, key: String, mn: float, mx: float, step: float) -> void:
	var h := _row(text)
	var sl := HSlider.new()
	sl.min_value = mn
	sl.max_value = mx
	sl.step = step
	sl.value = float(Game.settings[key])
	sl.custom_minimum_size = Vector2(300, 50)
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var val := UiKit.label("", 22, UiKit.MUTED)
	val.custom_minimum_size = Vector2(70, 0)
	var fmt := func(x: float) -> String:
		if mx <= 1.0:
			return "%d %%" % int(round(x * 100.0))
		if key == "codriver_rate":
			return ("×%.2f" % x).replace(".", ",")
		return "%d°" % int(x)
	val.text = fmt.call(sl.value)
	sl.value_changed.connect(func(x: float):
		val.text = fmt.call(x)
		Game.set_setting(key, x))
	h.add_child(sl)
	h.add_child(val)


func _calibrate() -> void:
	var raw := CarInput.read_tilt()
	if is_nan(raw):
		tilt_info.text = "Pas de capteur"
		return
	Game.set_setting("tilt_offset", raw)
	tilt_info.text = "Calibré !"


func _reset_progress() -> void:
	if not reset_confirm:
		reset_confirm = true
		_hint("Appuie encore une fois pour confirmer : toute la progression sera effacée.")
		return
	Game.progress = {"unlocked": 1, "best": {}, "stage_best": {}}
	Game.session = {}
	Game.save_game()
	Game.main.goto("title")


func _process(_dt: float) -> void:
	if not indicator:
		return
	var raw := CarInput.read_tilt()
	if is_nan(raw):
		indicator.value = 0.0
		if tilt_info.text == "":
			tilt_info.text = "Pas de capteur"
	else:
		indicator.value = CarInput.tilt_to_steer(raw)
	indicator.queue_redraw()


func go_back() -> void:
	if overlay:
		queue_free()
	else:
		Game.main.goto("title")
