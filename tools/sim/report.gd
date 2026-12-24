extends SceneTree
## Turns the robot's runs (tools/sim/runs/*.jsonl) into docs/robot_playtest.md, and with
## --taste into tools/sim/taste.json (which relics the normal and careful players like).
## Godot --headless --path . -s res://tools/sim/report.gd [-- --taste]

const DIR := "res://tools/sim/runs/"
const LANDMARK := 4      # "owned by the start of stage 4", for the second look at relics
## Relics whose best use the robot doesn't plan for, and why.
const CHECK := {
	"treasure_map": "needs you to sit on gold; the robot spends it",
	"cherries": "needs doubles parked on the bench; the robot uses them",
	"funnel": "needs recycling for strikes; the robot never does that",
	"hoarders_bench": "needs a full bench on purpose",
	"cauldron": "needs mythics sold on purpose",
	"price_tag": "needs doubles sold on purpose",
	"sourdough": "needs parts kept for the stage end",
	"toaster": "the robot doesn't see strikes getting hotter",
	"dirty_sock": "only good with on-fill relics",
	"jackpot": "only good with start-of-stage relics",
	"metronome": "only good with on-forge relics",
	"four_leaf_clover": "depends on the other relics",
	"teapot": "depends on how many potions you use",
	"lollipop": "the robot doesn't save the free buy for the dearest thing",
	"small_hammer": "the robot plans simple bench moves only",
	"spare_parts": "fills the bench by itself, which the robot can't plan for",
	"early_bird": "more shops made this random buyer waste more gold",
	"anchor": "the robot doesn't see that strikes are safer",
}
var out: Array[String] = []


func _init() -> void:
	_go.call_deferred()


func _load(prefix: String) -> Array:
	var a: Array = []
	for f in DirAccess.get_files_at(DIR):
		if f.begins_with(prefix) and f.ends_with(".jsonl"):
			for l in FileAccess.get_file_as_string(DIR + f).split("\n", false):
				a.append(JSON.parse_string(l))
	return a


static func _mean(a: Array) -> float:
	var s := 0.0
	for x in a:
		s += float(x)
	return s / maxi(1, a.size())


static func _var(a: Array) -> float:
	var m := _mean(a)
	var s := 0.0
	for x in a:
		s += (float(x) - m) * (float(x) - m)
	return s / maxi(1, a.size() - 1)


## [difference, standard error, count with]
static func _diff(yes: Array, no: Array) -> Array:
	if yes.size() < 5 or no.size() < 5:
		return [0.0, 99.0, yes.size()]
	return [_mean(yes) - _mean(no), sqrt(_var(yes) / yes.size() + _var(no) / no.size()), yes.size()]


static func _owned(r: Dictionary, before: int) -> Dictionary:
	var d := {}
	for id in r.given:
		d[id] = true
	for b in r.bought:
		if int(b[1]) < before:
			d[b[0]] = true
	return d


## Slots filled, minus what owning that many relics gives on average (rich runs own more).
func _level(later: Array, own: Array) -> Array:
	var x: Array = own.map(func(d: Dictionary) -> float: return d.size())
	var y: Array = later.map(func(r: Dictionary) -> float: return r.filled)
	var mx := _mean(x)
	var my := _mean(y)
	var up := 0.0
	var down := 0.0001
	for i in x.size():
		up += (x[i] - mx) * (y[i] - my)
		down += (x[i] - mx) * (x[i] - mx)
	var out_a: Array = []
	for i in x.size():
		out_a.append(y[i] - up / down * (x[i] - mx))
	return out_a


func _name(id: String) -> String:
	return String(Cfg.relic(StringName(id)).get("name", id))


func _go() -> void:
	await process_frame
	var rel := _load("relics_")
	# Relics: given at random at the start, so "with" and "without" differ only by the relic.
	var rows: Array = []
	var later := rel.filter(func(r: Dictionary) -> bool: return int(r.stage) >= LANDMARK)
	var own: Array = later.map(func(r: Dictionary) -> Dictionary: return _owned(r, LANDMARK))
	var level := _level(later, own)
	for x in Cfg.RELICS:
		var id := String(x.id)
		var yes: Array = []
		var no: Array = []
		for r in rel:
			(yes if (r.given as Array).has(id) else no).append(r.filled)
		var y2: Array = []
		var n2: Array = []
		for i in later.size():
			if not (later[i].given as Array).has(id):   # its own runs: none counted twice
				(y2 if own[i].has(id) else n2).append(level[i])
		var a := _diff(yes, no)
		var b := _diff(y2, n2)
		# Both looks together, each counted by how sure it is.
		var wa: float = 1.0 / (a[1] * a[1])
		var wb: float = 1.0 / (b[1] * b[1])
		var both: float = (a[0] * wa + b[0] * wb) / (wa + wb)
		rows.append({"id": id, "a": a, "b": b, "both": both, "se": sqrt(1.0 / (wa + wb)), "tier": x.tier})
	rows.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.both > q.both)
	if "--taste" in OS.get_cmdline_user_args():
		var t := {}
		var spread := _var(rows.map(func(r: Dictionary) -> float: return r.both))
		var noise := _mean(rows.map(func(r: Dictionary) -> float: return r.se * r.se))
		var real := maxf(0.05, spread - noise)
		for r in rows:
			t[r.id] = snappedf(r.both * real / (real + r.se * r.se), 0.01)
		var f := FileAccess.open("res://tools/sim/taste.json", FileAccess.WRITE)
		f.store_string(JSON.stringify(t, "\t"))
		f.close()
		for r in rows:
			print("%-18s %+.2f (se %.2f)  start %+.2f/%.2f n%d  later %+.2f/%.2f n%d" % [_name(r.id), r.both, r.se, r.a[0], r.a[1], r.a[2], r.b[0], r.b[1], r.b[2]])
		print("runs %d, spread %.2f, noise %.2f" % [rel.size(), spread, noise])
		quit()
		return
	var sets := {"careless": _load("play_careless"), "normal": _load("play_normal"), "careful": _load("play_careful")}
	out.append("# Robot playtest\n")
	out.append("The robot played whole runs with the real game rules. It only measured: nothing in the game was changed.\n")
	out.append("## Three players\n")
	out.append("No free relics. They buy what they can afford. Careless buys anything; normal and careful skip the relics that looked weak in the first 1,306 relic test runs.\n")
	out.append("| Player | Runs | Wins | Average stage | Average slots filled (of 60) | Forges per run |\n|---|---|---|---|---|---|")
	for s in sets:
		var a: Array = sets[s]
		if a.is_empty():
			continue
		out.append("| %s | %d | %d (%.1f%%) | %.1f | %.1f | %d |" % [s.capitalize(), a.size(), _wins(a), 100.0 * _wins(a) / a.size(), _mean(a.map(func(r: Dictionary) -> float: return r.stage)), _mean(a.map(func(r: Dictionary) -> float: return r.filled)), roundi(_mean(a.map(func(r: Dictionary) -> float: return r.forges)))])
	out.append("| Relic test (6 random relics) | %d | %d (%.1f%%) | %.1f | %.1f | %d |" % [rel.size(), _wins(rel), 100.0 * _wins(rel) / maxi(1, rel.size()), _mean(rel.map(func(r: Dictionary) -> float: return r.stage)), _mean(rel.map(func(r: Dictionary) -> float: return r.filled)), roundi(_mean(rel.map(func(r: Dictionary) -> float: return r.forges)))])
	out.append("\n## Where runs die\n")
	out.append("Of the runs that reach a stage, how many are lost there.\n")
	out.append("| Stage | Careless | Normal | Careful | Relic test |\n|---|---|---|---|---|")
	for st in range(1, 11):
		var cells: Array = []
		for a: Array in [sets.careless, sets.normal, sets.careful, rel]:
			var at := a.filter(func(r: Dictionary) -> bool: return int(r.stage) >= st).size()
			var died := a.filter(func(r: Dictionary) -> bool: return int(r.stage) == st and not r.won).size()
			cells.append("-" if at == 0 else "%d%%%s" % [roundi(100.0 * died / at), " (only %d runs)" % at if at < 20 else ""])
		out.append("| %d | %s |" % [st, " | ".join(cells)])
	var all: Array = rel + sets.careless + sets.normal + sets.careful
	var lost := all.filter(func(r: Dictionary) -> bool: return not r.won)
	var row_n := [0, 0, 0]
	var only_top := 0
	var prist := 0
	var slots_left := 0
	var kinds := {}
	for r in lost:
		if (r.left as Array).size() == 1 and int(r.left[0][0]) == 0:
			only_top += 1
		for l in r.left:
			row_n[0 if int(l[0]) == 0 else 1 if int(l[0]) < 3 else 2] += 1
			slots_left += 1
			prist += int(l[2])
	out.append("\nSlots still empty when a run was lost: top %d%%, middle %d%%, bottom %d%%. In %d%% of lost runs the top slot was the only one missing. %d%% of the empty slots were Pristine." % [_pc(row_n[0], slots_left), _pc(row_n[1], slots_left), _pc(row_n[2], slots_left), _pc(only_top, lost.size()), _pc(prist, slots_left)])
	out.append("\n## Slot rules that end runs\n")
	out.append("Top slots only: how often a run that met this rule in its top slot died there, against what is usual for the same stages.\n")
	out.append_array(_killers(all))
	out.append("\n## Gold\n")
	var play: Array = sets.normal + sets.careful
	out.append("Normal and careful players, average gold per stage (runs that cleared the stage).\n")
	out.append("| Stage | Sales | Slots | Leftover forges | Other in | Relics | Parts | Potions | Strikes | Rerolls | Gold after |\n|---|---|---|---|---|---|---|---|---|---|---|")
	for st in range(1, 11):
		var a := play.filter(func(r: Dictionary) -> bool: return int(r.stage) > st or r.won)
		if a.size() < 5:
			break
		var c: Array = []
		for k in ["sales", "slots", "bonus", "", "relics", "parts", "potions", "strikes", "rerolls"]:
			c.append(str(roundi(_mean(a.map(func(r: Dictionary) -> float:
				var d: Dictionary = r.ledger[st - 1]
				return float(d.get("start", 0)) + float(d.get("recycled", 0)) if k == "" else float(d.get(k, 0)))))))
		var g := a.filter(func(r: Dictionary) -> bool: return (r.gold_at as Array).size() >= st)
		out.append("| %d | %s | %d |" % [st, " | ".join(c), roundi(_mean(g.map(func(r: Dictionary) -> float: return r.gold_at[st - 1])))])
	out.append("\nUnspent gold when a run was lost (normal and careful): average %d, half of them had %d or less." % [roundi(_mean(play.filter(func(r: Dictionary) -> bool: return not r.won).map(func(r: Dictionary) -> float: return r.gold))), _median(play.filter(func(r: Dictionary) -> bool: return not r.won).map(func(r: Dictionary) -> float: return r.gold))])
	out.append("\n## Relics\n")
	out.append("How many more slots a run fills with the relic than without it. From the relic test: %d runs, 6 random relics each, random shopping. \"Sure\" means it is very unlikely to be luck; \"maybe\" could still be luck; \"no clear effect\" means too close to zero to tell.\n" % rel.size())
	out.append("| Relic | Tier | Slots | Give or take | How sure | Note |\n|---|---|---|---|---|---|")
	for r in rows:
		var z: float = absf(r.both) / r.se
		out.append("| %s | %s | %+.1f | %.1f | %s | %s |" % [_name(r.id), Cfg.TIER_NAMES[r.tier], r.both, 2.0 * r.se, "sure" if z >= 3.3 else "maybe" if z >= 2.0 else "no clear effect", "check yourself: " + CHECK[r.id] if CHECK.has(r.id) else ""])
	out.append("\nWith %d relics, about 3 would show \"maybe\" by pure luck.\n" % rows.size())
	out.append("### By tier\n")
	out.append("| Tier | Average slots | Relics |\n|---|---|---|")
	for t in 4:
		var a := rows.filter(func(r: Dictionary) -> bool: return r.tier == t)
		out.append("| %s | %+.1f | %d |" % [Cfg.TIER_NAMES[t], _mean(a.map(func(r: Dictionary) -> float: return r.both)), a.size()])
	out.append("\n## Gold from relics\n")
	out.append("Average gold made or saved per run while owned, all copies together (all players). Only relics whose gold the game counts.\n")
	out.append("| Relic | Gold per run |\n|---|---|")
	var gold := {}
	for r in all:
		for id in r.relic_stats:
			var s: Dictionary = r.relic_stats[id]
			if float(s.gold) + float(s.saved) > 0:
				if not gold.has(id):
					gold[id] = []
				gold[id].append(float(s.gold) + float(s.saved))
	var gk := gold.keys().filter(func(k: String) -> bool: return gold[k].size() >= 20)
	gk.sort_custom(func(a: String, b: String) -> bool: return _mean(gold[a]) > _mean(gold[b]))
	for id in gk:
		out.append("| %s | %d |" % [_name(id), roundi(_mean(gold[id]))])
	out.append("\n## Pairs\n")
	out.append_array(_pairs(later, own, rows))
	out.append("\n## Potions\n")
	out.append("\"Finished a slot\": the totem fitted a slot right after the potion. The robot rarely buys potions, so these numbers are small: don't judge a potion by them. Potions that don't change a part always show 0%.\n")
	out.append("| Potion | Bought | Used | Finished a slot |\n|---|---|---|---|")
	var ps: Array = Cfg.POTIONS.map(func(p: Dictionary) -> Array:
		var n := [0, 0, 0]
		for r in all:
			n[0] += int(r.potion_bought.get(String(p.id), 0))
			n[1] += int(r.potion_used.get(String(p.id), 0))
			n[2] += int(r.potion_finished.get(String(p.id), 0))
		return [p.name, n[0], n[1], n[2]])
	ps.sort_custom(func(a: Array, b: Array) -> bool: return float(a[3]) / maxi(1, a[2]) > float(b[3]) / maxi(1, b[2]))
	for p in ps:
		out.append("| %s | %d | %d | %s |" % [p[0], p[1], p[2], "-" if p[2] == 0 else "%d%%" % _pc(p[3], p[2])])
	out.append("\n## What the robot can't tell you\n")
	out.append("- It is weaker than you: it doesn't save for a plan, build around a combo or remember what worked. Trust the comparisons, not its win rate.\n- It doesn't know if something is fun, clear or boring.\n- A relic marked \"check yourself\" may be better than its number, because the robot doesn't play for it.\n- Stages 9 and 10 have few runs, so the numbers there are rough.\n- Potions: it hardly buys them, so it says little about them.\n- 19 early runs had a potion the game refused (nothing was spent). They are still counted.")
	var f := FileAccess.open("res://docs/robot_playtest.md", FileAccess.WRITE)
	f.store_string("\n".join(out) + "\n")
	f.close()
	print("written, %d runs" % all.size())
	quit()


func _wins(a: Array) -> int:
	return a.filter(func(r: Dictionary) -> bool: return r.won).size()


func _pc(a: int, b: int) -> int:
	return roundi(100.0 * a / maxi(1, b))


func _median(a: Array) -> int:
	a.sort()
	return 0 if a.is_empty() else int(a[a.size() / 2])


## Deaths by the top slot's rules: the runs note every stage's top slot,
## so the ones filled count too.
func _killers(all: Array) -> Array[String]:
	var met := {}
	var died := {}
	var want := {}
	var at := {}
	var dead := {}
	for r in all:
		for st in range(1, int(r.stage) + 1):
			at[st] = int(at.get(st, 0)) + 1
		if not r.won and (r.left as Array).any(func(l: Array) -> bool: return int(l[0]) == 0):
			dead[int(r.stage)] = int(dead.get(int(r.stage), 0)) + 1
	for r in all:
		for st in range(1, int(r.stage) + 1):
			for k: String in r.tops[st - 1]:
				met[k] = int(met.get(k, 0)) + 1
				want[k] = float(want.get(k, 0.0)) + float(dead.get(st, 0)) / at[st]
				if st == int(r.stage) and not r.won and (r.left as Array).any(func(l: Array) -> bool: return int(l[0]) == 0):
					died[k] = int(died.get(k, 0)) + 1
	var keys := met.keys().filter(func(k: String) -> bool: return met[k] >= 60)
	keys.sort_custom(func(a: String, b: String) -> bool: return died.get(a, 0) / want[a] > died.get(b, 0) / want[b])
	var o: Array[String] = ["| Rule in the top slot | Seen | Died | Usual | Compared |\n|---|---|---|---|---|"]
	for k: String in keys:
		o.append("| %s | %d | %d%% | %d%% | x%.1f |" % [RULES.get(k, k), met[k], _pc(died.get(k, 0), met[k]), roundi(100.0 * want[k] / met[k]), died.get(k, 0) / want[k]])
	return o

const RULES := {"shape_at": "a shape in one spot", "color_at": "a colour in one spot", "rarity_at": "a rarity in one spot", "count:shape": "2-3 of one shape", "count:color": "2-3 of one colour",
	"count:rarity": "parts of a rarity or better", "same_color": "all same colour", "different_shapes": "3 different shapes", "double": "a double", "mirror": "top and bottom same shape and colour",
	"sandwich": "top and bottom same shape, middle different", "rising": "rarer going down", "falling": "rarer going up", "same_shape": "all same shape", "same_rarity": "all same rarity", "different_colors": "3 different colours",
	"exact": "a colour and shape together", "doubles": "2 or more doubles", "color_sandwich": "top and bottom same colour, middle different", "no_color": "none of a colour", "no_shape": "none of a shape",
	"exactly:shape": "exactly N of a shape", "exactly:color": "exactly N of a colour", "exactly:rarity": "exactly N of a rarity", "rarity_mix": "a mix of rarities", "rarity_max_at": "a rarity or lower in one spot", "rarity_max": "nothing above a rarity"}


## Pairs owned by the start of stage 4: more (or less) than the two relics alone explain.
func _pairs(later: Array, own: Array, rows: Array) -> Array[String]:
	var one := {}
	for r in rows:
		one[r.id] = r.both
	var base := _mean(later.map(func(r: Dictionary) -> float: return r.filled))
	var rest: Array = []
	for i in later.size():
		var x := float(later[i].filled) - base
		for id in own[i]:
			x -= float(one.get(id, 0.0))
		rest.append(x)
	var m := _mean(rest)
	var v := _var(rest)
	var sum := {}
	var n := {}
	for i in later.size():
		var ids: Array = own[i].keys()
		ids.sort()
		for a in ids.size():
			for b in range(a + 1, ids.size()):
				var k: String = ids[a] + "+" + ids[b]
				sum[k] = float(sum.get(k, 0.0)) + rest[i] - m
				n[k] = int(n.get(k, 0)) + 1
	var list: Array = []
	for k in n:
		if n[k] >= 15:
			list.append([k, sum[k] / n[k], (sum[k] / n[k]) / sqrt(v / n[k]), n[k]])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2])
	var bar := 4.3
	var o: Array[String] = ["Checked %d pairs. With that many, only a very strong signal counts (about %.1f times the noise).\n" % [list.size(), bar]]
	var sure := list.filter(func(x: Array) -> bool: return x[2] >= bar)
	o.append("**Pairs that are almost surely stronger together:** %s\n" % ("none found" if sure.is_empty() else ", ".join(sure.map(func(x: Array) -> String: return _pair(x)))))
	o.append("Clues only (most of these are probably luck):\n")
	o.append("| Pair | Extra slots | Times seen | Signal |\n|---|---|---|---|")
	for x in list.slice(0, 10):
		o.append("| %s | %+.1f | %d | %.1f |" % [_pair(x), x[1], x[3], x[2]])
	return o


func _pair(x: Array) -> String:
	var p := (x[0] as String).split("+")
	return "%s + %s" % [_name(p[0]), _name(p[1])]
