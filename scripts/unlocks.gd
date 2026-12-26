class_name Unlocks
extends RefCounted
## Relics and potions that start locked, each with a goal (user, 2026-12-26). A locked one never
## turns up in the shop or as a gift. Progress is saved per profile. Something the profile already
## found is never locked. With no profile open (tests, tools, robots) nothing is locked.
## Game calls add() and best(); to change a goal, change its row here.

const FILE := "forge_unlocks.json"

## what -> {key: the counter, need: how much of it, text: the goal as the player reads it}
const GOALS := {
	# Get further.
	"relic:head_start": {"key": "stage", "need": 4, "text": "Reach stage 4."},
	"relic:hourglass": {"key": "stage", "need": 6, "text": "Reach stage 6."},
	"relic:disco_ball": {"key": "stage", "need": 8, "text": "Reach stage 8."},
	"potion:mulligan": {"key": "stage", "need": 10, "text": "Reach stage 10."},
	"relic:anchor": {"key": "wins", "need": 1, "text": "Win a run."},
	"potion:extra_time": {"key": "losses", "need": 1, "text": "Lose a run."},
	# Do something special.
	"relic:cherries": {"key": "bench_doubles", "need": 2, "text": "Have 2 doubles on your bench.", "hide": true},
	"relic:jackpot": {"key": "totem_doubles", "need": 2, "text": "Have 2 doubles on one totem.", "hide": true},
	"relic:ladybug": {"key": "three_stars", "need": 1, "text": "Have 3 stars on one totem."},
	"relic:four_leaf_clover": {"key": "three_rainbow", "need": 1, "text": "Have 3 rainbow parts on one totem."},
	"relic:wishbone": {"key": "three_rare", "need": 1, "text": "Have 3 rare or better parts on one totem."},
	"relic:trophy": {"key": "three_epic", "need": 1, "text": "Have 3 epic or better parts on one totem."},
	"relic:treasure_map": {"key": "gold_held", "need": 500, "text": "Hold 500 gold."},
	"relic:toaster": {"key": "totem_strikes", "need": 10, "text": "Strike 10 times on one totem."},
	"relic:sourdough": {"key": "full_bench", "need": 1, "text": "End a stage with a full bench."},
	"relic:small_hammer": {"key": "pristine", "need": 1, "text": "Fill a pristine slot."},
	"relic:cauldron": {"key": "mythics_sold", "need": 1, "text": "Sell a mythic part."},
	# Just keep playing.
	"relic:domino": {"key": "slots", "need": 100, "text": "Fill 100 slots."},
	"potion:smudge": {"key": "pristine", "need": 10, "text": "Fill 10 pristine slots."},
	"relic:spare_parts": {"key": "totems_sold", "need": 100, "text": "Sell 100 totems."},
	"relic:price_tag": {"key": "doubles_sold", "need": 10, "text": "Sell 10 doubles."},
	"relic:crown": {"key": "legendaries", "need": 10, "text": "Get 10 legendary parts."},
	"relic:wishing_well": {"key": "gold_gained", "need": 5000, "text": "Gain 5000 gold in total."},
	"potion:mirror": {"key": "potions", "need": 25, "text": "Use 25 potions."},
}

static var _n := {}            # counter -> how much so far
static var _open := {}         # what was unlocked -> date
static var _all := false       # this profile chose Unlock all (achievements could skip it later)
static var _loaded := false
static var _dirty := false


static func active() -> bool:
	return Profiles.current > 0 and Hall.enabled


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	_dirty = false
	var d := _file(Profiles.path(FILE)) if Profiles.current > 0 else {}
	_n = d.get("progress", {})
	_open = d.get("open", {})
	_all = d.get("all", false)


static func _file(p: String) -> Dictionary:
	if not FileAccess.file_exists(p):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(p))
	return d if d is Dictionary else {}


## Another profile (or a test): read again when needed.
static func reset() -> void:
	_loaded = false


## Saved along with the run, and at once when something unlocks.
static func flush() -> void:
	if _dirty and active():
		_dirty = false
		Profiles.write(Profiles.path(FILE), {"progress": _n, "open": _open, "all": _all})


static func is_open(kind: String, id: StringName) -> bool:
	var what := "%s:%s" % [kind, id]
	if not GOALS.has(what) or not active():
		return true
	_load()
	return _all or _open.has(what) or Found.has(kind, id)


## Only the rows (of Cfg.RELICS or Cfg.POTIONS) that are not locked.
static func only_open(kind: String, rows: Array) -> Array:
	return rows.filter(func(r: Dictionary) -> bool: return is_open(kind, r.id))


static func goal(kind: String, id: StringName) -> String:
	return GOALS["%s:%s" % [kind, id]].text


## "31 / 50", or "" for goals done in one go.
static func progress(kind: String, id: StringName) -> String:
	_load()
	var g: Dictionary = GOALS["%s:%s" % [kind, id]]
	if g.need == 1 or g.has("hide"):
		return ""
	return "%d / %d" % [mini(int(_n.get(g.key, 0)), g.need), g.need]


## `n` more of something, over all runs.
static func add(key: String, n := 1, quiet := false) -> void:
	if n > 0 and active():
		_load()
		_set_count(key, int(_n.get(key, 0)) + n, quiet)


## The most of something at one time.
static func best(key: String, v: int, quiet := false) -> void:
	if active():
		_load()
		if v > int(_n.get(key, 0)):
			_set_count(key, v, quiet)


static func _set_count(key: String, v: int, quiet: bool) -> void:
	_n[key] = v
	_dirty = true
	for what: String in GOALS:
		if GOALS[what].key != key or v < GOALS[what].need or _open.has(what):
			continue
		var kind := what.get_slice(":", 0)
		var id := StringName(what.get_slice(":", 1))
		var news := not is_open(kind, id)
		_open[what] = Time.get_date_string_from_system()
		flush()
		if news and not quiet:
			Profiles._game().unlocked.emit(kind, id)


## The first time a profile meets the locks: its won runs and the run in progress count.
static func first_look(game: Node, wins: int) -> void:
	if not active() or FileAccess.file_exists(Profiles.path(FILE)) or (wins == 0 and game.forges == 0):
		return
	add("wins", wins, true)
	best("stage", Stages.COUNT if wins > 0 else game.stage, true)
	add("slots", (wins * Stages.COUNT + game.stage - 1) * game.shelf.size() + game.filled_count(), true)


## The profile screen's Unlock all: everything open for good in profile `i`.
static func unlock_all(i: int) -> void:
	if i == Profiles.current:
		flush()
	var d := _file(Profiles.dir(i) + FILE)
	d["all"] = true
	Profiles.write(Profiles.dir(i) + FILE, d)
	if i == Profiles.current:
		reset()


static func has_all(i: int) -> bool:
	return _file(Profiles.dir(i) + FILE).get("all", false)
