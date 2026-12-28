extends SceneTree
# How the figure throws a word, 60 pictures a second, for the cloth (cloth.py beside this file):
#   GODOT --headless --fixed-fps 60 --path GAME --script ABSOLUTE/record.gd -- WORD FILE
# FILE: count of bones, their names, then for each picture and bone the turn (3x3 by columns) and place in the space of the skeleton
const Figure := preload("res://figure/figure.gd")
const Gestures := preload("res://figure/gestures.gd")
const BASE := {
	"tak": [4.0, 0.0, 1.0],
	"ren": [80.0, 81.0, 82.5],
	"rin_rag": [10.0, 14.0, 16.0],
	"tak_mor": [32.0, 36.0, 38.0],
	"rag_mulu": [44.0, 48.0, 50.0],
	"take": [56.0, 57.0, 58.5],
	"taki": [60.0, 61.0, 62.5],
	"taku": [64.0, 65.0, 66.5],
	"gar": [72.0, 73.0, 74.5]
}  # numbers of the word: seals, charge, let go
const BEGINS := 0.5
const WINDS := 2.0
const FULL := 3.8
const GOES := 4.4  # cloth.py knows these


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var a := OS.get_cmdline_user_args()
	var rite := a[0] == "mul"  # the ritual, from its first seal to the end
	var base: Array = BASE.get(a[0], [])
	var b := Figure.new()
	b.read("res://assets/figure/character.glb", load("res://shaders/figure.gdshader"))
	root.add_child(b)
	b.move(Vector3.ZERO, false, 0.1)
	b.player.seek(0.0, true)  # exactly the pose that casts.gd holds while the cloth is on (still)
	b.player.pause()
	b.throws(0.001, 0.0)
	b.arms.casts.bare = true
	b.throws(0.0, 9.0)
	var s: Skeleton3D = b.skeleton
	for i in s.get_bone_count():  # the arms come from outside, or the left one would lift the stole and carry it over the hand
		var part := String(s.get_bone_name(i)).trim_prefix("Left").trim_prefix("Right")
		if part.begins_with("Shoulder") or part.begins_with("UpperArm") or part.begins_with("LowerArm") or part.begins_with("Hand"):
			s.reset_bone_pose(i)
	for n: String in b.arms.casts.still:
		if "Shoulder" in n or "Arm" in n or "Hand" in n:
			continue
		var off: float = s.get_bone_pose_rotation(s.find_bone(n)).angle_to(b.arms.casts.still[n])
		if off > 0.002:
			push_error("%s stands otherwise than in the game, %.3f" % [n, off])
	var many := 0
	while s.get_bone_name(many) != "l0":
		many += 1
	var f := FileAccess.open(a[1], FileAccess.WRITE)
	f.store_32(many)
	for i in many:
		f.store_pascal_string(s.get_bone_name(i))
	var ends: float = (BEGINS if rite else GOES) + b.arms.casts.about(a[0]) + 0.8
	for n in int(60 * ends):
		var t := n / 60.0
		var x := 0.0
		if rite:
			x = Gestures.SLEEPS + t - BEGINS if t > BEGINS and t < ends - 0.8 else 0.0
		elif t >= GOES:
			x = base[2] + maxf(t - GOES, 0.01)
			if t - GOES > {"tak": 0.46, "ren": 0.78, "rin_rag": 4.5, "tak_mor": 3.5, "rag_mulu": 3.7}.get(a[0], 0.62):
				x = Gestures.READY
		elif t >= WINDS:
			x = base[1] + clampf((t - WINDS) / (FULL - WINDS), 0.01, 0.99)
		elif t >= BEGINS + Gestures.SEALED:
			x = Gestures.READY
		elif t > BEGINS:
			x = base[0] + t - BEGINS
		b.throws(x, 1.0 / 60.0)
		var now := x - Gestures.SLEEPS
		var hands := "cast" if x > 0.0 else "away"
		if rite and x > 0.0:
			hands = "seals" if now < Gestures.LIGHT else "draw"
		b.arms.gestures.follow(hands, now if rite else x, 1)
		b.gesture(Transform3D(Basis(Vector3.UP, PI), Vector3(0, 1.46, 0.07)), x > 0.0, 1.0 / 60.0)
		await b.arms.modification_processed
		for i in many:
			var g := s.get_bone_global_pose(i)
			for v: Vector3 in [g.basis.x, g.basis.y, g.basis.z, g.origin]:
				f.store_float(v.x)
				f.store_float(v.y)
				f.store_float(v.z)
	print("RECORDED %s: %.2f s" % [a[0], ends])
	quit()
