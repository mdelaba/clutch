class_name Art
## Texture, font and colour lookups shared by the view and the UI.

static var _cache := {}
static var _fonts := {}

static func tex(n: String) -> Texture2D:
	if not _cache.has(n):
		_cache[n] = load("res://assets/art/%s.svg" % n)
	return _cache[n]

static func icon(allele: String) -> Texture2D:
	return tex("icon_" + allele)

## Fredoka at a given weight (400 regular .. 700 bold).
static func font(weight: int = 600) -> Font:
	if not _fonts.has(weight):
		var f := FontVariation.new()
		f.base_font = load("res://assets/fonts/Fredoka.ttf")
		# Web builds have no system fonts: bundle the symbols and emoji Fredoka lacks.
		f.fallbacks = [load("res://assets/fonts/DejaVuSansBold-symbols.ttf"), load("res://assets/fonts/NotoColorEmoji-subset.ttf")]
		f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
		_fonts[weight] = f
	return _fonts[weight]

static func body_color(d: Dragon) -> Color:
	return Data.ALLELE_COLORS[d.p("colour")]

const INK := Color("2b1d2e")
const CREAM := Color("fff8ea")
const GREEN := Color("5cc46a")
const ORANGE := Color("ff9a3a")
const PINK := Color("ff5a8a")
const PURPLE := Color("8a5ae8")
const BLUE := Color("3f8fe8")
const RED := Color("e8453c")
const GOLD := Color("f5bf2a")
