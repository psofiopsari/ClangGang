class_name RunSave
extends RefCounted
## The run in progress, saved so it can be continued after closing the game (user, 2026-12-24).
## Every variable of Game is saved by itself (a new one needs no work here) except the ones in SKIP,
## along with the random number generators, so closing the game never re-rolls anything.

const VERSION := 1
## Game variables that are not part of a run.
const SKIP := ["odds_in_background", "save_records", "in_menu", "rolling", "last_guarded", "last_record",
	"demo", "demo_want", "demo_rolls", "demo_strikes"]


## Private helpers of Game that do belong to the run: everything else starting with _ is skipped.
const KEEP := ["_well_live"]


static func names(game: Object) -> Array[String]:
	var out: Array[String] = []
	for p: Dictionary in game.get_property_list():
		var n: String = p.name
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not SKIP.has(n) and (not n.begins_with("_") or KEEP.has(n)):
			out.append(n)
	return out


static func pack(v: Variant) -> Variant:
	if v is RandomNumberGenerator:
		return {"@": "rng", "seed": v.seed, "state": v.state}
	if v is Potion:
		return {"@": "potion", "id": v.id}
	if v is Part:
		var d := {"@": "part"}
		for p: Dictionary in v.get_property_list():
			if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
				d[p.name] = v.get(p.name)
		return d
	if v is Array:
		var a := Array([], v.get_typed_builtin(), v.get_typed_class_name(), v.get_typed_script())
		for x in v:
			a.append(pack(x))
		return a
	if v is Dictionary:
		var d := {}
		for k in v:
			d[k] = pack(v[k])
		return d
	return v


static func unpack(v: Variant) -> Variant:
	if v is Array:
		var a := Array([], v.get_typed_builtin(), v.get_typed_class_name(), v.get_typed_script())
		for x in v:
			a.append(unpack(x))
		return a
	if v is Dictionary:
		match v.get("@", ""):
			"potion":
				return Potion.make(v.id)
			"part":
				var p := Part.new()
				for k: String in v:
					if k != "@" and k != "lost":
						p.set(k, v[k])
				p.lost = v.get("lost", 0)   # last: a lost kid's shape and colour can't be set after it
				return p
		var d := {}
		for k in v:
			d[k] = unpack(v[k])
		return d
	return v


## Every variable of the run, packed.
static func grab(game: Object) -> Dictionary:
	var data := {}
	for n in names(game):
		data[n] = pack(game.get(n))
	return data


static func save(game: Object, path: String) -> bool:
	var data := grab(game)
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		return false
	f.store_var({"version": VERSION, "stage": game.stage, "forges": game.forges})
	f.store_var(data)
	f.close()
	return DirAccess.rename_absolute(path + ".tmp", path) == OK


## {version, stage, forges} of a saved run, {} = none.
static func header(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 8:
		return {}
	var h = f.get_var()
	return h if h is Dictionary and int(h.get("version", 0)) == VERSION else {}


## Puts a saved run into `game` (a fresh run already). False = no run, or one this version can't read.
static func load_into(game: Object, path: String) -> bool:
	if header(path).is_empty():
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	f.get_var()
	var data = f.get_var() if f.get_position() < f.get_length() else null
	if not data is Dictionary or not _known(data):
		return false
	put(game, data)
	return true


## Puts a grabbed run back.
static func put(game: Object, data: Dictionary) -> void:
	game._well_live = false   # the gold coming back is not a gold gain
	for n in names(game):
		if not data.has(n) or n == "_well_live":
			continue
		var now = game.get(n)
		if now is RandomNumberGenerator:
			now.seed = data[n].seed
			now.state = data[n].state
		elif now is Array:
			now.assign(unpack(data[n]))
		else:
			game.set(n, unpack(data[n]))
	game._well_live = true


## Every relic and potion in the save still exists in the game.
static func _known(data: Dictionary) -> bool:
	for id in data.get("relics", []):
		if Cfg.relic(id).is_empty():
			return false
	for b in data.get("bench", []):
		if b is Dictionary and b.get("@", "") == "potion" and Cfg.potion(b.id).is_empty():
			return false
	return data.get("shelf", []).size() > 0
