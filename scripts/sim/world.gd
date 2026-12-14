class_name World
extends RefCounted
## The whole game state and every player action. Scene-free so tests and bots can drive it.
## The view listens to `ev` and never changes state except through the action methods.

signal ev(kind: String, data: Dictionary)

var rng := RandomNumberGenerator.new()
var t := 0.0
var day := 1
var coins := Data.START_COINS
var next_id := 0
var dragons := {}           # id -> Dragon (kept after selling so family clues still work)
var pens := []              # pen index -> dragon id or -1
var nest := [-1, -1]
var incubators := []        # [{egg: id, t0: float, dur: float}] egg -1 = empty
var demand := {}            # allele -> float
var fad := {}               # {allele, until}
var next_fad := 5
var orders := []            # [{id, want: {gene: allele}, reward, until}]
var next_order_id := 0
var shop := []              # wild dragon ids
var ups := {}               # upgrade key -> level
var dex := {}               # allele -> day first owned
var lensed := {}            # dragon id -> [genes read with the lens]
var won := false
var stats := {"bred": 0, "sold": 0, "earned": 0, "fled": 0, "sparkles": 0, "orders": 0}

func _init(seed: int = -1) -> void:
	if seed < 0:
		rng.randomize()
	else:
		rng.seed = seed

func new_game() -> void:
	pens = []
	for i in Data.START_PENS:
		pens.append(-1)
	incubators = []
	for i in Data.START_INCUBATORS:
		incubators.append({"egg": -1, "t0": 0.0, "dur": 1.0})
	for g: String in Data.GENES:
		for al: String in Data.ALLELES[g]:
			demand[al] = 1.0
	for k: String in Data.UPGRADES:
		ups[k] = 0
	next_fad = rng.randi_range(Data.FAD_EVERY[0], Data.FAD_EVERY[1])
	# two starter dragons that between them hide at least one rare
	for i in 2:
		var d := _wild(i == 0)
		d.state = "adult"
		d.bought = true
		_place(d)
	_refresh_shop()
	for i in 2:
		_new_order()

# ---------------------------------------------------------------- queries
func dragon(id: int) -> Dragon:
	return dragons.get(id, null)

## Fixed order, so rng draws don't depend on dictionary order after a load.
static func all_alleles() -> Array:
	var out := []
	for g: String in Data.GENES:
		out.append_array(Data.ALLELES[g])
	return out

func lvl(k: String) -> int:
	return ups.get(k, 0)

func upgrade_cost(k: String) -> int:
	var c: Array = Data.UPGRADES[k].cost
	return c[lvl(k)] if lvl(k) < c.size() else -1

func hatch_mult() -> float:
	return Data.UPGRADES.heat.mult[lvl("heat")]

func grow_mult() -> float:
	return Data.UPGRADES.feed.mult[lvl("feed")]

func mut_chance() -> float:
	return Data.UPGRADES.crystal.chance[lvl("crystal")]

func owned() -> Array:
	var out := []
	for id: int in pens:
		if id >= 0:
			out.append(dragons[id])
	return out

func free_pen() -> int:
	return pens.find(-1)

func free_incubator() -> int:
	for i in incubators.size():
		if incubators[i].egg < 0:
			return i
	return -1

func trait_demand(al: String) -> float:
	var m: float = demand.get(al, 1.0)
	if fad.get("allele", "") == al:
		m *= Data.FAD_MULT
	return m

## Today's market value of an adult with these looks (demand and fads included, no stall bonus).
func market_value(d: Dragon) -> float:
	var v := float(Data.BASE_VALUE)
	for g: String in Data.GENES:
		var al := d.p(g)
		v += Data.TRAIT_POINTS[Data.tier(al)] * trait_demand(al)
	return v

func value(d: Dragon) -> int:
	var v := market_value(d)
	if d.state == "baby":
		v *= Data.BABY_VALUE
	v *= Data.UPGRADES.stall.mult[lvl("stall")]
	return int(round(v))

## Wild dragons follow the same market as sales, and the markup beats the best stall bonus,
## so buying a dragon and selling it straight back always loses money.
func shop_price(d: Dragon) -> int:
	return int(ceil(market_value(d) * Data.SHOP_MARKUP / 5.0)) * 5

func upkeep() -> int:
	var c := 0
	for d: Dragon in owned():
		c += Data.FEED_ADULT if d.state == "adult" else Data.FEED_BABY
	return c

func can_breed(d: Dragon) -> bool:
	return d.state == "adult" and t >= d.rest_until

## Why the nest can't breed right now, or "" if it can.
func breed_block() -> String:
	if nest[0] < 0 or nest[1] < 0:
		return "Put two adults in the nest"
	for id: int in nest:
		if not can_breed(dragons[id]):
			return "%s is resting" % dragons[id].name
	if free_incubator() < 0:
		return "No free incubator"
	return ""

## Orders want ranch-bred adults, so buying a wild dragon to flip into an order never works.
func matches(d: Dragon, o: Dictionary) -> bool:
	if d.state != "adult" or d.a < 0:
		return false
	var want: Dictionary = o.want
	for g: String in want:
		if d.p(g) != want[g]:
			return false
	return true

func day_frac() -> float:
	return fmod(t, Data.DAY) / Data.DAY

# ---------------------------------------------------------------- time
func tick(dt: float) -> void:
	var end := t + dt
	while true:
		var day_end := day * Data.DAY
		var step_to := minf(end, day_end)
		t = step_to
		_tick_things()
		if t >= day_end - 0.0001 and step_to == day_end:
			_end_day()
		if step_to >= end:
			break

func _tick_things() -> void:
	for i in incubators.size():
		var inc: Dictionary = incubators[i]
		if inc.egg >= 0 and t >= inc.t0 + inc.dur and free_pen() >= 0:
			_hatch(i)
	for d: Dragon in owned():
		if d.state == "baby":
			d.grow = clampf((t - d.born) / (Data.GROW / grow_mult()), 0.0, 1.0)
			if d.grow >= 1.0:
				d.state = "adult"
				ev.emit("grown", {"id": d.id})

func _end_day() -> void:
	day += 1
	# upkeep
	var cost := upkeep()
	if coins >= cost:
		coins -= cost
		ev.emit("fed", {"cost": cost})
	else:
		var paid := coins
		coins = 0
		var pool := owned()
		if not pool.is_empty():
			var d: Dragon = pool[rng.randi() % pool.size()]
			_remove(d, "gone")
			stats.fled += 1
			ev.emit("fled", {"id": d.id, "paid": paid, "cost": cost})
	# market drift
	for al: String in all_alleles():
		var v: float = demand[al]
		v += (1.0 - v) * Data.DEMAND_PULL + rng.randf_range(-Data.DEMAND_NOISE, Data.DEMAND_NOISE)
		demand[al] = snappedf(clampf(v, Data.DEMAND_MIN, Data.DEMAND_MAX), 0.0001)
	if not fad.is_empty() and day >= int(fad.until):
		ev.emit("fad_end", {"allele": fad.allele})
		fad = {}
	if day >= next_fad:
		_start_fad()
	# orders
	for o: Dictionary in orders.duplicate():
		if day > int(o.until):
			orders.erase(o)
			ev.emit("order_expired", {"order": o})
	while orders.size() < Data.MAX_ORDERS:
		_new_order()
	_refresh_shop()
	_stray()
	ev.emit("day", {"day": day})

## Safety net: down to fewer than two dragons and too poor to buy one, a stray wanders in.
func _stray() -> void:
	if owned().size() >= 2 or free_pen() < 0:
		return
	var cheapest := 1 << 30
	for id: int in shop:
		cheapest = mini(cheapest, shop_price(dragons[id]))
	if coins >= cheapest:
		return
	var d := _wild(false)
	d.state = "adult"
	_place(d)
	ev.emit("stray", {"id": d.id})

func _start_fad() -> void:
	var pool := []
	for g: String in Data.GENES:
		var al: Array = Data.ALLELES[g]
		for i in 3:
			pool.append(al[i])
		if dex.has(Data.mythic(g)):
			pool.append(Data.mythic(g))
	var a: String = pool[rng.randi() % pool.size()]
	fad = {"allele": a, "until": day + Data.FAD_DAYS}
	next_fad = day + rng.randi_range(Data.FAD_EVERY[0], Data.FAD_EVERY[1])
	ev.emit("fad", {"allele": a})

# ---------------------------------------------------------------- dragons
func _new_dragon() -> Dragon:
	var d := Dragon.new()
	d.id = next_id
	next_id += 1
	d.name = _name()
	dragons[d.id] = d
	return d

## A name no living dragon (owned, egg or in the shop) is using.
func _name() -> String:
	var in_use := {}
	for id: int in dragons:
		var d: Dragon = dragons[id]
		if d.state in ["egg", "baby", "adult", "wild"]:
			in_use[d.name] = true
	var pool: Array = Data.NAMES.filter(func(n): return not in_use.has(n))
	var n: String
	if pool.is_empty():
		n = "%s %d" % [Data.NAMES[rng.randi() % Data.NAMES.size()], next_id]
	else:
		n = pool[rng.randi() % pool.size()]
	return n

func _pick(gene: String) -> String:
	var f: Dictionary = Data.FOUNDER_FREQ[gene]
	var r := rng.randf()
	for al: String in f:
		r -= f[al]
		if r <= 0.0:
			return al
	return f.keys()[0]

## A wild dragon. force_rare makes sure it hides a rare allele somewhere.
func _wild(force_rare: bool = false) -> Dragon:
	var d := _new_dragon()
	for g: String in Data.GENES:
		d.genes[g] = [_pick(g), _pick(g)]
	if force_rare:
		var g: String = Data.GENES[rng.randi() % Data.GENES.size()]
		d.genes[g] = [Data.ALLELES[g][rng.randi() % 2], Data.ALLELES[g][2]]
	d.state = "wild"
	Lineage.init(self, d)
	return d

func _place(d: Dragon) -> void:
	var i := free_pen()
	pens[i] = d.id
	d.pen = i
	_check_dex(d)

func _remove(d: Dragon, why: String) -> void:
	if d.pen >= 0:
		pens[d.pen] = -1
	d.pen = -1
	for i in 2:
		if nest[i] == d.id:
			nest[i] = -1
	d.state = why

func _check_dex(d: Dragon) -> void:
	for g: String in Data.GENES:
		var al := d.p(g)
		if not dex.has(al):
			dex[al] = day
			ev.emit("dex", {"allele": al, "id": d.id})
	if not won:
		for g: String in Data.GENES:
			if d.p(g) != Data.mythic(g):
				return
		won = true
		ev.emit("legend", {"id": d.id})

func _hatch(i: int) -> void:
	var inc: Dictionary = incubators[i]
	var d: Dragon = dragons[inc.egg]
	inc.egg = -1
	var before := Lineage.snapshot(self)
	d.state = "baby"
	d.born = t
	d.grow = 0.0
	Lineage.learn(self, d)
	var clues := Lineage.diff(self, before, d.id)
	_place(d)
	ev.emit("hatched", {"id": d.id, "incubator": i, "clues": clues})

# ---------------------------------------------------------------- player actions (return "" on success, else why not)
func to_nest(id: int) -> String:
	var d := dragon(id)
	if d == null or not d.home():
		return "Not here"
	if d.state != "adult":
		return "Too young"
	if id in nest:
		return "Already in the nest"
	var slot := nest.find(-1)
	if slot < 0:
		return "Nest is full"
	nest[slot] = id
	ev.emit("nest", {})
	return ""

func from_nest(id: int) -> void:
	for i in 2:
		if nest[i] == id:
			nest[i] = -1
	ev.emit("nest", {})

func breed() -> String:
	var why := breed_block()
	if why != "":
		return why
	var x: Dragon = dragons[nest[0]]
	var y: Dragon = dragons[nest[1]]
	var e := _new_dragon()
	e.a = x.id
	e.b = y.id
	for g: String in Data.GENES:
		var gx: Array = x.genes[g]
		var gy: Array = y.genes[g]
		e.genes[g] = [gx[rng.randi() % 2], gy[rng.randi() % 2]]
	if rng.randf() < mut_chance():
		var myth := rng.randf() < Data.MUT_MYTHIC
		var g := _mut_gene(x, y) if myth else String(Data.GENES[rng.randi() % Data.GENES.size()])
		var pair: Array = e.genes[g]
		var k := rng.randi() % 2
		var to := Data.mythic(g) if myth else Data.rare(g)
		if pair[k] != to:    # a copy that already was that allele hasn't mutated: no sparkle
			pair[k] = to
			e.strange = [g]
			stats.sparkles += 1
	e.state = "egg"
	var i := free_incubator()
	incubators[i] = {"egg": e.id, "t0": t, "dur": Data.HATCH / hatch_mult()}
	x.rest_until = t + Data.REST
	y.rest_until = t + Data.REST
	stats.bred += 1
	nest = [-1, -1]
	ev.emit("laid", {"id": e.id, "incubator": i, "a": x.id, "b": y.id})
	return ""

## Mythic mutations favour genes whose mythic the player has never owned.
func _mut_gene(x: Dragon, y: Dragon) -> String:
	var fresh := []
	for g: String in Data.GENES:
		if not dex.has(Data.mythic(g)):
			fresh.append(g)
	var pool: Array = fresh if not fresh.is_empty() else Data.GENES
	return pool[rng.randi() % pool.size()]

func sell(id: int) -> String:
	var d := dragon(id)
	if d == null or not d.home():
		return "Not here"
	var price := value(d)
	for g: String in Data.GENES:
		var al := d.p(g)
		demand[al] = snappedf(maxf(Data.DEMAND_MIN, float(demand[al]) - Data.SELL_DENT), 0.0001)
	coins += price
	stats.sold += 1
	stats.earned += price
	_remove(d, "sold")
	ev.emit("sold", {"id": id, "price": price})
	return ""

func buy(id: int) -> String:
	var d := dragon(id)
	if d == null or not shop.has(id):
		return "Gone"
	var price := shop_price(d)
	if coins < price:
		return "Not enough coins"
	if free_pen() < 0:
		return "No free pen"
	coins -= price
	shop.erase(id)
	d.state = "adult"
	d.bought = true
	_place(d)
	ev.emit("bought", {"id": id, "price": price})
	return ""

func fill_order(oid: int, id: int) -> String:
	var o := {}
	for x: Dictionary in orders:
		if x.id == oid:
			o = x
	var d := dragon(id)
	if o.is_empty() or d == null or not d.home():
		return "Gone"
	if not matches(d, o):
		return "Doesn't match"
	coins += int(o.reward)
	stats.earned += int(o.reward)
	stats.orders += 1
	orders.erase(o)
	_remove(d, "sold")
	ev.emit("order_done", {"order": o, "id": id})
	return ""

func upgrade(k: String) -> String:
	var c := upgrade_cost(k)
	if c < 0:
		return "Maxed"
	if coins < c:
		return "Not enough coins"
	coins -= c
	ups[k] = lvl(k) + 1
	match k:
		"pen":
			pens.append(-1)
		"incubator":
			incubators.append({"egg": -1, "t0": 0.0, "dur": 1.0})
	ev.emit("upgrade", {"key": k, "level": ups[k]})
	return ""

func lens(id: int, gene: String) -> String:
	var d := dragon(id)
	if lvl("lens") == 0:
		return "Buy the Gene Lens first"
	if d == null or not d.home():
		return "Not here"
	if (lensed.get(id, []) as Array).has(gene):
		return "Already read"
	if coins < Data.LENS_COST:
		return "Not enough coins"
	coins -= Data.LENS_COST
	var before := Lineage.snapshot(self)
	if not lensed.has(id):
		lensed[id] = []
	(lensed[id] as Array).append(gene)
	d.notes[gene] = {d.hidden(gene): "ok"}
	Lineage.reveal(self, d, gene)
	ev.emit("lens", {"id": id, "gene": gene, "allele": d.hidden(gene), "clues": Lineage.diff(self, before, id)})
	return ""

# ---------------------------------------------------------------- market internals
func _refresh_shop() -> void:
	for id: int in shop:
		dragons.erase(id)    # never owned: no family to keep
	shop = []
	for i in Data.SHOP_SIZE:
		shop.append(_wild(rng.randf() < 0.25).id)

func _new_order() -> void:
	var n := 1
	var r := rng.randf()
	if day > 3 and r < 0.45:
		n = 2
	if day > 8 and r < 0.15:
		n = 3
	var genes: Array = Data.GENES.duplicate()
	for i in range(genes.size() - 1, 0, -1):   # Array.shuffle() uses the global rng
		var j := rng.randi() % (i + 1)
		var tmp: String = genes[i]
		genes[i] = genes[j]
		genes[j] = tmp
	var want := {}
	var pts := 0.0
	for i in n:
		var g: String = genes[i]
		var al: Array = Data.ALLELES[g]
		var roll := rng.randf()
		var tier := 0
		if dex.has(al[3]) and roll < 0.18:
			tier = 3
		elif roll < 0.45:
			tier = 2
		else:
			tier = rng.randi() % 2
		want[g] = al[tier]
		pts += Data.TRAIT_POINTS[tier]
	var reward := int(round((pts * Data.ORDER_MULT + Data.ORDER_BONUS + Data.BASE_VALUE) / 10.0)) * 10
	orders.append({"id": next_order_id, "want": want, "reward": reward,
		"until": day + rng.randi_range(Data.ORDER_DAYS[0], Data.ORDER_DAYS[1])})
	next_order_id += 1

# ---------------------------------------------------------------- save
const SAVE_VARS := ["t", "day", "coins", "next_id", "pens", "nest", "incubators", "demand", "fad", "next_fad",
	"orders", "next_order_id", "shop", "ups", "dex", "lensed", "won", "stats"]

func to_dict() -> Dictionary:
	var out := {"v": 1, "rng_state": str(rng.state), "rng_seed": str(rng.seed)}
	for k: String in SAVE_VARS:
		out[k] = get(k)
	var dd := {}
	for id: int in dragons:
		dd[str(id)] = dragons[id].to_dict()
	out["dragons"] = dd
	return out

static func from_dict(s: Dictionary) -> World:
	var w := World.new()
	w.rng.seed = int(s.get("rng_seed", "0"))
	w.rng.state = int(s.get("rng_state", "0"))
	for k: String in SAVE_VARS:
		if s.has(k):
			var v: Variant = s[k]
			if typeof(w.get(k)) == TYPE_INT:
				v = int(v)
			w.set(k, v)
	w.pens = (w.pens as Array).map(func(x): return int(x))
	w.nest = (w.nest as Array).map(func(x): return int(x))
	w.shop = (w.shop as Array).map(func(x): return int(x))
	for inc: Dictionary in w.incubators:
		inc.egg = int(inc.egg)
	for o: Dictionary in w.orders:
		o.id = int(o.id)
		o.until = int(o.until)
		o.reward = int(o.reward)
	if w.fad.has("until"):
		w.fad.until = int(w.fad.until)
	for dct: Dictionary in [w.ups, w.stats, w.dex]:
		for k: String in dct.keys():
			dct[k] = int(dct[k])
	var lz := {}
	for k: String in w.lensed:
		lz[int(k)] = w.lensed[k]
	w.lensed = lz
	for k: String in (s.get("dragons", {}) as Dictionary):
		var d := Dragon.from_dict(s.dragons[k])
		w.dragons[d.id] = d
	return w
