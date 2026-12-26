extends SceneTree
## PLACEHOLDER RELIC ICONS (user, 2026-12-16: "super simple shapes of what it is"):
## 32x32 art/relics/<name>.png for relics without art, a few flat shapes and a dark
## 1 px outline. Never overwrites a file, so the user's art always wins: delete a
## placeholder and drop the real art in its place.
## Run: --headless --path . -s res://tools/make_relic_placeholders.gd [-- --simple]

const OUT := Color("1a1020")
var img: Image


func _init() -> void:
	# --simple: simple-style versions of relics that already have the user's art, written to
	# art/relics_simple/ (ignored by the game) for the user to compare or copy over.
	var simple := "--simple" in OS.get_cmdline_user_args()
	var table: Dictionary = SIMPLE if simple else DRAW
	var dir := "res://art/relics_simple" if simple else "res://art/relics"
	if simple:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
		var gi := FileAccess.open(dir + "/.gdignore", FileAccess.WRITE)
		gi.close()
	var made := []
	for name in table.keys():
		var path := "%s/%s.png" % [dir, name]
		if FileAccess.file_exists(path):
			continue
		img = Image.create(32, 32, false, Image.FORMAT_RGBA8)
		call(table[name])
		_outline()
		img.save_png(ProjectSettings.globalize_path(path))
		made.append(name)
	print("made: ", made)
	quit()


const SIMPLE := {
	"nyx": "nyx", "instant_coffee": "coffee", "piggy_bank": "piggy", "coupon": "coupon",
	"high_heel": "heel", "twin_yolk": "yolk", "chameleon": "chameleon", "ink_bottle": "ink",
	"red_crayon": "crayon_red", "blue_crayon": "crayon_blue", "green_crayon": "crayon_green",
	"yellow_crayon": "crayon_yellow", "ketchup": "ketchup", "matchbox": "matchbox", "basil": "basil",
}


const DRAW := {
	"apple": "apple", "sticky_note": "sticky", "pizza_slice": "pizza", "free_sample": "sample",
	"gold_tooth": "tooth", "walkie_talkie": "walkie", "sheriff": "sheriff", "clay": "clay",
	"rubber_duck": "duck", "toolbox": "toolbox", "receipt": "receipt", "chili_pepper": "chili",
	"bullseye": "bullseye", "traffic_cone": "cone", "pineapple": "pineapple", "oven_mitt": "mitt",
	"tuning_fork": "fork", "batteries": "battery", "wishing_well": "well", "crown_temple": "crown", "comet": "comet", "early_bird": "bird",
	"top_hat": "top_hat", "belt": "belt", "old_boot": "old_boot", "snowball": "snowball", "wishbone": "wishbone", "cherries": "cherries", "treasure_map": "treasure_map", "toaster": "toaster", "leaky_bucket": "bucket",
}


# --- shapes ---------------------------------------------------------------------

func _px(x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < 32 and y < 32:
		img.set_pixel(x, y, c)

func rect(x: int, y: int, w: int, h: int, c: Color) -> void:
	for j in h:
		for i in w:
			_px(x + i, y + j, c)

func ellipse(cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
	for y in 32:
		for x in 32:
			var dx := (x + 0.5 - cx) / rx
			var dy := (y + 0.5 - cy) / ry
			if dx * dx + dy * dy <= 1.0:
				_px(x, y, c)

func circle(cx: float, cy: float, r: float, c: Color) -> void:
	ellipse(cx, cy, r, r, c)

func poly(pts: PackedVector2Array, c: Color) -> void:
	for y in 32:
		for x in 32:
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), pts):
				_px(x, y, c)

func line(a: Vector2, b: Vector2, w: float, c: Color) -> void:
	for y in 32:
		for x in 32:
			var p := Vector2(x + 0.5, y + 0.5)
			if Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) <= w * 0.5:
				_px(x, y, c)

func _outline() -> void:
	var src := img.duplicate()
	for y in 32:
		for x in 32:
			if src.get_pixel(x, y).a > 0.0:
				continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + d
				if q.x >= 0 and q.y >= 0 and q.x < 32 and q.y < 32 and src.get_pixelv(q).a > 0.0:
					img.set_pixel(x, y, OUT)
					break


# --- the relics -----------------------------------------------------------------

func apple() -> void:
	circle(16, 18, 11, Color("d8333a"))
	circle(12, 14, 3, Color("f07070"))
	rect(15, 4, 2, 5, Color("6b4226"))
	ellipse(21, 6, 4, 2, Color("4caf50"))

func sticky() -> void:
	poly(PackedVector2Array([Vector2(5, 5), Vector2(27, 5), Vector2(27, 20), Vector2(20, 27), Vector2(5, 27)]), Color("f5d94a"))
	poly(PackedVector2Array([Vector2(27, 20), Vector2(20, 20), Vector2(20, 27)]), Color("c9a92c"))
	for y in [11, 15, 19]:
		rect(9, y, 12 if y < 19 else 8, 1, Color("b39328"))

func pizza() -> void:
	poly(PackedVector2Array([Vector2(4, 6), Vector2(28, 6), Vector2(16, 29)]), Color("f2c75c"))
	rect(4, 4, 24, 4, Color("c4823a"))
	for p in [Vector2(12, 12), Vector2(20, 12), Vector2(16, 19)]:
		circle(p.x, p.y, 2.5, Color("c8323a"))

func sample() -> void:
	poly(PackedVector2Array([Vector2(8, 10), Vector2(24, 10), Vector2(21, 28), Vector2(11, 28)]), Color("eeeeee"))
	rect(7, 8, 18, 3, Color("cccccc"))
	rect(9, 13, 14, 3, Color("7cc6f0"))
	line(Vector2(20, 9), Vector2(24, 3), 1.5, Color("e04848"))

func tooth() -> void:
	ellipse(16, 13, 10, 8, Color("f0c040"))
	poly(PackedVector2Array([Vector2(7, 14), Vector2(15, 14), Vector2(12, 28), Vector2(9, 28)]), Color("f0c040"))
	poly(PackedVector2Array([Vector2(17, 14), Vector2(25, 14), Vector2(23, 28), Vector2(20, 28)]), Color("f0c040"))
	circle(12, 10, 2, Color("fff0a8"))

func walkie() -> void:
	rect(19, 2, 3, 9, Color("333333"))
	rect(9, 9, 14, 20, Color("3a3a44"))
	rect(11, 11, 10, 6, Color("8fd18f"))
	for y in [20, 23, 26]:
		rect(12, y, 8, 1, Color("1c1c22"))

func sheriff() -> void:
	var pts := PackedVector2Array()
	for k in 10:
		var r := 13.0 if k % 2 == 0 else 6.0
		var a := -PI / 2 + k * PI / 5
		pts.append(Vector2(16, 17) + Vector2(cos(a), sin(a)) * r)
	poly(pts, Color("e8b830"))
	circle(16, 17, 4, Color("fff0a8"))

func clay() -> void:
	ellipse(16, 19, 12, 9, Color("c07850"))
	ellipse(13, 12, 7, 6, Color("c07850"))
	circle(11, 11, 2, Color("e0a080"))

func duck() -> void:
	ellipse(15, 21, 11, 7, Color("f5d02a"))
	circle(20, 11, 6, Color("f5d02a"))
	poly(PackedVector2Array([Vector2(25, 10), Vector2(30, 12), Vector2(25, 14)]), Color("f08c20"))
	rect(21, 9, 2, 2, Color("1a1020"))

func toolbox() -> void:
	rect(4, 12, 24, 15, Color("c83a3a"))
	rect(4, 16, 24, 2, Color("8e2424"))
	rect(11, 6, 10, 2, Color("555555"))
	rect(11, 6, 2, 7, Color("555555"))
	rect(19, 6, 2, 7, Color("555555"))
	rect(14, 15, 4, 4, Color("cccccc"))

func receipt() -> void:
	var pts := PackedVector2Array([Vector2(8, 3), Vector2(24, 3), Vector2(24, 26)])
	for k in 5:
		pts.append(Vector2(24 - k * 4 - 2, 29))
		pts.append(Vector2(24 - k * 4 - 4, 26))
	pts.append(Vector2(8, 26))
	poly(pts, Color("f2f2ea"))
	for y in [7, 11, 15, 19]:
		rect(11, y, 10 if y != 19 else 6, 1, Color("9a9a90"))

func chili() -> void:
	for k in 12:
		var t := k / 11.0
		circle(8 + t * 15, 10 + t * 4 + sin(t * PI) * 10, 5.0 - t * 3.2, Color("d6282a"))
	rect(5, 6, 6, 3, Color("4caf50"))
	rect(7, 3, 2, 4, Color("4caf50"))

func bullseye() -> void:
	circle(16, 16, 13, Color("d6282a"))
	circle(16, 16, 9.5, Color("f2f2ea"))
	circle(16, 16, 6, Color("d6282a"))
	circle(16, 16, 2.5, Color("f2f2ea"))

func cone() -> void:
	poly(PackedVector2Array([Vector2(16, 3), Vector2(25, 26), Vector2(7, 26)]), Color("f07820"))
	poly(PackedVector2Array([Vector2(12, 13), Vector2(20, 13), Vector2(22, 18), Vector2(10, 18)]), Color("f2f2ea"))
	rect(4, 26, 24, 3, Color("c85a10"))

func pineapple() -> void:
	ellipse(16, 21, 8, 9, Color("e8b830"))
	for p in [Vector2(13, 17), Vector2(19, 17), Vector2(16, 21), Vector2(13, 25), Vector2(19, 25)]:
		rect(int(p.x), int(p.y), 1, 1, Color("a07818"))
	poly(PackedVector2Array([Vector2(16, 2), Vector2(19, 12), Vector2(13, 12)]), Color("4caf50"))
	poly(PackedVector2Array([Vector2(9, 5), Vector2(16, 12), Vector2(12, 12)]), Color("3e8e40"))
	poly(PackedVector2Array([Vector2(23, 5), Vector2(20, 12), Vector2(16, 12)]), Color("3e8e40"))

func mitt() -> void:
	ellipse(17, 14, 9, 11, Color("6a8fd8"))
	ellipse(7, 15, 4, 6, Color("6a8fd8"))
	rect(9, 22, 16, 8, Color("6a8fd8"))
	rect(9, 25, 16, 3, Color("f2f2ea"))

func fork() -> void:
	rect(9, 3, 3, 15, Color("b8bcc4"))
	rect(20, 3, 3, 15, Color("b8bcc4"))
	ellipse(16, 18, 7, 4, Color("b8bcc4"))
	ellipse(16, 17, 4, 2, Color(0, 0, 0, 0))
	rect(15, 20, 3, 10, Color("8a8e96"))

func battery() -> void:
	rect(8, 7, 16, 22, Color("3a3a44"))
	rect(13, 4, 6, 3, Color("b8bcc4"))
	rect(8, 7, 16, 9, Color("e8b830"))
	rect(15, 20, 2, 6, Color("f2f2ea"))
	rect(13, 22, 6, 2, Color("f2f2ea"))


# --- simple versions of relics with the user's art (--simple) ------------------

func nyx() -> void:
	var grey := Color("8a8a96")
	poly(PackedVector2Array([Vector2(5, 4), Vector2(13, 11), Vector2(6, 15)]), grey)
	poly(PackedVector2Array([Vector2(27, 4), Vector2(19, 11), Vector2(26, 15)]), grey)
	poly(PackedVector2Array([Vector2(7, 7), Vector2(11, 11), Vector2(8, 13)]), Color("e89ab0"))
	poly(PackedVector2Array([Vector2(25, 7), Vector2(21, 11), Vector2(24, 13)]), Color("e89ab0"))
	ellipse(16, 18, 12, 10, grey)
	ellipse(11, 17, 3, 3, Color("f0d040"))
	ellipse(21, 17, 3, 3, Color("f0d040"))
	rect(10, 15, 2, 5, Color("1a1020"))
	rect(20, 15, 2, 5, Color("1a1020"))
	poly(PackedVector2Array([Vector2(14, 22), Vector2(18, 22), Vector2(16, 24)]), Color("e89ab0"))
	for y in [21, 24]:
		line(Vector2(3, y), Vector2(9, 23), 1.0, Color("d0d0d8"))
		line(Vector2(29, y), Vector2(23, 23), 1.0, Color("d0d0d8"))

func coffee() -> void:
	rect(6, 11, 16, 17, Color("8aa0b0"))
	circle(24, 19, 5, Color("8aa0b0"))
	circle(24, 19, 2.5, Color(0, 0, 0, 0))
	rect(7, 12, 14, 3, Color("6b4226"))
	for x in [10, 16]:
		line(Vector2(x, 9), Vector2(x + 2, 3), 1.5, Color("d8d8e0"))

func piggy() -> void:
	var pink := Color("f08cb8")
	ellipse(15, 19, 11, 8, pink)
	poly(PackedVector2Array([Vector2(7, 9), Vector2(12, 13), Vector2(7, 14)]), pink)
	ellipse(26, 19, 3, 4, Color("d0609a"))
	rect(8, 25, 3, 4, pink)
	rect(19, 25, 3, 4, pink)
	rect(12, 11, 6, 1, Color("8a3060"))
	circle(15, 7, 3.5, Color("f0c040"))
	rect(9, 16, 2, 2, Color("1a1020"))

func coupon() -> void:
	rect(4, 9, 24, 14, Color("6cbf7a"))
	circle(4, 16, 2.5, Color(0, 0, 0, 0))
	circle(28, 16, 2.5, Color(0, 0, 0, 0))
	for y in range(10, 23, 3):
		rect(19, y, 1, 2, Color("3e7a4a"))
	circle(11, 14, 1.5, Color("1f4a28"))
	circle(15, 19, 1.5, Color("1f4a28"))
	line(Vector2(15, 12), Vector2(11, 21), 1.0, Color("1f4a28"))

func heel() -> void:
	# A pump, toe to the right, stiletto at the back, red sole.
	var purple := Color("7a3cc8")
	poly(PackedVector2Array([Vector2(4, 8), Vector2(8, 8), Vector2(13, 14), Vector2(19, 18), Vector2(25, 19), Vector2(29, 22), Vector2(30, 25), Vector2(17, 25), Vector2(11, 20), Vector2(7, 18), Vector2(4, 16)]), purple)
	poly(PackedVector2Array([Vector2(8, 9), Vector2(13, 14), Vector2(19, 18), Vector2(14, 18), Vector2(9, 13)]), Color("3a1a6a"))
	line(Vector2(5.5, 16), Vector2(6.5, 29), 2.5, purple)
	rect(17, 25, 13, 2, Color("d6282a"))
	rect(25, 20, 2, 1, Color("b080f0"))

func yolk() -> void:
	ellipse(16, 16, 13, 10, Color("f6f2e6"))
	ellipse(9, 22, 5, 4, Color("f6f2e6"))
	circle(11, 14, 4, Color("f0a820"))
	circle(21, 18, 4, Color("f0a820"))
	rect(10, 12, 1, 1, Color("fff0a8"))
	rect(20, 16, 1, 1, Color("fff0a8"))

func chameleon() -> void:
	# Side view: curled tail, big eye, rainbow spots on a green body.
	var green := Color("4caf50")
	circle(7, 21, 4.5, green)
	circle(7, 21, 2, Color(0, 0, 0, 0))
	line(Vector2(9, 18), Vector2(13, 17), 3.0, green)
	ellipse(16, 16, 8, 5.5, green)
	poly(PackedVector2Array([Vector2(21, 11), Vector2(30, 16), Vector2(22, 21)]), green)
	for x in [12, 16, 20]:
		poly(PackedVector2Array([Vector2(x - 2, 11), Vector2(x, 8), Vector2(x + 2, 11)]), Color("2e8a36"))
	rect(12, 20, 2, 6, Color("2e8a36"))
	rect(19, 20, 2, 6, Color("2e8a36"))
	circle(24, 15, 3, Color("f6f2e6"))
	rect(24, 15, 2, 2, Color("1a1020"))
	rect(13, 14, 2, 2, Color("e04848"))
	rect(17, 17, 2, 2, Color("f0c040"))
	rect(18, 13, 2, 2, Color("4a7ae0"))

func ink() -> void:
	rect(12, 3, 8, 5, Color("4a5a9a"))
	ellipse(16, 20, 11, 9, Color("2c2c58"))
	rect(13, 8, 6, 4, Color("2c2c58"))
	rect(8, 19, 16, 6, Color("1a1a38"))
	rect(9, 15, 2, 3, Color("9a9ac8"))

func _crayon(col: Color) -> void:
	line(Vector2(5, 27), Vector2(22, 10), 7.0, col)
	poly(PackedVector2Array([Vector2(19, 8), Vector2(24, 13), Vector2(29, 3)]), col)
	line(Vector2(9, 23), Vector2(18, 14), 7.5, col.darkened(0.35))
	line(Vector2(12, 20), Vector2(15, 17), 7.5, col)

func crayon_red() -> void:
	_crayon(Color("d6282a"))

func crayon_blue() -> void:
	_crayon(Color("2a6ae0"))

func crayon_green() -> void:
	_crayon(Color("2eaa3a"))

func crayon_yellow() -> void:
	_crayon(Color("e0c020"))

func ketchup() -> void:
	rect(13, 2, 6, 4, Color("f6f2e6"))
	rect(10, 6, 12, 4, Color("f6f2e6"))
	ellipse(16, 19, 9, 11, Color("d6282a"))
	rect(10, 15, 12, 7, Color("f0c040"))
	rect(14, 17, 4, 3, Color("d6282a"))

func matchbox() -> void:
	line(Vector2(18, 14), Vector2(27, 4), 2.0, Color("e8c890"))
	circle(27, 4, 2.5, Color("d6282a"))
	rect(4, 13, 24, 15, Color("6a3a8a"))
	rect(4, 13, 24, 3, Color("4a2060"))
	rect(8, 19, 16, 5, Color("c8a060"))

func basil() -> void:
	poly(PackedVector2Array([Vector2(7, 18), Vector2(25, 18), Vector2(22, 29), Vector2(10, 29)]), Color("a0582a"))
	rect(6, 17, 20, 3, Color("c07040"))
	rect(15, 9, 2, 9, Color("3e8e40"))
	ellipse(10, 9, 5, 3, Color("4caf50"))
	ellipse(22, 9, 5, 3, Color("4caf50"))
	ellipse(16, 5, 3, 4, Color("4caf50"))

func well() -> void:
	rect(6, 4, 20, 3, Color("a0582a"))
	rect(8, 7, 2, 10, Color("6a3a1a"))
	rect(22, 7, 2, 10, Color("6a3a1a"))
	rect(15, 7, 2, 7, Color("c8c0a8"))
	rect(14, 13, 4, 3, Color("8a8a96"))
	rect(5, 17, 22, 12, Color("8a8a96"))
	rect(5, 17, 22, 3, Color("b0b0bc"))
	rect(7, 18, 18, 2, Color("3a6ae0"))
	rect(9, 22, 4, 3, Color("6a6a76"))
	rect(18, 24, 5, 3, Color("6a6a76"))
	circle(16, 18.5, 1.6, Color("f0c040"))


func crown() -> void:
	# A gold crown: band, three points with gems, a shine.
	rect(6, 18, 20, 7, Color("e0a820"))
	rect(6, 24, 20, 2, Color("a07008"))
	rect(6, 10, 4, 8, Color("e0a820"))
	rect(14, 7, 4, 11, Color("e0a820"))
	rect(22, 10, 4, 8, Color("e0a820"))
	rect(10, 14, 4, 4, Color("e0a820"))
	rect(18, 14, 4, 4, Color("e0a820"))
	circle(15.5, 21, 1.8, Color("ff8a1e"))
	circle(10, 21, 1.4, Color("3a6ae0"))
	circle(21.5, 21, 1.4, Color("3a6ae0"))
	rect(7, 19, 2, 3, Color("fff0a0"))

func comet() -> void:
	# A comet: a bright head with a fading tail down to the left.
	for k in 7:
		var t := float(k) / 6.0
		var c := Color("ff3a5a").lerp(Color("6a2a8a"), t)
		rect(17 - k * 2, 13 + k * 2, 6 - int(t * 3), 4 - int(t * 2), c)
	circle(21, 10, 5.5, Color("ff6a7a"))
	circle(21, 10, 3.5, Color("ffd0d8"))
	rect(20, 8, 2, 2, Color.WHITE)


func bird() -> void:
	# A little bird with a worm in its beak.
	circle(15, 18, 8, Color("e08a2a"))
	circle(19, 11, 5.5, Color("e08a2a"))
	circle(13, 20, 4.5, Color("f0c060"))
	rect(5, 15, 5, 4, Color("b06a1a"))
	rect(24, 10, 4, 3, Color("f0c040"))
	rect(21, 9, 2, 2, Color("1a1a1a"))
	rect(26, 13, 2, 6, Color("e06a8a"))
	rect(27, 18, 2, 3, Color("e06a8a"))
	rect(13, 26, 2, 3, Color("b06a1a"))
	rect(18, 26, 2, 3, Color("b06a1a"))


func top_hat() -> void:
	# A tall black top hat with a red band.
	rect(10, 6, 12, 17, Color("2a2833"))
	rect(11, 6, 2, 17, Color("3c3a48"))
	rect(10, 18, 12, 3, Color("c0303a"))
	rect(5, 23, 22, 4, Color("2a2833"))
	rect(6, 23, 20, 1, Color("3c3a48"))


func belt() -> void:
	# A brown leather belt, coiled a little, with a gold buckle.
	rect(3, 13, 26, 7, Color("7a4a24"))
	rect(3, 14, 26, 1, Color("94602e"))
	rect(6, 16, 1, 1, Color("3a2614"))
	rect(9, 16, 1, 1, Color("3a2614"))
	rect(12, 16, 1, 1, Color("3a2614"))
	rect(18, 10, 9, 13, Color("e0b040"))
	rect(20, 12, 5, 9, Color("00000000"))
	rect(18, 10, 9, 1, Color("f4d870"))
	rect(21, 16, 6, 1, Color("c09020"))

func old_boot() -> void:
	# A worn brown boot with a patch.
	rect(9, 5, 10, 18, Color("7a4a24"))
	rect(10, 5, 2, 18, Color("94602e"))
	rect(9, 20, 18, 6, Color("7a4a24"))
	rect(8, 26, 20, 3, Color("3a2614"))
	rect(13, 8, 4, 1, Color("d8c8a0"))
	rect(13, 11, 4, 1, Color("d8c8a0"))
	rect(13, 14, 4, 1, Color("d8c8a0"))
	rect(20, 21, 4, 3, Color("a8763c"))


func snowball() -> void:
	# A packed snowball with a cold shadow and a sparkle.
	circle(16, 17, 11, Color("dfe9f5"))
	ellipse(18, 21, 8, 6, Color("b8c8de"))
	circle(16, 17, 0, Color.WHITE)
	circle(12, 12, 3.5, Color("ffffff"))
	rect(9, 18, 2, 2, Color("b8c8de"))
	rect(14, 24, 2, 1, Color("9aaccc"))
	rect(22, 14, 2, 2, Color("b8c8de"))
	rect(24, 5, 1, 5, Color("ffffff"))
	rect(22, 7, 5, 1, Color("ffffff"))


func wishbone() -> void:
	# A cream wishbone: two arms meeting in a knob.
	line(Vector2(16, 8), Vector2(7, 27), 3.5, Color("e8dcc0"))
	line(Vector2(16, 8), Vector2(25, 27), 3.5, Color("e8dcc0"))
	circle(16, 7, 3.5, Color("e8dcc0"))
	circle(7, 27, 2.2, Color("f6eedc"))
	circle(25, 27, 2.2, Color("f6eedc"))
	line(Vector2(15, 9), Vector2(8, 25), 1.0, Color("fffaf0"))
	line(Vector2(17, 9), Vector2(24, 25), 1.0, Color("c8b898"))


func cherries() -> void:
	# Two red cherries on joined stems with a leaf.
	line(Vector2(17, 5), Vector2(10, 19), 1.5, Color("5a7a2a"))
	line(Vector2(17, 5), Vector2(22, 20), 1.5, Color("5a7a2a"))
	poly(PackedVector2Array([Vector2(17, 5), Vector2(24, 3), Vector2(27, 7), Vector2(20, 8)]), Color("5aa83a"))
	circle(10, 23, 6, Color("c8202c"))
	circle(22, 24, 6, Color("c8202c"))
	circle(9, 25, 3.5, Color("a01824"))
	circle(21, 26, 3.5, Color("a01824"))
	rect(7, 20, 2, 2, Color("ff8a8a"))
	rect(19, 21, 2, 2, Color("ff8a8a"))


func treasure_map() -> void:
	# A curled parchment map with a dotted path to a red X.
	rect(5, 7, 22, 18, Color("e0c890"))
	rect(5, 7, 22, 1, Color("f0dcaa"))
	rect(3, 6, 3, 20, Color("c8a868"))
	rect(26, 6, 3, 20, Color("c8a868"))
	for p in [Vector2i(8, 21), Vector2i(10, 19), Vector2i(12, 17), Vector2i(15, 17), Vector2i(17, 15), Vector2i(19, 13)]:
		rect(p.x, p.y, 1, 1, Color("6a4a2a"))
	line(Vector2(20, 9), Vector2(24, 13), 1.6, Color("c8202c"))
	line(Vector2(24, 9), Vector2(20, 13), 1.6, Color("c8202c"))
	rect(9, 10, 4, 3, Color("7aa04a"))


func bucket() -> void:
	# A tin bucket with a wire handle, water inside, and two drops leaking out of a hole.
	line(Vector2(6, 9), Vector2(11, 3), 1.4, Color("8a96a4"))
	line(Vector2(11, 3), Vector2(21, 3), 1.4, Color("8a96a4"))
	line(Vector2(21, 3), Vector2(26, 9), 1.4, Color("8a96a4"))
	poly(PackedVector2Array([Vector2(5, 10), Vector2(27, 10), Vector2(23, 25), Vector2(9, 25)]), Color("a4b2c0"))
	poly(PackedVector2Array([Vector2(20, 10), Vector2(27, 10), Vector2(23, 25), Vector2(19, 25)]), Color("7c8a9a"))
	ellipse(16, 10, 11, 3, Color("d4dee8"))
	ellipse(16, 10.5, 9, 2, Color("3c8ce0"))
	rect(9, 14, 2, 6, Color("eef4fa"))
	rect(14, 20, 3, 3, Color("2a2e38"))
	rect(15, 23, 1, 3, Color("5cb0ff"))
	rect(14, 28, 3, 2, Color("5cb0ff"))
	rect(15, 27, 1, 1, Color("5cb0ff"))


func toaster() -> void:
	# A chrome toaster: rounded body, two slots with golden toast popping up, a lever, glowing coils.
	rect(9, 4, 6, 9, Color("d8a050"))
	rect(17, 5, 6, 8, Color("d8a050"))
	rect(10, 5, 4, 1, Color("f0c878"))
	rect(18, 6, 4, 1, Color("f0c878"))
	rect(9, 4, 6, 1, Color("a86e30"))
	rect(17, 5, 6, 1, Color("a86e30"))
	rect(5, 11, 22, 15, Color("b8c4d0"))
	rect(6, 10, 20, 1, Color("b8c4d0"))
	rect(6, 26, 20, 1, Color("8a96a4"))
	rect(5, 22, 22, 4, Color("8a96a4"))
	rect(8, 11, 8, 2, Color("3a3f48"))
	rect(16, 11, 8, 2, Color("3a3f48"))
	rect(9, 11, 6, 1, Color("ff7a30"))
	rect(17, 11, 6, 1, Color("ff7a30"))
	rect(7, 15, 2, 6, Color("eef4fa"))
	rect(10, 15, 1, 4, Color("eef4fa"))
	rect(27, 15, 2, 3, Color("4a4f58"))
	rect(26, 17, 1, 1, Color("4a4f58"))
	rect(13, 19, 6, 2, Color("ff9a3a"))
	rect(14, 19, 4, 1, Color("ffd070"))
	rect(6, 27, 3, 2, Color("4a4f58"))
	rect(23, 27, 3, 2, Color("4a4f58"))
