class_name Data
## Every tuning number and static table in one place.

# ---------------------------------------------------------------- time (seconds of game time at 1x)
const DAY := 20.0
const HATCH := 30.0
const GROW := 45.0
const REST := 20.0

# ---------------------------------------------------------------- start
const START_COINS := 350
const START_PENS := 4
const MAX_PENS := 12
const START_INCUBATORS := 1

# ---------------------------------------------------------------- genetics
const GENES := ["colour", "horns", "wings", "pattern"]
const GENE_NAMES := {"colour": "Colour", "horns": "Horns", "wings": "Wings", "pattern": "Pattern"}
## Alleles per gene, most dominant first. The last one is the mythic mutation.
const ALLELES := {
	"colour": ["red", "blue", "gold", "prism"],
	"horns": ["short", "long", "ram", "crystal"],
	"wings": ["leather", "feather", "gossamer", "flame"],
	"pattern": ["plain", "spots", "bands", "stars"],
}
## Wild stock. Mythic alleles never appear here.
const FOUNDER_FREQ := {
	"colour": {"red": 0.52, "blue": 0.34, "gold": 0.14},
	"horns": {"short": 0.52, "long": 0.34, "ram": 0.14},
	"wings": {"leather": 0.52, "feather": 0.34, "gossamer": 0.14},
	"pattern": {"plain": 0.52, "spots": 0.34, "bands": 0.14},
}
const TIER_NAMES := ["Common", "Common", "Rare", "Mythic"]
const ALLELE_NAMES := {
	"red": "Crimson", "blue": "Cobalt", "gold": "Gold", "prism": "Prism",
	"short": "Short", "long": "Long", "ram": "Ram", "crystal": "Crystal",
	"leather": "Leather", "feather": "Feathered", "gossamer": "Gossamer", "flame": "Flame",
	"plain": "Plain", "spots": "Spotted", "bands": "Banded", "stars": "Starry",
}
const ALLELE_COLORS := {
	"red": Color("c8352c"), "blue": Color("2f6fc0"), "gold": Color("e0a82a"), "prism": Color("c77dff"),
}

const MUT_BASE := 0.05
const MUT_MYTHIC := 0.5     # share of mutations that are mythic; the rest give the gene's rare allele

static func tier(allele: String) -> int:
	for g in GENES:
		var i: int = (ALLELES[g] as Array).find(allele)
		if i >= 0:
			return i
	return 0

static func gene_of(allele: String) -> String:
	for g in GENES:
		if (ALLELES[g] as Array).has(allele):
			return g
	return ""

static func mythic(gene: String) -> String:
	return (ALLELES[gene] as Array).back()

static func rare(gene: String) -> String:
	return ALLELES[gene][2]

## What a mutation can turn one copy of this gene into.
static func mutants(gene: String) -> Array:
	return [rare(gene), mythic(gene)]

# ---------------------------------------------------------------- market
const BASE_VALUE := 40.0
const TRAIT_POINTS := [20.0, 30.0, 90.0, 250.0]
const BABY_VALUE := 0.3
const SELL_DENT := 0.14       # demand lost per sale of a trait
const DEMAND_MIN := 0.4
const DEMAND_MAX := 1.8
const DEMAND_PULL := 0.25     # daily pull back toward 1.0
const DEMAND_NOISE := 0.12
const FAD_EVERY := [4, 7]     # days between fads
const FAD_DAYS := 3
const FAD_MULT := 2.0
const SHOP_SIZE := 3
const SHOP_MARKUP := 1.5          # must stay above the top stall multiplier
const MAX_ORDERS := 3
const ORDER_DAYS := [4, 8]
const ORDER_MULT := 2.6
const ORDER_BONUS := 80.0

# ---------------------------------------------------------------- upkeep
const FEED_ADULT := 10
const FEED_BABY := 4

# ---------------------------------------------------------------- upgrades
## costs per level; effect lists are indexed by level (0 = not bought).
const UPGRADES := {
	"pen": {"name": "New Pen", "desc": "Grow the island by one pen.", "cost": [150, 250, 400, 600, 900, 1300, 1800, 2500]},
	"incubator": {"name": "Incubator", "desc": "Hatch more eggs at once.", "cost": [500, 1400]},
	"heat": {"name": "Heat Lamp", "desc": "Eggs hatch faster.", "cost": [600, 1600], "mult": [1.0, 1.5, 2.2]},
	"feed": {"name": "Dragon Chow", "desc": "Babies grow up faster.", "cost": [500, 1400], "mult": [1.0, 1.6, 2.5]},
	"crystal": {"name": "Moon Crystal", "desc": "More sparkle eggs (mutations).", "cost": [900, 2400, 5000], "chance": [0.05, 0.09, 0.14, 0.2]},
	"lens": {"name": "Gene Lens", "desc": "Pay to read one hidden gene directly.", "cost": [1500]},
	"stall": {"name": "Market Stall", "desc": "Every sale pays more.", "cost": [1000, 2600], "mult": [1.0, 1.15, 1.3]},
}
const UPGRADE_ORDER := ["pen", "incubator", "heat", "feed", "crystal", "lens", "stall"]
const LENS_COST := 150

const NAMES := ["Ember", "Pip", "Scorch", "Bramble", "Cinder", "Mochi", "Rook", "Fizz", "Juniper", "Toast",
	"Nova", "Biscuit", "Sable", "Puck", "Wren", "Clover", "Ash", "Pepper", "Quill", "Rune", "Tango", "Zephyr",
	"Maple", "Comet", "Fennel", "Gizmo", "Hazel", "Indigo", "Jinx", "Kettle", "Lumen", "Mango", "Nettle",
	"Opal", "Pickle", "Quasar", "Radish", "Sprout", "Taffy", "Umber", "Vesper", "Waffle", "Yarrow", "Ziggy",
	"Blaze", "Crumpet", "Dusk", "Echo", "Flint", "Gumdrop", "Hops", "Ivy", "Jasper", "Kiwi", "Lark", "Moss",
	"Noodle", "Olive", "Plum", "Rusty", "Sorrel", "Tiko", "Velvet", "Whisk", "Yuzu", "Basil", "Cocoa"]

static func fmt(v: float) -> String:
	var n := int(round(v))
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out
