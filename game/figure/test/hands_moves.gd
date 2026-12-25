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
		seals(3.0, Gestures.LIGHT)
		light(Gestures.LIGHT, 18.8, holds)
		light(0.0, 0.5, holds + 1)
		hold("heart", 1.0)
		light(0.0, 0.6, holds + 1)
		hold("away", 0.9)
	for i in 9:  # let go somewhere, and sometimes begin again before the hands are down
		var x := dice.randf_range(0.3, 5.4)
		seals(0.0, x)
		seals(x, 0.0)
		hold("away", dice.randf_range(0.0, 0.5))
	for i in 24:  # change their mind on the way
		if dice.randf() < 0.4:
			var x := dice.randf_range(5.5, 18.0)
			light(x, x + dice.randf_range(0.05, 0.4), dice.randi() % 3)
		else:
			hold(["heart", "away"][dice.randi() % 2], dice.randf_range(0.05, 0.4))
	seals(0.0, 0.6)
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	f.store_buffer(out.to_byte_array())
	quit()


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
