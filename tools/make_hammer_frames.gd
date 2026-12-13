extends SceneTree
## Makes the hammer's in-between frames from the user's upright hammer (art/ui/hammer_up.png),
## as drafts the user can redraw. Run: --headless --path . -s res://tools/make_hammer_frames.gd
##   hammer_flat.png    the upright turned exactly 90 deg (lossless): the impact pose
##   hammer_squash.png  impact: head 4 px shorter / 2 wider, evenly about the handle;
##                      handle 5 px longer and 2 thinner (wood taken from the middle, so the
##                      dark brown edge stays on both sides)
##   hammer_settle.png  half way back: head 2 shorter / 1 wider, handle 2 longer
##   hammer_smear.png   the swing from the diagonal to flat: the head's path as a streak
##                      fading 100/62/36/16 % toward the start of the swing
##   hammer_back.png    the anticipation: the upright tilted 15 deg AWAY from the button, about
##                      the end of the handle (pivot 16.5, 47.5 in a 48x52 frame)
## Upright drawing: head rows 3-14 x cols 12-35, handle rows 15-46 x cols 20-27, centred on 23.5.

const DIR := "res://art/ui/"
const PAD := 8
const HEAD := ["272427", "8f858f", "f6e6f6", "ffffff", "cbbecb", "6c656c", "494449"]


func _initialize() -> void:
	var up := Image.load_from_file(ProjectSettings.globalize_path(DIR + "hammer_up.png"))
	up.convert(Image.FORMAT_RGBA8)
	_back(up).save_png(ProjectSettings.globalize_path(DIR + "hammer_back.png"))
	if "--only-back" in OS.get_cmdline_user_args():
		print("hammer_back written")
		quit()
		return
	_rot_ccw(_frame(up, 0, 0, 0, 0)).save_png(ProjectSettings.globalize_path(DIR + "hammer_flat.png"))
	_rot_ccw(_frame(up, 4, 2, 5, 2)).save_png(ProjectSettings.globalize_path(DIR + "hammer_squash.png"))
	_rot_ccw(_frame(up, 2, 1, 2, 0)).save_png(ProjectSettings.globalize_path(DIR + "hammer_settle.png"))
	_smear(up).save_png(ProjectSettings.globalize_path(DIR + "hammer_smear.png"))
	print("hammer frames written")
	quit()


func _rot_ccw(src: Image) -> Image:
	var w := src.get_width()
	var h := src.get_height()
	var o := Image.create(h, w, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			o.set_pixel(y, w - 1 - x, src.get_pixel(x, y))
	return o


## C = head shorter, G = head wider, L = handle longer, T = handle thinner (art pixels).
func _frame(up: Image, c: int, g: int, l: int, t: int) -> Image:
	var o := Image.create(48, 48 + PAD, false, Image.FORMAT_RGBA8)
	var cols: Array = [20, 21, 22, 23, 24, 25, 26, 27]
	if t == 2:
		cols = [20, 21, 22, 25, 26, 27]
	elif t == 1:
		cols = [20, 21, 22, 24, 25, 26, 27]
	var rows: Array = [15, 16]
	var n := 27 + l
	for y in n:
		rows.append(17 + mini(26, floori((y + 0.5) * 27.0 / n)))
	rows.append_array([44, 45, 46])
	var htop := PAD + 47 - rows.size()
	var x0 := 20 + t / 2
	for y in rows.size():
		for x in cols.size():
			_put(up, o, rows[y], cols[x], htop + y, x0 + x)
	var kh := 12 + g
	var kw := 24 - c
	for y in kh:
		for x in kw:
			_put(up, o, 3 + mini(11, floori((y + 0.5) * 12.0 / kh)), 12 + mini(23, floori((x + 0.5) * 24.0 / kw)), htop - kh + y, 12 + c / 2 + x)
	return o


func _put(src: Image, dst: Image, sy: int, sx: int, dy: int, dx: int) -> void:
	var p := src.get_pixel(sx, sy)
	if p.a > 0.0 and dx >= 0 and dy >= 0 and dx < dst.get_width() and dy < dst.get_height():
		dst.set_pixel(dx, dy, p)


func _smear(up: Image) -> Image:
	const STEP := [1.0, 0.62, 0.36, 0.16]
	var o := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var cx := 23.5
	var cy := 46.5
	var ox := 40
	var oy := 40
	var ang := PackedFloat32Array()
	ang.resize(64 * 64)
	ang.fill(-1.0)
	for a in range(45, 89, 3):
		var r := deg_to_rad(a)
		var cs := cos(r)
		var sn := sin(r)
		for y in 48:
			for x in 48:
				var p := up.get_pixel(x, y)
				if p.a == 0.0 or not (p.to_html(false) in HEAD):
					continue
				var dx := x - cx
				var dy := y - cy
				var rx := roundi(dx * cs + dy * sn + ox)
				var ry := roundi(-dx * sn + dy * cs + oy)
				if rx >= 0 and ry >= 0 and rx < 64 and ry < 64:
					ang[ry * 64 + rx] = maxf(ang[ry * 64 + rx], a)
	var r2 := deg_to_rad(67)
	for y in 48:
		for x in 48:
			var p := up.get_pixel(x, y)
			if p.a == 0.0 or p.to_html(false) in HEAD:
				continue
			var dx := x - cx
			var dy := y - cy
			var rx := roundi(dx * cos(r2) + dy * sin(r2) + ox)
			var ry := roundi(-dx * sin(r2) + dy * cos(r2) + oy)
			if rx >= 0 and ry >= 0 and rx < 64 and ry < 64:
				o.set_pixel(rx, ry, p)
	for y in 64:
		for x in 64:
			var a := ang[y * 64 + x]
			if a < 0.0:
				continue
			var edge := false
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var u: int = x + d.x
				var v: int = y + d.y
				if u < 0 or v < 0 or u >= 64 or v >= 64 or ang[v * 64 + u] < 0.0:
					edge = true
			var dist := Vector2(x - ox, y - oy).length()
			var col := Color.BLACK if edge else (Color("f6e6f6") if dist > 33.0 else (Color("cbbecb") if dist > 30.0 else Color("8f858f")))
			var al: float = STEP[0 if a >= 79.0 else (1 if a >= 67.0 else (2 if a >= 55.0 else 3))]
			o.set_pixel(x, y, Color(col, al))
	return o


## The upright hammer tilted BACK (head away from the button) about the end of the
## handle, nearest pixel from the destination so there are no holes.
func _back(up: Image) -> Image:
	const DEG := 15.0
	var o := Image.create(48, 52, false, Image.FORMAT_RGBA8)
	var px := 16.5
	var py := 47.5
	var cs := cos(deg_to_rad(DEG))
	var sn := sin(deg_to_rad(DEG))
	for y in 52:
		for x in 48:
			var rx := x + 0.5 - px
			var ry := y + 0.5 - py
			var sx := floori(rx * cs + ry * sn + 23.5 + 0.5)
			var sy := floori(-rx * sn + ry * cs + 46.5 + 0.5)
			if sx >= 0 and sy >= 0 and sx < 48 and sy < 48:
				var p := up.get_pixel(sx, sy)
				if p.a > 0.0:
					o.set_pixel(x, y, p)
	return o
