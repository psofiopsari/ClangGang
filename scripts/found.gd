class_name Found
extends RefCounted
## Lost and Found (user, 2026-12-26): the relics and potions this profile has had, each with the
## day it was first found. Saved per profile, like the album. Tests, tools and robots never write
## (no profile is open, or Hall.enabled is off).

const FILE := "forge_found.json"
static var paused := false          # the debug panel's gifts don't count
static var _found := {}             # "relic:apple" / "potion:soap" -> date
static var _loaded := false


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	_found = {}
	if Profiles.current == 0 or not FileAccess.file_exists(Profiles.path(FILE)):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(Profiles.path(FILE)))
	if d is Dictionary:
		_found = d


## Another profile (or a test): read again when needed.
static func reset() -> void:
	_loaded = false


static func has(kind: String, id: StringName) -> bool:
	_load()
	return _found.has("%s:%s" % [kind, id])


## `kind` is "relic" or "potion".
static func add(kind: String, id: StringName) -> void:
	if paused or has(kind, id):
		return
	_found["%s:%s" % [kind, id]] = Time.get_date_string_from_system()
	if Profiles.current > 0 and Hall.enabled:
		Profiles.write(Profiles.path(FILE), _found)


## The first time a profile meets this page: the run in progress and its won runs count.
static func first_look(relics: Array, bench: Array, runs: Array) -> void:
	if Profiles.current == 0 or FileAccess.file_exists(Profiles.path(FILE)):
		return
	for r: Dictionary in runs:
		for id in r.get("relics", []):
			add("relic", StringName(id))
	for id in relics:
		add("relic", id)
	for b in bench:
		if b is Potion:
			add("potion", b.id)


## How many of these entries (Cfg.RELICS or Cfg.POTIONS rows) are found.
static func count(kind: String, rows: Array) -> int:
	return rows.filter(func(r: Dictionary) -> bool: return has(kind, r.id)).size()
