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


func _run() -> void:
	_stages()
	G.new_run(42)
	G.set_shelf(ShelfData.default_shelf())
	print("odds: ")
	for s in G.shelf:
		print("    ", s.text, ": ", G.odds_text(s.odds))
	# Step 2: forge, cooldown, auto-sell
	_check("start gold", G.gold == Cfg.START_GOLD)
	_check("first forge costs", G.forge() and G.anvil.size() == 3 and G.forges == 1 and G.gold == Cfg.START_GOLD - Cfg.FORGE_COST)
	_check("cooldown blocks forging", not G.forge())
	var price: int = G.weapon_price()
	_check("forging again sells and pays", _forge() and G.gold == Cfg.START_GOLD - 2 * Cfg.FORGE_COST + price)
	_check("timer started", G.timing)
	G.gold = 0
	var p2: int = G.weapon_price()
	_forge()
	_check("short: the forge takes what you have (%d)" % G.gold, G.gold == maxi(0, p2 - Cfg.FORGE_COST))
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
	_check("a fresh weapon is a straight forge", G.is_straight())
	G.gold = 10
	_check("free strike 1", G.strike(0) and G.charges == 1 and G.gold == 10)
	_check("a struck weapon is not a straight forge, but still pristine", not G.is_straight() and ShelfData.pristine(G.anvil))
	_check("free strike 2", G.strike(1) and G.charges == 0)
	_check("gold strike", G.strike(2) and G.gold == 10 - Cfg.strike_price(0))
	G.gold = 1
	_check("denied without gold", not G.strike(0) and G.gold == 1)
	G._process(Cfg.CHARGE_REFILL + 0.01)
	_check("charge refills", G.charges == 1)
	_strikes_and_bin()
	# Step 4: shelf
	var S := Cfg.Shape
	var C := Cfg.Col
	_forge([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.SQUARE, C.RED, 0), Part.make(S.SQUARE, C.BLUE, 0)])
	_check("circle-on-top slot fits", G.slot_fits(7) and G.fitting.has(7) and G.fitting.has(5))
	_check("non-matching slot doesn't", not G.slot_fits(0))
	_check("place", G.place(7) and G.shelf[7].weapon != null and not G.has_weapon())
	var g0: int = G.gold
	_check("forge after placing is free", G.forge_cost() == 0 and _forge() and G.gold == g0 and G.forge_cost() == Cfg.FORGE_COST)
	# Step 5: bench
	_forge([Part.make(S.STAR, C.RAINBOW, 4), Part.make(S.SQUARE, C.RED, 0), Part.make(S.SQUARE, C.BLUE, 0)])
	_check("save to bench", G.anvil_to_bench(0, 0) and G.bench[0] != null and G.anvil[0] == null)
	_check("a weapon with an empty spot fits no slot", G.fitting.is_empty() and not G.slot_fits(7))
	_check("swap from bench", G.bench_to_anvil(0, 2) and (G.anvil[2] as Part).shape == S.STAR and (G.bench[0] as Part).color == C.BLUE)
	# Step 6: shop every 10 forges
	while not G.shop_is_open:
		_forge()
	_check("shop opened at %d forges" % G.forges, G.shop_is_open and G.shop_relics.size() == 3 and G.shop_parts.size() == 3)
	_check("no forging in the shop", not _forge())
	G.gold = 1000
	var id: StringName = G.shop_relics[0].id
	_check("buy relic", G.buy_relic(0) and G.has_relic(id))
	_check("bench full refuses a part", not G.buy_part(0))
	G.bench[0] = null
	_check("buy part to bench", G.buy_part(0) and G.bench[0] != null and (G.bench[0] as Part).from_shop)
	G.close_shop()
	_check("shop closed", not G.shop_is_open)
	# Step 7: relic effects
	for r in Cfg.RELICS:
		G.gain_relic(r.id)
	_check("deep bench", G.bench.size() == Cfg.BENCH_START + Cfg.DEEP_BENCH_SLOTS)
	_check("cheap hands", G.gold_strike_cost() == Cfg.strike_price(G.paid_strikes, Cfg.CHEAP_HANDS_OFF))
	_check("quick hands", is_equal_approx(G.refill_time(), Cfg.QUICK_HANDS_REFILL))
	_forge([Part.make(S.CIRCLE, C.GREEN, 0), Part.make(S.SQUARE, C.YELLOW, 0), Part.make(S.SQUARE, C.BLUE, 0)])
	G.charges = 2
	G.strike(1)
	_check("dye lock keeps colour", (G.anvil[1] as Part).color == C.YELLOW)
	var lucky := true
	var rng := RandomNumberGenerator.new()
	for k in range(1, 3001):
		var w := Roller.roll_weapon(rng, G.mods(), k)
		if k % Cfg.LUCKY_ANVIL_EVERY == 0:
			var best := 0
			for p: Part in w:
				best = maxi(best, p.rarity)
			lucky = lucky and best >= Cfg.Rarity.RARE
	_check("lucky anvil every 3rd forge", lucky)
	_new_relics()
	_safety()
	# Win
	for i in G.shelf.size() - 1:
		G.shelf[i].weapon = [Part.make(0, 0, 0), Part.make(0, 0, 0), Part.make(0, 0, 0)]
	G.shelf[G.shelf.size() - 1].weapon = null
	_forge([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.SQUARE, C.RED, 0), Part.make(S.SQUARE, C.BLUE, 0)])
	G.stage = Stages.COUNT
	_check("win when the last slot of the last stage fills", G.place(G.shelf.size() - 1) and G.is_won)
	_check("the win is recorded: %d forges" % G.forges, G.last_record.get("forges", -1) == G.forges and G.last_record.get("new_best", false))
	_check("harder slots pay more", Stages.slot_gold(0.001) > Stages.slot_gold(0.1) and Stages.slot_gold(0.5) >= 1)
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
	G.shelf[5].weapon = [Part.make(S.CIRCLE, C.BLUE, 1), Part.make(S.TRIANGLE, C.GREEN, 0), Part.make(S.SQUARE, C.RED, 2)]
	G.shelf[3].weapon = [Part.make(S.SQUARE, C.RED, 0), Part.make(S.CIRCLE, C.RED, 3), Part.make(S.TRIANGLE, C.YELLOW, 0)]
	G.gain_relic(&"deep_bench")
	G.gain_relic(&"prism")
	G.gain_relic(&"third_hand")
	G.gain_relic(&"mould")
	G.gain_relic(&"shop_bell")
	G.gain_relic(&"star_seeker")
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
	stip.add_child(load("res://scripts/ui/main.gd").StageTrack.new()._make_custom_tooltip("10"))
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
			if G.shop_is_open:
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
	_check("fresh forge is pristine and fits", ShelfData.pristine(G.anvil) and G.slot_fits(0))
	G.anvil_to_bench(1, 0)
	G.bench_to_anvil(0, 1)
	_check("a part back from the bench is not pristine", not ShelfData.pristine(G.anvil) and not G.slot_fits(0) and G.slot_needs_pristine(0) and G.slot_fits(1))
	G.charges = 2
	G.strike(1)
	_check("striking the benched part makes it pristine again", ShelfData.pristine(G.anvil) and G.slot_fits(0))
	# Clearing a stage
	var g0: int = G.gold
	var pays: int = G.shelf[0].gold + G.shelf[1].gold
	_check("every slot pays gold", G.shelf[0].gold > 0 and G.shelf[1].gold > 0)
	G.place(0)
	_forge([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.SQUARE, C.RED, 0), Part.make(S.SQUARE, C.BLUE, 0)])
	G.place(1)
	_check("stage cleared: slot gold plus the leftover bonus", G.stage_done and not G.is_won and G.gold == g0 + pays + Stages.bonus(G.forge_limit() - G.stage_forges()))
	_check("the stage is logged", G.stage_log.size() == 1 and G.stage_log[0].forges == G.stage_forges())
	_check("no forging while the stage card shows", not _forge())
	G.bench[0] = Part.make(S.STAR, C.RED, 2)
	G.next_stage()
	_check("next stage dealt", G.stage == 2 and not G.stage_done and G.shelf.size() == 6 and G.filled_count() == 0)
	_check("bench kept across stages", G.bench[0] != null)


## The rule-changing relics added after the starting set (all owned at this point).
func _new_relics() -> void:
	var S := Cfg.Shape
	var C := Cfg.Col
	_check("third hand: +1 free strike", G.max_charges() == Cfg.FREE_CHARGES + Cfg.THIRD_HAND_CHARGES)
	_check("hot iron: faster forge", is_equal_approx(G.forge_cooldown(), Cfg.HOT_IRON_COOLDOWN))
	_check("shop bell: shop every %d" % Cfg.SHOP_BELL_EVERY, G.shop_every() == Cfg.SHOP_BELL_EVERY)
	_check("haggler: cheaper shop", G.shop_cost(40) == 30)
	# Mould + Whetstone: a strike keeps the shape and never drops rarity.
	var kept := true
	for k in 40:
		if G.shop_is_open:
			G.close_shop()
		_forge([Part.make(S.TRIANGLE, C.GREEN, 0), Part.make(S.SQUARE, C.YELLOW, Cfg.Rarity.EPIC), Part.make(S.CIRCLE, C.BLUE, 0)])
		G.charges = 1
		G.strike(1)
		var p: Part = G.anvil[1]
		kept = kept and p.shape == S.SQUARE and p.rarity >= Cfg.Rarity.EPIC
	_check("mould keeps shape, whetstone keeps rarity", kept)
	# Showcase + Second Wind: placing pays the sell value and refills free strikes.
	if G.shop_is_open:
		G.close_shop()
	G.set_shelf(ShelfData.default_shelf())
	_forge([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.SQUARE, C.RED, 0), Part.make(S.SQUARE, C.BLUE, 0)])
	if G.shop_is_open:
		G.close_shop()
	var slot := -1
	for i in G.shelf.size():
		if G.slot_fits(i):
			slot = i
	var before: int = G.gold
	var price: int = G.weapon_price() + (G.shelf[slot].gold if slot >= 0 else 0)
	G.charges = 0
	_check("a slot fits the test weapon", slot >= 0)
	if slot >= 0:
		G.place(slot)
		_check("showcase pays %d on placing (with the slot gold)" % price, G.gold == before + price)
		_check("second wind refills strikes", G.charges == G.max_charges())
	# Shop Bell: the shop opens after 7 forges.
	if G.shop_is_open:
		G.close_shop()
	G.cooldown_left = 0.0
	G.since_shop = 0
	var n := 0
	while not G.shop_is_open and n < 20:
		_forge()
		n += 1
	_check("shop bell opens the shop after %d forges" % n, n == Cfg.SHOP_BELL_EVERY)
	var cheap := true
	for o in G.shop_parts:
		cheap = cheap and o.price == G.shop_cost(Roller.shop_price(o.part))
	_check("haggler prices in the shop", cheap)
	G.close_shop()


## The safety net: a weapon that fits a slot isn't thrown away by a stray press.
func _safety() -> void:
	var S := Cfg.Shape
	var C := Cfg.Col
	if G.shop_is_open:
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
	_check("a strike on a fitting weapon warns first", not G.try_strike(0) and (G.anvil[0] as Part).shape == S.CIRCLE)
	_check("then strikes", G.try_strike(0))
	_forge([Part.make(S.SQUARE, C.RED, 0), Part.make(S.SQUARE, C.RED, 0), Part.make(S.SQUARE, C.BLUE, 0)])
	G.cooldown_left = 0.0
	_check("no fit: presses go straight through", G.fitting.is_empty() and G.try_forge())
	if G.shop_is_open:
		G.close_shop()


## Handoff 2 step 2: the chance rules, the wild shape and the weapon odds line.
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
	_check("but not for a second circle", not ShelfData.matches([Part.make(S.CIRCLE, 0, 0), Part.make(S.CIRCLE, 1, 0), w], [{"t": "different_shapes"}]))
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
	_check("the bin sells a bench part at full value (%d), even in the shop" % v, G.bin_bench(0) and G.gold == v and G.bench[0] == null)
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
	_check("every stage's top slot is rarer than the last", rising)
	var t0 := Time.get_ticks_msec()
	Odds.slot_odds(G.pyramids[9][0].conds, G.mods())
	print("  stage hover odds took %d ms" % (Time.get_ticks_msec() - t0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var total := 0
	for i in 20000:
		for p: Part in Roller.roll_weapon(rng, Roller.default_mods(), i + 1):
			total += p.value()
	_check("the average weapon sells for less than a forge costs (%.2f < %d)" % [total / 20000.0, Cfg.FORGE_COST], total / 20000.0 < Cfg.FORGE_COST)
	_limit_on = true
	G.set_shelf([{"conds": [{"t": "shape_at", "pos": 0, "shape": S.STAR}]}, {"conds": [{"t": "shape_at", "pos": 0, "shape": S.CIRCLE}]}])
	G.gold = 10000
	G.stage_start_forges = G.forges - G.forge_limit() + 1
	_check("one forge left", G.forges_left() == 1)
	_forge([Part.make(S.CIRCLE, C.RED, 0), Part.make(S.SQUARE, C.RED, 0), Part.make(S.SQUARE, C.BLUE, 0)])
	_check("out of forges: forging is refused", G.forges_left() == 0 and G.out_of_forges() and not _forge())
	_check("but strikes still work", G.strike(2))
	G.place(1)
	_check("placing the last weapon with slots unfilled ends the run", G.lost and not G.is_won)
	_check("a lost run is not recorded", G.last_record.get("forges", -1) != G.forges or G.last_record.is_empty())
	_limit_on = false
	G.new_run(5)
	_check("a new run clears the loss", not G.lost and G.forges_left() == Stages.limit(1))
