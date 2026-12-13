class_name ForgeHammer
extends Control
## The user's hammer beside the Forge button, at 3x like the button. A press swings it:
## a quick pull back (anticipation), the diagonal pose, a smear frame, then it lands flat on the plate. On
## landing the head squashes and the handle stretches (drawn frames, never stretched in
## code), everything holds still for a moment (hitstop), the plate is pushed down and
## flashes, the clang plays, sparks fly and the button shakes; then it bounces off and
## swings back. The forge itself happens at the landing (the callback).
## Frames: art/ui/hammer_*.png (tools/make_hammer_frames.gd makes the in-betweens).

const PX := 3
# Each frame and its pivot (the end of the handle) in art pixels.
const FRAMES := {
	"up": ["res://art/ui/hammer_up.png", Vector2(23.5, 46.5)],
	"back": ["res://art/ui/hammer_back.png", Vector2(16.5, 47.5)],
	"diag": ["res://art/ui/hammer_diag.png", Vector2(37.5, 42.5)],
	"smear": ["res://art/ui/hammer_smear.png", Vector2(40, 40)],
	"flat": ["res://art/ui/hammer_flat.png", Vector2(54.5, 23.5)],
	"squash": ["res://art/ui/hammer_squash.png", Vector2(54.5, 23.5)],
	"settle": ["res://art/ui/hammer_settle.png", Vector2(54.5, 23.5)],
}
# The swing, in seconds from the press: [start, frame, offset in art px].
const STEPS := [
	[0.0, "back", Vector2(0, -1)],      # anticipation: a quick pull back, away from the plate
	[0.07, "diag", Vector2.ZERO],
	[0.10, "smear", Vector2.ZERO],
	[0.13, "squash", Vector2(0, 3)],    # impact: hitstop
	[0.20, "settle", Vector2(0, 2)],
	[0.24, "flat", Vector2(0, -1)],     # bounce
	[0.28, "diag", Vector2.ZERO],
	[0.345, "up", Vector2.ZERO],        # rest
]
const IMPACT := 0.13
const HITSTOP_END := 0.20
const FLASH_END := 0.175
const PUSH_END := 0.24
const SHAKE_FROM := 0.20
const SHAKE_TO := 0.30
const SHAKE_STEP := 0.035
const DONE := 0.345
const SPARKS := 9
# The pivot relative to the button's top-left, in art pixels (hammer on the right).
const PIVOT_FROM_BUTTON := Vector2(135, -12)
const CONTACT_FROM_PIVOT := Vector2(-33, 12)   # where the head meets the plate

var button: ForgeButton
var left_side := false
var _t := 99.0
var _cb := Callable()
var _acted := true
var _sparks: Array = []
static var _tex: Dictionary = {}


func _init(b: ForgeButton) -> void:
	button = b
	b.hammer = self
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(1, 1)


static func frame(name: String) -> Texture2D:
	if not _tex.has(name):
		var path: String = FRAMES[name][0]
		_tex[name] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _tex[name]


static func has_art() -> bool:
	for n in FRAMES:
		if frame(n) == null:
			return false
	return true


func swinging() -> bool:
	return _t < DONE


## Starts a swing; `cb` runs when the hammer lands. A press mid-swing is ignored.
func swing(cb: Callable) -> void:
	if swinging():
		return
	_t = 0.0
	_cb = cb
	_acted = false
	_sparks.clear()


func _process(delta: float) -> void:
	if not visible:
		return
	_t = minf(_t + delta, 99.0)
	if not _acted and _t >= IMPACT:
		_acted = true
		Sfx.hammer()
		for i in SPARKS:
			_sparks.append([CONTACT_FROM_PIVOT + Vector2(randf() * 10.0, 0), Vector2(randf_range(-1, 1) * 90.0 - 20.0, -60.0 - randf() * 100.0), 0.26 + randf() * 0.2])
		if _cb.is_valid():
			_cb.call()
	var hit := _t >= IMPACT and _t < DONE
	button.push = 1 if hit and _t < PUSH_END else 0
	button.flash = _t >= IMPACT and _t < FLASH_END
	button.shake_px = Vector2i.ZERO
	if _t >= SHAKE_FROM and _t < SHAKE_TO:
		var k := 1 if floori((_t - SHAKE_FROM) / SHAKE_STEP) % 2 == 0 else -1
		button.shake_px = Vector2i(k, -k)
	queue_redraw()


func _pivot() -> Vector2:
	var p := PIVOT_FROM_BUTTON
	if left_side:
		p.x = 128 - PIVOT_FROM_BUTTON.x
	return p


func _draw() -> void:
	if button == null or not has_art():
		return
	# Draw in the button's frame of reference (art pixels), shaking with it.
	var base := button.position - position
	var step: Array = STEPS[0]
	for s in STEPS:
		if _t >= s[0]:
			step = s
	if _t >= DONE:
		step = STEPS[STEPS.size() - 1]
	var name: String = step[1]
	var off: Vector2 = step[2]
	var tex := frame(name)
	var piv: Vector2 = FRAMES[name][1]
	var at := _pivot() + Vector2(roundf(-piv.x), roundf(-piv.y)) + off
	var r := Rect2(base + at * PX, tex.get_size() * PX)
	if left_side:
		# Mirrored: the pivot is on the other side of the image.
		at = _pivot() + Vector2(roundf(piv.x - tex.get_width()), roundf(-piv.y)) + Vector2(-off.x, off.y)
		r = Rect2(base + at * PX, tex.get_size() * PX)
		draw_set_transform(Vector2(r.position.x * 2.0 + r.size.x, 0), 0.0, Vector2(-1, 1))
		draw_texture_rect(tex, r, false)
		draw_set_transform(Vector2.ZERO)
	else:
		draw_texture_rect(tex, r, false)
	# Sparks, after the hitstop.
	if _t >= HITSTOP_END:
		for s in _sparks:
			var a: float = _t - HITSTOP_END
			if a > s[2]:
				continue
			var p: Vector2 = s[0] + s[1] * a + Vector2(0, 350.0 * a * a)
			if left_side:
				p.x = -p.x
			var k: float = a / s[2]
			var c := Color.WHITE if k < 0.3 else (Color("ffe6a0") if k < 0.65 else Color("ff8a1e"))
			draw_rect(Rect2(base + (_pivot() + p.round()) * PX, Vector2(PX, PX)), c)
