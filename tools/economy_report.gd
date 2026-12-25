extends SceneTree
## Prints the numbers Handoff 2 asks about: average totem sale vs forge cost,
## and the odds of each stage's top slot for a few seeds.
## Run: --headless --path . -s res://tools/economy_report.gd

func _init() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var m := Roller.default_mods()
	var n := 200000
	var vals: Array[int] = []
	var total := 0
	for i in n:
		var v := 0
		for p: Part in Roller.roll_totem(rng, m, i + 1):
			v += p.value()
		vals.append(v)
		total += v
	vals.sort()
	var below := 0
	for v in vals:
		if v < Cfg.FORGE_COST:
			below += 1
	print("totem sale: mean %.2f  median %d  p90 %d  p99 %d   forge cost %d   sells for less than the cost: %.1f%%" % [
		float(total) / n, vals[n / 2], vals[n * 9 / 10], vals[n * 99 / 100], Cfg.FORGE_COST, 100.0 * below / n])
	print("net gold per forge (sale - cost): %+.2f on average" % (float(total) / n - Cfg.FORGE_COST))
	var outcomes := Odds.part_outcomes(m)
	for s in [1, 2, 3]:
		var r := RandomNumberGenerator.new()
		r.seed = hash("stage:%d" % s)
		var line := "seed %d top slots:" % s
		var run := Stages.generate_run(r)
		for st in range(1, Stages.COUNT + 1):
			var top: Dictionary = run[st - 1][0]
			var o := Odds.slot_odds(top.conds, m, outcomes)
			line += "  %d: 1 in %s" % [st, _short(1.0 / o)]
		print(line)
	_per_stage(m, outcomes, float(total) / n)
	_first_shop(float(total) / n)
	quit()


## Per stage over many seeds: the shelf odds (median slot, top slot), the gold on the
## shelf, the forges a perfect player needs on average (sum of 1/odds), the forge limit,
## and gold made from sales in that many forges minus their cost.
func _per_stage(m: Dictionary, outcomes: Array, mean_sale: float) -> void:
	var seeds := 8
	print("\nper stage over %d seeds (no relics; a totem sells for %.2f on average, forging costs %d):" % [seeds, mean_sale, Cfg.FORGE_COST])
	print("stage | median slot | top slot (median) | shelf gold | forges needed | limit | sales - cost over those forges")
	var per: Array = []
	for s in Stages.COUNT:
		per.append({"mid": [], "top": [], "gold": [], "need": []})
	for k in seeds:
		var r := RandomNumberGenerator.new()
		r.seed = hash("report:%d" % k)
		var run := Stages.generate_run(r)
		for s in Stages.COUNT:
			var odds: Array = []
			var g := 0
			var need := 0.0
			for i in run[s].size():
				var slot: Dictionary = run[s][i]
				var o := Odds.slot_odds(slot.conds, m, outcomes)
				odds.append(o)
				g += Stages.slot_gold(s + 1, i)
				need += 1.0 / o
			odds.sort()
			per[s].mid.append(odds[odds.size() / 2])
			per[s].top.append(odds[0])
			per[s].gold.append(g)
			per[s].need.append(need)
	for s in Stages.COUNT:
		var d: Dictionary = per[s]
		for key in d:
			(d[key] as Array).sort()
		var need: float = d.need[seeds / 2]
		print("%2d | 1 in %s | 1 in %s | %d | %s | %d | %+d" % [s + 1, _short(1.0 / d.mid[seeds / 2]), _short(1.0 / d.top[seeds / 2]), d.gold[seeds / 2], _short(need), Stages.limit(s + 1), roundi(minf(need, Stages.limit(s + 1)) * (mean_sale - Cfg.FORGE_COST))])


func _short(x: float) -> String:
	if x >= 1e6:
		return "%.1fM" % (x / 1e6)
	if x >= 1e3:
		return "%.1fk" % (x / 1e3)
	return str(roundi(x))


## The first shop (after Cfg.SHOP_EVERY forges, no relics): gold in hand vs what is on offer.
func _first_shop(mean_sale: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var wsum := 0.0
	var relic := 0.0
	for t in Cfg.RELIC_TIER_WEIGHTS.size():
		wsum += Cfg.RELIC_TIER_WEIGHTS[t]
		relic += Cfg.RELIC_TIER_WEIGHTS[t] * Cfg.boosted(Cfg.RELIC_TIER_PRICES[t])
	relic /= wsum
	var part := 0.0
	for i in 20000:
		part += Cfg.boosted(Roller.shop_price(Roller.roll_shop_part(rng)))
	part /= 20000.0
	var potion := Cfg.boosted(int(Cfg.POTIONS[0].price))
	var offer := Cfg.SHOP_RELICS * relic + Cfg.SHOP_PARTS * part + Cfg.SHOP_POTIONS * potion
	var gold := Cfg.START_GOLD + Cfg.SHOP_EVERY * (mean_sale - Cfg.FORGE_COST)
	print("\nfirst shop (after %d forges, sales only, no slot gold): about %d gold in hand" % [Cfg.SHOP_EVERY, roundi(gold)])
	print("on offer: %d relics at about %d each, %d parts at about %d each, %d potion at %d = about %d in all" % [
		Cfg.SHOP_RELICS, roundi(relic), Cfg.SHOP_PARTS, roundi(part), Cfg.SHOP_POTIONS, potion, roundi(offer)])
	print("you can afford about %.1f relics, %.0f%% of the whole offer (target: about half)" % [gold / relic, 100.0 * gold / offer])
	print("a full stage-1 limit of forges (%d) earns about %d from sales alone" % [Stages.limit(1), roundi(Stages.limit(1) * (mean_sale - Cfg.FORGE_COST))])
