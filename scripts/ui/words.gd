class_name Words
## Colours the game's words in any text: rarity words (common .. mythic, with an
## optional "+") in their rarity colour, part colours (red, blue, green, yellow) in
## their colour, and "rainbow" letter by letter. Returns BBCode for a RichTextLabel.

const COMMON_TEXT := Color("b8b8c4")
const RAINBOW := [Color("ff5a5a"), Color("ffb347"), Color("f2e14a"), Color("5ee07a"), Color("4ab8ff"), Color("b07cff")]

static var _re: RegEx


static func colorize(text: String) -> String:
	if _re == null:
		var words: Array[String] = []
		words.append_array(Cfg.RARITY_NAMES)
		words.append_array(Cfg.COLOR_NAMES)
		_re = RegEx.create_from_string("(?i)\\b(" + "|".join(words) + ")\\b(\\+)?")
	var out := ""
	var at := 0
	for m in _re.search_all(text):
		out += _escape(text.substr(at, m.get_start() - at))
		out += _paint(m.get_string())
		at = m.get_end()
	return out + _escape(text.substr(at))


static func _paint(word: String) -> String:
	var key := word.trim_suffix("+").to_lower()
	if key == "rainbow":
		var s := ""
		for i in word.length():
			s += "[color=#%s]%s[/color]" % [RAINBOW[i % RAINBOW.size()].to_html(false), word[i]]
		return s
	var r := Cfg.RARITY_NAMES.find(key)
	var c: Color
	if r >= 0:
		c = Cfg.RARITY_COLORS[r] if r > 0 else COMMON_TEXT
	else:
		c = Cfg.PART_COLORS[Cfg.COLOR_NAMES.find(key)]
	return "[color=#%s]%s[/color]" % [c.to_html(false), word]


static func _escape(t: String) -> String:
	return t.replace("[", "[lb]")


## A RichTextLabel showing coloured text: font size, base colour, optional wrap width.
static func label(text: String, fs: int, col: Color, width := 0.0, center := false) -> RichTextLabel:
	var l := RichTextLabel.new()
	l.bbcode_enabled = true
	l.fit_content = true
	l.scroll_active = false
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("normal_font_size", Ui.fs(fs))
	l.add_theme_color_override("default_color", col)
	if width > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(width, 0)
	else:
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.text = colorize(text)
	return l
