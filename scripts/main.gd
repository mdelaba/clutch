extends Node2D
## Owns the World, ticks it, saves it, and wires the ranch view to the UI.
## Command line (after --): --seed=N --new --bot=SECONDS --shot=PATH --tab=ranch|orders|shop|ups|dex --select=first

const SAVE := "user://clutch.json"

var w: World
var ranch: Ranch
var panel: SidePanel
var speed := 1.0
var paused := false
var _ui: CanvasLayer
var _coins: Label
var _coins_shown := 0.0
var _day: Label
var _day_bar: ProgressBar
var _food: Label
var _dex: Label
var _hint: Label
var _toasts: VBoxContainer
var _reveal_box: Control
var _reveals := []
var _speed_btns := {}
var _args := {}
var _first_hatch_seen := false

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	ranch = Ranch.new()
	add_child(ranch)
	ranch.picked.connect(_on_pick)
	ranch.nest_pressed.connect(func(): panel.show_tab("ranch"))
	ranch.buy_pen.connect(_buy_pen)
	_build_ui()
	var loaded := false
	if not _args.has("new") and FileAccess.file_exists(SAVE):
		var txt := FileAccess.get_file_as_string(SAVE)
		var data: Variant = JSON.parse_string(txt)
		if data is Dictionary:
			_start(World.from_dict(data))
			loaded = true
	if not loaded:
		_new_game()
	Sfx.music(true)
	if _args.has("bot"):
		_run_bot(float(_args.bot))
	if _args.has("shot"):
		# a hidden window on another workspace may get no vsync callbacks; don't wait on them
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 30
		_shot.call_deferred()

func _new_game() -> void:
	var nw := World.new(int(_args.get("seed", "-1")))
	nw.new_game()
	_start(nw)

func _start(nw: World) -> void:
	w = nw
	w.ev.connect(_on_event)
	ranch.setup(w)
	panel.setup(w)
	_coins_shown = w.coins
	_first_hatch_seen = w.stats.bred > 0

func _buy_pen() -> void:
	var why := w.upgrade("pen")
	if why != "":
		Sfx.play("error")
		toast(why, false)
	else:
		Sfx.play("buy")

func _on_pick(id: int) -> void:
	Sfx.play("pop")
	panel.selected = id
	ranch.selected = id
	panel.show_tab("ranch")

# ---------------------------------------------------------------- loop
func _process(dt: float) -> void:
	if w == null:
		return
	if not paused:
		w.tick(minf(dt, 0.1) * speed)
	_coins_shown = lerpf(_coins_shown, w.coins, minf(1.0, dt * 8.0))
	if absf(_coins_shown - w.coins) < 1.0:
		_coins_shown = w.coins
	_coins.text = Data.fmt(_coins_shown)
	_day.text = "Day %d" % w.day
	_day_bar.value = w.day_frac() * 100.0
	var food := w.upkeep()
	_food.text = "Food  -%d / day" % food
	_food.add_theme_color_override("font_color", Color("ff6a5a") if w.coins < food else Color.WHITE)
	_dex.text = "Dex %d/16" % w.dex.size()
	_hint.text = _hint_text()
	_hint.get_parent().visible = _hint.text != ""

func _unhandled_key_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	match (e as InputEventKey).keycode:
		KEY_SPACE:
			_set_speed(-1.0 if not paused else speed)
		KEY_1:
			_set_speed(1.0)
		KEY_2:
			_set_speed(2.0)
		KEY_3:
			_set_speed(4.0)

func _set_speed(s: float) -> void:
	if s < 0.0:
		paused = true
	else:
		paused = false
		speed = s
	for k: float in _speed_btns:
		var b: Button = _speed_btns[k]
		var on := (k < 0.0 and paused) or (k == speed and not paused)
		var c := Color("ff9a3a") if on else Color("ffe9a8")
		b.add_theme_stylebox_override("normal", UI.box(c, 12, Art.INK, 3, 4))
		b.add_theme_stylebox_override("hover", UI.box(c.lightened(0.15), 12, Art.INK, 3, 4))

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save()

func save() -> void:
	if w == null or _args.has("nosave"):
		return
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(w.to_dict()))

# ---------------------------------------------------------------- events
func _on_event(kind: String, data: Dictionary) -> void:
	ranch.on_event(kind, data)
	panel.refresh()
	match kind:
		"day":
			save()
			Sfx.play("day", -6.0)
		"fed":
			if int(data.cost) > 0:
				ranch.pop_text(Vector2(150, 110), "-%d food" % int(data.cost), Color("ffb08a"), 22)
		"fled":
			Sfx.play("sad")
			toast("%s flew away. You couldn't pay for its food!" % w.dragon(int(data.id)).name, false)
		"sold":
			Sfx.play("coin")
			if panel.selected == int(data.id):
				panel.selected = -1
				ranch.selected = -1
		"order_done":
			Sfx.play("coin")
			Sfx.play("fanfare", -6.0)
			toast("Order filled! +%s" % Data.fmt(int(data.order.reward)), true)
			if panel.selected == int(data.id):
				panel.selected = -1
				ranch.selected = -1
		"order_expired":
			toast("An order expired.", false)
		"stray":
			ranch.on_event("bought", data)
			toast("A stray dragon wandered onto your island!", true)
		"bought":
			Sfx.play("pop")
			_on_pick(int(data.id))
		"fad":
			toast("%s is in fashion! Prices ×2 for %d days" % [Data.ALLELE_NAMES[data.allele], Data.FAD_DAYS], true)
		"dex":
			if Data.tier(data.allele) >= 2:
				toast("New in the Dragondex: %s!" % Data.ALLELE_NAMES[data.allele], true)
		"hatched":
			_reveal(data, "hatch")
		"lens":
			_reveal(data, "lens")
		"legend":
			_legend(int(data.id))
		"upgrade":
			toast("%s bought!" % Data.UPGRADES[data.key].name, true)

# ---------------------------------------------------------------- UI build
func _build_ui() -> void:
	_ui = CanvasLayer.new()
	add_child(_ui)
	var root := Control.new()
	root.theme = UI.make_theme()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(root)
	# top bar
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", UI.box(Color("3a2a4a"), 0, Art.INK, 0, 0))
	bar.position = Vector2.ZERO
	bar.size = Vector2(1600, 70)
	root.add_child(bar)
	var h := UI.hbox(14)
	bar.add_child(h)
	var title := UI.label("CLUTCH", 34, Color("ffd23f"), 700, 10)
	h.add_child(title)
	h.add_child(UI.spacer(10))
	var coin := TextureRect.new()
	coin.texture = Art.tex("coin")
	coin.custom_minimum_size = Vector2(40, 40)
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(coin)
	_coins = UI.label("0", 32, Color("ffe14a"), 700, 8)
	_coins.custom_minimum_size.x = 120
	h.add_child(_coins)
	var dv := UI.vbox(0)
	dv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_day = UI.label("Day 1", 22, Color.WHITE, 650)
	dv.add_child(_day)
	_day_bar = ProgressBar.new()
	_day_bar.show_percentage = false
	_day_bar.custom_minimum_size = Vector2(130, 12)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.2)
	bg.set_corner_radius_all(6)
	var fg := StyleBoxFlat.new()
	fg.bg_color = Color("ffd23f")
	fg.set_corner_radius_all(6)
	_day_bar.add_theme_stylebox_override("background", bg)
	_day_bar.add_theme_stylebox_override("fill", fg)
	dv.add_child(_day_bar)
	h.add_child(dv)
	_food = UI.label("", 20, Color.WHITE, 600)
	_food.tooltip_text = "Paid at the end of each day. If you can't pay, a dragon flies away."
	_food.mouse_filter = Control.MOUSE_FILTER_PASS
	h.add_child(_food)
	_dex = UI.label("", 20, Color("ffb8d8"), 600)
	h.add_child(_dex)
	h.add_child(UI.spacer())
	for s: Array in [[-1.0, "❚❚"], [1.0, "▶"], [2.0, "▶▶"], [4.0, "▶▶▶"]]:
		var sp: float = s[0]
		var b := UI.button(s[1], func(): _set_speed(sp), Color("ffe9a8"), 18)
		b.custom_minimum_size = Vector2(58, 0)
		h.add_child(b)
		_speed_btns[sp] = b
	var mute := UI.button("♪", func(): Sfx.set_muted(not Sfx.muted), Color("ffe9a8"), 18)
	mute.tooltip_text = "Sound on/off"
	h.add_child(mute)
	h.add_child(UI.button("New game", _confirm_new, Color("ffb0a0"), 17))
	_set_speed(1.0)
	# side panel
	panel = SidePanel.new()
	panel.position = Vector2(1116, 80)
	panel.size = Vector2(474, 810)
	panel.custom_minimum_size = Vector2(474, 810)
	root.add_child(panel)
	panel.select.connect(_on_pick)
	panel.toast.connect(toast)
	# hint banner over the island
	var hp := PanelContainer.new()
	hp.add_theme_stylebox_override("panel", UI.box(Color(1, 1, 1, 0.88), 16, Art.INK, 3, 4))
	hp.position = Vector2(250, 84)
	hp.custom_minimum_size = Vector2(620, 0)
	hp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hp)
	_hint = UI.label("", 19, Art.INK, 600)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hp.add_child(_hint)
	# toasts
	_toasts = UI.vbox(6)
	_toasts.position = Vector2(300, 150)
	_toasts.custom_minimum_size = Vector2(520, 0)
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_toasts)
	# reveal card slot
	_reveal_box = Control.new()
	_reveal_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reveal_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_reveal_box)

func toast(text: String, good: bool) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.box(Color("d8f8d0") if good else Color("ffd8d0"), 14, Art.INK, 3, 4))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UI.label(text, 19, Art.INK, 600)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p.add_child(l)
	_toasts.add_child(p)
	while _toasts.get_child_count() > 3:
		_toasts.get_child(0).queue_free()
		_toasts.remove_child(_toasts.get_child(0))
	p.modulate.a = 0.0
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.2)
	tw.tween_interval(3.2)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(p.queue_free)

func _hint_text() -> String:
	var adults := w.owned().filter(func(d): return d.state == "adult")
	if w.stats.bred == 0:
		if w.nest[0] < 0 and w.nest[1] < 0:
			return "Click a dragon, then press ♥ Nest. Two adults in the nest can breed."
		if w.nest[0] < 0 or w.nest[1] < 0:
			return "Now pick a second adult and send it to the nest."
		return "Press ♥ BREED! in the panel. The odds show what the baby could look like."
	if not _first_hatch_seen:
		return "The egg is warming in the incubator. Watch it wobble and crack!"
	if w.owned().size() >= w.pens.size() and w.free_incubator() < 0:
		return "Pens are full: sell a dragon or buy a new pen so eggs can hatch."
	if w.coins < w.upkeep():
		return "Not enough coins for tonight's food! Sell a dragon or fill an order."
	if adults.size() < 2 and w.stats.bred < 3:
		return "Babies grow into adults over time. Buy wild dragons in the Shop for more breeders."
	return ""

func _confirm_new() -> void:
	var d := ConfirmationDialog.new()
	d.dialog_text = "Start a new ranch? Your current one will be lost."
	d.ok_button_text = "New game"
	d.confirmed.connect(func():
		_args.erase("seed")
		_new_game()
		save())
	_ui.add_child(d)
	d.popup_centered()

# ---------------------------------------------------------------- hatch reveal cards
func _reveal(data: Dictionary, kind: String) -> void:
	_reveals.append([data, kind])
	if _reveal_box.get_child_count() == 0:
		_show_next_reveal()

func _show_next_reveal() -> void:
	if _reveals.is_empty():
		return
	var item: Array = _reveals.pop_front()
	var data: Dictionary = item[0]
	var kind: String = item[1]
	var d := w.dragon(int(data.id))
	if d == null:
		_show_next_reveal()
		return
	if kind == "hatch":
		_first_hatch_seen = true
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UI.box(Art.CREAM, 22, Art.INK, 5, 8))
	card.position = Vector2(300, 150)
	card.custom_minimum_size = Vector2(520, 0)
	_reveal_box.add_child(card)
	var v := UI.vbox(8)
	card.add_child(v)
	var head := UI.hbox(10)
	v.add_child(head)
	var pc := Control.new()
	pc.custom_minimum_size = Vector2(150, 110)
	var dv := DragonView.new(d, 0.24)
	dv.position = Vector2(76, 106)
	pc.add_child(dv)
	head.add_child(pc)
	var hv := UI.vbox(4)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hv)
	if kind == "hatch":
		hv.add_child(UI.label("%s hatched!" % d.name, 28, Art.INK, 700))
	else:
		hv.add_child(UI.label("Gene Lens: %s" % d.name, 26, Art.INK, 700))
		hv.add_child(UI.label("Hidden %s is %s" % [Data.GENE_NAMES[data.gene].to_lower(), Data.ALLELE_NAMES[data.allele]], 20, Color("2e7ab0"), 650))
	var traits := UI.hbox(4)
	hv.add_child(traits)
	if kind == "hatch" and not d.strange.is_empty():
		var sl := UI.label("✨ A sparkle egg! It hides a MYTHIC gene somewhere.", 18, Color("b04a8a"), 650)
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hv.add_child(sl)
	var clues: Array = data.clues
	if clues.is_empty():
		v.add_child(UI.label("No new clues this time.", 18, Color("8a7a90"), 500))
	else:
		v.add_child(UI.label("Clues:", 20, Art.INK, 700))
		for c: Dictionary in clues:
			var who := w.dragon(int(c.id))
			var row := UI.hbox(6)
			var left: Array = c.left
			var txt := "%s's hidden %s: " % [who.name, Data.GENE_NAMES[c.gene].to_lower()]
			row.add_child(UI.label(txt, 18, Art.INK, 600))
			for al: String in c.out:
				var ic := UI.icon(al, 28)
				ic.modulate = Color(1, 1, 1, 0.45)
				row.add_child(ic)
			row.add_child(UI.label("✗  →", 18, Color("c04a3a"), 700))
			for al: String in left:
				row.add_child(UI.icon(al, 28))
			if left.size() == 1:
				row.add_child(UI.label("FOUND!", 18, Color("2e9a4a"), 700))
			v.add_child(row)
	var ok := UI.button("Nice!", func():
		card.queue_free()
		_reveal_box.remove_child(card)
		_show_next_reveal(), Color("9ff0a8"), 20)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_END
	v.add_child(ok)
	# traits flip in one at a time
	for i in Data.GENES.size():
		var ic := UI.icon(d.p(Data.GENES[i]), 38)
		ic.modulate.a = 0.0
		traits.add_child(ic)
		var tw := ic.create_tween()
		tw.tween_interval(0.25 + i * 0.3)
		tw.tween_callback(func(): Sfx.play("pop", -6.0, 1.0 + i * 0.12))
		tw.tween_property(ic, "modulate:a", 1.0, 0.15)
	if not clues.is_empty():
		var tw2 := card.create_tween()
		tw2.tween_interval(1.5)
		tw2.tween_callback(func(): Sfx.play("clue"))
	card.scale = Vector2(0.6, 0.6)
	card.pivot_offset = Vector2(260, 100)
	card.create_tween().tween_property(card, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _legend(id: int) -> void:
	var d := w.dragon(id)
	Sfx.play("fanfare")
	var shade := ColorRect.new()
	shade.color = Color(0.1, 0.05, 0.15, 0.6)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reveal_box.get_parent().add_child(shade)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UI.box(Color("ffe2ec"), 26, Art.INK, 6, 10))
	card.position = Vector2(450, 200)
	card.custom_minimum_size = Vector2(700, 0)
	shade.add_child(card)
	var v := UI.vbox(10)
	card.add_child(v)
	var t := UI.label("THE LEGEND IS BORN", 44, Color("b04a8a"), 700)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var pc := Control.new()
	pc.custom_minimum_size = Vector2(680, 260)
	var dv := DragonView.new(d, 0.55)
	dv.position = Vector2(340, 250)
	pc.add_child(dv)
	v.add_child(pc)
	var l := UI.label("%s shows all four mythic traits. Day %d, %d eggs laid." % [d.name, w.day, w.stats.bred], 22, Art.INK, 600)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	var b := UI.button("Keep playing", func(): shade.queue_free(), Color("9ff0a8"), 24)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(b)

# ---------------------------------------------------------------- test hooks
func _run_bot(secs: float) -> void:
	var steps := int(secs)
	for i in steps:
		Bot.act(w, 1)
		w.tick(1.0)
	ranch.setup(w)
	panel.setup(w)
	_reveals.clear()
	for c in _reveal_box.get_children():
		c.queue_free()
	var own := w.owned()
	if _args.get("select", "") == "first" and not own.is_empty():
		_on_pick((own[0] as Dragon).id)
	if _args.has("nest") and own.size() >= 2:
		w.nest = [-1, -1]
		for d: Dragon in own:
			if d.state == "adult" and w.nest.find(-1) >= 0:
				w.nest[w.nest.find(-1)] = d.id
	if _args.has("tab"):
		panel.show_tab(_args.tab)

func _shot() -> void:
	for i in 40:
		await get_tree().process_frame
	if _args.has("reveal"):
		for id: int in w.dragons:
			var d: Dragon = w.dragons[id]
			if d.home() and d.a >= 0:
				_reveal({"id": id, "clues": [{"id": d.a, "gene": "colour", "out": ["gold"], "left": [w.dragon(d.a).possible("colour")[0]]}]}, "hatch")
				break
		for i in 30:
			await get_tree().process_frame
	if DisplayServer.get_name() == "headless":
		print("shot skipped (headless)")
		get_tree().quit()
		return
	var img := get_viewport().get_texture().get_image()
	img.save_png(_args.shot)
	print("shot saved ", _args.shot)
	get_tree().quit()
