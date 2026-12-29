extends RefCounted
# What two hands do: springs carry them from pose to pose (poses.json), and the series of seals is one movement worked out beforehand (seals.bin).
# Skeleton, skin, poses and series come from tools/hands/: there every moment was tested on the real skin, so that no hand goes through the other or through itself.
# Everything in the space of the eyes: metres, x right, y up, -z ahead. Nothing here draws. hands.gd shows it before the player's own eyes, arms.gd on the figure that others see.
const Desert := preload("../skills/catalog.gd")
const DIG := ["thumb", "index", "middle", "ring", "pinky"]
const FIRST := [2, 5, 8, 12, 16]  # number of the first bone of each finger in hand_rig.json
const COUNT := 35  # 19 bones, and 16 helpers: one at each joint, turned half as far, so that the skin keeps its volume in a bend
# The seals before the ritual: second at which each one is closed. Faster and faster; after the last one the hands tear apart and open.
# The sound hangs on these seconds (ritual/ritual_sound.gd), and the movement too (tools/hands/motion.py).
const SEALS := 3.6
const SERIES := [0.45, 1.10, 1.70, 2.25, 2.75]
const TEARS := 3.05  # here the hands begin to tear apart
# There they wait, low and ready, until the player clicks at a God Shard (t = SEALS, ritual/ritual.gd).
# Then the word: between the hands it writes itself, and there it stays (HELD) as long as the button is held. Let go: the palm throws it, and it burns itself into the stone (ritual_light.gd, god_shard.gdshader).
# There it stands (STANDS), and the hands are ready again: with the second click the light comes
const WRITES := 3.65
const HELD := 4.6
const PUSHES := 4.8
const STRIKES := 5.17
const STANDS := 5.7
const LIGHT := 5.95  # and now the light of the stone begins to come: t = 0 of ritual_light.gd
const RATE := 120.0  # stored moments of the series in a second
const ARC := 0.022  # metres before and behind the wrist where its bend begins and ends, as in tools/hands/model.py
const ROW := 31  # numbers of one hand at one moment: place 3, turn 4, elbow 3, five times four degrees, cup
const WALL := 0.013  # metres from the middle to the nearest joint or fingertip: more than half a finger is thick
# The struggle with the light, in seconds t of the first ritual (ritual_light.gd; a further shard is SKIPS earlier, ritual_sound.gd has the same moments)
const SKIPS := 1.3
const BREAKS_OUT := 1.15  # the splinter comes through the skin of the stone
const SURGES := [4.1, 5.9, 7.4]  # the light rushes from the stone and drags the hands along
const PRESSES := 8.1  # from here they force the shards together
const RESISTS := [8.7, 9.45, 10.1, 10.65]  # and these push them apart, quicker and quicker
const CRUSH := 11.05
const ONE := 11.52  # it is one: a blow
static var rig := {}
static var poses := {}
static var books := {}  # word: the moments of its seals. Every word has at least one seal that no other has (tools/hands/motion.py)
static var works := {}  # thing that is made: every moment of both hands (craft/craft.gd)
static var chests := {}  # and how far the chest turns meanwhile, three numbers a moment: the right shoulder back, forward, to the right
static var bodies := {}  # the same for the hips (../tools/craft/bodies.py): six numbers a moment
var series := PackedFloat32Array()  # the one the hands are making
static var heads := PackedVector3Array()
static var parents := PackedInt32Array()
static var half := PackedInt32Array()
static var axes := PackedVector3Array()
static var thumb := Vector3.ZERO
static var tips := {}


class Hand:  # one hand, always written as if it were the right one; the left is mirrored at the very end
	var s := 1.0  # 1 right, -1 left
	var place := Vector3.ZERO
	var speed := Vector3.ZERO
	var elbow := Vector3.ZERO
	var turn := Quaternion.IDENTITY
	var spin := Vector3.ZERO
	var cup := 0.0
	var at: Array[Vector4] = []  # degrees. Fingers: root, to the side, middle joint, end joint. Thumb: away from the fingers (-), forward out of the palm, middle, end
	var rush: Array[Vector4] = []
	var to_place := Vector3.ZERO
	var to_elbow := Vector3.ZERO
	var to_turn := Quaternion.IDENTITY
	var to_cup := 0.0
	var to: Array[Vector4] = []
	var push := Vector3.ZERO  # what the light does to the hand: outward, up, toward the eyes
	var open := 0.0  # 1: it forces the fingers open, below 0: they grip harder
	var shake := Vector3.ZERO  # trembling, on top of everything
	var nerve := 0.0  # degrees, the same in the fingers
	var arm := 90.0
	var finger := 120.0
	var bones: Array[Transform3D] = []  # the result: every bone in the space of the eyes


var both: Array[Hand] = []  # left, right
var now := ""
var gives := 0.0  # 1: the right hand holds something, so the left one is stretched out to the void (craft/held.gd)
var chest := Vector3.ZERO  # of this moment
var hips := Vector3.ZERO  # of this moment, metres: to the right, up, to the back
var hips_turn := Vector3.ZERO  # radians: to the right, forward, over to the right
var _clip := false  # the series plays, no springs
var _into := 0.0  # 0 to 1: from wherever the hands were into the series
var _time := 0.0
var _strain := 0.0  # 0 to 1: how hard the hands work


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
	for p: float in rig.half:
		half.append(int(p))
	for f: String in DIG:
		tips[f] = _v3(rig.tips[f])
		axes.append(_v3(rig.axes[f]).normalized())
	thumb = _v3(rig.thumb).normalized()
	for word: String in ["mul", "tak", "take", "taki", "taku", "gar", "ren", "rin_rag", "tak_mor", "rag_mulu"]:
		books[word] = FileAccess.get_file_as_bytes("res://figure/seals%s.bin" % ("" if word == "mul" else "_" + word)).to_float32_array()
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://figure/poses.json"))
	for k: String in raw:
		if raw[k] is Dictionary:
			poses[k] = {
				"hands": [PackedFloat32Array(raw[k].hands[0]), PackedFloat32Array(raw[k].hands[1])],
				"arm": raw[k].k_arm,
				"finger": raw[k].k_fing
			}
	poses["void"] = {"hands": [poses.away.hands[0], poses.push.hands[1]], "arm": 170.0, "finger": 190.0}  # one hand alone, so none can touch the other
	var bowl: PackedFloat32Array = poses.heart.hands[1].duplicate()  # the right palm turned up like a bowl, the God Shard of Memory floats over it (skills/show.gd)
	var turned := Quaternion(Vector3.UP, 0.35) * Quaternion(Vector3.RIGHT, 0.02) * Quaternion(Vector3.BACK, -2.85)
	var bears := [0.215, -0.205, -0.42, turned.x, turned.y, turned.z, turned.w, 0.36, -0.46, -0.16]
	for i in bears.size():
		bowl[i] = bears[i]
	poses["bears"] = {"hands": [poses.away.hands[0], bowl], "arm": 70.0, "finger": 90.0}


func _init() -> void:
	_load()
	for s: float in [-1.0, 1.0]:
		var h := Hand.new()
		h.s = s
		h.bones.resize(COUNT)
		for i in 5:
			h.at.append(Vector4.ZERO)
			h.to.append(Vector4.ZERO)
			h.rush.append(Vector4.ZERO)
		both.append(h)
	pose("away")
	for h in both:
		h.place = h.to_place
		h.elbow = h.to_elbow
		h.turn = h.to_turn
		h.cup = h.to_cup
		h.at = h.to.duplicate()
		_write(h)


func pose(name_: String) -> void:
	_clip = false
	_strain = 0.0
	for h in both:
		h.push = Vector3.ZERO
		h.open = 0.0
	if name_ == now:
		return
	now = name_
	for i in 2:
		var h := both[i]
		var r: PackedFloat32Array = poses[name_].hands[i]
		h.to_place = Vector3(r[0], r[1], r[2])
		h.to_turn = Quaternion(r[3], r[4], r[5], r[6]).normalized()
		h.to_elbow = Vector3(r[7], r[8], r[9])
		for f in 5:
			h.to[f] = Vector4(r[10 + 4 * f], r[11 + 4 * f], r[12 + 4 * f], r[13 + 4 * f])
		h.to_cup = r[30]
		h.arm = poses[name_].arm
		h.finger = poses[name_].finger


# A pose, or "seals": then x seconds of the series, or "draw": the hands work on the light, x seconds since they began (below LIGHT: they only hold it).
# holds: how many shards the own God Shard is made of
func follow(name_: String, x: float, holds := 0) -> void:
	if name_ == "seals" and waits(x):
		_cast(READY)
	elif name_ == "seals" and x > SEALS:
		_speak(x)
	elif name_ == "seals":
		seal(x)
	elif name_ == "draw":
		_struggle(x - LIGHT, holds)
	elif name_ == "cast":
		_cast(x)
	elif name_ == "void":
		_void(x)
	elif name_ == "skill":
		_skill(x)
	elif works.has(name_):
		work(x, name_)
	else:
		pose(name_)


static func waits(x: float) -> bool:  # the seals of the ritual are made, or the word stands in the stone (also after the way over the network, in thousandths)
	return absf(x - SEALS) < 0.002 or absf(x - STANDS) < 0.002


static func _blow(since: float, rise: float, fade: float) -> float:  # up at once, then slowly back
	return smoothstep(0.0, rise, since) * exp(-maxf(since - rise, 0.0) / fade)


# The word: they hold it close while it grows, then the palm throws it, and the blow comes back through the arms
func _speak(x: float) -> void:
	var gone := smoothstep(STRIKES + 0.10, STRIKES + 0.35, x)
	pose("press" if x < PUSHES - 0.06 else ("push" if gone < 0.5 else "grasp"))
	_strain = 0.45 + 0.45 * smoothstep(SEALS, PUSHES, x) * (1.0 - smoothstep(PUSHES, PUSHES + 0.1, x))
	var near := 0.060 * smoothstep(SEALS - 0.1, PUSHES - 0.15, x) * (1.0 - smoothstep(PUSHES - 0.08, PUSHES, x))
	var blow := _blow(x - STRIKES, 0.07, 0.16)
	for h in both:
		h.push = Vector3(0.012 * blow + 0.02 * near / 0.06, 0.010 * blow, near + 0.035 * blow)
		h.open = 0.45 * blow


# Words that the player throws (words/words.gd). x to 1: how far it is charged; 1 to 2: 1 + seconds since the palm began to throw; READY: the hands wait, low, so that one sees the land;
# from GATHERS: GATHERS + seconds since they began the seals that make the word ready. A light word has one seal, tak: the edge of one hand falls on the palm of the other. Out of it the same way back until the hands are apart
const READY := 3.0
const GATHERS := 4.0
const LIFTS := 0.60  # the seal is held until then
const OPENS := 0.24  # moment of the series at which the hands are apart again
const UNDONE := 1.6  # so many times as fast out of it
const SEALED := LIFTS + (0.45 - OPENS) / UNDONE  # seconds until a light word is ready


func _cast(x: float) -> void:
	if x >= VOICES:
		_voice(x - VOICES)
		return
	if x >= FIRES:
		_burns(x - FIRES)
		return
	if x >= KEEPS:
		_keeps(x - KEEPS)
		return
	if x >= LATER:
		_later(x - LATER)
		return
	if x >= MANY:
		_many(x - MANY)
		return
	if x >= WARDS:
		_ward(x - WARDS)
		return
	if x >= RIFTS:
		_rift(x - RIFTS)
		return
	if x >= CALLS:
		_call(x - CALLS)
		return
	if x >= GATHERS and x - GATHERS < SEALED:
		var y := x - GATHERS
		seal(minf(y, 0.45) if y < LIFTS else 0.45 - (y - LIFTS) * UNDONE, "tak")
		return
	if x >= READY:
		pose("press")
		for h in both:
			h.push = Vector3(0.030, -0.115, 0.015)
		return
	var since := x - 1.0
	pose("press" if since <= 0.0 else ("push" if since < 0.30 else "grasp"))
	if since <= 0.0:
		_strain = 0.22 + 0.68 * x * x
		for h in both:
			h.push = Vector3(0.012 * x, 0.0, 0.055 * x)
		return
	_strain = 0.3
	var blow := _blow(since - 0.10, 0.06, 0.12)
	for h in both:
		h.push = Vector3(0.010 * blow, 0.008 * blow, 0.028 * blow)
		h.open = 0.4 * blow


# The skills of the Desert Sorcerer (skills/show.gd). x: SPAN times the number of the skill, plus the seconds since the hands began, from RELEASED on since it was let go,
# from RITES on since its ritual began: for every word of Kirren one seal, played by _rite().
# They are put together out of the poses there are, no hand crosses the other. No clips of their own yet: these are stand-ins.
# Each moment: [second, pose, push of the left hand, push of the right one (outward, up, toward the eyes), how far the fingers open, below 0: they grip]
const SPAN := 30.0
const RELEASED := 10.0
const RITES := 20.0
const BOOKS := ["mul", "rin_rag", "tak_mor", "rag_mulu"]  # the series that are long enough for three seals. They begin alike and part quickly
const WHICH := [1, 0, 3, 2, 2, 0, 3, 3, 2, 2, 1, 0, 2, 1, 0, 3, 1]  # which of them skill 1, 2, 3 ... takes
const SKILLS := {
	1:
	[
		[],
		[
			[0.0, "push", Vector3(0, 0.04, 0), Vector3(0.05, 0.08, 0.02), 0.2],
			[0.3, "shout", Vector3(0.20, 0.03, 0.03), Vector3(0.20, 0.03, 0.03), 0.6]
		]
	],
	2: [[], [[0.0, "heart", Vector3.ZERO, Vector3.ZERO, 0.0], [0.25, "swept", Vector3(0, -0.02, 0), Vector3(0.06, 0, 0), 0.4]]],
	3:
	[
		[],
		[
			[0.0, "press", Vector3(0, 0.04, 0), Vector3(0, -0.04, 0), 0.1],
			[0.22, "press", Vector3(0, -0.04, 0.03), Vector3(0, 0.04, -0.03), 0.1],
			[0.44, "press", Vector3(0, 0.04, 0), Vector3(0, -0.04, 0), 0.1],
			[0.6, "shout", Vector3.ZERO, Vector3.ZERO, 0.5]
		]
	],
	4:
	[
		[
			[0.0, "grasp", Vector3(0.01, -0.10, 0), Vector3(0, -0.12, 0), 0.3],
			[0.4, "grasp", Vector3(0.02, -0.04, 0), Vector3(0.02, 0.05, 0.03), -0.7]
		],
		[[0.0, "push", Vector3.ZERO, Vector3(0, 0.02, 0), 0.6], [0.35, "grasp", Vector3(0, -0.03, 0), Vector3(0, -0.03, 0), 0.2]]
	],
	5:
	[
		[[0.0, "shout", Vector3(0.03, -0.14, 0.04), Vector3(0.03, -0.14, 0.04), 0.2]],
		[[0.0, "grasp", Vector3(0.03, 0.10, 0), Vector3(0.03, 0.10, 0), 0.9], [0.4, "grasp", Vector3.ZERO, Vector3.ZERO, 0.3]]
	],
	6: [[], [[0.0, "fan", Vector3.ZERO, Vector3(0, 0.03, 0), 0.6], [0.3, "swept", Vector3.ZERO, Vector3(0.03, 0.02, -0.02), 0.5]]],
	7:
	[
		[],
		[
			[0.0, "shout", Vector3(0.03, -0.10, 0.04), Vector3(0.03, -0.10, 0.04), 0.4],
			[0.35, "grasp", Vector3(0.05, -0.12, 0), Vector3(0.05, -0.12, 0), 0.3],
			[0.6, "grasp", Vector3(0, -0.10, 0.02), Vector3(0, -0.10, 0.02), -0.8]
		]
	],
	8: [[], [[0.0, "press", Vector3.ZERO, Vector3.ZERO, -0.7], [0.35, "heart", Vector3(0.01, 0, 0), Vector3(0.01, 0, 0), -0.5]]],
	9:
	[
		[],
		[
			[0.0, "shout", Vector3(0.0, -0.16, 0.05), Vector3(0.0, -0.16, 0.05), -0.2],
			[0.8, "grasp", Vector3(0.12, 0.08, 0), Vector3(0.12, 0.08, 0), 0.7]
		]
	],
	10: [[], [[0.0, "lash", Vector3.ZERO, Vector3(0, 0.12, 0.12), 0.0], [0.16, "lash", Vector3(0, -0.02, 0), Vector3(0, -0.11, 0), 0.1]]],
	11:
	[
		[],
		[
			[0.0, "press", Vector3(0, 0, 0.03), Vector3(0, 0, -0.03), 0.1],
			[0.14, "press", Vector3(0, 0, -0.03), Vector3(0, 0, 0.03), 0.1],
			[0.28, "press", Vector3(0, 0, 0.03), Vector3(0, 0, -0.03), 0.1],
			[0.42, "shout", Vector3(0.02, -0.12, 0.02), Vector3(0.02, -0.12, 0.02), 0.6]
		]
	],
	12: [[], [[0.0, "bury", Vector3.ZERO, Vector3(0, 0.03, 0.10), -0.4], [0.16, "lash", Vector3.ZERO, Vector3(0, 0.02, -0.02), 0.1]]],
	13:
	[
		[],
		[
			[0.0, "shout", Vector3(0.04, 0.10, 0.06), Vector3(0.04, 0.10, 0.06), 0.4],
			[0.4, "shout", Vector3(0.02, -0.08, 0.03), Vector3(0.02, -0.08, 0.03), 0.0],
			[0.55, "shout", Vector3(0.02, -0.08, 0.03), Vector3(0.02, -0.08, 0.03), 0.7],
			[0.7, "shout", Vector3(0.02, -0.08, 0.03), Vector3(0.02, -0.08, 0.03), 0.0],
			[0.85, "shout", Vector3(0.02, -0.08, 0.03), Vector3(0.02, -0.08, 0.03), 0.7]
		]
	],
	14:
	[
		[],
		[
			[0.0, "grasp", Vector3(0.05, 0.12, 0), Vector3(0.05, 0.12, 0), -0.6],
			[0.5, "shout", Vector3(0.02, -0.15, 0.04), Vector3(0.02, -0.15, 0.04), 0.4],
			[1.0, "grasp", Vector3(0.06, 0.12, -0.02), Vector3(0.06, 0.12, -0.02), 0.5]
		]
	],
	15:
	[
		[
			[0.0, "swept", Vector3.ZERO, Vector3(-0.04, 0.12, 0.06), 0.4],
			[1.0, "shout", Vector3(0.05, 0.12, 0.04), Vector3(0.05, 0.12, 0.04), 0.2],
			[2.0, "push", Vector3(0, 0.02, 0), Vector3(0, 0.06, 0.02), 0.3]
		],
		[[0.0, "push", Vector3(0, -0.03, 0), Vector3(0, 0.01, -0.01), 0.4]]
	],
	16:
	[
		[
			[0.0, "heart", Vector3(0.02, 0.02, 0), Vector3(0.02, 0.02, 0), -0.4],
			[0.45, "shout", Vector3(0.02, 0.02, 0.05), Vector3(0.02, 0.02, 0.05), 0.4]
		],
		[[0.0, "shout", Vector3(0.24, 0.03, 0.06), Vector3(0.24, 0.03, 0.06), 0.7]]
	],
	17:
	[
		[],
		[
			[0.0, "press", Vector3(0.03, -0.05, 0), Vector3(0.03, -0.05, 0), 0.5],
			[0.25, "press", Vector3(0, -0.05, 0), Vector3(0, -0.05, 0), -0.4]
		]
	]
}
const HOLDS := {
	1: 1.0,
	2: 0.7,
	3: 1.0,
	4: 0.6,
	5: 0.7,
	6: 0.9,
	7: 1.0,
	8: 1.0,
	9: 1.4,
	10: 0.6,
	11: 0.9,
	12: 0.6,
	13: 1.0,
	14: 1.5,
	15: 6.0,
	16: 0.8,
	17: 0.6
}  # seconds the hands stay after it was let go


func _skill(x: float) -> void:
	var id := floori(x / SPAN)
	var t := x - id * SPAN
	if t >= RITES:
		_rite(id, t - RITES)
		return
	var all: Array = SKILLS[id][1 if t >= RELEASED or SKILLS[id][0].is_empty() else 0]
	t -= RELEASED if t >= RELEASED else 0.0
	var i := 0
	while i < all.size() - 1 and t >= all[i + 1][0]:
		i += 1
	var a: Array = all[i]
	var k := smoothstep(0.0, 0.18, t - a[0])
	var before: Array = all[maxi(i - 1, 0)]
	pose(a[1])
	_strain = 0.35 + 0.35 * smoothstep(0.5, 2.0, t)
	for s in 2:
		both[s].push = (before[2 + s] as Vector3).lerp(a[2 + s], k)
		both[s].open = lerpf(before[4], a[4], k)


# Only the beginning of a series, quicker or slower, never two of them mixed: so every moment is one that was tested, and no hand crosses the other
func _rite(id: int, t: float) -> void:
	var book: String = BOOKS[WHICH[id - 1]]
	var closes: Array = SERIES if book == "mul" else CALL_SERIES
	var each := Desert.word(id)
	var k := mini(floori(t / each), Desert.words(id).size() - 1)
	var u := clampf(t / each - k, 0.0, 1.0)
	seal(lerpf(closes[k - 1] if k else 0.0, closes[k], u * u * (3.0 - 2.0 * u)), book)


# The void (hom/hom.gd): the right palm toward the thing, the word on its back before the eyes. x: how far the void stands open before them, then the hand keeps to the side
func _void(x: float) -> void:
	pose("void")
	_strain = 0.25 + 0.25 * x
	both[1].push = Vector3(0.085 + 0.13 * x, -0.035 - 0.085 * x, 0.03 * x)


# The gravest words, "rin rag", wake, Wrath! (words/wake.gd). From CALLS: seconds y of all five seals; at SEALS the hands wait, ready;
# from SPEAKS the first word is written between them, one second; from RISES: seconds since the first thrust threw it into the sky. The moments of the sky hang on the same numbers
const CALLS := 10.0
const SPEAKS := 4.0
const CALL_SERIES := [0.50, 1.05, 1.60, 2.15, 2.80]  # sky over earth, window, a fist on the palm, shard, horns
const RISES := 6.0
const HUSH := 1.0  # the world falls silent
const GRIPS := 1.75  # the hands close on the air, high up
const DRAGS := 2.1  # and haul the clouds down
const SECOND := 3.5  # the second thrust: "rag"
const DONE := 4.5  # and the hands sink
const WIELDS := 16.0  # to 17: the lightning is theirs, and how far the hand is up that calls the next bolt
const FALLS := 18.0  # and seconds since they let go: the hand comes down
const SLAMS := 0.92  # here, a blink before the bolt
const STIFF := 12.0  # the storm is over: they come up once more, and one sees them turn to stone


func _wield(y: float) -> void:
	pose("grasp")
	var right := both[1]
	var left := both[0]
	if y < FALLS:
		var up := clampf(y - WIELDS, 0.0, 1.0)
		_strain = 0.15 + 0.45 * up
		right.push = Vector3(0.045 + 0.02 * up, -0.055 + 0.165 * up, 0.01)
		right.open = 0.15 - 0.45 * up
		left.push = Vector3(0.035, -0.085 - 0.01 * up, 0.02)
		left.open = 0.2
		return
	var s := y - FALLS
	var fist := smoothstep(0.10, 0.60, s) * (1.0 - smoothstep(SLAMS, SLAMS + 0.12, s))  # it closes on the bolt, and pulls it down
	var down := smoothstep(SLAMS - 0.14, SLAMS, s) * (1.0 - smoothstep(SLAMS + 0.12, 1.24, s))
	_strain = 0.2 + 0.8 * fist
	var blow := _blow(s - SLAMS - 0.10, 0.05, 0.14)
	var rest := smoothstep(SLAMS + 0.12, 1.24, s)
	right.push = Vector3(0.065 - 0.03 * down, lerpf(0.11 + 0.02 * fist, -0.055, rest) - 0.24 * down + 0.012 * blow, 0.01 - 0.075 * down)
	right.open = -0.95 * fist + 0.9 * down
	left.push = Vector3(0.035 + 0.01 * blow, -0.09, 0.02 + 0.015 * blow)
	left.open = 0.2 + 0.3 * blow


func _call(y: float) -> void:
	if y >= WIELDS:
		_wield(y)
		return
	if y >= STIFF:
		pose("grasp")
		_strain = 0.45 * (1.0 - smoothstep(STIFF, STIFF + 1.4, y))  # they tremble, slower and slower, and then nothing moves any more
		for h in both:
			h.push = Vector3(0.0, -0.015, 0.02)
			h.open = 0.25
		return
	if y < SEALS - 0.002:
		seal(y, "rin_rag")
		return
	if y < SPEAKS:
		_cast(READY)
		return
	if y < RISES:
		var w := y - SPEAKS
		pose("press")
		_strain = 0.35 + 0.4 * smoothstep(0.2, 1.0, w)
		for h in both:
			h.push = Vector3(0.014 * w, -0.045 * smoothstep(0.0, 0.8, w), 0.055 * w)  # they sink a little: a swing for the throw upward
		return
	var s := y - RISES
	if s < 0.42:  # up
		pose("push")
		_strain = 0.3
		var blow := _blow(s - 0.08, 0.07, 0.15)
		for h in both:
			h.push = Vector3(0.012, 0.105 * smoothstep(0.0, 0.10, s), 0.02 * blow)
			h.open = 0.75
		return
	if s < SECOND:
		pose("grasp")
		var grip := smoothstep(GRIPS, GRIPS + 0.2, s)
		var haul := smoothstep(DRAGS, SECOND - 0.15, s)
		var up := lerpf(0.02, 0.125, smoothstep(1.15, GRIPS, s))
		_strain = lerpf(0.12, 1.0, grip)
		for i in 2:
			var h := both[i]
			var turns := 0.5 + 0.5 * sin(s * 9.0 + PI * i)  # hand over hand it gives way, never evenly
			h.push = Vector3(0.022 * grip - 0.018 * haul, up - (0.185 + 0.018 * turns) * haul, 0.040 * haul + 0.012 * grip * turns)
			h.open = lerpf(0.35, -0.95, grip)
		return
	if s < SECOND + 0.40:
		pose("push")
		_strain = 0.4
		var blow := _blow(s - SECOND - 0.09, 0.06, 0.16)
		for h in both:
			h.push = Vector3(0.012 * blow, 0.055 + 0.01 * blow, 0.034 * blow)
			h.open = 0.55
		return
	pose("grasp" if s < DONE else "away")
	if s < DONE:
		_strain = 0.5 * (1.0 - smoothstep(SECOND + 0.4, DONE, s))
		for h in both:
			h.push = Vector3(0.0, -0.06 * smoothstep(SECOND + 0.4, DONE, s), 0.0)


# "tak mor", break the land! (words/rift.gd). The same order as above: seals, the first word, and from RISES the seconds since the first thrust
const RIFTS := 32.0


func _rift(y: float) -> void:
	if y < SEALS - 0.002:
		seal(y, "tak_mor")
		return
	if y < SPEAKS:
		_cast(READY)
		return
	if y < RISES:
		var w := y - SPEAKS
		pose("press")
		_strain = 0.35 + 0.4 * smoothstep(0.2, 1.0, w)
		for h in both:
			h.push = Vector3(0.014 * w, 0.035 * smoothstep(0.0, 0.9, w), 0.050 * w)  # up: a swing for the thrust into the ground
		return
	var s := y - RISES
	if s < 0.42:  # down
		pose("push")
		_strain = 0.35
		var blow := _blow(s - 0.10, 0.05, 0.13)
		for h in both:
			h.push = Vector3(0.015, -0.115 * smoothstep(0.0, 0.10, s) + 0.016 * blow, 0.012 * blow)
			h.open = 0.5
		return
	if s < 2.0:  # low, like claws; then they have the edge of the land, and pull it apart
		pose("grasp")
		var grip := smoothstep(0.95, 1.10, s)
		var pull := smoothstep(1.05, 1.90, s)
		_strain = lerpf(0.10, 1.0, grip)
		for i in 2:
			var h := both[i]
			var turns := 0.5 + 0.5 * sin(s * 11.0 + PI * i)
			h.push = Vector3(0.020 + (0.085 + 0.012 * turns) * pull, -0.085 + 0.035 * pull, -0.020 + 0.030 * pull)
			h.open = lerpf(0.55, -0.80, grip)
		return
	if s < 2.42:  # forward: there it runs
		pose("push")
		_strain = 0.45
		var blow := _blow(s - 2.09, 0.06, 0.18)
		for h in both:
			h.push = Vector3(0.012 * blow, -0.015 + 0.014 * blow, 0.038 * blow)
			h.open = 0.6
		return
	pose("grasp" if s < 3.5 else "away")
	if s < 3.5:
		_strain = 0.5 * (1.0 - smoothstep(2.4, 3.5, s))
		for h in both:
			h.push = Vector3(0.0, -0.06 * smoothstep(2.4, 3.5, s), 0.0)


# "rag mulu", Wrath does not sleep! (words/ward.gd). The same order again
const WARDS := 44.0


func _ward(y: float) -> void:
	if y < SEALS - 0.002:
		seal(y, "rag_mulu")
		return
	if y < SPEAKS:
		_cast(READY)
		return
	if y < RISES:
		var w := y - SPEAKS
		pose("press")
		_strain = 0.35 + 0.4 * smoothstep(0.2, 1.0, w)
		for h in both:
			h.push = Vector3(0.014 * w, 0.0, -0.060 * smoothstep(0.0, 0.9, w))  # away from them: a swing for the thrust against their own chest
		return
	var s := y - RISES
	if s < 1.50:  # against the chest; then their own God Shard comes out between the hands
		pose("heart")
		var blow := _blow(s, 0.10, 0.20)
		_strain = 0.35 * smoothstep(0.5, 1.5, s)
		for h in both:
			h.push = Vector3(0.0, 0.055 * smoothstep(0.3, 1.2, s) + 0.02 * blow, 0.105 * blow)
			h.open = 0.35 * smoothstep(0.4, 1.0, s)
		return
	if s < 2.55:  # they close on it, it resists, and breaks at 1.98
		pose("heart")
		var crush := smoothstep(1.50, 1.94, s) * (1.0 - smoothstep(1.97, 2.01, s))
		var free := _blow(s - 1.98, 0.07, 0.35)
		_strain = lerpf(0.25, 1.0, crush)
		for i in 2:
			var h := both[i]
			var shudder := 0.006 * crush * Vector3(0.0, sin(s * 118.0), 0.7 * sin(s * 97.0))  # both the same way: they stay together
			h.push = Vector3(-0.026 * crush + 0.062 * free, 0.055 + 0.022 * free, 0.015 * crush + 0.03 * free) + shudder
			h.open = 0.35 - 0.9 * crush + 0.6 * free
		return
	if s < 3.05:  # the arms open wide
		pose("push")
		_strain = 0.45
		var wide := smoothstep(2.55, 2.72, s)
		var blow := _blow(s - 2.66, 0.06, 0.18)
		for h in both:
			h.push = Vector3(0.150 * wide + 0.045 * blow, 0.015 + 0.045 * blow, 0.045 * blow)
			h.open = 0.75
		return
	pose("grasp" if s < 3.7 else "away")
	if s < 3.7:
		_strain = 0.45 * (1.0 - smoothstep(3.0, 3.7, s))
		var sink := smoothstep(3.0, 3.7, s)
		for h in both:
			h.push = Vector3(0.115 * (1.0 - sink), -0.06 * sink, 0.0)


# "take", break, all of you! (words/many.gd). From MANY: seconds of its seal, as with "tak"; 1 to 2: how far it is charged; from 2.5 the seconds since they began to sweep
const MANY := 56.0


func _many(y: float) -> void:
	if y < SEALED:
		seal(minf(y, 0.45) if y < LIFTS else 0.45 - (y - LIFTS) * UNDONE, "take")
		return
	var right := both[1]
	if y < 2.4:  # the hand is drawn across, and trembles more the fuller it is
		var c := clampf(y - 1.0, 0.0, 1.0)
		pose("fan")
		_strain = 0.20 + 0.60 * c * c
		right.push = Vector3(-0.022 * c, 0.010 * c, 0.045 * c)
		return
	var s := y - 2.5
	if s < 0.36:
		pose("swept")
		_strain = 0.3
		right.push = Vector3(0.035, 0.0, -0.02) * _blow(s - 0.06, 0.08, 0.12)
		return
	pose("grasp")
	_strain = 0.2
	right.push = Vector3(0.05, -0.05, 0.0) * (1.0 - smoothstep(0.36, 0.62, s))


# "taki", it will break (words/later.gd). The same order as "take"
const LATER := 60.0


func _later(y: float) -> void:
	if y < SEALED:
		seal(minf(y, 0.45) if y < LIFTS else 0.45 - (y - LIFTS) * UNDONE, "taki")
		return
	var right := both[1]
	if y < 2.4:  # the palm hangs over the land and holds it down: it wants out
		var c := clampf(y - 1.0, 0.0, 1.0)
		pose("bury")
		_strain = 0.15 + 0.65 * c * c
		right.push = Vector3(0.0, 0.028 * c, 0.030 * c)
		return
	var s := y - 2.5
	if s < 0.42:  # and presses it in
		pose("buried")
		_strain = 0.35
		right.push = Vector3(0.0, -0.035, -0.015) * _blow(s - 0.16, 0.10, 0.14)
		return
	pose("grasp")
	_strain = 0.15
	right.push = Vector3(0.02, -0.05, 0.0) * (1.0 - smoothstep(0.42, 0.62, s))


# "taku", do not break! (words/guard.gd). From KEEPS: seconds of its seal; 1 to 2: how long the forearms have been crossed again; 2 to 2.4: seconds since a blow was caught; from 2.5 since they let go; from 3.5 since it broke
const KEEPS := 64.0


func _keeps(y: float) -> void:
	if y < SEALED:
		seal(minf(y, 0.45) if y < LIFTS else 0.45 - (y - LIFTS) * UNDONE, "taku")
		return
	if y < 2.4:  # the same way as in the seal, twice as fast. A blow drives both arms back, both alike
		var x := 0.45 if y >= 2.0 else minf(OPENS + (y - 1.0) * 1.6, 0.45)
		seal(x, "taku")
		var back := _blow(y - 2.0, 0.03, 0.09) if y >= 2.0 else 0.0
		var held := smoothstep(0.36, 0.45, x)
		for h in both:
			var way := Vector3(0.0, -0.045 * held - 0.012 * back, 0.055 * back)
			h.to_place += way
			h.to_elbow += way
		return
	var broke := y >= 3.5
	var s := y - (3.5 if broke else 2.5)
	if s < 0.09:  # apart, the way they came
		seal(0.45 - s * 2.3, "taku")
		return
	if s < 0.40:  # the arms are flung open
		pose("push")
		_strain = 0.4
		var wide := smoothstep(0.09, 0.18, s)
		var blow := _blow(s - 0.12, 0.05, 0.14)
		for h in both:
			h.push = (
				Vector3(0.13 * wide + 0.04 * blow, 0.05 * blow, 0.11 * wide + 0.05 * blow)
				if broke
				else Vector3(0.10 * wide, 0.02, -0.03 * blow)
			)
			h.open = 0.7 * wide
		return
	pose("grasp")
	_strain = 0.2
	for h in both:
		h.push = Vector3(0.07, -0.04, 0.0) * (1.0 - smoothstep(0.40, 0.62, s))


# "gar", burn! (words/fire.gd). The same order as "take". Its seal does not run back: the hand strikes the match over the back of the other and is through
const FIRES := 72.0
const GUIDES := 0.42  # seconds after letting go: here the arm stays stretched out as long as they lead the fire (words/fire.gd)


func _burns(y: float) -> void:
	if y < SEALED:
		seal(y, "gar")
		return
	var right := both[1]
	var left := both[0]
	if y < 2.4:  # the fire grows between them and pushes them apart
		var c := clampf(y - 1.0, 0.0, 1.0)
		pose("press")
		_strain = 0.18 + 0.55 * c * c
		right.push = Vector3(0.010 * c, 0.030 * c, 0.050 * c)
		left.push = Vector3(0.010 * c, -0.018 * c, 0.035 * c)
		return
	var s := y - 2.5
	if s < 0.07:  # a swing
		pose("press")
		_strain = 0.4
		right.push = Vector3(0.03, 0.095, 0.07)
		left.push = Vector3(0.04, -0.04, 0.03)
		return
	if s < GUIDES + 0.02:  # and out over the land; there it stays, and trembles under the pull
		pose("lash")
		_strain = 0.45
		right.push = Vector3(0.0, 0.020, 0.030) * _blow(s - 0.20, 0.05, 0.13)
		return
	pose("grasp")
	_strain = 0.15
	right.push = Vector3(0.02, -0.05, 0.0) * (1.0 - smoothstep(GUIDES + 0.02, 0.62, s))


# "ren", speak! (words/voice.gd). The same order as "take"
const VOICES := 80.0
const SWINGS := 0.09  # seconds after letting go: from here the hands come down
const SPOKEN := 0.78  # seconds from letting go until the hands are free again


func _voice(y: float) -> void:
	if y < SEALED:
		seal(minf(y, 0.45) if y < LIFTS else 0.45 - (y - LIFTS) * UNDONE, "ren")
		return
	if y < 2.4:  # the breath: both hands lift the word, higher and higher
		var c := clampf(y - 1.0, 0.0, 1.0)
		pose("breath")
		_strain = 0.15 + 0.60 * c * c
		for h in both:
			h.push = Vector3(0.012 * c, 0.105 * c * c, 0.030 * c)
		return
	var s := y - 2.5
	if s < SWINGS:  # the last gasp, all the way up
		pose("breath")
		_strain = 0.8
		for h in both:
			h.push = Vector3(0.0, 0.20, 0.02)
		return
	if s < 0.56:  # and down: both palms strike it into the ground (voice.gd, GASP)
		pose("slam")
		_strain = 0.45 * _blow(s - 0.22, 0.03, 0.2)
		return
	pose("grasp")
	_strain = 0.15
	for h in both:
		h.push = Vector3(0.04, -0.05, 0.0) * (1.0 - smoothstep(0.56, SPOKEN, s))


# How strongly the seal of a word glows, y seconds after the hands began
static func spark(y: float) -> float:
	return smoothstep(0.38, 0.46, y) * exp(-maxf(y - 0.46, 0.0) * 4.0)


func _struggle(t: float, holds: int) -> void:
	var y := t + (SKIPS if holds else 0.0)
	var works := t > 0.0
	pose("grasp" if works and y < PRESSES else "press")
	var wide := 0.026 * (1.0 - exp(-maxf(holds + (0.0 if works else -1.0), 0.0) / 3.2))  # the own God Shard grows
	_strain = 0.35
	if not works:
		for h in both:
			h.push.x = wide
		return
	# they haul until it breaks out, and then it is suddenly light
	var haul := smoothstep(0.1, BREAKS_OUT, y) * (1.0 - smoothstep(BREAKS_OUT, BREAKS_OUT + 0.08, y))
	var free := _blow(y - BREAKS_OUT, 0.10, 0.35)
	_strain = maxf(0.3, haul)
	_strain = maxf(_strain, 0.85 * smoothstep(4.0, 7.4, y))
	_strain = maxf(_strain, smoothstep(PRESSES, 10.5, y))
	_strain = lerpf(_strain, 0.38, smoothstep(ONE, ONE + 0.9, y))
	var crush := smoothstep(CRUSH, ONE - 0.08, y) * (1.0 - smoothstep(ONE - 0.02, ONE + 0.04, y))
	var one := _blow(y - ONE, 0.09, 0.42)
	var petals := 0.0  # a further shard: until it closes, their own stands open like a blossom, and the hands stay outside its petals
	if holds:
		petals = (0.045 + 1.6 * wide) * smoothstep(PRESSES - 0.7, PRESSES, y) * (1.0 - smoothstep(CRUSH, ONE - 0.05, y))
		petals += 3.4 * wide * smoothstep(3.0, 4.5, y) * (1.0 - smoothstep(PRESSES - 0.7, PRESSES, y))
	for i in 2:
		var h := both[i]
		var out := petals + wide * smoothstep(PRESSES - 0.4, PRESSES + 0.6, y) + 0.055 * one - 0.020 * crush
		var up := 0.030 * free + 0.018 * one
		var near := 0.030 * haul + 0.050 * free + 0.045 * one
		var open := 0.8 * free + 1.0 * one - 0.7 * haul - 0.8 * crush
		for k in SURGES.size():  # one hand gives way more than the other, in turns
			var weak := 1.0 if k % 2 == i else 0.6
			var drag := _blow(y - SURGES[k], 0.22, 0.38) * weak
			var heave := _blow(y - SURGES[k] - 0.75, 0.40, 0.45)
			near += 0.036 * heave - 0.050 * drag
			out += 0.014 * drag
			open += 0.7 * drag - 0.5 * heave
		for k in RESISTS.size():
			var weak := 1.0 if k % 2 == i else 0.45
			var hit := _blow(y - RESISTS[k], 0.11, 0.24) * weak * (0.8 + 0.12 * k)
			out += 0.030 * hit
			near += 0.012 * hit
			open += 0.75 * hit
		h.push = Vector3(out, up, near)
		h.open = clampf(open, -1.0, 1.0)


# How strongly the last seal still glows: up at once when it closes, then it fades. Each one is stronger than the one before
static func flare(x: float, times := SERIES) -> float:
	var out := 0.0
	for i in times.size():
		var since: float = x - times[i]
		if since > -0.05:
			out = maxf(out, (0.45 + 0.11 * i) * smoothstep(-0.05, 0.03, since) * exp(-maxf(since, 0.0) * 3.4))
	out = maxf(out, 0.9 * smoothstep(2.85, 3.12, x))  # the hands pull, and tear it open
	out *= 1.0 - smoothstep(3.12, SEALS, x)
	return maxf(out, 0.42 * smoothstep(WRITES + 0.1, PUSHES, x) * (1.0 - smoothstep(PUSHES + 0.02, PUSHES + 0.16, x)))  # the word lights up the hands


# The stone, when the word strikes it
static func struck(x: float) -> float:
	return _blow(x - STRIKES, 0.05, 0.30)


# The series, x seconds after it has begun. It may stop at any moment and run back: every moment was tested by itself
func seal(x: float, word := "mul") -> void:
	if series != books[word]:
		series = books[word]
		_clip = false
	if not _clip:
		_into = 0.0 if x < 0.2 or x > 3.4 else 1.0  # a friend who comes into sight in the middle of it is there at once: on the way the hands could meet
	_clip = true
	now = "seals"
	_read(clampf(x, 0.0, SEALS) * RATE)
	# under the strain of the last one both hands tremble, as one: so they do not rub through each other
	var strain := smoothstep(2.78, 3.0, x) * (1.0 - smoothstep(3.02, 3.08, x)) * 0.0011 * float(word == "mul")
	if strain > 0.0:
		var way := Vector3(sin(x * 71.0), sin(x * 83.0 + 1.0), 0) * strain
		for h in both:
			h.to_place += way * Vector3(h.s, 1, 1)


func work(x: float, thing: String) -> void:  # both hands make a thing, x seconds after they began
	if now != thing or series != works[thing]:
		series = works[thing]
		_into = 0.0
	_clip = true
	now = thing
	_read(x * RATE)
	if chests.has(thing):
		var c: PackedFloat32Array = chests[thing]
		var at := clampf(x * RATE, 0.0, c.size() / 3.0 - 1.001)
		var k := int(at)
		chest = Vector3(c[k * 3], c[k * 3 + 1], c[k * 3 + 2]).lerp(Vector3(c[k * 3 + 3], c[k * 3 + 4], c[k * 3 + 5]), at - k)
	if bodies.has(thing):
		var c: PackedFloat32Array = bodies[thing]
		var at := clampf(x * RATE, 0.0, c.size() / 6.0 - 1.001)
		var o := int(at) * 6
		var u := at - int(at)
		hips = Vector3(c[o], c[o + 1], c[o + 2]).lerp(Vector3(c[o + 6], c[o + 7], c[o + 8]), u)
		hips_turn = Vector3(c[o + 3], c[o + 4], c[o + 5]).lerp(Vector3(c[o + 9], c[o + 10], c[o + 11]), u)
	if gives > 0.0:
		var h := both[0]
		var r: PackedFloat32Array = poses.push.hands[0]
		h.to_place = h.to_place.lerp(Vector3(r[0], r[1], r[2]) + Vector3(0.085, -0.035, 0.0), gives)
		h.to_turn = h.to_turn.slerp(Quaternion(r[3], r[4], r[5], r[6]).normalized(), gives)
		h.to_elbow = h.to_elbow.lerp(Vector3(r[7], r[8], r[9]), gives)
		for f in 5:
			h.to[f] = h.to[f].lerp(Vector4(r[10 + 4 * f], r[11 + 4 * f], r[12 + 4 * f], r[13 + 4 * f]), gives)
		h.to_cup = lerpf(h.to_cup, r[30], gives)


func _read(at: float) -> void:  # the moment number at of the series
	@warning_ignore("integer_division")
	var k := mini(int(at), series.size() / (2 * ROW) - 2)
	for i in 2:
		var h := both[i]
		var o := (k * 2 + i) * ROW
		var u := at - k
		var n := func(j: int) -> float: return lerpf(series[o + j], series[o + j + 2 * ROW], u)
		h.to_place = Vector3(n.call(0), n.call(1), n.call(2))
		var a := Quaternion(series[o + 3], series[o + 4], series[o + 5], series[o + 6])
		var b := Quaternion(series[o + 2 * ROW + 3], series[o + 2 * ROW + 4], series[o + 2 * ROW + 5], series[o + 2 * ROW + 6])
		if a.dot(b) < 0.0:
			b = -b
		h.to_turn = (a * (1.0 - u) + b * u).normalized()
		h.to_elbow = Vector3(n.call(7), n.call(8), n.call(9))
		for f in 5:
			h.to[f] = Vector4(n.call(10 + 4 * f), n.call(11 + 4 * f), n.call(12 + 4 * f), n.call(13 + 4 * f))
		h.to_cup = n.call(30)


func step(dt: float) -> void:
	dt = minf(dt, 0.05)
	_time += dt
	for h in both:  # no two hands tremble alike
		var a := _strain * _strain if not _clip else 0.0
		var q := _time + h.s * 3.7
		h.shake = Vector3(sin(q * 57.0) + 0.6 * sin(q * 83.0), sin(q * 64.0) + 0.6 * sin(q * 41.0), 0.5 * sin(q * 49.0)) * 0.0014 * a
		h.nerve = (sin(q * 71.0) + sin(q * 53.0 + 1.0)) * 1.1 * a
	if _clip:
		_into = minf(_into + dt / 0.15, 1.0)
		for h in both:
			_go(h, _into if _into < 1.0 else 1.0)
			_write(h)
		return
	var n := maxi(1, ceili(dt / 0.006))
	for h in both:
		for i in n:
			_spring(h, dt / n)
		_write(h)
		_wall(h)


# A hand that swings beyond its goal must not swing into the other one: between them stands a wall that no finger passes
func _wall(h: Hand) -> void:
	var near := WALL
	for b in h.bones:
		near = minf(near, b.origin.x * h.s)
	for k in 5:
		var end: int = FIRST[k] + 2
		near = minf(near, (h.bones[end] * ((tips[DIG[k]] - heads[end]) * Vector3(h.s, 1, 1))).x * h.s)
	if near < WALL:
		h.place.x += WALL - near
		h.speed.x = maxf(h.speed.x, 0.0)
		_write(h)


func _go(h: Hand, u: float) -> void:
	h.place = h.place.lerp(h.to_place, u)
	h.elbow = h.elbow.lerp(h.to_elbow, u)
	h.turn = h.turn.slerp(h.to_turn, u) if u < 1.0 else h.to_turn
	h.cup = lerpf(h.cup, h.to_cup, u)
	h.speed = Vector3.ZERO
	h.spin = Vector3.ZERO
	for k in 5:
		h.at[k] = h.at[k].lerp(h.to[k], u)
		h.rush[k] = Vector4.ZERO


func _spring(h: Hand, dt: float) -> void:
	var damp := 1.55 * sqrt(h.arm)  # 2 would be without any swing beyond the goal
	var breath := sin(_time * 1.7 + h.s) * 0.0016 if _strain == 0.0 else sin(_time * 3.1) * 0.0030
	var goal := h.to_place + h.push + Vector3(0, breath, 0)
	h.speed += ((goal - h.place) * h.arm - h.speed * damp) * dt
	h.place += h.speed * dt
	var soft := 1.0 - exp(-9.0 * dt)
	h.elbow += (h.to_elbow - h.elbow) * soft
	h.cup += (h.to_cup - h.cup) * soft
	var e := h.to_turn * Quaternion(Vector3.RIGHT, 0.17 * h.open) * h.turn.inverse()
	if e.w < 0.0:
		e = -e
	h.spin += (Vector3(e.x, e.y, e.z) * 2.0 * h.arm - h.spin * damp) * dt
	var a := h.spin.length() * dt
	if a > 1e-6:
		h.turn = (Quaternion(h.spin.normalized(), a) * h.turn).normalized()
	for k in 5:  # the little finger comes last
		var to := h.to[k] + (Vector4(0, 0, -13, -8) if k else Vector4(-9, 0, -10, -14)) * h.open
		h.rush[k] += ((to - h.at[k]) * h.finger * (1.0 - 0.09 * k) - h.rush[k] * 1.5 * sqrt(h.finger)) * dt
		h.at[k] += h.rush[k] * dt


# angles -> bones. At rest every bone lies like the hand itself, so each turn is a turn in the frame of the hand. The same sums as in tools/hands/model.py
func _write(h: Hand) -> void:
	var place := h.place + h.shake
	var l := h.turn.inverse() * (place - h.elbow).normalized()
	var bend := clampf(atan2(l.y, -l.z), -0.960, 0.960)  # the elbow is a wish: a wrist bends only so far
	var side := clampf(asin(clampf(l.x, -1.0, 1.0)), -0.593, 0.384)
	var fore := Quaternion(Vector3.FORWARD, Vector3(sin(side), cos(side) * sin(bend), -cos(side) * cos(bend)))
	var b := h.bones
	b[1] = Transform3D(Basis(h.turn), place)
	b[0] = Transform3D(Basis(h.turn * fore), place - h.turn * fore * (heads[1] - heads[0]))
	b[19] = Transform3D(Basis(h.turn * fore.slerp(Quaternion.IDENTITY, 0.5)), place + h.turn * arc(fore))
	b[11] = on(b, 11, Quaternion(Vector3.BACK, -deg_to_rad(h.cup * 0.45)))
	b[15] = on(b, 15, Quaternion(Vector3.BACK, -deg_to_rad(h.cup)))
	for k in 5:
		var o: int = FIRST[k]
		var a := h.at[k] + Vector4(0, 0, h.nerve, h.nerve * 0.6)
		var root := Quaternion(Vector3.UP, -deg_to_rad(a.y)) * Quaternion(axes[k], deg_to_rad(a.x))
		if k == 0:
			var roll: float = rig.thumb_roll
			root = (
				Quaternion(Vector3.UP, deg_to_rad(a.x))
				* Quaternion(Vector3.BACK, deg_to_rad(a.y))
				* Quaternion(thumb, deg_to_rad(a.y * roll))
			)
		var turns := [root, Quaternion(axes[k], deg_to_rad(a.z)), Quaternion(axes[k], deg_to_rad(a.w))]
		for j in 3:
			b[o + j] = on(b, o + j, turns[j])
			b[19 + half.find(o + j)] = on(b, o + j, Quaternion.IDENTITY.slerp(turns[j], 0.5))
	if h.s < 0.0:
		for i in COUNT:
			var q := b[i].basis.get_rotation_quaternion()
			b[i] = Transform3D(Basis(Quaternion(q.x, -q.y, -q.z, q.w)), b[i].origin * Vector3(-1, 1, 1))


# The wrist bends in an arc, not at one point: how far the middle of it lies beside the joint, in the frame of the hand
static func arc(fore: Quaternion) -> Vector3:
	return (fore * Vector3(0, 0, ARC) - Vector3(0, 0, ARC)) * 0.5


static func on(b: Array[Transform3D], bone: int, turn: Quaternion, mirror := Vector3.ONE) -> Transform3D:
	return b[parents[bone]] * Transform3D(Basis(turn), (heads[bone] - heads[parents[bone]]) * mirror)


func tip(k: int) -> Vector3:  # the end of finger k of the right hand, the thumb is 0. In the space of the eyes
	var end: int = FIRST[k] + 2
	return both[1].bones[end] * (tips[DIG[k]] - heads[end])


func hollow(side: int) -> Vector3:  # a little over the palm, where held light lies. In the space of the eyes
	var h := both[1 if side > 0 else 0]
	return h.bones[1] * Vector3(0, -0.046, -0.064)


# ---- how the arm of the figure (character.glb) lies on this rig. This rig was made out of the figure's own hand, so the joints are the same; only the fingers are straight here.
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
