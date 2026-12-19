class_name ForgeSparks
extends Control
## The black shop's smithy (user, 2026-12-19: the first sparks felt like fireworks):
## - ONE ANVIL just below the panel's bottom edge: every spark sprays up and out from it.
## - A SMITH'S RHYTHM: blows come in uneven phrases (clang ... clang-clang), each a different
##   strength, then a long pause while the metal heats.
## - STREAKS: fast sparks are short lines along their path, shrinking to one pixel as they
##   slow and cool (white, yellow, orange, dark red).
## - THEY HIT THINGS: a spark landing on a shelf line bounces once, then skids along it and
##   dies; now and then one splits in two mid-air.
## - EMBERS: between blows a few dim embers drift up on the heat and flicker out.
## - YOUR BLOWS: buying or rerolling (gold leaving while the shop is open) is a hard double blow.
## Every pixel is 3 px (one art pixel) on the 3 px grid.

const PX := 3.0
const ANVIL_X := 0.36                 # the anvil's spot across the panel (share of its width)
const GRAVITY := 1250.0
const SPEED := Vector2(300.0, 900.0)  # at full strength; weak blows are slower
const SPREAD := 1.25                  # radians either side of straight up
const LIFE := Vector2(0.5, 1.2)
const COLS := [Color("fffbe6"), Color("ffe066"), Color("ff9a2e"), Color("c8401c"), Color("5a1a10")]
const HOT := 0.85                     # spark brightness (they stay behind the wares)
const SPLIT_CHANCE := 0.07
const BOUNCE := 0.32                  # share of the fall speed kept by a bounce
const SKID_FRICTION := 5.0            # how fast a skidding spark stops
const PHRASE_BLOWS := Vector2i(1, 4)
const BLOW_GAP := Vector2(0.22, 0.5)
const HEAT_PAUSE := Vector2(1.4, 4.0)
const EMBER_RATE := 1.6               # embers a second
const EMBER_LIFE := Vector2(2.0, 4.0)
const EMBER_COL := Color("c8541c")

var margin := 44.0   # the panel's padding: the paper reaches this far past our own rect
var inset := 15.0    # ... minus the border, measured from the panel's edge

var _sparks: Array = []   # [pos, vel, age, life, bounced, skidding, split]
var _embers: Array = []   # [pos, age, life, phase]
var _rng := RandomNumberGenerator.new()
var _phrase_left := 0
var _wait := 0.6
var _ember_t := 0.0
var _gold := -1
var _queued: Array[float] = []   # extra blows queued by your purchases: seconds until each


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.randomize()


func _ready() -> void:
	Game.changed.connect(_on_changed)


func _exit_tree() -> void:
	if Game.changed.is_connected(_on_changed):
		Game.changed.disconnect(_on_changed)


func _on_changed() -> void:
	if _gold >= 0 and Game.gold < _gold and is_visible_in_tree() and Game.shop_is_open:
		_blow(1.0)
		_queued.append(0.16)   # clang-clang
	_gold = Game.gold


## The paper inside the border, in our own coordinates.
func _area() -> Rect2:
	var full := Rect2(Vector2.ONE * -margin, size + Vector2.ONE * margin * 2)
	return full.grow(-inset)


func _anvil() -> Vector2:
	var a := _area()
	return Vector2(roundf(a.position.x + a.size.x * ANVIL_X), a.end.y + 6)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		_gold = Game.gold
		return
	if _gold < 0:
		_gold = Game.gold
	_rhythm(delta)
	_tick_sparks(delta)
	_tick_embers(delta)
	queue_redraw()


func _rhythm(delta: float) -> void:
	for i in range(_queued.size() - 1, -1, -1):
		_queued[i] -= delta
		if _queued[i] <= 0.0:
			_queued.remove_at(i)
			_blow(0.8)
	_wait -= delta
	if _wait > 0.0:
		return
	if _phrase_left <= 0:
		_phrase_left = _rng.randi_range(PHRASE_BLOWS.x, PHRASE_BLOWS.y)
	# The last blow of a phrase is often the hardest; the rest vary.
	var last := _phrase_left == 1
	_blow(_rng.randf_range(0.55, 1.0) if last else _rng.randf_range(0.2, 0.8))
	_phrase_left -= 1
	_wait = _rng.randf_range(HEAT_PAUSE.x, HEAT_PAUSE.y) if _phrase_left <= 0 else _rng.randf_range(BLOW_GAP.x, BLOW_GAP.y)


func _blow(strength: float) -> void:
	var at := _anvil()
	var n := roundi(lerpf(4.0, 24.0, strength))
	for i in n:
		var ang := -PI * 0.5 + _rng.randf_range(-SPREAD, SPREAD)
		var sp := _rng.randf_range(SPEED.x, lerpf(SPEED.x + 80.0, SPEED.y, strength))
		var pos := at + Vector2(_rng.randf_range(-6, 6), 0)
		_sparks.append([pos, Vector2.from_angle(ang) * sp, 0.0, _rng.randf_range(LIFE.x, LIFE.y), false, false, false])


## The shelf lines, as segments (y, x from, x to) in our coordinates.
func _ledges() -> Array:
	var out: Array = []
	for n in get_tree().get_nodes_in_group(&"shop_ledge"):
		var c := n as Control
		if c == null or not c.is_visible_in_tree():
			continue
		var r := c.get_global_rect()
		var o := r.position - global_position
		out.append(Vector3(o.y, o.x, o.x + r.size.x))
	return out


func _tick_sparks(delta: float) -> void:
	var ledges := _ledges()
	var area := _area()
	var born: Array = []
	for s: Array in _sparks:
		var p: Vector2 = s[0]
		var v: Vector2 = s[1]
		s[2] += delta
		if s[5]:
			# Skidding along a ledge: slows to a stop, then dies where it lies.
			v.x = move_toward(v.x, 0.0, absf(v.x) * SKID_FRICTION * delta + 20.0 * delta)
			v.y = 0.0
			p.x += v.x * delta
			s[2] += delta   # it cools fast on the metal
		else:
			v.y += GRAVITY * delta
			var np := p + v * delta
			if v.y > 0.0:
				for l: Vector3 in ledges:
					if p.y <= l.x and np.y >= l.x and np.x >= l.y and np.x <= l.z:
						np.y = l.x - PX
						if s[4]:
							s[5] = true   # second landing: it stays and skids
							v = Vector2(v.x * 0.7, 0.0)
						else:
							s[4] = true
							v = Vector2(v.x * 0.6, -v.y * BOUNCE)
						break
			p = np
			if not s[6] and s[2] > 0.12 and s[2] < 0.35 and _rng.randf() < SPLIT_CHANCE * delta * 10.0:
				s[6] = true
				var twin := v.rotated(_rng.randf_range(0.25, 0.5) * (1 if _rng.randf() < 0.5 else -1)) * 0.85
				born.append([p, twin, s[2], s[3], s[4], false, true])
		s[0] = p
		s[1] = v
		if p.y > area.end.y + 12 and v.y > 0.0:
			s[2] = s[3]   # fell back below the panel
	_sparks.append_array(born)
	_sparks = _sparks.filter(func(s: Array) -> bool: return s[2] < s[3])


func _tick_embers(delta: float) -> void:
	_ember_t += delta * EMBER_RATE
	var area := _area()
	while _ember_t >= 1.0:
		_ember_t -= 1.0
		var x := _anvil().x + _rng.randf_range(-area.size.x * 0.3, area.size.x * 0.3)
		_embers.append([Vector2(x, area.end.y - _rng.randf_range(0, 40)), 0.0, _rng.randf_range(EMBER_LIFE.x, EMBER_LIFE.y), _rng.randf() * TAU])
	for e: Array in _embers:
		e[1] += delta
		var t: float = e[1]
		e[0] += Vector2(sin(t * 1.7 + e[3]) * 14.0, -_rng.randf_range(22.0, 40.0)) * delta
	_embers = _embers.filter(func(e: Array) -> bool: return e[1] < e[2])


func _snap(p: Vector2) -> Vector2:
	return (p / PX).floor() * PX


func _draw() -> void:
	var area := _area()
	for e: Array in _embers:
		var k: float = e[1] / e[2]
		var flick := 0.55 + 0.45 * sin(e[1] * 11.0 + e[3] * 3.0)
		var c := EMBER_COL
		c.a = 0.5 * flick * sin(k * PI)
		var p := _snap(e[0])
		if area.has_point(p):
			draw_rect(Rect2(p, Vector2(PX, PX)), c)
	for s: Array in _sparks:
		var k: float = s[2] / s[3]
		var c: Color = COLS[mini(int(k * COLS.size()), COLS.size() - 1)]
		c.a = HOT * (1.0 - k * k)
		var v: Vector2 = s[1]
		# A streak: up to 3 pixels back along its path while fast, one pixel when slow.
		var n := clampi(int(v.length() / 220.0) + 1, 1, 3) if not s[5] else 1
		var head: Vector2 = s[0]
		var dir := v.normalized() if v.length() > 1.0 else Vector2.ZERO
		var last := Vector2.INF
		for i in n:
			var q := _snap(head - dir * PX * i)
			if q == last or not area.has_point(q):
				continue
			last = q
			var ci := c
			ci.a *= 1.0 - float(i) / (n + 0.5)
			draw_rect(Rect2(q, Vector2(PX, PX)), ci)
