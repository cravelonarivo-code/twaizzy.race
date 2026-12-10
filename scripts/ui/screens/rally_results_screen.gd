class_name RallyResultsScreen
extends BaseScreen
## Fin de rallye : position finale et déblocages.


func setup(params: Dictionary) -> void:
	var m := UiKit.screen_root(self, 0.5)
	var pos := int(params.get("pos", 8))
	var rows: Array = params.get("rows", [])
	var r: Dictionary = RallyData.RALLIES[int(Game.session.get("rally", 0))]
	var v := UiKit.vbox(10)
	m.add_child(v)
	var big := UiKit.title(UiKit.ordinal(pos), 110, UiKit.ACCENT if pos <= 3 else UiKit.TEXT)
	v.add_child(big)
	var msg := "Tu remportes le %s !" % r["name"] if pos == 1 else ("Podium au %s !" % r["name"] if pos <= 3 else "Tu termines %s du %s." % [UiKit.ordinal(pos), r["name"]])
	v.add_child(UiKit.label(msg, 32, UiKit.TEXT, 6))
	var leader := float(rows[0]["time"]) if rows.size() > 0 else 0.0
	for i in mini(rows.size(), 5):
		var row: Dictionary = rows[i]
		var txt := "%d. %s — %s" % [i + 1, row["name"], Game.format_time(float(row["time"])) if i == 0 else Game.format_gap(float(row["time"]) - leader)]
		v.add_child(UiKit.label(txt, 24, UiKit.ACCENT if row["player"] else UiKit.MUTED))
	if String(params.get("new_rally", "")) != "":
		v.add_child(UiKit.label("Nouveau rallye débloqué : " + String(params["new_rally"]), 26, UiKit.GOOD, 4))
	for c in params.get("new_cars", []):
		v.add_child(UiKit.label("Nouvelle voiture débloquée : " + String(c), 26, UiKit.GOOD, 4))
	if pos > 3 and String(params.get("new_rally", "")) == "":
		v.add_child(UiKit.label("Termine dans les 3 premiers pour débloquer le rallye suivant.", 22, UiKit.MUTED))
	v.add_child(UiKit.spacer(10))
	var b := UiKit.button("Retour au championnat", func(): Game.main.goto("championship"), 28)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.custom_minimum_size = Vector2(420, 72)
	v.add_child(b)
	b.call_deferred("grab_focus")


func go_back() -> void:
	Game.main.goto("championship")
