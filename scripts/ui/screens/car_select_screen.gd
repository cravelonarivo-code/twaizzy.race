class_name CarSelectScreen
extends BaseScreen

var rally_index := 0
var selected := ""
var details: VBoxContainer
var car_buttons := {}


func setup(params: Dictionary) -> void:
	rally_index = int(params.get("rally", 0))
	var m := UiKit.screen_root(self)
	var v := header(m, "CHOIX DE LA VOITURE")
	var r: Dictionary = RallyData.RALLIES[rally_index]
	v.add_child(UiKit.label(String(r["name"]) + " · " + String(r["subtitle"]), 24, UiKit.ACCENT, 6))
	var hb := UiKit.hbox(16)
	hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(hb)
	var list := UiKit.vbox(10)
	list.custom_minimum_size = Vector2(250, 0)
	hb.add_child(list)
	for c in CarData.CARS:
		var id: String = c["id"]
		var b := UiKit.button(String(c["name"]), func(): _select(id), 24)
		if not Game.is_car_unlocked(c):
			b.text = String(c["name"]) + "  (verr.)"
		b.toggle_mode = true
		list.add_child(b)
		car_buttons[id] = b
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(430, 0)
	panel.add_theme_stylebox_override("panel", UiKit.box(Color(0.08, 0.09, 0.11, 0.88), 18, 18))
	hb.add_child(panel)
	details = UiKit.vbox(8)
	panel.add_child(details)
	hb.add_child(UiKit.expand())
	var start_id := "fenix"
	if Game.has_active_session():
		start_id = String(Game.session.get("car", "fenix"))
	_select(start_id)
	(car_buttons[start_id] as Button).call_deferred("grab_focus")


func _select(id: String) -> void:
	selected = id
	for k in car_buttons.keys():
		(car_buttons[k] as Button).set_pressed_no_signal(k == id)
	var c := CarData.get_car(id)
	Game.main.showroom.show_car(id)
	for ch in details.get_children():
		ch.queue_free()
	details.add_child(UiKit.title(String(c["name"]), 40))
	var drive := {"FWD": "Traction (roues avant)", "RWD": "Propulsion (roues arrière)", "AWD": "4 roues motrices"}
	details.add_child(UiKit.label("%s · %d ch · %d kg" % [c["category"], int(c["power_hp"]), int(c["mass"])], 22, UiKit.ACCENT))
	details.add_child(UiKit.label(drive[c["drive"]] + (" · turbo" if c["turbo"] else ""), 20, UiKit.MUTED))
	var d := UiKit.label(String(c["description"]), 20, UiKit.TEXT)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.add_child(d)
	var names := {"puissance": "Puissance", "adherence": "Adhérence", "maniabilite": "Maniabilité", "freinage": "Freinage"}
	for key in ["puissance", "adherence", "maniabilite", "freinage"]:
		var row := UiKit.hbox(10)
		var l := UiKit.label(names[key], 20, UiKit.MUTED)
		l.custom_minimum_size = Vector2(140, 0)
		row.add_child(l)
		var bar := UiKit.bar(float(c["stats"][key]), UiKit.ACCENT, 16)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(bar)
		details.add_child(row)
	details.add_child(UiKit.expand())
	if Game.is_car_unlocked(c):
		details.add_child(UiKit.button("Choisir cette voiture", _confirm, 28))
	else:
		var lk := UiKit.label(CarData.unlock_text(String(c["unlock"])), 22, UiKit.BAD)
		lk.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		details.add_child(lk)


func _confirm() -> void:
	Game.start_rally(rally_index, selected)
	Game.main.goto("rally")


func go_back() -> void:
	Game.main.goto("championship")
