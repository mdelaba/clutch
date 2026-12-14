class_name Dragon
extends RefCounted
## One dragon or egg. genes[gene] = [allele, allele]; the dragon shows the more dominant one.

var id := -1
var name := ""
var a := -1                 # parent ids (no sexes); -1 = wild stock
var b := -1
var genes := {}
var cands := {}             # gene -> what the hidden allele could still be (see Lineage)
var strange := []           # genes where a mutation arose in this egg (at most one)
var strange_known := []     # strange genes the player has identified
var state := "egg"          # egg, baby, adult, wild, sold, gone
var born := 0.0             # game time it hatched
var grow := 0.0             # 0..1 while a baby
var pen := -1
var rest_until := 0.0
var bought := false

const SAVE_KEYS := ["id", "name", "a", "b", "genes", "cands", "strange", "strange_known", "state", "born", "grow", "pen", "rest_until", "bought"]

static func show(gene: String, pair: Array) -> String:
	var al: Array = Data.ALLELES[gene]
	return pair[0] if al.find(pair[0]) <= al.find(pair[1]) else pair[1]

## What this dragon shows for a gene.
func p(gene: String) -> String:
	return show(gene, genes[gene])

## The allele it really hides (simulation only: the UI shows cands).
func hidden(gene: String) -> String:
	var pair: Array = genes[gene]
	return pair[1] if pair[0] == p(gene) else pair[0]

func possible(gene: String) -> Array:
	return cands.get(gene, [])

func known(gene: String) -> bool:
	return possible(gene).size() == 1

func home() -> bool:
	return state == "baby" or state == "adult"

func sparkle_open() -> bool:
	return not strange.is_empty() and strange_known.is_empty()

func to_dict() -> Dictionary:
	var out := {}
	for k: String in SAVE_KEYS:
		out[k] = get(k)
	return out

static func from_dict(dd: Dictionary) -> Dragon:
	var d := Dragon.new()
	for k: String in SAVE_KEYS:
		if dd.has(k):
			var v: Variant = dd[k]
			if k in ["id", "a", "b", "pen"]:
				v = int(v)
			d.set(k, v)
	return d
