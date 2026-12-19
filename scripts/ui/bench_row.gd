class_name BenchRow
extends HBoxContainer
## The bench as a row of tiles plus the bin (which shows only while a bench part is
## dragged). Used under the forge and inside the shop, so the bench and bin work there too.
## Tiles shrink to fit `max_width` when relics add slots.

const BORDER_PX := 126   # the user's 42x42 bench border at 3x, centred on each tile
const GAP := 24          # between tiles when the border art is missing
const BORDER_GAP := 6    # between two borders (2 art pixels)
var gap := GAP
var tile_px := 96
var max_width := 480.0
var tiles: Array[PartTile] = []
var centre_x := -1.0      # set: the row keeps itself centred on this x (free placement only)
var with_bin := true      # false under the forge: the Forge button is the bin there (user, 2026-12-19)


func _init(px: int = 96, width: float = 480.0) -> void:
	tile_px = px
	max_width = width
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	Game.bench_changed.connect(func() -> void:
		if tiles.size() != Game.bench.size():
			rebuild())
	rebuild()


func rebuild() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	tiles.clear()
	var art := Ui.art("bench_tile_42x42") != null
	# The bin is one more tile at the end when it fits; on a full width bench (4 slots under the
	# forge) it becomes a wide, short bar under the bench instead (user 2026-12-18).
	var pitch := (BORDER_PX + BORDER_GAP) if art else (tile_px + GAP)
	var bin_inline := not with_bin or (Game.bench.size() + 1) * pitch - (BORDER_GAP if art else GAP) <= max_width + 0.5
	var n := Game.bench.size() + (1 if bin_inline and with_bin else 0)
	var px := tile_px
	# With the border art, tiles sit far enough apart for their 126 px borders.
	gap = (BORDER_PX - px + BORDER_GAP) if Ui.art("bench_tile_42x42") != null else GAP
	px = mini(px, int((max_width - gap * (n - 1)) / n))
	if Ui.art("bench_tile_42x42") != null:
		gap = BORDER_PX - px + BORDER_GAP
	add_theme_constant_override("separation", gap)
	for i in Game.bench.size():
		var t := PartTile.new("bench", i, px)
		add_child(t)
		tiles.append(t)
	size = Vector2(n * px + gap * (n - 1), px)
	if not with_bin:
		pass
	elif bin_inline:
		add_child(BinZone.new(px))
	else:
		var edge := (BORDER_PX - px) / 2 if art else 0   # the borders reach this far past the tiles
		var bar := BinZone.new(px, Vector2(size.x + edge * 2, BinZone.BAR_H))
		bar.offset = Vector2(-edge, px + edge + BORDER_GAP)
		add_child(bar)
	custom_minimum_size = size
	if centre_x >= 0.0:
		position.x = roundf(centre_x - size.x * 0.5)
