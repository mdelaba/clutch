class_name DragonView
extends Node2D
## A cartoon dragon built from stacked SVG parts, tinted by its genes. Origin = between its feet.
## Idles on its own: bobs, blinks, flaps, and (in a pen) wanders a little.

const FEET := Vector2(260, 466)
const WING_PIVOT := Vector2(300, 262)
const EYE_PIVOT := Vector2(429, 149)

var dragon: Dragon
var base_scale := 0.26
var wander := false
var wander_rx := 60.0
var home_pos := Vector2.ZERO
var idle := true            # false while the game is paused: no bob/blink/flap/wander (hops and tweens still play)
var selected := false:
	set(v):
		if v != selected:
			selected = v
			queue_redraw()

var _rig: Node2D
var _wing_pivot: Node2D
var _eye_pivot: Node2D
var _body: Sprite2D
var _belly: Sprite2D
var _stars: Sprite2D
var _horns: Sprite2D
var _wing: Sprite2D
var _t := 0.0
var _blink := 2.0
var _flap := 0.0
var _next_flap := 3.0
var _walk_target := 0.0
var _walk_wait := 2.0
var _hop := 0.0
var _face := 1.0

static var _prism: ShaderMaterial

func _init(d: Dragon = null, s: float = 0.26) -> void:
	dragon = d
	base_scale = s

func _ready() -> void:
	_t = randf() * 10.0
	_rig = Node2D.new()
	add_child(_rig)
	_wing_pivot = Node2D.new()
	_wing_pivot.position = WING_PIVOT - FEET
	_rig.add_child(_wing_pivot)
	_wing = _part(_wing_pivot, -WING_PIVOT)
	_body = _part(_rig, -FEET)
	_belly = _part(_rig, -FEET)
	_stars = _part(_rig, -FEET)
	_horns = _part(_rig, -FEET)
	var face := _part(_rig, -FEET)
	face.texture = Art.tex("face")
	_eye_pivot = Node2D.new()
	_eye_pivot.position = EYE_PIVOT - FEET
	_rig.add_child(_eye_pivot)
	var eye := _part(_eye_pivot, -EYE_PIVOT)
	eye.texture = Art.tex("eye")
	refresh()

func _part(parent: Node2D, off: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.centered = false
	s.offset = off
	parent.add_child(s)
	return s

## Re-reads the genes and growth.
func refresh() -> void:
	if dragon == null or _body == null:
		return
	var col := dragon.p("colour")
	var pat := dragon.p("pattern")
	var c: Color = Data.ALLELE_COLORS[col]
	_body.texture = Art.tex("body_" + ("plain" if pat == "stars" else pat))
	_belly.texture = Art.tex("belly")
	_stars.texture = Art.tex("stars")
	_stars.visible = pat == "stars"
	_horns.texture = Art.tex("horns_" + dragon.p("horns"))
	var w := dragon.p("wings")
	_wing.texture = Art.tex("wing_" + w)
	if col == "prism":
		_body.material = _prism_mat()
		_belly.material = _prism_mat()
		_body.self_modulate = Color.WHITE
		_belly.self_modulate = Color.WHITE
	else:
		_body.material = null
		_belly.material = null
		_body.self_modulate = c
		_belly.self_modulate = c.lerp(Color("f0dcb4"), 0.6)
	match w:
		"leather":
			_wing.self_modulate = (c if col != "prism" else Color("c77dff")).darkened(0.1)
		"feather":
			_wing.self_modulate = (c if col != "prism" else Color("c77dff")).lerp(Color.WHITE, 0.72)
		_:
			_wing.self_modulate = Color.WHITE
	_apply_scale()

func _apply_scale() -> void:
	if _rig == null:
		return    # not built yet; _ready applies it
	var g := 1.0
	if dragon and dragon.state == "baby":
		g = lerpf(0.5, 0.92, dragon.grow)
	_rig.scale = Vector2(base_scale * g * _face, base_scale * g)

static func _prism_mat() -> ShaderMaterial:
	if _prism == null:
		var sh := Shader.new()
		sh.code = """shader_type canvas_item;
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	float h = fract(UV.x * 0.8 + UV.y * 0.4 + TIME * 0.12);
	vec3 rainbow = clamp(abs(mod(h * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
	rainbow = mix(rainbow, vec3(1.0), 0.35);
	COLOR = vec4(t.rgb * rainbow, t.a) * COLOR;
}"""
		_prism = ShaderMaterial.new()
		_prism.shader = sh
	return _prism

func face(dir: float) -> void:
	_face = signf(dir) if dir != 0.0 else _face
	_apply_scale()

func hop() -> void:
	_hop = 1.0

func _process(dt: float) -> void:
	if _rig == null:
		return
	if not idle:
		if _hop > 0.0:
			_hop = maxf(0.0, _hop - dt * 2.5)
			_rig.position.y = -sin((1.0 - _hop) * PI) * 26.0
		return
	_t += dt
	# breathing bob
	var bob := sin(_t * 2.4) * 2.0
	# hop
	if _hop > 0.0:
		_hop = maxf(0.0, _hop - dt * 2.5)
		bob -= sin((1.0 - _hop) * PI) * 26.0
	_rig.position.y = bob
	# blink
	_blink -= dt
	var eyes := 1.0
	if _blink < 0.0:
		eyes = 0.1
		if _blink < -0.12:
			_blink = randf_range(2.0, 5.0)
	_eye_pivot.scale.y = eyes
	# wings: gentle sway, with a flap now and then
	_next_flap -= dt
	if _next_flap < 0.0:
		_flap = 1.0
		_next_flap = randf_range(3.0, 8.0)
	_flap = maxf(0.0, _flap - dt * 1.4)
	_wing_pivot.rotation = sin(_t * 1.7) * 0.05 + sin(_flap * PI * 4.0) * 0.32 * _flap
	if dragon:
		var w := dragon.p("wings")
		if w == "flame":
			_wing.scale = Vector2(1.0 + sin(_t * 11.0) * 0.03, 1.0 + sin(_t * 13.0 + 1.0) * 0.05)
		elif w == "gossamer":
			_wing.modulate.a = 0.8 + sin(_t * 3.0) * 0.2
		if dragon.p("pattern") == "stars":
			_stars.modulate.a = 0.75 + sin(_t * 4.0) * 0.25
		if dragon.p("horns") == "crystal":
			_horns.modulate = Color(1, 1, 1).lerp(Color(1.4, 1.6, 1.7), 0.5 + sin(_t * 3.0) * 0.5)
		if dragon.state == "baby":
			_apply_scale()
	# wandering in a pen
	if wander:
		_walk_wait -= dt
		var dx := _walk_target - (position.x - home_pos.x)
		if absf(dx) > 2.0 and _walk_wait < 0.0:
			var step := signf(dx) * minf(absf(dx), 28.0 * dt)
			position.x += step
			face(signf(dx))
			_rig.position.y += absf(sin(_t * 10.0)) * -4.0
		elif _walk_wait < -0.5:
			_walk_target = randf_range(-wander_rx, wander_rx)
			_walk_wait = randf_range(1.5, 5.0)

func _draw() -> void:
	if selected:
		var r := 70.0 * base_scale / 0.26
		draw_set_transform(Vector2(0, 4), 0, Vector2(1, 0.32))
		draw_circle(Vector2.ZERO, r, Color(1, 1, 0.6, 0.55))
		draw_arc(Vector2.ZERO, r, 0, TAU, 48, Color(1, 0.85, 0.2), 6.0)
		draw_set_transform(Vector2.ZERO)
