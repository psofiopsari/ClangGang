class_name Hall
extends RefCounted
## The two halls (trophies only: no gold, no power). Saved between sessions.
## FLUKES: straight forges rarer than Cfg.HALL_ODDS, saved when the player chooses.
## ALBUM: fixed named totems from data/album.json, filled by a straight forge that
## matches one exactly. Unlocks are cosmetic.

# Files of the profile playing now (Profiles.path).
const FLUKES_PATH := "forge_hall.json"
const ALBUM_PATH := "forge_album.json"
const KIDS_PATH := "forge_kids.json"     # the lost kids found: "1".."3" -> the day
const ALBUM_DATA := "res://data/album.json"
static var enabled := true     # tests turn this off so they never touch your saves
static var _data := {}
static var _found := {}        # id -> {date, parts}; older saves: id -> date
static var _flukes: Array = []
static var _kids := {}
static var _loaded := false

const SHAPES := {"circle": 0, "square": 1, "triangle": 2, "star": 3, "wild": 4}
const COLORS := {"red": 0, "blue": 1, "green": 2, "yellow": 3, "rainbow": 4}
const RARITIES := {"common": 0, "uncommon": 1, "rare": 2, "epic": 3, "legendary": 4, "mythic": 5}


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	_data = JSON.parse_string(FileAccess.get_file_as_string(ALBUM_DATA))
	if not enabled:
		return
	if FileAccess.file_exists(Profiles.path(ALBUM_PATH)):
		var a = JSON.parse_string(FileAccess.get_file_as_string(Profiles.path(ALBUM_PATH)))
		if a is Dictionary:
			_found = a
	if FileAccess.file_exists(Profiles.path(KIDS_PATH)):
		var k = JSON.parse_string(FileAccess.get_file_as_string(Profiles.path(KIDS_PATH)))
		if k is Dictionary:
			_kids = k
	if FileAccess.file_exists(Profiles.path(FLUKES_PATH)):
		var f = JSON.parse_string(FileAccess.get_file_as_string(Profiles.path(FLUKES_PATH)))
		if f is Array:
			_flukes = f


## Tests: forget everything in memory (files are not touched while disabled).
static func reset() -> void:
	_found = {}
	_flukes = []
	_kids = {}
	_loaded = false
	_load()


# --- The album -------------------------------------------------------------

static func combos() -> Array:
	_load()
	return _data.combos


static func unlocks() -> Array:
	_load()
	return _data.unlocks


## How many of today's combos are found (finds of combos no longer in the album don't count).
static func found_count() -> int:
	return combos().filter(func(c: Dictionary) -> bool: return is_found(c.id)).size()


## The empty boxes after the combos.
static func blanks() -> int:
	_load()
	return int(_data.get("blank", 0))


static func is_found(id: String) -> bool:
	_load()
	return _found.has(id)


## The day a combo was found ("2026-12-24").
static func found_date(id: String) -> String:
	var f: Variant = _found.get(id, "")
	return f.date if f is Dictionary else str(f)


## The totem that filled a combo. Older saves kept only the day: then a saved trophy that
## fits, else the plainest totem that would.
static func found_totem(combo: Dictionary) -> Array:
	_load()
	var f: Variant = _found.get(combo.id)
	if f is Dictionary:
		return f.parts.map(func(d: Dictionary) -> Part: return part_from_dict(d))
	for t: Dictionary in _flukes:
		var w: Array = t.parts.map(func(d: Dictionary) -> Part: return part_from_dict(d))
		if combo_fits(w, combo):
			return w
	return combo.parts.map(func(s: Dictionary) -> Part:
		return Part.make(int(SHAPES.get(s.get("shape", "any"), 0)), int(COLORS.get(s.get("color", "any"), 0)), RARITIES[s.get("rarity", s.get("min", "common"))]))


static func unlocked(id: String) -> bool:
	for u: Dictionary in unlocks():
		if u.id == id:
			var at := int(u.at)
			return found_count() >= (combos().size() if at < 0 else at)
	return false


## Does a part fit one album spec? Exact: the wild shape only fits "wild", rainbow only
## "rainbow"; single parts only unless the spec says double.
static func part_fits(p: Part, spec: Dictionary) -> bool:
	if p == null or p.lost > 0:
		return false
	if p.is_double() != bool(spec.get("double", false)):
		return false
	var s: String = spec.get("shape", "any")
	if s != "any" and p.shape != SHAPES[s]:
		return false
	var c: String = spec.get("color", "any")
	if c != "any" and p.color != COLORS[c]:
		return false
	if spec.has("rarity"):
		return p.rarity == RARITIES[spec.rarity]
	return p.rarity >= RARITIES[spec.get("min", "common")]


static func combo_fits(w: Array, combo: Dictionary) -> bool:
	if w.size() != 3:
		return false
	for i in 3:
		if not part_fits(w[i], combo.parts[i]):
			return false
	return true


## The album entries this totem fills now (not found before). Saves them.
static func fill(w: Array) -> Array:
	_load()
	var out: Array = []
	for c: Dictionary in combos():
		if not _found.has(c.id) and combo_fits(w, c):
			_found[c.id] = {"date": Time.get_date_string_from_system(), "parts": w.map(func(p: Part) -> Dictionary: return part_to_dict(p))}
			out.append(c)
	if not out.is_empty():
		_save(ALBUM_PATH, _found)
	return out


## The chance a forge rolls this combo exactly, with the given chances.
static func combo_odds(combo: Dictionary, m: Dictionary) -> float:
	var x := 1.0
	for spec: Dictionary in combo.parts:
		var sh := 1.0 if spec.get("shape", "any") == "any" else float(m.shape[SHAPES[spec.shape]])
		var co := 1.0 if spec.get("color", "any") == "any" else float(m.color[COLORS[spec.color]])
		var ra := 0.0
		if spec.has("rarity"):
			ra = float(m.rarity[RARITIES[spec.rarity]])
		else:
			for r in range(RARITIES[spec.get("min", "common")], 6):
				ra += float(m.rarity[r])
		x *= sh * co * ra * (m.double if spec.get("double", false) else 1.0 - m.double)
	return x


## A combo as short points: "3 epic parts", or one line per part ("Top: red circle").
static func points(combo: Dictionary) -> Array[String]:
	var ps: Array = combo.parts
	if ps[0] == ps[1] and ps[1] == ps[2]:
		return ["3 %ss" % spec_words(ps[0])]
	var out: Array[String] = []
	for i in 3:
		out.append("%s: %s" % [["Top", "Middle", "Bottom"][i], spec_words(ps[i])])
	return out


## One part in words: "mythic red circle", "yellow wild shape", "any common part".
static func spec_words(s: Dictionary) -> String:
	var w: Array[String] = []
	if s.has("rarity"):
		w.append(s.rarity)
	elif s.has("min"):
		w.append("%s or better" % s.min)
	if s.get("color", "any") != "any":
		w.append(s.color)
	var sh: String = s.get("shape", "any")
	w.append("part" if sh == "any" else ("wild shape" if sh == "wild" else sh))
	return " ".join(w)


# --- The lost kids -----------------------------------------------------------

## Kid `k` (1-3) turned up: remembered for good, with the day of the first time.
static func find_kid(k: int) -> void:
	_load()
	if not _kids.has(str(k)):
		_kids[str(k)] = Time.get_date_string_from_system()
		_save(KIDS_PATH, _kids)


## The day kid `k` was first found, "" = still lost.
static func kid_date(k: int) -> String:
	_load()
	return _kids.get(str(k), "")


# --- Flukes ----------------------------------------------------------------

static func flukes() -> Array:
	_load()
	return _flukes


static func part_to_dict(p: Part) -> Dictionary:
	return {"shape": p.shape, "color": p.color, "rarity": p.rarity, "shape2": p.shape2, "color2": p.color2}


static func part_from_dict(d: Dictionary) -> Part:
	return Part.make(int(d.shape), int(d.color), int(d.rarity), int(d.shape2), int(d.color2))


## Save a fluke: the totem, its odds and the date. Rarest first.
static func save_fluke(w: Array, odds: float, run_seed: int) -> void:
	_load()
	_flukes.append({"parts": w.map(func(p: Part) -> Dictionary: return part_to_dict(p)),
		"odds": odds, "date": Time.get_date_string_from_system(), "seed": run_seed})
	_flukes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.odds) < float(b.odds))
	_save(FLUKES_PATH, _flukes)


static func _save(path: String, v: Variant) -> void:
	if not enabled:
		return
	Profiles.write(Profiles.path(path), v)
