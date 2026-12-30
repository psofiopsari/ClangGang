class_name Settings
extends RefCounted
## Player settings from the start screen (user, 2026-12-20), saved in user://settings.cfg.
## Roll effect: how a forged or struck part arrives on the anvil. Speed: Off (no animation), 1x, 2x.

const FILE := "user://settings.cfg"
enum Effect { POP, REEL }
const EFFECT_NAMES := ["Pop", "Reel"]
const SPEED_NAMES := ["Off", "1x", "2x"]

# What a new player starts with (user, 2026-12-25): Reel at 2x.
const EFFECT_DEFAULT := Effect.REEL
const SPEED_DEFAULT := 2

static var effect := EFFECT_DEFAULT
static var speed := SPEED_DEFAULT   # 0 off, 1 normal, 2 double
# Which hammer swings: its name, then its frames (art/ui/<look>_01..10.png). The pink one will be an
# unlockable later (user, 2026-12-30); for now both can be picked.
const HAMMERS := [["Classic", "hammer2"], ["Pink", "hammer3"]]
static var hammer := 0
static var music := Cfg.VOLUME_DEFAULT     # steps 0-3 (Cfg.VOLUME_DB)
static var sfx := Cfg.VOLUME_DEFAULT
static var _loaded := false


static func load_once() -> void:
	if _loaded:
		return
	_loaded = true
	var cf := ConfigFile.new()
	if cf.load(FILE) == OK:
		var e := int(cf.get_value("anim", "effect", EFFECT_DEFAULT))
		effect = (e if e >= 0 and e < EFFECT_NAMES.size() else EFFECT_DEFAULT) as Effect   # a removed effect: the default
		speed = clampi(int(cf.get_value("anim", "speed", SPEED_DEFAULT)), 0, SPEED_NAMES.size() - 1)
		hammer = clampi(int(cf.get_value("look", "hammer", 0)), 0, HAMMERS.size() - 1)
		music = clampi(int(cf.get_value("sound", "music", music)), 0, Cfg.VOLUME_DB.size() - 1)
		sfx = clampi(int(cf.get_value("sound", "sfx", sfx)), 0, Cfg.VOLUME_DB.size() - 1)
	apply_volume()


static func save() -> void:
	var cf := ConfigFile.new()
	cf.load(FILE)   # keep the other sections (the background)
	cf.set_value("anim", "effect", int(effect))
	cf.set_value("anim", "speed", speed)
	cf.set_value("look", "hammer", hammer)
	cf.set_value("sound", "music", music)
	cf.set_value("sound", "sfx", sfx)
	cf.save(FILE)


## Puts the Music and Sound effects steps on their audio buses.
static func apply_volume() -> void:
	_set_bus("Music", music)
	_set_bus("SFX", sfx)


static func _set_bus(bus: String, step: int) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i < 0:
		return
	AudioServer.set_bus_volume_db(i, Cfg.VOLUME_DB[step])
	AudioServer.set_bus_mute(i, step == 0)


## How fast animations run (0 = off).
static func rate() -> float:
	load_once()
	return float(speed)
