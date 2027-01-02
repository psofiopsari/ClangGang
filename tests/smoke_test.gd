extends SceneTree
## Game flow check for steps 2-7. Run headless:
##   Godot --headless --path . -s res://tests/smoke_test.gd
## With a window and `-- --shot=C:/abs/path.png` it also saves a screenshot.

var _ok := true
var G


func _initialize() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	G = root.get_node("Game")
	G.odds_in_background = false
	G.save_records = false
	Hall.enabled = false
	Hall.reset()
	var t0 := Time.get_ticks_msec()
	G.new_run(7)
	G.set_shelf(ShelfData.default_shelf())
	print("odds at startup took %d ms" % (Time.get_ticks_msec() - t0))
	_check("3 legendary+ = 1.5%% cubed (%s)" % G.odds_text(G.shelf[0].odds), absf(G.shelf[0].odds - pow(0.015, 3)) < 1e-12)
	var conds: Array = []
	for s in G.shelf:
		conds.append(s.def.conds)
	var mc := Odds.sample(conds, G.mods(), 20000)
	for i in [4, 5, 6, 7]:
		_check("exact vs sampled, slot %d: %.4f vs %.4f" % [i + 1, G.shelf[i].odds, mc[i]], absf(G.shelf[i].odds - mc[i]) < 0.015)
	G.gain_relic(&"lucky_anvil")
	var mc2 := Odds.sample(conds, G.mods(), 20000)
	_check("lucky anvil exact vs sampled, slot 7: %.4f vs %.4f" % [G.shelf[6].odds, mc2[6]], absf(G.shelf[6].odds - mc2[6]) < 0.015)
	_run()
	var shot := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot = a.substr(7)
	if shot != "":
		await _stage_screenshot(shot)
	print("SMOKE TEST ", "PASSED" if _ok else "FAILED")
	quit(0 if _ok else 1)


func _check(name: String, cond: bool) -> void:
	print(("  ok   " if cond else "  FAIL ") + name)
	_ok = _ok and cond


var _limit_on := false   # tests outside the forge-limit check never run out of forges


func _forge(w: Array = []) -> bool:
	G.cooldown_left = 0.0
	if not _limit_on and G.forges_left() <= 0:
		G.carry += 1000
	return G.forge(w)


## The shop waits behind the forge button: goes in when it is due. True while in it.
func _shop_due() -> bool:
	if G.shop_waiting():
		G.open_shop()
	return G.shop_is_open


func _run() -> void:
	_stages()
	G.new_run(42)
	G.set_shelf(ShelfData.default_shelf())
	print("odds: ")
	for s in G.shelf:
		print("    ", s.text, ": ", G.odds_text(s.odds))
	# Step 2: forge, cooldown, auto-sell
	_check("start gold", G.gold == Cfg.START_GOLD)
	_check("forging is free", Cfg.FORGE_COST == 0 and G.forge() and G.anvil.size() == 3 and G.forges == 1 and G.gold == Cfg.START_GOLD)
	_check("a new totem has %d free strikes" % Cfg.FREE_CHARGES, G.charges == Cfg.FREE_CHARGES and G.strikes_given == Cfg.FREE_CHARGES)
	_check("cooldown blocks forging", not G.forge())
	var price: int = G.totem_price()
	_check("forging again sells and pays", _forge() and G.gold == Cfg.START_GOLD - 2 * Cfg.FORGE_COST + price)
	_check("timer started", G.timing)
	G.gold = 0
	var p2: int = G.totem_price()
	_forge()
	_check("at $0 the forge still works (%d)" % G.gold, G.gold == p2)
	# Chances
	_check("pct 2 decimals", Odds.pct(0.123456) == "12.35%")
	_check("pct tiny keeps digits: %s" % Odds.pct(0.000001), Odds.pct(0.000001) == "0.0001%")
	var total := 0.0
	for o in Odds.part_outcomes(G.mods()):
		total += Odds.part_chance(o[0], G.mods())
	_check("every part's chance adds up to 100%% (%.6f)" % total, absf(total - 1.0) < 1e-9)
	print("    ", Odds.chance_text(Part.make(0, 0, 0), G.mods()))
	_chance_rules()
	# Step 3: strikes
	_check("a fresh totem is a straight forge", G.is_straight())
	G.gold = 10
	_check("free strike 1", G.strike(0) and G.charges == 1 and G.gold == 10)
	_check("a struck totem is not a straight forge, but still pristine", not G.is_straight() and G.is_pristine())
	_check("free strike 2", G.strike(1) and G.charges == 0)
	_check("gold strike", G.strike(2) and G.gold == 10 - Cfg.strike_price(0))
	G.gold = 1
	_check("denied without gold", not G.strike(0) and G.gold == 1)
	G._process(Cfg.CHARGE_REFILL + 0.01)
	_check("no refill timer: waiting gives nothing", G.charges == 0)
	G.gold = 100
	var sw0: Part = G.anvil[0]
	var sw2: Part = G.anvil[2]
	_check("swap two parts of the totem for 1 strike", G.anvil_swap(0, 2) and G.anvil[0] == sw2 and G.anvil[2] == sw0 and G.gold == 100 - Cfg.strike_price(1))
	G.gold = 1
	_forge()
	_check("a new forge gives fresh free strikes and resets the price", G.charges == Cfg.FREE_CHARGES and G.paid_strikes == 0)
	_strikes_and_bin()
	# Step 4: shelf
	var S := Cfg.Shape
	var C := Cfg.Col
	_forge([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.SQUARE, C.RED, 0), Part.make(S.SQUARE, C.BLUE, 0)])
	_check("circle-on-top slot fits", G.slot_fits(7) and G.fitting.has(7) and G.fitting.has(5))
	_check("non-matching slot doesn't", not G.slot_fits(0))
	_check("place", G.place(7) and G.shelf[7].totem != null and not G.has_totem())
	var g0: int = G.gold
	_check("forge after placing is free like any forge", G.forge_cost() == 0 and _forge() and G.gold == g0)
	# Step 5: bench
	_forge([Part.make(S.STAR, C.RAINBOW, 4), Part.make(S.SQUARE, C.RED, 0), Part.make(S.SQUARE, C.BLUE, 0)])
	_check("save to bench", G.anvil_to_bench(0, 0) and G.bench[0] != null and G.anvil[0] == null)
	_check("a totem with an empty spot fits no slot", G.fitting.is_empty() and not G.slot_fits(7))
	_check("swap from bench", G.bench_to_anvil(0, 2) and (G.anvil[2] as Part).shape == S.STAR and (G.bench[0] as Part).color == C.BLUE)
	# Step 6: shop every 10 forges
	while not G.shop_waiting():
		_forge()
	_check("the shop waits: the roll is on the anvil, the shop is not open, no forging", not G.shop_is_open and G.has_totem() and not _forge() and G.forges_to_shop() == 1)
	while not _shop_due():
		_forge()
	_check("shop opened at %d forges" % G.forges, G.shop_is_open and G.shop_relics.size() == 3 and G.shop_parts.size() == Cfg.SHOP_PARTS and G.shop_potions.size() == Cfg.SHOP_POTIONS)
	_check("no forging in the shop", not _forge())
	G.gold = 1000
	G.shop_relics[0].id = &"apple"   # whatever was rolled: some relics change the shop itself
	var id: StringName = G.shop_relics[0].id
	_check("buy relic", G.buy_relic(0) and G.has_relic(id))
	for k in G.bench.size():
		if G.bench[k] == null:
			G.bench[k] = Part.make(S.CIRCLE, C.RED, 0)
	_check("bench full refuses a part", not G.buy_part(0))
	G.bench[0] = null
	_check("buy part to bench", G.buy_part(0) and G.bench[0] != null and (G.bench[0] as Part).from_shop)
	var g1: int = G.gold
	_check("reroll costs %d, then %d" % [Cfg.REROLL_START, Cfg.REROLL_START * 2], G.reroll_price() == Cfg.REROLL_START and G.reroll_shop() and G.gold == g1 - Cfg.REROLL_START and G.reroll_price() == Cfg.REROLL_START * 2 and G.shop_relics.size() == 3)
	G.gold = 10
	_check("reroll refused without the gold", not G.reroll_shop() and G.gold == 10)
	G.gold = 1000
	G.close_shop()
	_check("shop closed", not G.shop_is_open)
	G.open_shop()
	_check("reroll price resets each shop", G.reroll_price() == Cfg.REROLL_START)
	G.close_shop()
	G.relic_fired.emit(&"ink_bottle", "gold", "+10")
	G.relic_fired.emit(&"ink_bottle", "gold", "+10")
	_check("relic tooltip tally: Gained 20 gold", G.relic_gains(&"ink_bottle") == ["Gained 20 gold"])
	G.relic_stats = {}
	_relics()
	_new_content()
	_relics_eleven()
	_end_of_run()
	_twelve()
	_after_roll()
	_six()
	_six_commons()
	await _tips()
	await _stage_win()
	await _fast_odds()
	_profiles()
	_empty_hall()
	_lost_and_found()
	_locks()
	_part_tags()
	_halls()
	_safety()
	# Win
	for i in G.shelf.size() - 1:
		G.shelf[i].totem = [Part.make(0, 0, 0), Part.make(0, 0, 0), Part.make(0, 0, 0)]
	G.shelf[G.shelf.size() - 1].totem = null
	_forge([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.SQUARE, C.RED, 0), Part.make(S.SQUARE, C.BLUE, 0)])
	G.stage = Stages.COUNT
	_check("win when the last slot of the last stage fills", G.place(G.shelf.size() - 1) and G.is_won)
	_check("the win is recorded: %d forges" % G.forges, G.last_record.get("forges", -1) == G.forges and G.last_record.get("new_best", false))
	_check("a slot pays by its row and the stage", range(1, 11).map(func(s: int) -> int: return range(6).reduce(func(a: int, i: int) -> int: return a + Stages.slot_gold(s, i), 0)) == [65, 75, 95, 120, 140, 150, 170, 195, 215, 225] and Stages.slot_gold(1, 0) == 30 and Stages.slot_gold(10, 5) == 15)
	_check("leftover bonus: %d per unused forge" % Stages.LEFTOVER_BONUS, Stages.bonus(2) == 2 * Stages.LEFTOVER_BONUS and Stages.bonus(0) == 0)
	_forge_limit()


func _stage_screenshot(path: String) -> void:
	G.new_run(1234)
	var S := Cfg.Shape
	var C := Cfg.Col
	for k in 2:
		G.debug_clear_stage()
		G.next_stage()
	for i in 4:
		_forge()
	G.shelf[5].totem = [Part.make(S.CIRCLE, C.BLUE, 1), Part.make(S.TRIANGLE, C.GREEN, 0), Part.make(S.SQUARE, C.RED, 2)]
	G.shelf[3].totem = [Part.make(S.SQUARE, C.RED, 0), Part.make(S.CIRCLE, C.RED, 3), Part.make(S.TRIANGLE, C.YELLOW, 0)]
	for id: StringName in [&"deep_bench", &"rainbow_dust", &"rainbow_dust", &"lucky_anvil", &"lucky_anvil", &"lucky_anvil", &"star_seeker", &"growing_anvil", &"batteries", &"triangle_truth"]:
		G.gain_relic(id)
	G.bench[0] = Part.make(S.STAR, C.YELLOW, 3)
	G.bench_changed.emit()
	_forge([Part.make(S.CIRCLE, C.RAINBOW, 4, S.TRIANGLE, C.RED), Part.make(S.STAR, C.RED, 2), Part.make(S.TRIANGLE, C.GREEN, 1)])
	G.charges = 1
	G.charge_progress = 4.0
	# Show two tooltip cards as the game would (screenshots can't hover).
	var main: Control = root.get_node("Main")
	var TC = load("res://scripts/ui/tooltip_card.gd")
	var tips: Array = [
		[TC.part_spec(G.anvil[0], [["Click", "Strike · free"], ["Drag", "Save it on the bench"]]), Vector2(40, 330)],
	]
	for tip in tips:
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", main.get_tree().root.theme.get_stylebox("panel", "TooltipPanel"))
		panel.add_child(TC.build(tip[0]))
		panel.position = tip[1]
		main.add_child(panel)
	# The stage-10 dot hover, near the stage track.
	var stip := PanelContainer.new()
	stip.add_theme_stylebox_override("panel", main.get_tree().root.theme.get_stylebox("panel", "TooltipPanel"))
	stip.add_child(load("res://scripts/ui/main.gd").StageTrack.new().tip_card("10"))
	stip.position = Vector2(480, 120)
	main.add_child(stip)
	G.anvil[2] = Part.make(Cfg.Shape.STAR, Cfg.Col.RED, Cfg.Rarity.MYTHIC)
	G.anvil[1] = Part.make(Cfg.Shape.WILD, Cfg.Col.BLUE, Cfg.Rarity.EPIC)
	G.changed.emit()
	for i in 90:
		await process_frame
	var img := root.get_texture().get_image()
	img.save_png(path)
	print("saved ", path, " ", img.get_size())
	# The safety net: a held-back press (slot hops, Forge says press again).
	G._fit_pause_until = 0
	G.try_forge()
	for i in 9:
		await process_frame
	root.get_texture().get_image().save_png(path.replace(".png", "_warn.png"))
	G.open_shop()
	for i in 20:
		await process_frame
	var img2 := root.get_texture().get_image()
	img2.save_png(path.replace(".png", "_shop.png"))
	G.close_shop()
	G.debug_clear_stage()
	for i in 40:
		await process_frame
	root.get_texture().get_image().save_png(path.replace(".png", "_stage.png"))
	# The win screen after a full run of stages.
	while not G.is_won:
		if G.stage_done:
			G.next_stage()
		for k in 9 + G.stage:
			_forge()
			if _shop_due():
				G.close_shop()
		G.debug_clear_stage()
	for i in 40:
		await process_frame
	root.get_texture().get_image().save_png(path.replace(".png", "_win.png"))
	# A lost run: out of forges.
	G.new_run(9)
	_limit_on = true
	G.stage_start_forges = G.forges - G.forge_limit() + 1
	_forge()
	G.end_run()
	for i in 40:
		await process_frame
	root.get_texture().get_image().save_png(path.replace(".png", "_lost.png"))
	_limit_on = false
	# A fluke and the Hall of Fame.
	G.new_run(10)
	_forge([Part.make(Cfg.Shape.STAR, Cfg.Col.RAINBOW, 5), Part.make(Cfg.Shape.STAR, Cfg.Col.RAINBOW, 5), Part.make(Cfg.Shape.STAR, Cfg.Col.RAINBOW, 5)])
	for i in 50:
		await process_frame
	root.get_texture().get_image().save_png(path.replace(".png", "_fluke.png"))
	G.save_fluke()
	main._fluke._close()
	main._fluke._queue.clear()
	main._hall.open()
	for i in 20:
		await process_frame
	root.get_texture().get_image().save_png(path.replace(".png", "_hall.png"))


## Stages: generated shelves, Pristine, clearing and moving on.
func _stages() -> void:
	G.new_run(5)
	var S := Cfg.Shape
	var C := Cfg.Col
	_check("stage 1 has 6 slots", G.stage == 1 and G.shelf.size() == 6)
	G.new_run(5)
	var first: String = G.shelf[0].text
	G.new_run(6)
	_check("another seed deals other slots", G.shelf[0].text != first or G.shelf[1].text != G.shelf[1].text)
	# Odds sit inside each row's band (widened a little when the pool is thin).
	var in_band := true
	for st in range(1, Stages.COUNT + 1):
		var rng := RandomNumberGenerator.new()
		rng.seed = st * 31
		for d: Dictionary in Stages.generate(st, rng):
			var o := Odds.slot_odds(d.conds, Roller.default_mods(), Odds.part_outcomes(Roller.default_mods()))
			var dd := -log(o) / log(10.0)
			if dd < d.band.x - 0.6 or dd > d.band.y + 0.6:
				in_band = false
				print("    out of band: stage %d %s d=%.2f band %s" % [st, ShelfData.text_of(d), dd, d.band])
	_check("every slot within its difficulty band", in_band)
	# The top never asks for something harder by odds than its band (user, 2026-12-28), and three-rule slots are dealt.
	var too_hard := ""
	var threes := 0
	for st in range(4, Stages.COUNT + 1):
		var rng4 := RandomNumberGenerator.new()
		rng4.seed = st * 77
		for k in 3:
			var defs4 := Stages.generate(st, rng4)
			if defs4[0].band.x > Stages.band(st, 0).y:
				too_hard = "stage %d %s" % [st, ShelfData.text_of(defs4[0])]
			threes += defs4.filter(func(d4: Dictionary) -> bool: return (d4.conds as Array).size() == 3).size()
	_check("no top slot is too hard for its stage %s" % too_hard, too_hard == "")
	_check("slots with three requirements are dealt (%d)" % threes, threes > 0)
	# Points: every dealt slot fits the 5 lines above its window, also with Head Start's
	# crossed-out requirement on its own line.
	var too_long := ""
	for d: Dictionary in Stages.pool():
		var splits: Array = [[d.conds]]
		if (d.conds as Array).size() == 2:
			splits.append([[d.conds[0]], [d.conds[1]]])
		elif (d.conds as Array).size() == 3:
			for k in 3:
				var rest: Array = d.conds.duplicate()
				var gone: Dictionary = rest.pop_at(k)
				splits.append([rest, [gone]])
		for sp: Array in splits:
			var pts: Array[String] = []
			for part: Array in sp:
				pts.append_array(ShelfData.points_of(part))
			if ShelfData.point_lines(pts, 15).size() > 5:
				too_long = str(pts)
	_check("every slot's points fit on the slot %s" % too_long, too_long == "")
	_check("same-part requirements share a point", ShelfData.points_of([{"t": "shape_at", "pos": 0, "shape": S.STAR}, {"t": "rarity_at", "pos": 0, "min": 2}]) == (["Top: rare+ star"] as Array[String]))
	var counts_ok := true
	var rows_seen := {}
	for sd in 40:
		var rng2 := RandomNumberGenerator.new()
		rng2.seed = sd
		for st in [3, 8]:
			var defs := Stages.generate(st, rng2)
			var n := 0
			for i in defs.size():
				if defs[i].pristine:
					n += 1
					rows_seen[0 if i == 0 else (1 if i <= 2 else 2)] = true
			counts_ok = counts_ok and n == Stages.pristine_count(st)
	_check("pristine count per stage, on every row across seeds", counts_ok and rows_seen.size() == 3)
	var arb := true
	var rng3 := RandomNumberGenerator.new()
	for i in 2000:
		var sp := Roller.roll_shop_part(rng3)
		arb = arb and Roller.shop_price(sp) > sp.value()
	_check("shop parts always cost more than they sell for", arb)
	# Pristine: a fixed Pristine slot, a bench part spoils it.
	G.new_run(5)
	G.set_shelf([{"conds": [{"t": "shape_at", "pos": 0, "shape": S.CIRCLE}], "pristine": true},
		{"conds": [{"t": "shape_at", "pos": 0, "shape": S.CIRCLE}]}])
	_forge([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.SQUARE, C.RED, 0), Part.make(S.SQUARE, C.BLUE, 0)])
	_check("fresh forge is pristine and fits", G.is_pristine() and G.slot_fits(0))
	G.anvil_to_bench(1, 0)
	G.bench_to_anvil(0, 1)
	_check("a part back from the bench is not pristine", not G.is_pristine() and not G.slot_fits(0) and G.slot_needs_pristine(0) and G.slot_fits(1))
	G.charges = 2
	G.strike(1)
	_check("striking the benched part away does not make it pristine again", not G.is_pristine() and not G.slot_fits(0) and G.slot_fits(1))
	_forge([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.SQUARE, C.RED, 0), Part.make(S.SQUARE, C.BLUE, 0)])
	_check("the next forge is pristine", G.is_pristine() and G.slot_fits(0))
	# Clearing a stage
	var g0: int = G.gold
	var pays: int = G.shelf[0].gold + G.shelf[1].gold
	_check("every slot pays gold", G.shelf[0].gold > 0 and G.shelf[1].gold > 0)
	G.place(0)
	_forge([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.SQUARE, C.RED, 0), Part.make(S.SQUARE, C.BLUE, 0)])
	G.place(1)
	_check("stage cleared: slot gold plus the leftover bonus", G.stage_done and not G.is_won and G.gold == g0 + pays - Cfg.FORGE_COST + Stages.bonus(G.forge_limit() - G.stage_forges()))
	_check("the stage is logged", G.stage_log.size() == 1 and G.stage_log[0].forges == G.stage_forges())
	_check("no forging while the stage card shows", not _forge())
	G.bench[0] = Part.make(S.STAR, C.RED, 2)
	G.next_stage()
	_check("next stage dealt", G.stage == 2 and not G.stage_done and G.shelf.size() == 6 and G.filled_count() == 0)
	_check("bench kept across stages", G.bench[0] != null)


## Handoff 2 section 7: the relic list (handoff names; ids are the old relics'), and potions.
func _relics() -> void:
	var S := Cfg.Shape
	var C := Cfg.Col
	if _shop_due():
		G.close_shop()
	G.new_run(31)
	for r in Cfg.RELICS:
		if Cfg.relic_text(r.id) == "":
			_check("%s has a text" % r.name, false)
	print("  relics: %d in the shop, %d disabled" % [Cfg.RELICS.size(), Cfg.RELICS_DISABLED.size()])
	_check("107 relics", Cfg.RELICS.size() == 107)
	_check("renamed: Nyx, Piggy Bank", Cfg.relic(&"lucky_anvil").name == "Nyx" and Cfg.relic(&"coin_magnet").name == "Piggy Bank")
	_check("apple text: 'Circle +3%%' (%s)" % Cfg.relic_text(&"apple"), Cfg.relic_text(&"apple") == "Circle +3%")
	var b0: Dictionary = Roller.default_mods()
	G.gain_relic(&"pizza_slice")
	var mp: Dictionary = G.mods()
	_check("pizza slice: triangle +3%, the others shrink in proportion", is_equal_approx(mp.shape[Cfg.Shape.TRIANGLE], b0.shape[Cfg.Shape.TRIANGLE] + 0.03) and is_equal_approx(mp.shape[Cfg.Shape.CIRCLE] / mp.shape[Cfg.Shape.SQUARE], b0.shape[Cfg.Shape.CIRCLE] / b0.shape[Cfg.Shape.SQUARE]))
	G.new_run(30)
	G.open_shop()
	var price_ok := true
	for o in G.shop_relics:
		price_ok = price_ok and o.price == Cfg.relic_price(Cfg.relic(o.id))
	G.close_shop()
	_check("shop relic prices are the full ones", price_ok)
	_check("18 legendary relics", Cfg.RELICS.filter(func(r: Dictionary) -> bool: return r.tier == Cfg.Tier.LEGENDARY).size() == 18)
	_check("trigger texts: 'On sell: +1 gold...', passive ones plain", Cfg.relic_text(&"growing_anvil").begins_with("On sell: +1 gold") and Cfg.relic_text(&"lucky_anvil") == "Rare chance +3%" and Cfg.relic_text(&"hot_hand").begins_with("On fill:"))
	_check("the tag says Stacks (max 2) for Traffic Cone", Cfg.relic_tag(&"deep_bench") == "Legendary  -  Stacks (max 2)")
	# Stacking and uniques.
	G.gain_relic(&"lucky_anvil")
	G.gain_relic(&"lucky_anvil")
	G.gain_relic(&"perfect_pitch")
	G.gain_relic(&"perfect_pitch")
	_check("stackable relics stack, unique ones don't", G.relic_count(&"lucky_anvil") == 2 and G.relic_count(&"perfect_pitch") == 1)
	# Nyx: rare +3% per copy, common and uncommon pay in proportion, higher tiers untouched.
	var b := Roller.default_mods()
	var m: Dictionary = G.mods()
	_check("nyx x2: rare +6%% (%s)" % Odds.pct(m.rarity[2]), is_equal_approx(m.rarity[2], b.rarity[2] + 2 * Cfg.LUCKY_ANVIL_POINTS))
	_check("common and uncommon shrink in proportion", is_equal_approx(m.rarity[0] / m.rarity[1], b.rarity[0] / b.rarity[1]) and is_equal_approx(m.rarity[3], b.rarity[3]))
	var tot := 0.0
	for x in m.rarity:
		tot += x
	_check("rarity still adds up to 100%", is_equal_approx(tot, 1.0))
	for k in 60:
		G.gain_relic(&"lucky_anvil")
	_check("the common floor holds (%s)" % Odds.pct(G.mods().rarity[0]), is_equal_approx(G.mods().rarity[0], Cfg.COMMON_FLOOR) and Chances.common_maxed(G.mods()))
	G.new_run(31)
	G.gain_relic(&"fine_metal")
	_check("rubber duck: uncommon +2%, from common", is_equal_approx(G.mods().rarity[1], b.rarity[1] + Cfg.FINE_METAL_POINTS) and is_equal_approx(G.mods().rarity[0], b.rarity[0] - Cfg.FINE_METAL_POINTS))
	G.gain_relic(&"quick_strike")
	G.gain_relic(&"quick_strike")
	_check("instant coffee x2: +2 free strikes per totem", G.max_charges() == Cfg.FREE_CHARGES + 2 * Cfg.INSTANT_COFFEE_STRIKES)
	_forge()
	_check("the new totem gets them", G.charges == Cfg.FREE_CHARGES + 2 * Cfg.INSTANT_COFFEE_STRIKES)
	# Colour relics: crayons +5%, paintbrush +1% rainbow; the others shrink.
	G.gain_relic(&"red_crayon")
	G.gain_relic(&"rainbow_dust")
	m = G.mods()
	_check("red crayon then paintbrush: red %s, rainbow %s" % [Odds.pct(m.color[C.RED]), Odds.pct(m.color[C.RAINBOW])], m.color[C.RED] > b.color[C.RED] + 0.04 and m.color[C.RED] > m.color[C.BLUE] and is_equal_approx(m.color[C.RAINBOW], Chances.raise(Chances.raise(b.color, C.RAINBOW, 0.01), C.RED, 0.05)[C.RAINBOW]))
	G.gain_relic(&"twin_seeds")
	_check("walkie talkie: double +1%", is_equal_approx(G.mods().double, Cfg.DOUBLE_CHANCE + 0.01))
	# Traffic Cone: max 2 copies, bench 2 + 2.
	for k in 5:
		G.gain_relic(&"deep_bench")
	_check("traffic cone stops at 2 (bench %d)" % G.bench.size(), G.relic_count(&"deep_bench") == 2 and G.bench.size() == 4)
	# Early Bird: the shop 1 forge earlier per copy, max 3.
	var every0: int = G.shop_every()
	for k in 5:
		G.gain_relic(&"early_bird")
	_check("early bird: 3 copies, shop %d forges sooner" % (every0 - G.shop_every()), G.relic_count(&"early_bird") == 3 and G.shop_every() == every0 - 3)
	G.gain_relic(&"bullseye")
	# The shop never offers an owned unique relic, nor a relic at its max.
	var pool_ok := true
	for k in 30:
		G.open_shop()
		for o in G.shop_relics:
			pool_ok = pool_ok and o.id != &"bullseye" and o.id != &"deep_bench"
		G.close_shop()
	_check("owned uniques and maxed relics leave the shop", pool_ok)
	# Free Sample: 20% that a strike costs nothing; one copy only (it doesn't stack).
	G.new_run(35)
	G.gain_relic(&"steady_hands")
	G.gain_relic(&"steady_hands")
	_check("free sample doesn't stack: one copy, 20%", G.relic_count(&"steady_hands") == 1 and is_equal_approx(G.free_sample_chance(), Cfg.FREE_SAMPLE_CHANCE))
	# Coupon: paid strikes cost 2 less per copy, never below 1.
	G.new_run(36)
	G.gain_relic(&"spark_plug")
	_check("coupon: %d -> %d" % [Cfg.strike_price(0), G.gold_strike_cost()], G.gold_strike_cost() == Cfg.strike_price(0) - Cfg.COUPON_OFF)
	for k in 5:
		G.gain_relic(&"spark_plug")
	_check("coupon never below 1", G.gold_strike_cost() == 1)
	# High Heel: moving a part to an empty bench slot is free.
	G.new_run(37)
	G.gain_relic(&"lucky_tin")
	G.set_shelf([{"conds": [{"t": "shape_at", "pos": 0, "shape": S.STAR}]}])
	_forge([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.SQUARE, C.RED, 0), Part.make(S.SQUARE, C.BLUE, 0)])
	G.charges = 0
	G.gold = 50
	_check("shoebox: to the bench costs nothing", G.anvil_to_bench(0, 0) and G.gold == 50 and G.charges == 0)
	var shoe_cost: int = G.gold_strike_cost()
	_check("shoebox: the second bench move costs a strike", G.anvil_to_bench(1, 0) and G.gold == 50 - shoe_cost)
	_check("shoebox: its text", Cfg.relic_text(&"lucky_tin") == "Your first bench move each forge is free.")
	_forge([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.SQUARE, C.RED, 0), Part.make(S.SQUARE, C.BLUE, 0)])
	G.charges = 0
	G.gold = 50
	_check("shoebox: free again on the next forge", G.bench_to_anvil(0, 2) and G.gold == 50)
	# Wishing Well: the sale, Piggy Bank (copies are one gain), Toolbox and Basil each count.
	G.new_run(32)
	for id: StringName in [&"coin_magnet", &"coin_magnet", &"hoarders_bench", &"growing_anvil", &"wishing_well"]:
		G.gain_relic(id)
	G.bench[0] = Part.make(S.CIRCLE, C.RED, 0)
	_forge([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.SQUARE, C.RED, 0), Part.make(S.SQUARE, C.BLUE, 0)])
	G.well_pts = 0.0
	_forge()
	_check("well: a sale with piggy, toolbox and basil = 4 gains", is_equal_approx(G.well_pts, 4 * Cfg.WISHING_WELL_POINTS))
	G.bench[0] = null
	G.well_pts = 0.0
	_forge()
	_check("well: toolbox with an empty bench doesn't count", is_equal_approx(G.well_pts, 3 * Cfg.WISHING_WELL_POINTS))
	_check("well: its text", Cfg.relic_text(&"wishing_well").contains("+0.01%"))
	# Sales: Piggy Bank, Toolbox, Basil.
	G.new_run(32)
	G.gain_relic(&"coin_magnet")
	G.gain_relic(&"coin_magnet")
	G.gain_relic(&"hoarders_bench")
	G.gain_relic(&"growing_anvil")
	G.bench[0] = Part.make(S.CIRCLE, C.RED, 0)
	_check("sale bonus = 2x2 + 2 per bench part + basil 1", G.sale_bonus() == 2 * Cfg.COIN_MAGNET_GOLD + Cfg.HOARDER_GOLD + Cfg.GROWING_ANVIL_START)
	G.bench[0] = Potion.make(&"wild_card")
	_check("toolbox counts parts, not potions", G.sale_bonus() == 2 * Cfg.COIN_MAGNET_GOLD + Cfg.GROWING_ANVIL_START)
	G.bench[0] = Part.make(S.CIRCLE, C.RED, 0)
	_forge([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.SQUARE, C.RED, 0), Part.make(S.SQUARE, C.BLUE, 0)])
	var g: int = G.gold
	var expect: int = G.sale_price() - Cfg.FORGE_COST
	_forge()
	_check("a sale pays its bonus", G.gold == g + expect)
	# A fill no longer makes the next forge free; without Chili Pepper it costs gold.
	G.set_shelf([{"conds": [{"t": "shape_at", "pos": 0, "shape": S.CIRCLE}]}, {"conds": [{"t": "shape_at", "pos": 0, "shape": S.STAR}]}])
	_forge([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.SQUARE, C.RED, 0), Part.make(S.SQUARE, C.BLUE, 0)])
	G.place(0)
	_check("basil +1 per filled slot", G.growing_bonus == Cfg.GROWING_ANVIL_START + 1)
	# Chili Pepper: on fill, the next totem has 2 extra free strikes (once, never chains).
	G.gain_relic(&"hot_hand")
	G.set_shelf([{"conds": [{"t": "shape_at", "pos": 0, "shape": S.CIRCLE}]}, {"conds": [{"t": "shape_at", "pos": 0, "shape": S.STAR}]}])
	_forge([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.SQUARE, C.RED, 0), Part.make(S.SQUARE, C.BLUE, 0)])
	G.place(0)
	_check("chili pepper: armed after a fill", G.chili_ready)
	_forge()
	_check("chili pepper: the next totem has +%d free strikes" % Cfg.CHILI_STRIKES, G.charges == Cfg.FREE_CHARGES + Cfg.CHILI_STRIKES and not G.chili_ready)
	_forge()
	_check("then back to normal", G.charges == Cfg.FREE_CHARGES)
	# Gold Tooth: copies add.
	G.gain_relic(&"pocket_furnace")
	G.gain_relic(&"pocket_furnace")
	_check("gold tooth x2: %s" % Odds.pct(G.furnace_chance()), is_equal_approx(G.furnace_chance(), 0.2))
	# Oven Mitt: a sold totem drops a part onto the bench.
	G.gain_relic(&"spare_parts")
	_forge([Part.make(S.STAR, C.RAINBOW, 3), Part.make(S.STAR, C.RAINBOW, 3), Part.make(S.STAR, C.RAINBOW, 3)])
	G.bench[0] = null
	_forge()
	_check("oven mitt: a part lands on the bench", G.bench[0] != null and (G.bench[0] as Part).shape == S.STAR)
	# Ink Bottle: all three parts one colour (rainbow counts), +10 gold per copy.
	G.gain_relic(&"ink_bottle")
	G.gain_relic(&"ink_bottle")
	_check("ink bottle: red, rainbow, red match", G.same_colour([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.SQUARE, C.RAINBOW, 0), Part.make(S.STAR, C.RED, 0)]))
	_check("but red, blue, red don't", not G.same_colour([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.SQUARE, C.BLUE, 0), Part.make(S.STAR, C.RED, 0)]))
	var ink: Array[String] = []
	var on_fire := func(id: StringName, _w: String, t: String) -> void:
		if id == &"ink_bottle":
			ink.append(t)
	G.relic_fired.connect(on_fire)
	_forge([Part.make(S.CIRCLE, C.BLUE, 0), Part.make(S.SQUARE, C.RAINBOW, 0), Part.make(S.SQUARE, C.BLUE, 0)])
	_forge([Part.make(S.CIRCLE, C.GREEN, 0), Part.make(S.SQUARE, C.RED, 0), Part.make(S.SQUARE, C.GREEN, 0)])
	G.relic_fired.disconnect(on_fire)
	_check("ink bottle x2: +20 on the matching forge only (%s)" % str(ink), ink == ["+%d" % (2 * Cfg.INK_BOTTLE_GOLD)])
	# Batteries: +3 forges every stage.
	var lim: int = G.forge_limit()
	G.gain_relic(&"batteries")
	_check("batteries: +%d forges" % Cfg.BATTERIES_FORGES, G.forge_limit() == lim + Cfg.BATTERIES_FORGES)
	# Chance relics on forges: exact odds against sampling (Matchbox, Bullseye, ...).
	G.new_run(33)
	for id: StringName in [&"mirror_anvil", &"bullseye", &"twin_seeds", &"rainbow_dust", &"wild_seeds", &"fine_metal", &"lucky_anvil", &"triangle_truth", &"blue_crayon"]:
		G.gain_relic(id)
	m = G.mods()
	var conds_list: Array = [
		[{"t": "count", "kind": "shape", "value": S.TRIANGLE, "n": 3}],
		[{"t": "count", "kind": "color", "value": C.RED, "n": 2}, {"t": "rarity_at", "pos": 1, "min": Cfg.Rarity.EPIC}],
		[{"t": "different_shapes"}],
		[{"t": "double", "pos": -1}, {"t": "count", "kind": "rarity", "value": Cfg.Rarity.EPIC, "n": 1}],
		[{"t": "shape_at", "pos": 0, "shape": S.STAR}, {"t": "shape_at", "pos": 2, "shape": S.STAR}],
	]
	var mc := Odds.sample(conds_list, m, 60000)
	for i in conds_list.size():
		var ex := Odds.slot_odds(conds_list[i], m)
		_check("relics exact vs sampled %d: %.4f vs %.4f" % [i + 1, ex, mc[i]], absf(ex - mc[i]) < 0.01 + ex * 0.1)
	var rng := RandomNumberGenerator.new()
	var mid_ok := true
	var copies := 0
	for k in 3000:
		var w := Roller.roll_totem(rng, m, k + 1)
		mid_ok = mid_ok and (w[1] as Part).rarity >= Cfg.Rarity.RARE
		if (w[2] as Part).mirrored:
			copies += 1
	_check("bullseye: the middle part is always rare or better", mid_ok)
	_check("matchbox: the bottom copies the top about 20%% (%d / 3000)" % copies, copies > 480 and copies < 720)
	_check("ketchup: a red triangle counts as a circle", Part.make(S.TRIANGLE, C.RED, 0).shape_count(S.CIRCLE) == 1 and Part.make(S.TRIANGLE, C.BLUE, 0).shape_count(S.CIRCLE) == 0)
	# Twin Yolk: the first forge of each stage has a double; its odds don't count the double.
	G.new_run(38)
	G.gain_relic(&"double_down")
	G.set_shelf([{"conds": [{"t": "shape_at", "pos": 0, "shape": S.STAR}]}])
	_forge()
	var doubles := 0
	for p: Part in G.anvil:
		if p.yolk:
			doubles += 1
	_check("twin yolk: one part is a double", doubles == 1)
	_forge()
	var later := 0
	for p: Part in G.anvil:
		if p.yolk:
			later += 1
	_check("only the first forge of the stage", later == 0)
	# Pineapple: one requirement met each stage (unique), the pyramid never changes.
	G.new_run(34)
	G.gain_relic(&"head_start")
	G.gain_relic(&"head_start")
	var before: String = JSON.stringify(G.pyramids[1])
	G.debug_clear_stage()
	G.next_stage()
	_check("pineapple meets 1 requirement", G.head_start.size() == 1 and JSON.stringify(G.pyramids[1]) == before)
	# Tuning Fork: a straight forge fills two slots.
	G.gain_relic(&"perfect_pitch")
	G.set_shelf([{"conds": [{"t": "shape_at", "pos": 0, "shape": S.CIRCLE}]}, {"conds": [{"t": "color_at", "pos": 0, "color": C.RED}]}, {"conds": [{"t": "shape_at", "pos": 0, "shape": S.STAR}]}])
	_forge([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.SQUARE, C.BLUE, 0), Part.make(S.SQUARE, C.GREEN, 0)])
	G.place(0)
	_check("tuning fork: one place fills both slots, no picking", G.shelf[0].totem != null and G.shelf[1].totem != null and G.shelf[2].totem == null and not G.has_totem() and not G.pitch_pending)
	# Potions: Wild Card on the bench, dragged onto a part.
	G.new_run(39)
	G.set_shelf([{"conds": [{"t": "shape_at", "pos": 0, "shape": S.STAR}]}])
	G.gold = 200
	G.open_shop()
	_check("the shop offers a potion", G.shop_potions.size() == Cfg.SHOP_POTIONS)
	_check("buying it puts it on the bench", G.buy_potion(0) and G.bench[0] is Potion)
	G.close_shop()
	G.bench[0] = Potion.make(&"wild_card")
	_forge([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.SQUARE, C.BLUE, 0), Part.make(S.SQUARE, C.GREEN, 0)])
	_check("a part can't be put in the potion's slot", not G.anvil_to_bench(0, 0))
	_check("a potion isn't a bench part to swap in", not G.bench_to_anvil(0, 1))
	_check("wild card potion: the part turns wild and the potion is spent", G.use_potion(0, 1) and (G.anvil[1] as Part).shape == S.WILD and G.bench[0] == null)
	G.bench[0] = Potion.make(&"wild_card")
	g = G.gold
	_check("a potion in the bin recycles for %d" % Cfg.POTION_RECYCLE, G.bin_bench(0) and G.gold == g + Cfg.POTION_RECYCLE)
	G.new_run(35)
	_check("a new run drops the relics", G.relics.is_empty() and not Part.red_triangle_wild)

## The safety net: a totem that fits a slot isn't thrown away by a stray press.
func _safety() -> void:
	var S := Cfg.Shape
	var C := Cfg.Col
	if _shop_due():
		G.close_shop()
	G.set_shelf([{"conds": [{"t": "shape_at", "pos": 0, "shape": S.CIRCLE}]}])
	_forge([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.SQUARE, C.RED, 0), Part.make(S.SQUARE, C.BLUE, 0)])
	G.cooldown_left = 0.0
	var n: int = G.forges
	var warned := [0]
	var count := func() -> void: warned[0] += 1
	G.fit_warned.connect(count)
	_check("a press right after a fit is ignored", not G.try_forge() and G.forges == n and warned[0] == 0)
	G._fit_pause_until = 0
	_check("the next press only warns", not G.try_forge() and G.forges == n and warned[0] == 1 and G.fit_confirm_waiting())
	_check("a second press goes ahead", G.try_forge() and G.forges == n + 1)
	G.fit_warned.disconnect(count)
	_forge([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.SQUARE, C.RED, 0), Part.make(S.SQUARE, C.BLUE, 0)])
	G._fit_pause_until = 0
	G.charges = 2
	_check("a strike on a fitting totem warns first", not G.try_strike(0) and (G.anvil[0] as Part).shape == S.CIRCLE)
	_check("then strikes", G.try_strike(0))
	_forge([Part.make(S.SQUARE, C.RED, 0), Part.make(S.SQUARE, C.RED, 0), Part.make(S.SQUARE, C.BLUE, 0)])
	G.cooldown_left = 0.0
	G.stage_start_forges = G.forges   # not out of forges
	_check("no fit: presses go straight through", G.fitting.is_empty() and G.try_forge())
	if _shop_due():
		G.close_shop()


## Handoff 2 step 2: the chance rules, the wild shape and the totem odds line.
func _chance_rules() -> void:
	var b := Chances.base()
	for g in ["rarity", "shape", "color"]:
		var s := 0.0
		for x in b[g]:
			s += x
		_check("base %s adds up to 100%%" % g, absf(s - 1.0) < 1e-9)
	var raised := Chances.raise(b.shape, Cfg.Shape.STAR, 0.05)
	var sum := 0.0
	for x in raised:
		sum += x
	_check("raising star keeps shapes at 100%%", absf(sum - 1.0) < 1e-9)
	_check("raising star: +5 points", is_equal_approx(raised[Cfg.Shape.STAR], Cfg.STAR_CHANCE + 0.05))
	_check("the others shrink in proportion", is_equal_approx(raised[0] / raised[Cfg.Shape.WILD], b.shape[0] / b.shape[Cfg.Shape.WILD]))
	var res := Chances.from_common(b.rarity, 0.03, [0, 1, 0, 0, 0])
	_check("rarity relic takes from common", is_equal_approx(res[0][0], b.rarity[0] - 0.03) and is_equal_approx(res[0][2], b.rarity[2] + 0.03))
	var big := Chances.from_common(b.rarity, 0.9, [1, 1, 1, 1, 1])
	_check("common never drops below the floor", is_equal_approx(big[0][0], Cfg.COMMON_FLOOR) and big[1] < 0.9)
	_check("maxed shows at the floor", Chances.common_maxed({"rarity": big[0]}))
	var w := Part.make(Cfg.Shape.WILD, Cfg.Col.RED, 0)
	_check("the wild shape counts as every shape", w.shape_count(Cfg.Shape.CIRCLE) == 1 and w.shape_count(Cfg.Shape.STAR) == 1)
	var S := Cfg.Shape
	_check("wild fills in for 3 different shapes", ShelfData.matches([Part.make(S.CIRCLE, 0, 0), Part.make(S.SQUARE, 1, 0), w], [{"t": "different_shapes"}]))
	_check("a wild is every shape: enough for 3 different shapes alone", ShelfData.matches([Part.make(S.CIRCLE, 0, 0), Part.make(S.CIRCLE, 1, 0), w], [{"t": "different_shapes"}]))
	_check("two shapes are not 3", not ShelfData.matches([Part.make(S.CIRCLE, 0, 0), Part.make(S.CIRCLE, 1, 0), Part.make(S.STAR, 2, 0)], [{"t": "different_shapes"}]))
	var rb := Part.make(S.WILD, Cfg.Col.RAINBOW, 3)
	var top_slot := [{"t": "count", "kind": "shape", "value": S.CIRCLE, "n": 3}, {"t": "different_colors"}]
	_check("rainbow is every colour: rainbow wild + 2 green circles = 3 circles, 3 different colours", ShelfData.matches([rb, Part.make(S.CIRCLE, 2, 2), Part.make(S.CIRCLE, 2, 1)], top_slot))
	_check("green, green, red are not 3 colours", not ShelfData.matches([Part.make(S.CIRCLE, 2, 0), Part.make(S.CIRCLE, 2, 0), Part.make(S.CIRCLE, 0, 0)], top_slot))
	_check("a wild part is worth more than a plain one", w.value() > Part.make(S.CIRCLE, 0, 0).value())
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var wilds := 0
	for i in 20000:
		if Roller.roll_part(rng, b).shape == S.WILD:
			wilds += 1
	_check("wild rolls about %s of parts (%d / 20000)" % [Cfg.pct0(Cfg.WILD_CHANCE), wilds], absf(wilds / 20000.0 - Cfg.WILD_CHANCE) < 0.005)
	_check("one in: readable", G.one_in(1.0 / 4123.0) == "4,100" and G.one_in(1.0 / 2.0e6) == "2 million")


## Handoff 2 step 3: rising strike prices, bench moves as strikes, the bin.
func _strikes_and_bin() -> void:
	var S := Cfg.Shape
	var C := Cfg.Col
	var keep_bench: Array = G.bench.duplicate()
	_check("strike prices rise: %s" % str(Cfg.strike_prices(6)), Cfg.strike_prices(4) == [5, 7, 10, 14] and Cfg.strike_price(4) > 14)
	_forge([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.SQUARE, C.RED, 0), Part.make(S.SQUARE, C.BLUE, 0)])
	G.charges = 0
	G.gold = 100
	var paid := 0
	for i in 3:
		paid += Cfg.strike_price(i)
		G.strike(0)
	_check("three paid strikes cost %d" % paid, G.gold == 100 - paid and G.paid_strikes == 3)
	_forge()
	_check("a new forge resets the price", G.paid_strikes == 0 and G.gold_strike_cost() == Cfg.strike_price(0))
	G.bench = [null]
	G.charges = 1
	_check("moving to the bench is a strike (free charge)", G.anvil_to_bench(0, 0) and G.charges == 0)
	var g: int = G.gold
	_check("moving back costs gold when out of charges", G.bench_to_anvil(0, 0) and G.gold == g - Cfg.strike_price(0))
	G.gold = 0
	G.anvil_to_bench(1, 0) # denied: no charge, no gold
	_check("no gold, no move", G.bench[0] == null and G.anvil[1] != null)
	G.bench = [Part.make(S.STAR, C.RAINBOW, 3)]
	var v: int = (G.bench[0] as Part).value()
	G.open_shop()
	_check("the bin recycles a bench part at full value (%d), even in the shop" % v, G.bin_bench(0) and G.gold == v and G.bench[0] == null)
	G.close_shop()
	G.bench = keep_bench
	G.bench_changed.emit()


## Handoff 2 step 4: pyramids dealt from the seed, rising tops, the forge limit.
func _forge_limit() -> void:
	var S := Cfg.Shape
	var C := Cfg.Col
	G.new_run(77)
	var tops: Array[String] = []
	for defs: Array in G.pyramids:
		tops.append(JSON.stringify(defs[0].conds))
	G.new_run(77)
	var same := true
	for i in G.pyramids.size():
		same = same and JSON.stringify(G.pyramids[i][0].conds) == tops[i]
	_check("all %d pyramids are dealt at the start, the same for the same seed" % Stages.COUNT, G.pyramids.size() == Stages.COUNT and same)
	var rising := true
	var line := ""
	for i in G.pyramids.size():
		var o: float = G.pyramids[i][0].odds
		line += " %d:1/%s" % [i + 1, G.one_in(o)]
		if i > 0 and o >= float(G.pyramids[i - 1][0].odds):
			rising = false
	print("  top slots (seed 77):" + line)
	_check("every stage's top slot is rarer than the last (old rating only)", rising or Cfg.MEASURED_RATING)
	var t0 := Time.get_ticks_msec()
	Odds.slot_odds(G.pyramids[9][0].conds, G.mods())
	print("  stage hover odds took %d ms" % (Time.get_ticks_msec() - t0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var total := 0
	for i in 20000:
		for p: Part in Roller.roll_totem(rng, Roller.default_mods(), i + 1):
			total += p.value()
	print("  the average totem sells for %.2f (forging is free)" % (total / 20000.0))
	_limit_on = true
	G.set_shelf([{"conds": [{"t": "shape_at", "pos": 0, "shape": S.STAR}]}, {"conds": [{"t": "shape_at", "pos": 0, "shape": S.CIRCLE}]}])
	G.gold = 10000
	G.stage_start_forges = G.forges - G.forge_limit() + 1
	_check("one forge left", G.forges_left() == 1)
	_forge([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.SQUARE, C.RED, 0), Part.make(S.SQUARE, C.BLUE, 0)])
	_check("out of forges: forging is refused", G.forges_left() == 0 and G.out_of_forges() and not _forge())
	_check("but strikes still work", G.strike(2))
	G.place(1)
	_check("placing the last totem with slots unfilled ends the run", G.lost and not G.is_won)
	_check("a lost run is recorded as lost", G.last_record.get("won", true) == false and G.last_record.score == G.score())
	_limit_on = false
	G.new_run(5)
	_check("a new run clears the loss", not G.lost and G.forges_left() == Stages.limit(1))
	# Out of forges: no refills, paid strikes still work, stuck = lost.
	_limit_on = true
	G.set_shelf([{"conds": [{"t": "shape_at", "pos": 0, "shape": S.STAR}]}])
	G.gold = 10000
	G.stage_start_forges = G.forges - G.forge_limit() + 1
	_forge([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.SQUARE, C.RED, 0), Part.make(S.SQUARE, C.BLUE, 0)])
	G.charges = 0
	G._process(1000.0)
	_check("out of forges: strikes stop refilling", G.charges == 0 and not G.lost)
	_check("paid strikes still work", G.strike(2) and not G.lost)
	G.gold = 0
	G._process(0.1)
	_check("no strikes, no gold, no fit: the run is lost", G.lost)
	_limit_on = false
	G.new_run(5)


## Handoff 2 step 6: the halls.
# --- Profiles and the saved run ---

const SAVE_ROOT := "user://test_saves/"

## Plays `n` moves that only depend on the run itself.
func _play(n: int) -> void:
	for i in n:
		G.cooldown_left = 0.0
		if G.stage_done:
			G.next_stage()
		elif _shop_due():
			G.buy_part(0)
			G.reroll_shop()
			G.buy_potion(0)
			G.buy_relic(1)
			G.close_shop()
		elif not G.fitting.is_empty() and i % 3 > 0:
			G.place(G.fitting[0])
			G.place(G.fitting[0] if not G.fitting.is_empty() else 0)
		elif i % 4 == 3 and G.has_totem():
			G.strike(i % 3)
		else:
			G.forge()


func _snapshot() -> Dictionary:
	var d := {}
	for n in RunSave.names(G):
		d[n] = RunSave.pack(G.get(n))
	for s: Dictionary in d.shelf:
		s.erase("odds")
	d.erase("elapsed")
	d.erase("cooldown_left")
	d.erase("charge_progress")
	return d


func _profiles() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_ROOT)
	Profiles.root = SAVE_ROOT
	Profiles.current = 1
	for i in range(1, 4):
		Profiles.erase(i)
	Profiles.current = 0
	Profiles.select(1)
	Profiles.rename(1, "  A very long player name ")
	_check("a profile's name is trimmed: %s" % Profiles.name_of(1), Profiles.name_of(1) == "A very long")
	G.new_run(77)
	G.gold += 5000
	for id in [&"twin_yolk", &"double_down", &"wishbone", &"toaster", &"metronome", &"wishing_well"]:
		if not Cfg.relic(id).is_empty():
			G.gain_relic(id)
	_play(40)
	if _shop_due():
		G.close_shop()
	G.bench[0] = Potion.make(Cfg.POTIONS[0].id)
	var kid := Part.make(0, 0, 3)
	kid.lose(3)
	if G.bench.size() > 1:
		G.bench[1] = kid
	_check("a run is under way (%d forges, stage %d)" % [G.forges, G.stage], G.forges > 5 and not G.lost)
	G.elapsed = 321.0
	var before := _snapshot()
	Profiles.select(2)
	_check("another profile starts fresh", G.forges == 0 and G.gold == Cfg.START_GOLD and G.relics.is_empty() and not Profiles.exists(2))
	_check("the first one's run is kept: stage %d, %d forges" % [Profiles.summary(1).stage, Profiles.summary(1).forges], Profiles.summary(1).forges == before.forges)
	_check("a new profile gets the tutorial, once", Profiles.first_day() and not Profiles.first_day())
	Profiles.erase(2)
	Profiles.write(Profiles.dir(2) + "forge_hall.json", [])
	_check("not a profile that has played", not Profiles.first_day())
	Profiles.erase(2)
	Profiles.select(1)
	_check("the run comes back exactly", var_to_str(_snapshot()) == var_to_str(before) and G.elapsed == 321.0)
	_check("bench potion and lost kid come back", G.bench[0] is Potion and (G.bench.size() < 2 or G.bench[1].lost == 3 and G.bench[1].rarity == 3))
	# The same moves give the same run, continued or not.
	_play(25)
	var a := var_to_str(_snapshot())
	RunSave.load_into(G, SAVE_ROOT + "nothing.dat")
	G.save_progress()
	var t0 := Time.get_ticks_usec()
	G.save_progress()
	print("    one save took %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	G.forges = 0
	G.new_run(77)
	G.gold += 5000
	_check("a new run removes the old one", _gone_after_save())
	_check("going on after a load rolls the same as never leaving", a == _replay(before))
	# Records and halls belong to the profile.
	G.lost = true
	G.save_progress()
	_check("a lost run is not kept", not FileAccess.file_exists(Profiles.path(Profiles.RUN)))
	var f := FileAccess.open(Profiles.path(Profiles.RUN), FileAccess.WRITE)
	f.store_string("not a save at all, just some text")
	f.close()
	G.start_saving()
	_check("a broken save starts a fresh run", G.forges == 0 and not G.lost and G.shelf.size() == 6)
	Profiles.erase(1)
	_check("an erased profile is gone", not Profiles.exists(1))
	G.stop_saving()
	Profiles.current = 0
	Profiles.root = "user://"
	Hall.reset()


## Lost and Found: fills in as you get relics and potions, one per profile.
func _lost_and_found() -> void:
	var was := Hall.enabled
	Profiles.root = SAVE_ROOT
	G.stop_saving()
	Hall.enabled = true
	for i in [2, 3]:
		Profiles.erase(i)
	Profiles.current = 0
	Profiles.select(3)
	_check("lost and found: a new profile has nothing", Found.count("relic", Cfg.RELICS) == 0 and Found.count("potion", Cfg.POTIONS) == 0 and not FileAccess.file_exists(Profiles.path(Found.FILE)))
	G.new_run(5)
	G.gain_relic(&"apple")
	G._give_potion(&"soap")
	Found.paused = true
	G.gain_relic(&"comet")
	Found.paused = false
	G.new_run(6)
	Found.reset()
	_check("lost and found: kept after the run, on disk; debug gifts don't count", Found.has("relic", &"apple") and Found.has("potion", &"soap") and not Found.has("relic", &"comet"))
	G.gold = 999
	G.open_shop()
	G.buy_relic(0)
	G.buy_potion(0)
	_check("lost and found: bought in the shop counts", Found.has("relic", G.shop_relics[0].id) and Found.has("potion", G.shop_potions[0].id))
	G.close_shop()
	var s: Control = load("res://scripts/ui/found_screen.gd").new()
	root.add_child(s)
	s.open()
	var icons := s.find_children("*", "Control", true, false).filter(func(c: Node) -> bool: return "_big" in c and not c._big)
	for i in 2:
		s._show_page(i)
		for c: Control in icons:
			if c._i == i:   # only the open page can be hovered
				c.mouse_entered.emit()
	_check("lost and found: an icon for every relic and potion (%d), all can be hovered" % icons.size(), icons.size() == Cfg.RELICS.size() + Cfg.POTIONS.size())
	var art := true
	for i in 2:
		for r: Dictionary in s.rows(i):
			art = art and s.art(i, r.id) != null and s.art(i, r.id).get_width() <= 32
	_check("lost and found: every one has its icon", art)
	s.free()
	Profiles.rename(3, "Tester")
	var menu: Node = load("res://scenes/menu.tscn").instantiate()
	root.add_child(menu)
	var words := menu.find_children("*", "Label", false, false).filter(func(l: Label) -> bool: return l.text == "Lost and Found" and l.visible)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	if words.size() == 1:
		words[0].gui_input.emit(press)
	var opened: bool = menu._lost.visible and not words[0].visible
	menu._lost.visible = false
	var last: Label = menu._menu_items.filter(func(l: Label) -> bool: return l.text == "Exit Game")[0]
	_check("menu: Exit Game is there, above the player's name", last.visible and last.position.y + last.size.y <= menu._menu_items[-1].position.y)
	_check("lost and found: opens from the start screen and goes back to it", opened and words[0].visible and not menu._settings_items[0].visible)
	menu.free()
	G.in_menu = false
	Profiles.select(2)
	_check("lost and found: each profile has its own", Found.count("relic", Cfg.RELICS) == 0)
	G.stop_saving()
	for i in [2, 3]:
		Profiles.erase(i)
	G.stop_saving()
	Profiles.current = 0
	Profiles.root = "user://"
	Hall.enabled = was
	Hall.reset()
	Found.reset()


## The locks (Unlocks): each goal is reached by playing, never by calling it.
func _locks() -> void:
	var roll := func(w: Array) -> void:   # the shop comes every 10 forges
		_forge(w)
		if _shop_due():
			G.close_shop()
	var S := Cfg.Shape
	var C := Cfg.Col
	var was := Hall.enabled
	var rel := func() -> int: return Cfg.RELICS.size() - Unlocks.only_open("relic", Cfg.RELICS).size()
	var pot := func() -> int: return Cfg.POTIONS.size() - Unlocks.only_open("potion", Cfg.POTIONS).size()
	_check("locks: none without a profile (tests, robots)", rel.call() == 0 and pot.call() == 0)
	Profiles.root = SAVE_ROOT
	G.stop_saving()
	Hall.enabled = true
	for i in [2, 3]:
		Profiles.erase(i)
	Profiles.current = 0
	Profiles.select(3)
	_check("locks: a new profile has %d relics and %d potions locked, no commons" % [rel.call(), pot.call()], rel.call() == 20 and pot.call() == 4 and Unlocks.GOALS.size() == 24 \
		and Cfg.RELICS.all(func(r: Dictionary) -> bool: return r.tier > 0 or Unlocks.is_open("relic", r.id)))
	var seen := {}
	G.new_run(5)
	for i in 150:
		G._stock_shop()
		for o: Dictionary in G.shop_relics:
			seen["relic:%s" % o.id] = true
		for o: Dictionary in G.shop_potions:
			seen["potion:%s" % o.id] = true
	_check("locks: a locked one is never in the shop (%d kinds seen)" % seen.size(), seen.size() > 55 and seen.keys().all(func(k: String) -> bool: return not Unlocks.GOALS.has(k)))
	var news: Array = []
	var hear := func(kind: String, id: StringName) -> void: news.append("%s:%s" % [kind, id])
	G.unlocked.connect(hear)
	var got := func(what: String) -> bool: return news.count(what) == 1 and Unlocks.is_open(what.get_slice(":", 0), StringName(what.get_slice(":", 1)))
	var plain := func(sh: int, col: int, rar: int) -> Array: return [Part.make(sh, col, rar), Part.make(sh, col, rar), Part.make(sh, col, rar)]
	G.gold = 499
	_check("locks: 499 gold is not 500", not got.call("relic:treasure_map"))
	G.gold = 500
	_check("locks: hold 500 -> Treasure Map", got.call("relic:treasure_map"))
	G.gold = 100
	roll.call(plain.call(S.STAR, C.RED, 0))
	_check("locks: 3 stars -> Ladybug, told once", got.call("relic:ladybug") and news.size() == 2)
	roll.call([Part.make(S.CIRCLE, C.RAINBOW, 0), Part.make(S.SQUARE, C.RAINBOW, 0), Part.make(S.SQUARE, C.RED, 0)])
	G.bench[0] = Potion.make(&"rainbow")
	_check("locks: 2 rainbow are not enough", not got.call("relic:four_leaf_clover"))
	G.use_potion(0, 2)
	_check("locks: a potion helps: 3 rainbow -> Four-Leaf Clover", got.call("relic:four_leaf_clover"))
	roll.call(plain.call(S.CIRCLE, C.RED, 2))
	_check("locks: 3 rare -> Wishbone, not Trophy", got.call("relic:wishbone") and not got.call("relic:trophy"))
	roll.call(plain.call(S.CIRCLE, C.RED, 3))
	_check("locks: 3 epic -> Trophy", got.call("relic:trophy"))
	roll.call([Part.make(S.CIRCLE, C.RED, 5, S.SQUARE, C.BLUE), Part.make(S.CIRCLE, C.RED, 0, S.SQUARE, C.BLUE), Part.make(S.SQUARE, C.RED, 0)])
	_check("locks: 2 doubles on a totem -> Jackpot", got.call("relic:jackpot"))
	roll.call(plain.call(S.CIRCLE, C.RED, 0))
	_check("locks: a mythic sold -> Cauldron; 2 of 10 doubles sold", got.call("relic:cauldron") and Unlocks.progress("relic", &"price_tag") == "2 / 10")
	for i in 4:
		roll.call([Part.make(S.CIRCLE, C.RED, 0, S.SQUARE, C.BLUE), Part.make(S.CIRCLE, C.RED, 0, S.SQUARE, C.BLUE), Part.make(S.SQUARE, C.RED, 4)])
	roll.call(plain.call(S.CIRCLE, C.RED, 4))
	_check("locks: 10 doubles sold -> Price Tag", got.call("relic:price_tag"))
	_check("locks: 7 legendary parts so far", Unlocks.progress("relic", &"crown") == "7 / 10")
	roll.call(plain.call(S.CIRCLE, C.RED, 4))
	_check("locks: 10 legendary parts -> Crown Temple", got.call("relic:crown"))
	G.gold = 100000
	_check("locks: 5000 gained -> Wishing Well", got.call("relic:wishing_well"))
	for i in 9:
		G.strike(0)
	_check("locks: 9 strikes are not 10", not got.call("relic:toaster"))
	G.strike(0)
	_check("locks: 10 strikes on one totem -> Toaster", got.call("relic:toaster"))
	G.bench[0] = Part.make(S.CIRCLE, C.RED, 0, S.SQUARE, C.BLUE)
	G.bench[1] = Part.make(S.CIRCLE, C.RED, 0, S.SQUARE, C.BLUE)
	G.bench_changed.emit()
	_check("locks: 2 doubles on the bench -> Cherries", got.call("relic:cherries"))
	for i in 25:   # one may be refused: the struck part can already be red
		G.bench[0] = Potion.make([&"red", &"blue"][i % 2])
		G.use_potion(0, 0)
	_check("locks: 25 potions used -> Mirror", got.call("potion:mirror"))
	# Fill whole stages the honest way: easy slots, one of them pristine.
	var filled := 0
	for st in 10:
		var before: int = G.stage
		for i in G.shelf.size():
			G.shelf[i].def = {"conds": [], "text": "", "pristine": st < 5 and i < 2}
			G._anvil_changed()
			roll.call(plain.call(S.CIRCLE, C.RED, 0))
			filled += int(G.place(i))
			if filled == 1:
				_check("locks: the first pristine slot -> Tiny Hammer", got.call("relic:small_hammer"))
			if st == 0 and i == 4:
				_check("locks: the bench is not checked before the stage ends", not got.call("relic:sourdough"))
				G.bench[0] = Part.make(S.CIRCLE, C.RED, 0)
		if st == 0:
			_check("locks: a full bench at the end of a stage -> Sourdough", G.stage_done and got.call("relic:sourdough"))
		G.next_stage()
		var want: String = {4: "relic:head_start", 6: "relic:hourglass", 8: "relic:disco_ball", 10: "potion:mulligan"}.get(G.stage, "")
		if want != "" and G.stage > before:
			_check("locks: reach stage %d -> %s" % [G.stage, want], got.call(want))
	_check("locks: win -> Anchor; 10 pristine -> Smudge; %d slots" % filled, G.is_won and filled == 60 and got.call("relic:anchor") and got.call("potion:smudge"))
	G.new_run(6)
	G.gold = 1000000
	for i in 100 - int(Unlocks._n.totems_sold) + 1:
		roll.call(plain.call(S.CIRCLE, C.RED, 0))
	_check("locks: 100 totems sold -> Oven Mitt", got.call("relic:spare_parts"))
	_check("locks: Domino counts slots over runs: %s" % Unlocks.progress("relic", &"domino"), Unlocks.progress("relic", &"domino") == "60 / 100" and rel.call() == 1)
	G.end_run()
	_check("locks: lose -> Extra Time; each told once", got.call("potion:extra_time") and news.size() == 23)
	G.unlocked.disconnect(hear)
	G.save_progress()
	Unlocks.reset()
	_check("locks: kept on disk", rel.call() == 1 and pot.call() == 0 and Unlocks.progress("relic", &"domino") == "60 / 100")
	Profiles.select(2)
	_check("locks: another profile has its own", rel.call() == 20)
	G.gold = 40
	G.save_progress()
	_check("locks: its file doesn't hide the tutorial", FileAccess.file_exists(Profiles.path(Unlocks.FILE)) and Profiles.first_day())
	Found.add("relic", &"trophy")
	_check("locks: something already found is never locked", Unlocks.is_open("relic", &"trophy") and rel.call() == 19)
	Unlocks.unlock_all(2)
	_check("locks: Unlock all, still not found", rel.call() == 0 and pot.call() == 0 and Unlocks.has_all(2) and not Unlocks.has_all(3) and not Found.has("relic", &"anchor"))
	G.stop_saving()
	for i in [2, 3]:
		Profiles.erase(i)
	G.stop_saving()
	Profiles.current = 0
	Profiles.root = "user://"
	Hall.enabled = was
	Hall.reset()
	Found.reset()
	Unlocks.reset()


## A brand new profile's Hall of Fame: every box can be hovered (it crashed, user 2026-12-24).
func _empty_hall() -> void:
	Profiles.root = SAVE_ROOT
	Profiles.current = 3
	Profiles.erase(3)
	G.stop_saving()
	Hall.reset()
	var h: Control = load("res://scripts/ui/hall_screen.gd").new()   # by path: it uses the autoloads
	root.add_child(h)
	h.open()
	var boxes := h.find_children("*", "Control", true, false).filter(func(c: Node) -> bool: return "_trophy" in c)
	var cards := 0
	for b: Control in boxes:
		var t: Object = b.tip_card("")
		if t != null:
			cards += 1
			t.free()
	_check("an empty Hall of Fame can be hovered: %d boxes, %d cards" % [boxes.size(), cards], boxes.size() == 32 and cards == Hall.combos().size())
	# The Runs page: nothing yet, then a win and a loss, newest first.
	var pg: Control = h._pages[2]
	_check("runs page: empty for a new profile", pg.runs.is_empty())
	Profiles.write(Profiles.path(G.RECORDS_PATH), [{"won": true, "stage": 10, "score": 900, "forges": 200, "time": 61, "date": "2027-01-01T10:00:00", "relics": ["paycheck", "ladder", "paycheck", "gone_relic"], "relic_stats": {"paycheck": {"gold": 200, "saved": 0, "strikes": 0, "forges": 0, "free": 0, "fires": 0}}}, {"won": false, "stage": 2, "score": 50, "forges": 30, "time": 9, "date": "2027-01-02T10:00:00", "relics": []}])
	h.open()
	_check("runs page: the newest run first", pg._rows.size() == 2 and pg.picked == 0 and not G.won_run(pg.runs[0]))
	pg.pick(1)
	var icons := pg.find_children("*", "Control", true, false).filter(func(c: Node) -> bool: return "did" in c)
	_check("runs page: a run's relics, counted, without ones the game no longer has", icons.size() == 2 and icons[0].count == 2)
	_check("runs page: what a relic did in that run", G.gains_of(icons[0].did) == ["Gained 200 gold"] and G.gains_of(icons[1].did).is_empty())
	var tip: Object = icons[0].tip_card("")
	_check("runs page: a relic has a card", tip != null)
	tip.free()
	h.free()
	Profiles.current = 0
	Profiles.root = "user://"
	Hall.reset()


## A part's tags say exactly what it counts as, relics included (user, 2026-12-24).
func _part_tags() -> void:
	var T: Variant = load("res://scripts/ui/tooltip_card.gd")   # by path: it uses the autoloads
	var shapes := ["circle", "square", "triangle", "star"]
	var colours := ["red", "blue", "green", "yellow"]
	_check("tags of a plain part", T.part_tags(Part.make(1, 1, 0)) == ["Common", "square", "blue"])
	Part.rainbow_wild = false
	var rb := Part.make(0, 4, 2)
	_check("a rainbow has every colour tag", T.part_tags(rb) == ["Rare", "Rainbow", "circle"] + colours)
	Part.rainbow_wild = true
	_check("... and every shape tag with Beach Ball", T.part_tags(rb) == ["Rare", "Rainbow"] + shapes + colours)
	Part.rainbow_wild = false
	_check("a double has the tags of both halves", T.part_tags(Part.make(3, 0, 3, 1, 3)) == ["Epic", "Double", "square", "star", "red", "yellow"])


func _gone_after_save() -> bool:
	G.save_progress()
	return not FileAccess.file_exists(Profiles.path(Profiles.RUN))


## Puts the snapshot back through a save file and plays the same 25 moves.
func _replay(before: Dictionary) -> String:
	var f := FileAccess.open(SAVE_ROOT + "again.dat", FileAccess.WRITE)
	f.store_var({"version": RunSave.VERSION, "stage": 1, "forges": 1})
	f.store_var(before)
	f.close()
	G.new_run(5)
	RunSave.load_into(G, SAVE_ROOT + "again.dat")
	G._set_part_rules()
	_play(25)
	return var_to_str(_snapshot())


func _halls() -> void:
	var S := Cfg.Shape
	var C := Cfg.Col
	Hall.reset()
	# The three lost kids: their own secret roll, never in a test or robot run by itself.
	_check("lost kids: 1 in 100,000 / 500,000 / 1,000,000", G.lost_for(0.0) == 1 and G.lost_for(0.0000099) == 1 and G.lost_for(0.000011) == 2 and G.lost_for(0.0000125) == 3 and G.lost_for(0.0000131) == 0 and G.lost_for(0.5) == 0)
	var kid := Part.make(S.CIRCLE, C.RED, 2, S.SQUARE, C.BLUE)
	kid.lose(2)
	kid.shape = S.CIRCLE
	kid.color = C.RED
	kid.shape2 = S.STAR
	_check("a lost kid counts as every shape and colour, and nothing changes that", kid.copy().lost == 2 and not kid.is_double() and kid.shape_count(S.CIRCLE) == 1 and kid.shape_count(S.TRIANGLE) == 1 and kid.color_count(C.BLUE) == 1 and kid.rarity == 2)
	Hall.find_kid(2)
	_check("a found kid is remembered", Hall.kid_date(2) != "" and Hall.kid_date(1) == "")
	G.new_run(40)
	var found: Array = []
	G.album_found.connect(func(list: Array) -> void: found.append_array(list))
	var flukes: Array = []
	G.fluke.connect(func(_w: Array, o: float) -> void: flukes.append(o))
	_check("album data: %d combos" % Hall.combos().size(), Hall.combos().size() == 14 and Hall.blanks() == 6)
	for c: Dictionary in Hall.combos():
		print("    album %s: one in %s" % [c.name, G.one_in(Hall.combo_odds(c, G.mods()))])
	_forge([Part.make(S.TRIANGLE, C.YELLOW, 0), Part.make(S.TRIANGLE, C.YELLOW, 1), Part.make(S.TRIANGLE, C.YELLOW, 0)])
	_check("three yellow triangles fill Cheese", found.size() == 1 and found[0].id == "cheese" and Hall.is_found("cheese") and Hall.found_count() == 1)
	_check("the album keeps the totem", Hall.found_totem(found[0]).size() == 3 and Hall.found_totem(found[0])[1].rarity == 1)
	var by := {}
	for c: Dictionary in Hall.combos():
		by[c.id] = c
	_check("epic means exactly epic", Hall.combo_fits([Part.make(S.STAR, C.RED, 3), Part.make(S.SQUARE, C.RED, 3), Part.make(S.CIRCLE, C.BLUE, 3)], by.royal_purple) and not Hall.combo_fits([Part.make(S.STAR, C.RED, 3), Part.make(S.SQUARE, C.RED, 4), Part.make(S.CIRCLE, C.BLUE, 3)], by.royal_purple))
	_check("requirements as points", Hall.points(by.slime) == ["3 green wild shapes"] and Hall.points(by.cherry_on_top) == ["Top: mythic red circle", "Middle: common part", "Bottom: common part"])
	_forge([Part.make(S.TRIANGLE, C.YELLOW, 0), Part.make(S.TRIANGLE, C.YELLOW, 1), Part.make(S.TRIANGLE, C.YELLOW, 0)])
	_check("only once", found.size() == 1)
	_forge([Part.make(S.SQUARE, C.BLUE, 0), Part.make(S.SQUARE, C.BLUE, 1), Part.make(S.CIRCLE, C.BLUE, 0)])
	G.charges = 3
	var tries := 0
	while not Hall.combo_fits(G.anvil, Hall.combos()[1]) and tries < 0:
		tries += 1
	_check("a double never fills a single-part entry", not Hall.part_fits(Part.make(S.SQUARE, C.RED, 0, S.CIRCLE, C.RED), {"shape": "square", "color": "red"}))
	_check("the wild shape only fills wild", not Hall.part_fits(Part.make(S.WILD, C.RED, 0), {"shape": "square", "color": "red"}))
	# A fluke: three mythic rainbow stars.
	_forge([Part.make(S.STAR, C.RAINBOW, 5), Part.make(S.STAR, C.RAINBOW, 5), Part.make(S.STAR, C.RAINBOW, 5)])
	_check("a fluke is spotted (one in %s)" % (G.one_in(flukes[0]) if not flukes.is_empty() else "-"), flukes.size() == 1 and flukes[0] < Cfg.HALL_ODDS)
	_check("and fills Rainbow Trinity", Hall.is_found("rainbow_trinity"))
	_check("saving it is optional and once", G.save_fluke() and not G.save_fluke() and Hall.flukes().size() == 1)
	G.charges = 3
	G.strike(0)
	G.strike(0)
	var n := flukes.size()
	_check("a struck totem is never a fluke", not G.is_straight() and n == 1)
	_forge([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.SQUARE, C.RED, 0), Part.make(S.SQUARE, C.BLUE, 0)])
	_check("an ordinary forge is no fluke", flukes.size() == 1)
	Hall.reset()


## Double Rainbow, Ice Cube, the score and the end screen (2026-12-27).
func _end_of_run() -> void:
	var S := Cfg.Shape
	var C := Cfg.Col
	if _shop_due():
		G.close_shop()
	_check("forge limits 20 .. 60", range(1, 11).map(func(s: int) -> int: return Stages.limit(s)) == [20, 25, 30, 35, 40, 45, 50, 53, 56, 60])
	for id: StringName in [&"double_rainbow", &"ice_cube"]:
		_check("%s has its art" % id, load("res://scripts/ui/relic_icon.gd").art(id) != null)
	# Double Rainbow: a double with one rainbow half is enough; a double or a rainbow alone isn't.
	var met := func(top: Part) -> int:
		G.new_run(91)
		G.gain_relic(&"double_rainbow")
		G.set_shelf([{"conds": [{"t": "shape_at", "pos": 0, "shape": S.STAR}, {"t": "shape_at", "pos": 1, "shape": S.STAR}]}])
		_forge([top, Part.make(S.SQUARE, C.RED, 0), Part.make(S.TRIANGLE, C.GREEN, 0)])
		return (G.shelf[0].def.get("met", []) as Array).size()
	_check("double rainbow: one rainbow half meets one requirement", met.call(Part.make(S.CIRCLE, C.RED, 0, S.CIRCLE, C.RAINBOW)) == 1)
	_check("double rainbow: a plain double or a single rainbow does nothing", met.call(Part.make(S.CIRCLE, C.RED, 0, S.CIRCLE, C.RED)) == 0 and met.call(Part.make(S.CIRCLE, C.RAINBOW, 0)) == 0)
	# It can meet the last requirement too: the slot fills, or (Pristine) takes any pristine totem.
	var last := func(pristine: bool) -> void:
		G.new_run(91)
		G.gain_relic(&"double_rainbow")
		G.set_shelf([{"conds": [{"t": "shape_at", "pos": 0, "shape": S.STAR}], "pristine": pristine}])
		_forge([Part.make(S.CIRCLE, C.RED, 0, S.CIRCLE, C.RAINBOW), Part.make(S.SQUARE, C.RED, 0), Part.make(S.TRIANGLE, C.GREEN, 0)])
	last.call(true)
	_check("double rainbow: a pristine slot's last one, then this totem fits", G.shelf[0].totem == null and G.slot_fits(0) and G.place(0) and G.stage_done)
	last.call(false)
	_check("double rainbow: a slot's last one fills it and clears the stage", G.shelf[0].totem != null and G.stage_done and not G.lost)
	G.next_stage()
	_check("and the next stage goes on", G.stage == 2 and not G.stage_done and _forge())
	# Ice Cube: every blue square a forge or a strike rolls.
	G.new_run(91)
	G.gain_relic(&"ice_cube")
	var g: int = G.gold
	_forge([Part.make(S.SQUARE, C.BLUE, 0), Part.make(S.SQUARE, C.RED, 0), Part.make(S.CIRCLE, C.BLUE, 0)])
	_check("ice cube: a blue square pays 20, a red square or a blue circle nothing", G.gold == g + 20)
	_check("ice cube: both halves of a double count", Part.make(S.SQUARE, C.BLUE, 0, S.SQUARE, C.BLUE).both_count(S.SQUARE, C.BLUE) == 2 and Part.make(S.SQUARE, C.RED, 0, S.CIRCLE, C.BLUE).both_count(S.SQUARE, C.BLUE) == 0)
	var ok := true
	var hits := 0
	for k in 80:
		_forge([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.CIRCLE, C.RED, 0), Part.make(S.CIRCLE, C.RED, 0)])
		G.charges = 1
		g = G.gold
		G.strike(0)
		var n: int = (G.anvil[0] as Part).both_count(S.SQUARE, C.BLUE)
		hits += n
		ok = ok and G.gold == g + 20 * n
		if _shop_due():
			G.close_shop()
	_check("ice cube: strikes pay too (%d in 80)" % hits, ok and hits > 0)
	# The score: the parts in slots by rarity, and forges left when a stage is cleared.
	G.new_run(92)
	_check("a new run starts at 0", G.score() == 0 and G.gold_earned == 0 and G.strikes_run == 0)
	G.set_shelf([{"conds": [{"t": "shape_at", "pos": 0, "shape": S.CIRCLE}]}])
	_forge([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.CIRCLE, C.RED, 2), Part.make(S.CIRCLE, C.RED, 5)])
	var spare: int = G.forges_left()
	g = G.gold
	G.place(0)
	_check("score: 10 + 50 + 1000, and 20 per forge left", G.totem_points == 1060 and G.spare_forges == spare and G.score() == 1060 + 20 * spare)
	# Extras (user, 2027-01-02): rainbow 100, wild 150, double 500; each half of a double counts.
	_check("score: a common rainbow 110, wild 160, rainbow wild 260", [Part.make(S.CIRCLE, C.RAINBOW, 0), Part.make(S.WILD, C.RED, 0), Part.make(S.WILD, C.RAINBOW, 0)].map(func(p: Part) -> int: return G.part_points(p)) == [110, 160, 260])
	_check("score: a common double 510, one half wild 660, both rainbow wild 1010", [Part.make(S.CIRCLE, C.RED, 0, S.CIRCLE, C.RED), Part.make(S.CIRCLE, C.RED, 0, S.WILD, C.RED), Part.make(S.WILD, C.RAINBOW, 0, S.WILD, C.RAINBOW)].map(func(p: Part) -> int: return G.part_points(p)) == [510, 660, 1010])
	_check("gold earned counts gains, not the starting gold", G.gold_earned == G.gold - g and G.gold_earned > 0)
	G.gold -= 5
	_check("spending doesn't lower it", G.gold_earned == G.gold + 5 - g)
	# Umbrella: carried forges aren't counted twice.
	G.new_run(92)
	G.gain_relic(&"umbrella")
	G.set_shelf([{"conds": [{"t": "shape_at", "pos": 0, "shape": S.CIRCLE}]}])
	_forge([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.CIRCLE, C.RED, 0), Part.make(S.CIRCLE, C.RED, 0)])
	spare = G.forges_left()
	G.place(0)
	_check("score: forges the Umbrella carries wait", G.carry > 0 and G.spare_forges == spare - G.carry)
	_check("what each relic did is kept with the run", RunSave.names(G).has("relic_stats"))
	_check("the end numbers are saved with the run", ["gold_earned", "strikes_run", "totem_points", "spare_forges"].all(func(n: String) -> bool: return RunSave.names(G).has(n)))
	# Records: old ones are wins; losses don't count as wins; the best score is never dropped.
	_check("records: old wins, new losses", G.won_run({"forges": 200}) and not G.won_run({"forges": 90, "won": false}))
	_check("records: the best score stays", G._least_run([{"score": 900, "forges": 9, "won": false}, {"score": 5, "forges": 9}, {"score": 7, "forges": 9, "won": false}, {"score": 1, "forges": 9}]) == 2)
	# The screen, on a loss.
	var ov = load("res://scripts/ui/win_overlay.gd").new()
	root.add_child(ov)
	G.new_run(93)
	_forge()
	G.end_run()
	_check("a lost run shows the same screen", ov.visible and ov.rows().size() == 7 and G.last_record.won == false)
	G.last_record.merge({"best_before": 500, "new_best": false}, true)
	var a: String = ov.best_line()
	G.last_record.merge({"best_before": 0, "new_best": true}, true)
	_check("best line: '%s' / '%s'" % [a, ov.best_line()], a == "Best: 500" and ov.best_line() == "New best!")
	ov._again()
	_check("Play again: a fresh run, the screen closes", not ov.visible and not G.lost and G.forges == 0)
	ov.free()
	G.new_run(5)


## The eleven relics of 2026-12-27.
func _relics_eleven() -> void:
	var S := Cfg.Shape
	var C := Cfg.Col
	var plain := func(r: int) -> Array: return [Part.make(S.CIRCLE, C.RED, r), Part.make(S.SQUARE, C.BLUE, r), Part.make(S.TRIANGLE, C.GREEN, r)]
	var fresh := func(id: StringName) -> void:
		if _shop_due():
			G.close_shop()
		G.new_run(91)
		G.gain_relic(id)
	for id: StringName in [&"band_aid", &"cash_register", &"yo_yo", &"worm", &"balloon", &"fishing_rod", &"birthday_cake", &"rubber_band", &"ice_cream", &"sardine", &"lantern"]:
		if load("res://scripts/ui/relic_icon.gd").art(id) == null:
			_check("%s has its art" % id, false)
	# Band-Aid: only a strike that lowers the rarity pays.
	fresh.call(&"band_aid")
	var ok := true
	var drops := 0
	for k in 40:
		_forge(plain.call(2))
		G.charges = 1
		var g: int = G.gold
		G.strike(0)
		var drop: bool = (G.anvil[0] as Part).rarity < 2
		drops += 1 if drop else 0
		ok = ok and G.gold - g == (Cfg.BAND_AID_GOLD if drop else 0)
		if _shop_due():
			G.close_shop()
	_check("band-aid: 3 gold only when the rarity drops (%d of 40)" % drops, ok and drops > 0 and drops < 40)
	# Yo-Yo: the same shape gives the strike back, free or paid.
	fresh.call(&"yo_yo")
	ok = true
	var kept := [0, 0]
	for k in 60:
		_forge(plain.call(0))
		G.gold = 100
		G.charges = k % 2
		var cost: int = G.gold_strike_cost()
		G.strike(0)
		var p: Part = G.anvil[0]
		var same: bool = p.shape == S.CIRCLE and not p.is_double()
		kept[k % 2] += 1 if same else 0
		if k % 2 == 1:
			ok = ok and G.charges == (1 if same else 0) and G.gold == 100
		else:
			ok = ok and G.gold == (100 if same else 100 - cost) and G.paid_strikes == (0 if same else 1)
		if _shop_due():
			G.close_shop()
	_check("yo-yo: the same shape is free (%d paid, %d free strikes back)" % kept, ok and kept[0] > 0 and kept[1] > 0)
	# Cash Register: every 5th sale pays double, and the count shows it coming.
	fresh.call(&"cash_register")
	_forge(plain.call(3))
	var base: int = G.totem_price()
	var pays: Array = []
	var lefts: Array = []
	for k in 10:
		lefts.append(G.register_left())
		var g: int = G.gold
		var cost: int = G.forge_cost()
		_forge(plain.call(3))
		pays.append((G.gold - g + cost) / base)
		if _shop_due():
			G.close_shop()
	_check("cash register: every 5th sale x2 %s" % str(pays), pays == [1, 1, 1, 1, 2, 1, 1, 1, 1, 2] and lefts == [5, 4, 3, 2, 1, 5, 4, 3, 2, 1])
	# Worm: every rarity grows by 0.2%, common too; potions don't feed it.
	fresh.call(&"worm")
	ok = true
	for r in 6:
		var was: float = G.mods().rarity[r]
		G.bench[0] = Part.make(S.CIRCLE, C.RED, r)
		G.bin_bench(0)
		ok = ok and is_equal_approx(G.worm_pts[r], 0.002) and G.mods().rarity[r] > was
		G.worm_pts[r] = 0.0
	G.worm_pts[0] = 0.002
	G.worm_pts[3] = 0.004
	var sum := 0.0
	for x in G.mods().rarity:
		sum += x
	G.bench[0] = Potion.make(&"soap")
	G.bin_bench(0)
	_check("worm: +0.2%% of the recycled rarity, and they still add up to 100%% (%s)" % load("res://scripts/ui/tooltip_card.gd").counter_line(&"worm"), ok and is_equal_approx(sum, 1.0) and is_equal_approx(G.worm_pts[0] + G.worm_pts[3], 0.006))
	# Sardine: a bench part goes up, never a mythic, never the one in the bin.
	fresh.call(&"sardine")
	G.bench[0] = Part.make(S.CIRCLE, C.RED, 0)
	G.bench[1] = Part.make(S.CIRCLE, C.RED, 4)
	G.bin_bench(0)
	_check("sardine: the other bench part goes up a rarity", G.bench[1].rarity == 5)
	G.bench[0] = Part.make(S.CIRCLE, C.RED, 0)
	G.bin_bench(0)
	_check("sardine: a mythic stays", G.bench[1].rarity == 5)
	# On fill: Balloon, Ice Cream, Birthday Cake.
	fresh.call(&"balloon")
	G.gain_relic(&"ice_cream")
	G.gain_relic(&"birthday_cake")
	G.set_shelf([{"conds": [{"t": "shape_at", "pos": 0, "shape": S.CIRCLE}]}, {"conds": [{"t": "shape_at", "pos": 0, "shape": S.STAR}]}])
	G.bench[0] = Part.make(S.SQUARE, C.RED, 1)
	_forge(plain.call(0))
	var limit: int = G.forge_limit()
	G.place(0)
	_check("balloon: the bench part goes up on a fill", G.bench[0].rarity == 2)
	_check("ice cream: +1 forge on a fill", G.forge_limit() == limit + 1)
	var armed: bool = G.cake_ready
	_forge()
	_check("birthday cake: the next forge has a double, once", armed and not G.cake_ready and G.anvil.any(func(p: Part) -> bool: return p.is_double()))
	# Rubber Band: three commons give the forge back.
	fresh.call(&"rubber_band")
	var left: int = G.forges_left()
	_forge(plain.call(0))
	_check("rubber band: three commons, the forge comes back", G.forges_left() == left)
	_forge([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.SQUARE, C.BLUE, 1), Part.make(S.TRIANGLE, C.GREEN, 0)])
	_check("rubber band: not with an uncommon", G.forges_left() == left - 1)
	# Fishing Rod: 1% more each sale, back to 1% with a potion; a full bench keeps the chance.
	fresh.call(&"fishing_rod")
	_check("fishing rod: starts at 1%, one copy only", is_equal_approx(G.rod_chance(), 0.01) and G.relic_maxed(&"fishing_rod"))
	ok = true
	var got := 0
	for k in 60:
		var n: int = G.rod_n
		G.bench = [null, null] as Array
		G._fish()
		var potion: bool = G.bench[0] is Potion
		got += 1 if potion else 0
		ok = ok and G.rod_n == (0 if potion else n + 1)
	_check("fishing rod: +1%% a sale, resets on a potion (%d in 60 sales)" % got, ok and got >= 2 and got <= 12)
	G.rod_n = 99
	G.bench = [Potion.make(&"soap"), Potion.make(&"soap")] as Array
	G._fish()
	_check("fishing rod: a full bench keeps the chance", G.rod_n == 100 and is_equal_approx(G.rod_chance(), 1.0))
	G.bench[0] = null
	_forge(plain.call(0))
	_forge(plain.call(0))
	_check("fishing rod: works on a real sale", G.bench[0] is Potion and G.rod_n == 0)
	# Lantern: each gold gain.
	fresh.call(&"lantern")
	var myth: float = G.mods().rarity[5]
	G.gold += 5
	G.gold += 50
	G.gold -= 20
	_check("lantern: mythic +0.01% per gold gain", is_equal_approx(G.lantern_pts, 0.0002) and is_equal_approx(G.mods().rarity[5], myth + 0.0002))
	# Saved with the run, and gone in a new one.
	G.worm_pts[2] = 0.004
	var saved = RunSave.pack(G.worm_pts)
	_check("the counters are saved with the run", ["worm_pts", "lantern_pts", "register_n", "rod_n", "cake_ready"].all(func(n: String) -> bool: return RunSave.names(G).has(n)) and RunSave.unpack(saved) == G.worm_pts)
	G.new_run(92)
	_check("a new run starts them over", G.worm_pts == [0.0, 0.0, 0.0, 0.0, 0.0, 0.0] and G.lantern_pts == 0.0 and G.rod_n == 0)
	# Every relic at once (Four-Leaf Clover) and nothing loops.
	G.relics.assign(Cfg.RELICS.map(func(r: Dictionary) -> StringName: return r.id))
	G._set_part_rules()
	_forge([Part.make(S.CIRCLE, C.RAINBOW, 0), Part.make(S.CIRCLE, C.RAINBOW, 0), Part.make(S.CIRCLE, C.RAINBOW, 0)])
	_check("every relic owned at once: a rainbow forge works", G.has_totem() and G.relics.size() == Cfg.RELICS.size())
	G.new_run(93)
	# The relics panel scrolls only when it's full: 30 icons fit, 31 don't.
	G.new_run(93)
	var scr: Control = root.get_children().filter(func(n: Node) -> bool: return "_relic_scroll" in n)[0]
	var fits: Array = []
	for k in [36, 37]:
		G.relics.clear()
		for i in k:
			G.relics.append(Cfg.RELICS[i].id)
		scr._rebuild_relics()
		fits.append(scr._relic_row.get_child_count() == k and scr._relic_row.get_parent().get_combined_minimum_size().x <= scr._relic_scroll.size.x)
	var per_row := int((float(scr._relic_row.custom_minimum_size.x) + scr.RELIC_GAP) / (96 + scr.RELIC_GAP))
	_check("the relics panel holds 36, then scrolls (%d a row, %d rows)" % [per_row, scr.RELIC_ROWS], fits == [true, true] and per_row * scr.RELIC_ROWS == 36 and scr._relic_scroll.size.y >= scr.RELIC_ROWS * 104 - 8)
	G.new_run(93)
	# A used free strike pops on the meter; a new totem with fewer strikes doesn't.
	var meter: Control = load("res://scripts/ui/charge_meter.gd").new()
	_forge(plain.call(0))
	G.charges = 3
	meter._process(0.0)
	G.charges = 2
	meter._process(0.0)
	var popped: bool = meter._pops.keys() == [2]
	meter._process(1.0)
	popped = popped and meter._pops.is_empty()
	G.charges = 5
	meter._process(0.0)
	if _shop_due():
		G.close_shop()
	_forge(plain.call(0))
	meter._process(0.0)
	_check("a used strike's icon pops, a new totem's don't", popped and G.charges < 5 and meter._pops.is_empty())
	meter.free()


## Handoff 2 (2026-12-17): the 14 new relics, the 23 potions, chains and requirements.
func _new_content() -> void:
	var S := Cfg.Shape
	var C := Cfg.Col
	if _shop_due():
		G.close_shop()
	_check("107 relics and 24 potions", Cfg.RELICS.size() == 107 and Cfg.POTIONS.size() == 24)
	var tiers := [0, 0, 0, 0]
	for r in Cfg.RELICS:
		tiers[r.tier] += 1
	_check("relic tiers 24 / 30 / 35 / 18 (%s)" % str(tiers), tiers == [24, 30, 35, 18])
	var ptiers := [0, 0, 0, 0]
	for p in Cfg.POTIONS:
		ptiers[p.tier] += 1
	_check("potion tiers 13 / 3 / 4 / 4 (%s)" % str(ptiers), ptiers == [13, 3, 4, 4])
	for r in Cfg.RELICS:
		if Cfg.relic_text(r.id) == "":
			_check("relic %s has text" % r.id, false)
	for p in Cfg.POTIONS:
		if Cfg.potion_text(p.id) == "":
			_check("potion %s has text" % p.id, false)
	_check("start-of-stage cards have no colon", Cfg.relic_text(&"paycheck").begins_with("At the start of each stage, gain"))
	_check("on-forge cards start with On forge", Cfg.relic_text(&"jackpot").begins_with("On forge: if two parts are doubles"))
	# Paycheck and Parcel at the start of a stage.
	G.new_run(71)
	G.gain_relic(&"paycheck")
	G.gain_relic(&"paycheck")
	G.gain_relic(&"parcel")
	var g: int = G.gold
	G.debug_clear_stage()
	G.next_stage()
	_check("paycheck x2: +%d gold at the stage start" % (2 * Cfg.PAYCHECK_GOLD), G.gold - g >= 2 * Cfg.PAYCHECK_GOLD)
	_check("parcel: a part on the bench", G.bench[0] is Part)
	# Dirty Sock: same colours trigger the on-fill relics (Chili Pepper).
	G.new_run(72)
	G.gain_relic(&"dirty_sock")
	G.gain_relic(&"hot_hand")
	_forge([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.SQUARE, C.RED, 0), Part.make(S.STAR, C.RAINBOW, 0)])
	_check("dirty sock: chili pepper is ready", G.chili_ready)
	# Jackpot: two doubles trigger the start-of-stage relics, once per chain.
	G.new_run(73)
	G.gain_relic(&"jackpot")
	G.gain_relic(&"paycheck")
	g = G.gold
	_forge([Part.make(S.CIRCLE, C.RED, 0, S.STAR, C.BLUE), Part.make(S.SQUARE, C.RED, 0, S.SQUARE, C.GREEN), Part.make(S.STAR, C.BLUE, 0)])
	_check("jackpot: paycheck pays once", G.gold - g == Cfg.PAYCHECK_GOLD)
	# Four-Leaf Clover: every relic fires once; Jackpot inside it can't fire Paycheck twice.
	G.new_run(74)
	G.gain_relic(&"four_leaf_clover")
	G.gain_relic(&"paycheck")
	G.gain_relic(&"jackpot")
	G.gain_relic(&"ink_bottle")
	g = G.gold
	_forge([Part.make(S.CIRCLE, C.RAINBOW, 0, S.STAR, C.RAINBOW), Part.make(S.SQUARE, C.RAINBOW, 0, S.STAR, C.RAINBOW), Part.make(S.STAR, C.RAINBOW, 0)])
	_check("clover: paycheck once and ink bottle once (%d)" % (G.gold - g), G.gold - g == Cfg.PAYCHECK_GOLD + Cfg.INK_BOTTLE_GOLD)
	# Metronome: every 10th forge the on-forge relics trigger again.
	G.new_run(75)
	G.gain_relic(&"metronome")
	G.gain_relic(&"ink_bottle")
	G.forges = Cfg.METRONOME_EVERY - 1
	g = G.gold
	_forge([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.SQUARE, C.RED, 0), Part.make(S.STAR, C.RED, 0)])
	var sale: int = 0
	_check("metronome: ink bottle twice on the 10th forge", G.gold - g == 2 * Cfg.INK_BOTTLE_GOLD)
	# Ladybug: all stars meet one requirement, a slot's last one too.
	G.new_run(76)
	G.gain_relic(&"ladybug")
	G.set_shelf([{"conds": [{"t": "shape_at", "pos": 0, "shape": S.CIRCLE}, {"t": "color_at", "pos": 0, "color": C.RED}]},
		{"conds": [{"t": "shape_at", "pos": 0, "shape": S.SQUARE}, {"t": "color_at", "pos": 1, "color": C.BLUE}]}])
	_forge([Part.make(S.STAR, C.RED, 0), Part.make(S.STAR, C.GREEN, 0), Part.make(S.STAR, C.YELLOW, 0)])
	_check("ladybug: one requirement met", G.shelf.reduce(func(n: int, s: Dictionary) -> int: return n + (s.def.get("met", []) as Array).size(), 0) == 1)
	G.shelf[0].def.conds = [{"t": "shape_at", "pos": 0, "shape": S.CIRCLE}]
	G.shelf[1].def.conds = [{"t": "shape_at", "pos": 0, "shape": S.CIRCLE}]
	_forge([Part.make(S.STAR, C.RED, 0), Part.make(S.STAR, C.GREEN, 0), Part.make(S.STAR, C.YELLOW, 0)])
	_check("ladybug meets a last requirement and fills the slot", G.shelf.filter(func(s: Dictionary) -> bool: return s.totem != null).size() == 1)
	# Domino finishing the stage from inside another fill clears it once.
	G.new_run(76)
	G.gain_relic(&"domino")
	var once := true
	var fills := 0
	for k in 60:
		G.stage = 1
		G.stage_done = false
		G.stage_log.clear()
		G.set_shelf([{"conds": [{"t": "shape_at", "pos": 0, "shape": S.CIRCLE}]}, {"conds": [{"t": "shape_at", "pos": 0, "shape": S.SQUARE}]}])
		_forge([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.STAR, C.GREEN, 0), Part.make(S.STAR, C.YELLOW, 0)])
		G.place(0)
		var both: bool = G.shelf[1].totem != null
		fills += 1 if both else 0
		once = once and G.stage_done == both and G.stage_log.size() == (1 if both else 0)
		G.stage_done = false
		if _shop_due():
			G.close_shop()
	_check("domino: finishing a stage clears it once (%d of 60)" % fills, once and fills > 0)
	# Pineapple: a one-requirement slot is filled at the start of the stage.
	G.new_run(76)
	G.gain_relic(&"head_start")
	G.pyramids[1] = [{"conds": [{"t": "shape_at", "pos": 0, "shape": S.CIRCLE}], "band": Vector2(0, 1)}, {"conds": [{"t": "shape_at", "pos": 0, "shape": S.SQUARE}], "band": Vector2(0, 1)}]
	G.debug_clear_stage()
	G.next_stage()
	_check("pineapple can fill a slot at the start", G.stage == 2 and G.filled_count() == 1 and not G.stage_done)
	# Wish needs its slot open.
	G.new_run(76)
	G.set_shelf([{"conds": [{"t": "shape_at", "pos": 0, "shape": S.CIRCLE}, {"t": "shape_at", "pos": 1, "shape": S.CIRCLE}]}, {"conds": [{"t": "shape_at", "pos": 0, "shape": S.SQUARE}]}])
	# Wish: meets the last requirement and fills the slot; as many per slot as you like (user, 2027-01-02).
	G.bench[0] = Potion.make(&"wish")
	g = G.gold
	_check("wish fills a one-requirement slot", G.use_potion_slot(0, 1) and G.shelf[1].totem != null and G.gold > g)
	G.bench[0] = Potion.make(&"wish")
	_check("wish is refused on a filled slot", not G.potion_can_slot(0, 1))
	# The next Wish works on a slot that had one.
	G.set_shelf([{"conds": [{"t": "shape_at", "pos": 0, "shape": S.CIRCLE}, {"t": "shape_at", "pos": 1, "shape": S.CIRCLE}]}])
	G.bench[0] = Potion.make(&"wish")
	G.bench[1] = Potion.make(&"wish")
	_check("two wishes on one slot fill it", G.use_potion_slot(0, 0) and G.shelf[0].totem == null and G.potion_can_slot(1, 0) and G.use_potion_slot(1, 0) and G.shelf[0].totem != null)
	G.new_run(76)
	G.set_shelf([{"conds": [{"t": "shape_at", "pos": 0, "shape": S.CIRCLE}]}])
	G.bench[0] = Potion.make(&"wish")
	# Wish on a Pristine slot: the pristine requirement stays.
	G.set_shelf([{"conds": [{"t": "shape_at", "pos": 0, "shape": S.CIRCLE}], "pristine": true}])
	_check("wish on a pristine slot leaves it waiting for a pristine totem", G.use_potion_slot(0, 0) and G.shelf[0].totem == null and G.shelf[0].text == "Any totem")
	# Mulligan: a new slot of the same band, once.
	G.new_run(77)
	var old: String = JSON.stringify(G.shelf[3].def.conds)
	G.bench[0] = Potion.make(&"mulligan")
	_check("mulligan replaces the slot", G.use_potion_slot(0, 3) and JSON.stringify(G.shelf[3].def.conds) != old and G.shelf[3].def.mulled)
	G.bench[0] = Potion.make(&"mulligan")
	_check("a slot can only be shuffled once", not G.potion_can_slot(0, 3))
	# Sourdough (Handoff 3): on stage end every bench part goes up one rarity; mythic stays,
	# potions untouched; it fires before the next stage is dealt.
	G.new_run(80)
	G.gain_relic(&"sourdough")
	_check("sourdough card", Cfg.relic_text(&"sourdough") == "On stage end: every part on your bench goes up one rarity.")
	G.bench[0] = Part.make(S.CIRCLE, C.RED, Cfg.Rarity.RARE)
	G.bench[1] = Potion.make(&"smudge")
	var st: int = G.stage
	G.debug_clear_stage()
	_check("sourdough waits for Continue", (G.bench[0] as Part).rarity == Cfg.Rarity.RARE)
	G.next_stage()
	_check("sourdough: rare -> epic, potion kept", G.stage == st + 1 and (G.bench[0] as Part).rarity == Cfg.Rarity.EPIC and G.bench[1] is Potion)
	G.bench[0] = Part.make(S.SQUARE, C.BLUE, Cfg.Rarity.MYTHIC)
	G.debug_clear_stage()
	G.next_stage()
	_check("sourdough: mythic stays mythic", (G.bench[0] as Part).rarity == Cfg.Rarity.MYTHIC)
	# Moth (id leaky_bucket): a bench slot; each stage start one random bench part that can drops a rarity.
	G.new_run(82)
	G.gain_relic(&"leaky_bucket")
	G.gain_relic(&"leaky_bucket")
	_check("moth: one more bench slot, unique", G.bench.size() == Cfg.BENCH_START + 1 and G.relic_count(&"leaky_bucket") == 1)
	G.bench[0] = Part.make(S.STAR, C.RED, Cfg.Rarity.EPIC)
	G.bench[1] = Part.make(S.CIRCLE, C.BLUE, Cfg.Rarity.COMMON)
	G.bench[2] = Potion.make(&"star")
	G.debug_clear_stage()
	_check("moth: nothing before Continue", (G.bench[0] as Part).rarity == Cfg.Rarity.EPIC)
	G.next_stage()
	_check("moth: epic -> rare; common and potion stay", (G.bench[0] as Part).rarity == Cfg.Rarity.RARE and (G.bench[1] as Part).rarity == Cfg.Rarity.COMMON and G.bench[2] is Potion)
	G.bench[1] = Part.make(S.CIRCLE, C.BLUE, Cfg.Rarity.MYTHIC)
	G.debug_clear_stage()
	G.next_stage()
	_check("moth: only one part drops", (G.bench[0] as Part).rarity + (G.bench[1] as Part).rarity == Cfg.Rarity.RARE + Cfg.Rarity.MYTHIC - 1)
	for k in 3:
		G.gain_relic(&"deep_bench")
	_check("the bench never goes past 4: bucket and one cone", G.bench.size() == 4 and G.relic_count(&"deep_bench") == 1)
	G.new_run(83)
	G.gain_relic(&"deep_bench")
	G.gold = 9999
	G.open_shop()
	G.shop_relics.assign([{"id": &"leaky_bucket", "price": 10, "sold": false}, {"id": &"deep_bench", "price": 10, "sold": false}])
	G.buy_relic(1)
	var bg: int = G.gold
	_check("a bench relic past 4 spots is refused and costs nothing", G.bench.size() == 4 and not G.buy_relic(0) and G.gold == bg and not G.has_relic(&"leaky_bucket"))
	G.close_shop()
	var bench_out := true
	for k in 40:
		G.open_shop()
		for o in G.shop_relics:
			bench_out = bench_out and not Cfg.BENCH_RELICS.has(o.id)
		G.close_shop()
	_check("a full bench: no more bench relics in the shop", bench_out)
	# Tiny Hammer: the first bench part put on each totem doesn't break pristine; the second does.
	G.new_run(81)
	G.gain_relic(&"small_hammer")
	_forge([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.SQUARE, C.BLUE, 0), Part.make(S.TRIANGLE, C.GREEN, 0)])
	G.gold = 999
	var hb := Part.make(S.STAR, C.YELLOW, 2)
	hb.benched = true
	G.bench[0] = hb
	_check("small hammer: first bench part keeps the totem pristine", G.bench_to_anvil(0, 1) and G.is_pristine())
	_check("potions warn that they break pristine", G.potion_breaks_pristine(&"rainbow") and G.potion_breaks_pristine(&"midas") and not G.potion_breaks_pristine(&"soap") and not G.potion_breaks_pristine(&"extra_time") and not G.potion_breaks_pristine(&"wish"))
	_check("small hammer: the second bench part breaks it", G.bench_to_anvil(0, 2) and not G.is_pristine())
	_check("potions: no warning once pristine is gone", not G.potion_breaks_pristine(&"rainbow"))
	# Both hammers have every frame, whichever is picked in Settings.
	var hset: Variant = load("res://scripts/settings.gd")
	var hwas: int = hset.hammer
	var hok := true
	for hi in hset.HAMMERS.size():
		for hn in range(1, 11):
			hok = hok and ResourceLoader.exists("res://art/ui/%s_%02d.png" % [hset.HAMMERS[hi][1], hn])
	_check("hammers: every look has its ten frames", hok and hset.HAMMERS.size() == 2 and hwas < 2)
	# Smudge: a Pristine slot no longer needs a pristine totem; only on Pristine slots.
	G.new_run(79)
	G.shelf[2].def.pristine = false
	G.bench[0] = Potion.make(&"smudge")
	_check("smudge only on a pristine slot", not G.potion_can_slot(0, 2))
	G.shelf[2].def.pristine = true
	_check("smudge removes pristine", G.use_potion_slot(0, 2) and not G.shelf[2].def.pristine)
	# Potions on parts, pristine and Soap.
	G.new_run(78)
	_forge([Part.make(S.CIRCLE, C.RED, 1), Part.make(S.SQUARE, C.BLUE, 0), Part.make(S.TRIANGLE, C.GREEN, 5)])
	G.bench[0] = Potion.make(&"star")
	_check("star potion: the part becomes a star", G.use_potion(0, 1) and (G.anvil[1] as Part).shape == S.STAR)
	_check("a potion breaks pristine and the straight forge", not G.is_pristine() and not G.is_straight())
	G.bench[0] = Potion.make(&"soap")
	_check("soap: pristine again, still not straight", G.use_potion(0, -1) and G.is_pristine() and not G.is_straight())
	G.charges = 2
	var kept: Part = G.anvil[0]
	_check("soap: a strike keeps it pristine", G.strike(0) and G.is_pristine())
	G.anvil[0] = kept   # the checks below use this part
	G.bench[0] = Potion.make(&"booster")
	_check("booster refuses a mythic part", not G.potion_can_target(0, 2) and G.potion_can_target(0, 0))
	G.bench[0] = Potion.make(&"downgrade")
	_check("downgrade refuses a common part", not G.potion_can_target(0, 1))
	G.bench[0] = Potion.make(&"mirror")
	_check("mirror: can't go on the top part", not G.potion_can_target(0, 0))
	_check("mirror copies the part above", G.use_potion(0, 1) and (G.anvil[1] as Part).shape == S.CIRCLE and (G.anvil[1] as Part).rarity == 1)
	G.bench[0] = Potion.make(&"tint")
	_check("tint takes the colour above", G.use_potion(0, 2) and (G.anvil[2] as Part).color == C.RED)
	G.bench[0] = Potion.make(&"double")
	_check("double: a second shape", G.use_potion(0, 0) and (G.anvil[0] as Part).is_double())
	G.bench[0] = Potion.make(&"double")
	_check("double refuses a double", not G.potion_can_target(0, 0))
	G.bench[0] = Potion.make(&"rainbow")
	_check("rainbow potion paints both halves of a double", G.use_potion(0, 0) and (G.anvil[0] as Part).colors() == [C.RAINBOW, C.RAINBOW])
	G.bench[0] = Potion.make(&"triangle")
	_check("shape potion changes both shapes of a double", G.use_potion(0, 0) and (G.anvil[0] as Part).shape == S.TRIANGLE and (G.anvil[0] as Part).shape2 == S.TRIANGLE)
	G.bench[0] = Potion.make(&"midas")
	sale = G.sale_price()
	_check("midas: the totem sells for double", G.use_potion(0, -1) and G.sale_price() == sale + G.totem_price())
	G.bench[0] = Potion.make(&"extra_time")
	var lim: int = G.forge_limit()
	_check("extra time: +%d forges" % Cfg.EXTRA_TIME_FORGES, G.use_potion(0, -1) and G.forge_limit() == lim + Cfg.EXTRA_TIME_FORGES)
	G.strike(0)
	G.bench[0] = Potion.make(&"refill")
	_check("refill: free strikes back to full", G.use_potion(0, -1) and G.charges == G.strikes_given)
	# Odds relics (2026-12-19): Top Hat / Belt / Old Boot, Wishbone, Snowball, Cherries, Treasure Map.
	var b2 := Chances.best_of_two(Chances.base().rarity)
	var r1: float = Chances.base().rarity[2] + Chances.base().rarity[3] + Chances.base().rarity[4] + Chances.base().rarity[5]
	var r2: float = b2[2] + b2[3] + b2[4] + b2[5]
	_check("best of two: rare or better %.4f -> %.4f" % [r1, r2], absf(r2 - (1.0 - (1.0 - r1) * (1.0 - r1))) < 1e-6)
	G.new_run(79)
	G.gain_relic(&"top_hat")
	G.gain_relic(&"old_boot")
	_check("top hat and old boot: top and bottom roll twice", G.mods().twice == [0, 2])
	_forge()
	_check("their parts are marked", (G.anvil[0] as Part).twice and not (G.anvil[1] as Part).twice and (G.anvil[2] as Part).twice)
	G.gain_relic(&"wishbone")
	var leg: float = G.mods().rarity[Cfg.Rarity.LEGENDARY]
	_forge([Part.make(S.CIRCLE, C.RED, 2), Part.make(S.SQUARE, C.BLUE, 3), Part.make(S.TRIANGLE, C.GREEN, 2)])
	_check("wishbone: three rare+ parts, legendary +1%", is_equal_approx(G.wish_pts, 0.01) and G.mods().rarity[Cfg.Rarity.LEGENDARY] > leg)
	_forge([Part.make(S.CIRCLE, C.RED, 2), Part.make(S.SQUARE, C.BLUE, 1), Part.make(S.TRIANGLE, C.GREEN, 2)])
	_check("wishbone: an uncommon part, no gain", is_equal_approx(G.wish_pts, 0.01))
	G.gain_relic(&"snowball")
	_forge([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.SQUARE, C.BLUE, 0), Part.make(S.TRIANGLE, C.GREEN, 0)])
	_forge([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.SQUARE, C.BLUE, 0), Part.make(S.TRIANGLE, C.GREEN, 0)])
	_check("snowball: two forges without a mythic, +0.2%", is_equal_approx(G.snow_pts, 0.002))
	_forge([Part.make(S.CIRCLE, C.RED, 5), Part.make(S.SQUARE, C.BLUE, 0), Part.make(S.TRIANGLE, C.GREEN, 0)])
	_check("snowball: a mythic resets it", G.snow_pts == 0.0)
	_forge([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.SQUARE, C.BLUE, 0), Part.make(S.TRIANGLE, C.GREEN, 0)])
	G.anvil[1] = Part.make(S.SQUARE, C.BLUE, 5)
	G.struck.emit(1)
	_check("snowball: a struck mythic resets it too", G.snow_pts == 0.0)
	# Toaster (2026-12-19): each strike on this totem heats the next ones; a forge resets it.
	G.gain_relic(&"toaster")
	_forge([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.SQUARE, C.BLUE, 0), Part.make(S.TRIANGLE, C.GREEN, 0)])
	var myth0: float = G.mods().rarity[Cfg.Rarity.MYTHIC]
	G.charges = 5
	G.strike(0)
	G.strike(1)
	_check("toaster: two strikes, two steps hotter", G.toaster_n == 2 and G.mods().rarity[Cfg.Rarity.MYTHIC] > myth0)
	_forge()
	_check("toaster: a new forge resets it", G.toaster_n == 0)
	G.relics.erase(&"toaster")
	G.gain_relic(&"cherries")
	var dbl: float = G.mods().double
	G.bench[0] = Part.make(S.CIRCLE, C.RED, 0, S.STAR, C.BLUE)
	_check("cherries: a double on the bench, doubles +1%", is_equal_approx(G.mods().double, dbl + 0.01))
	G.bench[0] = null
	G.gain_relic(&"treasure_map")
	G.gold = 250
	_check("treasure map: 250 gold, mythic +0.5%", is_equal_approx(G.treasure_pts(), 0.005))
	G.gold = 99
	_check("treasure map: under 100 gold, nothing", G.treasure_pts() == 0.0)
	var mm: Dictionary = G.mods()
	mm.twice = [1]
	_check("belt: slot odds see the middle roll", Odds.slot_odds([{"t": "rarity_at", "pos": 1, "min": 4}], mm) > Odds.slot_odds([{"t": "rarity_at", "pos": 1, "min": 4}], G.mods()))
	# Beach Ball, Disco Ball, Anchor, Umbrella, Lollipop, Trophy, Spellbook.
	G.new_run(79)
	G.gain_relic(&"disco_ball")
	_check("disco ball: a circle counts as a star", Part.make(S.CIRCLE, C.RED, 0).shape_count(S.STAR) == 1)
	G.gain_relic(&"beach_ball")
	_check("beach ball: a rainbow square counts as a triangle", Part.make(S.SQUARE, C.RAINBOW, 0).shape_count(S.TRIANGLE) == 1)
	G.new_run(80)
	_check("a new run clears the shape rules", not Part.circle_wild and not Part.rainbow_wild)
	G.gain_relic(&"anchor")
	_forge([Part.make(S.CIRCLE, C.RED, 5), Part.make(S.SQUARE, C.BLUE, 0), Part.make(S.TRIANGLE, C.GREEN, 0)])
	G.gold = 1000
	var anchored := true
	for k in 20:
		G.strike(0)
		anchored = anchored and (G.anvil[0] as Part).rarity == 5
	_check("anchor: strikes never lower rarity", anchored)
	G.gain_relic(&"umbrella")
	G.stage_start_forges = G.forges
	G.debug_clear_stage()
	_check("umbrella carries unspent forges (cap %d): %d" % [Cfg.UMBRELLA_CAP, G.carry], G.carry == mini(Cfg.UMBRELLA_CAP, G.forge_limit() - G.stage_forges()) or G.carry == Cfg.UMBRELLA_CAP)
	G.next_stage()
	G.gain_relic(&"lollipop")
	G.gold = 0
	G.open_shop()
	_check("lollipop: the first buy is free", G.buy_part(0) and G.gold == 0)
	_check("then prices are back", G.offer_price(G.shop_parts[1]) == G.shop_parts[1].price)
	G.close_shop()
	G.relics.erase(&"lollipop")
	G.open_shop()
	G.gain_relic(&"lollipop")
	_check("lollipop works in the shop it was bought in", G.offer_price(G.shop_parts[0]) == 0)
	G.close_shop()
	G.new_run(81)
	G.gain_relic(&"trophy")
	_forge([Part.make(S.CIRCLE, C.RED, 3), Part.make(S.SQUARE, C.BLUE, 4), Part.make(S.TRIANGLE, C.GREEN, 5)])
	_check("trophy: a Wish potion on the bench", G.bench[0] is Potion and (G.bench[0] as Potion).id == &"wish")
	G.new_run(82)
	G.gain_relic(&"spellbook")
	G.debug_clear_stage()
	G.next_stage()
	_check("spellbook: a potion at the stage start", G.bench[0] is Potion)
	G.new_run(83)


## The twelve relics of 2026-12-31, and relics acting one after another.
func _twelve() -> void:
	G.odds_in_background = true   # many runs here, none of them asks for slot chances
	var S := Cfg.Shape
	var C := Cfg.Col
	if _shop_due():
		G.close_shop()
	var icons = load("res://scripts/ui/relic_icon.gd")
	var ids: Array[StringName] = [&"energy_drink", &"gumball_machine", &"sandwich", &"blue_cheese", &"penguin", &"donut", &"gift_box", &"fortune_cookie", &"ladder", &"stamp", &"egg", &"alarm_clock"]
	_check("the twelve: art, a text and one copy each", ids.all(func(id: StringName) -> bool:
		return icons.art(id) != null and Cfg.relic_text(id) != "" and not Cfg.relic(id).stack))
	var got := func(relics: Array, w: Array) -> void:
		G.new_run(12)
		for id: StringName in relics:
			G.gain_relic(id)
		_forge(w)
	var tiers := func() -> Array: return G.anvil.map(func(p: Part) -> int: return p.rarity)
	# Sandwich.
	got.call([&"sandwich"], [Part.make(S.STAR, C.RED, 0), Part.make(S.CIRCLE, C.BLUE, 1), Part.make(S.STAR, C.RED, 2)])
	_check("sandwich: same shape and colour lifts the middle once", tiers.call() == [0, 2, 2])
	got.call([&"sandwich"], [Part.make(S.STAR, C.RED, 0), Part.make(S.CIRCLE, C.BLUE, 1), Part.make(S.STAR, C.GREEN, 2)])
	_check("sandwich: the same shape alone does nothing", tiers.call() == [0, 1, 2])
	got.call([&"sandwich"], [Part.make(S.STAR, C.RED, 0), Part.make(S.CIRCLE, C.BLUE, 1), Part.make(S.STAR, C.RAINBOW, 2)])
	_check("sandwich: rainbow is every colour", tiers.call() == [0, 2, 2])
	got.call([&"sandwich"], [Part.make(S.STAR, C.RED, 0, S.CIRCLE, C.BLUE), Part.make(S.CIRCLE, C.BLUE, 1), Part.make(S.STAR, C.BLUE, 2)])
	_check("sandwich: a red star and a blue circle are no blue star", tiers.call() == [0, 1, 2])
	# Ladder.
	got.call([&"ladder"], [Part.make(S.STAR, C.RED, 5), Part.make(S.CIRCLE, C.BLUE, 1), Part.make(S.STAR, C.RED, 0)])
	_check("ladder: climbing lifts all three (mythic stays)", tiers.call() == [5, 2, 1])
	got.call([&"ladder"], [Part.make(S.STAR, C.RED, 1), Part.make(S.CIRCLE, C.BLUE, 1), Part.make(S.STAR, C.RED, 0)])
	_check("ladder: two of the same is no climb", tiers.call() == [1, 1, 0])
	got.call([&"ladder"], [Part.make(S.STAR, C.RED, 0), Part.make(S.CIRCLE, C.BLUE, 1), Part.make(S.STAR, C.RED, 2)])
	_check("ladder: the wrong way round is no climb", tiers.call() == [0, 1, 2])
	# Penguin and Donut.
	got.call([&"penguin"], [Part.make(S.STAR, C.RED, 0), Part.make(S.CIRCLE, C.BLUE, 1), Part.make(S.STAR, C.GREEN, 2)])
	_check("penguin: three colours give a free strike", G.charges == Cfg.FREE_CHARGES + 1 and G.strikes_given == G.charges)
	got.call([&"penguin"], [Part.make(S.STAR, C.RED, 0), Part.make(S.CIRCLE, C.BLUE, 1), Part.make(S.STAR, C.RAINBOW, 2)])
	var no_rainbow: bool = G.charges == Cfg.FREE_CHARGES
	got.call([&"penguin"], [Part.make(S.STAR, C.RED, 0), Part.make(S.CIRCLE, C.BLUE, 1), Part.make(S.STAR, C.RED, 2)])
	_check("penguin: not with a rainbow or a colour twice", no_rainbow and G.charges == Cfg.FREE_CHARGES)
	got.call([&"donut"], [Part.make(S.STAR, C.RED, 0), Part.make(S.CIRCLE, C.BLUE, 1), Part.make(S.STAR, C.RED, 2)])
	var circle: bool = G.charges == Cfg.FREE_CHARGES + 1
	got.call([&"donut"], [Part.make(S.CIRCLE, C.RED, 0), Part.make(S.STAR, C.BLUE, 1), Part.make(S.CIRCLE, C.RED, 2)])
	_check("donut: a circle in the middle, not at the ends", circle and G.charges == Cfg.FREE_CHARGES)
	# Blue Cheese: every strike that rolls a blue triangle lifts its neighbours, no other does.
	var ok := true
	var hits := 0
	G.new_run(12)
	G.gain_relic(&"blue_cheese")
	for k in 240:
		_forge([Part.make(S.STAR, C.RED, 0), Part.make(S.CIRCLE, C.RED, 1), Part.make(S.STAR, C.RED, 2)])
		G.charges = 1
		var pos := k % 3
		G.strike(pos)
		var hit: bool = (G.anvil[pos] as Part).both_count(S.TRIANGLE, C.BLUE) > 0
		hits += int(hit)
		for i in 3:
			if i != pos:
				ok = ok and (G.anvil[i] as Part).rarity == i + int(hit and absi(i - pos) == 1)
		if _shop_due():
			G.close_shop()
	_check("blue cheese: its neighbours go up, only then (%d in 240)" % hits, ok and hits > 2)
	# Alarm Clock: the last five forges, from the moment the counter turned amber.
	_limit_on = true
	G.new_run(12)
	G.gain_relic(&"alarm_clock")
	var extra: Array = []
	while G.forges_left() > 0:
		_forge([Part.make(S.STAR, C.RED, 0), Part.make(S.CIRCLE, C.RED, 1), Part.make(S.STAR, C.RED, 2)])
		extra.append(G.charges - Cfg.FREE_CHARGES)
		if _shop_due():
			G.close_shop()
	_limit_on = false
	_check("alarm clock: only the last 5 forges get 2 extra strikes", extra.size() == Stages.limit(1) and extra.count(2) == 5 and extra.count(0) == extra.size() - 5 and extra.slice(-5).count(2) == 5)
	# Shop: one more of each, at once when bought there; Gift Box.
	G.new_run(12)
	G.gold = 100000
	G.open_shop()
	G.shop_relics[0].id = &"gumball_machine"
	G.shop_relics[1].id = &"energy_drink"
	G.buy_relic(0)
	G.buy_relic(1)
	_check("gumball machine and energy drink fill the shop you are in", G.shop_relics.size() == Cfg.SHOP_RELICS + 1 and G.shop_potions.size() == Cfg.SHOP_POTIONS + 1)
	G.reroll_shop()
	var on_shelf := {}
	for o in G.shop_relics:
		on_shelf[o.id] = true
	_check("and every shop after, no relic twice", on_shelf.size() == Cfg.SHOP_RELICS + 1 and G.shop_potions.size() == Cfg.SHOP_POTIONS + 1)
	G.gain_relic(&"gift_box")
	G.shop_parts[0].part = Part.make(S.STAR, C.RED, 1)
	G.shop_parts[0].price = 40
	var g: int = G.gold
	G.buy_part(0)
	_check("gift box: bought one rarity higher, at the lower price", (G.bench[0] as Part).rarity == 2 and G.gold == g - 40 and not G.rolling)
	G.close_shop()
	# Fortune Cookie.
	var epic: float = G.mods().rarity[Cfg.Rarity.EPIC]
	G.gain_relic(&"fortune_cookie")
	_forge([Part.make(S.STAR, C.RED, 0), Part.make(S.CIRCLE, C.RED, 1), Part.make(S.STAR, C.RED, 2)])
	for k in 2:
		G.charges = 0
		G.bench[0] = Potion.make(&"refill")
		G.use_potion(0, -1)
	_check("fortune cookie: epic +0.5% a potion", absf(G.mods().rarity[Cfg.Rarity.EPIC] - epic - 0.01) < 1e-9)
	# Stamp: about 15% of the totems that fill a slot stay, as copies.
	var kept := 0
	ok = true
	G.new_run(12)
	G.gain_relic(&"stamp")
	var two: Array = [{"conds": [{"t": "shape_at", "pos": 0, "shape": S.STAR}]}, {"conds": [{"t": "shape_at", "pos": 0, "shape": S.CIRCLE}]}]
	G.set_shelf(two)
	for k in 400:
		G.shelf[0].totem = null
		if _shop_due():
			G.close_shop()
		_forge([Part.make(S.STAR, C.RED, 3), Part.make(S.CIRCLE, C.RED, 1), Part.make(S.STAR, C.RED, 2)])
		G.place(0)
		if G.has_totem():
			kept += 1
			ok = ok and G.anvil[0].title() == G.shelf[0].totem[0].title() and G.anvil[0] != G.shelf[0].totem[0]
	_check("stamp: keeps a copy now and then (%d in 400)" % kept, ok and kept > 35 and kept < 90)
	# Egg.
	G.new_run(12)
	G.gain_relic(&"egg")
	var left: Array = [G.egg_left]
	for k in 2:
		G.debug_clear_stage()
		G.next_stage()
		left.append(G.egg_left)
	_check("egg: after 2 stages it is a random legendary", left == [2, 1, 0] and not G.has_relic(&"egg") and G.relics.size() == 1 and Cfg.relic(G.relics[0]).tier == Cfg.Tier.LEGENDARY)
	var offered := func(at: int) -> bool:
		G.new_run(12)
		G.stage = at
		return G._relic_pool().any(func(r: Dictionary) -> bool: return r.id == &"egg")
	_check("egg: sold up to stage 8, not when it couldn't hatch", offered.call(1) and offered.call(8) and not offered.call(9))
	# The order you got them decides.
	got.call([&"mirror_anvil", &"sandwich"], [])
	var order := true
	var lifted := 0
	for k in 300:
		for first in [true, false]:
			G.relics.assign([&"mirror_anvil", &"sandwich"] if first else [&"sandwich", &"mirror_anvil"])
			_forge([Part.make(S.STAR, C.RED, 0), Part.make(S.CIRCLE, C.BLUE, 1), Part.make(S.SQUARE, C.GREEN, 2)])
			var copied: bool = (G.anvil[2] as Part).mirrored
			order = order and (G.anvil[1] as Part).rarity == 1 + int(copied and first)
			lifted += int(copied and first)
			if _shop_due():
				G.close_shop()
	_check("matchbox before sandwich sets it off, after it doesn't (%d)" % lifted, order and lifted > 10)
	# Relics that check the totem wait for the ones that change it (user, 2027-01-02).
	_check("every totem check is an on-forge relic", Cfg.TOTEM_CHECKS.all(func(id: StringName) -> bool: return Cfg.relic(id).get("trigger", &"") == &"forge"))
	var wish := [0, 0]
	for late in 2:
		for list in [[&"trophy", &"sandwich"], [&"sandwich", &"trophy"]]:
			G.new_run(12)
			for id: StringName in list:
				G.gain_relic(id)
			# The Sandwich lifts the middle to epic: only then are all three epic.
			_forge([Part.make(S.STAR, C.RED, 3), Part.make(S.CIRCLE, C.BLUE, 2 - late), Part.make(S.STAR, C.RED, 3)])
			wish[late] += G.bench.filter(func(b: Variant) -> bool: return b is Potion and b.id == Cfg.TROPHY_POTION).size()
	_check("trophy sees the finished totem, whichever you got first %s" % str(wish), wish == [2, 0])
	G.new_run(12)
	for id: StringName in [&"trophy", &"old_boot", &"penguin", &"belt", &"trophy"]:
		G.relics.append(id)
	_check("turns: changes first, then checks, each in the order you got them", G.in_turn() == [&"old_boot", &"belt", &"trophy", &"penguin"] and G.owned_with(&"forge") == G.in_turn())
	# Bullseye still gives exactly the chances the slot odds count with.
	for with_belt in [false, true]:
		G.new_run(12)
		G.gain_relic(&"bullseye")
		if with_belt:
			G.gain_relic(&"belt")
		var want: Array = Chances.floored(Roller.default_mods().rarity, Cfg.BULLSEYE_FLOOR)
		if with_belt:
			want = Chances.best_of_two(want)
		var seen := [0, 0, 0, 0, 0, 0]
		var m: Dictionary = G.mods()
		m.mid_floor = -1
		G.set_block_signals(true)   # only the rule, thousands of times
		for k in 6000:
			G.anvil = Roller.roll_totem(G.rng_forge, m, 1)
			G._trigger(&"bullseye", {})
			seen[(G.anvil[1] as Part).rarity] += 1
		G.set_block_signals(false)
		var off := 0.0
		for t in 6:
			off = maxf(off, absf(seen[t] / 6000.0 - float(want[t])))
		_check("bullseye%s: the chances are unchanged (off by %.3f)" % [" with belt" if with_belt else "", off], off < 0.025)
	# The show: parts as rolled first, then Matchbox's copy, then Sandwich's lift, one at a time.
	var show = load("res://scripts/ui/trigger_show.gd")
	if show.live != null:
		Settings.load_once()
		var speed := Settings.speed
		Settings.speed = 1
		var seen: Array = []
		var note := func(id: StringName, _w: String, _t: String) -> void:
			seen.append("%s %s %d" % [id, show.anvil_part(2).title(), show.anvil_part(1).rarity])
		show.live.finish()   # nothing left over from the checks above
		show.live._flying.clear()
		show.live.played.connect(note)
		G.new_run(12)
		G.gain_relic(&"mirror_anvil")
		G.gain_relic(&"sandwich")
		var raw := ""
		for k in 200:
			seen.clear()
			_forge([Part.make(S.STAR, C.RED, 0), Part.make(S.CIRCLE, C.BLUE, 1), Part.make(S.SQUARE, C.GREEN, 2)])
			if (G.anvil[2] as Part).mirrored:
				raw = "%s %d" % [show.anvil_part(2).title(), show.anvil_part(1).rarity]
				var quiet := seen.is_empty()
				for t in 60:
					show.live._process(0.1)
				_check("the show: as rolled, then relic after relic", quiet and raw == "Rare green square 1" and seen == ["mirror_anvil Common red star 1", "sandwich Common red star 2"])
				break
			if _shop_due():
				G.close_shop()
		_check("the show ends on the real totem", raw != "" and show.anvil_part(1) == G.anvil[1])
		show.live.played.disconnect(note)
		Settings.speed = speed
	G.odds_in_background = false


## Relics that change a roll act after it has landed (user, 2027-01-01), with the same final chances.
func _after_roll() -> void:
	var S := Cfg.Shape
	var C := Cfg.Col
	G.new_run(12)
	G.set_shelf([{"conds": [{"t": "shape_at", "pos": 0, "shape": S.STAR}]}])
	var base: Array = Roller.default_mods().rarity
	# Top Hat, Belt, Old Boot: the better of two rolls; with Bullseye, in either order.
	for c: Array in [[[&"top_hat"], 0], [[&"old_boot"], 2], [[&"belt", &"bullseye"], 1], [[&"bullseye", &"belt"], 1]]:
		G.relics.assign(c[0])
		var want: Array = Chances.best_of_two(Chances.floored(base, Cfg.BULLSEYE_FLOOR) if c[0].size() > 1 else base)
		var seen := [0, 0, 0, 0, 0, 0]
		var m: Dictionary = G.mods()
		m.mid_floor = -1
		m.twice = []
		G._forced = false
		G.set_block_signals(true)
		for k in 6000:
			G.anvil = Roller.roll_totem(G.rng_forge, m, 1)
			for id: StringName in c[0]:
				G._trigger(id, {})
			seen[(G.anvil[c[1]] as Part).rarity] += 1
		G.set_block_signals(false)
		var off := 0.0
		for t in 6:
			off = maxf(off, absf(seen[t] / 6000.0 - float(want[t])))
		_check("%s: after the roll, same chances (off by %.3f)" % [" + ".join(PackedStringArray(c[0])), off], off < 0.025)
	# What the parts looked like when they landed, and what each relic said.
	var at_land: Array = []
	var fired: Array = []
	var land := func() -> void:
		at_land.assign(G.anvil.map(func(p: Part) -> Part: return p.copy()))
		fired.clear()
	var fire := func(id: StringName, where: String, _t: String) -> void: fired.append([id, where])
	G.landed.connect(land)
	G.relic_fired.connect(fire)
	G.relics.assign([&"top_hat"])
	var ok := true
	var lifts := 0
	for k in 60:
		if _shop_due():
			G.close_shop()
		_forge()
		var up: bool = (G.anvil[0] as Part).rarity > (at_land[0] as Part).rarity
		lifts += int(up)
		ok = ok and up == (fired == [[&"top_hat", "anvil:0"]]) and (G.anvil[0] as Part).twice
	_check("top hat: lands as rolled, acts only when it helps (%d in 60)" % lifts, ok and lifts > 5 and lifts < 45)
	G.stage_start_forges = G.forges
	G.relics.assign([&"double_down", &"birthday_cake"])
	G.yolk_used = false
	G.cake_ready = true
	if _shop_due():
		G.close_shop()
	_forge()
	var marks: Array = fired.map(func(f: Array) -> StringName: return f[0])
	_check("twin yolk and birthday cake: the doubles come after the landing", marks == [&"double_down", &"birthday_cake"] and G.anvil.filter(func(p: Part) -> bool: return p.yolk).size() == 2 and at_land.all(func(p: Part) -> bool: return not p.yolk))
	G.relics.assign([&"anchor", &"band_aid"])
	G.anvil = [Part.make(S.CIRCLE, C.RED, 4), Part.make(S.SQUARE, C.BLUE, 0), Part.make(S.TRIANGLE, C.GREEN, 0)]
	G.gold = 1000
	G.strike(0)
	_check("anchor: the part lands lower, then goes back up; Band-Aid sees no drop", (at_land[0] as Part).rarity < 4 and (G.anvil[0] as Part).rarity == 4 and fired == [[&"anchor", "anvil:0"]])
	G.landed.disconnect(land)
	G.relic_fired.disconnect(fire)
	# The laser: every relic that acts shoots first, and the change shows when it hits.
	var show = load("res://scripts/ui/trigger_show.gd").live
	if show != null:
		Settings.load_once()
		var speed := Settings.speed
		Settings.speed = 1
		var log: Array = []
		var aim := func(id: StringName, _w: String, _h: float) -> void: log.append("aim %s %d" % [id, show.anvil_part(1).rarity])
		var hit := func(id: StringName, _w: String, _t: String) -> void: log.append("hit %s %d" % [id, show.anvil_part(1).rarity])
		show.finish()   # nothing left over from the checks above
		show._flying.clear()
		show.aimed.connect(aim)
		show.played.connect(hit)
		G.relics.assign([&"sandwich"])
		_forge([Part.make(S.STAR, C.RED, 0), Part.make(S.CIRCLE, C.BLUE, 1), Part.make(S.STAR, C.RED, 0)])
		for t in 200:
			show._process(0.02)
		_check("the laser: it shoots, then the part changes", log == ["aim sandwich 1", "hit sandwich 2"])
		log.clear()
		G.relic_fired.emit(&"paycheck", "gold", "+20")
		var shot := log.duplicate()
		for t in 20:
			show._process(0.02)
		_check("outside a roll too", shot == ["aim paycheck 2"] and log.size() == 2)
		show.aimed.disconnect(aim)
		show.played.disconnect(hit)
		Settings.speed = speed


## The six relics of 2027-01-01.
func _six() -> void:
	var S := Cfg.Shape
	var C := Cfg.Col
	G.odds_in_background = true
	if _shop_due():
		G.close_shop()
	var icons = load("res://scripts/ui/relic_icon.gd")
	var ids: Array[StringName] = [&"night_owl", &"grapes", &"party_hat", &"lava_lamp", &"boomerang", &"red_wine"]
	_check("the six: art, a text, only Night Owl stacks", ids.all(func(id: StringName) -> bool:
		return icons.art(id) != null and Cfg.relic_text(id) != "" and Cfg.relic(id).stack == (id == &"night_owl")))
	var fired: Array = []
	var fire := func(id: StringName, where: String, _t: String) -> void: fired.append([id, where])
	# Night Owl.
	G.new_run(12)
	var epic: float = G.mods().rarity[3]
	for k in 3:
		G.gain_relic(&"night_owl")
	_check("night owl: epic +2% and the shop 1 forge later, per copy", absf(G.mods().rarity[3] - epic - 0.06) < 0.0001 and G.forges_to_shop() == Cfg.SHOP_EVERY + 3)
	G.gain_relic(&"early_bird")
	_check("night owl and early bird cancel out", G.shop_every() == Cfg.SHOP_EVERY + 2)
	var n := 0
	while not G.shop_waiting() and n < 30:
		_forge()
		n += 1
	_check("night owl: the shop comes when the counter says", n == Cfg.SHOP_EVERY + 2)
	# Grapes: each filled slot.
	G.new_run(12)
	G.gain_relic(&"grapes")
	for k in 2:
		G.set_shelf([{"conds": [{"t": "shape_at", "pos": 0, "shape": S.STAR}]}, {"conds": [{"t": "shape_at", "pos": 0, "shape": S.CIRCLE}]}])
		_forge([Part.make(S.STAR, C.RED, 0), Part.make(S.CIRCLE, C.BLUE, 0), Part.make(S.STAR, C.RED, 0)])
		G.place(0)
	_check("grapes: two fills, epic +0.2%", absf(G.grapes_pts - 0.002) < 0.00001 and absf(G.mods().rarity[3] - epic - 0.002) < 0.00001)
	G.new_run(12)
	_check("grapes: a new run starts at 0", G.grapes_pts == 0.0)
	# Party Hat.
	_check("party hat: its text", Cfg.relic_text(&"party_hat") == "Every 10th forge, the top part turns wild.")
	G.gain_relic(&"party_hat")
	var tops: Array = [Part.make(S.STAR, C.RED, 2), Part.make(S.STAR, C.RAINBOW, 2), Part.make(S.STAR, C.RED, 2, S.CIRCLE, C.BLUE), Part.make(S.WILD, C.RED, 2)]
	var at_land: Array = []
	var land := func() -> void: at_land.append((G.anvil[0] as Part).shape)
	G.landed.connect(land)
	G.relic_fired.connect(fire)
	var ok := true
	var done: Array = []
	for k in 40:
		if _shop_due():
			G.close_shop()
		fired.clear()
		var left: int = G.party_left()
		var top: Part = tops[k / 10].copy()
		_forge([top, Part.make(S.CIRCLE, C.BLUE, 0), Part.make(S.STAR, C.GREEN, 0)])
		var p: Part = G.anvil[0]
		ok = ok and left == 10 - k % 10
		if k % 10 == 9:
			done.append(p)
			ok = ok and p.shape == S.WILD and p.rarity == 2 and at_land[-1] == (tops[k / 10] as Part).shape and fired == ([[&"party_hat", "anvil:0"]] if k < 30 else [])
		else:
			ok = ok and (k >= 30 or p.shape == S.STAR) and fired.is_empty()
	_check("party hat: every 10th forge, after the landing, only the top part's shape", ok)
	_check("party hat: a rainbow stays a rainbow, a double a double", not done[0].is_double() and done[1].color == C.RAINBOW and done[2].is_double() and done[2].shape2 == S.WILD and [done[2].color, done[2].color2] == [C.RED, C.BLUE])
	G.landed.disconnect(land)
	# Lava Lamp.
	G.new_run(12)
	var wild: float = G.mods().shape[4]
	G.gain_relic(&"lava_lamp")
	var zero: bool = G.mods().shape[4] == wild
	G.bench[0] = Part.make(S.STAR, C.RED, 0)
	var one: float = G.mods().shape[4] - wild
	G.bench[1] = Potion.make(&"star")
	var still: float = G.mods().shape[4] - wild
	G.bench[1] = Part.make(S.STAR, C.RED, 0)
	_check("lava lamp: wild +0.5% per bench part, potions don't count", zero and absf(one - 0.005) < 0.00001 and still == one and absf(G.mods().shape[4] - wild - 0.01) < 0.00001)
	# Boomerang.
	G.new_run(12)
	G.gold = 1000
	G.gain_relic(&"boomerang")
	var prices: Array = []
	for shop in 2:
		G.open_shop()
		for k in 3:
			prices.append(G.reroll_price())
			G.reroll_shop()
		G.close_shop()
	_check("boomerang: free, 50, 100 in every shop", prices == [0, 50, 100, 0, 50, 100] and G.gold == 700)
	G.new_run(12)
	G.gold = 1000
	G.open_shop()
	G.gain_relic(&"boomerang")
	var at_once: bool = G.reroll_price() == 0
	G.close_shop()
	G.new_run(12)
	G.gold = 1000
	G.open_shop()
	G.reroll_shop()
	G.gain_relic(&"boomerang")
	_check("boomerang: works at once, unless the first reroll is gone", at_once and G.reroll_price() == 100)
	G.close_shop()
	# Red Wine: each potion that breaks Pristine without it, doesn't with it.
	var broke := true
	var kept := true
	for po in Cfg.POTIONS:
		if not po.target in [&"part", &"anywhere"] or po.id in [&"soap", &"extra_time"]:
			continue
		for wine in [false, true]:
			G.new_run(12)
			if wine:
				G.gain_relic(&"red_wine")
			_forge([Part.make(S.STAR, C.RED, 2), Part.make(S.CIRCLE, C.BLUE, 1), Part.make(S.STAR, C.RED, 0)])
			G.charges = 0
			G.bench[0] = Potion.make(po.id)
			fired.clear()
			var warned: bool = G.potion_breaks_pristine(po.id)
			var at := 1
			if not G.potion_can_target(0, 1):
				at = 0
			var used: bool = G.use_potion(0, at)
			if not used:
				print("    not used: ", po.id)
			if wine:
				kept = kept and used and G.is_pristine() and not G.is_straight() and not warned and fired == [[&"red_wine", ""]]
			else:
				broke = broke and used and warned and not G.is_pristine()
	_check("red wine: every potion breaks pristine without it, none with it", broke and kept)
	# Mirror over Tiny Hammer's pristine bench part.
	G.new_run(12)
	G.gain_relic(&"red_wine")
	_forge([Part.make(S.STAR, C.RED, 2), Part.make(S.CIRCLE, C.BLUE, 1), Part.make(S.STAR, C.RED, 0)])
	(G.anvil[1] as Part).benched = true
	(G.anvil[1] as Part).washed = true
	G.bench[0] = Potion.make(&"mirror")
	G.use_potion(0, 1)
	_check("red wine: Mirror on Tiny Hammer's part too", G.is_pristine() and (G.anvil[1] as Part).shape == S.STAR)
	G.relic_fired.disconnect(fire)
	G.new_run(12)


## The six commons (2027-01-02) and the price of every relic.
func _six_commons() -> void:
	var S := Cfg.Shape
	var C := Cfg.Col
	G.odds_in_background = true
	if _shop_due():
		G.close_shop()
	var icons = load("res://scripts/ui/relic_icon.gd")
	var ids: Array[StringName] = [&"horseshoe", &"pillow", &"lipstick", &"dice", &"cactus", &"sunglasses"]
	_check("six commons: art, a text, one copy, 60/75/90/75/60/75", ids.all(func(id: StringName) -> bool:
		return icons.art(id) != null and Cfg.relic_text(id) != "" and not Cfg.relic(id).stack and Cfg.relic(id).tier == Cfg.Tier.COMMON)
		and ids.map(func(id: StringName) -> int: return Cfg.relic_price(Cfg.relic(id))) == [60, 75, 90, 75, 60, 75])
	_check("every relic has a price step", Cfg.RELICS.all(func(r: Dictionary) -> bool: return int(r.get("step", 0)) in [1, 2, 3]))
	_check("prices: Apple 60, Receipt 150, Trophy 240, Red Wine 400", ["Apple", "Receipt", "Trophy", "Red Wine"].map(func(n: String) -> int: return Cfg.relic_price(Cfg.RELICS.filter(func(r: Dictionary) -> bool: return r.name == n)[0])) == [60, 150, 240, 400])
	var fired: Array = []
	var fire := func(id: StringName, where: String, _t: String) -> void: fired.append([id, where])
	G.relic_fired.connect(fire)
	# Horseshoe and Cactus: the start of a stage.
	G.new_run(12)
	G.gain_relic(&"horseshoe")
	G.gain_relic(&"cactus")
	var ok := true
	for k in 3:
		G.bench[0] = null
		G.debug_clear_stage()
		fired.clear()
		G.next_stage()
		ok = ok and G.bonus_forges == 1 and G.forge_limit() == Stages.limit(G.stage) + G.carry + 1 and [&"horseshoe", "forges"] in fired
		ok = ok and G.bench[0] is Potion and Cfg.potion(G.bench[0].id).tier == Cfg.Tier.COMMON and [&"cactus", "bench:0"] in fired
	_check("horseshoe: +1 forge each stage; cactus: a common potion", ok)
	for i in G.bench.size():
		G.bench[i] = Part.make(S.STAR, C.RED, 0)
	G.debug_clear_stage()
	fired.clear()
	G.next_stage()
	_check("cactus: a full bench gets none", not fired.any(func(f: Array) -> bool: return f[0] == &"cactus") and G.bench.all(func(b: Variant) -> bool: return b is Part))
	# Pillow: the first strike never lowers, the second can.
	G.new_run(12)
	G.gain_relic(&"pillow")
	var first := true
	var second_fell := false
	fired.clear()
	for k in 30:
		if _shop_due():
			G.close_shop()
		_forge([Part.make(S.STAR, C.RED, 4), Part.make(S.STAR, C.RED, 4), Part.make(S.STAR, C.RED, 4)])
		G.charges = 5
		G.strike(0)
		first = first and (G.anvil[0] as Part).rarity >= 4
		G.strike(1)
		second_fell = second_fell or (G.anvil[1] as Part).rarity < 4
		G.bonus_forges += 1
	_check("pillow: only the first strike on each totem is safe", first and second_fell and [&"pillow", "anvil:0"] in fired and not [&"pillow", "anvil:1"] in fired)
	# Lipstick: the first benched part of the stage.
	G.new_run(12)
	G.gain_relic(&"lipstick")
	_forge([Part.make(S.STAR, C.RED, 5), Part.make(S.CIRCLE, C.BLUE, 1), Part.make(S.STAR, C.RED, 1)])
	G.charges = 5
	G.anvil_to_bench(0, 0)
	var mythic: bool = not G.lipstick_used and (G.bench[0] as Part).rarity == 5
	G.bench_to_anvil(0, 1)   # a swap benches the circle
	var up: bool = (G.bench[0] as Part).rarity == 2 and (G.bench[0] as Part).shape == S.CIRCLE and G.lipstick_used
	G.anvil_to_bench(2, 1)
	_check("lipstick: the first benched part only, a swap counts, a mythic doesn't use it up", mythic and up and (G.bench[1] as Part).rarity == 1)
	G.debug_clear_stage()
	G.next_stage()
	_check("lipstick: ready again next stage", not G.lipstick_used)
	# Dice: every shop reroll, the free one too.
	G.new_run(12)
	G.gold = 1000
	G.gain_relic(&"dice")
	G.gain_relic(&"boomerang")
	G.open_shop()
	var b: int = G.bonus_forges
	G.reroll_shop()
	G.reroll_shop()
	G.gold = 0
	G.reroll_shop()
	_check("dice: +1 forge per reroll, free ones too, none without gold", G.bonus_forges == b + 2)
	G.close_shop()
	# Sunglasses: filled without a strike; bench moves are allowed.
	var got: Array = []
	for how in 3:
		G.new_run(12)
		G.gain_relic(&"sunglasses")
		G.set_shelf([{"conds": [{"t": "shape_at", "pos": 2, "shape": S.STAR}]}, {"conds": [{"t": "shape_at", "pos": 0, "shape": S.CIRCLE}]}])
		_forge([Part.make(S.STAR, C.RED, 0), Part.make(S.CIRCLE, C.BLUE, 0), Part.make(S.STAR, C.RED, 0)])
		G.charges = 5
		if how == 1:
			G.strike(0)
		elif how == 2:
			G.bench[0] = Part.make(S.SQUARE, C.RED, 0)
			G.bench_to_anvil(0, 0)
		G.place(0)
		got.append(G.bonus_forges)
	_check("sunglasses: +1 forge, not after a strike, a bench part is fine %s" % [got], got == [1, 0, 1])
	# Echo and Tint on a double (2027-01-02): it stays a double, both halves change.
	var on_double := func(id: StringName, above: Part, below: Part) -> Part:
		G.new_run(12)
		_forge([above, below, Part.make(S.STAR, C.RED, 0)])
		G.bench[0] = Potion.make(id)
		var used: bool = G.use_potion(0, 1)
		_check("%s next to a double works" % id, used)
		return G.anvil[1]
	var e: Part = on_double.call(&"echo", Part.make(S.TRIANGLE, C.GREEN, 2), Part.make(S.CIRCLE, C.BLUE, 3, S.STAR, C.RED))
	_check("echo on a double: a double of that shape, its colours stay", [e.shape, e.shape2, e.color, e.color2, e.rarity] == [S.TRIANGLE, S.TRIANGLE, C.BLUE, C.RED, 3])
	e = on_double.call(&"echo", Part.make(S.TRIANGLE, C.GREEN, 2, S.STAR, C.RED), Part.make(S.CIRCLE, C.BLUE, 3))
	_check("echo from a double: becomes that double", [e.shape, e.shape2, e.color, e.color2] == [S.TRIANGLE, S.STAR, C.BLUE, C.BLUE])
	e = on_double.call(&"tint", Part.make(S.TRIANGLE, C.GREEN, 2), Part.make(S.CIRCLE, C.BLUE, 3, S.STAR, C.RED))
	_check("tint on a double: both halves", [e.shape, e.shape2, e.color, e.color2] == [S.CIRCLE, S.STAR, C.GREEN, C.GREEN])
	G.relic_fired.disconnect(fire)
	G.new_run(12)


## The stage win screen: the count, Enter, NEXT.
func _stage_win() -> void:
	G.new_run(12)
	await process_frame
	var scene: Node = null
	for c in root.get_children():
		if c.get_script() == load("res://scripts/ui/main.gd"):
			scene = c
	var ov = scene._stage_ov
	ov.set_process(false)   # its clock is stepped here
	G.debug_clear_stage()
	var b := int(G.stage_log[-1].bonus)
	_check("stage win: opens with the leftover forges, NEXT waits", ov.visible and not ov.button.visible and ov.gold == b and ov.left * Stages.LEFTOVER_BONUS == b and ov.left > 0)
	ov._process(ov.AT_COUNT + ov._tick() * 3.5)
	_check("stage win: forges tick down one by one", ov._ticked == 3 and not ov.button.visible)
	var enter := func() -> void:
		var e := InputEventKey.new()
		e.keycode = KEY_ENTER
		e.pressed = true
		root.push_input(e, true)
	enter.call()
	_check("stage win: Enter jumps to the end of the count", G.stage == 1 and ov.visible and ov.done() and ov.button.visible and ov._ticked == ov.left)
	enter.call()
	_check("stage win: Enter again goes on", G.stage == 2 and not G.stage_done and not ov.visible)
	G.debug_clear_stage()
	ov._process(9.0)
	var waits: bool = ov.button.visible and G.stage == 2
	ov.button.pressed.emit()
	_check("stage win: left alone it ends by itself and waits for NEXT", waits and G.stage == 3 and not ov.visible)
	ov.show_card(4, 0)
	ov._process(9.0)
	_check("stage win: no forges left works too", ov.left == 0 and ov.gold == 0 and ov.button.visible)
	ov.visible = false
	ov.set_process(true)


## Tooltips: a circle first, the card after the delay; a click closes it.
func _tips() -> void:
	G.new_run(12)
	G.gain_relic(&"apple")
	await process_frame
	await process_frame
	var tips = root.get_node("Cursors").get_child(0)
	tips.set_process(false)   # its clock is stepped here
	var scene: Node = null
	for c in root.get_children():
		if c.get_script() == load("res://scripts/ui/main.gd"):
			scene = c
	var go := func(at: Vector2) -> void:
		var e := InputEventMouseMotion.new()
		e.position = at
		e.global_position = at
		root.push_input(e, true)
	var mid := func(c: Control) -> Vector2: return c.get_global_rect().get_center()
	go.call(mid.call(scene._shelf_slots[0]))
	var slot_at: Vector2 = mid.call(scene._shelf_slots[0])
	tips._process(0.0)
	tips._process(0.3)
	_check("tooltips: a circle first, no card yet", tips.target == scene._shelf_slots[0] and tips.card == null and tips._circle.visible)
	go.call(slot_at + Vector2(8, 5))
	tips._process(0.3)
	var still: bool = tips.card == null and tips._circle.visible
	tips._process(0.2)
	_check("tooltips: the card after %s s, moving a little doesn't restart it" % tips.DELAY, still and tips.card != null and not tips._circle.visible)
	_check("tooltips: the card is on the screen", Rect2(0, 0, 1920, 1080).encloses(tips.card.get_rect()))
	var b := InputEventMouseButton.new()
	b.button_index = MOUSE_BUTTON_MIDDLE
	b.pressed = true
	b.position = slot_at
	tips._input(b)
	tips._process(0.0)
	tips._process(1.0)
	tips._process(1.0)
	var closed: bool = tips.card == null and not tips._circle.visible
	go.call(slot_at + Vector2(8, 5))
	for k in 3:
		tips._process(0.4)
	_check("tooltips: a click closes it until the pointer moves", closed and tips.card != null)
	go.call(mid.call(scene._odds_panel))
	tips._process(0.0)
	_check("tooltips: the next thing starts over", tips.card == null)
	# Every kind of card still builds: a relic, a stage, the strikes, a chance.
	var ok := true
	for c: Control in [scene._relic_row.get_child(0), scene._meter, scene._shelf_slots[5], scene._pristine_icon]:
		var made: Object = tips._build(c, "1")
		ok = ok and made is Control
		made.free()
	_check("tooltips: every card builds", ok)
	tips._close()
	tips.set_process(true)
	# The shop: from the anvil's left edge to the relic panel's right edge, the eye centred under it.
	var shop: Control = scene.get_children().filter(func(c: Node) -> bool: return "_eye" in c)[0]
	G.open_shop()
	shop._centre()
	var box: Rect2 = shop._panel.get_rect()
	var eye: Rect2 = shop._eye.get_rect()
	_check("shop: lined up with the anvil and the relic panel", box.position.x == scene.CENTRE.position.x and box.end.x == scene.RIGHT.end.x)
	_check("shop: the eye is centred under it, on the screen", eye.get_center().x == box.get_center().x and eye.position.y >= box.end.y and eye.end.y <= 1080.0)
	shop._eye.pressed.emit()
	shop._process(1.0)
	var hid: bool = shop._panel.modulate.a == 0.0 and shop._dim.modulate.a == 0.0 and G.shop_is_open
	shop._eye.pressed.emit()
	shop._process(1.0)
	_check("shop: the eye hides it and brings it back", hid and shop._panel.modulate.a == 1.0)
	shop._eye.pressed.emit()
	G.close_shop()
	_check("shop: the next one opens in view", not shop._looking)


## The quick slot chances must equal the plain count, and counting must never hold the game up.
func _fast_odds() -> void:
	G.new_run(3)
	var bad := 0
	var slots := [[{"t": "count", "kind": "shape", "value": 1, "n": 4}, {"t": "count", "kind": "rarity", "value": 1, "n": 1}],
		[{"t": "rarity_mix", "needs": [3, 3, 1]}], [{"t": "rising"}], [{"t": "sandwich"}], [{"t": "double", "pos": 0}, {"t": "rarity_max_at", "pos": 2, "max": 0}]]
	for ids: Array in [[], [&"top_hat", &"old_boot"], [&"bullseye", &"cherries"], [&"belt", &"gilded_edge", &"mirror_anvil"], [&"triangle_truth", &"beach_ball"]]:
		G.relics.clear()
		for id: StringName in ids:
			G.relics.append(id)
		G._set_part_rules()
		var m: Dictionary = G.mods()
		for conds: Array in slots:
			var a := Odds.slot_odds(conds, m)
			if absf(a - Odds.slot_odds_slow(conds, m)) > 1e-12 + a * 1e-9:
				bad += 1
	_check("slot chances: the quick count equals the plain one", bad == 0)
	G.new_run(3)
	var was: bool = G.odds_in_background
	G.odds_in_background = true
	G.well_pts = 0.01
	G.refresh_odds()
	G.well_pts = 0.02
	G.refresh_odds()
	var t := Time.get_ticks_msec()
	while G._odds_task >= 0 and Time.get_ticks_msec() - t < 20000:
		await process_frame
	var s: Dictionary = G.shelf[0]
	_check("slot chances: the newest change wins when one is being counted", is_equal_approx(s.odds, Odds.slot_odds(s.def.conds, G.mods())))
	G.odds_in_background = was
