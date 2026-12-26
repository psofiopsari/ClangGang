class_name DebugPanel
extends PanelContainer
## F1. Forge a chosen totem, add gold, give relics, open the shop, start a run by number,
## see every slot's chance and look at random parts.

var _pick: Array = []        # per position: [shape, colour, rarity, shape2, colour2] OptionButtons
var _seed: LineEdit
var _odds: Label
var _rolls: GridContainer
var _view_rng := RandomNumberGenerator.new()


func _init() -> void:
	visible = false
	position = Vector2(1180, 40)
	custom_minimum_size = Vector2(720, 0)
	add_theme_stylebox_override("panel", Main.box(Color(0.05, 0.05, 0.07, 0.97), Color("6a6a80"), 2, 16))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	add_child(v)
	v.add_child(Main.label("Debug (F1)", 26, Cfg.GOLD))

	var row := HBoxContainer.new()
	row.add_child(_btn("+100 gold", func() -> void: Game.add_gold(100)))
	row.add_child(_btn("Open shop", func() -> void:
		if not Game.shop_is_open and not Game.is_won:
			Game.open_shop()))
	row.add_child(_btn("Clear stage", func() -> void:
		if not Game.stage_done and not Game.is_won:
			Game.debug_clear_stage()))
	row.add_child(_btn("Test the chances", _sample_check))
	v.add_child(row)

	var srow := HBoxContainer.new()
	srow.add_child(Main.label("Run number", 18, Cfg.TEXT))
	_seed = LineEdit.new()
	_seed.custom_minimum_size = Vector2(160, 0)
	srow.add_child(_seed)
	srow.add_child(_btn("New run with this number", func() -> void:
		Game.new_run(maxi(0, int(_seed.text)))))
	v.add_child(srow)

	var relrow := HBoxContainer.new()
	relrow.add_child(Main.label("Relic", 18, Cfg.TEXT))
	var names: Array = []
	for r in Cfg.RELICS:
		names.append(r.name)
	var relic_pick := _opt(names, 0)
	relrow.add_child(relic_pick)
	relrow.add_child(_btn("Give it", func() -> void:
		Found.paused = true   # gifts from here don't count as found
		Game.gain_relic(Cfg.RELICS[relic_pick.selected].id)
		Found.paused = false))
	relrow.add_child(_btn("Give all", func() -> void:
		Found.paused = true
		for r in Cfg.RELICS:
			Game.gain_relic(r.id)
		Found.paused = false))
	v.add_child(relrow)

	# Potions go to the first free bench slot (nothing happens when the bench is full).
	var potrow := HBoxContainer.new()
	potrow.add_child(Main.label("Potion", 18, Cfg.TEXT))
	var pnames: Array = []
	for p in Cfg.POTIONS:
		pnames.append(p.name)
	var potion_pick := _opt(pnames, 0)
	potrow.add_child(potion_pick)
	potrow.add_child(_btn("Give it", func() -> void:
		Found.paused = true
		Game._give_potion(Cfg.POTIONS[potion_pick.selected].id)
		Found.paused = false
		Game.changed.emit()))
	potrow.add_child(_btn("+1 bench slot", func() -> void:
		Found.paused = true
		Game.gain_relic(&"deep_bench")
		Found.paused = false))
	v.add_child(potrow)

	v.add_child(Main.label("Forge a chosen totem (top, middle, bottom)", 18, Cfg.TEXT))
	for i in 3:
		var h := HBoxContainer.new()
		h.add_child(Main.label(Cfg.POS_NAMES[i], 16, Cfg.MUTED))
		var opts := [
			_opt(Cfg.SHAPE_NAMES, 0), _opt(Cfg.COLOR_NAMES, 0), _opt(Cfg.RARITY_NAMES, 0),
			_opt(["(single)"] + Array(Cfg.SHAPE_NAMES), 0), _opt(Cfg.COLOR_NAMES, 0)]
		for o in opts:
			h.add_child(o)
		_pick.append(opts)
		v.add_child(h)
	var frow := HBoxContainer.new()
	frow.add_child(_btn("Forge this", func() -> void: _force(_picked())))
	frow.add_child(_btn("3 legendary", func() -> void:
		_force([Part.make(0, 0, 4), Part.make(1, 1, 4), Part.make(2, 2, 4)])))
	frow.add_child(_btn("Mythic", func() -> void:
		_force([Part.make(3, 0, 5), Part.make(1, 1, 2), Part.make(2, 2, 0)])))
	frow.add_child(_btn("Rainbow + star", func() -> void:
		_force([Part.make(0, 4, 0), Part.make(3, 1, 0), Part.make(1, 2, 0)])))
	frow.add_child(_btn("Double top", func() -> void:
		_force([Part.make(0, 0, 0, 2, 1), Part.make(1, 1, 0), Part.make(2, 2, 0)])))
	v.add_child(frow)

	v.add_child(Main.label("Chance each forge, per slot (before strikes)", 18, Cfg.TEXT))
	_odds = Main.label("", 16, Cfg.MUTED)
	v.add_child(_odds)

	var rrow := HBoxContainer.new()
	rrow.add_child(Main.label("Random parts", 18, Cfg.TEXT))
	rrow.add_child(_btn("Show 30 parts", _roll_view))
	v.add_child(rrow)
	_rolls = GridContainer.new()
	_rolls.columns = 10
	v.add_child(_rolls)

	Game.odds_changed.connect(_refresh_odds)
	_refresh_odds()
	_view_rng.randomize()


func toggle() -> void:
	visible = not visible
	if visible:
		_seed.text = str(Game.seed_value)
		_refresh_odds()
		if _rolls.get_child_count() == 0:
			_roll_view()


func _btn(t: String, f: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(f)
	return b


func _opt(items: Array, sel: int) -> OptionButton:
	var o := OptionButton.new()
	o.focus_mode = Control.FOCUS_NONE
	for it in items:
		o.add_item(str(it))
	o.select(sel)
	return o


func _picked() -> Array:
	var w: Array = []
	for opts in _pick:
		var s2: int = opts[3].selected - 1
		w.append(Part.make(opts[0].selected, opts[1].selected, opts[2].selected, s2, opts[4].selected))
	return w


func _force(w: Array) -> void:
	Game.cooldown_left = 0.0
	if Game.shop_is_open:
		Game.close_shop()
	Game.since_shop = 0 if Game.shop_waiting() else Game.since_shop   # a forced forge skips the shop
	Game.forge(w)


func _refresh_odds() -> void:
	if _odds == null or Game.shelf.is_empty():
		return
	var lines: Array[String] = []
	for i in Game.shelf.size():
		var s: Dictionary = Game.shelf[i]
		lines.append("%d. %s: %s (%s)" % [i + 1, s.text, Odds.pct(s.odds), Game.odds_text(s.odds)])
	_odds.text = "\n".join(lines)


## Cross-check: forge 60,000 totems and count (takes a few seconds), next to the worked-out chance.
func _sample_check() -> void:
	var conds: Array = []
	for s in Game.shelf:
		conds.append(s.def.conds)
	var mc := Odds.sample(conds, Game.mods(), Cfg.ODDS_SAMPLES)
	var lines: Array[String] = []
	for i in Game.shelf.size():
		var s: Dictionary = Game.shelf[i]
		lines.append("%d. %s: worked out %s, tested %s" % [i + 1, s.text, Odds.pct(s.odds), Odds.pct(mc[i])])
	_odds.text = "\n".join(lines)


func _roll_view() -> void:
	for c in _rolls.get_children():
		c.queue_free()
	for i in 30:
		_rolls.add_child(PartTile.new("shop", i, 64, Roller.roll_part(_view_rng, Game.mods())))
