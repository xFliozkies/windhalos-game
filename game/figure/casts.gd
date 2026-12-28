extends RefCounted
# The whole body throws a word, as friends see it: feet, hips, back and head (casts.json, made by ../tools/casts/bodies.py). The hands stay what they are (gestures.gd): they go along with the chest.
# It has a clock of its own: the word has left long before the body has come to rest. The own body does not do this, or the chest would swing before the eyes.
const Gestures := preload("gestures.gd")
const WIDE := 27  # numbers of one row, COLUMNS in the tool
const PALMS := Vector3(0.13, 0.055, 0.42)  # where a palm strikes the ground: the wrist, metres from between the feet
const STEPS := 0.075  # metres a foot is lifted that goes somewhere else
const WALKS := 0.55  # so much of it the back still does while the legs walk
const GRAVE := {"rin_rag": Gestures.CALLS, "tak_mor": Gestures.RIFTS, "rag_mulu": Gestures.WARDS}  # the seals, from SPEAKS the charge, from RISES let go
const LIGHT := {"take": Gestures.MANY, "taki": Gestures.LATER, "taku": Gestures.KEEPS, "gar": Gestures.FIRES, "ren": Gestures.VOICES}  # words of the same order: from 0 the seal, 1 to 2 the charge, from 2.5 let go
const CARRIES := 0.45  # so much of the turn of the chest the hands take along
static var _words := {}  # name -> {winds, goes}: rows one after the other
static var _rate := 60.0
static var _turns: Array[Quaternion] = []  # coat and stole out of a cloth simulation (casts.bin, ../tools/casts/cloth.py): rows of all their bones
static var _places := PackedVector3Array()
static var _cloth_rate := 30.0
var carried := Transform3D.IDENTITY  # how far the chest has taken the hands along, in the space of the skeleton
var leads := Transform3D.IDENTITY  # how far the chest itself has gone: what sits in it goes along (the God Shard, life/life.gd)
var row := PackedFloat32Array()  # of this moment
var word := ""  # what the hands made ready last
var phase := ""  # "", ready, winds, goes
var _from := PackedFloat32Array()
var _to := PackedFloat32Array()
var _since := 9.0  # seconds in this phase
var _soft := 0.3  # seconds from the pose before into it
var _charge := 0.0
var _clock := 0.0
var _share := 0.0  # how much of coat and stole lies as the simulation has it
var _share_from := 0.0
var _lies: Array[Quaternion] = []  # as they lie now, and as they lay when this phase began
var _lies_at := PackedVector3Array()
var _lay: Array[Quaternion] = []
var _lay_at := PackedVector3Array()
var still := {}  # bone -> how it is turned at the beginning of standing: the cloth knows the body only so, without the sway of standing (figure.gd)
var still_hips := Vector3.ZERO
var _calls := 0.0  # rin rag: the storm is theirs, number of the hand that calls the bolts
var _jolt := -1.0  # seconds since "taku" caught a blow
var _comes := false  # out of rest into the stance
var low := PackedFloat32Array([0.0, 0.0])  # so much higher than the feet the ground is there, under the left and the right palm (net/friends.gd)
var bare := false  # for the workshop, which makes the cloth: without it, and nothing trembles


static func learn() -> void:
	if not _words.is_empty():
		return
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://figure/casts.json"))
	_rate = d.rate
	for n: String in d.words:
		_words[n] = {}
		for part: String in ["winds", "goes"]:
			var all := PackedFloat32Array()
			for r: Array in d.words[n][part]:
				all.append_array(PackedFloat32Array(r))
			_words[n][part] = all
		_words[n].cloth = d.words[n].get("cloth", [])  # [first row, rows of the charge, rows after letting go, rows of the step into the stance]
	if not FileAccess.file_exists("res://figure/casts.bin"):
		return
	_cloth_rate = d.get("cloth_rate", 30.0)
	var f := FileAccess.get_file_as_bytes("res://figure/casts.bin").to_float32_array()
	for i in range(0, f.size(), 7):
		_turns.append(Quaternion(f[i], f[i + 1], f[i + 2], f[i + 3]).normalized())
		_places.append(Vector3(f[i + 4], f[i + 5], f[i + 6]))


func _init() -> void:
	learn()
	row.resize(WIDE)
	_from.resize(WIDE)
	_to.resize(WIDE)


func rests() -> bool:
	return phase == "" and _since >= _soft


func hears(now: float, dt: float) -> void:  # the number of the word that the hands show, _cast() in gestures.gd. 0: none
	_clock += dt
	_since += dt
	var next := phase
	var made := word
	var c := 0.0
	var at := -1.0  # seconds since it was let go, if the number says so
	_calls = 0.0
	var leads_on := false  # the arm leads the fire: the body stays in the lunge
	if now <= 0.0:
		next = ""
	elif now >= Gestures.SLEEPS:  # the ritual has a clock of its own, which stands still and runs back
		made = "mul"
		next = "goes"
	elif _light(now) != "":
		made = _light(now)
		var y: float = now - LIGHT[made]
		next = "goes" if y >= 2.4 else ("winds" if y > 1.0 else "ready")
		c = y - 1.0
		_jolt = y - 2.0 if made == "taku" and y >= 2.0 and y < 2.4 else -1.0
		leads_on = made == "gar" and absf(y - 2.5 - Gestures.GUIDES) < 0.01
	elif now >= Gestures.CALLS:
		made = _grave(now)
		var y: float = now - GRAVE.get(made, 0.0)
		if y >= Gestures.RISES:
			next = "goes"
			at = y - Gestures.RISES
		else:
			next = "winds" if y >= Gestures.SPEAKS else "ready"
			c = y - Gestures.SPEAKS
		if y >= Gestures.STIFF:  # the storm is theirs, and then it is over
			next = "ready"
			at = -1.0
			_calls = y
	elif now >= Gestures.GATHERS:
		made = "tak"
		next = "ready"
	elif absf(now - Gestures.READY) < 0.01:
		next = "ready" if phase == "" else phase
		if phase == "winds":  # put away, or it was so short that nothing was seen of it
			next = "ready"
	elif now > 1.0 and now <= 2.0:
		next = "goes"
	elif now <= 1.0:
		next = "winds"
		c = now
	if not _words.has(made):
		next = ""
	if made != "mul" and at < 0.0 and next == "goes" and phase == "goes" and _since > 0.9 and absf(now - Gestures.READY) > 0.01:  # thrown again so quickly that nothing lay between
		phase = "winds"
	if phase == "goes" and next != "winds" and next != "" and made == word and _since < about(word):
		next = "goes"
	if next != phase or made != word:
		_from = row.duplicate()
		_share_from = _share
		_comes = next == "ready" and rests()
		_lay = _lies.duplicate()
		_lay_at = _lies_at.duplicate()
		_soft = {"": 0.55, "ready": 0.55, "winds": 0.30, "goes": 0.4 if made == "mul" else 0.07}[next]
		_since = 0.0
		phase = next
		word = made
	if at >= 0.0 and absf(at - _since) > 0.2:  # whoever comes later sees it from here on
		_since = at
	if phase == "goes" and word == "mul":
		_since = now - Gestures.SLEEPS
	if leads_on:
		_since = minf(_since, Gestures.GUIDES)
	_charge = clampf(c, 0.0, 1.0)
	_pose()
	if bare or rests():
		_share = 0.0
		leads = Transform3D.IDENTITY
	else:
		var all := 1.0 if _simulated() else 0.0
		_share = lerpf(_share_from, all, smoothstep(0.0, 0.22 if _comes else _soft, _since))


static func _grave(now: float) -> String:  # which of the gravest words this number belongs to, or none
	for n: String in GRAVE:
		if now >= GRAVE[n] and now < GRAVE[n] + (Gestures.RIFTS - Gestures.CALLS if n == "rin_rag" else 11.0):
			return n
	return ""


static func _light(now: float) -> String:  # which of them this number belongs to, or none
	for n: String in LIGHT:
		if now >= LIGHT[n] and now < LIGHT[n] + 4.0:
			return n
	return ""


func _simulated() -> bool:
	return phase != "" and not _words[word].cloth.is_empty()


static func about(name_: String) -> float:  # seconds from letting go until the body has come to rest
	return (_words[name_].goes.size() / float(WIDE) - 1.0) / _rate


func _pose() -> void:
	if phase == "":
		_to.fill(0.0)
	else:
		var part: PackedFloat32Array = _words[word]["goes" if phase == "goes" else "winds"]
		var many := part.size() / float(WIDE)
		var at := 0.0
		if phase == "goes":
			at = _since * _rate
		elif phase == "winds":
			at = _charge * (many - 1.0)
		at = clampf(at, 0.0, many - 1.001)
		var o := int(at) * WIDE
		for i in WIDE:
			_to[i] = lerpf(part[o + i], part[o + WIDE + i], at - int(at))
	var u := smoothstep(0.0, 1.0, _since / _soft)
	for i in WIDE:
		row[i] = lerpf(_from[i], _to[i], u)
	for k in 2:  # a foot does not slide to where it is wanted: it steps, first the left one, then the right one
		var o := 12 + 5 * k
		var far := Vector2(_to[o] - _from[o], _to[o + 2] - _from[o + 2]).length()
		if far < 0.03 or _since >= _soft:
			continue
		var v := clampf(_since / _soft * 2.0 - k, 0.0, 1.0)
		for i in 5:
			row[o + i] = lerpf(_from[o + i], _to[o + i], smoothstep(0.0, 1.0, v))
		row[o + 1] += sin(PI * v) * minf(STEPS, far * 0.4)
	if phase == "winds" and not bare:  # the word is hard to hold
		var hard := _charge * _charge
		row[6] += sin(_clock * 41.0) * 0.55 * hard
		row[7] += sin(_clock * 53.0 + 1.0) * 0.45 * hard
		row[1] += sin(_clock * 47.0) * 0.0012 * hard
	if phase == "winds" and _jolt >= 0.0:  # the blow goes through the whole body
		var blow := smoothstep(0.0, 0.05, _jolt) * (1.0 - smoothstep(0.08, 0.36, _jolt))
		row[2] -= 0.045 * blow
		row[1] -= 0.02 * blow
		row[7] -= 7.0 * blow
	elif phase == "ready" or phase == "goes" and word == "mul" and not bare:  # a calm breath
		row[7] += sin(_clock * 1.9) * 0.7 * u
	if _calls >= Gestures.FALLS:  # the bolt is pulled down with the whole back
		var s := _calls - Gestures.FALLS
		var draws := smoothstep(0.10, 0.60, s) * (1.0 - smoothstep(Gestures.SLAMS - 0.12, Gestures.SLAMS, s))
		var slams := smoothstep(Gestures.SLAMS - 0.12, Gestures.SLAMS, s) * (1.0 - smoothstep(1.0, 1.24, s))
		row[7] += 20.0 * slams - 9.0 * draws
		row[6] += 10.0 * slams - 8.0 * draws
		row[1] -= 0.09 * slams


func _three(k: int) -> Vector3:
	return Vector3(row[k], row[k + 1], row[k + 2])


static func _turned(v: Vector3) -> Basis:  # degrees: to its left, forward, over
	return Basis.from_euler(Vector3(deg_to_rad(v.y), deg_to_rad(v.x), deg_to_rad(v.z)))


func hand(side: int) -> Vector3:  # so much farther ahead, in the space of the eyes. 0 left, 1 right
	return Vector3(row[26] * (1.0 if side == 1 else -1.0), row[24], -row[22 + side])


func grounds(firm: float) -> float:  # 1: the palms are on the ground. Only of feet that stand still
	return row[25] * firm


func palm(side: int) -> Transform3D:  # there, in the space of the skeleton: flat, the fingers ahead and a little inward
	var m := 1.0 if side == 0 else -1.0
	return Transform3D(Basis(Vector3.UP, PI - 0.16 * m), Vector3(PALMS.x * m, PALMS.y + low[side], PALMS.z))


func pose(s: Skeleton3D, a: SkeletonModifier3D) -> void:  # before the arms are moved
	carried = Transform3D.IDENTITY
	leads = Transform3D.IDENTITY
	if rests():
		return
	var firm: float = a.stands
	var chest: int = a._bone(s, "UpperChest")
	var untouched := s.get_bone_global_pose(chest)
	if covers(firm) > 0.0:
		_calms(s, a, covers(firm))
	var much := lerpf(WALKS, 1.0, firm)
	var before := s.get_bone_global_pose(chest)
	var loose := covers(firm) < 1.0  # else every bone of coat and stole is set in cloth() anyway
	var hung := {}
	if loose:
		for n: String in a._stole.bones:
			hung[n] = s.get_bone_global_pose(a._bone(s, n)).orthonormalized()
	if firm > 0.0:
		_legs(s, a, firm, loose)
	var hips := _turned(_three(3) * firm)
	var back := _turned(_three(6) * much)
	var by := (back * hips.inverse()).get_rotation_quaternion()
	for n: String in ["Spine", "Chest", "UpperChest"]:
		a._bend(s, n, Basis(Quaternion.IDENTITY.slerp(by, 1.0 / 3.0)))
	by = (_turned(_three(9) * much) * back.inverse()).get_rotation_quaternion()
	for n: String in ["Neck", "Head"]:
		a._bend(s, n, Basis(Quaternion.IDENTITY.slerp(by, 0.5)))
	if loose:
		a._hang(s, hung)
	var after := s.get_bone_global_pose(chest)
	var up := Vector3(0, 0.12, 0)  # between the shoulders
	var turn := Basis(Quaternion.IDENTITY.slerp((after.basis * before.basis.inverse()).get_rotation_quaternion(), CARRIES))
	var from := before.origin + up
	var to := after.origin + after.basis * before.basis.inverse() * up
	carried = Transform3D(turn, to - turn * from)
	leads = after * untouched.affine_inverse()


func _calms(s: Skeleton3D, a: SkeletonModifier3D, much: float) -> void:
	for n: String in still:
		var i: int = a._bone(s, n)
		s.set_bone_pose_rotation(i, s.get_bone_pose_rotation(i).slerp(still[n], much))
	var hips: int = a._bone(s, "Hips")
	s.set_bone_pose_position(hips, s.get_bone_pose_position(hips).lerp(still_hips, much))


func _legs(s: Skeleton3D, a: SkeletonModifier3D, firm: float, loose: bool) -> void:
	var feet := {}
	var thighs := {}
	var coat := {}
	for side: String in ["Left", "Right"]:
		feet[side] = s.get_bone_global_pose(a._bone(s, side + "Foot"))
		thighs[side] = s.get_bone_global_pose(a._bone(s, side + "UpperLeg")).basis.get_rotation_quaternion()
		for c: String in a.COATS if loose else {}:
			var n: String = side + "Coat" + c + "1"
			coat[n] = s.get_bone_global_pose(a._bone(s, n)).basis.get_rotation_quaternion()
	var i: int = a._bone(s, "Hips")
	var above := s.get_bone_global_pose(s.get_bone_parent(i)).affine_inverse()
	s.set_bone_pose_position(i, above * (s.get_bone_global_pose(i).origin + _three(0) * firm))
	a._bend(s, "Hips", _turned(_three(3) * firm))
	for k in 2:
		var side: String = ["Left", "Right"][k]
		var o := 12 + 5 * k
		var foot: Transform3D = feet[side]
		var turn := _turned(Vector3(row[o + 3], row[o + 4], 0.0) * firm)
		var out := Basis(Vector3.UP, deg_to_rad(row[o + 3] * 0.6 + row[3] * 0.25) * firm) * Vector3(0.22 if k == 0 else -0.22, 0, 1)
		a._leg(s, side, foot.origin + _three(o) * firm, out)
		var f: int = a._bone(s, side + "Foot")
		var over := s.get_bone_global_pose(s.get_bone_parent(f)).basis.get_rotation_quaternion()
		s.set_bone_pose_rotation(f, over.inverse() * turn.get_rotation_quaternion() * foot.basis.get_rotation_quaternion())
		if not loose:
			continue
		var was: Quaternion = thighs[side]
		var swung := s.get_bone_global_pose(a._bone(s, side + "UpperLeg")).basis.get_rotation_quaternion() * was.inverse()
		var up := s.get_bone_global_pose(i).basis.get_rotation_quaternion().inverse()
		for c: String in a.COATS:
			var n: String = side + "Coat" + c + "1"
			var q: Quaternion = coat[n]
			s.set_bone_pose_rotation(a._bone(s, n), up * Quaternion.IDENTITY.slerp(swung, a.COATS[c]) * q)


func covers(firm: float) -> float:  # 1: coat and stole are wholly those of the simulation
	return _share * firm


func cloth(s: Skeleton3D, bones: Array[int], firm: float) -> void:  # after the arms
	if _share <= 0.0:
		return
	var u := smoothstep(0.0, 1.0, _since / _soft)
	var from := 0
	var w := 0.0
	var many := bones.size()
	var has := _simulated()
	if has:
		var c: Array = _words[word].cloth
		var at := _charge * (int(c[1]) - 1.0) if phase == "winds" else 0.0
		var last := int(c[1]) - 1.001
		if phase == "goes":
			at = _since * _cloth_rate
			last = int(c[2]) - 1.001
		var first := int(c[0])
		if phase == "goes":
			first += int(c[1])
		elif _comes and phase == "ready":
			at = _since * _cloth_rate
			first += int(c[1]) + int(c[2])
			last = int(c[3]) - 1.001
		at = clampf(at, 0.0, last)
		from = (first + int(at)) * many
		w = at - int(at)
	if _lies.size() != many:
		_lies.resize(many)
		_lies_at.resize(many)
	var mixes := _share_from > 0.001 and _lay.size() == many and u < 1.0
	var much := _share * firm
	if has and not mixes and much >= 1.0:  # nearly always: nothing of the movement is left in it
		for j in many:
			var q := _turns[from + j].slerp(_turns[from + many + j], w)
			var p := _places[from + j].lerp(_places[from + many + j], w)
			_lies[j] = q
			_lies_at[j] = p
			s.set_bone_pose_rotation(bones[j], q)
			s.set_bone_pose_position(bones[j], p)
		return
	for j in many:
		if has:
			var q := _turns[from + j].slerp(_turns[from + many + j], w)
			var p := _places[from + j].lerp(_places[from + many + j], w)
			_lies[j] = _lay[j].slerp(q, u) if mixes else q
			_lies_at[j] = _lay_at[j].lerp(p, u) if mixes else p
		var b := bones[j]
		s.set_bone_pose_rotation(b, s.get_bone_pose_rotation(b).slerp(_lies[j], much))
		s.set_bone_pose_position(b, s.get_bone_pose_position(b).lerp(_lies_at[j], much))
