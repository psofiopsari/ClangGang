class_name OddsLine
extends Label
## Small, faint text under the forge button: how rare the weapon on the anvil is
## ("one in 4,000"). It appears with each new weapon or strike and fades after
## Cfg.ODDS_LINE_HOLD s, unless the weapon is special (rarer than Cfg.ODDS_LINE_SPECIAL):
## then it stays, in gold. A free, permanent feature (not a relic).

const FAINT := 0.5

var _key := ""
var _shown := 0.0     # seconds since the weapon last changed


func _init() -> void:
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_font_size_override("font_size", Ui.fs(15))
	modulate.a = 0.0


func _process(delta: float) -> void:
	var key := _weapon_key()
	if key != _key:
		_key = key
		_shown = 0.0
		_refresh()
	_shown += delta
	if not Game.has_weapon():
		modulate.a = 0.0
		return
	var special := Game.weapon_odds() < Cfg.ODDS_LINE_SPECIAL
	var a := FAINT
	if not special and _shown > Cfg.ODDS_LINE_HOLD:
		a = FAINT * clampf(1.0 - (_shown - Cfg.ODDS_LINE_HOLD) / Cfg.ODDS_LINE_FADE, 0.0, 1.0)
	modulate.a = a if not special else 0.85


func _refresh() -> void:
	if not Game.has_weapon():
		text = ""
		return
	var p := Game.weapon_odds()
	text = "One in %s" % Game.one_in(p) if 1.0 / p >= 1.5 else "An everyday weapon"
	var special := p < Cfg.ODDS_LINE_SPECIAL
	add_theme_color_override("font_color", Cfg.GOLD if special else Cfg.MUTED)


func _weapon_key() -> String:
	var bits: Array[String] = []
	for p: Part in Game.anvil:
		bits.append("-" if p == null else "%d%d%d%d%d" % [p.shape, p.color, p.rarity, p.shape2, p.color2])
	return ",".join(bits)
