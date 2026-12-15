class_name ForgeHammer
extends Control
## The user's hammer beside the Forge button, at 3x like the button. A press swings it:
## a smeared wind-up to 45 degrees (anticipation), a forward smear, the diagonal pose and a
## smear frame, then it lands flat on the plate. On
## landing the head squashes and the handle stretches (drawn frames, never stretched in
## code), everything holds still for a moment (hitstop), the plate is pushed down and
## flashes, the clang plays, sparks fly and the button shakes; then it bounces off and
## swings back. The forge itself happens at the landing (the callback).
## Frames: art/ui/hammer2_01..10.png (the user's edit, 2026-12-13; the old hammer_*.png
## frames and tools/make_hammer_frames.gd are no longer used).

const PX := 3
# Each frame and its pivot (the end of the handle) in art pixels. The user's frames
# (art/ui/hammer2_NN.png, 104x72, all with the handle end at (64, 62); the impact
# nudges are drawn into frames 07-09, so the steps add no offsets).
const PIV := Vector2(64, 62)
const FRAMES := {
	"rest": ["res://art/ui/hammer2_01.png", PIV],
	"back_smear": ["res://art/ui/hammer2_02.png", PIV],
	"back": ["res://art/ui/hammer2_03.png", PIV],
	"fwd_smear": ["res://art/ui/hammer2_04.png", PIV],
	"diag": ["res://art/ui/hammer2_05.png", PIV],
	"smear": ["res://art/ui/hammer2_06.png", PIV],
	"squash": ["res://art/ui/hammer2_07.png", PIV],
	"settle": ["res://art/ui/hammer2_08.png", PIV],
	"flat": ["res://art/ui/hammer2_09.png", PIV],
	"diag2": ["res://art/ui/hammer2_10.png", PIV],
}
# The swing, in seconds from the press: [start, frame, offset in art px].
const STEPS := [
	[0.0, "back_smear", Vector2.ZERO],  # anticipation: winds back to 45 degrees
	[0.045, "back", Vector2.ZERO],      # held at the top of the wind-up
	[0.135, "fwd_smear", Vector2.ZERO],
	[0.175, "diag", Vector2.ZERO],
	[0.205, "smear", Vector2.ZERO],
	[0.235, "squash", Vector2.ZERO],    # impact: hitstop
	[0.305, "settle", Vector2.ZERO],
	[0.345, "flat", Vector2.ZERO],      # bounce
	[0.385, "diag2", Vector2.ZERO],
	[0.45, "rest", Vector2.ZERO],       # rest
]
const IMPACT := 0.235
const HITSTOP_END := 0.305
const FLASH_END := 0.28
const PUSH_END := 0.345
const SHAKE_FROM := 0.305
const SHAKE_TO := 0.405
const SHAKE_STEP := 0.035
const DONE := 0.45
const SPARKS := 9
# The pivot relative to the button's top-left, in art pixels (hammer on the right).
const PIVOT_FROM_BUTTON := Vector2(135, -8)   # impact frames reach 9 art px below the pivot: the head lands on the pressed plate (y 1)
const CONTACT_FROM_PIVOT := Vector2(-47, 9)    # where the head meets the plate (the head's bottom middle in frame 07)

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
