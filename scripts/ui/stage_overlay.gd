class_name StageOverlay
extends Control
## Every slot of a stage filled: a card with the forges used against the target, the
## bonus, and what comes next.
## Continue (or Enter) deals the next stage.

var _title: Label
var _reward: Label
var _next: Label
var _card: Panel
var _t := 0.0


func _init() -> void:
	size = Main.SCREEN
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.size = size
	add_child(dim)
	_card = Panel.new()
	_card.size = Vector2(620, 430)
	_card.position = (size - _card.size) * 0.5
	_card.pivot_offset = _card.size * 0.5
	var st := Ui.style(Ui.PANEL_FILL, Cfg.GOLD.darkened(0.3), 16, 2, 30)
	_card.add_theme_stylebox_override("panel", st)
	add_child(_card)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	v.position = Vector2(36, 0)
	v.size = _card.size - Vector2(72, 0)
	_card.add_child(v)
	_title = _centred(Main.label("", 50, Cfg.GOLD))
	v.add_child(_title)
	_reward = _centred(Main.label("", 30, Cfg.TEXT))
	v.add_child(_reward)
	_next = _centred(Main.label("", 19, Cfg.MUTED))
	_next.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_next.custom_minimum_size = Vector2(548, 0)
	v.add_child(_next)
	var b := Button.new()
	b.text = "Continue   (Enter)"
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(320, 76)
	b.add_theme_font_size_override("font_size", 28)
	b.add_theme_color_override("font_color", Color("241504"))
	b.add_theme_color_override("font_hover_color", Color("241504"))
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	Ui.chunky_button(b, Cfg.GOLD, Color("8a6414"), 12)
	b.pressed.connect(func() -> void: Game.next_stage())
	v.add_child(b)
	Game.stage_cleared.connect(_on_cleared)
	Game.changed.connect(func() -> void:
		if not Game.stage_done:
			visible = false)


func _centred(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _on_cleared(stage: int, bonus: int) -> void:
	_title.text = "Stage %d cleared!" % stage
	var used := Game.stage_forges()
	var target := Stages.target(stage)
	if bonus > 0:
		_reward.text = "%d forges, target %d\n+%d gold bonus" % [used, target, bonus]
	elif used == target:
		_reward.text = "%d forges, right on target\nNo bonus" % used
	else:
		_reward.text = "%d forges, target %d\nOver target: no bonus" % [used, target]
	_reward.add_theme_color_override("font_color", Cfg.GOLD if bonus > 0 else Cfg.TEXT)
	var nxt := stage + 1
	var lines: Array[String] = ["Next: stage %d of %d, target %d forges. Harder slots; gold, relics and the bench stay." % [nxt, Stages.COUNT, Stages.target(nxt)]]
	var pc := Stages.pristine_count(nxt)
	if nxt == Stages.pristine_first():
		lines.append("New: a PRISTINE slot. The weapon must come straight from the forge: rerolls are fine, bench and shop parts don't count.")
	elif pc > Stages.pristine_count(stage):
		lines.append("%d slots are Pristine now." % pc)
	_next.text = "\n".join(lines)
	visible = true
	_t = 0.0
	Burst.spawn(self, size * 0.5 + Vector2(0, -110), Cfg.GOLD, 50, 1.2)


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	var k := clampf(_t / 0.25, 0.0, 1.0)
	var s := lerpf(0.85, 1.0, 1.0 - pow(1.0 - k, 3.0))
	_card.scale = Vector2(s, s)
	modulate.a = k
