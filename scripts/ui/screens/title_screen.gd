class_name TitleScreen
extends BaseScreen


func setup(_params: Dictionary) -> void:
	var m := UiKit.screen_root(self)
	var hb := UiKit.hbox(0)
	m.add_child(hb)
	var v := UiKit.vbox(10)
	v.custom_minimum_size = Vector2(480, 0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_child(v)
	hb.add_child(UiKit.expand())
	var t1 := UiKit.title("TWAIZZY", 84, UiKit.TEXT)
	v.add_child(t1)
	var t2 := UiKit.title("RACE", 84, UiKit.ACCENT)
	v.add_child(t2)
	v.add_child(UiKit.label("Championnat de rallye", 28, UiKit.MUTED, 4))
	v.add_child(UiKit.spacer(6))
	var first: Button
	if Game.has_active_session():
		var r: Dictionary = RallyData.RALLIES[int(Game.session["rally"])]
		first = UiKit.button("Continuer : " + String(r["name"]), func(): Game.main.goto("rally"))
		v.add_child(first)
	var champ := UiKit.button("Championnat", func(): Game.main.goto("championship"))
	v.add_child(champ)
	if not first:
		first = champ
	v.add_child(UiKit.button("Réglages", func(): Game.main.goto("settings")))
	v.add_child(UiKit.button("Comment jouer", func(): Game.main.goto("howto")))
	if not OS.has_feature("web"):
		v.add_child(UiKit.button("Quitter", func(): get_tree().quit()))
	v.add_child(UiKit.label("Version %s" % ProjectSettings.get_setting("application/config/version", "1.0"), 18, UiKit.MUTED))
	first.call_deferred("grab_focus")


func go_back() -> void:
	get_tree().quit()
