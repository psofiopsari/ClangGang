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

var label: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	size = SCREEN
	var bg := ColorRect.new()
	bg.color = Color.BLACK if Ui.PLAIN_BLACK else Cfg.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.size = SCREEN
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var x0 := int(SCREEN.x / 2.0 - VISIBLE_CENTER * SCALE)   # centres the visible shapes, not the padded sheets
	for s in SHAPES:
		_add_shape(s[0], x0 + s[1] * SCALE)
	_add_title()
	_add_start()


func _add_title() -> void:
	var t := TextFx.new()
	t.text = TITLE
	t.mode = TextFx.Mode.WAVE
	t.font_override = load(FONT)
	t.font_size = TEXT_SIZE
	t.color = COL_TITLE
	t.align = HORIZONTAL_ALIGNMENT_CENTER
	t.wave_height = WAVE_HEIGHT
	t.wave_step = WAVE_STEP
	t.wave_period = WAVE_PERIOD
	t.wave_lag = WAVE_LAG
	t.size = Vector2(800, TEXT_SIZE)
	t.position = Vector2((SCREEN.x - 800) / 2.0, TITLE_Y)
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
	add_child(sp)
	sp.play("default")


func _add_start() -> void:
	label = Label.new()
	label.text = "Start Game"
	label.add_theme_font_override("font", load(FONT))
	label.add_theme_font_size_override("font_size", TEXT_SIZE)
	label.add_theme_color_override("font_color", COL_NORMAL)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size = Vector2(600, 80)
	label.position = Vector2((SCREEN.x - 600) / 2.0, FLOOR_Y + 110)
	label.mouse_filter = Control.MOUSE_FILTER_STOP
	label.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	label.mouse_entered.connect(func() -> void: label.add_theme_color_override("font_color", COL_HOVER))
	label.mouse_exited.connect(func() -> void: label.add_theme_color_override("font_color", COL_NORMAL))
	label.gui_input.connect(_on_label_input)
	add_child(label)


func _on_label_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		get_tree().change_scene_to_file(START_SCENE)
