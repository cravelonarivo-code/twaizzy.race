class_name Hud
extends CanvasLayer
## Interface de course : chrono, vitesse, rapport, notes du copilote,
## progression, dégâts, pédales tactiles et menu pause.

signal pause_pressed
signal camera_pressed
signal reset_pressed
signal resume_pressed
signal restart_pressed
signal abandon_pressed

var root: Control
var time_label: Label
var fps_label: Label
var _fps_timer := 0.0
var penalty_label: Label
var speed_label: Label
var gear_label: Label
var rpm_bar: ProgressBar
var damage_label: Label
var progress: Control
var note_panel: PanelContainer
var note_icon: NoteIcon
var note_text: Label
var center_label: Label
var sub_label: Label
var msg_label: Label
var reset_btn: Button
var steer_ind: SteerIndicator
var loading: Control
var loading_label: Label
var pause_menu: Control
var touch: TouchControls
var top_left: VBoxContainer
var _msg_timer := 0.0
var _note_timer := 0.0
var _center_timer := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 5
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiKit.theme()
	add_child(root)
	touch = TouchControls.new()
	root.add_child(touch)
	_build_top()
	_build_bottom()
	_build_center()
	_build_pause()
	_build_loading()
	root.resized.connect(_apply_safe_area)
	_apply_safe_area()


func _apply_safe_area() -> void:
	var m := UiKit.safe_margins(root)
	top_left.offset_left = 24 + m.x
	top_left.offset_top = 14 + m.y


func _build_top() -> void:
	top_left = UiKit.vbox(0)
	top_left.position = Vector2(24, 14)
	top_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_left)
	time_label = UiKit.label("0:00,00", 50, UiKit.TEXT, 10)
	time_label.add_theme_font_override("font", UiKit.title_font())
	top_left.add_child(time_label)
	penalty_label = UiKit.label("", 24, UiKit.BAD, 6)
	top_left.add_child(penalty_label)
	damage_label = UiKit.label("", 22, UiKit.MUTED, 6)
	top_left.add_child(damage_label)
	fps_label = UiKit.label("", 20, UiKit.MUTED, 6)
	top_left.add_child(fps_label)
	# Progression de la spéciale
	progress = StageProgress.new()
	progress.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	progress.offset_left = -260
	progress.offset_right = 260
	progress.offset_top = 10
	progress.offset_bottom = 34
	root.add_child(progress)
	# Note du copilote
	note_panel = PanelContainer.new()
	note_panel.add_theme_stylebox_override("panel", UiKit.box(Color(0.05, 0.06, 0.08, 0.78), 18, 10))
	note_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	note_panel.offset_left = -170
	note_panel.offset_right = 170
	note_panel.offset_top = 44
	note_panel.offset_bottom = 170
	note_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hb := UiKit.hbox(10)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	note_icon = NoteIcon.new()
	note_icon.custom_minimum_size = Vector2(110, 110)
	hb.add_child(note_icon)
	note_text = UiKit.label("", 40, UiKit.TEXT, 8)
	note_text.add_theme_font_override("font", UiKit.title_font())
	note_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hb.add_child(note_text)
	note_panel.add_child(hb)
	note_panel.visible = false
	root.add_child(note_panel)
	# Boutons pause / caméra
	var tr := UiKit.hbox(14)
	tr.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	tr.offset_left = -260
	tr.offset_right = -24
	tr.offset_top = 14
	tr.offset_bottom = 84
	tr.alignment = BoxContainer.ALIGNMENT_END
	var cam := UiKit.button("CAM", func(): camera_pressed.emit(), 24)
	cam.custom_minimum_size = Vector2(100, 70)
	cam.focus_mode = Control.FOCUS_NONE
	tr.add_child(cam)
	var pause := UiKit.button("II", func(): pause_pressed.emit(), 30)
	pause.custom_minimum_size = Vector2(90, 70)
	pause.focus_mode = Control.FOCUS_NONE
	tr.add_child(pause)
	root.add_child(tr)
	# Bouton replacer
	reset_btn = UiKit.button("REPLACER LA VOITURE  (+5 s)", func(): reset_pressed.emit(), 26)
	reset_btn.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	reset_btn.offset_left = -230
	reset_btn.offset_right = 230
	reset_btn.offset_top = 186
	reset_btn.offset_bottom = 262
	reset_btn.focus_mode = Control.FOCUS_NONE
	reset_btn.visible = false
	root.add_child(reset_btn)


func _build_bottom() -> void:
	var box := UiKit.vbox(0)
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	box.offset_left = -150
	box.offset_right = 150
	box.offset_top = -150
	box.offset_bottom = -12
	box.alignment = BoxContainer.ALIGNMENT_END
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	steer_ind = SteerIndicator.new()
	steer_ind.custom_minimum_size = Vector2(300, 26)
	box.add_child(steer_ind)
	var hb := UiKit.hbox(14)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	speed_label = UiKit.label("0", 64, UiKit.TEXT, 10)
	speed_label.add_theme_font_override("font", UiKit.title_font())
	speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	speed_label.custom_minimum_size = Vector2(130, 0)
	hb.add_child(speed_label)
	var unit := UiKit.vbox(0)
	unit.add_child(UiKit.label("km/h", 20, UiKit.MUTED, 4))
	gear_label = UiKit.label("1", 40, UiKit.ACCENT, 8)
	unit.add_child(gear_label)
	hb.add_child(unit)
	box.add_child(hb)
	rpm_bar = UiKit.bar(0.2, UiKit.ACCENT, 10)
	box.add_child(rpm_bar)
	root.add_child(box)


func _build_center() -> void:
	center_label = UiKit.title("", 120, UiKit.TEXT)
	center_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	center_label.offset_left = -400
	center_label.offset_right = 400
	center_label.offset_top = -120
	center_label.offset_bottom = 30
	root.add_child(center_label)
	sub_label = UiKit.label("", 30, UiKit.TEXT, 8)
	sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	sub_label.offset_left = -500
	sub_label.offset_right = 500
	sub_label.offset_top = 30
	sub_label.offset_bottom = 120
	root.add_child(sub_label)
	msg_label = UiKit.label("", 40, UiKit.TEXT, 10)
	msg_label.add_theme_font_override("font", UiKit.title_font())
	msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	msg_label.offset_left = -400
	msg_label.offset_right = 400
	msg_label.offset_top = -200
	msg_label.offset_bottom = -140
	root.add_child(msg_label)


func _build_pause() -> void:
	pause_menu = Control.new()
	pause_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_menu.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_menu.add_child(center)
	var v := UiKit.vbox(16)
	v.custom_minimum_size = Vector2(480, 0)
	var t := UiKit.title("PAUSE", 64)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	v.add_child(UiKit.button("Reprendre", func(): resume_pressed.emit()))
	v.add_child(UiKit.button("Recommencer la spéciale", func(): restart_pressed.emit()))
	v.add_child(UiKit.button("Réglages", _open_settings))
	v.add_child(UiKit.button("Abandonner le rallye", func(): abandon_pressed.emit()))
	center.add_child(v)
	pause_menu.visible = false
	root.add_child(pause_menu)


func _open_settings() -> void:
	var s := SettingsScreen.new()
	s.overlay = true
	root.add_child(s)
	s.setup({})


func _build_loading() -> void:
	loading = ColorRect.new()
	(loading as ColorRect).color = Color(0.04, 0.045, 0.06)
	loading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	loading.add_child(center)
	var v := UiKit.vbox(10)
	loading_label = UiKit.title("", 56)
	loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(loading_label)
	var l := UiKit.label("Préparation de la spéciale…", 28, UiKit.MUTED)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	center.add_child(v)
	root.add_child(loading)


func show_loading(title_text: String) -> void:
	loading_label.text = title_text
	loading.visible = true


func hide_loading() -> void:
	loading.visible = false


func set_paused(p: bool) -> void:
	pause_menu.visible = p
	touch.visible = not p
	if p:
		touch.release_all()


func show_center(text: String, sub := "", duration := 1.0, color := UiKit.TEXT) -> void:
	center_label.text = text
	center_label.add_theme_color_override("font_color", color)
	sub_label.text = sub
	_center_timer = duration


func show_message(text: String, color := UiKit.TEXT, duration := 2.2) -> void:
	msg_label.text = text
	msg_label.add_theme_color_override("font_color", color)
	_msg_timer = duration


func show_note(n: Dictionary, text: String) -> void:
	if not bool(Game.settings["show_notes"]):
		return
	note_icon.note = n
	note_icon.queue_redraw()
	note_text.text = text
	note_panel.visible = true
	_note_timer = 2.6


func update_hud(car: RallyCar, t: float, penalty: float, s_frac: float, splits: Array, steer: float) -> void:
	time_label.text = Game.format_time(t)
	penalty_label.text = ("Pénalités : +%d s" % int(penalty)) if penalty > 0.0 else ""
	speed_label.text = str(int(round(car.speed_kmh)))
	gear_label.text = car.gear_label()
	rpm_bar.value = clampf(car.rpm / float(car.data["redline"]), 0.0, 1.0)
	var dmg := car.total_damage()
	if dmg > 0.02:
		damage_label.text = "Dégâts : %d %%" % int(dmg * 100.0)
		damage_label.add_theme_color_override("font_color", UiKit.BAD if dmg > 0.4 else Color(1.0, 0.75, 0.3))
	else:
		damage_label.text = ""
	(progress as StageProgress).frac = s_frac
	(progress as StageProgress).splits = splits
	progress.queue_redraw()
	steer_ind.value = steer
	steer_ind.queue_redraw()


func _process(dt: float) -> void:
	_fps_timer -= dt
	if _fps_timer <= 0.0:
		_fps_timer = 0.5
		fps_label.text = ("%d FPS" % Engine.get_frames_per_second()) if bool(Game.settings["show_fps"]) else ""
	if _msg_timer > 0.0:
		_msg_timer -= dt
		if _msg_timer <= 0.0:
			msg_label.text = ""
	if _note_timer > 0.0:
		_note_timer -= dt
		if _note_timer <= 0.0:
			note_panel.visible = false
	if _center_timer > 0.0:
		_center_timer -= dt
		if _center_timer <= 0.0:
			center_label.text = ""
			sub_label.text = ""
