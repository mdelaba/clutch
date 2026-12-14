class_name SidePanel
extends PanelContainer
## The right-hand panel: tabs for the ranch (nest + selected dragon), orders and market,
## the wild-dragon shop, upgrades and the Dragondex. Rebuilt only when what it shows changes.

signal select(id: int)
signal toast(text: String, good: bool)

const TABS := [["ranch", "Ranch"], ["orders", "Market"], ["shop", "Shop"], ["ups", "Upgrades"], ["dex", "Dex"]]

var w: World
var tab := "ranch"
var selected := -1
var _tabbar: HBoxContainer
var _body: VBoxContainer
var _scroll: ScrollContainer
var _sig := ""
var _check := 0.0
var _tab_buttons := {}

func setup(world: World) -> void:
	w = world
	_sig = ""

func _ready() -> void:
	add_theme_stylebox_override("panel", UI.box(Color("fff3dc"), 24, Art.INK, 5, 8))
	var v := UI.vbox(10)
	add_child(v)
	_tabbar = UI.hbox(6)
	v.add_child(_tabbar)
	for t: Array in TABS:
		var key: String = t[0]
		var b := UI.button(t[1], func(): show_tab(key), Color("ffd23f"), 18)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_tabbar.add_child(b)
		_tab_buttons[key] = b
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(_scroll)
	_body = UI.vbox(12)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_body)
	_style_tabs()

func show_tab(t: String) -> void:
	tab = t
	_style_tabs()
	_sig = ""
	_scroll.scroll_vertical = 0

func _style_tabs() -> void:
	for k: String in _tab_buttons:
		var b: Button = _tab_buttons[k]
		var c := Color("ff9a3a") if k == tab else Color("ffe9a8")
		b.add_theme_stylebox_override("normal", UI.box(c, 12, Art.INK, 3, 4))
		b.add_theme_stylebox_override("hover", UI.box(c.lightened(0.15), 12, Art.INK, 3, 4))

func refresh() -> void:
	_sig = ""

func _process(dt: float) -> void:
	if w == null:
		return
	_check -= dt
	if _check > 0.0:
		return
	_check = 0.2
	var s := _signature()
	if s != _sig:
		_sig = s
		_build()

## A cheap summary of everything the current tab shows; the tab rebuilds when it changes.
func _signature() -> String:
	var s := "%s|%d|%d|%s|%d" % [tab, w.coins, w.day, str(w.nest), selected]
	match tab:
		"ranch":
			for id: int in w.nest + [selected]:
				var d := w.dragon(id)
				if d:
					s += "|%d%s%d%d%s%s" % [id, d.state, int(d.grow * 20), int(ceil(maxf(0, d.rest_until - w.t))), str(d.notes), str(w.lensed.get(id, []))]
			s += "|%d" % w.free_incubator()
		"orders":
			s += str(w.orders) + str(w.fad) + str(w.owned().size())
			for d: Dragon in w.owned():
				s += d.state
		"shop":
			s += str(w.shop) + str(w.free_pen())
		"ups":
			s += str(w.ups)
		"dex":
			s += str(w.dex) + str(w.stats)
	return s

func _build() -> void:
	UI.clear(_body)
	match tab:
		"ranch":
			_build_nest()
			_build_dragon()
		"orders":
			_build_orders()
		"shop":
			_build_shop()
		"ups":
			_build_ups()
		"dex":
			_build_dex()

# ---------------------------------------------------------------- shared bits
func _portrait(d: Dragon, size: Vector2, sc: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = size
	c.clip_contents = false
	var v := DragonView.new(d, sc)
	v.position = Vector2(size.x * 0.5 - 6, size.y - 6)
	c.add_child(v)
	return c

func _title(text: String, size: int = 26) -> Label:
	return UI.label(text, size, Art.INK, 700)

func _hint(text: String) -> Label:
	var l := UI.label(text, 17, Color("6a5a70"), 500)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _act(why: String, ok_text: String = "") -> void:
	if why == "":
		if ok_text != "":
			toast.emit(ok_text, true)
	else:
		Sfx.play("error")
		toast.emit(why, false)
	_sig = ""

## A row of trait icons, e.g. what a dragon shows.
func _trait_row(d: Dragon, size: int = 34) -> HBoxContainer:
	var h := UI.hbox(4)
	for g: String in Data.GENES:
		h.add_child(UI.icon(d.p(g), size))
	return h

## One clickable allele in the hidden-slot notes: click toggles ✗ (ruled out). The last one left turns green.
func _note_chip(d: Dragon, g: String, al: String, locked: bool) -> Button:
	var m := d.mark(g, al)
	var b := Button.new()
	b.icon = Art.icon(al)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(40, 40)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var sure := m == "ok" or (m == "" and d.noted(g).size() == 1)
	var bg := Color("c8f0c8") if sure else Color("ffffff")
	var edge := Color("2e9a4a") if sure else Color("d8cce0")
	for k in ["normal", "hover", "pressed", "disabled"]:
		var s := UI.box(bg.darkened(0.06) if k == "hover" else bg, 10, edge, 3 if sure else 2, 0)
		s.content_margin_left = 3
		s.content_margin_right = 3
		s.content_margin_top = 3
		s.content_margin_bottom = 3
		b.add_theme_stylebox_override(k, s)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if m == "x":
		b.self_modulate = Color(1, 1, 1, 0.3)
		var cross := UI.label("✗", 26, Color("c04a3a"), 800)
		cross.set_anchors_preset(Control.PRESET_FULL_RECT)
		cross.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cross.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(cross)
	var nm: String = Data.ALLELE_NAMES[al]
	if locked:
		b.disabled = true
		if m != "ok":
			b.self_modulate = Color(1, 1, 1, 0.25)
		b.tooltip_text = "Read with the Gene Lens" if m == "ok" else nm
	else:
		b.tooltip_text = "%s · %s\nClick to rule it out (or back in)" % [nm, "ruled out" if m == "x" else ("the only one left" if sure else "still possible")]
		b.pressed.connect(func():
			Sfx.play("click")
			d.toggle_mark(g, al)
			_sig = "")
	return b

func _status(d: Dragon) -> String:
	if d.state == "baby":
		return "Baby · %d%% grown" % int(d.grow * 100)
	if w.t < d.rest_until:
		return "Resting · %ds" % int(ceil(d.rest_until - w.t))
	return "Adult · ready to breed"

# ---------------------------------------------------------------- ranch tab: nest
func _build_nest() -> void:
	var card := UI.card(Color("ffe2ec"))
	_body.add_child(card)
	var v := UI.vbox(8)
	card.add_child(v)
	var head := UI.hbox()
	head.add_child(_title("Nest"))
	head.add_child(UI.spacer())
	head.add_child(UI.label("Sparkle chance %d%%" % int(round(w.mut_chance() * 100)), 17, Color("b04a8a"), 600))
	v.add_child(head)
	var seats := UI.hbox(4)
	seats.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(seats)
	for i in 2:
		var d := w.dragon(w.nest[i])
		var col := UI.vbox(2)
		col.custom_minimum_size.x = 170
		if d:
			var p := _portrait(d, Vector2(160, 110), 0.22)
			if i == 1:
				(p.get_child(0) as DragonView).face(-1.0)
			col.add_child(p)
			var nm := UI.hbox(4)
			nm.alignment = BoxContainer.ALIGNMENT_CENTER
			var id := d.id
			var nb := UI.button(d.name, func(): select.emit(id), Color("ffffff"), 17)
			nm.add_child(nb)
			nm.add_child(UI.button("✕", func():
				w.from_nest(id)
				_sig = "", Color("ffb0a0"), 17))
			col.add_child(nm)
		else:
			var empty := UI.label("Empty seat\nclick an adult,\nthen 'Nest'", 17, Color("a08aa0"), 500)
			empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			empty.custom_minimum_size = Vector2(160, 150)
			empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			col.add_child(empty)
		seats.add_child(col)
		if i == 0:
			var heart := TextureRect.new()
			heart.texture = Art.tex("heart")
			heart.custom_minimum_size = Vector2(40, 40)
			heart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			heart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			heart.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			seats.add_child(heart)
	var a := w.dragon(w.nest[0])
	var b := w.dragon(w.nest[1])
	if a and b:
		var oh := UI.hbox(8)
		oh.add_child(UI.label("Baby odds", 20, Art.INK, 650))
		oh.add_child(UI.label("(from your notes)", 15, Color("8a7a90"), 500))
		v.add_child(oh)
		var odds := Lineage.pairing_odds(a, b, true)
		for g: String in Data.GENES:
			var row := UI.hbox(6)
			var gl := UI.label(Data.GENE_NAMES[g], 17, Color("6a5a70"), 600)
			gl.custom_minimum_size.x = 72
			row.add_child(gl)
			for o: Array in odds[g]:
				var chip := UI.hbox(2)
				var al: String = o[0]
				var ic := UI.icon("unknown" if al == "?" else al, 30)
				if al == "?":
					ic.tooltip_text = "Depends on hidden genes you haven't pinned down"
				chip.add_child(ic)
				chip.add_child(UI.label("%d%%" % int(round(float(o[1]) * 100)), 17, Art.INK, 600))
				row.add_child(chip)
			v.add_child(row)
	var why := w.breed_block()
	var bb := UI.button("♥  BREED!" if why == "" else why, func(): _act(w.breed()), Color("ff7aa8") if why == "" else Color("e8dce0"), 24)
	bb.disabled = why != ""
	v.add_child(bb)

# ---------------------------------------------------------------- ranch tab: selected dragon
func _build_dragon() -> void:
	var d := w.dragon(selected)
	if d == null or not d.home():
		var c := UI.card(Color.WHITE)
		var l := _hint("Click a dragon on the island to see its genes.\n\nEvery dragon SHOWS one gene and HIDES another. Breed dragons and watch the babies to work out what they hide.\n\nKeep notes on each dragon card: click a trait under 'Could hide' to ✗ it out. When only one is left it turns green.")
		c.add_child(l)
		_body.add_child(c)
		return
	var card := UI.card(Color.WHITE)
	_body.add_child(card)
	var v := UI.vbox(8)
	card.add_child(v)
	var top := UI.hbox(10)
	v.add_child(top)
	top.add_child(_portrait(d, Vector2(150, 120), 0.25))
	var info := UI.vbox(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(info)
	info.add_child(_title(d.name, 30))
	info.add_child(UI.label(_status(d), 18, Color("6a5a70"), 500))
	var worth := UI.hbox(4)
	var coin := TextureRect.new()
	coin.texture = Art.tex("coin")
	coin.custom_minimum_size = Vector2(24, 24)
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	worth.add_child(coin)
	worth.add_child(UI.label("Worth %s" % Data.fmt(w.value(d)), 19, Color("b07a10"), 650))
	info.add_child(worth)
	if not d.strange.is_empty():
		var sl := UI.label("✨ Sparkle dragon: carries a mutation, a rare or MYTHIC gene. Which? Breed it to find out.", 16, Color("b04a8a"), 650)
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(sl)
	# gene table
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 6)
	v.add_child(grid)
	for h in ["", "Shows", "Could hide (your notes)", ""]:
		grid.add_child(UI.label(h, 15, Color("8a7a90"), 600))
	var read: Array = w.lensed.get(d.id, [])
	for g: String in Data.GENES:
		grid.add_child(UI.label(Data.GENE_NAMES[g], 18, Art.INK, 600))
		grid.add_child(UI.icon(d.p(g), 34))
		var hid := UI.hbox(3)
		for al: String in Data.ALLELES[g]:
			hid.add_child(_note_chip(d, g, al, read.has(g)))
		grid.add_child(hid)
		if w.lvl("lens") > 0 and not read.has(g):
			var id := d.id
			var gene := g
			var lb := UI.button("🔍 %d" % Data.LENS_COST, func(): _act(w.lens(id, gene)), Color("bfe8ff"), 15)
			lb.tooltip_text = "Gene Lens: read this hidden gene now"
			grid.add_child(lb)
		else:
			grid.add_child(UI.spacer(1, 1))
	# family
	var pa := w.dragon(d.a)
	var pb := w.dragon(d.b)
	if pa == null:
		v.add_child(_hint("Wild-born."))
	else:
		var fam := UI.hbox(6)
		fam.add_child(UI.label("Parents:", 16, Color("6a5a70"), 600))
		for par: Dragon in [pa, pb]:
			var pid := par.id
			var pbtn := UI.button(par.name, func(): select.emit(pid), Color("ffffff"), 15)
			pbtn.disabled = not par.home()
			pbtn.tooltip_text = "Show %s" % par.name if par.home() else "%s is gone" % par.name
			fam.add_child(pbtn)
		v.add_child(fam)
	var acts := UI.hbox(8)
	v.add_child(acts)
	var id2 := d.id
	if d.id in w.nest:
		acts.add_child(UI.button("Leave nest", func():
			w.from_nest(id2)
			_sig = "", Color("ffe9a8")))
	else:
		var nb := UI.button("♥ Nest", func(): _act(w.to_nest(id2)), Color("ff9ac0"))
		nb.disabled = d.state != "adult"
		nb.tooltip_text = "Only adults can breed" if d.state != "adult" else "Send to the nest"
		acts.add_child(nb)
	acts.add_child(UI.spacer())
	acts.add_child(UI.button("Sell  %s" % Data.fmt(w.value(d)), func(): _act(w.sell(id2)), Color("9ff0a8")))

# ---------------------------------------------------------------- market tab
func _build_orders() -> void:
	if not w.fad.is_empty():
		var fc := UI.card(Color("fff0a0"))
		var fh := UI.hbox(8)
		fh.add_child(UI.icon(w.fad.allele, 40))
		var fl := UI.label("%s is in fashion! Prices ×%d until day %d" % [Data.ALLELE_NAMES[w.fad.allele], int(Data.FAD_MULT), int(w.fad.until)], 18, Art.INK, 650)
		fl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fh.add_child(fl)
		fc.add_child(fh)
		_body.add_child(fc)
	_body.add_child(_title("Orders"))
	_body.add_child(_hint("Buyers pay big for RANCH-BRED adults with exactly these looks. Wild dragons don't count."))
	for o: Dictionary in w.orders:
		var card := UI.card(Color.WHITE)
		_body.add_child(card)
		var v := UI.vbox(6)
		card.add_child(v)
		var h := UI.hbox(6)
		v.add_child(h)
		var want: Dictionary = o.want
		for g: String in Data.GENES:
			if want.has(g):
				h.add_child(UI.icon(want[g], 40))
		var names := UI.label(" + ".join(want.values().map(func(x): return Data.ALLELE_NAMES[x])), 18, Art.INK, 600)
		names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		names.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		h.add_child(names)
		var r := UI.vbox(0)
		r.add_child(UI.label(Data.fmt(int(o.reward)), 26, Color("b07a10"), 700))
		var left := int(o.until) - w.day + 1
		r.add_child(UI.label("%d day%s left" % [left, "" if left == 1 else "s"], 15, Color("c04a3a") if left <= 1 else Color("6a5a70"), 600))
		h.add_child(r)
		var fits := w.owned().filter(func(d): return w.matches(d, o))
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 6)
		v.add_child(row)
		if fits.is_empty():
			v.add_child(_hint("No ranch-bred adult matches yet."))
		for d: Dragon in fits:
			var oid := int(o.id)
			var did := d.id
			row.add_child(UI.button("Give %s" % d.name, func(): _act(w.fill_order(oid, did)), Color("9ff0a8"), 17))
	_body.add_child(_title("Trait prices"))
	_body.add_child(_hint("Coins each SHOWN trait adds to an adult's sale price, on top of the base %d. Green = in demand, red = flooded. Selling a trait drops its price for a while." % Data.BASE_VALUE))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	_body.add_child(grid)
	for g: String in Data.GENES:
		for al: String in Data.ALLELES[g]:
			var cell := UI.hbox(2)
			var known := w.dex.has(al) or Data.tier(al) < 3
			cell.add_child(UI.icon(al if known else "unknown", 30))
			var m := w.trait_demand(al)
			var col := Color("2e9a4a") if m > 1.05 else (Color("c04a3a") if m < 0.95 else Color("6a5a70"))
			var coins: float = Data.TRAIT_POINTS[Data.tier(al)] * m * Data.UPGRADES.stall.mult[w.lvl("stall")]
			var pl := UI.label("+%d" % int(round(coins)), 17, col, 650)
			pl.tooltip_text = "Demand ×%.1f" % m
			pl.mouse_filter = Control.MOUSE_FILTER_PASS
			cell.add_child(pl)
			grid.add_child(cell)

# ---------------------------------------------------------------- shop tab
func _build_shop() -> void:
	_body.add_child(_title("Wild dragons"))
	_body.add_child(_hint("New ones every day. Wild dragons can secretly carry rare genes, but never mythic ones."))
	for id: int in w.shop:
		var d := w.dragon(id)
		var card := UI.card(Color.WHITE)
		_body.add_child(card)
		var h := UI.hbox(8)
		card.add_child(h)
		h.add_child(_portrait(d, Vector2(130, 100), 0.21))
		var v := UI.vbox(4)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		v.add_child(UI.label(d.name, 22, Art.INK, 700))
		v.add_child(_trait_row(d, 30))
		var price := w.shop_price(d)
		var bid := d.id
		var b := UI.button("Buy  %s" % Data.fmt(price), func():
			var why := w.buy(bid)
			if why == "":
				Sfx.play("buy")
			_act(why), Color("9ff0a8"), 19)
		b.disabled = w.coins < price or w.free_pen() < 0
		b.tooltip_text = "No free pen" if w.free_pen() < 0 else ("Not enough coins" if w.coins < price else "")
		v.add_child(b)

# ---------------------------------------------------------------- upgrades tab
func _build_ups() -> void:
	_body.add_child(_title("Upgrades"))
	for k: String in Data.UPGRADE_ORDER:
		var u: Dictionary = Data.UPGRADES[k]
		var card := UI.card(Color.WHITE)
		_body.add_child(card)
		var h := UI.hbox(8)
		card.add_child(h)
		var v := UI.vbox(2)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		v.add_child(UI.label(u.name, 21, Art.INK, 700))
		var dl := _hint(u.desc)
		v.add_child(dl)
		var pips := ""
		var n: int = (u.cost as Array).size()
		for i in n:
			pips += "●" if i < w.lvl(k) else "○"
		v.add_child(UI.label(pips, 16, Color("ff9a3a"), 600))
		var c := w.upgrade_cost(k)
		var key := k
		if c < 0:
			h.add_child(UI.label("MAX", 20, Color("2e9a4a"), 700))
		else:
			var b := UI.button(Data.fmt(c), func():
				var why := w.upgrade(key)
				if why == "":
					Sfx.play("buy")
				_act(why), Color("ffd23f"), 20)
			b.disabled = w.coins < c
			b.custom_minimum_size.x = 96
			h.add_child(b)

# ---------------------------------------------------------------- dex tab
func _build_dex() -> void:
	_body.add_child(_title("Dragondex  %d / 16" % w.dex.size()))
	_body.add_child(_hint("A trait counts once a dragon you own SHOWS it. Mythic traits only appear in sparkle eggs."))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	_body.add_child(grid)
	for g: String in Data.GENES:
		for al: String in Data.ALLELES[g]:
			var c := UI.card(Color("fff8ea") if w.dex.has(al) else Color("e8e0e8"), 12)
			var v := UI.vbox(0)
			c.add_child(v)
			var ic := UI.icon(al if w.dex.has(al) else "unknown", 52)
			v.add_child(ic)
			var l := UI.label(Data.ALLELE_NAMES[al] if w.dex.has(al) else "???", 15, Art.INK if w.dex.has(al) else Color("9a8aa0"), 600)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(l)
			if Data.tier(al) == 3:
				c.add_theme_stylebox_override("panel", UI.box(Color("ffe2ec") if w.dex.has(al) else Color("eadcea"), 12, Color("b04a8a"), 3, 4))
			grid.add_child(c)
	var lc := UI.card(Color("ffe2ec"))
	var lv := UI.vbox(6)
	lc.add_child(lv)
	lv.add_child(_title("The Legend" + ("  ★ BRED!" if w.won else "")))
	lv.add_child(_hint("Breed one dragon that SHOWS all four mythic traits: Prism scales, Crystal horns, Flame wings and Stars."))
	var row := UI.hbox(8)
	for g: String in Data.GENES:
		var m := Data.mythic(g)
		var ic := UI.icon(m if w.dex.has(m) else "unknown", 46)
		row.add_child(ic)
	lv.add_child(row)
	_body.add_child(lc)
	var st: Dictionary = w.stats
	_body.add_child(_hint("Eggs laid %d · Sparkle eggs %d · Sold %d · Orders %d · Flew away %d" % [st.bred, st.sparkles, st.sold, st.orders, st.fled]))
