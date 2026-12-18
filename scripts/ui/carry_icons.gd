class_name CarryIcons
extends Control
## Umbrella: the forges carried into this stage, as small forge (anvil) icons: up to
## MAX_ICONS, then one icon with "x N". Hidden with no carry.

const MAX_ICONS := 5
const PX := 3                 # one art pixel = 3 screen px, like the rest of the game
const ICON := [               # a 5x4 art-pixel anvil
	"#####",
	" ### ",
	"  #  ",
	" ### ",
]
const GAP := 3


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_d: float) -> void:
	queue_redraw()


func _draw() -> void:
	var n := Game.carry if Game.has_relic(&"umbrella") else 0
	if n <= 0:
		return
	var icons := n if n <= MAX_ICONS else 1
	var iw := ICON[0].length() * PX
	var font := get_theme_default_font()
	var label := "" if n <= MAX_ICONS else "x%d" % n
	var lw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x if label != "" else 0.0
	var total := icons * iw + (icons - 1) * GAP + (GAP + lw if label != "" else 0.0)
	var x := roundf((size.x - total) * 0.5)
	for i in icons:
		for row in ICON.size():
			for col in ICON[row].length():
				if ICON[row][col] == "#":
					draw_rect(Rect2(x + col * PX, row * PX, PX, PX), Cfg.GOLD)
		x += iw + GAP
	if label != "":
		draw_string(font, Vector2(x, ICON.size() * PX + 1), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Cfg.GOLD)
