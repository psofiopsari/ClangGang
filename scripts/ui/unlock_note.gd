class_name UnlockNote
extends Control
## "Unlocked!" with the icon and name, under the bench for a few seconds. Several wait their turn.
## Never in the way: clicks go through it.

const BOX := Vector2(400, 96)
const TIME := 3.5
const FADE := 0.25

var _queue: Array = []       # [page, id]
var _t := 0.0
var _name: Label


func _init() -> void:
	size = BOX
	position = Vector2(960 - BOX.x * 0.5, 982)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var top := Main.label("Unlocked!", 16, Cfg.GOLD)
	top.position = Vector2(96, 22)
	add_child(top)
	_name = Main.label("", 16, Cfg.TEXT)
	_name.position = Vector2(96, 50)
	add_child(_name)


func _ready() -> void:
	Game.unlocked.connect(func(kind: String, id: StringName) -> void:
		_queue.append([0 if kind == "relic" else 1, id])
		if _queue.size() == 1:
			_next())


func _next() -> void:
	visible = not _queue.is_empty()
	if not visible:
		return
	_t = 0.0
	modulate.a = 0.0
	var page: int = _queue[0][0]
	var id: StringName = _queue[0][1]
	var r: Dictionary = Cfg.relic(id) if page == 0 else Cfg.potion(id)
	_name.text = r.name if page == 0 else "%s Potion" % r.name
	_name.add_theme_color_override("font_color", Cfg.TIER_COLORS[r.tier])
	queue_redraw()
	Sfx.relic_gain()


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	modulate.a = clampf(minf(_t, TIME - _t) / FADE, 0.0, 1.0)
	if _t >= TIME:
		_queue.pop_front()
		_next()


func _draw() -> void:
	draw_style_box(Ui.frame_style(0), Rect2(Vector2.ZERO, size))
	if _queue.is_empty():
		return
	var t := FoundScreen.art(_queue[0][0], _queue[0][1])
	if t != null:
		var k := maxi(1, int(64.0 / t.get_width()))
		var sz := t.get_size() * k
		var at := (Vector2(52, BOX.y * 0.5) - sz * 0.5).round()
		if _queue[0][0] == 0:
			RelicIcon.draw_outlined(self, _queue[0][1], t, at, k)
		else:
			draw_texture_rect(t, Rect2(at, sz), false)
