extends SceneTree
# Writes down what the hands do in the game when the springs carry them, picture by picture, for the test of the skin:
#   GODOT --headless --path game --script res://figure/test/hands_moves.gd -- FILE
#   uv run --with numpy,libigl,scipy python tools/hands/motion.py moves FILE
const Gestures := preload("res://figure/gestures.gd")
const FPS := 60.0
var g := Gestures.new()
var out := PackedFloat32Array()


func _initialize() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	for holds: int in [0, 1, 9]:  # the whole ritual, then the own God Shard in the hands, and down
		seals(3.0, Gestures.SEALS)
		if holds != 1:
			ready_(0.6)  # it waits for the click
		throw_word()
		seals(Gestures.STANDS + 0.01, Gestures.LIGHT)
		light(Gestures.LIGHT, 18.8, holds)
		light(0.0, 0.5, holds + 1)
		hold("heart", 1.0)
		light(0.0, 0.6, holds + 1)
		hold("away", 0.9)
	for i in 9:  # let go somewhere, and sometimes begin again before the hands are down
		var x := dice.randf_range(0.3, 5.4)
		seals(0.0, minf(x, Gestures.SEALS))
		ready_(dice.randf_range(0.0, 0.3))
		if x > Gestures.SEALS:  # let go in the word: ready again, then away
			if x < Gestures.HELD:
				seals(Gestures.SEALS + 0.01, x)
				seals(x, Gestures.SEALS)
			else:
				throw_word()
			ready_(dice.randf_range(0.0, 0.4))
		else:
			seals(x, 0.0)
		hold("away", dice.randf_range(0.0, 0.5))
	for i in 24:  # change their mind on the way
		if dice.randf() < 0.4:
			var x := dice.randf_range(5.95, 18.0)
			light(x, x + dice.randf_range(0.05, 0.4), dice.randi() % 3)
		else:
			hold(["heart", "away"][dice.randi() % 2], dice.randf_range(0.05, 0.4))
	for i in 14:  # words that are thrown (words/words.gd), also in quick succession and out of other gestures
		gather(g.SEALED if i % 4 else dice.randf_range(0.1, 0.59))
		if i % 4:
			for k in i % 3 + 1:
				ready_(dice.randf_range(0.0, 0.4))
				cast([0.14, 0.3, 1.0][(i + k) % 3])
			ready_(dice.randf_range(0.0, 0.4))
		hold(["away", "away", "heart"][dice.randi() % 3], dice.randf_range(0.0, 0.5))
	if "call" in OS.get_cmdline_user_args():  # only the gravest words
		out.clear()
	for i in 6:  # "rin rag" (words/wake.gd): whole, broken off somewhere, and the hands of stone
		call_(0.0, g.SEALS)
		call_(g.SEALS, g.SPEAKS - 0.1)
		call_(g.SPEAKS, g.SPEAKS + [0.35, 1.0, 1.0][i % 3])
		if i == 3:  # the seals put away again, somewhere
			hold("away", 0.5)
			undone(dice.randf_range(0.6, 3.3))
		call_(g.RISES, g.RISES + (g.DONE if i < 3 else dice.randf_range(0.1, 3.4)))
		if i < 3:  # the lightning
			for k in 2:
				call_(g.WIELDS, g.WIELDS + 0.01)
				for n in roundi(dice.randf_range(0.1, 0.7) * FPS):
					g.follow("cast", g.CALLS + g.WIELDS + minf(n / FPS / 0.22, 0.99))
					note(n % 3 == 0)
				call_(g.FALLS, g.FALLS + 1.25)
		hold("away", dice.randf_range(0.1, 0.6))
		if i < 3:
			call_(g.STIFF, g.STIFF + 2.0)
			hold("away", 0.5)
	if "graves" in OS.get_cmdline_user_args():  # "tak mor" and "rag mulu", whole and broken off
		out.clear()
		for base: float in [g.RIFTS, g.WARDS]:
			for i in 5:
				grave(base, 0.0, g.SEALS)
				grave(base, g.SPEAKS, g.SPEAKS + [0.35, 1.0, 1.0, 0.6, 1.0][i])
				grave(base, g.RISES, g.RISES + (4.0 if i < 3 else dice.randf_range(0.2, 3.4)))
				hold("away", dice.randf_range(0.2, 0.6))
	if "take" in OS.get_cmdline_user_args():  # "take": whole, thrown at once, one after the other, and put away
		out.clear()
		for i in 8:
			grave(g.MANY, 0.0, g.SEALED)
			ready_(dice.randf_range(0.0, 0.3))
			for k in i % 3 + 1:
				grave(g.MANY + 1.0, 0.01, [0.1, 0.45, 1.0][(i + k) % 3])
				if i < 6:
					grave(g.MANY + 2.5, 0.0, 0.62)
				ready_(dice.randf_range(0.0, 0.3))
			hold("away", dice.randf_range(0.1, 0.5))
	if "taku" in OS.get_cmdline_user_args():  # "taku": let go early and late, struck, broken, put away in the middle
		out.clear()
		for i in 8:
			grave(g.KEEPS, 0.0, g.SEALED)
			ready_(dice.randf_range(0.0, 0.3))
			for k in i % 2 + 1:
				grave(g.KEEPS + 1.0, 0.01, [0.23, 0.6, 0.99][(i + k) % 3])
				for n in (i + k) % 3:
					grave(g.KEEPS + 2.0, 0.01, 0.38)
				if i < 6:
					grave(g.KEEPS + (3.5 if i % 3 == 2 else 2.5), 0.01, 0.62)
				ready_(dice.randf_range(0.0, 0.3))
			hold("away", dice.randf_range(0.1, 0.5))
	if "ren" in OS.get_cmdline_user_args():  # "ren": let go early and late, one after the other, and put away
		out.clear()
		for i in 8:
			grave(g.VOICES, 0.0, g.SEALED)
			ready_(dice.randf_range(0.0, 0.3))
			for k in i % 3 + 1:
				grave(g.VOICES + 1.0, 0.01, [0.1, 0.45, 1.0][(i + k) % 3])
				if i < 6:
					grave(g.VOICES + 2.5, 0.0, g.SPOKEN)
				ready_(dice.randf_range(0.0, 0.3))
			hold("away", dice.randf_range(0.1, 0.5))
	if "gar" in OS.get_cmdline_user_args():  # "gar": the same, and scrolled away in the middle of the seal
		out.clear()
		for i in 8:
			grave(g.FIRES, 0.0, g.SEALED if i % 4 else 0.52)
			if i % 4 == 0:
				for n in 14:
					g.follow("cast", g.FIRES + maxf(0.52 - n / FPS * 2.0, 0.01))
					note(true)
				hold("away", 0.3)
				continue
			ready_(dice.randf_range(0.0, 0.3))
			for k in i % 3 + 1:
				grave(g.FIRES + 1.0, 0.01, [0.1, 0.45, 1.0][(i + k) % 3])
				if i < 6:
					grave(g.FIRES + 2.5, 0.0, 0.62)
				ready_(dice.randf_range(0.0, 0.3))
			hold("away", dice.randf_range(0.1, 0.5))
	if "taki" in OS.get_cmdline_user_args():  # "taki": whole, let go early and late, one after the other, and put away
		out.clear()
		for i in 8:
			grave(g.LATER, 0.0, g.SEALED)
			ready_(dice.randf_range(0.0, 0.3))
			for k in i % 3 + 1:
				grave(g.LATER + 1.0, 0.01, [0.1, 0.45, 1.0][(i + k) % 3])
				if i < 6:
					grave(g.LATER + 2.5, 0.0, 0.62)
				ready_(dice.randf_range(0.0, 0.3))
			hold("away", dice.randf_range(0.1, 0.5))
	seals(0.0, 0.6)
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	f.store_buffer(out.to_byte_array())
	quit()


func undone(x: float) -> void:
	call_(0.0, x)
	while x > 0.0:
		x -= 3.2 / FPS
		g.follow("cast", g.CALLS + maxf(x, 0.001))
		note()


func call_(from: float, to: float) -> void:
	var x := from
	while x < to:
		x += 1.0 / FPS
		g.follow("cast", g.CALLS + minf(x, to))
		note(fposmod(x, 0.1 if from == 0.0 else 0.04) < 1.0 / FPS)


func grave(base: float, from: float, to: float) -> void:
	var x := from
	while x < to:
		x += 1.0 / FPS
		g.follow("cast", base + minf(x, to))
		note(fposmod(x, 0.1 if from == 0.0 else 0.04) < 1.0 / FPS)


func throw_word() -> void:  # written, held for a while, let go
	seals(Gestures.SEALS + 0.01, Gestures.HELD)
	for i in 30:
		seals(Gestures.HELD - 0.0001, Gestures.HELD)
	seals(Gestures.HELD, Gestures.STANDS)
	ready_(0.5)


func seals(from: float, to: float) -> void:
	var x := from
	var n := 0
	while x != to:
		x = move_toward(x, to, (1.0 if to > from else 2.5) / FPS)
		g.follow("seals", x)
		n += 1
		note(n < 15 or n % 5 == 0 or x > 3.0 and n % 2 == 0)  # the series itself is tested by motion.py check; here it is about how it begins


func light(from: float, to: float, holds: int) -> void:
	var x := from
	while x < to:
		x += 1.0 / FPS
		g.follow("draw", x, holds)
		note(fposmod(x, 4.0 / FPS) < 1.0 / FPS)


func gather(long: float) -> void:  # the seal of a light word, or broken off in the middle of it and back
	var y := 0.0
	while y < long:
		y += 1.0 / FPS
		g.follow("cast", g.GATHERS + y)
		note()
	if long < g.LIFTS:
		y = minf(y, 0.45)
		while y > 0.0:
			y -= 2.0 / FPS
			g.follow("cast", g.GATHERS + maxf(y, 0.0))
			note()


func ready_(long: float) -> void:
	for i in roundi(long * FPS):
		g.follow("cast", g.READY)
		note()


func cast(most: float) -> void:
	var x := 0.0
	while x < most:
		x += 1.0 / FPS / 2.2
		g.follow("cast", x)
		note()
	for i in 28:
		g.follow("cast", 1.0 + (i + 0.5) / FPS)
		note()


func hold(pose: String, long: float) -> void:
	for i in roundi(long * FPS):
		g.pose(pose)
		note()


func note(keep := true) -> void:
	g.step(1.0 / FPS)
	if not keep:
		return
	for h in g.both:
		out.append_array(
			[
				h.place.x + h.shake.x,
				h.place.y + h.shake.y,
				h.place.z + h.shake.z,
				h.turn.x,
				h.turn.y,
				h.turn.z,
				h.turn.w,
				h.elbow.x,
				h.elbow.y,
				h.elbow.z
			]
		)
		for a in h.at:
			out.append_array([a.x, a.y, a.z + h.nerve, a.w + h.nerve * 0.6])
		out.append(h.cup)
	for h in g.both:
		for b in h.bones:
			for v: Vector3 in [b.basis.x, b.basis.y, b.basis.z, b.origin]:
				out.append_array([v.x, v.y, v.z])
