class_name TextFx
extends Control
## Pixel-text effects (Handoff 2, 8b), drawn letter by letter so any label can use them:
## WAVE (letters bob in a moving sine wave), SHAKE (a short jitter burst, then still) and
## GLOW (hard-edged outline steps behind the text, no blur). Positions are whole pixels so
## Monogram stays crisp; keep the size at a multiple of 16. Numbers live in Cfg.

enum Mode { NONE, WAVE, SHAKE, GLOW }

var text := "":
	set(v):
		if v != text:
			text = v
			queue_redraw()   # also clears the last frame when the text goes away
var mode := Mode.NONE
var font_size := 16
var color := Color.WHITE
var glow_color := Color.WHITE
var align := HORIZONTAL_ALIGNMENT_LEFT
# Wave numbers (Handoff 2, 8b): -1 height = Cfg.FX_WAVE_HEIGHT scaled to the text size.
var wave_height := -1.0      # px up and down
var wave_period := Cfg.FX_WAVE_PERIOD   # seconds per loop
var wave_lag := Cfg.FX_WAVE_LAG         # radians each letter lags the one before
var wave_step := 1.0         # the offset moves in whole steps of this many px (3 = one art pixel)
var font_override: Font = null
var _t := 0.0
var _shake_left := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Start a shake burst (Cfg.FX_SHAKE_TIME seconds).
func shake() -> void:
	_shake_left = Cfg.FX_SHAKE_TIME


func _process(delta: float) -> void:
	_t += delta
	_shake_left = maxf(0.0, _shake_left - delta)
	if text != "" and mode != Mode.NONE:
		queue_redraw()


func _draw() -> void:
	if text == "":
		return
	var font := font_override if font_override != null else get_theme_default_font()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var x := 0.0
	if align == HORIZONTAL_ALIGNMENT_RIGHT:
		x = size.x - w
	elif align == HORIZONTAL_ALIGNMENT_CENTER:
		x = (size.x - w) * 0.5
	var base_y := roundf((size.y + font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5)
	# Wave height scales with the text: Cfg.FX_WAVE_HEIGHT px at 48 px.
	var amp := wave_height if wave_height >= 0.0 else Cfg.FX_WAVE_HEIGHT * font_size / 48.0
	for i in text.length():
		var ch := text[i]
		var off := Vector2.ZERO
		match mode:
			Mode.WAVE:
				off.y = -amp * sin(TAU * _t / wave_period - i * wave_lag)
				off.y = roundf(off.y / wave_step) * wave_step
			Mode.SHAKE:
				if _shake_left > 0.0:
					off = Vector2(randi_range(-Cfg.FX_SHAKE_PX, Cfg.FX_SHAKE_PX), randi_range(-Cfg.FX_SHAKE_PX, Cfg.FX_SHAKE_PX))
		var at := Vector2(roundf(x + off.x), roundf(base_y + off.y))
		if mode == Mode.GLOW:
			# Outline steps, widest and faintest first, brighter toward the text.
			for s in range(Cfg.FX_GLOW_STEPS, 0, -1):
				var k := float(Cfg.FX_GLOW_STEPS - s + 1) / Cfg.FX_GLOW_STEPS
				var c := Color(glow_color, 0.25 + 0.5 * k)
				var r := s * Cfg.FX_GLOW_STEP_PX
				for d in [Vector2(-r, 0), Vector2(r, 0), Vector2(0, -r), Vector2(0, r), Vector2(-r, -r), Vector2(r, -r), Vector2(-r, r), Vector2(r, r)]:
					draw_string(font, at + d, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, c)
		draw_string(font, at, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
		x += font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
