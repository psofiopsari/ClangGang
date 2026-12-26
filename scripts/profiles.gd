class_name Profiles
extends RefCounted
## Three named profiles (user, 2026-12-24). Each keeps its own trophies, album, lost kids, finished
## runs and the run in progress in user://profiles/<n>/. Sound, screen and roll settings are shared
## (user://settings.cfg). Nothing here runs in tests, tools or robots until begin() is called.

const COUNT := 3
const NAME_MAX := 12
const RUN := "run.dat"
const SEEN := "seen.json"         # what this profile has been shown once
const OLD_FILES := ["forge_hall.json", "forge_album.json", "forge_kids.json", "forge_runs.json"]

static var root := "user://"        # tests use a folder of their own
static var current := 0             # 1-3; 0 = none (tests and tools)
static var _names := {}             # "1".."3" -> name


static func dir(i: int) -> String:
	return "%sprofiles/%d/" % [root, i]


## Where the profile playing now keeps the file `name`.
static func path(name: String) -> String:
	return (dir(current) if current > 0 else root) + name


## The start screen calls this: opens the last profile. The first time, the saves from before
## there were profiles are copied into profile 1 (the old files stay as they are).
static func begin() -> void:
	if current > 0:
		return
	var last := 1
	var d = _read(root + "profiles.json")
	if d is Dictionary:
		last = clampi(int(d.get("last", 1)), 1, COUNT)
		_names = d.get("names", {})
	else:
		for f: String in OLD_FILES:
			if FileAccess.file_exists(root + f) and not FileAccess.file_exists(dir(1) + f):
				DirAccess.make_dir_recursive_absolute(dir(1))
				DirAccess.copy_absolute(root + f, dir(1) + f)
	select(last)


## Switches to profile `i`: the run of the one before is saved, this one's is loaded.
static func select(i: int) -> void:
	_game().stop_saving()
	current = clampi(i, 1, COUNT)
	DirAccess.make_dir_recursive_absolute(dir(current))
	_save_index()
	Hall.reset()
	Found.reset()
	Unlocks.reset()
	_game().start_saving()


## The Game autoload (looked up, so scripts started without autoloads can use Hall).
static func _game() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("Game")


static func _files(i: int) -> PackedStringArray:
	return DirAccess.get_files_at(dir(i)) if DirAccess.dir_exists_absolute(dir(i)) else PackedStringArray()


static func name_of(i: int) -> String:
	return _names.get(str(i), "")


static func rename(i: int, to: String) -> void:
	_names[str(i)] = to.strip_edges().left(NAME_MAX).strip_edges()
	_save_index()


## Has a name, or saves from before there were names.
static func exists(i: int) -> bool:
	return name_of(i) != "" or not _files(i).is_empty()


## Erases profile `i` for good.
static func erase(i: int) -> void:
	if i == current:
		_game().stop_saving()
	for f in _files(i):
		DirAccess.remove_absolute(dir(i) + f)
	_names.erase(str(i))
	_save_index()
	if i == current:
		Hall.reset()
		Found.reset()
		Unlocks.reset()
		_game().start_saving()


## True once per profile: the first time it plays, for the Help window (user, 2026-12-24).
## Not for a profile that has played already, and never in tests and tools.
static func first_day() -> bool:
	if current == 0 or FileAccess.file_exists(path(SEEN)):
		return false
	var played: bool = _game().forges > 0
	for f in _files(current):
		played = played or not (f.begins_with(RUN) or f == Unlocks.FILE)
	write(path(SEEN), {"help": true})
	return not played


## What the profile screen shows: {name, found, wins, stage, forges (0 = no run), rarest}.
static func summary(i: int) -> Dictionary:
	var out := {"name": name_of(i), "found": 0, "wins": 0, "stage": 0, "forges": 0, "rarest": []}
	var album = _read(dir(i) + "forge_album.json")
	if album is Dictionary:
		for c: Dictionary in Hall.combos():
			if album.has(c.id):
				out.found += 1
	var runs = _read(dir(i) + "forge_runs.json")
	if runs is Array:
		out.wins = runs.size()
	var hall = _read(dir(i) + "forge_hall.json")
	if hall is Array and not hall.is_empty():
		out.rarest = hall[0].parts
	var head := RunSave.header(dir(i) + RUN)
	out.stage = int(head.get("stage", 0))
	out.forges = int(head.get("forges", 0))
	return out


static func _save_index() -> void:
	write(root + "profiles.json", {"last": current, "names": _names})


static func _read(p: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(p)) if FileAccess.file_exists(p) else null


## Writes `v` as JSON beside the file first, so a crash never leaves half a save.
static func write(p: String, v: Variant) -> void:
	var f := FileAccess.open(p + ".tmp", FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(v, "\t"))
	f.close()
	DirAccess.rename_absolute(p + ".tmp", p)
