class_name Bot
## A simple test player for balance runs and screenshots. skill 0 = random, 1 = sensible.

static func act(w: World, skill: int = 1) -> void:
	# orders first: they pay the most
	for o: Dictionary in w.orders.duplicate():
		for d: Dragon in w.owned():
			if w.matches(d, o) and w.owned().filter(func(x): return x.state == "adult").size() > 2:
				w.fill_order(int(o.id), d.id)
				break
	# upgrades
	for k: String in ["incubator", "pen", "heat", "crystal", "feed", "stall", "pen", "crystal"]:
		var c := w.upgrade_cost(k)
		if c > 0 and w.coins > c + w.upkeep() * 4 + 60:
			w.upgrade(k)
			break
	# buy wild stock while there's room
	if w.free_pen() >= 0 and w.owned().size() < 3 + w.pens.size() / 3:
		for id: int in w.shop:
			var d := w.dragon(id)
			if w.coins > w.shop_price(d) + w.upkeep() * 3:
				w.buy(id)
				break
	# breed
	if w.free_incubator() >= 0:
		var ready := w.owned().filter(func(d): return w.can_breed(d))
		if ready.size() >= 2:
			var pair := _pick_pair(w, ready, skill)
			w.nest = [-1, -1]
			w.to_nest(pair[0].id)
			w.to_nest(pair[1].id)
			w.breed()
	# make room for hatching eggs, or raise cash before upkeep
	var waiting := false
	for inc: Dictionary in w.incubators:
		if inc.egg >= 0 and w.t >= float(inc.t0) + float(inc.dur):
			waiting = true
	if (waiting and w.free_pen() < 0) or w.coins < w.upkeep() * 2:
		var worst: Dragon = null
		var ws := INF
		for d: Dragon in w.owned():
			var s := _keep_score(d) if skill > 0 else randf()
			if s < ws:
				ws = s
				worst = d
		if worst and w.owned().size() > 2:
			w.sell(worst.id)

static func _keep_score(d: Dragon) -> float:
	var s := 0.0
	for g: String in Data.GENES:
		s += Data.TRAIT_POINTS[Data.tier(d.p(g))]
		for c: String in d.possible(g):
			s += Data.TRAIT_POINTS[Data.tier(c)] / float(d.possible(g).size()) * 0.6
	if not d.strange.is_empty():
		s += 400.0
	if d.state == "baby":
		s *= 0.9
	return s

static func _pick_pair(w: World, ready: Array, skill: int) -> Array:
	if skill == 0:
		ready.shuffle()
		return [ready[0], ready[1]]
	var best := []
	var bs := -INF
	for i in ready.size():
		for j in range(i + 1, ready.size()):
			var a: Dragon = ready[i]
			var b: Dragon = ready[j]
			var s := _keep_score(a) + _keep_score(b) + randf() * 40.0
			for g: String in Data.GENES:
				var m := Data.mythic(g)
				if (a.possible(g).has(m) or a.p(g) == m) and (b.possible(g).has(m) or b.p(g) == m):
					s += 600.0
			if s > bs:
				bs = s
				best = [a, b]
	return best
