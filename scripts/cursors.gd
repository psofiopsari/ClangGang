extends Node
## The mouse cursors (user's art, 2026-12-24): the arrow, the pointing hand over anything you
## can click (a part you can strike too) and the open hand for picking up and dragging.
## Autoload "Cursors". The files have 3 px pixels; they are shown with PIXEL px ones
## (user: 3 felt huge). On a bigger screen they grow by the same whole number as the picture.

const FILE_PIXEL := 3   # the size of one drawn pixel in the files
const PIXEL := 2        # ... and on screen: 3 = as big as the game's own pixels, 1 = tiny

# file, hotspot (in drawn pixels), the cursor shapes it is used for
const ART := [
	["res://art/ui/cursor_arrow.png", Vector2(0, 0), [Input.CURSOR_ARROW]],
	["res://art/ui/cursor_hand.png", Vector2(6, 1), [Input.CURSOR_POINTING_HAND]],
	["res://art/ui/cursor_grab.png", Vector2(8, 8), [Input.CURSOR_MOVE, Input.CURSOR_DRAG, Input.CURSOR_CAN_DROP, Input.CURSOR_FORBIDDEN]],
]

var _scale := 0


func _enter_tree() -> void:
	get_tree().node_added.connect(_on_node)


func _ready() -> void:
	add_child(preload("res://scripts/ui/tips.gd").new())   # tooltips, on every screen
	get_window().size_changed.connect(_apply)
	_apply()


## Every button gets the pointing hand.
func _on_node(n: Node) -> void:
	if n is BaseButton:
		(n as BaseButton).mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


## The whole-number size the game's picture is shown at in this window.
static func scale_for(window: Vector2i) -> int:
	return maxi(1, mini(window.x / 1920, window.y / 1080))


func _apply() -> void:
	var k := scale_for(get_window().size)
	if k == _scale:
		return
	_scale = k
	for a: Array in ART:
		var img: Image = (load(a[0]) as Texture2D).get_image()
		var by := PIXEL * k
		img.resize(img.get_width() / FILE_PIXEL, img.get_height() / FILE_PIXEL, Image.INTERPOLATE_NEAREST)
		img.resize(img.get_width() * by, img.get_height() * by, Image.INTERPOLATE_NEAREST)
		for shape: Input.CursorShape in a[2]:
			Input.set_custom_mouse_cursor(ImageTexture.create_from_image(img), shape, a[1] * by)


## Let go of the pictures before the engine shuts down.
func _exit_tree() -> void:
	for a: Array in ART:
		for shape: Input.CursorShape in a[2]:
			Input.set_custom_mouse_cursor(null, shape)
