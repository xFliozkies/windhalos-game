extends RefCounted
# What two hands do: springs carry them from pose to pose (poses.json, the gestures the director approved in the workshop).
# Everything in the space of the eyes: metres, x right, y up, -z ahead. Nothing here draws. hands.gd shows it before the player's own eyes, arms.gd on the figure that others see.
const DIG := ["thumb", "index", "middle", "ring", "pinky"]
const FIRST := [2, 5, 8, 12, 16]  # number of the first bone of each finger in hand_rig.json
const COUNT := 19
static var rig := {}
static var poses := {}
static var heads := PackedVector3Array()
static var parents := PackedInt32Array()
static var tips := {}


class Hand:  # one hand: goals, and springs that hold a value and its speed
	var s := 1.0  # 1 right, -1 left
	var place := Vector3.ZERO
	var speed := Vector3.ZERO
	var elbow := Vector3.ZERO
	var turn := Quaternion.IDENTITY
	var spin := Vector3.ZERO
	var cup := 0.0
	var at: Array[Vector4] = []
	var rush: Array[Vector4] = []
	var to_place := Vector3.ZERO
	var to_elbow := Vector3.ZERO
	var to_turn := Quaternion.IDENTITY
	var to_cup := 0.0
	var to: Array[Vector4] = []
	var arm := 90.0
	var finger := 120.0
	var bones: Array[Transform3D] = []  # the result: every bone of hand_rig.json in the space of the eyes


var both: Array[Hand] = []  # left, right
var now := ""
var _time := 0.0


static func _v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


static func _load() -> void:
	if not rig.is_empty():
		return
	rig = JSON.parse_string(FileAccess.get_file_as_string("res://figure/hand_rig.json"))
	for h: Array in rig.heads:
		heads.append(_v3(h))
	for p: float in rig.parents:
		parents.append(int(p))
	for f: String in DIG:
		tips[f] = _v3(rig.tips[f])
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://figure/poses.json"))
	for k: String in raw:
		if raw[k] is Dictionary:
			var d: Dictionary = raw[k]
			var f: Array[Vector4] = []
			for n: String in DIG:
				f.append(Vector4(d[n][0], d[n][1], d[n][2], d[n][3]))
			var z := -_v3(d.fing).normalized()
			var y := _v3(d.back)
			y = (y - z * y.dot(z)).normalized()
			poses[k] = {
				"place": _v3(d.wrist),
				"elbow": _v3(d.elbow),
				"turn": Basis(y.cross(z), y, z).get_rotation_quaternion(),
				"fingers": f,
				"cup": float(d.cup),
				"arm": float(d.k_arm),
				"finger": float(d.k_fing)
			}


func _init() -> void:
	_load()
	for s: float in [-1.0, 1.0]:
		var h := Hand.new()
		h.s = s
		h.bones.resize(COUNT)
		both.append(h)
	pose("away")
	for h in both:
		h.place = h.to_place
		h.elbow = h.to_elbow
		h.turn = h.to_turn
		h.cup = h.to_cup
		h.at = h.to.duplicate()
		for i in 5:
			h.rush.append(Vector4.ZERO)
		_write(h)


func pose(name_: String) -> void:
	if name_ == now:
		return
	now = name_
	var p: Dictionary = poses[name_]
	for h in both:
		var m := Vector3(h.s, 1, 1)
		h.to_place = p.place * m
		h.to_elbow = p.elbow * m
		var q: Quaternion = p.turn
		h.to_turn = q if h.s > 0.0 else Quaternion(q.x, -q.y, -q.z, q.w)
		h.to = p.fingers
		h.to_cup = p.cup
		h.arm = p.arm
		h.finger = p.finger


func step(dt: float) -> void:
	dt = minf(dt, 0.05)
	_time += dt
	var n := maxi(1, ceili(dt / 0.012))
	for h in both:
		for i in n:
			_spring(h, dt / n)
		_write(h)


func _spring(h: Hand, dt: float) -> void:
	var damp := 1.55 * sqrt(h.arm)  # 2 would be without any swing beyond the goal
	var goal := h.to_place + Vector3(0, sin(_time * 1.7 + h.s) * 0.0016, 0)
	h.speed += ((goal - h.place) * h.arm - h.speed * damp) * dt
	h.place += h.speed * dt
	var soft := 1.0 - exp(-9.0 * dt)
	h.elbow += (h.to_elbow - h.elbow) * soft
	h.cup += (h.to_cup - h.cup) * soft
	var e := h.to_turn * h.turn.inverse()
	if e.w < 0.0:
		e = -e
	h.spin += (Vector3(e.x, e.y, e.z) * 2.0 * h.arm - h.spin * damp) * dt
	var a := h.spin.length() * dt
	if a > 1e-6:
		h.turn = (Quaternion(h.spin.normalized(), a) * h.turn).normalized()
	for k in 5:  # the little finger comes last
		h.rush[k] += ((h.to[k] - h.at[k]) * h.finger * (1.0 - 0.09 * k) - h.rush[k] * 1.5 * sqrt(h.finger)) * dt
		h.at[k] += h.rush[k] * dt


# springs -> bones. Every bone of the rig lies like the hand itself at rest, so each turn is a turn in the frame of the hand
func _write(h: Hand) -> void:
	var m := Vector3(h.s, 1, 1)
	var fore := (heads[1] - heads[0]) * m
	var straight := fore.normalized()
	var l := h.turn.inverse() * (h.place - h.elbow).normalized()
	var bend := clampf(atan2(l.y, -l.z), -1.152, 0.960)  # the elbow is a wish: a wrist bends only so far
	var side := clampf(asin(clampf(l.x * h.s, -1.0, 1.0)), -0.593, 0.384)
	var swing := Quaternion(straight, Vector3(sin(side) * h.s, cos(side) * sin(bend), -cos(side) * cos(bend)))
	var arm := h.turn * swing
	h.bones[0] = Transform3D(Basis(arm), h.place - arm * fore)
	h.bones[1] = Transform3D(Basis(h.turn), h.place)
	h.bones[11] = _on(h, 1, 11, Quaternion(Vector3.BACK, -deg_to_rad(h.cup * 0.45) * h.s))
	h.bones[15] = _on(h, 1, 15, Quaternion(Vector3.BACK, -deg_to_rad(h.cup) * h.s))
	for k in 5:
		var f: String = DIG[k]
		var o: int = FIRST[k]
		var a := h.at[k]
		var ax := _v3(rig.axes[f]) * Vector3(1, h.s, h.s)
		var r := _v3(rig.rest[f])
		var root := Quaternion(Vector3.UP, -deg_to_rad(a.y) * h.s) * Quaternion(ax, deg_to_rad(a.x - r.x))
		if k == 0:
			root = Quaternion(Vector3.BACK, deg_to_rad(a.y) * h.s) * Quaternion(Vector3.UP, -deg_to_rad(a.x) * h.s)
		h.bones[o] = _on(h, parents[o], o, root)
		h.bones[o + 1] = _on(h, o, o + 1, Quaternion(ax, deg_to_rad(a.z - r.y)))
		h.bones[o + 2] = _on(h, o + 1, o + 2, Quaternion(ax, deg_to_rad(a.w - r.z)))


func _on(h: Hand, parent: int, bone: int, turn: Quaternion) -> Transform3D:
	return h.bones[parent] * Transform3D(Basis(turn), (heads[bone] - heads[parent]) * Vector3(h.s, 1, 1))


func hollow(side: int) -> Vector3:  # a little over the palm, where held light lies. In the space of the eyes
	var h := both[1 if side > 0 else 0]
	return h.bones[1] * Vector3(0, -0.046, -0.064)


# ---- how the arm of the figure (character.glb) lies on this rig. Both were made after the same body, so the joints meet within a centimetre; only the fingers are bent differently.
const NAMES := {
	"Hand": 1,
	"ThumbMetacarpal": 2,
	"ThumbProximal": 3,
	"ThumbDistal": 4,
	"IndexProximal": 5,
	"IndexIntermediate": 6,
	"IndexDistal": 7,
	"MiddleProximal": 8,
	"MiddleIntermediate": 9,
	"MiddleDistal": 10,
	"RingProximal": 12,
	"RingIntermediate": 13,
	"RingDistal": 14,
	"LittleProximal": 16,
	"LittleIntermediate": 17,
	"LittleDistal": 18
}


# bind: places and turns of the figure's bones in the pose its clothes were made in, by name. -> for each bone of the arm the turn from there into this rig
static func laid(bind: Dictionary, side: String) -> Dictionary:
	_load()
	var s := 1.0 if side == "Right" else -1.0
	var m := Vector3(s, 1, 1)
	var frame := func(wrist: Vector3, middle: Vector3, little: Vector3, index: Vector3) -> Basis:
		var z := -(middle - wrist).normalized()
		var x := (little - index) * s
		x = (x - z * x.dot(z)).normalized()
		return Basis(x, z.cross(x), z)
	var p := func(n: String) -> Vector3: return bind[side + n].origin
	var ours: Basis = frame.call(heads[1] * m, heads[8] * m, heads[16] * m, heads[5] * m)
	var theirs: Basis = frame.call(p.call("Hand"), p.call("MiddleProximal"), p.call("LittleProximal"), p.call("IndexProximal"))
	var a := ours * theirs.transposed()
	var out := {}
	for n: String in NAMES:
		var k: int = NAMES[n]
		if k == 1:
			out[side + n] = a
			continue
		var end := heads[k + 1] if not n.ends_with("Distal") else tips[DIG[[4, 7, 10, 14, 18].find(k)]] as Vector3
		out[side + n] = Basis(Quaternion((a * bind[side + n].basis.y).normalized(), ((end - heads[k]) * m).normalized())) * a
	var way: Vector3 = (p.call("Hand") - p.call("LowerArm")).normalized()
	out[side + "LowerArm"] = Basis(Quaternion((a * way).normalized(), ((heads[1] - heads[0]) * m).normalized())) * a
	return out
