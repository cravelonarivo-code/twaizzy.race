class_name StageResultsScreen
extends BaseScreen
## Résultats d'une spéciale et classement général provisoire.


func setup(params: Dictionary) -> void:
	var m := UiKit.screen_root(self, 0.55)
	var result: Dictionary = params["result"]
	var stage_rows: Array = params["rows"]
	var r: Dictionary = RallyData.RALLIES[int(Game.session["rally"])]
	var stage_name: String = params.get("stage_name", "")
	var v := header(m, "ES%d · %s" % [int(Game.session["stage"]), stage_name], false)
	var hb := UiKit.hbox(20)
	hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(hb)
	hb.add_child(_table("Classement de la spéciale", stage_rows))
	hb.add_child(_table("Classement général", Game.overall_standings()))
	var foot := UiKit.hbox(16)
	var pen := float(result["penalty"])
	var info := "Ton temps : %s" % Game.format_time(float(result["time"]))
	if pen > 0.0:
		info += "  (dont %d s de pénalités)" % int(pen)
	var il := UiKit.label(info, 24, UiKit.TEXT)
	il.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(il)
	var btn: Button
	if Game.is_rally_finished():
		btn = UiKit.button("Résultats du rallye  ›", func(): Game.main.goto("rally_results", Game.finish_rally()), 28)
	else:
		btn = UiKit.button("Assistance  ›", func(): Game.main.goto("service"), 28)
	btn.custom_minimum_size = Vector2(320, 72)
	foot.add_child(btn)
	v.add_child(foot)
	btn.call_deferred("grab_focus")


func _table(title_text: String, rows: Array) -> Control:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UiKit.box(Color(0.08, 0.09, 0.11, 0.92), 18, 14))
	var v := UiKit.vbox(4)
	panel.add_child(v)
	v.add_child(UiKit.label(title_text, 24, UiKit.ACCENT))
	var leader := float(rows[0]["time"])
	for i in rows.size():
		var row: Dictionary = rows[i]
		var me: bool = row["player"]
		var h := UiKit.hbox(8)
		var col := UiKit.ACCENT if me else UiKit.TEXT
		var p := UiKit.label("%d." % (i + 1), 21, col)
		p.custom_minimum_size = Vector2(36, 0)
		h.add_child(p)
		var n := UiKit.label(String(row["name"]), 21, col)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.clip_text = true
		h.add_child(n)
		var t := UiKit.label(Game.format_time(float(row["time"])) if i == 0 else Game.format_gap(float(row["time"]) - leader), 21, col)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		t.custom_minimum_size = Vector2(120, 0)
		h.add_child(t)
		v.add_child(h)
	return panel
