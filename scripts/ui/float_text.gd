class_name FloatText
extends Label
## A number that hops up and fades ("+7" over the gold counter).

var _t := 0.0
var _start := Vector2.ZERO
const LIFE := 0.9


static func spawn(parent: Node, at: Vector2, text_: String, color: Color, font_size := 40) -> void:
	var f := FloatText.new()
	f.text = text_
	f.add_theme_font_size_override("font_size", Ui.fs(font_size))
	f.add_theme_color_override("font_color", color)
	f.add_theme_color_override("font_outline_color", Color.BLACK)
	f.add_theme_constant_override("outline_size", 8)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(f)
	f.reset_size()
	f._start = at - f.size * 0.5
	f.position = f._start


func _process(delta: float) -> void:
	_t += delta
	var k := _t / LIFE
	# A quick hop, then a slow drift up while fading.
	var hop := -sin(minf(k * 3.0, 1.0) * PI * 0.5) * 34.0 - k * 26.0
	position = _start + Vector2(0, roundf(hop))
	modulate.a = 1.0 if k < 0.5 else 1.0 - (k - 0.5) / 0.5
	var s := 1.0 + 0.25 * maxf(0.0, 1.0 - k * 5.0)
	pivot_offset = size * 0.5
	scale = Vector2(s, s)
	if _t >= LIFE:
		queue_free()
