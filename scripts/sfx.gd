extends Node
## Audio manager (autoload Sfx). Every sound is synthesised in code at startup:
## short blips, chimes and noise, no audio files. One function per sound,
## a master volume, M mutes. A pool of players caps how many play at once.

const RATE := 22050
const VOICES := 10          # sounds playing at once
const PER_SOUND := 3        # copies of one sound at once

var master_db := -6.0:
	set(v):
		master_db = v
		_apply_volume()
var muted := false

var _clips: Dictionary = {}     # name -> AudioStreamWAV
var _volume: Dictionary = {}    # name -> dB
var _players: Array[AudioStreamPlayer] = []
var _playing: Dictionary = {}   # player -> name


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)
	_build()
	_apply_volume()
	Settings.load_once()   # the saved volumes, before anything plays


func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_M:
		muted = not muted
		_apply_volume()


func _apply_volume() -> void:
	AudioServer.set_bus_volume_db(0, master_db)
	AudioServer.set_bus_mute(0, muted)


# --- One function per sound ----------------------------------------------

## Hammer on the anvil: one of several cling-clang strikes, never the same one twice
## in a row, with a small random pitch, over a soft low thud.
func forge() -> void:
	# The forge hammer already rang its clang this moment: only the thud under it.
	if Time.get_ticks_msec() / 1000.0 - _hammer_at < 0.1:
		play(&"forge", randf_range(0.9, 1.1))
		if Hall.unlocked("forge_chime"):
			play(&"forge_chime", randf_range(0.97, 1.04))
		return
	var i := randi() % CLANGS
	if i == _last_clang:
		i = (i + 1) % CLANGS
	_last_clang = i
	play(StringName("clang_%d" % i), randf_range(0.94, 1.07))
	play(&"forge", randf_range(0.9, 1.1))
	if Hall.unlocked("forge_chime"):     # album unlock: the Chiming forge
		play(&"forge_chime", randf_range(0.97, 1.04))

const CLANGS := 5
var _last_clang := -1
var _hammer_at := -99.0

## The Forge button's hammer landing: a bright metal cling with anvil-like overtones
## over a low thump, its pitch a little different every time.
func hammer() -> void:
	_hammer_at = Time.get_ticks_msec() / 1000.0
	play(&"hammer", randf_range(0.94, 1.06))

## The pink hammer's landing (user, 2026-12-30: softer): a round, wooden bonk, no metal ring.
func soft_hammer() -> void:
	_hammer_at = Time.get_ticks_msec() / 1000.0
	play(&"soft_hammer", randf_range(0.94, 1.06))

func strike() -> void: play(&"strike", randf_range(0.9, 1.2))
func sell() -> void: play(&"sell", randf_range(0.97, 1.05))
func gold_pop() -> void: play(&"gold_pop", randf_range(0.95, 1.08))
func place() -> void: play(&"place")
func slot_fits() -> void: play(&"slot_fits")
func bench_save() -> void: play(&"bench_save")
func bench_swap() -> void: play(&"bench_swap")
func shop_open() -> void: play(&"shop_open")
func shop_close() -> void: play(&"shop_close")
func buy() -> void: play(&"buy")
func denied() -> void: play(&"denied")
func charge_ready() -> void: play(&"charge_ready")
func relic_gain() -> void: play(&"relic_gain")
func win() -> void: play(&"win")

# Handoff 2 sounds. Repeating ones vary in pitch and stay quiet.
func bench_move() -> void: play(&"bench_move", randf_range(0.92, 1.1))
func bin_recycle() -> void: play(&"bin_recycle", randf_range(0.95, 1.06))
func relic_flash() -> void: play(&"relic_flash", randf_range(0.93, 1.1), 0.06)
func relic_laser() -> void: play(&"relic_laser", randf_range(0.94, 1.08), 0.05)
func relic_active_ready() -> void: play(&"relic_active_ready")
func relic_active_use() -> void: play(&"relic_active_use")
func potion_use() -> void: play(&"relic_active_use", randf_range(0.95, 1.05))
func album_found() -> void: play(&"album_found")
func stage_clear() -> void: play(&"stage_clear")
func stage_start() -> void: play(&"stage_start")
func forge_limit_warning() -> void: play(&"forge_limit_warning")
## The fluke fanfare grows with the odds: 1 a short flourish, 2 with a second rising
## phrase and crackling fireworks, 3 the full fanfare with a low boom.
func hall_fireworks(tier: int) -> void:
	play(&"hall_fanfare_1")
	if tier >= 2:
		play(&"hall_fanfare_2")
		play(&"fireworks")
	if tier >= 3:
		play(&"hall_fanfare_3")
		play(&"mythic_boom", 1.2)


## The roll's sound by its best rarity; a rainbow, star or double adds a sparkle.
func forge_roll(best_rarity: int, special: bool) -> void:
	match best_rarity:
		Cfg.Rarity.UNCOMMON: play(&"chime_uncommon", randf_range(0.97, 1.03))
		Cfg.Rarity.RARE: play(&"chime_rare")
		Cfg.Rarity.EPIC: play(&"chime_epic")
		Cfg.Rarity.LEGENDARY:
			play(&"legendary_strike")
			play(&"chime_legendary")
		Cfg.Rarity.MYTHIC:
			play(&"mythic_boom")
			play(&"legendary_strike", 0.72)
			play(&"chime_legendary", 0.79)
	if special:
		play(&"sparkle")


var _last_play: Dictionary = {}   # name -> time (s), for sounds with a minimum gap


func play(name: StringName, pitch := 1.0, min_gap := 0.0) -> void:
	if not _clips.has(name):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if min_gap > 0.0 and now - float(_last_play.get(name, -99.0)) < min_gap:
		return
	_last_play[name] = now
	var same := 0
	var free: AudioStreamPlayer = null
	var oldest: AudioStreamPlayer = null
	for p in _players:
		if p.playing:
			if _playing.get(p) == name:
				same += 1
				if oldest == null:
					oldest = p
		elif free == null:
			free = p
	if same >= PER_SOUND:
		free = oldest
	if free == null:
		return
	free.stream = _clips[name]
	free.volume_db = _volume[name]
	free.pitch_scale = pitch
	_playing[free] = name
	free.play()


# --- Synthesis -----------------------------------------------------------

func _build() -> void:
	# The hammer on the Forge button: inharmonic partials (an anvil), a bright tick, a thump.
	_add(&"hammer", -10.0, 0.95, func(t: float) -> float:
		var base := 1180.0
		var v := 0.0
		for p in [[1.0, 1.0, 0.9], [2.76, 0.5, 0.55], [5.4, 0.32, 0.3], [8.93, 0.18, 0.18], [0.5, 0.35, 0.25]]:
			if t < p[2]:
				var att := minf(t / 0.002, 1.0)
				v += sin(TAU * base * p[0] * t) * p[1] * att * pow(0.0005 / p[1], t / p[2])
		if t < 0.05:
			var n := _noise() - _noise()
			v += n * 0.35 * pow(1.0 - t / 0.05, 4.0)
		if t < 0.12:
			var f := 140.0 * pow(55.0 / 140.0, minf(t / 0.09, 1.0))
			var ph := fposmod(f * t, 1.0)
			v += (4.0 * absf(ph - 0.5) - 1.0) * 0.5 * pow(0.002, t / 0.12)
		return v * 0.32)
	# The pink hammer: a rubber mallet on wood. One warm note that drops a little, a short overtone,
	# a soft low thump; a slow start so nothing clicks.
	_add(&"soft_hammer", -12.0, 0.45, func(t: float) -> float:
		var att := minf(t / 0.006, 1.0)
		var note := sin(TAU * (392.0 * t + 1.6 * (1.0 - exp(-t / 0.03)))) * exp(-t / 0.085)
		var over := sin(TAU * 1176.0 * t) * exp(-t / 0.025) * 0.18
		var thump := sin(TAU * (75.0 * t + 1.2 * (1.0 - exp(-t / 0.03)))) * exp(-t / 0.07) * 0.7
		return (note + over + thump) * att * 0.45)
	# notes: [start s, freq Hz, length s, wave, volume, freq at end (glide)]
	_add(&"forge", -16.0, 0.22, func(t: float) -> float:
		var f := 95.0 * (1.0 - 0.45 * minf(t / 0.12, 1.0))
		return sin(TAU * f * t) * _env(t, 0.003, 0.16) * 0.9 + _noise() * _env(t, 0.001, 0.03) * 0.3)
	# Hammer strikes. [pitch, ring time, light first tap ("cling") or not, tap pitch]
	var clangs := [
		[880.0, 0.35, true, 1.5],    # cling-CLANG
		[1040.0, 0.28, false, 0.0],  # bright single clang
		[760.0, 0.45, true, 1.33],   # cling-CLANG, lower and longer
		[1180.0, 0.22, false, 0.0],  # short high clink
		[960.0, 0.32, true, 0.8],    # clang-cling (the tap lower)
	]
	for i in clangs.size():
		var c: Array = clangs[i]
		var clip_len: float = 0.12 + c[1] * 1.6
		_add(StringName("clang_%d" % i), -12.0, clip_len, func(t: float) -> float:
			var main_at := 0.085 if c[2] else 0.0
			var v := _metal(t, c[0], main_at, c[1], 1.0)
			if c[2]:
				v += _metal(t, c[0] * c[3], 0.0, c[1] * 0.35, 0.45)
			return v)
	# The mythic hit: a deep boom falling away under a dark rumble.
	_add(&"mythic_boom", -4.0, 2.2, func(t: float) -> float:
		var f := 70.0 * (1.0 - 0.5 * minf(t / 0.6, 1.0))
		var boom := sin(TAU * f * t) * _env(t, 0.005, 1.1)
		var rumble := _noise() * _env(t, 0.02, 1.6) * 0.18 * (0.6 + 0.4 * sin(TAU * 9.0 * t))
		return boom * 0.9 + rumble + _metal(t, 220.0, 0.0, 1.4, 0.5))
	# The legendary hit: a deep heavy clang, a bright answering one, a rising shimmer.
	_add(&"legendary_strike", -6.0, 1.6, func(t: float) -> float:
		var v := _metal(t, 330.0, 0.0, 0.9, 1.2) + _metal(t, 660.0, 0.12, 0.6, 0.6)
		var f := 900.0 + 2200.0 * minf(t / 0.8, 1.0)
		v += sin(TAU * f * t) * _env(t, 0.25, 0.5) * 0.12
		return v + sin(TAU * 55.0 * t) * _env(t, 0.004, 0.25) * 0.6)
	_add(&"strike", -14.0, 0.05, func(t: float) -> float:
		return _square(2200.0, t) * _env(t, 0.001, 0.03) * 0.5)
	_add(&"sell", -9.0, 0.35, func(t: float) -> float:
		return _bell(1320.0, t, 0.0) + _bell(1760.0, t, 0.06))
	_add(&"gold_pop", -16.0, 0.15, func(t: float) -> float:
		return sin(TAU * (700.0 + 900.0 * t) * t) * _env(t, 0.005, 0.1))
	_add(&"place", -7.0, 0.14, func(t: float) -> float:
		return _noise() * _env(t, 0.001, 0.02) * 0.6 + sin(TAU * 330.0 * t) * _env(t, 0.002, 0.09) \
			+ sin(TAU * 990.0 * t) * _env(t, 0.002, 0.05) * 0.3)
	_add(&"slot_fits", -14.0, 0.6, func(t: float) -> float:
		return _bell(1047.0, t, 0.0) * 0.7 + _bell(1568.0, t, 0.08) * 0.6)
	_add(&"bench_save", -11.0, 0.22, func(t: float) -> float:
		return _tone(660.0, t, 0.0, 0.08) + _tone(880.0, t, 0.07, 0.12))
	_add(&"bench_swap", -11.0, 0.25, func(t: float) -> float:
		var sweep := _noise() * _env(t, 0.04, 0.15) * 0.3
		return sweep + _tone(880.0, t, 0.0, 0.08) + _tone(660.0, t, 0.08, 0.12))
	_add(&"shop_open", -10.0, 0.5, func(t: float) -> float:
		return _tone(523.0, t, 0.0, 0.15) + _tone(659.0, t, 0.08, 0.15) + _tone(784.0, t, 0.16, 0.3))
	_add(&"shop_close", -12.0, 0.35, func(t: float) -> float:
		return _tone(784.0, t, 0.0, 0.12) + _tone(523.0, t, 0.09, 0.2))
	_add(&"buy", -9.0, 0.45, func(t: float) -> float:
		return _bell(1320.0, t, 0.0) * 0.8 + _bell(1976.0, t, 0.07) * 0.7)
	_add(&"denied", -9.0, 0.22, func(t: float) -> float:
		return (_square(110.0, t) * 0.5 + _square(116.0, t) * 0.4) * _env(t, 0.005, 0.18))
	_add(&"charge_ready", -15.0, 0.3, func(t: float) -> float:
		return _bell(1319.0, t, 0.0) * 0.8)
	_add(&"relic_gain", -9.0, 0.8, func(t: float) -> float:
		return _bell(523.0, t, 0.0) + _bell(659.0, t, 0.1) + _bell(784.0, t, 0.2) + _bell(1047.0, t, 0.3))
	_add(&"win", -7.0, 1.4, func(t: float) -> float:
		return _tone(523.0, t, 0.0, 0.14) + _tone(659.0, t, 0.14, 0.14) + _tone(784.0, t, 0.28, 0.14) \
			+ _tone(1047.0, t, 0.42, 0.5) + _tone(784.0, t, 0.42, 0.5) * 0.5 + _bell(2093.0, t, 0.42) * 0.4)
	# Rarity chimes: quiet to big.
	_add(&"chime_uncommon", -18.0, 0.35, func(t: float) -> float:
		return _bell(1175.0, t, 0.0))
	_add(&"chime_rare", -13.0, 0.5, func(t: float) -> float:
		return _bell(1397.0, t, 0.0) + _bell(2093.0, t, 0.06) * 0.7)
	_add(&"chime_epic", -10.0, 0.8, func(t: float) -> float:
		var f := 600.0 + 1000.0 * minf(t / 0.3, 1.0)
		return sin(TAU * f * t) * _env(t, 0.01, 0.35) * 0.4 + _bell(1568.0, t, 0.25) + _bell(2349.0, t, 0.32) * 0.6)
	_add(&"chime_legendary", -8.0, 1.3, func(t: float) -> float:
		var v := 0.0
		var notes := [523.0, 659.0, 784.0, 1047.0, 1319.0, 1568.0]
		for i in notes.size():
			v += _bell(notes[i], t, i * 0.07) * 0.6
		return v + _bell(2093.0, t, 0.45) * 0.8)
	# --- Handoff 2 sounds ---
	# A part sliding to or from the bench: a soft woody slide and a light tick.
	_add(&"bench_move", -15.0, 0.16, func(t: float) -> float:
		return _noise() * _env(t, 0.03, 0.08) * 0.35 + _tone(740.0, t, 0.06, 0.06) * 0.6)
	# Into the bin: a low drop, then a coin.
	_add(&"bin_recycle", -12.0, 0.4, func(t: float) -> float:
		var thud := sin(TAU * (160.0 - 80.0 * minf(t / 0.1, 1.0)) * t) * _env(t, 0.002, 0.08)
		return thud * 0.7 + _bell(1568.0, t, 0.09) * 0.6)
	# A relic acted: a tiny bright plink (quiet, it repeats).
	_add(&"relic_flash", -17.0, 0.22, func(t: float) -> float:
		return _bell(2349.0, t, 0.0) * 0.6 + _bell(3136.0, t, 0.03) * 0.3)
	# A relic shoots: a quick, soft falling zap.
	_add(&"relic_laser", -20.0, 0.12, func(t: float) -> float:
		var ph := TAU * (420.0 * t + 1500.0 / 32.0 * (1.0 - exp(-32.0 * t)))
		return (sin(ph) + 0.35 * sin(ph * 2.0)) * exp(-26.0 * t) * minf(1.0, t * 400.0))
	# An active relic is ready: two soft rising notes.
	_add(&"relic_active_ready", -12.0, 0.5, func(t: float) -> float:
		return _bell(880.0, t, 0.0) * 0.7 + _bell(1319.0, t, 0.12) * 0.7)
	# An active relic used: a magic swoosh into a chord.
	_add(&"relic_active_use", -9.0, 0.7, func(t: float) -> float:
		var f := 400.0 + 1600.0 * minf(t / 0.18, 1.0)
		var sweep := sin(TAU * f * t) * _env(t, 0.02, 0.15) * 0.35 + _noise() * _env(t, 0.05, 0.12) * 0.2
		return sweep + _bell(1047.0, t, 0.16) * 0.6 + _bell(1319.0, t, 0.16) * 0.5 + _bell(1568.0, t, 0.16) * 0.5)
	# An album entry: a sticker slap and a bright arpeggio.
	_add(&"album_found", -8.0, 1.1, func(t: float) -> float:
		var slap := _noise() * _env(t, 0.001, 0.03) * 0.6
		var v := 0.0
		var notes := [784.0, 988.0, 1175.0, 1568.0]
		for i in notes.size():
			v += _bell(notes[i], t, 0.05 + i * 0.09) * 0.6
		return slap + v)
	# Stage cleared: a short brass-like cadence.
	_add(&"stage_clear", -8.0, 1.0, func(t: float) -> float:
		return _tone(392.0, t, 0.0, 0.16) + _tone(523.0, t, 0.16, 0.16) + _tone(659.0, t, 0.32, 0.55) \
			+ _tone(523.0, t, 0.32, 0.55) * 0.5 + _metal(t, 660.0, 0.32, 0.5, 0.3))
	# Stage start: the forge roars up (a rising filtered rumble and one clang).
	_add(&"stage_start", -10.0, 0.9, func(t: float) -> float:
		var roar := _noise() * _env(t, 0.35, 0.4) * 0.3 * (0.5 + 0.5 * sin(TAU * 7.0 * t))
		var rise := sin(TAU * (80.0 + 90.0 * minf(t / 0.5, 1.0)) * t) * _env(t, 0.3, 0.4) * 0.5
		return roar + rise + _metal(t, 880.0, 0.5, 0.35, 0.6))
	# Few forges left: two low warning knocks.
	_add(&"forge_limit_warning", -9.0, 0.5, func(t: float) -> float:
		var a := (_square(196.0, t) * 0.4 + sin(TAU * 98.0 * t) * 0.5) * _env(t, 0.003, 0.12)
		var t2 := t - 0.2
		var b := 0.0 if t2 < 0.0 else (_square(185.0, t2) * 0.4 + sin(TAU * 92.0 * t2) * 0.5) * _env(t2, 0.003, 0.18)
		return a + b)
	# Fluke fanfares (stacked by tier) and fireworks crackle.
	_add(&"hall_fanfare_1", -8.0, 1.2, func(t: float) -> float:
		return _tone(523.0, t, 0.0, 0.12) + _tone(659.0, t, 0.12, 0.12) + _tone(784.0, t, 0.24, 0.12) \
			+ _tone(1047.0, t, 0.36, 0.6) + _bell(2093.0, t, 0.36) * 0.5)
	_add(&"hall_fanfare_2", -9.0, 1.9, func(t: float) -> float:
		return _tone(784.0, t, 0.9, 0.12) + _tone(988.0, t, 1.02, 0.12) + _tone(1175.0, t, 1.14, 0.12) \
			+ _tone(1568.0, t, 1.26, 0.55) + _tone(1175.0, t, 1.26, 0.55) * 0.5)
	_add(&"hall_fanfare_3", -8.0, 3.0, func(t: float) -> float:
		var v := _tone(523.0, t, 1.9, 0.9) + _tone(659.0, t, 1.9, 0.9) * 0.7 + _tone(784.0, t, 1.9, 0.9) * 0.7
		return v + _bell(2093.0, t, 1.9) * 0.6 + _bell(2637.0, t, 2.0) * 0.5 + _bell(3136.0, t, 2.1) * 0.4)
	_add(&"fireworks", -13.0, 2.4, func(t: float) -> float:
		var v := 0.0
		for k in 7:
			var at := 0.15 + k * 0.31
			if t >= at:
				v += _noise() * _env(t - at, 0.001, 0.05) * 0.8 + _noise() * _env(t - at - 0.06, 0.01, 0.25) * 0.15 * (1.0 if t - at > 0.06 else 0.0)
		return v)
	# Album unlock "Chiming forge": a high bell over every forge (quiet).
	_add(&"forge_chime", -17.0, 0.6, func(t: float) -> float:
		return _bell(1760.0, t, 0.02) * 0.7 + _bell(2637.0, t, 0.05) * 0.35)
	_add(&"sparkle", -15.0, 0.5, func(t: float) -> float:
		var v := 0.0
		for i in 6:
			v += _bell(3000.0 + 350.0 * i, t, i * 0.045) * 0.35
		return v)


func _add(name: StringName, db: float, length: float, fn: Callable) -> void:
	var n := int(length * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var peak := 0.0
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in n:
		var v: float = fn.call(float(i) / RATE)
		samples[i] = v
		peak = maxf(peak, absf(v))
	var scale := 0.9 / peak if peak > 0.9 else 1.0
	for i in n:
		# Short fade-out at the end so nothing clicks.
		var fade := clampf((n - i) / (RATE * 0.01), 0.0, 1.0)
		data.encode_s16(i * 2, int(clampf(samples[i] * scale * fade, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	_clips[name] = w
	_volume[name] = db


static func _env(t: float, attack: float, decay: float) -> float:
	if t < attack:
		return t / attack
	return exp(-(t - attack) / decay * 3.0)


static func _noise() -> float:
	return randf() * 2.0 - 1.0


static func _square(f: float, t: float) -> float:
	return 1.0 if fmod(t * f, 1.0) < 0.5 else -1.0


## A plain note starting at `at`, soft attack, gentle decay.
static func _tone(f: float, t: float, at: float, length: float) -> float:
	if t < at:
		return 0.0
	var u := t - at
	return (sin(TAU * f * u) * 0.7 + sin(TAU * f * 2.0 * u) * 0.15) * _env(u, 0.006, length) * 0.6


## Metal struck by a hammer: a hard click, then inharmonic partials (a free bar's ratios),
## the higher ones dying faster. `ring` is how long the main partial lasts.
static func _metal(t: float, f: float, at: float, ring: float, gain: float) -> float:
	if t < at:
		return 0.0
	var u := t - at
	var ratios := [1.0, 2.76, 5.40, 8.93]
	var amps := [1.0, 0.55, 0.3, 0.15]
	var v := 0.0
	for k in ratios.size():
		v += sin(TAU * f * ratios[k] * u + k) * amps[k] * exp(-u / (ring / (1.0 + k * 1.2)))
	var click := _noise() * exp(-u / 0.004) * 0.8
	return (v * 0.45 + click) * minf(u / 0.0015, 1.0) * gain


## A bell-ish note: a few inharmonic partials ringing out.
static func _bell(f: float, t: float, at: float) -> float:
	if t < at:
		return 0.0
	var u := t - at
	return (sin(TAU * f * u) + sin(TAU * f * 2.76 * u) * 0.3 * exp(-u * 12.0) + sin(TAU * f * 5.4 * u) * 0.12 * exp(-u * 20.0)) \
		* _env(u, 0.002, 0.25) * 0.5
