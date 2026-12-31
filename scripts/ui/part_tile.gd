class_name PartTile
extends Control
## One part on screen. Roles:
##   "anvil"   a part of the totem on the anvil: click strikes, drag to the bench, drop a bench part to swap
##   "bench"   a bench slot: drag onto a totem part to swap, drop an anvil part to save it
##   "shop"    a part for sale (fixed_part)
##   "preview" a picture only (drag previews, debug rolls)

var role := "preview"
var index := 0
var fixed_part: Part = null
var fixed_potion: Potion = null   # a potion's picture (shop card, drag preview)

var _pressed := false
var _hover := false
var _shake := 0.0


func _init(r: String = "preview", i: int = 0, px: int = 128, p: Part = null) -> void:
	role = r
	index = i
	fixed_part = p
	custom_minimum_size = Vector2(px, px)
	size = Vector2(px, px)
	tooltip_text = " "
	mouse_filter = Control.MOUSE_FILTER_IGNORE if r == "preview" else Control.MOUSE_FILTER_STOP
	mouse_entered.connect(func() -> void:
		_hover = true
		_hover_t = 0.0)
	mouse_exited.connect(func() -> void: _hover = false)
	if r != "preview":
		add_to_group(&"part_tiles")
	if r == "anvil":
		Game.forged.connect(func(_w: Array) -> void: arrive(index))
		Game.struck.connect(func(pos: int) -> void:
			if pos == index:
				arrive(0))
		_reel = ReelView.new()
		_reel.tile = self
		_reel.clip_contents = true
		_reel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_reel)
		_reel.size = size
		resized.connect(func() -> void: _reel.size = size)


# --- Pop: a new part slams in (scale 0, overshoot, settle); no white box flash (user, 2026-12-19) ---
const POP_GROW := 0.13       # 0 -> overshoot
const POP_SETTLE := 0.2      # overshoot -> 1
const POP_OVER := 1.22
const POP_STAGGER := 0.07    # top part first, then the next ones
const POP_FLASH := 0.22
const HOVER_SHAKE := 0.3    # a hovered part shakes this long
var _hover_t := 10.0
var _pop_t := 10.0


func pop(delay: float) -> void:
	_pop_t = -delay


# --- Roll effects (Settings, user 2026-12-20): Pop and Reel (a slot machine column that stops
# top part first). Flicker was removed (user, 2026-12-22). The spinning parts are rolled from the real
# chances; the result was already decided when you forged. Speed Off / 1x / 2x.
const REEL_TIME := 0.45      # the top part's spin; each lower part spins REEL_STAGGER longer
const REEL_STAGGER := 0.18
const LAND_TIME := 0.15      # the little bounce when a reel stops
const DECOYS := 10
const REEL_GAP := 40.0        # empty space between parts on the reel
const REEL_SLOTS_PER_S := 6.0 # how many parts pass per second of spin
var _roll_t := 10.0
var _roll_d := 0.0
var _land_t := 10.0
var _decoys: Array[Part] = []
var _reel: ReelView = null
var _rng := RandomNumberGenerator.new()


## A new part arrives here (`order`: 0 for the top part or a strike, then 1, 2).
## Seconds until a part arriving with this `order` has landed (0 with the animation off).
static func arrive_time(order: int) -> float:
	Settings.load_once()
	if Settings.speed == 0:
		return 0.0
	if Settings.effect == Settings.Effect.POP:
		return order * POP_STAGGER + POP_GROW + POP_SETTLE
	return REEL_TIME + order * REEL_STAGGER + LAND_TIME


## A relic changed this part (TriggerShow): it jumps, with a burst in its new rarity colour.
func bump(r: String, i: int) -> void:
	if r != role or i != index or not is_visible_in_tree():
		return
	_pop_t = POP_GROW
	var p := part()
	if p != null:
		Burst.spawn(self, size * 0.5, Cfg.RARITY_COLORS[p.rarity], 18, 0.6)


func arrive(order: int) -> void:
	Settings.load_once()
	_roll_t = 10.0
	if Settings.speed == 0:
		_pop_t = 10.0
		return
	if Settings.effect == Settings.Effect.POP:
		pop(order * POP_STAGGER)
		return
	_pop_t = 10.0
	_decoys.clear()
	var m := Game.mods_at(index)
	for i in DECOYS:
		_decoys.append(Roller.roll_part(_rng, m))
	_roll_t = 0.0
	_roll_d = REEL_TIME + order * REEL_STAGGER


func _rolling() -> bool:
	return _roll_t < _roll_d


## The shapes' scale right now (1 when no pop is running).
func _pop_scale() -> float:
	var t := _pop_t
	if t < 0.0:
		return 0.0
	if t < POP_GROW:
		var k := t / POP_GROW
		return POP_OVER * (1.0 - pow(1.0 - k, 3.0))
	if t < POP_GROW + POP_SETTLE:
		var k := (t - POP_GROW) / POP_SETTLE
		return lerpf(POP_OVER, 1.0, k * k * (3.0 - 2.0 * k))
	return 1.0


func part() -> Part:
	match role:
		"anvil":
			return TriggerShow.anvil_part(index) if Game.has_totem() else null
		"bench":
			var b: Variant = TriggerShow.bench_at(index)
			return b if b is Part else null
	return fixed_part


## The potion in this bench slot (or the one a picture shows), else null.
func potion() -> Potion:
	if role == "bench":
		var b: Variant = TriggerShow.bench_at(index)
		return b if b is Potion else null
	return fixed_potion


## A potion is being dragged and could be used on this anvil part.
func _potion_target_glow() -> bool:
	if role != "anvil" or not is_inside_tree() or not get_viewport().gui_is_dragging():
		return false
	var d: Variant = get_viewport().gui_get_drag_data()
	return d is Dictionary and d.get("potion", false) and Game.potion_can_target(int(d.i), index)


# --- Blink (user, 2026-12-23): anvil and bench parts close their eyes for a moment, each at
# its own random times, now and then twice in a row. ---
const BLINK_SHUT := 0.13
const BLINK_WAIT := Vector2(4.0, 30.0)   # seconds between blinks: 2 to 5 a minute, sometimes more
const BLINK_TWICE := 0.15               # chance of a second blink right after
var _blink_t := randf_range(BLINK_WAIT.x, BLINK_WAIT.y)   # seconds to the next blink; below 0: eyes shut


func _tick_blink(delta: float) -> void:
	if role != "anvil" and role != "bench":
		return
	_blink_t -= delta
	if _blink_t < -BLINK_SHUT:
		_blink_t = 0.12 if randf() < BLINK_TWICE else randf_range(BLINK_WAIT.x, BLINK_WAIT.y)


func shake() -> void:
	_shake = 0.3


## The pointing hand over a part you can strike, the open hand over what the bench holds.
func _pick_cursor() -> void:
	var c := Control.CURSOR_ARROW
	if role == "anvil" and Game.has_totem() and not Game.is_won and not Game.shop_is_open:
		c = Control.CURSOR_POINTING_HAND
	elif role == "bench" and (part() != null or potion() != null):
		c = Control.CURSOR_MOVE
	mouse_default_cursor_shape = c


func _process(delta: float) -> void:
	_tick_blink(delta)
	_pick_cursor()
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta)
	if _pop_t < 10.0:
		_pop_t += delta
	if _hover_t < HOVER_SHAKE:
		_hover_t += delta
	var rate := maxf(1.0, Settings.rate())
	if _pop_t < 10.0:
		_pop_t += delta * (rate - 1.0)   # 2x: the pop runs twice as fast
	if _rolling():
		_roll_t += delta * rate
		if not _rolling():
			_land_t = 0.0
	elif _land_t < LAND_TIME:
		_land_t += delta * rate
	if _reel != null:
		_reel.queue_redraw()
	queue_redraw()  # rainbow and legendary parts animate


func _draw() -> void:
	var off := Vector2.ZERO
	if _shake > 0.0:
		off.x = roundf(sin(_shake * 70.0) * 8.0 * _shake / 0.3)
	if _hover_t < HOVER_SHAKE and part() != null and not Game.shop_is_open:
		# Hovered: a slight shake, one art pixel each way, dying out.
		var pk := ShapeArt.pick(size.x)
		var px := float(pk[1]) if not pk.is_empty() else 2.0
		var steps := [1, -1, 1, -1, 0, 0]   # 50 ms each, whole art pixels
		off.x += px * steps[mini(int(_hover_t / 0.05), steps.size() - 1)]
	var r := Rect2(off, size)
	var p := part()
	if role == "anvil" and not Game.has_totem():
		draw_rect(r, Color("15151b"))
		PartDraw._frame(self, r, Color("26262f"), 2)
		return
	# Bench: the user's tile border at 3x under the part (an empty tile is just the border).
	var po := potion()
	if role == "bench" and Ui.draw_art(self, "bench_tile_42x42", off + Vector2.ONE * roundf((size.x - BenchRow.BORDER_PX) * 0.5)) and p == null and po == null:
		return
	if po != null:
		PartDraw.draw_potion(self, r, po.id)
		return
	if _rolling():
		return   # the reel draws itself (ReelView, clipped to the tile)
	if _land_t < LAND_TIME:
		r.position.y += roundf(sin(_land_t / LAND_TIME * PI) * 8.0)
	var ps := _pop_scale()
	if _pop_t >= 0.0 and _pop_t < POP_GROW:
		r.position.y -= roundf(8.0 * (1.0 - _pop_t / POP_GROW))
	PartDraw.draw_part(self, r, p, false, ps, _blink_t < 0.0)
	if p != null and role == "anvil" and size.x >= CHANCE_MIN_SIZE and ps > 0.0:
		_draw_chance(r, Odds.notable_chance(p, Game.mods_at(index)))
	# A potion held over the totem: every part it can be used on glows.
	if _potion_target_glow():
		var pulse := 0.6 + 0.4 * sin(PartDraw.time() * 8.0)
		PartDraw._frame(self, r.grow(4), Color(Cfg.GOOD, pulse), 3)


## Tiles at least this big write the part's chance to roll along their bottom edge.
const CHANCE_MIN_SIZE := 90.0
var chance_right := -1.0   # anvil: the x (in the tile) the chance ends at, lined up with Pristine (set by Main)


func _draw_chance(r: Rect2, chance: float) -> void:
	# Below the shape art (to its right on the anvil), so the number never covers the part.
	var font := get_theme_default_font()
	var t := "???" if part().lost > 0 else Odds.pct(chance)
	var fs := Ui.fs(16)
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var art_h := r.size.y * 0.75
	var pk := ShapeArt.pick(r.size.x)
	if not pk.is_empty():
		art_h = (16.0 if pk[0] else 32.0) * float(pk[1])
	var at := Vector2(r.position.x + roundf((r.size.x - w) * 0.5), roundf(r.get_center().y + art_h * 0.5) + 20.0)
	if role == "anvil":
		# The anvil has room at the side: the number sits right of the part.
		at = Vector2(roundf(r.get_center().x + art_h * 0.5) + 30.0, roundf(r.get_center().y) + 7.0)
		if chance_right >= 0.0:
			at.x = roundf(chance_right - w)   # right-aligned, so longer numbers grow to the left
	draw_string(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.6))


## Rare and better parts name their rarity in a small pill at the top of the tile.
func _draw_rarity_word(r: Rect2, rarity: int) -> void:
	var font := get_theme_default_font()
	var fs := 14 if size.x >= 130.0 else 12
	var t := Cfg.RARITY_NAMES[rarity].to_upper()
	var col := Cfg.RARITY_COLORS[rarity]
	if rarity >= Cfg.Rarity.LEGENDARY:
		col = col.lerp(Color("ffe9a0") if rarity == Cfg.Rarity.LEGENDARY else Color.WHITE, 0.3 * (0.5 + 0.5 * sin(PartDraw.time() * 4.0)))
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.fs(fs)).x
	var pill := Rect2(r.position.x + roundf((r.size.x - w) * 0.5) - 6, r.position.y + 8, roundf(w) + 12, fs + 6)
	draw_rect(pill, Color(0, 0, 0, 0.75))
	PartDraw._frame(self, pill, Color(col, 0.6), 1)
	draw_string(font, Vector2(pill.position.x + 6, pill.end.y - 5), t, HORIZONTAL_ALIGNMENT_LEFT, -1, Ui.fs(fs), col)


func _get_tooltip(_at: Vector2) -> String:
	if Game.demo:
		return ""
	var t := _tooltip_body()
	var p := part()
	if p != null and t != "":
		t += "\n" + Odds.chance_text(p, Game.mods())
	return t


## The designed tooltip card (the plain text above only switches the tooltip on).
func _make_custom_tooltip(_for_text: String) -> Object:
	var p := part()
	match role:
		"anvil":
			if p == null:
				return TooltipCard.build({"title": "Empty spot", "color": Cfg.MUTED,
					"sections": [[{"text": "Forge a single part into this spot."}]],
					"controls": [["Click", "Forge a part"], ["Drag", "Drop a bench part here"], TooltipCard.STRIKES]})
			return TooltipCard.build(TooltipCard.part_spec(p, [["Click", "Strike"], ["Drag", "Bench / Swap"], TooltipCard.STRIKES]))
		"bench":
			if potion() != null:
				return TooltipCard.build(TooltipCard.potion_spec(potion().id, -1,
					[_potion_control(potion()), ["Drag", ("Into the bin" if Game.shop_is_open else "Onto Forge") + " - recycle for %d" % Cfg.POTION_RECYCLE]]))
			if p == null:
				return TooltipCard.build({"title": "Empty bench slot", "color": Cfg.MUTED,
					"sections": [[{"text": "Keep one part here for later."}]],
					"controls": [["Drag", "Drop a totem part here to save it"]]})
			return TooltipCard.build(TooltipCard.part_spec(p, [["Drag", "Onto the totem"], TooltipCard.STRIKES, ["Drag", ("Into the bin" if Game.shop_is_open else "Onto Forge") + " - recycle for %d" % p.value()]]))
		"shop":
			if p != null:
				return TooltipCard.build(TooltipCard.part_spec(p))
	return null


func _tooltip_body() -> String:
	var p := part()
	match role:
		"anvil":
			if not Game.has_totem():
				return ""
			if p == null:
				return "Empty spot\nClick to forge a part here (%s)" % Game.strike_text().to_lower()
			return "%s\n%s\nDrag onto the bench to save it." % [p.describe(), Game.strike_text()]
		"bench":
			if potion() != null:
				return "%s\n%s" % [potion().title(), Cfg.potion_text(potion().id)]
			if p == null:
				return "Bench slot: empty\nDrag a part of the totem here to save it."
			return "%s\nDrag onto a part of the totem to swap them." % p.describe()
		"shop":
			return p.describe() if p != null else ""
	return ""


func _gui_input(e: InputEvent) -> void:
	# Potions that act anywhere: a double-click uses them.
	if role == "bench" and e is InputEventMouseButton and e.double_click and e.button_index == MOUSE_BUTTON_LEFT:
		if potion() != null and Game.potion_target(index) == &"anywhere":
			Game.use_potion(index, -1)
		return
	if role != "anvil":
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_pressed = true
		elif _pressed:
			_pressed = false
			if Game.has_totem() and Rect2(Vector2.ZERO, size).has_point(e.position):
				if Game.wild_card_armed:
					Game.use_wild_card(index)
				else:
					Game.try_strike(index)


func _get_drag_data(_at: Vector2) -> Variant:
	if Game.is_won or (Game.shop_is_open and role != "bench"):
		return null
	if role not in ["anvil", "bench"]:
		return null
	if TriggerShow.live != null:
		TriggerShow.live.finish()   # drag what is really there
	var p := part()
	var po := potion()
	if p == null and po == null:
		return null
	_pressed = false
	var holder := Control.new()
	var pic := PartTile.new("preview", 0, int(size.x), p)
	pic.fixed_potion = po
	pic.position = -size * 0.5
	pic.modulate = Color(1, 1, 1, 0.85)
	holder.add_child(pic)
	holder.z_index = 100   # above the shop and other overlays (z 10)
	set_drag_preview(holder)
	return {"src": role, "i": index, "potion": po != null}


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	if not (data is Dictionary) or not data.has("src"):
		return false
	match role:
		"bench":
			# A totem part can't go into a slot holding a potion.
			return (data.src == "anvil" and potion() == null) or (data.src == "bench" and data.i != index)
		"anvil":
			if data.get("potion", false):
				return Game.potion_can_target(int(data.i), index)
			return Game.has_totem() and not Game.shop_is_open and (data.src == "bench" or (data.src == "anvil" and data.i != index))
	return false


func _drop_data(_at: Vector2, data: Variant) -> void:
	match role:
		"bench":
			if data.src == "anvil":
				Game.anvil_to_bench(data.i, index)
			else:
				Game.bench_move(data.i, index)
		"anvil":
			if data.get("potion", false):
				Game.use_potion(int(data.i), index)
			elif data.src == "anvil":
				Game.anvil_swap(data.i, index)
			else:
				Game.bench_to_anvil(data.i, index)


## How the potion is used, for its tooltip.
static func _potion_control(po: Potion) -> Array:
	match po.data().get("target", &""):
		&"anywhere":
			return ["Double-click", "Use it (or drag it onto the anvil)"]
		&"slot":
			return ["Drag", "Onto a shelf slot"]
	return ["Drag", "Onto a part on the anvil"]


## The Reel effect: a column of parts sliding down through the tile, slowing to a stop.
class ReelView extends Control:
	var tile: PartTile

	func _draw() -> void:
		if tile == null or not tile._rolling() or tile._decoys.is_empty():
			return
		# A strip of parts with a gap between them, so two shapes never touch. It scrolls down a
		# whole number of slots and ends with the REAL part exactly in place (no jump at the end).
		var pitch := tile.size.y + REEL_GAP
		var slots := maxi(2, roundi(tile._roll_d * REEL_SLOTS_PER_S))
		var k := clampf(tile._roll_t / tile._roll_d, 0.0, 1.0)
		var pos := float(slots) * (1.0 - (1.0 - k) * (1.0 - k))   # fast, easing to a stop
		var base := int(floor(pos))
		for i in [base, base + 1]:
			if i > slots:
				continue
			var p: Part = tile.part() if i == slots else tile._decoys[i % tile._decoys.size()]
			var y := roundf((pos - i) * pitch)
			if y <= -tile.size.y or y >= tile.size.y:
				continue
			PartDraw.draw_part(self, Rect2(Vector2(0, y), tile.size), p)
