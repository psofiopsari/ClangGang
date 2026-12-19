class_name NightSky
extends SubViewport
## The screen background (user, 2026-12-19, picked from a mockup), drawn at art size
## (640 x 360, 1 art px = 3 screen px) into this viewport; the main screen shows it 3x and
## the pyramid slots look through to it (`NightSky.current.get_texture()`).
## Layers: the shader's dithered sky, stars (30% fewer than before) and shooting star
## (shaders/background.gdshader, its old clouds off), then the moon and the new clouds.

const ART := Vector2i(640, 360)
const CLOUDS := 7
const MOON_SIZE := 11          # art px across (about 32 screen px)
const MOON_PERIOD := 3600.0    # seconds to cross the screen once
const STAR_COUNT := 161.0      # was 230

static var current: NightSky

var mode := 0:
	set(v):
		mode = v
		if _mat != null:
			_mat.set_shader_parameter("mode", v)
		if _layer != null:
			_layer.visible = v == 0

var _mat: ShaderMaterial
var _layer: Layer


func _init() -> void:
	size = ART
	transparent_bg = false
	disable_3d = true
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	current = self


func _ready() -> void:
	var r := ColorRect.new()
	r.size = Vector2(ART)
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/background.gdshader")
	_mat.set_shader_parameter("size", Vector2(ART))
	_mat.set_shader_parameter("px", 1.0)
	_mat.set_shader_parameter("rect_size", Vector2(ART))
	_mat.set_shader_parameter("star_count", STAR_COUNT)
	_mat.set_shader_parameter("show_clouds", false)
	_mat.set_shader_parameter("mode", mode)
	r.material = _mat
	add_child(r)
	_layer = Layer.new()
	_layer.visible = mode == 0
	add_child(_layer)


## The moon and the clouds, in art pixels.
class Layer extends Node2D:
	const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
	var _clouds: Array[Dictionary] = []
	var _moon: Texture2D
	var _t := 0.0

	func _ready() -> void:
		_moon = _make_moon(MOON_SIZE)
		for i in CLOUDS:
			_clouds.append(_make_cloud(randf() * (ART.x + 200) - 100.0))
		_clouds.sort_custom(func(a, b): return a.v < b.v)

	static func _bay(i: int, j: int) -> float:
		return (BAYER[(j & 3) * 4 + (i & 3)] + 0.5) / 16.0

	func _make_cloud(x: float) -> Dictionary:
		var sz := randf()
		var w := 30.0 + sz * 130.0
		var h := 10.0 + sz * 28.0
		var puffs: Array[Vector3] = []
		for k in 3 + randi() % 5:
			var r := h * randf_range(0.35, 0.9)
			puffs.append(Vector3(r + randf() * maxf(1.0, w - 2.0 * r), h - r * 0.6 - randf() * h * 0.3, r))
		puffs.append(Vector3(w * 0.5, h * 0.9, h * 0.45))
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for p in puffs:
			lo = lo.min(Vector2(p.x - p.z, p.y - p.z / 1.15))
			hi = hi.max(Vector2(p.x + p.z, p.y + p.z / 1.15))
		var pad := 4
		var cw := int(ceil(hi.x - lo.x)) + pad * 2
		var ch := int(ceil(hi.y - lo.y)) + pad * 2
		var inside := func(i: float, j: float) -> float:
			var px := i + lo.x - pad
			var py := j + lo.y - pad
			var m := 0.0
			for p in puffs:
				m = maxf(m, 1.0 - Vector2(px - p.x, (py - p.y) * 1.15).length() / p.z)
			var band := (hi.y - lo.y) * 0.22
			var squash := (py - (hi.y - band)) / band
			return m - squash * 0.6 if squash > 0.0 else m
		var img := Image.create(cw, ch, false, Image.FORMAT_RGBA8)
		for j in ch:
			for i in cw:
				var m: float = inside.call(i + 0.5, j + 0.5)
				if m <= 0.0:
					continue
				var c := Color8(12, 10, 32, 235)
				if m > 0.45:
					c = Color8(8, 8, 24, 235)
				if inside.call(i + 0.5, j - 1.5) <= 0.0:
					c = Color8(42, 28, 82, 235)
				elif inside.call(i + 0.5, j - 3.5) <= 0.0 and _bay(i, j) < 0.5:
					c = Color8(30, 22, 60, 235)
				img.set_pixel(i, j, c)
		return {"tex": ImageTexture.create_from_image(img), "x": x,
			"y": float(roundi(10 + randf() * ART.y * 0.75)), "v": 0.6 + sz * 2.2}

	func _make_moon(s: int) -> Texture2D:
		var R := s / 2.0
		var G := R * 3.0
		var n := int(ceil(G * 2.0)) + 2
		var o := n / 2.0
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for j in n:
			for i in n:
				var dx := i + 0.5 - o
				var dy := j + 0.5 - o
				var r := Vector2(dx, dy).length()
				if r <= R:
					var c := Color8(244, 236, 210)
					if Vector2(dx - R * 0.35, dy + R * 0.2).length() < R * 0.28 or Vector2(dx + R * 0.3, dy - R * 0.35).length() < R * 0.18:
						c = Color8(214, 204, 182)
					if dx + dy > R * 0.9:
						c = Color8(220, 210, 186)
					img.set_pixel(i, j, c)
				elif r < G:
					var t := 1.0 - (r - R) / (G - R)
					var lvl := t * t * 0.55
					if lvl > _bay(i, j) * 0.6:
						img.set_pixel(i, j, Color8(180, 170, 230, roundi(40 + lvl * 90)))
		return ImageTexture.create_from_image(img)

	func _process(dt: float) -> void:
		_t += dt
		for c in _clouds:
			c.x += c.v * dt
			if c.x > ART.x + 10:
				var tex: Texture2D = c.tex
				var fresh := _make_cloud(-tex.get_width() - randf() * 80.0)
				c.merge(fresh, true)
				c.x = -(c.tex as Texture2D).get_width() - randf() * 80.0
		queue_redraw()

	func _draw() -> void:
		# The moon rises from the bottom left on a slow curve, then is gone for a while.
		var p := fmod(_t / MOON_PERIOD, 1.15)
		var mx := ART.x * (0.12 + 0.8 * p)
		var my := ART.y + 30.0 - ART.y * 0.85 * sin(minf(p, 1.0) * PI * 0.62) * 1.15
		draw_texture(_moon, (Vector2(mx, my) - _moon.get_size() / 2.0).round())
		for c in _clouds:
			draw_texture(c.tex, Vector2(roundf(c.x), c.y))
