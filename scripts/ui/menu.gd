extends Control
## Main menu (Handoff 2, 8e; the user's script, adapted): the game name waving, four animated
## shapes centred on the screen, and "Start Game" as plain clickable text.
## Scene: res://scenes/menu.tscn (the project's main scene). Art: res://art/menu/.

const FONT := "res://fonts/monogram/monogram-extended.ttf"
const START_SCENE := "res://scenes/main.tscn"
const SCALE := 3                      # 1 art px = 3 screen px
const SCREEN := Vector2(1920, 1080)
const TITLE := "Clang Gang"           # placeholder name
const COL_TITLE := Color("f4e8c8")
const TITLE_Y := 200                  # top of the title text (screen px)
const COL_NORMAL := Color("c8c4e6")
const COL_HOVER := Color("ffd84a")    # gold on hover
const TEXT_SIZE := 64                 # multiples of 16
const LINE_H := 72.0                  # from one menu word to the next (five fit above the name)
const MENU_H := 60.0                  # the same on the main list, which has six
const FLOOR_Y := 540                  # shapes' ground line: the horizontal centre of the screen
# x offset of each shape inside the strip (art px) and its sheet name; strip is 185 art px wide
const SHAPES := [["circle", 0], ["star", 42], ["square", 84], ["triangle", 121]]
# extra height (art px) a shape hovers above the floor: the star floats half a shape above it
const LIFT := {"star": 15}
const VISIBLE_CENTER := 88.5          # art px: middle of the four shapes' visible pixels
# The title's wave (its own numbers; the shop title has others): whole 3 px steps, up to
# 6 px up and down, one loop every 2 s, each letter 0.6 rad behind the one before.
const WAVE_HEIGHT := 6.0
const WAVE_STEP := 3.0
const WAVE_PERIOD := 2.0
const WAVE_LAG := 0.6
const TITLE_SIZE := 128               # (user, 2026-12-19) twice the old 64
const ANIM_SPEED := 0.85              # (user, 2026-12-20) the shapes play 15% slower (was 30%)
const FASTER := {"circle": 1.25, "triangle": 1.25}   # (user, 2026-12-23) these two play 25% faster than the others
const MENU_SKY := true                 # (user, 2026-12-20) the night sky behind the menu; false = purple + drifting shapes

var label: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	size = SCREEN
	ThemeDB.fallback_font = Ui.pixel_font()
	Game.end_demo()
	Game.in_menu = true   # the run's clock waits
	if not _by_script():
		Profiles.begin()   # opens the last profile and its run
	if MENU_SKY:
		var sky := NightSky.new()
		add_child(sky)
		var view := TextureRect.new()
		view.texture = sky.get_texture()
		view.size = SCREEN
		view.stretch_mode = TextureRect.STRETCH_SCALE
		view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(view)
	else:
		var bg := ColorRect.new()
		bg.color = Ui.PANEL_FILL   # (user, 2026-12-19) the panels' purple behind the drifting shapes
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.size = SCREEN
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bg)
		add_child(Drift.new())
	var x0 := int(SCREEN.x / 2.0 - VISIBLE_CENTER * SCALE)   # centres the visible shapes, not the padded sheets
	for s in SHAPES:
		_add_shape(s[0], x0 + s[1] * SCALE)
	_add_title()
	_add_items()
	_profiles = ProfileScreen.new()
	_profiles.done.connect(func() -> void:
		_add_items()
		_show_menu(true))
	add_child(_profiles)
	_lost = FoundScreen.new()
	_hall = HallScreen.new()
	var th := Theme.new()
	th.default_font = Ui.pixel_font()
	Ui.style_tips(th)
	for page: Control in [_lost, _hall]:
		page.theme = th
		page.visibility_changed.connect(func() -> void:
			if not page.visible:
				_show_settings(false)
				_show_menu(true))
		add_child(page)
	if Profiles.current > 0 and Profiles.name_of(Profiles.current) == "":
		_show_menu(false)
		_profiles.ask_first()
	Music.start("menu")


var _profiles: ProfileScreen
var _lost: FoundScreen
var _hall: HallScreen

## Started by a test or tool script: never open the player's saves.
func _by_script() -> bool:
	return get_tree().get_script() != null and Profiles.root == "user://"


## The title, shapes and words; hidden while the profile screen is up (the sky stays).
func _show_menu(on: bool) -> void:
	for c in get_children():
		if c is AnimatedSprite2D or c is MenuTitle or c is TextFx:
			c.visible = on
	if not on:
		for l: Label in _menu_items + _settings_items:
			l.visible = false


## The words under the shapes, written again when the profile changes.
func _add_items() -> void:
	for l: Label in _menu_items + _settings_items:
		l.queue_free()
	_menu_items = []
	_settings_items = []
	_add_start()
	_add_settings()
	if _profiles != null:
		move_child(_profiles, -1)
	if _lost != null:
		move_child(_lost, -1)
		move_child(_hall, -1)


func _add_title() -> void:
	if ResourceLoader.exists(MenuTitle.ART):
		var art := MenuTitle.new()   # (user art, 2026-12-23)
		art.position = Vector2(roundf((SCREEN.x - art.size.x) / 2.0) - 4, TITLE_Y - 69)   # centred by its visible pixels
		add_child(art)
		return
	var t := TextFx.new()
	t.text = TITLE
	t.mode = TextFx.Mode.WAVE
	t.font_override = load(FONT)
	t.font_size = TITLE_SIZE
	t.color = COL_TITLE
	t.align = HORIZONTAL_ALIGNMENT_CENTER
	t.wave_height = WAVE_HEIGHT
	t.wave_step = WAVE_STEP
	t.wave_period = WAVE_PERIOD
	t.wave_lag = WAVE_LAG
	t.size = Vector2(1600, TITLE_SIZE)
	t.position = Vector2((SCREEN.x - 1600) / 2.0, TITLE_Y - TITLE_SIZE / 2.0)
	add_child(t)


func _add_shape(id: String, x: int) -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/menu/menu_anims.json"))[id]
	var sheet: Texture2D = load("res://art/menu/menu_%s.png" % id)
	var fw: int = meta["frame_w"]
	var fh: int = meta["frame_h"]
	var rest_bottom: int = meta["rest_bottom"]   # lowest visible row of the resting pose
	var frames := SpriteFrames.new()
	frames.set_animation_speed("default", 1000.0)       # durations below are in ms
	frames.set_animation_loop("default", true)
	var i := 0
	for ms in meta["durations_ms"]:
		var at := AtlasTexture.new()
		at.atlas = sheet
		at.region = Rect2(i * fw, 0, fw, fh)
		frames.add_frame("default", at, float(ms))
		i += 1
	var sp := AnimatedSprite2D.new()
	sp.sprite_frames = frames
	sp.centered = false
	sp.scale = Vector2(SCALE, SCALE)
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.position = Vector2(x, FLOOR_Y - (rest_bottom + int(LIFT.get(id, 0))) * SCALE)   # bottoms line up on one floor
	sp.speed_scale = ANIM_SPEED * float(FASTER.get(id, 1.0))
	add_child(sp)
	sp.play("default")


func _add_start() -> void:
	label = Label.new()
	label.text = "Continue" if _run_going() else "Start Game"
	label.add_theme_font_override("font", load(FONT))
	label.add_theme_font_size_override("font_size", TEXT_SIZE)
	label.add_theme_color_override("font_color", COL_NORMAL)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size = Vector2(600, LINE_H)
	label.position = Vector2((SCREEN.x - 600) / 2.0, FLOOR_Y + 100)
	label.mouse_filter = Control.MOUSE_FILTER_STOP
	label.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	label.mouse_entered.connect(func() -> void: label.add_theme_color_override("font_color", COL_HOVER))
	label.mouse_exited.connect(func() -> void: label.add_theme_color_override("font_color", COL_NORMAL))
	label.gui_input.connect(_on_label_input)
	add_child(label)


func _on_label_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		Game.in_menu = false
		get_tree().change_scene_to_file(START_SCENE)


## A run is under way (Esc from the game): the menu offers Continue and New Game.
func _run_going() -> bool:
	return Game.forges > 0 and not Game.is_won and not Game.lost


# --- Settings (user, 2026-12-20): plain text under Start Game. Click a line to change it. ---
var _menu_items: Array[Label] = []
var _settings_items: Array[Label] = []


func _text_button(text: String, y: float, on_click: Callable) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", load(FONT))
	l.add_theme_font_size_override("font_size", TEXT_SIZE)
	l.add_theme_color_override("font_color", COL_NORMAL)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(900, LINE_H)
	l.position = Vector2((SCREEN.x - 900) / 2.0, y)
	l.mouse_filter = Control.MOUSE_FILTER_STOP
	l.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	l.mouse_entered.connect(func() -> void: l.add_theme_color_override("font_color", COL_HOVER))
	l.mouse_exited.connect(func() -> void: l.add_theme_color_override("font_color", COL_NORMAL))
	l.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			on_click.call())
	add_child(l)
	return l


func _add_settings() -> void:
	Settings.load_once()
	_menu_items = [label]
	var y0 := FLOOR_Y + 100.0 + MENU_H
	if _run_going():
		_menu_items.append(_text_button("New Game", y0, func() -> void:
			Game.new_run()
			Game.in_menu = false
			get_tree().change_scene_to_file(START_SCENE)))
		y0 += MENU_H
	_menu_items.append(_text_button("Lost and Found", y0, func() -> void:
		_show_menu(false)
		_lost.open()))
	y0 += MENU_H
	_menu_items.append(_text_button("Hall of Fame", y0, func() -> void:
		_show_menu(false)
		_hall.open()))
	y0 += MENU_H
	_menu_items.append(_text_button("Settings", y0, func() -> void: _show_settings(true)))
	y0 += MENU_H
	# (user, 2026-12-27) Closes the game; the run is saved and waits.
	_menu_items.append(_text_button("Exit Game", y0, func() -> void:
		Game.save_progress()
		get_tree().quit()))
	if Profiles.current > 0:
		# Who is playing, small at the bottom: click to switch.
		var who := _text_button(Profiles.name_of(Profiles.current), SCREEN.y - 76.0, func() -> void:
			_show_menu(false)
			_profiles.open())
		who.add_theme_font_size_override("font_size", 32)
		who.size = Vector2(400, 40)
		who.position.x = (SCREEN.x - 400) / 2.0
		_menu_items.append(who)
	var y := FLOOR_Y + 20.0
	var fx := _text_button("", y, func() -> void: pass)
	var sp := _text_button("", y + LINE_H, func() -> void: pass)
	var back := _text_button("Back", y + LINE_H * 6, func() -> void: _show_settings(false))
	fx.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			Settings.effect = ((int(Settings.effect) + 1) % Settings.EFFECT_NAMES.size()) as Settings.Effect
			Settings.save()
			_settings_text())
	sp.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			Settings.speed = (Settings.speed + 1) % Settings.SPEED_NAMES.size()
			Settings.save()
			_settings_text())
	var ha := _text_button("", y + LINE_H * 2, func() -> void:
		Settings.hammer = (Settings.hammer + 1) % Settings.HAMMERS.size()
		Settings.save()
		_settings_text())
	var mu := _text_button("", y + LINE_H * 3, func() -> void:
		Settings.music = (Settings.music + 1) % Cfg.VOLUME_DB.size()
		Settings.apply_volume()
		Settings.save()
		_settings_text())
	var se := _text_button("", y + LINE_H * 4, func() -> void:
		Settings.sfx = (Settings.sfx + 1) % Cfg.VOLUME_DB.size()
		Settings.apply_volume()
		Settings.save()
		_settings_text())
	# The playable tutorial again; the run waits (user, 2026-12-30).
	var tut := _text_button("Play the tutorial", y + LINE_H * 5, func() -> void:
		Game.start_demo()
		Game.in_menu = false
		get_tree().change_scene_to_file(START_SCENE))
	_settings_items = [fx, sp, ha, mu, se, tut, back]
	_settings_text()
	_show_settings(false)


func _settings_text() -> void:
	_settings_items[0].text = "Roll effect: %s" % Settings.EFFECT_NAMES[int(Settings.effect)]
	_settings_items[1].text = "Roll speed: %s" % Settings.SPEED_NAMES[Settings.speed]
	_settings_items[2].text = "Hammer: %s" % Settings.HAMMERS[Settings.hammer][0]
	_settings_items[3].text = "Music: %s" % Cfg.VOLUME_NAMES[Settings.music]
	_settings_items[4].text = "Sound effects: %s" % Cfg.VOLUME_NAMES[Settings.sfx]


func _show_settings(on: bool) -> void:
	for l in _menu_items:
		l.visible = not on
	for l in _settings_items:
		l.visible = on


## The menu's background (user, 2026-12-19, picked from a mockup): the four shapes' 32 px
## silhouettes in the border pink, faint, drifting and turning freely. Smooth rotation: each
## silhouette is smoothed at 8x once, then drawn at 1/8 with mipmaps, so no jagged edges.
class Drift extends Node2D:
	const COUNT := 45
	const OPACITY := 0.10
	const SPEED := 15.0      # screen px per second (each shape 0.6x to 1.4x)
	const SPIN := 1.5        # each shape turns 0.4 to 1.2 rad/s times this
	const COLOR := Color("c28bb2")
	const UP := 8
	const MARGIN := 40.0
	var _tex: Array[Texture2D] = []
	var _items: Array[Dictionary] = []

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		for id in ["circle", "square", "triangle", "star"]:
			_tex.append(_smooth(id))
		for i in COUNT:
			var a := randf() * TAU
			_items.append({"k": randi() % 4, "p": Vector2(randf() * SCREEN.x, randf() * SCREEN.y),
				"d": Vector2.from_angle(a), "v": randf_range(0.6, 1.4), "t": randf() * 9.0,
				"w": randf_range(0.4, 1.0), "r": randf() * TAU,
				"vr": (1.0 if randf() < 0.5 else -1.0) * randf_range(0.4, 1.2)})

	func _smooth(id: String) -> Texture2D:
		var src := Image.load_from_file(ProjectSettings.globalize_path("res://art/shapes/%s.png" % id))
		src.convert(Image.FORMAT_RGBA8)
		var img := Image.create(src.get_width() + 2, src.get_height() + 2, false, Image.FORMAT_RGBA8)
		img.blit_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i.ONE)   # 1 px clear border
		img.resize((src.get_width() + 2) * UP, (src.get_height() + 2) * UP, Image.INTERPOLATE_CUBIC)
		for y in img.get_height():
			for x in img.get_width():
				var a := img.get_pixel(x, y).a
				img.set_pixel(x, y, Color(COLOR, clampf((a - 0.42) * 6.0, 0.0, 1.0)))
		img.generate_mipmaps()
		return ImageTexture.create_from_image(img)

	func _process(dt: float) -> void:
		for s in _items:
			var turn := randf_range(-0.3, 0.3) * dt
			s.d = (s.d as Vector2).rotated(turn)
			s.p += s.d * SPEED * s.v * dt
			s.t += dt
			s.r += s.vr * SPIN * dt
			var p: Vector2 = s.p
			if p.x < -MARGIN: p.x = SCREEN.x + MARGIN
			elif p.x > SCREEN.x + MARGIN: p.x = -MARGIN
			if p.y < -MARGIN: p.y = SCREEN.y + MARGIN
			elif p.y > SCREEN.y + MARGIN: p.y = -MARGIN
			s.p = p
		queue_redraw()

	func _draw() -> void:
		for s in _items:
			var tex := _tex[s.k]
			var alpha := OPACITY * (0.65 + 0.35 * sin(s.t * s.w))
			draw_set_transform(s.p, s.r, Vector2.ONE / UP)
			draw_texture(tex, -tex.get_size() / 2.0, Color(1, 1, 1, alpha))
		draw_set_transform(Vector2.ZERO)


## Esc: out of the settings, else back into the run that is waiting.
func _unhandled_key_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).keycode == KEY_ESCAPE):
		return
	if _profiles != null and _profiles.back():
		return
	if not _settings_items.is_empty() and _settings_items[0].visible:
		_show_settings(false)
	elif _run_going():
		Game.in_menu = false
		get_tree().change_scene_to_file(START_SCENE)
