class_name EggView
extends Node2D
## An egg in an incubator: wobbles harder as it nears hatching, cracks, and glows if it sparkles.

var progress := 0.0
var sparkle := false
var tint := Color.WHITE
var waiting := false     # ready but no pen free
var _t := 0.0
var _egg: Sprite2D
var _cracks: Array[Sprite2D] = []
var _glow: Sprite2D
var _spark_t := 0.0

func _ready() -> void:
	_glow = Sprite2D.new()
	_glow.texture = Art.tex("glow")
	_glow.scale = Vector2(0.9, 0.9)
	_glow.modulate = Color(1, 0.9, 0.4, 0.0)
	add_child(_glow)
	_egg = Sprite2D.new()
	_egg.texture = Art.tex("egg")
	_egg.offset = Vector2(0, -128)
	_egg.self_modulate = tint
	_egg.scale = Vector2(0.42, 0.42)
	add_child(_egg)
	for i in 3:
		var c := Sprite2D.new()
		c.texture = Art.tex("crack%d" % (i + 1))
		c.offset = Vector2(0, -128)
		c.visible = false
		_egg.add_child(c)
		_cracks.append(c)
	_glow.position = Vector2(0, -50)

func _process(dt: float) -> void:
	_t += dt
	var amp := 0.02 + progress * progress * 0.16
	var speed := 3.0 + progress * 9.0
	var shake := sin(_t * speed) * amp
	if progress > 0.85 and fmod(_t, 1.4) < 0.35:
		shake += sin(_t * 50.0) * 0.08
	_egg.rotation = shake
	for i in 3:
		_cracks[i].visible = progress > [0.45, 0.7, 0.88][i]
	if sparkle:
		_glow.modulate.a = 0.55 + sin(_t * 3.0) * 0.25
		_spark_t -= dt
		if _spark_t < 0.0:
			_spark_t = randf_range(0.15, 0.4)
			_spawn_sparkle()
	else:
		_glow.modulate = Color(1, 1, 1, 0.25 * progress)

func _spawn_sparkle() -> void:
	var s := Sprite2D.new()
	s.texture = Art.tex("sparkle")
	s.scale = Vector2.ONE * randf_range(0.12, 0.25)
	s.position = Vector2(randf_range(-40, 40), randf_range(-110, -10))
	s.modulate = Color(1, 0.95, 0.6)
	add_child(s)
	var tw := s.create_tween().set_parallel()
	tw.tween_property(s, "position:y", s.position.y - 30, 0.7)
	tw.tween_property(s, "rotation", 1.5, 0.7)
	tw.tween_property(s, "modulate:a", 0.0, 0.7)
	tw.chain().tween_callback(s.queue_free)
