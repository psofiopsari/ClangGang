extends SceneTree
## Times the slot-chance work: a stage change and relic buys must not freeze a frame.
func _initialize() -> void:
	var G = root.get_node("Game")
	await process_frame
	var t := Time.get_ticks_msec()
	G.stage_done = true
	G.next_stage()
	print("next_stage, no relics: %d ms" % (Time.get_ticks_msec() - t))
	t = Time.get_ticks_msec()
	G.gain_relic(&"lucky_anvil")
	print("buy Lucky Anvil (frame cost): %d ms" % (Time.get_ticks_msec() - t))
	var before: float = G.shelf[0].odds
	t = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 5000:
		await process_frame
		if G._odds_task < 0:
			break
	print("background result after %d ms, slot 1 %.5f -> %.5f" % [Time.get_ticks_msec() - t, before, G.shelf[0].odds])
	var sync := 0.0
	G.compute_odds()
	sync = G.shelf[0].odds
	print("matches synchronous: ", is_equal_approx(sync, G.shelf[0].odds))
	t = Time.get_ticks_msec()
	G.stage_done = true
	G.next_stage()
	print("next_stage with Lucky Anvil (frame cost): %d ms" % (Time.get_ticks_msec() - t))
	var p := Roller.roll_shop_part(RandomNumberGenerator.new())
	p.shape2 = Cfg.Shape.STAR; p.color = Cfg.Col.RAINBOW; p.color2 = Cfg.Col.GREEN; p.rarity = Cfg.Rarity.RARE
	print("shop rainbow double: sells %d, costs %d" % [p.value(), Roller.shop_price(p)])
	for i in 60:
		await process_frame
	quit()
