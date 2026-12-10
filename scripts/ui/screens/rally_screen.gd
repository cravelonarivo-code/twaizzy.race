class_name RallyScreen
extends BaseScreen
## Vue d'ensemble du rallye en cours : spéciales, voiture, classement provisoire.


func setup(_params: Dictionary) -> void:
	var m := UiKit.screen_root(self, 0.25)
	var s: Dictionary = Game.session
	var ri := int(s["rally"])
	var r: Dictionary = RallyData.RALLIES[ri]
	var car := CarData.get_car(String(s["car"]))
	Game.main.showroom.show_car(String(s["car"]))
	var v := header(m, String(r["name"]).to_upper())
	v.add_child(UiKit.label("%s · voiture : %s" % [r["subtitle"], car["name"]], 24, UiKit.ACCENT, 6))
	var hb := UiKit.hbox(20)
	hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(hb)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(640, 0)
	panel.add_theme_stylebox_override("panel", UiKit.box(Color(0.08, 0.09, 0.11, 0.9), 18, 18))
	hb.add_child(panel)
	var pv := UiKit.vbox(10)
	panel.add_child(pv)
	var cur := int(s["stage"])
	var results: Array = s["results"]
	for i in r["stages"].size():
		var st: Dictionary = r["stages"][i]
		var row := UiKit.hbox(12)
		var num := UiKit.label("ES%d" % (i + 1), 26, UiKit.ACCENT if i == cur else UiKit.MUTED, 4)
		num.custom_minimum_size = Vector2(70, 0)
		row.add_child(num)
		var col := UiKit.vbox(0)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(UiKit.label(String(st["name"]), 26, UiKit.TEXT if i >= cur else UiKit.MUTED))
		col.add_child(UiKit.label("%s · %.1f km" % [RallyData.conditions_label(st), float(st["length"]) / 1000.0], 18, UiKit.MUTED))
		row.add_child(col)
		if i < results.size():
			row.add_child(UiKit.label(Game.format_time(float(results[i]["player"])), 24, UiKit.GOOD))
		elif i == cur:
			row.add_child(UiKit.label("Prochaine", 22, UiKit.ACCENT))
		pv.add_child(row)
	pv.add_child(UiKit.expand())
	if cur > 0:
		var rows := Game.overall_standings()
		var pos := Game.player_position(rows)
		pv.add_child(UiKit.label("Classement provisoire : %s  (%s)" % [UiKit.ordinal(pos), Game.format_time(float(s["player_total"]))], 24, UiKit.TEXT))
	var dmg: Dictionary = s["damage"]
	var total := (float(dmg["engine"]) + float(dmg["steering"]) + float(dmg["suspension"]) + float(dmg["body"])) * 0.25
	if total > 0.01:
		pv.add_child(UiKit.label("Dégâts de la voiture : %d %%" % int(total * 100.0), 22, UiKit.BAD))
	var go := UiKit.button("Départ de l'ES%d  ›" % (cur + 1), func(): Game.main.start_stage(), 32)
	go.custom_minimum_size = Vector2(0, 80)
	pv.add_child(go)
	go.call_deferred("grab_focus")
	hb.add_child(UiKit.expand())


func go_back() -> void:
	Game.main.goto("title")
