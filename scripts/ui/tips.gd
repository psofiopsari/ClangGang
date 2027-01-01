extends CanvasLayer
## Every tooltip in the game (user, 2027-01-01: they popped up too fast). Resting on a thing fills a
## small circle by the pointer; after DELAY its card opens. Moving over the same thing doesn't
## restart it. A click or a key closes the card; it starts again once the pointer moves.
##
## A Control gets one by having either of these (Godot's own tooltips stay unused):
##   tip_text(at: Vector2) -> String     "" = nothing here; the card's text when there is no tip_card
##   tip_card(text: String) -> Object    the designed card, null = none
## Made by the Cursors autoload, so it works on every screen.

const DELAY := 0.75
const CIRCLE_FROM := 0.1          # no circle before this, so crossing the screen doesn't flicker
const OFFSET := Vector2(28, 10)   # of the card (and the circle) from the pointer
const MOVED := 6.0                # after a click: this much movement starts it again
const PX := 2                     # the circle's pixels, as big as the cursor's
const CELLS := 12                 # the circle is this many of them across

var target: Control = null        # what the pointer rests on
var waited := 0.0
var card: PanelContainer = null
var _text := ""
var _empty := false               # this target has no card after all
var _rest := false                # clicked: wait for the pointer to move
var _rest_at := Vector2.ZERO
var _mouse := Vector2.ZERO
var _circle := Node2D.new()


func _ready() -> void:
	layer = 129   # over the CRT layer, as Godot's were
	process_mode = Node.PROCESS_MODE_ALWAYS
	_circle.draw.connect(_draw_circle)
	add_child(_circle)


func _input(e: InputEvent) -> void:
	if e is InputEventMouse:
		_mouse = e.position
	if e is InputEventMouseButton and e.pressed or e is InputEventKey and e.pressed and not e.echo:
		_close()
		_rest = true
		_rest_at = _mouse


func _process(delta: float) -> void:
	var mouse := _mouse
	var found := _find(mouse)
	var on: Control = found[0]
	if _rest and mouse.distance_to(_rest_at) > MOVED:
		_rest = false
	if on != target or _rest or on == null or _busy():
		_close()
		target = on
	elif card != null:
		if found[1] != _text:   # another line of the same panel, or its numbers changed
			_open(found[1], mouse)
	elif not _empty:
		var before := waited
		waited += delta
		if before < CIRCLE_FROM and waited >= CIRCLE_FROM:
			var c := _build(on, found[1])   # is there a card at all?
			_empty = c == null
			if c != null:
				c.free()
		elif waited >= DELAY:
			_open(found[1], mouse)
	_circle.visible = card == null and not _empty and waited >= CIRCLE_FROM
	if _circle.visible:
		_circle.position = (mouse + OFFSET).round()
		_circle.queue_redraw()


func _busy() -> bool:
	return get_viewport().gui_is_dragging() or Input.get_mouse_button_mask() != 0


func _close() -> void:
	waited = 0.0
	_empty = false
	_text = ""
	if card != null:
		card.queue_free()
		card = null


## [the control with a tooltip under the pointer, its text], like Godot looks: up through the parents.
func _find(mouse: Vector2) -> Array:
	var c := get_viewport().gui_get_hovered_control()
	while c != null:
		if c.has_method("tip_text"):
			var t: String = c.call("tip_text", c.get_global_transform_with_canvas().affine_inverse() * mouse)
			if t != "":
				return [c, t]
		elif c.has_method("tip_card"):
			return [c, " "]
		if c.mouse_filter == Control.MOUSE_FILTER_STOP or c.top_level:
			break
		c = c.get_parent() as Control
	return [null, ""]


func _build(c: Control, text: String) -> Control:
	if c.has_method("tip_card"):
		return c.call("tip_card", text) as Control
	var l := Label.new()
	l.theme_type_variation = &"TooltipLabel"
	l.text = text
	return l


func _open(text: String, mouse: Vector2) -> void:
	var at := mouse + OFFSET
	if card != null:
		card.queue_free()
		card = null
	_text = text
	var inside := _build(target, text)
	if inside == null:
		_empty = true
		return
	card = PanelContainer.new()
	card.theme_type_variation = &"TooltipPanel"
	card.theme = _theme_of(target)
	card.add_child(inside)
	_ignore_mouse(card)
	add_child(card)
	card.size = card.get_combined_minimum_size()
	# No room on the right or below: the other side of the pointer, else against the edge.
	var room := get_viewport().get_visible_rect().size
	for k in 2:
		if at[k] + card.size[k] > room[k]:
			at[k] = mouse[k] - card.size[k] - OFFSET[k]
			if at[k] < 0.0:
				at[k] = maxf(0.0, room[k] - card.size[k])
	card.position = at.round()


func _theme_of(c: Control) -> Theme:
	while c != null:
		if c.theme != null:
			return c.theme
		c = c.get_parent() as Control
	return get_tree().root.theme


func _ignore_mouse(c: Node) -> void:
	if c is Control:
		(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in c.get_children():
		_ignore_mouse(k)


## A ring of whole pixels: dark all around, gold clockwise from the top as it fills.
func _draw_circle() -> void:
	var full := clampf((waited - CIRCLE_FROM) / (DELAY - CIRCLE_FROM), 0.0, 1.0)
	var mid := Vector2.ONE * CELLS * 0.5
	for y in CELLS:
		for x in CELLS:
			var v := Vector2(x + 0.5, y + 0.5) - mid
			var r := v.length()
			if r > CELLS * 0.5 or r < CELLS * 0.5 - 4.0:
				continue
			var col := Color("0d0c12")
			if r <= CELLS * 0.5 - 1.0 and r >= CELLS * 0.5 - 3.0:
				col = Cfg.GOLD if fposmod(atan2(v.x, -v.y), TAU) / TAU < full else Color("3a3748")
			_circle.draw_rect(Rect2(Vector2(x, y) * PX, Vector2.ONE * PX), col)
