class_name Lineage
## What the player can deduce about hidden alleles. Each dragon's hidden allele starts as a list
## of candidates (anything no more dominant than what it shows; wild stock never carries a mythic)
## and the list shrinks as its family hatches. Ported from Wyrmstead.

static func seen(d: Dragon) -> bool:
	return d != null and d.state != "egg"

static func _parent(w: World, id: int) -> Dragon:
	var d := w.dragon(id)
	return d if seen(d) else null

static func is_mut(gene: String, al: String) -> bool:
	return Data.mythic(gene) == al

## 0: no mutation in this egg; 1: a mutation somewhere, gene unknown; 2: a mutation in this gene for sure.
static func _mut_mode(c: Dragon, gene: String) -> int:
	if c.strange.is_empty():
		return 0
	if c.strange_known.is_empty():
		return 1
	return 2 if gene in c.strange_known else 0

static func start(w: World, d: Dragon, gene: String) -> Array:
	var s := d.p(gene)
	var stock := w.dragon(d.a) == null and w.dragon(d.b) == null
	var al: Array = Data.ALLELES[gene]
	var out := []
	for x: String in al:
		if al.find(x) >= al.find(s) and (not stock or x == s or (Data.FOUNDER_FREQ[gene] as Dictionary).has(x)):
			out.append(x)
	return out

static func init(w: World, d: Dragon) -> void:
	for gene: String in Data.GENES:
		d.cands[gene] = start(w, d, gene)

static func _dom(w: World, d: Dragon, gene: String) -> Array:
	if not d.cands.has(gene):
		d.cands[gene] = start(w, d, gene)
	return d.cands[gene]

static func _fits(gene: String, sc: String, oc: String, gp: Array, gq: Array, mode: int) -> bool:
	if mode < 2 and ((sc in gp and oc in gq) or (oc in gp and sc in gq)):
		return true
	if mode > 0:
		var m := Data.mythic(gene)
		var either := gp + gq
		return (sc == m and oc in either) or (oc == m and sc in either)
	return false

## Narrows the hidden alleles of one family (two parents + child). Returns dragons whose candidates shrank.
static func _revise(w: World, c: Dragon, gene: String) -> Array:
	var par := [_parent(w, c.a), _parent(w, c.b)]
	var doms := []
	for pp: Dragon in par:
		doms.append(_dom(w, pp, gene) if pp else [""])
	var dc := _dom(w, c, gene)
	var free: Array = (Data.FOUNDER_FREQ[gene] as Dictionary).keys()
	var mode := _mut_mode(c, gene)
	var sup := [{}, {}, {}]
	var p0: Dragon = par[0]
	var p1: Dragon = par[1]
	for op: String in doms[0]:
		var gp: Array = [p0.p(gene), op] if p0 else free
		for oq: String in doms[1]:
			var gq: Array = [p1.p(gene), oq] if p1 else free
			for oc: String in dc:
				if _fits(gene, c.p(gene), oc, gp, gq, mode):
					sup[0][op] = true
					sup[1][oq] = true
					sup[2][oc] = true
	var shrank := []
	var who := [p0, p1, c]
	for i in 3:
		var d: Dragon = who[i]
		var si: Dictionary = sup[i]
		if d == null or si.is_empty():
			continue
		var cur: Array = d.cands[gene]
		var keep := cur.filter(func(x): return si.has(x))
		if keep.size() < cur.size():
			d.cands[gene] = keep
			shrank.append(d)
	return shrank

static func kids(w: World) -> Dictionary:
	var out := {}
	for id: int in w.dragons:
		var d: Dragon = w.dragons[id]
		if seen(d):
			for pid: int in [d.a, d.b]:
				if pid >= 0:
					if not out.has(pid):
						out[pid] = []
					(out[pid] as Array).append(d.id)
	return out

static func _propagate(w: World, kmap: Dictionary, queue: Array, gene: String) -> Dictionary:
	var inq := {}
	for id: int in queue:
		inq[id] = true
	var changed := {}
	while not queue.is_empty():
		var cid: int = queue.pop_back()
		inq.erase(cid)
		for d: Dragon in _revise(w, w.dragon(cid), gene):
			changed[d.id] = true
			for f: int in [d.id] + (kmap.get(d.id, []) as Array):
				if not inq.has(f) and seen(w.dragon(f)):
					queue.append(f)
					inq[f] = true
	return changed

## A snapshot of every dragon's candidates, to diff after learning.
static func snapshot(w: World) -> Dictionary:
	var out := {}
	for id: int in w.dragons:
		var d: Dragon = w.dragons[id]
		if seen(d):
			out[id] = d.cands.duplicate(true)
	return out

## Clues since a snapshot: [{id, gene, ruled_out: [...], left: [...]}] for dragons other than skip.
static func diff(w: World, before: Dictionary, skip: int = -1) -> Array:
	var out := []
	for id: int in before:
		if id == skip:
			continue
		var d := w.dragon(id)
		var old: Dictionary = before[id]
		for gene: String in Data.GENES:
			var o: Array = old.get(gene, [])
			var n: Array = d.possible(gene)
			if n.size() < o.size():
				out.append({"id": id, "gene": gene, "out": o.filter(func(x): return not n.has(x)), "left": n.duplicate()})
	return out

## After a hatching: set the hatchling's candidates and narrow its family.
static func learn(w: World, c: Dragon) -> void:
	init(w, c)
	var kmap := kids(w)
	for gene: String in Data.GENES:
		_propagate(w, kmap, [c.id], gene)
	settle_sparkles(w)

## A sparkle dragon hides exactly one mythic. Once only one gene can still hold it, that gene is known.
static func settle_sparkles(w: World) -> void:
	var again := true
	while again:
		again = false
		for id: int in w.dragons:
			var d: Dragon = w.dragons[id]
			if not seen(d) or not d.sparkle_open():
				continue
			var could := []
			for gene: String in Data.GENES:
				if d.possible(gene).has(Data.mythic(gene)) or d.p(gene) == Data.mythic(gene):
					could.append(gene)
			if could.size() == 1:
				d.strange_known = could
				rebuild(w)
				again = true
				break

## The Gene Lens: the player now knows this hidden allele.
static func reveal(w: World, d: Dragon, gene: String) -> void:
	d.cands[gene] = [d.hidden(gene)]
	if d.strange.has(gene):
		d.strange_known = d.strange.duplicate()
	var kmap := kids(w)
	var q := [d.id] + (kmap.get(d.id, []) as Array)
	for g: String in Data.GENES:
		_propagate(w, kmap, q.duplicate(), g)
	settle_sparkles(w)

## Recomputes every candidate from the whole family tree, keeping lens readings.
static func rebuild(w: World) -> void:
	var all := []
	for id: int in w.dragons:
		var d: Dragon = w.dragons[id]
		if seen(d):
			d.cands = {}
			init(w, d)
			for gene: String in w.lensed.get(id, []):
				d.cands[gene] = [d.hidden(gene)]
			all.append(id)
	var kmap := kids(w)
	for gene: String in Data.GENES:
		_propagate(w, kmap, all.duplicate(), gene)

# ---------------------------------------------------------------- planning
## What a parent passes on as {allele or "?": prob} from what the player knows.
static func gametes(d: Dragon, gene: String, mine: bool = false) -> Array:
	var c: Array = d.noted(gene) if mine else d.possible(gene)
	return [[d.p(gene), 0.5], [c[0] if c.size() == 1 else c, 0.5]]

## Odds of each visible outcome for a pairing, per gene: {gene: [[label, prob], ...]}.
## Outcomes that depend on what is still hidden are labelled "?".
## mine = use the player's notes for the hidden slots instead of the true deduction.
static func pairing_odds(x: Dragon, y: Dragon, mine: bool = false) -> Dictionary:
	var out := {}
	for gene: String in Data.GENES:
		var acc := {}
		for gx: Array in gametes(x, gene, mine):
			for gy: Array in gametes(y, gene, mine):
				var label := _combine(gene, gx[0], gy[0])
				acc[label] = acc.get(label, 0.0) + float(gx[1]) * float(gy[1])
		var arr := []
		for k: String in acc:
			arr.append([k, acc[k]])
		arr.sort_custom(func(pp, q): return (pp[0] != "?" and q[0] == "?") or (pp[0] == "?") == (q[0] == "?") and pp[1] > q[1])
		out[gene] = arr
	return out

static func _combine(gene: String, x: Variant, y: Variant) -> String:
	var looks := {}
	for i: String in (x if x is Array else [x]):
		for j: String in (y if y is Array else [y]):
			looks[Dragon.show(gene, [i, j])] = true
	return looks.keys()[0] if looks.size() == 1 else "?"

## Would this pairing's young tell us something about x's hidden allele for this gene?
static func reveals(x: Dragon, mate: Dragon, gene: String) -> bool:
	var dom := x.possible(gene)
	if dom.size() < 2:
		return false
	var gm: Array = [mate.p(gene)] + mate.possible(gene)
	var first := []
	for i in dom.size():
		var looks := {}
		for al: String in [x.p(gene), dom[i]]:
			for bl: String in gm:
				looks[Dragon.show(gene, [al, bl])] = true
		var k := looks.keys()
		k.sort()
		if i == 0:
			first = k
		elif k != first:
			return true
	return false
