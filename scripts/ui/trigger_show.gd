class_name TriggerShow
extends Node
## Relics act one after another (user, 2026-12-31). The rules work everything out at once; this
## shows it in order: the parts land as they were really rolled, then each relic that did something
## pops (`played`) and only then its change appears. It queues Game.relic_fired while Game.rolling
## and hands the screen what the anvil, bench, strikes and gold looked like at that point. Playing on
## (a strike, a new forge, a drag) skips what is left. Main makes one; with none, or with the
## animations off, everything shows at once.

signal played(id: StringName, where: String, text: String)

const STEP := 0.42        # seconds after a relic that changed something you see
const QUICK := 0.2        # after one that only counted something
static var live: TriggerShow = null

var _steps: Array = []    # {"fired": [[id, where, text], ...], "snap": what it looked like after}
var _base := {}           # the parts as they landed
var _joined: Array = []   # On gold relics: shown together with the relic whose gold set them off
var _shown := {}          # what the screen shows now ({} = the real thing)
var _wait := 0.0
var _real: Array = []     # the parts it is showing: if the anvil or bench changes, it is over


func _enter_tree() -> void:
	live = self
	Game.roll_began.connect(_begin)
	Game.landed.connect(func() -> void: _base = _snap())
	Game.relic_fired.connect(_on_fired)
	Game.forged.connect(func(_w: Array) -> void: _start(PartTile.arrive_time(2)))
	Game.struck.connect(func(_p: int) -> void: _start(PartTile.arrive_time(0)))
	Game.part_bought.connect(func(_b: int) -> void: _start(0.35))


func _exit_tree() -> void:
	if live == self:
		live = null


# --- What the screen shows -------------------------------------------------

static func _now() -> Dictionary:
	return live._shown if live != null else {}


static func anvil_part(i: int) -> Part:
	var a: Array = _now().get("anvil", Game.anvil)
	return a[i] if i < a.size() else null


static func bench_at(i: int) -> Variant:
	var b: Array = _now().get("bench", Game.bench)
	return b[i] if i < b.size() else null


static func charges() -> int:
	return _now().get("charges", Game.charges)


static func strikes_given() -> int:
	return _now().get("given", Game.strikes_given)


static func gold() -> int:
	return _now().get("gold", Game.gold)


# --- Queueing ----------------------------------------------------------------

func _begin() -> void:
	finish()
	_steps = []
	_base = {}
	_joined = []


func _on_fired(id: StringName, where: String, text: String) -> void:
	if not Game.rolling:
		played.emit(id, where, text)
		return
	var fired := [id, where, text]
	if Cfg.relic(id).get("trigger", &"") == &"gold":
		_joined.append(fired)
		return
	_steps.append({"fired": [fired] + _joined, "snap": {} if _base.is_empty() else _snap()})
	_joined = []


func _start(delay: float) -> void:
	if not _joined.is_empty() and not _steps.is_empty():
		_steps[-1].fired.append_array(_joined)
	_joined = []
	if _steps.is_empty():
		_shown = {}
		return
	Settings.load_once()
	_shown = _base
	_real = Game.anvil + Game.bench
	_wait = delay
	if Settings.speed == 0 or _base.is_empty():
		while not _steps.is_empty():
			_next()


func _process(delta: float) -> void:
	if _steps.is_empty() and _shown.is_empty():
		return
	if _real != Game.anvil + Game.bench:
		finish()   # the player moved on
		return
	_wait -= delta * maxf(1.0, Settings.rate())
	if _wait > 0.0:
		return
	if _steps.is_empty():
		_shown = {}
	else:
		_next()


func _next() -> void:
	var s: Dictionary = _steps.pop_front()
	var before := _shown
	var after: Dictionary = s.snap if not (s.snap as Dictionary).is_empty() else _base
	_shown = after
	var seen := false
	for f: Array in s.fired:
		seen = seen or f[2] != ""
	if not before.is_empty():
		for role: String in ["anvil", "bench"]:
			for i in mini(before[role].size(), after[role].size()):
				if _look(before[role][i]) != _look(after[role][i]):
					seen = true
					get_tree().call_group(&"part_tiles", "bump", role, i)
	_wait = STEP if seen else QUICK
	if _steps.is_empty():
		_shown = {}   # the last one: the real thing from here on
	for f: Array in s.fired:
		played.emit(f[0], f[1], f[2])


## Stop: show things as they are. The relics still to come only flash.
func finish() -> void:
	var left := _steps
	_steps = []
	_shown = {}
	for s: Dictionary in left:
		for f: Array in s.fired:
			played.emit(f[0], "", "")


# --- Snapshots ---------------------------------------------------------------

static func _snap() -> Dictionary:
	return {"anvil": Game.anvil.map(_same), "bench": Game.bench.map(_same), "charges": Game.charges,
		"given": Game.strikes_given, "gold": Game.gold}


static func _same(x: Variant) -> Variant:
	if not x is Part:
		return x
	var p: Part = (x as Part).copy()
	for mark in ["gilded", "mirrored", "floored", "yolk", "twice"]:
		p.set(mark, x.get(mark))
	return p


static func _look(x: Variant) -> String:
	return (x as Part).title() if x is Part else ("potion" if x != null else "")
