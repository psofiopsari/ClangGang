class_name Settings
extends RefCounted
## Player settings from the start screen (user, 2026-12-20), saved in user://settings.cfg.
## Roll effect: how a forged or struck part arrives on the anvil. Speed: Off (no animation), 1x, 2x.

const FILE := "user://settings.cfg"
enum Effect { POP, REEL, FLICKER }
const EFFECT_NAMES := ["Pop", "Reel", "Flicker"]
const SPEED_NAMES := ["Off", "1x", "2x"]

static var effect := Effect.POP
static var speed := 1          # 0 off, 1 normal, 2 double
static var _loaded := false


static func load_once() -> void:
	if _loaded:
		return
	_loaded = true
	var cf := ConfigFile.new()
	if cf.load(FILE) == OK:
		effect = clampi(int(cf.get_value("anim", "effect", Effect.POP)), 0, EFFECT_NAMES.size() - 1) as Effect
		speed = clampi(int(cf.get_value("anim", "speed", 1)), 0, SPEED_NAMES.size() - 1)


static func save() -> void:
	var cf := ConfigFile.new()
	cf.load(FILE)   # keep the other sections (the background)
	cf.set_value("anim", "effect", int(effect))
	cf.set_value("anim", "speed", speed)
	cf.save(FILE)


## How fast animations run (0 = off).
static func rate() -> float:
	load_once()
	return float(speed)
