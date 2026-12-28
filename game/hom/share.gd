extends Node
# With friends: what lies in the world is the same for everybody. Things, the stones on the path, long grass, branches, the tree (net/session.gd: ASK, THINGS, ROLL).
# The host keeps the list and decides: whoever asks first gets a thing. Everybody else asks the host, and the host tells all. Alone nothing is asked and nothing is sent.
# A thing falls and rolls at the player who touched it last (`owner`); the others only see it move. So nobody feels the way over the network in their own hands.
# What the land gives has a name of its own: ["finds", 3], ["pull", 0], ["pick", 17]. It is there until the host says that somebody has it, and again when the host says so.
const Goods := preload("goods.gd")
enum { PUT, TAKE, USED, CLAIM, REST, LAND, GROWN, BLOW, FELL, ALL, MANY, COUNT }
const ROW := 24  # bytes of a thing that moves: number, place, turn
const TICK := 0.1  # seconds between two messages about what moves
const CLAIMS := 0.5  # seconds one keeps a thing before somebody else can take it over by touching it
const MOST := 800  # things in one world
const FAR := 22.0  # metres: nobody lays down or takes a thing farther away, whatever a message says
const NEAR := 160.0  # metres: what moves farther away is not told
const LANDS := ["finds", "pull", "pick"]
var main: Node3D
var net: Node
var things := {}  # number: the thing
var last := 0  # of my own numbers
var born: Array[Goods.Good] = []  # put into the world in this picture
var gone := {}  # host: what the land has given, and to whom
var fells: Array[Vector3] = []  # host: where the tree was cut, in this order
var lent := {}  # host: number of a thing under somebody's hands: who
var works := {}  # name of what I am making: the numbers of what I took for it, and what each one is
var state := "alone"
var since := 0.0
var refused := 0  # for the test: how often somebody else was faster


func _init(m: Node3D) -> void:
	main = m
	name = "Share"


func _ready() -> void:
	net = main.net
	net.asked.connect(_asked)
	net.told.connect(_told)
	net.rolled.connect(_rolled)
	net.joined.connect(_joined)
	net.left.connect(_left)
	net.changed.connect(_changed)


func on() -> bool:
	return net != null and net.together()


# ---- what the game says
func put(g: Goods.Good) -> void:  # a new thing: told when whoever made it has set it down as it should be
	g.owner_ = net.me if net else 1
	if on():
		born.append(g)


func mine(g: Goods.Good) -> bool:  # somebody touches it here. -> may they move it?
	if g.taken:
		return false
	if not on():
		return true
	if g.find >= 0:
		_loosen(g)
	if g.owner_ == net.me:
		return true
	var now := Time.get_ticks_msec()
	if g.nr == 0 or now - g.claimed < CLAIMS * 1000.0:
		return false
	_own(g, net.me)
	net.wish([CLAIM, g.nr])
	return true


func _own(g: Goods.Good, who: int) -> void:
	g.owner_ = who
	g.claimed = Time.get_ticks_msec()
	g.moves = false
	g.rested = false
	g.goal = g.global_transform
	if not g.laid and not g.taken:
		g.freeze = who != net.me
		if who == net.me:
			g.sleeping = false


func take(g: Goods.Good) -> void:  # into the void. The answer comes into g.given: 1 yes, -1 somebody else was faster
	g.given = 0 if on() else 1
	if not on():
		return
	if g in born:
		_tell_born()
	if g.find >= 0:
		net.wish([TAKE, 0, false, g.find])
	else:
		net.wish([TAKE, g.nr, false, -1])


func work(n: String, have: Array) -> void:  # hands begin to make something out of these
	if not on():
		return
	_tell_born()
	var some := {}
	for g: Goods.Good in have:
		if g.find >= 0:
			_loosen(g)
		some[g.nr] = g.kind
		things.erase(g.nr)
		net.wish([TAKE, g.nr, true, -1])
	works[n] = some


func used(n: String) -> void:  # it is made, or was given up: what it was made of is no more
	if on() and works.has(n):
		_tell_born()  # first the new, then the old is no more
		net.wish([USED, PackedInt64Array(works[n].keys())])
	works.erase(n)


func land(what: String, i: int) -> void:  # taken out of the land
	if on():
		net.wish([LAND, what, i])


func blow(at: Vector3) -> void:  # an axe has struck the tree
	var p: Vector3 = main.things.tree.transform.affine_inverse() * at
	if on():
		net.wish([BLOW, p])
	else:
		main.craft.cut.strike(p, 1)


func fell(p: Vector3, who: int) -> void:  # that was the last blow: only the host counts them
	if net.state == "hosting":
		fells.append(p)
		net.tells([FELL, who, p])


func counts(left: Dictionary) -> void:  # how far the axe has come, for everybody who stands there (craft/tally.gd)
	if net.state == "hosting":
		net.tells([COUNT, left.at, left.blows, left.need, left.whole])


func may_grow(at: Vector3, far: float) -> bool:  # nobody sees it come back. In the world of somebody else the host decides
	if net == null or net.state == "visiting":
		return false
	if main.walker.position.distance_to(at) <= far:
		return false
	for id: int in net.players if on() else {}:
		if id != net.me and at.distance_to(net.players[id].get("at", at)) <= far:
			return false
	return true


func grown(what: String, i := 0) -> void:
	if net.state != "hosting":
		return
	if what == "tree":
		fells.clear()
		for k in main.craft.pull.limbs.size():  # with their limb
			if main.craft.pull.limbs[k].there():
				gone.erase(["pull", k])
	gone.erase([what, i])
	net.tells([GROWN, what, i])


# ---- numbers
func _number(g: Goods.Good) -> void:
	last += 1
	g.nr = (net.me % 4096 << 20) | last
	things[g.nr] = g


func _loosen(g: Goods.Good) -> void:  # a stone that lay on the path is touched: from now on it is a thing like all others
	var i := g.find
	main.craft.finds.lose(i)
	g.find = -1
	_number(g)
	g.owner_ = net.me
	_say_put(g, ["finds", i])


func _say_put(g: Goods.Good, from: Array) -> void:
	var how := 3 if g.comes != Vector3.ZERO else 1 if g.laid else 2 if g.sleeping else 0
	var at := g.global_transform.translated(g.comes)
	g.comes = Vector3.ZERO
	net.wish([PUT, g.nr, g.kind, at, g.linear_velocity, g.angular_velocity, how, from])


func _tell_born() -> void:
	for g in born:
		if is_instance_valid(g) and not g.is_queued_for_deletion() and g.nr == 0 and g.find < 0:
			_number(g)
			_say_put(g, g.from)
	born.clear()


# ---- the host is asked
func _asked(who: int, v: Array) -> void:
	var at: Vector3 = main.walker.position if who == net.me else net.players[who].get("at", Vector3.INF)
	var near := func(p: Vector3) -> bool: return who == net.me or p.distance_to(at) < FAR
	match v[0]:
		PUT:
			var fair: bool = v[1] >> 20 == who % 4096 and Goods.list.has(v[2]) and near.call(v[3].origin) and things.size() < MOST
			fair = fair and (who == net.me or not things.has(v[1]))
			if fair and v[7]:
				if v[7][0] == "finds":
					fair = main.craft.finds.has(v[7][1]) and not gone.has(v[7])
					if fair:
						gone[v[7]] = who
				else:
					fair = gone.get(v[7]) == who  # who has torn it off
			if fair:
				net.tells([PUT, who] + v.slice(1))
			else:
				net.tells([USED, PackedInt64Array([v[1]])], who)
		TAKE:
			if v[3] >= 0:
				var land_ := ["finds", v[3]]
				if gone.has(land_) or not main.craft.finds.has(v[3]) or not near.call(main.craft.finds.spots[v[3]].at):
					net.tells([TAKE, 0] + v.slice(1), who)
					return
				gone[land_] = who
			elif lent.has(v[1]) or not _there(v[1], who) or not near.call(_at(v[1], at)):
				net.tells([TAKE, 0] + v.slice(1), who)
				return
			elif v[2]:
				lent[v[1]] = who
			net.tells([TAKE, who] + v.slice(1))
			if v[3] < 0 and not v[2]:
				_forget(v[1])
		USED:
			var some := PackedInt64Array()
			for n: int in v[1]:
				if lent.get(n) == who:
					some.append(n)
					lent.erase(n)
			if not some.is_empty():
				net.tells([USED, some])
		CLAIM:
			if things.has(v[1]) and not lent.has(v[1]) and near.call(_at(v[1], at)):
				net.tells([CLAIM, who, v[1]])
		REST:
			if things.has(v[1]) and is_instance_valid(things[v[1]]) and things[v[1]].owner_ == who:
				net.tells([REST, who] + v.slice(1))
		LAND:
			if v[1] in ["pull", "pick"] and v[2] >= 0 and v[2] < _spots(v[1]).size() and not gone.has(v.slice(1)):
				if near.call(_spots(v[1])[v[2]].foot.origin):
					gone[v.slice(1)] = who
					net.tells([LAND, who] + v.slice(1))
		BLOW:
			if who == net.me or (main.things.tree.transform * v[1]).distance_to(at) < 5.0:
				main.craft.cut.strike(v[1], who)


func _spots(what: String) -> Array:
	return main.craft.pull.limbs if what == "pull" else main.craft.pick.tufts


var here := {}  # host: numbers of everything there is. A thing of my own that I just took is no longer in `things`


func _there(n: int, _who: int) -> bool:
	return here.has(n)


func _at(n: int, or_: Vector3) -> Vector3:
	return things[n].center() if things.has(n) and is_instance_valid(things[n]) else or_


func _forget(n: int) -> void:
	here.erase(n)
	lent.erase(n)


# ---- everybody is told
func _told(v: Array) -> void:
	match v[0]:
		PUT:
			here[v[2]] = true
			if v[8] and v[8][0] == "finds" and v[1] != net.me:
				main.craft.finds.taken(v[8][1], 0)
			if v[1] != net.me:
				_comes(v)
		TAKE:
			_taken(v)
		USED:
			for n: int in v[1]:
				_forget(n)
				_misses(n)
				if things.has(n):
					var g: Goods.Good = things[n]
					things.erase(n)
					if is_instance_valid(g):
						g.given = -1
						main.hom.lost(g)
		CLAIM:
			var g: Goods.Good = things.get(v[2])
			if g and v[1] != net.me:
				_own(g, v[1])
		REST:
			var g: Goods.Good = things.get(v[2])
			if g and v[1] != net.me:
				g.goal = v[3]
				g.laid = v[4]
				g.moves = true
		LAND:
			if v[1] != net.me:
				(main.craft.pull if v[2] == "pull" else main.craft.pick).taken(v[3])
		GROWN:
			_grows(v[1], v[2])
		FELL:
			if net.state == "visiting":
				main.craft.cut.falls(v[2], v[1], false)
		COUNT:
			if net.state == "visiting" and v.size() == 5 and v[1] is Vector3 and v[2] is int and v[3] is int and v[4] is bool:
				if v[1].is_finite() and v[3] > 0 and v[3] <= 40:
					main.craft.cut.left = {"at": v[1], "blows": clampi(v[2], 0, v[3]), "need": v[3], "whole": v[4]}
		ALL:  # a guest has just come in
			for q: Array in v[1]:
				if q[0] == "finds":
					main.craft.finds.taken(q[1], 0)
				else:
					(main.craft.pull if q[0] == "pull" else main.craft.pick).taken(q[1], true)
			for p: Vector3 in v[2]:
				main.craft.cut.falls(p, 0, true)
		MANY:
			for q: Array in v[1]:
				if not things.has(q[0]) and Goods.list.has(q[1]):
					var g := _new(q[0], q[1], q[2], q[4])
					g.laid = q[3]
					g.lend(q[5])


func _new(n: int, kind: String, at: Transform3D, who: int) -> Goods.Good:  # a thing somebody else has made
	var g: Goods.Good = main.hom.goods.put(kind, at, true)
	g.nr = n
	g.owner_ = who
	g.goal = at
	g.freeze = true
	things[n] = g
	return g


func _comes(v: Array) -> void:
	var g := _new(v[2], v[3], v[4], v[1])
	if v[7] == 3:
		main.hom.sees_out(g, _eye(v[1]))
	g.laid = v[7] == 1


func _eye(who: int) -> Vector3:
	var p: Vector3 = main.friends.head(who)
	return p if p != Vector3.INF else main.walker.cam.global_position


func _taken(v: Array) -> void:  # who (0: nobody, it was already gone), number, for a work, which stone of the path
	var g: Goods.Good
	if v[4] >= 0:
		g = main.craft.finds.good(v[4])
	else:
		g = things.get(v[2])
	if v[1] == 0:
		refused += 1
		if not _misses(v[2]) and g:
			g.given = -1
		return
	if v[3]:  # it goes on lying there under their hands
		if g and v[1] != net.me:
			g.lend(true)
			g.under = v[1]
		return
	things.erase(v[2])
	_forget(v[2])
	if v[1] == net.me:
		if g:
			g.given = 1
			if g.find >= 0:
				main.craft.finds.lose(g.find)
				g.find = -1
		return
	if v[4] >= 0:
		main.craft.finds.taken(v[4], 1)
	if g:
		g.given = -1
		g.find = -1
		main.hom.sees_in(g, _eye(v[1]))


func _misses(n: int) -> bool:  # somebody else has what my hands were about to work with
	for some: Dictionary in works.values():
		if some.has(n):
			main.craft.lost(some[n])
			some.erase(n)
			return true
	return false


func _grows(what: String, i: int) -> void:
	if net.state != "visiting":
		return
	match what:
		"tree":
			main.craft.cut.clear()
		"finds":
			if main.craft.finds.has(i):
				main.craft.finds.spots[i].gone = -1.0
		"pull":
			main.craft.pull.back(i)
		"pick":
			main.craft.pick.back(i)


# ---- who is here
func _changed() -> void:
	if state == net.state:
		return
	var was := state
	state = net.state
	born.clear()
	works.clear()
	lent.clear()
	here.clear()
	things.clear()
	gone.clear()
	fells.clear()
	if state == "hosting":  # a world one has walked alone goes on with others
		for g: Goods.Good in main.hom.goods.loose:
			g.owner_ = 1
			if g.find >= 0 and not g.laid:  # it was kicked away
				main.craft.finds.lose(g.find)
				g.find = -1
			if g.find < 0 and not g.taken:
				_number(g)
				here[g.nr] = true
		for i: int in main.craft.finds.spots.size():
			if main.craft.finds.spots[i].gone >= 0.0:
				gone[["finds", i]] = 1
		for what: String in ["pull", "pick"]:
			for i: int in _spots(what).size():
				if not _spots(what)[i].gone < 0.0:
					gone[[what, i]] = 1
		fells.assign(main.craft.cut.done)
	elif state == "alone" and was != "joining":
		for g: Goods.Good in main.hom.goods.loose:
			g.nr = 0
			g.owner_ = 1
			g.moves = false
			if not g.taken:
				g.freeze = g.laid


func again() -> void:  # a new day, with new things
	for d: Dictionary in [things, here, gone, lent, works]:
		d.clear()
	born.clear()
	fells.clear()


func _joined(who: int) -> void:  # the host tells a newcomer everything
	if net.state != "hosting":
		return
	_tell_born()
	net.tells([ALL, gone.keys(), PackedVector3Array(fells)], who)
	var left: Dictionary = main.craft.cut.left
	if not left.is_empty() and left.blows < left.need:
		net.tells([COUNT, left.at, left.blows, left.need, left.whole], who)
	var some := []
	for n: int in things:
		var g: Goods.Good = things[n]
		if not is_instance_valid(g):
			continue
		var still: bool = g.owner_ != 1 and (g.moves or g.rested)
		some.append([n, g.kind, g.goal if still else g.global_transform.translated(g.comes), g.laid or g.taken, g.owner_, lent.has(n)])
		if some.size() == 30:
			net.tells([MANY, some], who)
			some = []
	if not some.is_empty():
		net.tells([MANY, some], who)


func _left(who: int) -> void:  # what they moved belongs to the host, and what they had under their hands is free again
	if net.state != "hosting" or who == net.me:
		return
	var some := PackedInt64Array()
	for n: int in lent.keys():
		if lent[n] == who:
			lent.erase(n)
			some.append(n)
	for n: int in things:
		var g: Goods.Good = things[n]
		if is_instance_valid(g) and (g.owner_ == who or n in some):
			g.lend(false)
			g.moves = false
			_own(g, 1)
			net.tells([CLAIM, 1, n])


# ---- what moves
func _physics_process(dt: float) -> void:
	if not on() or main.hom == null:
		return
	_tell_born()
	for n: int in things:
		var g: Goods.Good = things[n]
		if is_instance_valid(g) and g.owner_ != net.me and g.moves and not g.taken:
			var was := g.global_transform
			var u := 1.0 - exp(-dt * 13.0)
			var there := (
				was.origin.distance_to(g.goal.origin) < 0.001
				and was.basis.get_rotation_quaternion().angle_to(g.goal.basis.get_rotation_quaternion()) < 0.004
			)
			g.global_transform = g.goal if there else was.interpolate_with(g.goal, u)
			g.moves = not there
	since += dt
	if since < TICK:
		return
	since = 0.0
	var b := PackedByteArray()
	for n: int in things:
		var g: Goods.Good = things[n]
		if not is_instance_valid(g) or g.owner_ != net.me or g.taken:
			continue
		var still: bool = g.sleeping or g.freeze
		if still and not g.rested:
			g.rested = true
			net.wish([REST, n, g.global_transform, g.laid])
		elif not still:
			g.rested = false
			b.append_array(row(n, g.global_transform))
			if b.size() >= ROW * 40:
				_rolls(b)
				b = PackedByteArray()
	if not b.is_empty():
		_rolls(b)


static func row(n: int, at: Transform3D) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(ROW)
	b.encode_u32(0, n)
	b.encode_float(4, at.origin.x)
	b.encode_float(8, at.origin.y)
	b.encode_float(12, at.origin.z)
	var q := at.basis.get_rotation_quaternion()
	var four := [q.x, q.y, q.z, q.w]
	for k in 4:
		b.encode_s16(16 + k * 2, roundi(four[k] * 32767.0))
	return b


func _rolls(b: PackedByteArray) -> void:
	if net.state == "visiting":
		net.roll(b)
	else:
		_pass_on(net.me, b)


func _pass_on(who: int, b: PackedByteArray) -> void:  # the host: only to those who can see it
	for id: int in net.players:
		if id == who or id == net.me or not net.players[id].has("at"):
			continue
		var out := PackedByteArray()
		for i in range(0, b.size() - ROW + 1, ROW):
			var at := Vector3(b.decode_float(i + 4), b.decode_float(i + 8), b.decode_float(i + 12))
			if at.distance_squared_to(net.players[id].at) < NEAR * NEAR:
				out.append_array(b.slice(i, i + ROW))
		if not out.is_empty():
			net.roll(out, id)


func _rolled(who: int, b: PackedByteArray) -> void:  # who: 0 from the host, who has already looked at it
	var good := PackedByteArray()
	for i in range(0, b.size() - ROW + 1, ROW):
		var g: Goods.Good = things.get(b.decode_u32(i))
		var at := Vector3(b.decode_float(i + 4), b.decode_float(i + 8), b.decode_float(i + 12))
		var q := Quaternion(b.decode_s16(i + 16), b.decode_s16(i + 18), b.decode_s16(i + 20), b.decode_s16(i + 22))
		if g == null or not is_instance_valid(g) or not at.is_finite() or q.length_squared() < 1e6:
			continue
		if g.owner_ == net.me or who > 0 and (g.owner_ != who or at.distance_to(g.goal.origin) > 60.0):
			continue
		g.goal = Transform3D(Basis(q.normalized()), at)
		g.laid = false
		g.moves = true
		good.append_array(b.slice(i, i + ROW))
	if who > 0 and not good.is_empty():
		_pass_on(who, good)
