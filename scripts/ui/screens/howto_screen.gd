class_name HowToScreen
extends BaseScreen


func setup(_params: Dictionary) -> void:
	var m := UiKit.screen_root(self, 0.6)
	var v := header(m, "COMMENT JOUER")
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var box := UiKit.vbox(12)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	var parts := [
		["Diriger", "Tiens le téléphone à l'horizontale, comme un volant, et penche-le à gauche ou à droite. Le réglage de sensibilité et la calibration sont dans Réglages."],
		["Pédales", "GAZ à droite. FREIN et FREIN À MAIN à gauche. Garde FREIN appuyé à l'arrêt pour passer la marche arrière."],
		["Frein à main", "Bloque les roues arrière : parfait pour faire pivoter la voiture dans les épingles."],
		["Copilote", "Il annonce les virages avant d'y arriver : la direction, puis la cotation de 1 (épingle, très lent) à 6 (presque à fond). « Serre » : le virage se referme. « Ouvre » : il s'ouvre. Le nombre qui suit est la distance jusqu'à la note suivante, « et » si elle arrive tout de suite."],
		["Surfaces", "L'asphalte accroche beaucoup, la terre glisse, la neige encore plus. Attention au verglas et à la pluie !"],
		["Dégâts", "Les chocs abîment le moteur, la direction et les suspensions. Entre deux spéciales, tu peux tout réparer contre une pénalité de temps."],
		["Sortie de route", "Si tu es bloqué ou sur le toit, le bouton REPLACER apparaît (+5 s de pénalité)."],
		["Championnat", "4 rallyes de 3 spéciales. Termine dans les 3 premiers pour débloquer le suivant. Gagne pour débloquer de nouvelles voitures."],
		["Manette et clavier", "Une manette Bluetooth fonctionne aussi : stick gauche, gâchettes, B/X pour le frein à main. Au clavier : flèches, Espace, C (caméra), R (replacer), Échap (pause)."],
	]
	for p in parts:
		box.add_child(UiKit.label(String(p[0]), 26, UiKit.ACCENT, 4))
		var l := UiKit.label(String(p[1]), 22, UiKit.TEXT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(l)


func go_back() -> void:
	Game.main.goto("title")
