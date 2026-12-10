class_name ServiceScreen
extends BaseScreen
## Assistance entre deux spéciales : réparer contre une pénalité de temps.

var cost := 0


func setup(_params: Dictionary) -> void:
	var m := UiKit.screen_root(self, 0.4)
	var v := header(m, "ASSISTANCE", false)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(620, 0)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	panel.add_theme_stylebox_override("panel", UiKit.box(Color(0.08, 0.09, 0.11, 0.92), 18, 18))
	v.add_child(panel)
	var pv := UiKit.vbox(12)
	panel.add_child(pv)
	var dmg: Dictionary = Game.session["damage"]
	var names := {"engine": "Moteur (puissance)", "steering": "Direction", "suspension": "Suspensions (adhérence)", "body": "Carrosserie"}
	var total := 0.0
	for k in ["engine", "steering", "suspension", "body"]:
		var val := float(dmg[k])
		total += val * 0.25
		var row := UiKit.hbox(12)
		var l := UiKit.label(names[k], 22, UiKit.TEXT)
		l.custom_minimum_size = Vector2(290, 0)
		row.add_child(l)
		var bar := UiKit.bar(val, UiKit.BAD if val > 0.4 else Color(1.0, 0.75, 0.3), 18)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(bar)
		row.add_child(UiKit.label("%d %%" % int(val * 100.0), 22, UiKit.MUTED))
		pv.add_child(row)
	cost = int(ceil(total * 45.0))
	var first: Button
	if total < 0.01:
		pv.add_child(UiKit.label("La voiture est intacte. Bravo !", 26, UiKit.GOOD))
		first = UiKit.button("Continuer  ›", _continue, 28)
		pv.add_child(first)
	else:
		var t := UiKit.label("Les mécaniciens peuvent tout réparer, mais le temps de service dépasse : pénalité de %d s." % cost, 22, UiKit.MUTED)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pv.add_child(t)
		first = UiKit.button("Tout réparer  (+%d s)" % cost, _repair, 28)
		pv.add_child(first)
		pv.add_child(UiKit.button("Repartir sans réparer", _continue, 26))
	first.call_deferred("grab_focus")


func _repair() -> void:
	Game.session["player_total"] = float(Game.session["player_total"]) + cost
	Game.session["damage"] = {"engine": 0.0, "steering": 0.0, "suspension": 0.0, "body": 0.0}
	Game.save_game()
	_continue()


func _continue() -> void:
	Game.main.goto("rally")
