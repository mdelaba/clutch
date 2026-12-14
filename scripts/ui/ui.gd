class_name UI
## Chunky arcade UI helpers: theme, buttons, labels, trait chips.

static func box(bg: Color, radius: int = 18, border: Color = Art.INK, bw: int = 4, shadow: int = 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(bw)
	s.border_width_bottom = bw + shadow
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 8
	s.content_margin_bottom = 8 + shadow
	s.anti_aliasing = true
	return s

static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = Art.font(500)
	t.default_font_size = 20
	t.set_color("font_color", "Label", Art.INK)
	for kind in ["normal", "hover", "pressed", "disabled", "focus"]:
		var c := Color("ffd23f")
		match kind:
			"hover": c = Color("ffe070")
			"pressed": c = Color("f0b820")
			"disabled": c = Color("d8d2c8")
		var s: StyleBox = box(c, 14, Art.INK, 4, 5 if kind != "pressed" else 2)
		if kind == "focus":
			s = StyleBoxEmpty.new()
		t.set_stylebox(kind, "Button", s)
	t.set_font("font", "Button", Art.font(650))
	t.set_font_size("font_size", "Button", 21)
	t.set_color("font_color", "Button", Art.INK)
	t.set_color("font_hover_color", "Button", Art.INK)
	t.set_color("font_pressed_color", "Button", Art.INK)
	t.set_color("font_disabled_color", "Button", Color("8a8090"))
	t.set_stylebox("panel", "PanelContainer", box(Art.CREAM, 22))
	t.set_stylebox("panel", "TooltipPanel", box(Art.CREAM, 10, Art.INK, 3, 0))
	t.set_color("font_color", "TooltipLabel", Art.INK)
	t.set_font_size("font_size", "TooltipLabel", 18)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.17, 0.11, 0.18, 0.35)
	sb.set_corner_radius_all(6)
	t.set_stylebox("scroll", "VScrollBar", sb)
	var gr := StyleBoxFlat.new()
	gr.bg_color = Color(0.17, 0.11, 0.18, 0.7)
	gr.set_corner_radius_all(6)
	t.set_stylebox("grabber", "VScrollBar", gr)
	t.set_stylebox("grabber_highlight", "VScrollBar", gr)
	t.set_stylebox("grabber_pressed", "VScrollBar", gr)
	return t

static func label(text: String, size: int = 20, color: Color = Art.INK, weight: int = 500, outline: int = 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", Art.font(weight))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", Art.INK)
	return l

static func button(text: String, cb: Callable, color: Color = Color("ffd23f"), size: int = 21) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_font_override("font", Art.font(650))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, Art.INK)
	b.add_theme_color_override("font_disabled_color", Color("8a8090"))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("disabled", box(Color("d8d2c8"), 14, Art.INK, 4, 5))
	if color != Color("ffd23f"):
		b.add_theme_stylebox_override("normal", box(color, 14, Art.INK, 4, 5))
		b.add_theme_stylebox_override("hover", box(color.lightened(0.15), 14, Art.INK, 4, 5))
		b.add_theme_stylebox_override("pressed", box(color.darkened(0.1), 14, Art.INK, 4, 2))
	b.pressed.connect(func():
		Sfx.play("click")
		cb.call())
	return b

static func icon(allele: String, size: int = 36) -> TextureRect:
	var r := TextureRect.new()
	r.texture = Art.icon(allele)
	r.custom_minimum_size = Vector2(size, size)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	if allele != "unknown":
		r.tooltip_text = "%s (%s)" % [Data.ALLELE_NAMES[allele], Data.TIER_NAMES[Data.tier(allele)]]
	return r

static func hbox(sep: int = 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h

static func vbox(sep: int = 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v

static func card(bg: Color = Color.WHITE, radius: int = 16) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(bg, radius, Art.INK, 3, 4))
	return p

static func spacer(w: float = 0, h: float = 0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	if w == 0:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c

static func clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()

static func coin_text(v: int) -> String:
	return "%s" % Data.fmt(v)
