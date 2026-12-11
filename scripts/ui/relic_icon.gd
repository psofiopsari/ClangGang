class_name RelicIcon
extends Control
## A small square relic badge (initials on a coloured tile), tooltip = name and rule.

var id: StringName


func _init(relic_id: StringName, px := 56) -> void:
	id = relic_id
	custom_minimum_size = Vector2(px, px)
	size = custom_minimum_size
	tooltip_text = " "


func _get_tooltip(_at: Vector2) -> String:
	return "%s\n%s" % [Cfg.relic(id).name, Cfg.relic_text(id)]


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var hue := float(Cfg.RELICS.find(Cfg.relic(id))) / Cfg.RELICS.size()
	var col := Color.from_hsv(hue, 0.45, 0.55)
	draw_rect(r, col.darkened(0.55))
	PartDraw._frame(self, r, col, 2)
	var words: PackedStringArray = String(Cfg.relic(id).name).split(" ")
	var ini := ""
	for w in words:
		ini += w.substr(0, 1)
	var font := get_theme_default_font()
	var fs := int(size.y * 0.42)
	var w := font.get_string_size(ini, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, Vector2((size.x - w) * 0.5, size.y * 0.5 + fs * 0.35), ini, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)


func _make_custom_tooltip(_for_text: String) -> Object:
	return TooltipCard.build(TooltipCard.relic_spec(id))
