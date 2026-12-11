extends SceneTree
## Step 1 check: roll distribution, doubles, rainbow, values, matching.
## Run: Godot --headless --path . -s res://tests/roll_test.gd

func _init() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var m := Roller.default_mods()
	var shapes := [0, 0, 0, 0]
	var colors := [0, 0, 0, 0, 0]
	var rar := [0, 0, 0, 0, 0, 0]
	var doubles := 0
	var n := 200000
	for i in n:
		var p := Roller.roll_part(rng, m)
		shapes[p.shape] += 1
		colors[p.color] += 1
		rar[p.rarity] += 1
		if p.is_double():
			doubles += 1
	print("shapes %", _pct(shapes, n))
	print("colours %", _pct(colors, n))
	print("rarity %", _pct(rar, n))
	print("doubles 1 in ", n / maxi(doubles, 1))
	var ok := true
	ok = ok and absf(shapes[3] / float(n) - 0.05) < 0.005
	ok = ok and absf(colors[4] / float(n) - 0.03) < 0.004
	ok = ok and absf(rar[4] / float(n) - 0.01) < 0.002
	ok = ok and absf(rar[5] / float(n) - 0.005) < 0.0012
	# Matching rules
	var S := Cfg.Shape
	var C := Cfg.Col
	var dbl := Part.make(S.CIRCLE, C.RED, 0, S.TRIANGLE, C.BLUE)
	var w := [dbl, Part.make(S.SQUARE, C.RAINBOW, 2), Part.make(S.CIRCLE, C.GREEN, 0)]
	ok = ok and _check("double counts as both shapes", ShelfData.matches(w, [{"t": "count", "kind": "shape", "value": S.TRIANGLE, "n": 1}, {"t": "shape_at", "pos": 0, "shape": S.CIRCLE}]))
	ok = ok and _check("rainbow counts as red", ShelfData.matches(w, [{"t": "count", "kind": "color", "value": C.RED, "n": 2}]))
	ok = ok and _check("3 different shapes via double", ShelfData.matches(w, [{"t": "different_shapes"}]))
	ok = ok and _check("double on top", ShelfData.matches(w, [{"t": "double", "pos": 0}]))
	ok = ok and _check("not one colour", not ShelfData.matches(w, [{"t": "same_color"}]))
	ok = ok and _check("rare in the middle", ShelfData.matches(w, [{"t": "rarity_at", "pos": 1, "min": 2}]))
	ok = ok and _check("value = 1/sqrt(how rare): %d %d %d" % [dbl.value(), w[1].value(), w[2].value()], dbl.value() == 18 and w[1].value() == 18 and w[2].value() == 1)
	for d in ShelfData.default_shelf():
		print("  slot: ", ShelfData.text_of(d))
	print("ROLL TEST ", "PASSED" if ok else "FAILED")
	quit(0 if ok else 1)


func _check(name: String, cond: bool) -> bool:
	print(("  ok   " if cond else "  FAIL ") + name)
	return cond


func _pct(a: Array, n: int) -> String:
	var s: Array[String] = []
	for x in a:
		s.append("%.2f" % (100.0 * x / n))
	return " / ".join(s)
