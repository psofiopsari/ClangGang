class_name Burst
extends Control
## Sparks flying out of a tile (pixel squares with gravity, fading), a bright ring,
## for epic and legendary rolls. Frees itself when done.

var _parts: Array = []   # [pos, vel, size, color, life]
var _ring_col := Color.WHITE
var _ring_max := 120.0
var _ring := true      # false: only the sparks
var _t := 0.0
const LIFE := 1.1


static func spawn(parent: Node, center: Vector2, col: Color, count: int, power: float, ring := true) -> void:
	var b := Burst.new()
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.position = center
	b._ring_col = col
	b._ring = ring
	b._ring_max = 60.0 + 60.0 * power
	for i in count:
		var a := randf() * TAU
		var sp := randf_range(180.0, 520.0) * power
		var c := col.lerp(Color.WHITE, randf() * 0.6)
		b._parts.append([Vector2.ZERO, Vector2(cos(a), sin(a)) * sp + Vector2(0, -120), randf_range(3.0, 7.0), c, randf_range(0.5, LIFE)])
	parent.add_child(b)


func _process(delta: float) -> void:
	_t += delta
	for p in _parts:
		p[1].y += 900.0 * delta
		p[1] *= 0.985
		p[0] += p[1] * delta
	queue_redraw()
	if _t >= LIFE:
		queue_free()


func _draw() -> void:
	var k := _t / 0.35
	if k < 1.0 and _ring:
		var r := _ring_max * (1.0 - pow(1.0 - k, 3.0))
		draw_arc(Vector2.ZERO, r, 0, TAU, 48, Color(_ring_col, 0.8 * (1.0 - k)), 6.0 * (1.0 - k) + 1.0)
	for p in _parts:
		var life: float = p[4]
		if _t >= life:
			continue
		var c: Color = p[3]
		c.a = 1.0 - _t / life
		var s: float = p[2]
		draw_rect(Rect2((p[0] as Vector2).round() - Vector2(s, s) * 0.5, Vector2(s, s)), c)
