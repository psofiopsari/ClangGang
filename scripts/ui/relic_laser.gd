class_name RelicLaser
extends Control
## A relic acts (user, 2027-01-01): it shakes, a fast laser shoots out of it and hits what it changes.
## Drawn in whole art pixels (PX), in the relic's own main colour with a white core. TriggerShow times
## it: the change appears the moment it hits. Frees itself.

const PX := 4.0          # one art pixel on screen
const WIND_UP := 0.06    # the relic shakes this long before it shoots
const TAIL := 0.55       # how much of the way the beam covers behind its tip
const SPARK_TIME := 0.22
const SPARKS := 9

var _a := Vector2.ZERO
var _b := Vector2.ZERO
var _col := Color.WHITE
var _hit := 0.14         # seconds until it hits
var _t := 0.0
var _rate := 1.0
var _sparks: Array = []  # [direction, speed, size in art pixels]


static func shoot(parent: Node, from: Vector2, to: Vector2, col: Color, hit_in: float, rate := 1.0) -> void:
	var l := RelicLaser.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l._a = from
	l._b = to
	l._col = col
	l._hit = hit_in
	l._rate = rate
	var back := (from - to).angle()
	for i in SPARKS:
		l._sparks.append([Vector2.from_angle(back + randf_range(-1.5, 1.5)), randf_range(160.0, 420.0), randi_range(1, 2)])
	parent.add_child(l)


func _process(delta: float) -> void:
	_t += delta * _rate
	if _t > _hit + SPARK_TIME:
		queue_free()
	queue_redraw()


func _dot(at: Vector2, px: int, col: Color) -> void:
	var s := px * PX
	draw_rect(Rect2(((at - Vector2(s, s) * 0.5) / PX).round() * PX, Vector2(s, s)), col)


func _draw() -> void:
	if _t < WIND_UP:
		return
	var head := (_t - WIND_UP) / maxf(0.01, _hit - WIND_UP)
	var tail := clampf(head - TAIL, 0.0, 1.0)
	var tip := minf(head, 1.0)
	if tail < tip:
		var steps := maxi(1, int(_a.distance_to(_b) / PX))
		for layer in 2:
			for i in range(int(tail * steps), int(tip * steps) + 1):
				var k := clampf((float(i) / steps - tail) / TAIL, 0.0, 1.0)   # 0 at the tail, 1 at the tip
				var at := _a.lerp(_b, float(i) / steps)
				if layer == 0:
					_dot(at, 3 if k > 0.35 else 2, Color(_col, 0.35 + 0.65 * k))
				elif k > 0.3:
					_dot(at, 1, Color.WHITE)
	var s := _t - _hit
	if s < 0.0:
		return
	if s < 0.06:   # the hit: a small white cross
		_dot(_b, 5, _col)
		_dot(_b, 3, Color.WHITE)
		for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			_dot(_b + d * PX * 4.0, 2, _col)
	for p: Array in _sparks:
		_dot(_b + p[0] * p[1] * s, p[2], Color(_col.lerp(Color.WHITE, 0.35), 1.0 - s / SPARK_TIME))


static var _cols := {}


## A relic's main colour: the strongest colour in its art (its tier's colour when it has no art).
static func colour(id: StringName) -> Color:
	if _cols.has(id):
		return _cols[id]
	var best: Color = Cfg.TIER_COLORS[int(Cfg.relic(id).get("tier", 0))]
	var tex := RelicIcon.art(id)
	if tex != null:
		var im := tex.get_image()
		if im.is_compressed():
			im.decompress()
		var score := {}
		for y in im.get_height():
			for x in im.get_width():
				var c := im.get_pixel(x, y)
				if c.a > 0.5 and c.v > 0.35:
					score[c] = float(score.get(c, 0.0)) + c.s * c.v
		var top := 0.0
		for c: Color in score:
			if score[c] > top:
				top = score[c]
				best = c
	best.v = maxf(best.v, 0.85)   # bright enough on the dark sky
	_cols[id] = best
	return best
