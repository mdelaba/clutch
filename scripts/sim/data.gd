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
	"horns": ["nubs", "spikes", "crown", "crystal"],
	"wings": ["bat", "feather", "fairy", "flame"],
	"pattern": ["plain", "spots", "stripes", "stars"],
}
## Wild stock. Mythic alleles never appear here.
const FOUNDER_FREQ := {
	"colour": {"red": 0.52, "blue": 0.34, "gold": 0.14},
	"horns": {"nubs": 0.52, "spikes": 0.34, "crown": 0.14},
	"wings": {"bat": 0.52, "feather": 0.34, "fairy": 0.14},
	"pattern": {"plain": 0.52, "spots": 0.34, "stripes": 0.14},
}
const TIER_NAMES := ["Common", "Common", "Rare", "Mythic"]
const ALLELE_NAMES := {
	"red": "Red", "blue": "Blue", "gold": "Gold", "prism": "Prism",
	"nubs": "Nubs", "spikes": "Spikes", "crown": "Crown", "crystal": "Crystal",
	"bat": "Bat", "feather": "Feather", "fairy": "Fairy", "flame": "Flame",
	"plain": "Plain", "spots": "Spots", "stripes": "Stripes", "stars": "Stars",
}
const ALLELE_COLORS := {
	"red": Color("e8453c"), "blue": Color("3f8fe8"), "gold": Color("f5bf2a"), "prism": Color("c77dff"),
	"nubs": Color("d9c7a7"), "spikes": Color("b8b0c8"), "crown": Color("f5bf2a"), "crystal": Color("6ff0ff"),
	"bat": Color("8a6a8f"), "feather": Color("f0ece0"), "fairy": Color("9ff0d8"), "flame": Color("ff8a2a"),
	"plain": Color("bdbdbd"), "spots": Color("7a6a5a"), "stripes": Color("4a4a5a"), "stars": Color("ffe46b"),
}

const MUT_BASE := 0.04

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

# ---------------------------------------------------------------- market
const BASE_VALUE := 40.0
const TRAIT_POINTS := [20.0, 30.0, 90.0, 350.0]
const BABY_VALUE := 0.5
const SELL_DENT := 0.14       # demand lost per sale of a trait
const DEMAND_MIN := 0.4
const DEMAND_MAX := 1.8
const DEMAND_PULL := 0.25     # daily pull back toward 1.0
const DEMAND_NOISE := 0.12
const FAD_EVERY := [4, 7]     # days between fads
const FAD_DAYS := 3
const FAD_MULT := 2.0
const SHOP_SIZE := 3
const SHOP_MARKUP := 1.25
const MAX_ORDERS := 3
const ORDER_DAYS := [4, 8]
const ORDER_MULT := 2.6
const ORDER_BONUS := 80.0

# ---------------------------------------------------------------- upkeep
const FEED_ADULT := 6
const FEED_BABY := 3

# ---------------------------------------------------------------- upgrades
## costs per level; effect lists are indexed by level (0 = not bought).
const UPGRADES := {
	"pen": {"name": "New Pen", "desc": "Grow the island by one pen.", "cost": [120, 200, 320, 480, 700, 950, 1250, 1600]},
	"incubator": {"name": "Incubator", "desc": "Hatch more eggs at once.", "cost": [260, 650]},
	"heat": {"name": "Heat Lamp", "desc": "Eggs hatch faster.", "cost": [300, 850], "mult": [1.0, 1.5, 2.2]},
	"feed": {"name": "Dragon Chow", "desc": "Babies grow up faster.", "cost": [250, 700], "mult": [1.0, 1.6, 2.5]},
	"crystal": {"name": "Moon Crystal", "desc": "More sparkle eggs (mythic mutations).", "cost": [450, 1200, 2800], "chance": [0.04, 0.08, 0.13, 0.2]},
	"lens": {"name": "Gene Lens", "desc": "Pay to read one hidden gene directly.", "cost": [900]},
	"stall": {"name": "Market Stall", "desc": "Every sale pays more.", "cost": [500, 1400], "mult": [1.0, 1.15, 1.3]},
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
