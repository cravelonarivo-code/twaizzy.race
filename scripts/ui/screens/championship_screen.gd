class_name ChampionshipScreen
extends BaseScreen


func setup(_params: Dictionary) -> void:
	var m := UiKit.screen_root(self, 0.35)
	var v := header(m, "CHAMPIONNAT")
	var info := "Termine dans les 3 premiers d'un rallye pour débloquer le suivant."
	if Game.has_active_session():
		info += "\nAttention : commencer un nouveau rallye abandonne celui en cours."
	v.add_child(UiKit.label(info, 22, UiKit.TEXT, 6))
	var hb := UiKit.hbox(16)
	hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(hb)
	var first: Button
	for i in RallyData.RALLIES.size():
		var r: Dictionary = RallyData.RALLIES[i]
		var unlocked := Game.is_rally_unlocked(i)
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", UiKit.box(Color(0.1, 0.11, 0.14, 0.95), 18, 16))
		var cv := UiKit.vbox(8)
		card.add_child(cv)
		var strip := ColorRect.new()
		strip.color = r["color"] if unlocked else Color(0.3, 0.3, 0.32)
		strip.custom_minimum_size = Vector2(0, 10)
		cv.add_child(strip)
		cv.add_child(UiKit.label("Rallye %d" % (i + 1), 20, UiKit.MUTED))
		var name := UiKit.label(String(r["name"]), 28, UiKit.TEXT if unlocked else UiKit.MUTED, 4)
		name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cv.add_child(name)
		cv.add_child(UiKit.label(String(r["subtitle"]), 20, UiKit.ACCENT if unlocked else UiKit.MUTED))
		for st in r["stages"]:
			var l := UiKit.label("• " + String(st["name"]), 18, UiKit.TEXT if unlocked else UiKit.MUTED)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			cv.add_child(l)
		cv.add_child(UiKit.expand())
		var best := Game.best_result(String(r["id"]))
		if not best.is_empty():
			cv.add_child(UiKit.label("Meilleur : %s" % UiKit.ordinal(int(best["pos"])), 22, UiKit.GOOD if int(best["pos"]) <= 3 else UiKit.TEXT))
			cv.add_child(UiKit.label(Game.format_time(float(best["time"])), 20, UiKit.MUTED))
		var btn: Button
		if unlocked:
			btn = UiKit.button("Courir", func(): Game.main.goto("car_select", {"rally": i}), 26)
			if not first:
				first = btn
		else:
			btn = UiKit.button("Verrouillé", func(): pass, 24)
			btn.disabled = true
		cv.add_child(btn)
		hb.add_child(card)
	if first:
		first.call_deferred("grab_focus")


func go_back() -> void:
	Game.main.goto("title")
