class_name ForgeSparks
extends Control
## Forge sparks behind the shop's shelves (user mockup, 2026-12-19): now and then a hammer
## blow somewhere low in the panel throws a burst of hot pixels up and out; they arc down
## under gravity, cool from white to yellow to orange to dark red and go out. Each spark is
## one 3 px art pixel, snapped to the 3 px grid, so they stay crisp.

const PX := 3.0
const EVERY := Vector2(0.35, 1.1)    # seconds between blows (random in range)
const PER_BLOW := Vector2i(8, 16)
const SPEED := Vector2(160.0, 420.0)
const GRAVITY := 700.0
const LIFE := Vector2(0.45, 1.1)
const COLS := [Color("fffbe6"), Color("ffe066"), Color("ff9a2e"), Color("c8401c"), Color("5a1a10")]
const DIM := 0.75                    # keep them behind the wares, not over them

var inset := 15.0
var _sparks: Array = []   # [pos, vel, age, life]
var _next := 0.3
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.randomize()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_next -= delta
	if _next <= 0.0:
		_next = _rng.randf_range(EVERY.x, EVERY.y)
		_blow()
	for s: Array in _sparks:
		s[1].y += GRAVITY * delta
		s[0] += s[1] * delta
		s[2] += delta
	_sparks = _sparks.filter(func(s: Array) -> bool: return s[2] < s[3])
	queue_redraw()


func _blow() -> void:
	var area := Rect2(Vector2.ONE * inset, size - Vector2.ONE * inset * 2)
	var at := Vector2(_rng.randf_range(area.position.x + 40, area.end.x - 40), _rng.randf_range(area.position.y + area.size.y * 0.3, area.end.y - 30))
	for i in _rng.randi_range(PER_BLOW.x, PER_BLOW.y):
		var ang := _rng.randf_range(-PI * 0.92, -PI * 0.08)
		var v := Vector2.from_angle(ang) * _rng.randf_range(SPEED.x, SPEED.y)
		_sparks.append([at, v, 0.0, _rng.randf_range(LIFE.x, LIFE.y)])


func _draw() -> void:
	var area := Rect2(Vector2.ONE * inset, size - Vector2.ONE * inset * 2)
	for s: Array in _sparks:
		var p: Vector2 = (s[0] / PX).floor() * PX
		if not area.has_point(p):
			continue
		var k: float = s[2] / s[3]
		var c: Color = COLS[mini(int(k * COLS.size()), COLS.size() - 1)]
		c.a = DIM * (1.0 - k * k)
		draw_rect(Rect2(p, Vector2(PX, PX)), c)
		# a short trail: one pixel back along its path while it is still hot
		if k < 0.4:
			var back: Vector2 = ((s[0] - (s[1] as Vector2).normalized() * PX * 1.5) / PX).floor() * PX
			if back != p:
				draw_rect(Rect2(back, Vector2(PX, PX)), Color(c, c.a * 0.5))
