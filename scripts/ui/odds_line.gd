class_name OddsLine
extends Label
## Small, faint text under the forge button: how rare the totem on the anvil is
## ("one in 4,000"). It appears with each new totem or strike and fades after
## Cfg.ODDS_LINE_HOLD s, unless the totem is special (rarer than Cfg.ODDS_LINE_SPECIAL):
## then it stays, in gold. A free, permanent feature (not a relic).

const FAINT := 0.5

var _key := ""
var _shown := 0.0     # seconds since the totem last changed
var _odds_text := ""


func _init() -> void:
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_font_size_override("font_size", Ui.fs(15))
	modulate.a = 0.0


func _process(delta: float) -> void:
	var key := _totem_key()
	if key != _key:
		_key = key
		_shown = 0.0
		_refresh()
	_shown += delta
	# The odds can change without the totem changing (relics, Toaster, buying): follow them live.
	if Game.has_totem() and Game.one_in(Game.totem_odds()) != _odds_text:
		_refresh()
	if not Game.has_totem():
		modulate.a = 0.0
		return
	var special := Game.totem_odds() < Cfg.ODDS_LINE_SPECIAL
	var a := FAINT
	if not special and _shown > Cfg.ODDS_LINE_HOLD:
		a = FAINT * clampf(1.0 - (_shown - Cfg.ODDS_LINE_HOLD) / Cfg.ODDS_LINE_FADE, 0.0, 1.0)
	if Ui.bg_mode == NightSky.DAY:
		a *= 1.6   # the faint text needs more on a light sky
	modulate.a = a if not special else 0.85
	add_theme_color_override("font_color", Ui.on_sky(Cfg.GOLD, Cfg.DAY_GOLD) if special else Ui.on_sky(Cfg.MUTED, Cfg.DAY_TEXT))


func _refresh() -> void:
	if not Game.has_totem():
		text = ""
		return
	var p := Game.totem_odds()
	_odds_text = Game.one_in(p)
	if Game.anvil.any(func(q: Part) -> bool: return q != null and q.lost > 0):
		text = "One in ???"
		return
	text = "One in %s" % Game.one_in(p) if 1.0 / p >= 1.5 else "An everyday totem"


func _totem_key() -> String:
	var bits: Array[String] = []
	for p: Part in Game.anvil:
		bits.append("-" if p == null else "%d%d%d%d%d" % [p.shape, p.color, p.rarity, p.shape2, p.color2])
	return ",".join(bits)
