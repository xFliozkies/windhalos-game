extends Node3D
# A friend at work, as everybody else sees it: the things under their hands, the cord, the splinters, the branch that bends (held.gd, at_work()). One for each friend who has made something.
# It stands in the place of craft.gd for a second pair of the same movements (axe.gd, twist.gd): these ask their `craft` for the values below, and here they come over the network.
const Goods := preload("../hom/goods.gd")
const Axe := preload("axe.gd")
const Twist := preload("twist.gd")
var main: Node3D
var craft: Node3D  # the player's own
var who := 0
var hands := {}  # name: the movement
var works := {}
var from: Array[Transform3D] = []
var flow := 0.0
var foot := Transform3D.IDENTITY
var leaving := false
var begun := {}
var stands := {}
var pace := 0.0
var s := 0.0
var now := ""
var have: Array[Goods.Good] = []  # what they took for it. It lies there unseen until it is made, or given up
var carry := MeshInstance3D.new()  # what they have just torn off, until it is a thing of the world
var limb: RefCounted  # the branch they are bending
var gaps: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  # metres from where a hand should be to where their arm brings it, left and right: what it holds goes along
var tears := 0.0  # the second of that, 0: they do not


func _init(m: Node3D, id: int) -> void:
	main = m
	craft = m.craft
	who = id
	works = craft.works
	name = "Seen%d" % id
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	carry.top_level = true
	carry.visible = false
	add_child(carry)


func _hands(what: String) -> Node3D:
	if not hands.has(what):
		hands[what] = (Axe if what == "stone_axe" else Twist).new(self, what)
		add_child(hands[what])
	return hands[what]


# what: the work, or nothing while they kneel down or get up. y: its second. -> where their eyes are
func tick(n: Node3D, what: String, y: float, lower: float, dt: float) -> Transform3D:
	var at: Vector3 = n.global_position + Vector3.UP * (main.walker.EYE - lower)
	var eye := Transform3D(n.global_basis.orthonormalized(), at)
	if what in ["pull", "pick"]:
		_leaves()
		var last := tears
		tears = y
		return _tears(what, eye, last)
	_lets_go()
	var was := s if what == now else y
	if craft.book.has(what):
		if now != what:
			_leaves()
			_begins(n, what)
		flow = move_toward(flow, 1.0, dt / craft.FLOWS)
		leaving = false
	elif now != "" and what == "":
		if craft.book.has(now) and not leaving:
			leaving = true
			_rests()
		flow = move_toward(flow, 0.0, dt / craft.FLOWS)
	if what != "":
		now = what
		s = y
	pace = move_toward(pace, 1.0 if s > was else 0.0, dt * 9.0)
	if craft.book.has(now):
		have = have.filter(func(g: Goods.Good) -> bool: return is_instance_valid(g) and g.taken and not g.is_queued_for_deletion())
		begun = {now: s} if not have.is_empty() else {}
		if have.is_empty() and what == "":
			hands[now].hide_()
			hands[now].quiet()
			now = ""
			return eye
		for g in have:
			g.visible = false
		var m := _moment()
		eye = _eyes(m[hands[now].lean])
		hands[now].show_(m, eye, false)
		if what != "":
			_hears(craft.book[now].sounds, was, s, foot * Vector3(0, 0.4, -0.5))
			hands[now].hears(was)
	return eye


func rests() -> void:  # they walk about: what they began lies there
	_leaves()
	_lets_go()


func _leaves() -> void:
	if now == "":
		return
	hands[now].quiet()
	if have.all(func(g: Variant) -> bool: return not is_instance_valid(g) or not g.taken):
		hands[now].hide_()
		have.clear()
		now = ""
	elif flow > 0.0:
		if not leaving:
			_rests()
		leaving = true
		flow = 0.0
		hands[now].show_(_moment(), _eyes(0.0), false)


func _lets_go() -> void:
	tears = 0.0
	carry.visible = false
	if limb:
		craft.pull.bends(limb, -1.0)
		limb = null


func _begins(n: Node3D, what: String) -> void:
	var w := _hands(what)
	foot = craft.ground(n.global_position, n.global_rotation.y)[0]
	if not craft.on():
		craft.press(foot * Vector3(0, 0, -0.50))
	if have.is_empty():
		stands = {}
		flow = 0.0
		var lie := {}
		for g: Goods.Good in main.hom.goods.loose:
			if g.under == who and g.taken:
				have.append(g)
				if not lie.has(g.kind):
					lie[g.kind] = []
				lie[g.kind].append(g.global_transform)
		for striker: String in craft.book[what].with:  # another stone does its part
			var or_: String = craft.book[what].get("or", {}).get(striker, "")
			if not lie.has(striker) and lie.get(or_, []).size() > 1:
				lie[striker] = [lie[or_].pop_back()]
				stands[striker] = or_
		var first: PackedFloat32Array = w.moments.slice(0, w.wide)
		from = w.wanted(first, _eyes_in(first[w.lean], what))
		var kinds: Array = craft.book[what].parts
		for i in kinds.size():
			var k: int = maxi(craft._own(what, i), 0)
			if lie.get(kinds[i], []).size() > k:
				from[i] = lie[kinds[i]][k]


func _rests() -> void:  # as in craft.gd: from the hands everything goes back to the ground
	var w: Node3D = hands[now]
	var m := _moment()
	var at: Array[Transform3D] = w.wanted(m, _eyes(m[w.lean]))
	if s > 0.0:
		var first: PackedFloat32Array = w.moments.slice(0, w.wide)
		from = w.wanted(first, _eyes(first[w.lean]))
		w.rests(at, m)


func _moment() -> PackedFloat32Array:
	var w: Node3D = hands[now]
	var at := clampf(s * float(craft.book[now].rate), 0.0, craft.book[now].moments - 1.001)
	var k := int(at)
	var out: PackedFloat32Array = w.moments.slice(k * w.wide, (k + 1) * w.wide)
	for i: int in w.wide:
		out[i] = lerpf(out[i], w.moments[(k + 1) * w.wide + i], at - k)
	return out


func _eyes(lean: float) -> Transform3D:
	return _eyes_in(lean, now)


func _eyes_in(lean: float, what: String) -> Transform3D:
	var b: Dictionary = craft.book[what]
	return foot * Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(b.tilt)), Vector3(0, b.eye - 0.75 * lean, -lean))


func _hears(sounds: Array, was: float, is_: float, at: Vector3) -> void:
	for q: Array in sounds:
		if was < q[1] and is_ >= q[1] and is_ - was < 0.5:
			craft.say(q[0], at)


func _tears(what: String, eye: Transform3D, was: float) -> Transform3D:  # a branch, or long grass
	var by: Node3D = craft.pull if what == "pull" else craft.pick
	var hold := 0.0
	var spot: RefCounted
	for l: RefCounted in by.limbs if what == "pull" else by.shown:
		var there: Vector3 = l.eyes.origin if what == "pull" else l.foot * Vector3(0, by.book.eye, 0)
		if there.distance_to(eye.origin) < 1.0:
			spot = l
	if what == "pull":
		hold = by.book.snap
		if spot:
			eye = spot.eyes
			limb = spot
			by.bends(limb, by.much(tears) if limb.there() else -1.0)
	else:
		hold = by.book.holds
	carry.visible = tears >= hold and tears < by.book.lets
	if carry.visible:
		carry.mesh = Goods.meshes["branch" if what == "pull" else by.KIND][0]
		carry.global_transform = eye * by.lies_at(tears)
	_hears(by.book.sounds.filter(func(q: Array) -> bool: return not q[0] in ["snap", "rip"]), was, tears, eye.origin)  # these are heard when it is off
	return eye
