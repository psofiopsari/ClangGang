class_name ShelfData
extends RefCounted
## Data-driven shelf slots. A slot is a list of conditions combined with AND.
## Condition types (dictionaries, key "t"):
##   shape_at   {pos, shape}          a part at pos has that shape (a double counts as both)
##   color_at   {pos, color}          a part at pos has a shape of that colour (rainbow = any)
##   rarity_at  {pos, min}            the part at pos is at least that rarity
##   count      {kind, value, n}      at least n shapes (kind shape / color) or parts (kind rarity, at least value)
##   same_color {}                    every part shares one colour (rainbow = any)
##   different_shapes {}              one shape per part, all different
##   double     {pos}                 a double at pos, or anywhere with pos -1
## New kinds (user, 2026-12-16: "sky is the limit", more variety):
##   mirror     {}                    top and bottom share a shape and a colour
##   sandwich   {}                    top and bottom share a shape, the middle shares none with them
##   rising     {}                    each part rarer than the one above it
##   same_shape {}                    every part shares one shape (wild = any)
##   same_rarity {}                   every part has the same rarity
##   different_colors {}              one colour per part, all different (rainbow = any)
##   exact      {shape, color}        one part is that shape in that colour, anywhere
##   doubles    {n}                   at least n doubles
## Rarity kinds (user, 2026-12-21: every variation):
##   exactly    {kind "rarity", value, n} exactly n parts of exactly that rarity (better does not count)
##   rarity_mix {needs}               parts of these rarities or better, one part each (needs sorted high first)
##   rarity_max_at {pos, max}         the part at pos is at most that rarity
##   rarity_max {value}               no part better than that rarity
## Text is built from the conditions unless a slot gives "text".
## Future: deal a different shelf per run by building another list here.


static func default_shelf() -> Array[Dictionary]:
	var S := Cfg.Shape
	var C := Cfg.Col
	var R := Cfg.Rarity
	return [
		{"conds": [{"t": "count", "kind": "rarity", "value": R.LEGENDARY, "n": 3}]},
		{"conds": [{"t": "count", "kind": "color", "value": C.RAINBOW, "n": 1},
				{"t": "count", "kind": "shape", "value": S.STAR, "n": 1}]},
		{"conds": [{"t": "double", "pos": 0}]},
		{"conds": [{"t": "same_color"}, {"t": "count", "kind": "rarity", "value": R.RARE, "n": 3}],
				"text": "3 parts of one colour, all rare or better"},
		{"conds": [{"t": "different_shapes"}]},
		{"conds": [{"t": "count", "kind": "color", "value": C.RED, "n": 2}]},
		{"conds": [{"t": "rarity_at", "pos": 1, "min": R.RARE}]},
		{"conds": [{"t": "shape_at", "pos": 0, "shape": S.CIRCLE}]},
	]


## Rows of slot indices, hardest row on top.
static func rows(count: int) -> Array:
	var out: Array = []
	var sizes := [1, 2, 3]
	var i := 0
	for s in sizes:
		var row: Array[int] = []
		for k in s:
			if i < count:
				row.append(i)
				i += 1
		if not row.is_empty():
			out.append(row)
	while i < count:
		var row: Array[int] = []
		for k in 3:
			if i < count:
				row.append(i)
				i += 1
		out.append(row)
	return out


## Slot text. Conditions on the same part merge ("a rare+ red circle on top");
## "+" means that rarity or better.
static func text_of(slot: Dictionary) -> String:
	if slot.has("text"):
		return slot.text
	var at := {}
	var order: Array[int] = []
	var rest: Array[String] = []
	for c: Dictionary in slot.conds:
		if c.t in ["shape_at", "color_at", "rarity_at", "rarity_max_at"] or (c.t == "double" and c.pos >= 0):
			if not at.has(c.pos):
				at[c.pos] = {}
				order.append(c.pos)
			at[c.pos][c.t] = c
		else:
			rest.append(cond_text(c))
	var bits: Array[String] = []
	for pos in order:
		bits.append(_at_text(pos, at[pos]))
	bits.append_array(rest)
	if bits.is_empty():
		return "Any totem"
	var s := " and ".join(bits)
	return s.substr(0, 1).to_upper() + s.substr(1)


static func _at_text(pos: int, d: Dictionary) -> String:
	var words: Array[String] = []
	if d.has("rarity_at"):
		words.append(rarity_word(d.rarity_at.min))
	if d.has("rarity_max_at"):
		words.append(rarity_max_word(d.rarity_max_at.max))
	if d.has("color_at"):
		words.append(Cfg.COLOR_NAMES[d.color_at.color])
	if d.has("double"):
		words.append("double")
	elif d.has("shape_at"):
		words.append(Cfg.SHAPE_NAMES[d.shape_at.shape])
	else:
		words.append("part")
	if d.has("double") and d.has("shape_at"):
		words.append("with a %s" % Cfg.SHAPE_NAMES[d.shape_at.shape])
	return "%s %s" % [_a(" ".join(words)), where(pos)]


## "common", or "rare-or-lower": that rarity or worse.
static func rarity_max_word(r: int) -> String:
	return Cfg.RARITY_NAMES[r] if r <= Cfg.Rarity.COMMON else Cfg.RARITY_NAMES[r] + "-or-lower"


## "a mythic and 2 epic+ parts": a rarity_mix, high first.
static func mix_text(needs: Array) -> String:
	var groups: Array = []   # [rarity, count]
	for r in needs:
		if not groups.is_empty() and groups[-1][0] == int(r):
			groups[-1][1] += 1
		else:
			groups.append([int(r), 1])
	var bits: Array[String] = []
	for g: Array in groups:
		bits.append(("a" if rarity_word(g[0]).substr(0, 1) not in ["a", "e", "i", "o", "u"] else "an") + " " + rarity_word(g[0]) if g[1] == 1 else "%d %s" % [g[1], rarity_word(g[0])])
	var joined := " and ".join(bits) if bits.size() < 3 else "%s, %s and %s" % [bits[0], bits[1], bits[2]]
	return joined + (" parts" if groups[-1][1] > 1 else " part")


## "rare+" (rare or better); legendary has nothing above it.
static func rarity_word(r: int) -> String:
	return Cfg.RARITY_NAMES[r] if r >= Cfg.Rarity.MYTHIC else Cfg.RARITY_NAMES[r] + "+"


static func _a(phrase: String) -> String:
	var art := "an" if phrase.substr(0, 1) in ["a", "e", "i", "o", "u"] else "a"
	return "%s %s" % [art, phrase]


static func where(pos: int) -> String:
	return ["on top", "in the middle", "at the bottom"][pos]


static func _count_word(n: int, noun: String) -> String:
	return _a(noun + " part") if n == 1 else "%d %s parts" % [n, noun]


static func cond_text(c: Dictionary) -> String:
	match c.t:
		"shape_at":
			return "%s %s" % [_a(Cfg.SHAPE_NAMES[c.shape]), where(c.pos)]
		"color_at":
			return "%s %s" % [_a(Cfg.COLOR_NAMES[c.color] + " part"), where(c.pos)]
		"rarity_at":
			return "%s %s" % [_a(rarity_word(c.min) + " part"), where(c.pos)]
		"rarity_max_at":
			return "%s %s" % [_a(rarity_max_word(c.max) + " part"), where(c.pos)]
		"rarity_mix":
			return mix_text(c.needs)
		"rarity_max":
			return "only common parts" if int(c.value) <= Cfg.Rarity.COMMON else "no part above %s" % Cfg.RARITY_NAMES[c.value]
		"count":
			match c.kind:
				"shape": return _a(Cfg.SHAPE_NAMES[c.value]) if c.n == 1 else "%d %ss" % [c.n, Cfg.SHAPE_NAMES[c.value]]
				"color": return _count_word(c.n, Cfg.COLOR_NAMES[c.value])
				"rarity": return _count_word(c.n, rarity_word(c.value))
		"same_color":
			return "all parts same colour"
		"different_shapes":
			return "3 different shapes"
		"double":
			return "a double %s" % where(c.pos) if c.pos >= 0 else "a double"
		"mirror":
			return "top and bottom same shape and colour"
		"sandwich":
			return "top and bottom same shape, middle different"
		"rising":
			return "each part rarer going down"
		"same_shape":
			return "all parts same shape"
		"same_rarity":
			return "all parts same rarity"
		"different_colors":
			return "3 different colours"
		"exact":
			return _a("%s %s" % [Cfg.COLOR_NAMES[c.color], Cfg.SHAPE_NAMES[c.shape]])
		"doubles":
			return "%d doubles" % c.n
		"falling":
			return "each part rarer going up"
		"color_sandwich":
			return "top and bottom same colour, middle different"
		"rainbow_order":
			return "3 colours in rainbow order going down"
		"no_color":
			return "no %s parts" % Cfg.COLOR_NAMES[c.value]
		"no_shape":
			return "no %ss" % Cfg.SHAPE_NAMES[c.value]
		"exactly":
			if c.kind == "rarity":
				return "exactly one %s part" % Cfg.RARITY_NAMES[c.value] if c.n == 1 else "exactly %d %s parts" % [c.n, Cfg.RARITY_NAMES[c.value]]
			var noun: String = Cfg.SHAPE_NAMES[c.value] if c.kind == "shape" else Cfg.COLOR_NAMES[c.value] + " part"
			return "exactly one %s" % noun if c.n == 1 else "exactly %d %ss" % [c.n, noun]
	return "?"


# --- Matching -----------------------------------------------------------

static func matches(totem: Array, conds: Array) -> bool:
	if not complete(totem):
		return false
	for c: Dictionary in conds:
		if not cond_ok(totem, c):
			return false
	return true


static func cond_ok(w: Array, c: Dictionary) -> bool:
	match c.t:
		"shape_at":
			var p: Part = w[c.pos]
			return p != null and p.shape_count(c.shape) > 0
		"color_at":
			var p: Part = w[c.pos]
			return p != null and p.color_count(c.color) > 0
		"rarity_at":
			var p: Part = w[c.pos]
			return p != null and p.rarity >= c.min
		"rarity_max_at":
			var p: Part = w[c.pos]
			return p != null and p.rarity <= c.max
		"rarity_max":
			for p: Part in w:
				if p == null or p.rarity > c.value:
					return false
			return true
		"rarity_mix":
			var have: Array[int] = []
			for p: Part in w:
				if p == null:
					return false
				have.append(p.rarity)
			have.sort()
			have.reverse()
			for k in (c.needs as Array).size():
				if have[k] < int(c.needs[k]):
					return false
			return true
		"count":
			var n := 0
			for p: Part in w:
				if p == null:
					continue
				match c.kind:
					"shape": n += p.shape_count(c.value)
					"color": n += p.color_count(c.value)
					"rarity": n += 1 if p.rarity >= c.value else 0
			return n >= c.n
		"same_color":
			for col in 4:
				var all := true
				for p: Part in w:
					if p == null or p.color_count(col) == 0:
						all = false
						break
				if all:
					return true
			return false
		"different_shapes":
			return _distinct_shapes(w)
		"double":
			if c.pos >= 0:
				var p: Part = w[c.pos]
				return p != null and p.is_double()
			for p: Part in w:
				if p != null and p.is_double():
					return true
			return false
		"mirror":
			return _share_shape(w[0], w[2]) and _share_color(w[0], w[2])
		"sandwich":
			return _share_shape(w[0], w[2]) and not _share_shape(w[1], w[0]) and not _share_shape(w[1], w[2])
		"rising":
			return w[0].rarity < w[1].rarity and w[1].rarity < w[2].rarity
		"same_shape":
			for s in 4:
				if w[0].shape_count(s) > 0 and w[1].shape_count(s) > 0 and w[2].shape_count(s) > 0:
					return true
			return false
		"same_rarity":
			return w[0].rarity == w[1].rarity and w[1].rarity == w[2].rarity
		"different_colors":
			return _distinct_colors(w)
		"exact":
			for p: Part in w:
				if has_exact(p, c.shape, c.color):
					return true
			return false
		"doubles":
			var n := 0
			for p: Part in w:
				if p.is_double():
					n += 1
			return n >= c.n
		"falling":
			return w[0].rarity > w[1].rarity and w[1].rarity > w[2].rarity
		"color_sandwich":
			return _share_color(w[0], w[2]) and not _share_color(w[1], w[0]) and not _share_color(w[1], w[2])
		"rainbow_order":
			return _rainbow_order(w)
		"no_color":
			for p: Part in w:
				if p.color_count(c.value) > 0:
					return false
			return true
		"no_shape":
			for p: Part in w:
				if p.shape_count(c.value) > 0:
					return false
			return true
		"exactly":
			var n := 0
			for p: Part in w:
				n += (1 if p.rarity == int(c.value) else 0) if c.kind == "rarity" else p.shape_count(c.value) if c.kind == "shape" else p.color_count(c.value)
			return n == c.n
	return false


static func _share_shape(a: Part, b: Part) -> bool:
	for s in 4:
		if a.shape_count(s) > 0 and b.shape_count(s) > 0:
			return true
	return false


static func _share_color(a: Part, b: Part) -> bool:
	for col in 4:
		if a.color_count(col) > 0 and b.color_count(col) > 0:
			return true
	return false


## The part has that shape in that colour (a double's halves each count; the wild shape is
## every shape, a rainbow half every colour, and a rainbow is asked for as rainbow).
static func has_exact(p: Part, s: int, col: int) -> bool:
	var sh := p.shapes()
	var cl := p.colors()
	for k in sh.size():
		var shape_ok := sh[k] == s or p.counts_as_every_shape(k)
		var col_ok := cl[k] == col or (cl[k] == Cfg.Col.RAINBOW and col != Cfg.Col.RAINBOW)
		if shape_ok and col_ok:
			return true
	return false


## One colour picked per part, all different (a double offers either colour; rainbow any).
static func _distinct_colors(w: Array) -> bool:
	var options: Array = []
	for p: Part in w:
		var o: Array[int] = []
		for x in p.colors():
			if x == Cfg.Col.RAINBOW:
				o.assign([0, 1, 2, 3])
				break
			if not o.has(x):
				o.append(x)
		options.append(o)
	for a in options[0]:
		for b in options[1]:
			if b == a:
				continue
			for c in options[2]:
				if c != a and c != b:
					return true
	return false


## One shape picked per part, all different (a double offers either shape; the wild shape any).
static func _distinct_shapes(w: Array) -> bool:
	var options: Array = []
	for p: Part in w:
		if p == null:
			return false
		var o: Array[int] = []
		var sh := p.shapes()
		for k in sh.size():
			var s := sh[k]
			if p.counts_as_every_shape(k):
				o.assign([0, 1, 2, 3])
				break
			if not o.has(s):
				o.append(s)
		options.append(o)
	for a in options[0]:
		for b in options[1]:
			if b == a:
				continue
			for c in options[2]:
				if c != a and c != b:
					return true
	return false


## PRISTINE: no part has been on the bench or came from the shop (strikes are fine).
## A STRAIGHT FORGE is stricter: no strikes either (Game.is_straight).
static func pristine(w: Array) -> bool:
	for p: Part in w:
		if p == null or not p.pristine():
			return false
	return true


## A totem is only real with all three parts: no empty spot.
static func complete(w: Array) -> bool:
	if w.size() < 3:
		return false
	for p in w:
		if p == null:
			return false
	return true


## A shorter wording for slots too small for the full text: "Uncommon+ in the middle,
## green at the bottom" (no articles, no "part" after a rarity or colour).
static func short_text(full: String) -> String:
	var s := " " + full.replace(" and ", ", ") + " "
	s = RegEx.create_from_string(" (a|an|A|An) ").sub(s, " ", true)
	s = RegEx.create_from_string(" part (in|on|at) ").sub(s, " $1 ", true)
	s = s.strip_edges()
	return s.substr(0, 1).to_upper() + s.substr(1)


## Rainbow order going down (user, 2026-12-19): three colours, each later in the rainbow
## (red, yellow, green, blue) than the one above. A rainbow part fits any place.
const RAINBOW_ORDER: Array[int] = [Cfg.Col.RED, Cfg.Col.YELLOW, Cfg.Col.GREEN, Cfg.Col.BLUE]

static func _rainbow_order(w: Array) -> bool:
	for a in 4:
		if w[0].color_count(RAINBOW_ORDER[a]) == 0:
			continue
		for b in range(a + 1, 4):
			if w[1].color_count(RAINBOW_ORDER[b]) == 0:
				continue
			for c in range(b + 1, 4):
				if w[2].color_count(RAINBOW_ORDER[c]) > 0:
					return true
	return false


# --- Points (user, 2026-12-22): each requirement is its own short bullet point on the slot --

## A slot's points, one per requirement. Requirements on the same part share one point
## ("Top: rare+ red star"). Hovering the slot still shows the full sentence.
static func points_of(conds: Array) -> Array[String]:
	var at := {}
	var out: Array[String] = []
	for c: Dictionary in conds:
		if c.t in ["shape_at", "color_at", "rarity_at", "rarity_max_at"] or (c.t == "double" and c.pos >= 0):
			var pos := int(c.pos)
			if not at.has(pos):
				at[pos] = {}
				out.append("@%d" % pos)
			at[pos][c.t] = c
		else:
			out.append(_point(c))
	for i in out.size():
		if out[i].begins_with("@"):
			var pos := int(out[i].substr(1))
			out[i] = _at_point(pos, at[pos])
	if out.is_empty():
		out.append("Any totem")
	return out


static func _at_point(pos: int, d: Dictionary) -> String:
	var words: Array[String] = []
	if d.has("rarity_at"):
		words.append(rarity_word(d.rarity_at.min))
	if d.has("rarity_max_at"):
		var r := int(d.rarity_max_at.max)
		words.append(Cfg.RARITY_NAMES[r] if r <= Cfg.Rarity.COMMON else "%s or lower" % Cfg.RARITY_NAMES[r])
	if d.has("color_at"):
		words.append(Cfg.COLOR_NAMES[d.color_at.color])
	if d.has("double"):
		words.append("double")
		if d.has("shape_at"):
			words.append("with a %s" % Cfg.SHAPE_NAMES[d.shape_at.shape])
	elif d.has("shape_at"):
		words.append(Cfg.SHAPE_NAMES[d.shape_at.shape])
	return "%s: %s" % [["Top", "Middle", "Bottom"][pos], " ".join(words)]


## One requirement as a point: its usual wording, shorter where that reads well.
static func _point(c: Dictionary) -> String:
	match c.t:
		"mirror":
			return "Top & bottom same shape and colour"
		"sandwich":
			return "Top & bottom same shape, not middle"
		"color_sandwich":
			return "Top & bottom same colour, not middle"
		"rising":
			return "Rarer going down"
		"falling":
			return "Rarer going up"
		"rarity_mix":
			# Three different rarities: one of each ("Epic+, rare+ and uncommon+ parts").
			var n: Array = c.needs
			if n.size() == 3 and n[0] != n[1] and n[1] != n[2]:
				var m := "%s, %s and %s parts" % [rarity_word(int(n[0])), rarity_word(int(n[1])), rarity_word(int(n[2]))]
				return m.substr(0, 1).to_upper() + m.substr(1)
	var s := cond_text(c)
	return s.substr(0, 1).to_upper() + s.substr(1)


## Points as text lines of at most `width` letters: "-" starts a point, and wrapped lines indented under it.
static func point_lines(points: Array, width: int) -> Array[String]:
	var out: Array[String] = []
	for p: String in points:
		var line := "-"
		for word in p.split(" ", false):
			if line.strip_edges() not in ["-", ""] and line.length() + 1 + word.length() > width:
				out.append(line)
				line = " "
			line += " " + word
		out.append(line)
	return out
