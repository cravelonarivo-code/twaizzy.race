class_name BaseScreen
extends Control
## Base des écrans de menu.


func setup(_params: Dictionary) -> void:
	pass


func go_back() -> void:
	pass


## Barre de titre avec bouton retour.
func header(m: Control, text: String, back := true) -> VBoxContainer:
	var v := UiKit.vbox(16)
	m.add_child(v)
	var h := UiKit.hbox(20)
	if back:
		var b := UiKit.button("Retour", go_back, 26)
		b.custom_minimum_size = Vector2(170, 64)
		h.add_child(b)
	var t := UiKit.title(text, 52)
	h.add_child(t)
	v.add_child(h)
	return v
