class_name Ranch
extends Node2D
## The playfield: the floating island of pens, the nest and the incubators. Everything the
## simulation does is animated here so the player can watch it happen.

signal picked(id: int)
signal nest_pressed
signal buy_pen

const SLOT_COLS := [175.0, 405.0, 635.0, 865.0]
const SLOT_ROWS := [250.0, 385.0, 520.0]
## Pens unlock from the middle outward so the island visibly grows.
const SLOT_ORDER := [Vector2i(1, 0), Vector2i(2, 0), Vector2i(1, 1), Vector2i(2, 1), Vector2i(0, 1), Vector2i(3, 1),
	Vector2i(0, 0), Vector2i(3, 0), Vector2i(1, 2), Vector2i(2, 2), Vector2i(0, 2), Vector2i(3, 2)]
const PLOT_SCALE := 0.78
const DECK_Y := 640.0
const NEST_POS := Vector2(240, 760)
const NEST_SEATS := [Vector2(170, 752), Vector2(310, 752)]
const INC_X := [560.0, 760.0, 960.0]
const INC_Y := 820.0

var w: World
var views := {}            # dragon id -> DragonView
## While the game is paused, dragons stop moving (their tweens are bound to them, so those stop too).
var frozen := false:
	set(v):
		frozen = v
		for id: int in views:
			(views[id] as Node).process_mode = _dragon_mode()

func _dragon_mode() -> ProcessMode:
	return PROCESS_MODE_DISABLED if frozen else PROCESS_MODE_INHERIT
var eggs := {}             # incubator index -> EggView
var hold := {}             # dragon id -> time to stay put (after breeding)
var plots := []            # Node2D per unlocked pen
var ghost: Node2D
var selected := -1
var _clouds: Array[Sprite2D] = []
var _inc_nodes: Array[Node2D] = []
var _rings: Node2D
var _fx: Node2D
var _labels: Node2D

func setup(world: World) -> void:
	w = world
	for c in get_children():
		c.queue_free()
	views.clear()
	eggs.clear()
	plots.clear()
	_inc_nodes.clear()
	_clouds.clear()
	var sky := Sprite2D.new()
	sky.texture = Art.tex("sky")
	sky.centered = false
	sky.z_index = -20
	add_child(sky)
	for i in 5:
		var c := Sprite2D.new()
		c.texture = Art.tex("cloud")
		c.position = Vector2(randf_range(0, 1600), randf_range(90, 330))
		var s := randf_range(0.45, 0.9)
		c.scale = Vector2(s, s)
		c.modulate.a = 0.85
		c.z_index = -19
		add_child(c)
		_clouds.append(c)
	var deck := Deck.new()
	deck.z_index = 10
	add_child(deck)
	var nest := Sprite2D.new()
	nest.texture = Art.tex("nest")
	nest.position = NEST_POS
	nest.scale = Vector2(0.85, 0.85)
	nest.z_index = 11
	add_child(nest)
	_labels = Node2D.new()
	_labels.z_index = 30
	add_child(_labels)
	var nl := UI.label("NEST", 22, Color.WHITE, 700, 8)
	nl.position = NEST_POS + Vector2(-34, 52)
	_labels.add_child(nl)
	var il := UI.label("INCUBATORS", 22, Color.WHITE, 700, 8)
	il.position = Vector2(INC_X[0] - 72, INC_Y + 2)
	_labels.add_child(il)
	_rings = Node2D.new()
	_rings.z_index = 14
	_rings.draw.connect(_draw_rings.bind(_rings))
	add_child(_rings)
	_fx = Node2D.new()
	_fx.z_index = 40
	add_child(_fx)
	rebuild_plots()
	rebuild_incubators()
	sync(true)

func slot_pos(i: int) -> Vector2:
	var s: Vector2i = SLOT_ORDER[i]
	return Vector2(SLOT_COLS[s.x], SLOT_ROWS[s.y])

func slot_row(i: int) -> int:
	return (SLOT_ORDER[i] as Vector2i).y

func rebuild_plots() -> void:
	for p: Node2D in plots:
		p.queue_free()
	plots.clear()
	if ghost:
		ghost.queue_free()
		ghost = null
	for i in w.pens.size():
		plots.append(_make_plot(i, false))
	if w.pens.size() < Data.MAX_PENS:
		ghost = _make_plot(w.pens.size(), true)

func _make_plot(i: int, is_ghost: bool) -> Node2D:
	var n := Node2D.new()
	n.position = slot_pos(i)
	n.z_index = slot_row(i) * 2
	add_child(n)
	var off := -Vector2(130, 96) * PLOT_SCALE
	for t in (["plot_ghost"] if is_ghost else ["plot", "fence"]):
		var s := Sprite2D.new()
		s.texture = Art.tex(t)
		s.centered = false
		s.position = off
		s.scale = Vector2(PLOT_SCALE, PLOT_SCALE)
		n.add_child(s)
	if is_ghost:
		var cost := w.upgrade_cost("pen")
		var b := UI.button("+ Pen  %s" % Data.fmt(cost), func(): buy_pen.emit(), Color("9ff0a8"), 19)
		b.position = Vector2(-72, -24)
		b.custom_minimum_size = Vector2(144, 0)
		n.add_child(b)
	return n

func rebuild_incubators() -> void:
	for n in _inc_nodes:
		n.queue_free()
	_inc_nodes.clear()
	for e: EggView in eggs.values():
		e.queue_free()
	eggs.clear()
	for i in w.incubators.size():
		var n := Node2D.new()
		n.position = Vector2(INC_X[i], INC_Y)
		n.z_index = 12
		add_child(n)
		var base := Sprite2D.new()
		base.texture = Art.tex("incubator")
		base.scale = Vector2(0.72, 0.72)
		base.offset = Vector2(-128, -258)
		base.centered = false
		n.add_child(base)
		var dome := Sprite2D.new()
		dome.texture = Art.tex("dome")
		dome.scale = Vector2(0.72, 0.72)
		dome.offset = Vector2(-128, -258)
		dome.centered = false
		dome.z_index = 2
		n.add_child(dome)
		_inc_nodes.append(n)

# ---------------------------------------------------------------- sync with the world
func pen_pos(d: Dragon) -> Vector2:
	return slot_pos(d.pen) + Vector2(0, 14)

func nest_seat(id: int) -> int:
	return w.nest.find(id)

func sync(snap: bool = false) -> void:
	# dragons
	var alive := {}
	for d: Dragon in w.owned():
		alive[d.id] = true
		if not views.has(d.id):
			var v := DragonView.new(d)
			v.process_mode = _dragon_mode()
			add_child(v)
			views[d.id] = v
			v.position = pen_pos(d)
			v.home_pos = v.position
		var v: DragonView = views[d.id]
		v.selected = d.id == selected
		var seat := nest_seat(d.id)
		var held: bool = hold.get(d.id, 0.0) > 0.0
		if seat >= 0 or held:
			var target: Vector2 = NEST_SEATS[seat] if seat >= 0 else v.position
			v.wander = false
			v.z_index = 13
			if v.position.distance_to(target) > 2.0 and not v.has_meta("moving"):
				_move(v, target, snap)
			if seat >= 0:
				v.face(1.0 if seat == 0 else -1.0)
		else:
			var home := pen_pos(d)
			if v.home_pos != home or v.z_index == 13:
				v.home_pos = home
				v.z_index = slot_row(d.pen) * 2 + 1
				_move(v, home, snap)
			elif not v.has_meta("moving"):
				v.wander = true
				v.z_index = slot_row(d.pen) * 2 + 1
	for id: int in views.keys():
		if not alive.has(id):
			var v: DragonView = views[id]
			views.erase(id)
			if not v.has_meta("leaving"):
				v.queue_free()
	# eggs
	for i in w.incubators.size():
		var inc: Dictionary = w.incubators[i]
		if inc.egg < 0:
			if eggs.has(i):
				eggs[i].queue_free()
				eggs.erase(i)
			continue
		if not eggs.has(i):
			var e := EggView.new()
			var ed: Dragon = w.dragon(inc.egg)
			e.sparkle = not ed.strange.is_empty()
			e.tint = _egg_tint(ed)
			e.position = Vector2(INC_X[i], INC_Y - 42)
			e.z_index = 13
			add_child(e)
			eggs[i] = e
		var ev: EggView = eggs[i]
		ev.progress = clampf((w.t - float(inc.t0)) / float(inc.dur), 0.0, 1.0)
		ev.waiting = ev.progress >= 1.0 and w.free_pen() < 0
	_rings.queue_redraw()

func _egg_tint(e: Dragon) -> Color:
	var pa := w.dragon(e.a)
	var pb := w.dragon(e.b)
	if pa == null or pb == null:
		return Color.WHITE
	return Art.body_color(pa).lerp(Art.body_color(pb), 0.5).lerp(Color.WHITE, 0.55)

func _move(v: DragonView, target: Vector2, snap: bool) -> void:
	v.wander = false
	if snap:
		v.position = target
		return
	v.set_meta("moving", true)
	v.face(target.x - v.position.x)
	var mid := (v.position + target) / 2.0 + Vector2(0, -90)
	var start := v.position
	var tw := v.create_tween()
	var dur := clampf(start.distance_to(target) / 700.0, 0.35, 0.9)
	tw.tween_method(func(k: float):
		v.position = start.lerp(mid, k).lerp(mid.lerp(target, k), k), 0.0, 1.0, dur).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func():
		v.remove_meta("moving")
		v.hop())

func _process(dt: float) -> void:
	if w == null:
		return
	for c in _clouds:
		c.position.x += dt * 8.0 * c.scale.x
		if c.position.x > 1650:
			c.position.x = -260
	for id: int in hold.keys():
		hold[id] = float(hold[id]) - dt
		if hold[id] <= 0.0:
			hold.erase(id)
	sync()

func _draw_rings(rn: Node2D) -> void:
	if rn != _rings:
		return
	for i in eggs:
		var ev: EggView = eggs[i]
		var c := Vector2(INC_X[i], INC_Y - 92)
		var r := 74.0
		rn.draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU, 64, Color(0, 0, 0, 0.18), 9.0, true)
		var col := Color("ffd23f") if not ev.sparkle else Color("ff9ad5")
		if ev.progress > 0.0:
			rn.draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * ev.progress, 64, col, 9.0, true)
		if ev.waiting:
			var f := Art.font(700)
			var txt := "Pens full!"
			var tw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
			rn.draw_string_outline(f, c + Vector2(-tw / 2, -84), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 8, Art.INK)
			rn.draw_string(f, c + Vector2(-tw / 2, -84), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("ff7a6a"))

# ---------------------------------------------------------------- input
func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		return
	var p := get_local_mouse_position()
	var best := -1
	var best_z := -999
	for id: int in views:
		var v: DragonView = views[id]
		var g := 1.0 if v.dragon.state == "adult" else lerpf(0.5, 0.92, v.dragon.grow)
		var r := Rect2(v.position + Vector2(-62, -112) * g, Vector2(124, 116) * g)
		if r.has_point(p) and v.z_index * 1000 + int(v.position.y) > best_z:
			best = id
			best_z = v.z_index * 1000 + int(v.position.y)
	if best >= 0:
		picked.emit(best)
		get_viewport().set_input_as_handled()
		return
	if p.distance_to(NEST_POS) < 150 and absf(p.y - NEST_POS.y) < 70:
		nest_pressed.emit()
		get_viewport().set_input_as_handled()

# ---------------------------------------------------------------- events
func on_event(kind: String, data: Dictionary) -> void:
	match kind:
		"laid":
			_laid(data)
		"hatched":
			_hatched(data)
		"sold", "order_done":
			_fly_off(int(data.id), "+%s" % Data.fmt(int(data.price) if kind == "sold" else int(data.order.reward)), Color("ffe14a"))
		"fled":
			_fly_off(int(data.id), "Flew away!", Color("ff8a7a"))
		"bought":
			_drop_in(int(data.id))
		"grown":
			var v: DragonView = views.get(int(data.id), null)
			if v:
				v.hop()
				pop_text(v.position + Vector2(0, -120), "Grown up!", Color("9ff0a8"))
				Sfx.play("grow")
		"upgrade":
			if data.key == "pen":
				rebuild_plots()
				var p: Node2D = plots.back()
				p.scale = Vector2(0.2, 0.2)
				p.create_tween().tween_property(p, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				burst(p.position, Color("9ff0a8"), 14)
			elif data.key == "incubator":
				rebuild_incubators()
				burst(Vector2(INC_X[w.incubators.size() - 1], INC_Y - 80), Color("ffd23f"), 14)
			else:
				rebuild_plots()

func _laid(data: Dictionary) -> void:
	for k: String in ["a", "b"]:
		var id := int(data[k])
		hold[id] = 1.4
		var v: DragonView = views.get(id, null)
		if v:
			v.hop()
	Sfx.play("love")
	for i in 7:
		var h := Sprite2D.new()
		h.texture = Art.tex("heart")
		h.position = NEST_POS + Vector2(randf_range(-80, 80), randf_range(-60, -20))
		h.scale = Vector2.ONE * randf_range(0.18, 0.32)
		_fx.add_child(h)
		var tw := h.create_tween().set_parallel()
		tw.tween_property(h, "position:y", h.position.y - randf_range(90, 160), 1.3).set_delay(i * 0.08)
		tw.tween_property(h, "modulate:a", 0.0, 1.3).set_delay(i * 0.08)
		tw.chain().tween_callback(h.queue_free)
	# an egg pops out of the nest and arcs into its incubator
	var i := int(data.incubator)
	var egg := Sprite2D.new()
	egg.texture = Art.tex("egg")
	egg.offset = Vector2(0, -128)
	egg.scale = Vector2(0.42, 0.42)
	egg.self_modulate = _egg_tint(w.dragon(int(data.id)))
	egg.position = NEST_POS + Vector2(0, -10)
	egg.z_index = 1
	_fx.add_child(egg)
	if eggs.has(i):
		eggs[i].visible = false
	var start := egg.position
	var end := Vector2(INC_X[i], INC_Y - 42)
	var mid := (start + end) / 2 + Vector2(0, -220)
	var tw := egg.create_tween()
	tw.tween_interval(0.6)
	tw.tween_callback(func(): Sfx.play("lay"))
	tw.tween_method(func(k: float):
		egg.position = start.lerp(mid, k).lerp(mid.lerp(end, k), k)
		egg.rotation = k * TAU, 0.0, 1.0, 0.8).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func():
		egg.queue_free()
		if eggs.has(i):
			eggs[i].visible = true
		burst(end + Vector2(0, -40), Color.WHITE, 8))

func _hatched(data: Dictionary) -> void:
	var i := int(data.incubator)
	var at := Vector2(INC_X[i], INC_Y - 60)
	var d := w.dragon(int(data.id))
	Sfx.play("hatch")
	burst(at, Color("fff2b0"), 18)
	if not d.strange.is_empty():
		Sfx.play("sparkle")
		burst(at, Color("ff9ad5"), 18)
	# shell halves fly apart
	for side in [-1, 1]:
		var s := Sprite2D.new()
		s.texture = Art.tex("shell")
		s.offset = Vector2(0, -128)
		s.scale = Vector2(0.42 * side, 0.42)
		s.position = at + Vector2(0, 20)
		_fx.add_child(s)
		var tw := s.create_tween().set_parallel()
		tw.tween_property(s, "position", s.position + Vector2(side * 70, 40), 0.7)
		tw.tween_property(s, "rotation", side * 1.2, 0.7)
		tw.tween_property(s, "modulate:a", 0.0, 0.7).set_delay(0.3)
		tw.chain().tween_callback(s.queue_free)
	# the baby appears at the incubator, then hops to its pen
	sync()
	var v: DragonView = views.get(d.id, null)
	if v:
		v.position = at + Vector2(0, 20)
		v.set_meta("moving", true)
		v.z_index = 30
		v.hop()
		var tw := v.create_tween()
		tw.tween_interval(0.7)
		tw.tween_callback(func():
			v.remove_meta("moving")
			v.home_pos = Vector2.INF)

func _fly_off(id: int, text: String, col: Color) -> void:
	var v: DragonView = views.get(id, null)
	if v == null:
		return
	views.erase(id)
	v.set_meta("leaving", true)
	v.wander = false
	v.selected = false
	v.z_index = 35
	pop_text(v.position + Vector2(0, -120), text, col)
	burst(v.position + Vector2(0, -40), col, 10)
	Sfx.play("whoosh")
	v.face(1.0)
	var tw := v.create_tween().set_parallel()
	tw.tween_property(v, "position", v.position + Vector2(500, -700), 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(v, "rotation", -0.4, 0.6)
	tw.chain().tween_callback(v.queue_free)

func _drop_in(id: int) -> void:
	sync()
	var v: DragonView = views.get(id, null)
	if v == null:
		return
	var end := v.home_pos
	v.position = end + Vector2(0, -600)
	v.set_meta("moving", true)
	var tw := v.create_tween()
	tw.tween_property(v, "position", end, 0.6).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		v.remove_meta("moving")
		burst(end, Color("e8d8b0"), 10))

# ---------------------------------------------------------------- effects
func pop_text(at: Vector2, text: String, col: Color, size: int = 30) -> void:
	var l := UI.label(text, size, col, 700, 10)
	l.position = at - Vector2(text.length() * size * 0.27, 0)
	_fx.add_child(l)
	l.scale = Vector2(0.4, 0.4)
	l.pivot_offset = Vector2(text.length() * size * 0.27, size * 0.6)
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position:y", l.position.y - 60, 1.0)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.6).set_delay(0.5)
	tw.tween_callback(l.queue_free)

func burst(at: Vector2, col: Color, n: int) -> void:
	for i in n:
		var s := Sprite2D.new()
		s.texture = Art.tex("sparkle")
		s.position = at
		s.scale = Vector2.ONE * randf_range(0.1, 0.22)
		s.modulate = col
		_fx.add_child(s)
		var a := randf() * TAU
		var dist := randf_range(50, 120)
		var tw := s.create_tween().set_parallel()
		tw.tween_property(s, "position", at + Vector2(cos(a), sin(a)) * dist, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(s, "rotation", randf_range(-3, 3), 0.6)
		tw.tween_property(s, "modulate:a", 0.0, 0.6).set_delay(0.2)
		tw.chain().tween_callback(s.queue_free)

## The wooden deck the nest and incubators sit on.
class Deck extends Node2D:
	func _draw() -> void:
		var r := Rect2(16, Ranch.DECK_Y, 1084, 900 - Ranch.DECK_Y + 20)
		var sb := UI.box(Color("c8915a"), 26, Art.INK, 5, 0)
		draw_style_box(sb, r)
		for i in range(1, 6):
			var y := Ranch.DECK_Y + i * 46.0
			draw_line(Vector2(24, y), Vector2(1092, y), Color("9a6a3a"), 3.0)
		for i in 14:
			var x := 60.0 + i * 78.0 + (i % 2) * 20.0
			var row := i % 5
			draw_line(Vector2(x, Ranch.DECK_Y + row * 46.0 + 4), Vector2(x, Ranch.DECK_Y + row * 46.0 + 42), Color("9a6a3a"), 3.0)
