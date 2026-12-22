extends Node
## Endless ambient music from layers that loop at different lengths.
## Autoload as "Music". Menu: Music.start("menu"). Game: Music.start("stage").
## Switching: Music.start("stage", 3.0) fades the old mode out and the new one in.
## Big sound effects can call Music.duck() to pull the music down for a moment.
## Each player has ONE volume fade at a time (_fade), so the slow wander never undoes a dropout.

const DIR := "res://audio/music/"
const BUS := "Music"           # falls back to Master if no bus has this name

# wander = random volume range (db). dropout = fades out now and then.
# grid = bar-aligned layers: they all start at the same random whole-bar offset.
const MODES := {
	"menu": {
		"layers": {
			"menu_pad": {"wander": [-4.0, 0.0],  "dropout": false, "grid": true},
			"rain":     {"wander": [-9.0, -3.0], "dropout": false, "grid": false},
			"vinyl":    {"wander": [-9.0, -3.0], "dropout": false, "grid": false},
		},
		"ghost_gap": [5.0, 14.0], "ghost_db": [-12.0, -5.0],
	},
	"stage": {
		# quieter and duller than the menu: leaves room for sound effects
		"layers": {
			"pad_sub": {"wander": [-7.0, -3.0],  "dropout": false, "grid": true},
			"drums":   {"wander": [-14.0, -6.0], "dropout": true,  "grid": true},
			"hats":    {"wander": [-18.0, -10.0], "dropout": true, "grid": true},
			"rain":    {"wander": [-14.0, -8.0], "dropout": false, "grid": false},
			"vinyl":   {"wander": [-12.0, -7.0], "dropout": false, "grid": false},
		},
		"ghost_gap": [14.0, 40.0], "ghost_db": [-20.0, -12.0],
	},
}
const BAR := 60.0 / 136.0 * 4.0   # one bar in seconds (136 bpm, 4/4)
const GHOSTS := ["ghost_c4", "ghost_eb4", "ghost_g4", "ghost_c5", "ghost_eb5", "ghost_g5"]

var _mode := ""
var _session := 0              # increases on every start/stop so old loops end
var _players := {}
var _ghost_streams := []
var _rng := RandomNumberGenerator.new()
var _duck_tween: Tween

func _ready() -> void:
	_rng.randomize()
	for g in GHOSTS:
		_ghost_streams.append(load(DIR + g + ".ogg"))

func _bus() -> String:
	return BUS if AudioServer.get_bus_index(BUS) != -1 else "Master"

func start(mode: String = "stage", fade: float = 3.0) -> void:
	if mode == _mode:
		return
	_fade_out_current(fade)
	_mode = mode
	_session += 1
	var sid := _session
	var cfg: Dictionary = MODES[mode]
	_players = {}
	# one random whole-bar offset shared by the beat layers, so every start sounds different
	# but their bars still line up with each other
	var bar_offset := float(_rng.randi_range(0, 31)) * BAR
	for name in cfg["layers"]:
		var s: AudioStreamOggVorbis = load(DIR + name + ".ogg")
		s.loop = true
		var p := AudioStreamPlayer.new()
		p.stream = s
		p.bus = _bus()
		p.volume_db = -60.0
		add_child(p)
		_players[name] = p
	# started under the audio lock, so all layers begin in the same mix and stay in time
	AudioServer.lock()
	for name in _players:
		var p: AudioStreamPlayer = _players[name]
		var layer: Dictionary = cfg["layers"][name]
		var len := p.stream.get_length()
		p.play(fmod(bar_offset, len) if layer["grid"] else _rng.randf() * len)
	AudioServer.unlock()
	for name in _players:
		var p: AudioStreamPlayer = _players[name]
		var layer: Dictionary = cfg["layers"][name]
		var r: Array = layer["wander"]
		_fade(p, _rng.randf_range(r[0], r[1]), fade)
		_wander(name, p, r, sid)
		if layer["dropout"]:
			_dropout(p, r, sid)
	_ghost_loop(cfg, sid)

func stop(fade: float = 2.0) -> void:
	_fade_out_current(fade)
	_mode = ""
	_session += 1

func _fade_out_current(fade: float) -> void:
	for name in _players:
		var p: AudioStreamPlayer = _players[name]
		_fade(p, -60.0, fade).tween_callback(p.queue_free)
	_players = {}

## Call from loud or important sound effects.
func duck(db: float = -4.0, hold: float = 0.25, back: float = 0.7) -> void:
	var idx := AudioServer.get_bus_index(_bus())
	if _duck_tween and _duck_tween.is_valid():
		_duck_tween.kill()
	_duck_tween = create_tween()
	_duck_tween.tween_method(func(v): AudioServer.set_bus_volume_db(idx, v), AudioServer.get_bus_volume_db(idx), db, 0.05)
	_duck_tween.tween_interval(hold)
	_duck_tween.tween_method(func(v): AudioServer.set_bus_volume_db(idx, v), db, 0.0, back)

## Fades a player to `db`, replacing the fade it was on.
func _fade(p: AudioStreamPlayer, db: float, time: float) -> Tween:
	if p.has_meta("fade"):
		(p.get_meta("fade") as Tween).kill()
	var t := create_tween()
	t.tween_property(p, "volume_db", db, time)
	p.set_meta("fade", t)
	return t

func _alive(sid: int) -> bool:
	return sid == _session

func _wander(name: String, p: AudioStreamPlayer, r: Array, sid: int) -> void:
	while _alive(sid):
		await get_tree().create_timer(_rng.randf_range(6.0, 14.0)).timeout
		if not _alive(sid):
			return
		if not p.has_meta("out"):        # not during a dropout
			_fade(p, _rng.randf_range(r[0], r[1]), 8.0)

func _dropout(p: AudioStreamPlayer, r: Array, sid: int) -> void:
	while _alive(sid):
		await get_tree().create_timer(_rng.randf_range(25.0, 60.0)).timeout
		if not _alive(sid):
			return
		p.set_meta("out", true)
		_fade(p, -60.0, 3.0)
		await get_tree().create_timer(_rng.randf_range(15.0, 45.0)).timeout
		if not _alive(sid):
			return
		p.remove_meta("out")
		_fade(p, _rng.randf_range(r[0], r[1]), 4.0)

func _ghost_loop(cfg: Dictionary, sid: int) -> void:
	var gap: Array = cfg["ghost_gap"]
	var gdb: Array = cfg["ghost_db"]
	while _alive(sid):
		await get_tree().create_timer(_rng.randf_range(gap[0], gap[1])).timeout
		if not _alive(sid):
			return
		var p := AudioStreamPlayer.new()
		p.stream = _ghost_streams[_rng.randi() % _ghost_streams.size()]
		p.bus = _bus()
		p.volume_db = _rng.randf_range(gdb[0], gdb[1])
		add_child(p)
		p.finished.connect(p.queue_free)
		p.play()
