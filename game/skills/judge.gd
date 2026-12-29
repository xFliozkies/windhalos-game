extends RefCounted
# The rules of the Desert Sorcerer. Only the host has one, or whoever plays alone. A guest asks (hears()), everybody is told what happens (told).
# It decides whether a cast may begin, where it goes and whom it meets. A blow goes to whoever it hits: their own computer knows their health, their shield and their armor (life/life.gd),
# takes it away and answers how much it was (FELT). A guest never says that they have hit somebody.
# It draws nothing and knows the game only through `world` (skills.gd; the tests have a small one of their own).
signal told(v: Array, to: int)  # to 0: everybody
const Catalog := preload("catalog.gd")
const Execution := preload("execution.gd")
# what a player asks: [LOADOUT, five numbers], [BEGIN, request, skill, eyes, goal], [RELEASE, eyes, goal], [AIM, eyes, goal], [STOP], [FELT, number of the blow, health it took], [SHELL, share of the armor that is left],
# [HOLDS, whether the God Shard of Memory is in their hand], [OUT]: they cannot come into the arena, or have left it. [GO, eyes, goal]: the ritual is over, now they cast it
enum { LOADOUT, BEGIN, RELEASE, AIM, STOP, FELT, SHELL, HOLDS, OUT, GO }
# what is told: [CAST, who, token, skill, stage, from, goal, seconds since then, charge, dominion, empowered, cooldown], [BEAT, who, token, kind, index, from, to, seconds since then], [END, who, token, why, where],
# [HIT, who, skill, victim, number, harm, from where, push, burns, stun], [STACKS, who, how many], [BEAM, who, token, where], [NO, request, why], [ARMOR, who, share], [HOLDER, who, whether they hold the shard],
# [ARENA, whose, token, place, stage, seconds since then, everybody in it], [CLONE, whose, token, index, whether it stands, from, to, seconds since then]
enum { CAST, BEAT, END, HIT, STACKS, BEAM, NO, ARMOR, HOLDER, ARENA, CLONE }
enum { RITE, CASTING, ACTIVE, READY }  # the stages of a cast. READY comes after RITE: it waits in the hands until they cast it
enum { OPENS, STANDS, CLOSES }  # and of the arena of Dominion
const EYE := 1.7
const TALL := 1.85
const WIDE := 0.38  # metres round its middle a body is hit, as in words.gd
const LAG := 5.0  # metres the host may be behind the place where a guest says that they stand
const LIFTS := 4.0  # metres above the ground an eruption still reaches
var world: Object
var casters := {}  # player: Caster
var blows := {}  # number: a blow that has not been answered yet
var trails := []  # what burns on after its cast
var arenas := {}  # place: {who, token, stage, t, all: {player: whether they have been seen in it}, many: how many were captured}
var clones := {}  # number below 0: {who, token, i, from, to, t, long, stands, mid, wide}, the figures of a Sandstorm
var figures := 0
var number := 0
var luck := RandomNumberGenerator.new()  # whom the Leviathan seeks


class Caster:
	var run := Execution.new()
	var loadout := PackedInt32Array(Catalog.FIRST)
	var stacks := 0
	var holds := false  # the God Shard of Memory: without it no skill begins
	var eyes := Vector3.ZERO  # where they aim, newest
	var goal := Vector3.ZERO
	var shots := []  # stones in the air
	var beam := 0.0  # seconds until the next word about it


func _init(w: Object) -> void:
	world = w


func of(who: int) -> Caster:
	if not casters.has(who):
		var c := Caster.new()
		c.run.validate = func(_id: int, _point: Variant) -> bool: return world.feet(who) != null
		c.run.resolve = func(_token: int, _target: int, _much: float) -> bool: return true
		c.run.retarget = _lock.bind(who)
		c.run.renew = _renew.bind(who)
		c.run.changed.connect(_changed.bind(who))
		c.run.effect.connect(_effect.bind(who))
		casters[who] = c
	return casters[who]


func forget() -> void:
	casters.clear()
	blows.clear()
	trails.clear()
	arenas.clear()
	clones.clear()


func drop(who: int) -> void:  # has left
	if casters.has(who):
		ends(who)
		casters.erase(who)


func ends(who: int) -> void:  # has died: nothing of theirs goes on
	var c := of(who)
	c.run.clear(false)
	c.shots.clear()
	trails = trails.filter(func(t: Dictionary) -> bool: return t.who != who)
	if c.stacks:
		c.stacks = 0
		told.emit([STACKS, who, 0], 0)


func snapshot() -> Array:  # for somebody who comes in the middle of it
	var out := []
	for who: int in casters:
		var c: Caster = casters[who]
		if c.holds:
			out.append([HOLDER, who, true])
		for token: int in c.run.casts:
			var k: Dictionary = c.run.casts[token]
			if k.stage != "targeting":
				out.append(_cast(who, token, k))
		if c.stacks:
			out.append([STACKS, who, c.stacks])
	for place: int in arenas:
		if arenas[place].stage != CLOSES:
			out.append(_arena(place))
	for n: int in clones:
		out.append(_clone(n))
	return out


# ---- what a player asks
func hears(who: int, v: Array) -> void:
	var c := of(who)
	match v[0]:
		LOADOUT:
			if Catalog.fits(v[1]):
				c.loadout = v[1]
		BEGIN:
			var why := _begins(who, c, v[1], v[2], v[3], v[4])
			if why != "":
				told.emit([NO, v[1], why], who)
		RELEASE:
			if c.run.hands and c.run.casts[c.run.hands].skill.charge_limit > 0.0 and _aims(who, c, v[1], v[2]):
				var k: Dictionary = c.run.casts[c.run.hands]
				var line := _line(k.skill, v[1], v[2], world.feet(who))
				k.origin = line[0]
				k.point = line[1]
				c.run.release(c.run.hands)
		AIM:
			_aims(who, c, v[1], v[2])
		GO:
			if c.run.hands and c.run.casts[c.run.hands].stage == "ready" and _aims(who, c, v[1], v[2]):
				c.run.go(c.run.hands)
		STOP:
			if c.run.hands:
				c.run.cancel(c.run.hands, "interrupted")
		FELT:
			var b: Dictionary = blows.get(v[1], {})
			if b.is_empty() or b.victim != who:
				return
			blows.erase(v[1])
			if v[2] > 0.0 and not b.tally.has("told") and casters.has(b.who):
				b.tally.told = true
				_stack(b.who)
		SHELL:
			for token: int in c.run.casts.keys():
				var k: Dictionary = c.run.casts[token]
				if k.skill.id == 8 and k.stage == "active" and v[1] < k.get("shell", 1.0):
					k.shell = v[1]
					told.emit([ARMOR, who, v[1]], 0)
					if v[1] <= 0.0:
						c.run.cancel(token, "broken")
		HOLDS:
			if v[1] == c.holds:
				return
			c.holds = v[1]
			told.emit([HOLDER, who, v[1]], 0)
			if not v[1] and c.run.hands and c.run.casts[c.run.hands].stage != "active":  # what runs goes on, a ritual does not
				c.run.cancel(c.run.hands, "interrupted")
		OUT:
			for place: int in arenas:
				_leaves(place, who)


func _stack(who: int) -> void:
	var c := of(who)
	if c.stacks < Catalog.STACKS:
		c.stacks += 1
		told.emit([STACKS, who, c.stacks], 0)


func _aims(who: int, c: Caster, eyes: Vector3, goal: Vector3) -> bool:
	var feet: Variant = world.feet(who)
	if feet == null or eyes.distance_to(feet + Vector3.UP * EYE) > LAG or eyes.distance_to(goal) > 200.0:
		return false
	c.eyes = eyes
	c.goal = goal
	return true


func _begins(who: int, c: Caster, request: int, id: int, eyes: Vector3, goal: Vector3) -> String:  # -> why not
	var d := Catalog.definition(id)
	if d.is_empty() or not id in c.loadout:
		return "not chosen"
	if not world.knows(who):
		return "unknown"
	if not c.holds:
		return "not held"
	var feet: Variant = world.feet(who)
	if feet == null or not _aims(who, c, eyes, goal):
		return "not here"
	if c.run.hands or c.run.status("sand_form") or c.run.casts.values().any(func(k: Dictionary) -> bool: return k.skill.id == 9):
		return "busy"
	if c.run.remaining(id) > 0.0:
		return "cooldown"
	if d.category == "ultimate" and c.run.status("dominion"):
		return "dominion"
	if sheltered(who):
		return "busy"
	var why := _reaches(who, d, feet, goal)
	if why != "":
		return why
	var line := _line(d, eyes, goal, feet)
	var token := c.run.begin(id, request)
	if token == 0:
		return "busy"
	c.run.casts[token].tally = {}
	if not c.run.confirm(token, line[0], line[1]):
		c.run.cancel(token)
		return "blocked"
	return ""


func _reaches(who: int, d: Dictionary, feet: Vector3, goal: Vector3) -> String:  # can it go there? -> why not
	if d.id == 14 and not world.same(who, feet):  # no room for it below a roof of stone
		return "blocked"
	if d.id == 16 and (not world.outside(feet) or _free_place() < 0):
		return "no arena"
	if d.targeting in ["ground", "channel"]:
		if Execution._far(feet, goal) > d.range + LAG or absf(goal.y - feet.y) > d.range + 10.0 or not world.same(who, goal):
			return "too far"
		if d.id == 9 and not world.tunnel(feet, goal):
			return "blocked"
	return ""


func _renew(_token: int, who: int) -> Array:  # it is cast: where does it go now
	var c := of(who)
	var d: Dictionary = c.run.casts[c.run.hands].skill
	var feet: Variant = world.feet(who)
	var why := "not here" if feet == null else _reaches(who, d, feet, c.goal)
	if why != "":
		told.emit([NO, c.run.last_request, why], who)
		return []
	var eyes: Vector3 = feet + Vector3.UP * EYE
	return _line(d, c.eyes if c.eyes.distance_to(eyes) <= LAG else eyes, c.goal, feet)


func _line(d: Dictionary, eyes: Vector3, goal: Vector3, feet: Vector3) -> Array:  # where it begins and where it goes to, as the rules want it
	match d.targeting:
		"direction", "charged":
			var way := eyes.direction_to(goal)
			if way == Vector3.ZERO:
				way = Vector3.FORWARD
			if d.id in [3, 10]:  # these run over the land
				way.y = 0.0
				way = way.normalized() if way.length() > 0.01 else Vector3.FORWARD
				return [feet, feet + way * d.range]
			return [eyes, eyes + way * d.range]
		"ground", "channel":
			var off := (goal - feet) * Vector3(1, 0, 1)
			return [feet, goal if off.length() <= d.range else feet + off.normalized() * d.range + Vector3.UP * (goal.y - feet.y)]
	return [feet, feet]


# ---- the clock
func advance(dt: float) -> void:
	for who: int in casters.keys():
		var c: Caster = casters[who]
		var feet: Variant = world.feet(who)
		if feet == null:
			if c.stacks or c.shots or c.run.casts or c.run.ready:
				ends(who)
			continue
		for token: int in c.run.casts.keys():
			var k: Dictionary = c.run.casts[token]
			if k.stage == "active":
				if k.skill.id == 3:
					_runs(k, dt)
				elif k.skill.id == 15:
					_leads(who, c, token, k, feet, dt)
		c.run.advance(dt)
		_stones(who, c, dt)
	_burns(dt)
	_stands(dt)
	_wander(dt)
	for n: int in blows.keys():
		blows[n].left -= dt
		if blows[n].left <= 0.0:
			blows.erase(n)


func _cast(who: int, token: int, k: Dictionary) -> Array:
	var c := of(who)
	var stage: int = {"ritual": RITE, "ready": READY, "casting": CASTING, "active": ACTIVE}[k.stage]
	var since: float = c.run.now - (k.active if stage == ACTIVE else k.start)
	return [
		CAST,
		who,
		token,
		k.skill.id,
		stage,
		k.origin,
		k.get("at", k.point),
		since,
		k.get("charge", 0.0),
		k.dominion,
		k.get("empowered", false),
		k.get("cools", 0.0)
	]


func _changed(token: int, stage: String, _at: float, who: int) -> void:
	var c := of(who)
	if stage == "targeting":
		return
	var k: Dictionary = c.run.casts.get(token, {})
	if stage in ["ritual", "ready"]:
		told.emit(_cast(who, token, k), 0)
		return
	if stage == "casting":
		if k.skill.charge_limit > 0.0 or k.skill.cast_time > 0.0:
			told.emit(_cast(who, token, k), 0)
		if k.skill.id == 16:
			_opens(who, token)
		return
	if stage == "active":
		if k.skill.category == "normal" and k.skill.damage > 0.0 and c.stacks == Catalog.STACKS:
			c.stacks = 0
			k.empowered = true
			told.emit([STACKS, who, 0], 0)
		k.at = k.origin if k.skill.id == 3 else k.point
		k.phase = float(token) * 2.4
		told.emit(_cast(who, token, k), 0)
		if k.skill.id == 16:
			for place: int in arenas:
				if arenas[place].token == token and arenas[place].who == who:
					arenas[place].stage = STANDS
					arenas[place].t = 0.0
					arenas[place].many = arenas[place].all.size() - 1
					told.emit(_arena(place), 0)
		elif k.skill.id == 1:
			_spreads(who, token, k)
		return
	told.emit([END, who, token, stage, Vector3.ZERO], 0)
	for place: int in arenas:
		if arenas[place].token == token and arenas[place].who == who:
			_closes(place)


func _stop(who: int, token: int, at: Vector3) -> void:  # it has met something
	var c := of(who)
	if c.run.casts.has(token):
		told.emit([END, who, token, "struck", at], 0)
		c.run.cancel(token, "expired")


# ---- what happens
func _much(k: Dictionary) -> float:
	var out: float = k.skill.damage
	if k.skill.id == 4:
		out *= lerpf(0.6, 1.0, k.charge / k.skill.charge_limit)
	return out * (Catalog.DOMINION.damage if k.dominion else 1.0) * (Catalog.RESONATES if k.get("empowered", false) else 1.0)


func _effect(token: int, kind: String, index: int, at: float, from: Vector3, to: Vector3, who: int) -> void:
	var c := of(who)
	var k: Dictionary = c.run.casts[token]
	var d: Dictionary = k.skill
	var late := c.run.now - at
	match d.id:
		3:
			told.emit([BEAT, who, token, "moves", index, k.at, k.at, late], 0)
			var up: Dictionary = k.get_or_add("up", {})  # whom it has thrown up: that happens once, later it only hurts
			var from_: Vector3 = k.at - k.origin.direction_to(k.point) * (d.radius + 1.0) + Vector3.UP  # from the side it ran from: a Guard catches nothing that stands right over it
			for id: int in _on(who, k.at, d.radius):
				var side: Vector3 = (_feet(id) - k.at) * Vector3(1, 0, 1)
				var push := side.normalized().rotated(Vector3.UP, 1.3) * 2.5 + Vector3.UP * Catalog.THROWS
				_hits(who, token, id, from_, Vector3.ZERO if up.has(id) else push, false, 0.0)
				up[id] = true
		4:
			_boulder(who, token, k, from, to)
		5, 9:
			var wide := wide_of(k)
			told.emit([BEAT, who, token, "impact", 0, k.point, k.point, late], 0)
			for id: int in _on(who, k.point, wide):
				_hits(who, token, id, k.point, _out(k.point, id) * (2.0 if d.id == 5 else 6.0) + Vector3.UP * 4.5, false, 0.35)
		6:
			var feet: Vector3 = world.feet(who)
			var eyes: Vector3 = feet + Vector3.UP * EYE
			var way := (c.goal - eyes).normalized()
			var many: int = Catalog.SHOTS[int(k.dominion)]
			var hangs := eyes + way.cross(Vector3.UP).normalized() * (index - (many - 1) * 0.5) * 0.42 + Vector3.UP * 0.25
			if world.wall(eyes, hangs) != null:
				hangs = eyes
			var end: Vector3 = hangs + hangs.direction_to(eyes + way * d.range) * d.range
			c.shots.append({"token": token, "k": k, "i": index, "at": hangs, "way": hangs.direction_to(end), "left": d.range, "late": late})
			told.emit([BEAT, who, token, "shot", index, hangs, end, late], 0)
		10:
			_tears(who, token, k, from, to)
		11:
			for id: int in _on(who, k.point, d.radius):
				_hits(who, token, id, k.point, Vector3.ZERO, true, 0.0)
		12:
			_lance(who, token, k, from, to)
		13:
			var place := _place(k, index)
			told.emit([BEAT, who, token, kind, index, place, place, late], 0)
			if kind == "impact":
				for id: int in _on(who, place, d.radius):
					_hits(who, token, id, place, _out(place, id) * 4.0 + Vector3.UP * 3.0, false, 0.35)
		14:
			told.emit([BEAT, who, token, kind, index, to, to, late], 0)
			if kind == "impact":
				for id: int in _on(who, to, d.radius):
					_hits(who, token, id, to, _out(to, id) * 3.0 + Vector3.UP * 9.0, false, 0.6)
		15:
			for id: int in _on(who, k.point, d.radius):
				_hits(who, token, id, k.point, Vector3.ZERO, true, 0.0)


static func wide_of(k: Dictionary) -> float:
	return k.skill.radius * (Catalog.WIDER if k.skill.id == 5 and k.dominion else 1.0)


func _place(k: Dictionary, i: int) -> Vector3:  # where rock number i comes down: the first in the middle, the others round it
	var places: Array = k.get_or_add("places", [])
	while places.size() <= i:
		var n := places.size()
		var turn: float = k.phase + n * TAU / (Catalog.DROPS[int(k.dominion)] - 1)
		var p: Vector3 = k.point + (Vector3(cos(turn), 0, sin(turn)) * k.skill.radius * 1.5 if n else Vector3.ZERO)
		places.append(world.floor_(p))
	return places[i]


# ---- whom it meets. A number below 0 is a figure of sand
func _foes(who: int, at: Vector3) -> Array:
	var out: Array = world.enemies(who, at).filter(func(id: int) -> bool: return not sheltered(id))
	for n: int in clones:
		if clones[n].stands and clones[n].who != who and world.hurts(at, clones[n].from):
			out.append(n)
	return out


func _feet(id: int) -> Vector3:
	if id >= 0:
		return world.feet(id)
	var q: Dictionary = clones[id]
	return world.floor_(q.from.lerp(q.to, clampf(q.t / q.long, 0.0, 1.0)) + Vector3.UP * 0.5)


func _on(who: int, at: Vector3, wide: float) -> Array:  # on this disk
	return _foes(who, at).filter(
		func(id: int) -> bool:
			var p := _feet(id)
			return Execution._far(p, at) <= wide and p.y > at.y - 2.5 and p.y < at.y + LIFTS
	)


func _through(who: int, from: Vector3, to: Vector3, thick: float) -> Array:  # on this way, the nearest first: [how far along it, player]
	var out := []
	for id: int in _foes(who, from):
		var p := _feet(id)
		var near := Geometry3D.get_closest_points_between_segments(from, to, p + Vector3.UP * WIDE, p + Vector3.UP * (TALL - WIDE))
		if near[0].distance_to(near[1]) <= thick + WIDE:
			out.append([from.distance_to(near[0]), id])
	out.sort()
	return out


func _out(at: Vector3, id: int) -> Vector3:
	var off: Vector3 = (_feet(id) - at) * Vector3(1, 0, 1)
	return off.normalized() if off.length() > 0.2 else Vector3.ZERO


func _lock(token: int, _slot: int, who: int) -> Variant:  # Leviathan: under whom it comes up next. Chance decides, and only about those who are in the area now
	var k: Dictionary = of(who).run.casts[token]
	var mid: Vector3 = k.point
	var far: float = k.skill.range
	var all: Array = world.enemies(who, mid).filter(  # never a figure of sand
		func(id: int) -> bool:
			var p: Vector3 = world.feet(id)
			return not sheltered(id) and Execution._far(p, mid) <= far and absf(p.y - mid.y) <= far
	)
	if all:
		return world.floor_(world.feet(all[luck.randi_range(0, all.size() - 1)]))
	return world.floor_(
		mid + Vector3.FORWARD.rotated(Vector3.UP, luck.randf() * TAU) * luck.randf_range(Catalog.EMPTY[0], Catalog.EMPTY[1])
	)


func _hits(who: int, token: int, victim: int, from: Vector3, push: Vector3, burns: bool, stun: float, window := "") -> bool:
	if victim < 0:
		_crumbles(victim)
		return true
	var c := of(who)
	if not c.run.hit(token, victim, window):
		return false
	var k: Dictionary = c.run.casts[token]
	_blow(who, k.skill.id, victim, _much(k), from, push, burns, stun, k.tally)
	return true


func _blow(who: int, id: int, victim: int, much: float, from: Vector3, push: Vector3, burns: bool, stun: float, tally: Dictionary) -> void:
	number += 1
	blows[number] = {"who": who, "victim": victim, "tally": tally, "left": 5.0}
	told.emit([HIT, who, id, victim, number, much, from, push, burns, stun], 0)


func _boulder(who: int, token: int, k: Dictionary, from: Vector3, to: Vector3) -> void:
	var wall: Variant = world.wall(from, to)
	var end: Vector3 = to if wall == null else wall
	var size: float = k.skill.radius * lerpf(0.4, 0.8, k.charge / k.skill.charge_limit)
	var met := _through(who, from, end, size)
	if met:
		end = from + from.direction_to(to) * met[0][0]
		var way := from.direction_to(to)
		_hits(who, token, met[0][1], from, way * lerpf(5.0, 10.0, k.charge / k.skill.charge_limit) + Vector3.UP * 2.5, false, 0.4)
	if not met and wall == null:
		return
	if k.dominion:
		for id: int in _foes(who, end):
			if _feet(id).distance_to(end) <= Catalog.SPLASH + 0.5:
				_hits(who, token, id, end, _out(end, id) * 4.0 + Vector3.UP * 2.0, false, 0.3)  # whoever it struck is not struck twice
	_stop(who, token, end)


func _lance(who: int, token: int, k: Dictionary, from: Vector3, to: Vector3) -> void:
	var wall: Variant = world.wall(from, to)
	var end: Vector3 = to if wall == null else wall
	for m: Array in _through(who, from, end, k.skill.radius):
		_hits(who, token, m[1], from, from.direction_to(to) * 3.0, false, 0.2)
	if wall == null and k.travel < k.skill.range:
		return
	if k.dominion:
		var way := PackedVector3Array()
		var many := maxi(1, ceili(k.origin.distance_to(end)))
		for i in many + 1:
			way.append(world.floor_(k.origin.lerp(end, float(i) / many)))
		_trail(who, 12, Array(way), Catalog.TRAIL.lance * Catalog.DOMINION.damage, k.tally)
	_stop(who, token, end)


func _tears(who: int, token: int, k: Dictionary, from: Vector3, to: Vector3) -> void:  # Fissure
	var way: Vector3 = k.origin.direction_to(k.point)
	var parts := [[from, to]]
	var a := Execution._far(k.origin, from)
	var b := Execution._far(k.origin, to)
	var fork: Dictionary = Catalog.BRANCH
	if k.dominion and b > fork.from and a < fork.to:
		var root: Vector3 = k.origin + way * fork.from
		for side: float in [-1.0, 1.0]:
			var off := way.rotated(Vector3.UP, side * fork.turn)
			parts.append([root + off * maxf(a - fork.from, 0.0), root + off * (minf(b, fork.to) - fork.from)])
	for p: Array in parts:
		for id: int in _foes(who, from):
			var at := _feet(id)
			var near := Geometry2D.get_closest_point_to_segment(Vector2(at.x, at.z), Vector2(p[0].x, p[0].z), Vector2(p[1].x, p[1].z))
			var ground: Vector3 = world.floor_(Vector3(near.x, at.y, near.y))
			if near.distance_to(Vector2(at.x, at.z)) <= k.skill.radius * 0.5 + WIDE and at.y < ground.y + 2.5:
				_hits(who, token, id, ground, _out(ground, id) * 2.0 + Vector3.UP * 4.0, false, 0.3)


func _runs(k: Dictionary, dt: float) -> void:  # Dust Devil goes over the land until something stands in its way
	if k.has("rests"):
		return
	var way: Vector3 = k.origin.direction_to(k.point)
	var next: Vector3 = k.at + way * k.skill.speed * dt
	if world.wall(k.at + Vector3.UP * 1.3, next + way * 0.6 + Vector3.UP * 1.3) != null:
		k.rests = true
		return
	k.at = world.floor_(next)


func _leads(who: int, c: Caster, token: int, k: Dictionary, feet: Vector3, dt: float) -> void:  # the beam follows the eyes, but only so fast that one can run from it
	var line := _line(k.skill, c.eyes, c.goal, feet)
	var off: Vector3 = (line[1] - k.at) * Vector3(1, 0, 1)
	var before: Vector3 = k.at
	k.at = world.floor_(k.at + off.limit_length(k.skill.speed * dt) + Vector3.UP * clampf(line[1].y - k.at.y, -0.5, 0.5))
	k.point = k.at
	if not k.has("glass"):
		k.glass = _trail(who, 15, [], Catalog.TRAIL.glass, k.tally)
	if k.glass.points.is_empty() or Execution._far(k.glass.points[-1], k.at) > 1.0:
		k.glass.points.append(k.at)
		k.glass.until.append(Catalog.TRAIL.lasts)
	c.beam -= dt
	if c.beam <= 0.0 and before != k.at:
		c.beam = 0.1
		told.emit([BEAM, who, token, k.at], 0)


func _trail(who: int, id: int, points: Array, much: float, tally: Dictionary) -> Dictionary:
	var until := points.map(func(_p: Vector3) -> float: return Catalog.TRAIL.lasts)
	var t := {"who": who, "id": id, "points": points, "until": until, "much": much, "tally": tally, "next": Catalog.TRAIL.every, "age": 0.0}
	trails.append(t)
	return t


func _burns(dt: float) -> void:
	for t: Dictionary in trails.duplicate():
		t.age += dt
		t.next -= dt
		for i in range(t.until.size() - 1, -1, -1):
			t.until[i] -= dt
			if t.until[i] <= 0.0:
				t.until.remove_at(i)
				t.points.remove_at(i)
		if t.points.is_empty() and t.age > 1.0:
			trails.erase(t)
		elif t.next <= 0.0 and not t.points.is_empty():
			t.next += Catalog.TRAIL.every
			for id: int in _foes(t.who, t.points[0]):
				var at := _feet(id)
				if not t.points.any(func(p: Vector3) -> bool: return p.distance_to(at) < Catalog.TRAIL.wide + 0.2):
					continue
				if id < 0:
					_crumbles(id)
				else:
					_blow(t.who, t.id, id, t.much, at, Vector3.ZERO, true, 0.0, t.tally)


func _stones(who: int, c: Caster, dt: float) -> void:
	for s: Dictionary in c.shots.duplicate():
		if not c.run.casts.has(s.token):
			c.shots.erase(s)
			continue
		var go := minf((dt + s.late) * s.k.skill.speed, s.left)
		s.late = 0.0
		var to: Vector3 = s.at + s.way * go
		var wall: Variant = world.wall(s.at, to)
		var end: Vector3 = to if wall == null else wall
		var met := _through(who, s.at, end, s.k.skill.radius)
		if met:
			end = s.at + s.way * met[0][0]
			_hits(who, s.token, met[0][1], s.at, s.way * 2.0, false, 0.0, "stone/%d" % s.i)
		s.at = to
		s.left -= go
		if met or wall != null or s.left <= 0.0:
			c.shots.erase(s)
			told.emit([BEAT, who, s.token, "impact", s.i, end, end, 0.0], 0)


# ---- the arena of Dominion. Each computer moves its own player in and out (arena.gd); here is only who belongs to it, and until when
func _arena(place: int) -> Array:
	var a: Dictionary = arenas[place]
	return [ARENA, a.who, a.token, place, a.stage, a.t, PackedInt32Array(a.all.keys())]


func _free_place() -> int:
	for i in Catalog.PLACES:
		if not arenas.has(i):
			return i
	return -1


func sheltered(id: int) -> bool:  # the sand closes round them, or lets them go: nothing hurts them and they do nothing
	return arenas.values().any(
		func(a: Dictionary) -> bool: return a.all.has(id) and (a.stage == OPENS or a.stage == CLOSES and a.t < Catalog.DOMINION.closes)
	)


func _opens(who: int, token: int) -> void:  # whoever stands near now is taken along
	var place := _free_place()
	var mid: Vector3 = world.feet(who)
	var all := {who: false}
	var far: float = Catalog.DOMINION.catches
	for id: int in world.enemies(who, mid):
		var p: Vector3 = world.feet(id)
		if Execution._far(p, mid) <= far and absf(p.y - mid.y) <= far and world.may_take(id) and not _inside(id):
			all[id] = false
	arenas[place] = {"who": who, "token": token, "stage": OPENS, "t": 0.0, "all": all, "many": all.size() - 1}
	told.emit(_arena(place), 0)
	for id: int in all:
		var c := of(id)
		if id != who and c.run.hands:
			c.run.cancel(c.run.hands, "interrupted")


func _inside(id: int) -> bool:
	return arenas.values().any(func(a: Dictionary) -> bool: return a.stage != CLOSES and a.all.has(id))


func _closes(place: int) -> void:
	var a: Dictionary = arenas[place]
	if a.stage == CLOSES:
		return
	a.stage = CLOSES
	a.t = 0.0
	told.emit(_arena(place), 0)


func _leaves(place: int, id: int) -> void:  # this one is out, and is not brought back
	var a: Dictionary = arenas[place]
	if a.stage == CLOSES or not a.all.erase(id):
		return
	if id == a.who or a.many > 0 and a.all.size() < 2 and a.stage == STANDS:
		of(a.who).run.cancel(a.token, "expired")  # its END closes the arena
	else:
		told.emit(_arena(place), 0)


func _stands(dt: float) -> void:
	for place: int in arenas.keys():
		var a: Dictionary = arenas[place]
		a.t += dt
		if a.stage == CLOSES:
			if a.t > Catalog.DOMINION.rests:
				arenas.erase(place)
			continue
		for id: int in a.all.keys():
			var p: Variant = world.feet(id)
			if p != null and a.stage == OPENS:
				continue
			var here: bool = p != null and world.place_of(p) == place
			if here:
				a.all[id] = true
			elif p == null or a.all[id] or a.t > Catalog.DOMINION.arrives:  # dead, gone, or never come
				_leaves(place, id)


# ---- the figures of a Sandstorm: they look like whoever has called it and run about in it. Where to, chance decides here; everybody is told each stretch of their way
func _clone(n: int) -> Array:
	var q: Dictionary = clones[n]
	return [CLONE, q.who, q.token, q.i, q.stands, q.from, q.to, q.t]


func _spreads(who: int, token: int, k: Dictionary) -> void:
	for i: int in Catalog.CLONES.many:
		figures -= 1
		clones[figures] = {"who": who, "token": token, "i": i, "stands": false, "mid": k.point, "wide": k.skill.radius * Catalog.CLONES.rim}
		_rises(figures)


func _somewhere(q: Dictionary) -> Vector3:
	return q.mid + Vector3.FORWARD.rotated(Vector3.UP, luck.randf() * TAU) * q.wide * sqrt(luck.randf())


func _rises(n: int) -> void:
	var q: Dictionary = clones[n]
	q.from = q.mid
	for i in 4:
		var p: Vector3 = world.floor_(_somewhere(q))
		if world.tunnel(q.mid, p):  # not behind a wall
			q.from = p
			break
	q.stands = true
	_runs_on(n)


func _runs_on(n: int) -> void:  # the next stretch of its way
	var q: Dictionary = clones[n]
	q.to = q.from
	q.t = 0.0
	q.long = 0.25  # no way found: it stands, and tries again
	for i in 4:
		var off: Vector3 = (_somewhere(q) - q.from) * Vector3(1, 0, 1)
		var p: Vector3 = world.floor_(q.from + off.limit_length(Catalog.CLONES.long))
		if off.length() < Catalog.CLONES.short or not world.tunnel(q.from, p):
			continue
		q.to = p
		q.long = Execution._far(q.from, p) / Catalog.CLONES.speed
		break
	told.emit(_clone(n), 0)


func _crumbles(n: int) -> void:
	var q: Dictionary = clones[n]
	if not q.stands:
		return
	q.from = _feet(n)
	q.to = q.from
	q.stands = false
	q.t = 0.0
	told.emit(_clone(n), 0)


func _wander(dt: float) -> void:
	for n: int in clones.keys():
		var q: Dictionary = clones[n]
		if not casters.has(q.who) or not casters[q.who].run.casts.has(q.token):  # the storm is over
			clones.erase(n)
			continue
		q.t += dt
		if not q.stands:
			if q.t >= Catalog.CLONES.rises:
				_rises(n)
		elif q.t >= q.long:
			q.from = q.to
			_runs_on(n)


func word_strikes(foot: Vector3, reaches: float, by: int) -> void:  # a word of Kirren (words/words.gd). by: -1 nobody
	for n: int in clones:
		var q: Dictionary = clones[n]
		if not q.stands or q.who == by or not world.hurts(foot, q.from):
			continue
		var off := _feet(n) - foot
		off.y += clampf(-off.y, 0.0, 1.6)  # the nearest part of the body, as in words.gd
		if off.length() < reaches:
			_crumbles(n)
