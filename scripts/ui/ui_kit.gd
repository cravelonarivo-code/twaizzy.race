class_name UiKit
extends RefCounted
## Thème et petites fonctions pour construire l'interface en code.

const ACCENT := Color(1.0, 0.48, 0.10)
const ACCENT_DARK := Color(0.75, 0.32, 0.05)
const BG := Color(0.07, 0.08, 0.10, 0.9)
const PANEL := Color(0.11, 0.12, 0.15, 0.94)
const TEXT := Color(0.96, 0.96, 0.97)
const MUTED := Color(0.65, 0.68, 0.74)
const GOOD := Color(0.30, 0.90, 0.45)
const BAD := Color(1.0, 0.32, 0.30)

static var _theme: Theme
static var _title_font: FontVariation


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font_size = 26
	var normal := _box(Color(0.14, 0.15, 0.19, 0.96), 14)
	normal.border_width_bottom = 4
	normal.border_color = ACCENT_DARK
	var hover := _box(Color(0.20, 0.21, 0.26, 0.98), 14)
	hover.border_width_bottom = 4
	hover.border_color = ACCENT
	var pressed := _box(ACCENT, 14)
	var disabled := _box(Color(0.12, 0.12, 0.14, 0.7), 14)
	var focus := _box(Color(0, 0, 0, 0), 14)
	focus.draw_center = false
	focus.border_width_left = 3
	focus.border_width_right = 3
	focus.border_width_top = 3
	focus.border_width_bottom = 3
	focus.border_color = ACCENT
	for cls in ["Button"]:
		t.set_stylebox("normal", cls, normal)
		t.set_stylebox("hover", cls, hover)
		t.set_stylebox("pressed", cls, pressed)
		t.set_stylebox("hover_pressed", cls, pressed)
		t.set_stylebox("disabled", cls, disabled)
		t.set_stylebox("focus", cls, focus)
		t.set_color("font_color", cls, TEXT)
		t.set_color("font_hover_color", cls, Color(1, 1, 1))
		t.set_color("font_pressed_color", cls, Color(0.08, 0.08, 0.08))
		t.set_color("font_hover_pressed_color", cls, Color(0.08, 0.08, 0.08))
		t.set_color("font_disabled_color", cls, Color(0.5, 0.5, 0.55))
		t.set_font_size("font_size", cls, 28)
	t.set_stylebox("panel", "PanelContainer", _box(PANEL, 18, 22))
	t.set_stylebox("panel", "Panel", _box(PANEL, 18, 22))
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.85))
	# Curseurs plus gros pour le tactile
	var slider := _box(Color(0.25, 0.26, 0.3), 8)
	slider.content_margin_top = 6
	slider.content_margin_bottom = 6
	var fill := _box(ACCENT, 8)
	fill.content_margin_top = 6
	fill.content_margin_bottom = 6
	t.set_stylebox("slider", "HSlider", slider)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	var grab := _circle_texture(38, Color(1, 1, 1))
	t.set_icon("grabber", "HSlider", grab)
	t.set_icon("grabber_highlight", "HSlider", _circle_texture(38, Color(1.0, 0.8, 0.6)))
	var bar_bg := _box(Color(0.22, 0.23, 0.27), 6)
	var bar_fill := _box(ACCENT, 6)
	t.set_stylebox("background", "ProgressBar", bar_bg)
	t.set_stylebox("fill", "ProgressBar", bar_fill)
	t.set_constant("separation", "VBoxContainer", 12)
	t.set_constant("separation", "HBoxContainer", 12)
	var sb := _box(Color(0, 0, 0, 0), 0)
	t.set_stylebox("panel", "ScrollContainer", sb)
	_theme = t
	return t


static func _box(c: Color, radius: int, margin := 16) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	s.content_margin_left = margin + 4
	s.content_margin_right = margin + 4
	s.content_margin_top = margin * 0.7
	s.content_margin_bottom = margin * 0.7
	s.anti_aliasing = true
	return s


static func box(c: Color, radius := 14, margin := 16) -> StyleBoxFlat:
	return _box(c, radius, margin)


static func _circle_texture(size: int, c: Color) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var r := size * 0.5
	for x in size:
		for y in size:
			var d := Vector2(x + 0.5 - r, y + 0.5 - r).length()
			img.set_pixel(x, y, Color(c.r, c.g, c.b, clampf(r - d, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


static func title_font() -> FontVariation:
	if _title_font:
		return _title_font
	var f := FontVariation.new()
	f.base_font = ThemeDB.fallback_font
	f.variation_embolden = 1.1
	f.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.22, 1), Vector2.ZERO)
	f.spacing_glyph = 2
	_title_font = f
	return f


static func label(text: String, size := 26, color := TEXT, outline := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
	return l


static func title(text: String, size := 64, color := TEXT) -> Label:
	var l := label(text, size, color, 10)
	l.add_theme_font_override("font", title_font())
	return l


static func button(text: String, cb: Callable, size := 28) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.pressed.connect(cb)
	b.custom_minimum_size = Vector2(0, 64)
	return b


static func panel(content: Control = null) -> PanelContainer:
	var p := PanelContainer.new()
	if content:
		p.add_child(content)
	return p


static func vbox(sep := 12) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func hbox(sep := 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func spacer(h := 0.0, w := 0.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	return c


static func expand() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


static func bar(value: float, color := ACCENT, height := 14.0) -> ProgressBar:
	var p := ProgressBar.new()
	p.min_value = 0.0
	p.max_value = 1.0
	p.value = value
	p.show_percentage = false
	p.custom_minimum_size = Vector2(0, height)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("fill", _box(color, 6))
	return p


static func ordinal(n: int) -> String:
	return "1er" if n == 1 else "%de" % n


## Écran plein avec marge, fond sombre semi-transparent optionnel.
static func screen_root(ctrl: Control, dim := 0.0) -> MarginContainer:
	ctrl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ctrl.theme = theme()
	if dim > 0.0:
		var bg := ColorRect.new()
		bg.color = Color(0, 0, 0, dim)
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ctrl.add_child(bg)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 36 if side in ["left", "right"] else 24)
	ctrl.add_child(m)
	return m


## Marges de sécurité (encoche, coins arrondis) en coordonnées de l'interface : x=gauche, y=haut, z=droite, w=bas.
static func safe_margins(ctrl: Control) -> Vector4:
	if not OS.has_feature("mobile"):
		return Vector4.ZERO
	var safe := DisplayServer.get_display_safe_area()
	var win := DisplayServer.window_get_size()
	if win.x <= 0 or safe.size.x <= 0:
		return Vector4.ZERO
	var vis := ctrl.get_viewport_rect().size
	var k := vis.x / float(win.x)
	return Vector4(safe.position.x * k, safe.position.y * k, (win.x - safe.end.x) * k, (win.y - safe.end.y) * k)
