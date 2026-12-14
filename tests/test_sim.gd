extends SceneTree
## Headless checks: inheritance ratios, deduction soundness, save round trip.

var fails := 0

func check(c: bool, msg: String) -> void:
	if not c:
		fails += 1
		print("FAIL: ", msg)

func _init() -> void:
	_ratios()
	_deduction_sound()
	_save_roundtrip()
	print("tests done, fails=", fails)
	quit(1 if fails > 0 else 0)

func _ratios() -> void:
	var w := World.new(1)
	w.new_game()
	w.ups.crystal = 0
	var x: Dragon = w.owned()[0]
	var y: Dragon = w.owned()[1]
	x.genes.colour = ["red", "gold"]
	y.genes.colour = ["blue", "gold"]
	var gold := 0
	var n := 4000
	for i in n:
		w.nest = [x.id, y.id]
		x.rest_until = 0.0
		y.rest_until = 0.0
		w.incubators[0].egg = -1
		check(w.breed() == "", "breed ok")
		var e: Dragon = w.dragons[w.incubators[0].egg]
		if e.p("colour") == "gold":
			gold += 1
		w.dragons.erase(e.id)
	var r := float(gold) / n
	check(absf(r - 0.25) < 0.03, "gold x gold carriers ~25%%, got %f" % r)

## Candidates must always contain the true hidden allele, across long random games.
func _deduction_sound() -> void:
	for seed in 6:
		var w := World.new(100 + seed)
		w.new_game()
		w.coins = 100000
		for k in ["pen", "pen", "pen", "pen", "incubator", "incubator", "crystal", "crystal", "crystal", "heat", "feed"]:
			w.upgrade(k)
		for step in 1500:
			if w.free_pen() >= 0 and w.owned().size() < 6 and not w.shop.is_empty():
				w.buy(w.shop[0])
			var ad := w.owned().filter(func(d): return w.can_breed(d))
			if ad.size() >= 2 and w.free_incubator() >= 0:
				ad.shuffle()
				w.nest = [-1, -1]
				w.to_nest(ad[0].id)
				w.to_nest(ad[1].id)
				w.breed()
			if w.free_pen() < 0 and w.rng.randf() < 0.3:
				var own := w.owned()
				w.sell(own[w.rng.randi() % own.size()].id)
			w.coins = 100000
			w.tick(1.0)
		var checked := 0
		for id: int in w.dragons:
			var d: Dragon = w.dragons[id]
			if d.state == "egg" or d.state == "wild":
				continue
			for g: String in Data.GENES:
				checked += 1
				check(d.possible(g).has(d.hidden(g)), "seed %d dragon %d %s hides %s not in %s" % [seed, id, g, d.hidden(g), str(d.possible(g))])
			if not d.strange_known.is_empty():
				check(d.strange_known == d.strange, "sparkle gene right")
		print("seed ", seed, ": dragons ", w.dragons.size(), " checks ", checked, " sparkles ", w.stats.sparkles, " dex ", w.dex.size())

func _save_roundtrip() -> void:
	var w := World.new(7)
	w.new_game()
	for i in 300:
		w.tick(1.0)
	var s := JSON.stringify(w.to_dict())
	var w2 := World.from_dict(JSON.parse_string(s))
	check(JSON.stringify(w2.to_dict()) == s, "save round trip")
	w.tick(50.0)
	w2.tick(50.0)
	check(_core(w2) == _core(w), "deterministic after load")

## The save with demand rounded (JSON keeps ~15 digits, so the last bits may differ).
func _core(w: World) -> String:
	var d := w.to_dict()
	var dm := {}
	for k: String in w.demand:
		dm[k] = snappedf(w.demand[k], 0.000001)
	d.demand = dm
	return JSON.stringify(d)
