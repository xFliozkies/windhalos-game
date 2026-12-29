# GODOT --headless --path game --script res://skills/test.gd: the rules of all seventeen skills without a picture
extends SceneTree
const Execution := preload("execution.gd")
const Catalog := preload("catalog.gd")
const Judge := preload("judge.gd")
var run := Execution.new()
var events := []
var damage := 0.0
var checks := 0
var faults := 0
var allowed := true


class Field:  # flat land, some players, perhaps a wall
	extends RefCounted
	var at := {1: Vector3.ZERO, 2: Vector3(0, 0, -10)}
	var fights := true
	var wall_z := -INF  # something solid stands here and reaches to every side
	var strangers := []

	func feet(id: int) -> Variant:
		return at.get(id)

	func enemies(id: int, near: Vector3) -> Array:
		return (
			at.keys().filter(func(k: int) -> bool: return k != id and at[k] != null and place_of(at[k]) == place_of(near)) if fights else []
		)

	func knows(id: int) -> bool:
		return not id in strangers

	func same(_id: int, _p: Vector3) -> bool:
		return true

	func outside(p: Vector3) -> bool:  # neither in a room of Remembrance nor in an arena
		return p.x < 5000.0

	func hurts(p: Vector3, q: Vector3) -> bool:
		return fights and place_of(p) == place_of(q)

	var stays := -9  # everybody is in this arena, wherever they stand
	var riders := []

	func may_take(id: int) -> bool:
		return not id in riders

	func place_of(p: Vector3) -> int:  # the arenas of this small world lie at x = 10000, 11000 ...
		return stays if stays >= 0 else -1 if p.x < 9500.0 else roundi((p.x - 10000.0) / 1000.0)

	func wall(from: Vector3, to: Vector3) -> Variant:
		if from.z > wall_z and to.z <= wall_z:
			return from.lerp(to, (from.z - wall_z) / (from.z - to.z))
		return Vector3(to.x, 0, to.z) if to.y < 0.0 else null

	func floor_(p: Vector3) -> Vector3:
		return Vector3(p.x, 0, p.z)

	func tunnel(from: Vector3, to: Vector3) -> bool:
		return wall(from, to) == null


var field: Field
var judge: Judge
var told := []
var asks := 0


func anew(loadout := [4, 5, 8, 12, 14]) -> void:
	field = Field.new()
	judge = Judge.new(field)
	told.clear()
	asks = 0
	judge.told.connect(func(v: Array, _to: int) -> void: told.append(v))
	judge.hears(1, [Judge.LOADOUT, PackedInt32Array(loadout)])
	judge.hears(1, [Judge.HOLDS, true])


func starts(id: int, goal: Vector3, who := 1) -> String:  # its ritual begins. -> why not
	asks += 1
	told.clear()
	var eyes: Vector3 = field.at[who] + Vector3.UP * 1.7
	judge.hears(who, [Judge.BEGIN, asks, id, eyes, goal])
	for v: Array in told:
		if v[0] == Judge.NO:
			return v[2]
	return ""


func cast(id: int, goal: Vector3, who := 1) -> String:  # it is spoken to its end, and cast. -> why not
	var why := starts(id, goal, who)
	if why == "":
		lasts(Catalog.rite(id) + 0.005)
		go(goal, who)
	return why


func go(goal: Vector3, who := 1) -> void:  # the left button
	judge.hears(who, [Judge.GO, field.at[who] + Vector3.UP * 1.7, goal])


func lasts(seconds: float, answers := true) -> void:
	var t := 0.0
	while t < seconds - 0.0001:
		judge.advance(1.0 / 120.0)
		t += 1.0 / 120.0
		if answers:
			for v: Array in told:
				if v[0] == Judge.HIT and judge.blows.has(v[4]):
					judge.hears(v[3], [Judge.FELT, v[4], v[5]])


func hits(who := 2) -> Array:
	return told.filter(func(v: Array) -> bool: return v[0] == Judge.HIT and v[3] == who)


func count(kind: int, what := "") -> int:
	return told.filter(func(v: Array) -> bool: return v[0] == kind and (what == "" or v[3] == what)).size()


func harm(who := 2) -> float:
	return hits(who).reduce(func(sum: float, v: Array) -> float: return sum + v[5], 0.0)


const EYES := Vector3(0, 1.7, 0)
const AHEAD := Vector3(0, 1.2, -10)


func beats_(what: String) -> Array:
	return told.filter(func(v: Array) -> bool: return v[0] == Judge.BEAT and v[3] == what)


func rituals() -> void:
	# every skill one can cast is spoken first, and does nothing until then
	for id in range(1, Catalog.RESONANCE):
		var long := Catalog.rite(id)
		check(
			long >= 0.8 and long <= 1.7 if Catalog.normal(id) else long >= 2.5 and long <= 3.0, "the ritual of %d takes %.2f s" % [id, long]
		)
		anew([id, 1 if id != 1 else 2, 4 if id != 4 else 5, 12 if id != 12 else 13, 14] if Catalog.normal(id) else [4, 5, 8, 12, id])
		check(starts(id, field.at[2]) == "", "%d begins" % id)
		lasts(long - 0.05)
		var k: Dictionary = judge.of(1).run.casts.values()[0]
		check(k.stage == "ritual" and count(Judge.CAST) == 1 and told[0][4] == Judge.RITE and hits().is_empty(), "%d: nothing yet" % id)
		check(judge.of(1).run.remaining(id) == 0.0 and beats_("impact").is_empty(), "%d: it does not rest yet" % id)
		lasts(0.1)
		check(count(Judge.CAST) == 2 and told[1][4] == Judge.READY and k.stage == "ready", "%d: then it is ready" % id)
		lasts(8.0)
		check(count(Judge.CAST) == 2 and hits().is_empty() and judge.of(1).run.remaining(id) == 0.0, "%d: and waits" % id)
		go(field.at[2])
		go(field.at[2])
		check(count(Judge.CAST) == 3 and told[2][4] in [Judge.CASTING, Judge.ACTIVE], "%d: cast once, whoever asks twice" % id)
		judge.hears(1, [Judge.STOP])
	check(Catalog.rite(Catalog.RESONANCE) == 0.0, "the passive one is not cast")

	# broken off it costs nothing: the player says so, dies, or puts the shard away
	for how: String in ["stop", "death", "away", "stop ", "death ", "away "]:  # with a space: when it is ready already
		anew()
		starts(5, field.at[2])
		lasts(0.6 if how == how.strip_edges() else 2.0)
		match how.strip_edges():
			"stop":
				judge.hears(1, [Judge.STOP])
			"death":
				field.at[1] = null
			"away":
				judge.hears(1, [Judge.HOLDS, false])
		lasts(4.0)
		check(hits().is_empty() and count(Judge.END) == 1 and judge.of(1).run.casts.is_empty(), "broken by %s: nothing comes" % how)
		field.at[1] = Vector3.ZERO
		judge.hears(1, [Judge.HOLDS, true])
		check(starts(5, field.at[2]) == "", "broken by %s: at once again" % how)

	# the eyes lead it until it ends, and the feet may have gone on
	anew([12, 5, 8, 4, 14])
	field.at[3] = Vector3(-10, 0, -2)
	starts(12, AHEAD)
	go(AHEAD)
	lasts(0.5)
	field.at[1] = Vector3(0, 0, -2)
	lasts(1.0)
	go(Vector3(-10, 1.2, -2))
	lasts(1.0)
	check(hits(2).is_empty() and hits(3).size() == 1, "it goes where one looks at the end")
	anew()
	starts(5, field.at[2])
	lasts(1.5)
	go(Vector3(0, 0, -80))
	lasts(2.0)
	check(count(Judge.NO) == 1 and count(Judge.END) == 0 and hits().is_empty(), "a goal too far: nothing")
	check(judge.of(1).run.remaining(5) == 0.0 and judge.of(1).run.hands > 0, "it costs nothing and stays ready")
	go(field.at[2])
	lasts(2.0)
	check(hits().size() == 1, "a better one, and it comes")

	# Boulder Hurl: what is pressed during the ritual does nothing
	anew()
	starts(4, AHEAD)
	lasts(0.3)
	go(AHEAD)
	judge.hears(1, [Judge.RELEASE, EYES, AHEAD])
	lasts(2.5)
	judge.hears(1, [Judge.RELEASE, EYES, AHEAD])
	check(judge.of(1).run.hands > 0 and hits().is_empty() and count(Judge.CAST) == 2, "too early: the ritual goes on, then it waits")
	go(AHEAD)
	judge.hears(1, [Judge.RELEASE, EYES, AHEAD])
	lasts(1.0)
	check(is_equal_approx(harm(), 12.0) and judge.of(1).run.hands == 0, "a short click: the least charge: %.1f" % harm())


func shard() -> void:  # the God Shard of Memory
	anew()
	judge.hears(1, [Judge.HOLDS, false])
	check(starts(5, field.at[2]) == "not held" and judge.of(1).run.casts.is_empty(), "without the shard in the hand no skill")
	check(judge.snapshot().is_empty(), "nobody holds it")
	told.clear()
	judge.hears(1, [Judge.HOLDS, true])
	judge.hears(1, [Judge.HOLDS, true])
	check(count(Judge.HOLDER) == 1 and told[0] == [Judge.HOLDER, 1, true], "everybody hears it, once")
	check(judge.snapshot() == [[Judge.HOLDER, 1, true]], "also who comes later")
	anew([4, 5, 8, 12, 16])
	cast(16, Vector3.ZERO)
	lasts(1.5)
	judge.hears(1, [Judge.HOLDS, false])
	lasts(1.0)
	check(judge.of(1).run.status("dominion") and starts(5, field.at[2]) == "not held", "put away: what runs goes on, nothing new comes")
	judge.drop(1)
	check(judge.snapshot().is_empty(), "gone with whoever leaves")
	judge.hears(2, [Judge.LOADOUT, PackedInt32Array([4, 5, 8, 12, 14])])
	judge.hears(2, [Judge.BEGIN, 1, 5, Vector3(0, 1.7, -10), Vector3.ZERO])
	check(judge.of(2).run.casts.is_empty(), "a guest who asks the host directly gets nothing")


func leviathan() -> void:
	anew()
	field.at.erase(2)
	check(cast(14, AHEAD) == "", "nobody is there: it comes all the same")
	lasts(15.5)
	var all := beats_("impact")
	check(all.size() == 5 and count(Judge.HIT) == 0 and judge.of(1).run.casts.is_empty(), "five strikes, nobody hurt: %d" % all.size())
	check(all.all(func(v: Array) -> bool: return Vector2(v[6].x, v[6].z).length() <= 26.0), "all inside the area")

	# several enemies: chance decides, never the caster, never somebody outside
	var struck := {}
	var hurt := {}
	for seed_ in 6:
		anew()
		judge.luck.seed = seed_
		field.at = {1: Vector3.ZERO, 2: Vector3(0, 0, -20), 3: Vector3(20, 0, 0), 4: Vector3(-20, 0, 0), 5: Vector3(0, 0, 27)}
		cast(14, AHEAD)
		lasts(15.5)
		for v: Array in beats_("impact"):
			struck[v[6]] = true
			check(v[6] in [field.at[2], field.at[3], field.at[4]], "under one of the enemies inside")
		for v: Array in told:
			if v[0] == Judge.HIT:
				hurt[v[3]] = true
				check(v[5] == 25.0 and v[7].y >= 9.0, "25, and high into the air")
		check(count(Judge.HIT) == 5, "one each time: %d" % count(Judge.HIT))
	check(struck.size() == 3 and hurt.keys().size() == 3, "all three get their turn: %d" % struck.size())

	# the warning stands long enough, and stays where it was. So does the area, when the caster walks on
	anew()
	cast(14, AHEAD)
	field.at[1] = Vector3(0, 0, 12)
	field.at[2] = Vector3(0, 0, -20)
	lasts(1.95)
	check(count(Judge.HIT) == 0 and beats_("impact").is_empty() and beats_("warning").size() == 1, "two seconds to run")
	lasts(0.1)
	check(count(Judge.HIT) == 0 and beats_("impact")[0][6].z == -10.0, "whoever ran is not hit")
	lasts(3.0)
	check(hits().size() == 1, "whoever stays is hit")
	field.at[2] = Vector3(0, 0, -27)
	told.clear()
	lasts(10.0)
	var mids: Array = beats_("impact").map(func(v: Array) -> float: return Vector2(v[6].x, v[6].z).length())
	check(mids.size() == 3 and mids.max() <= Catalog.EMPTY[1] + 0.01, "outside the area nobody is sought: %s" % [mids])  # chance may take a place beside them, and then its ring reaches them


func devil() -> void:  # Dust Devil throws up, and a shield can catch it
	anew([3, 4, 5, 12, 14])
	field.at[2] = Vector3(0, 0, -8)
	cast(3, Vector3(0, 1.7, -20))
	lasts(4.2)
	check(hits()[0][7].y >= 7.5 and hits()[0][7].y <= 8.5, "it throws people up")
	field.at[3] = Vector3(0, 0, -28)
	field.wall_z = -29.0  # there it stays and turns over them
	judge.of(1).run.ready.clear()
	field.at[1] = Vector3(0, 0, -20)
	cast(3, Vector3(0, 1.7, -40))
	lasts(4.2)
	var after := hits(3).slice(1)
	check(hits(3)[0][7].y >= 7.5 and after.size() >= 3, "another cast throws up again")
	check(after.all(func(v: Array) -> bool: return v[7] == Vector3.ZERO and v[5] == 4.0), "once, later it only hurts: %d" % after.size())
	check(hits().all(func(v: Array) -> bool: return not v[8]), "a blow, not a burn: Guard and Ward are asked")
	check(
		hits().all(func(v: Array) -> bool: return Vector2(v[6].x, v[6].z + 8.0).length() > 0.6 and v[6].z > -8.0),
		"it comes from the side it ran from, also when it already stands over them: else no Guard could catch it"
	)


func quicksand() -> void:  # five metres
	for far: float in [4.9, 5.1]:
		anew([7, 4, 5, 12, 14])
		check(cast(7, Vector3(0, 0, -10)) == "", "quicksand")
		var c: Dictionary = judge.of(1).run.casts.values()[0]
		check((Vector2(far, 0).length() <= c.skill.radius) == (far < 5.0), "it reaches five metres: %.1f" % far)


func arena(place := 0) -> Dictionary:
	return judge.arenas.get(place, {})


func enters(place := 0) -> void:  # what the computers of the players do when it stands
	for id: int in arena(place).all:
		if field.at.get(id) != null:
			field.at[id] = Vector3(10000 + 1000 * place + id, 0, 5)


func last(kind: int) -> Array:
	var all := told.filter(func(v: Array) -> bool: return v[0] == kind)
	return all[-1] if all else []


func dominion() -> void:
	const FIVE := [4, 5, 8, 12, 16]
	# whom it takes along
	anew(FIVE)
	field.at = {1: Vector3.ZERO, 2: Vector3(0, 0, -9.9), 3: Vector3(10.1, 0, 0), 4: Vector3(3, 0, 3), 5: Vector3(0, 30, 0)}
	field.riders = [4]
	check(starts(16, Vector3.ZERO) == "", "its ritual")
	lasts(2.6)
	check(judge.arenas.is_empty(), "2.7 seconds nothing opens")
	field.at[3] = Vector3(20, 0, 0)
	lasts(0.15)
	check(judge.arenas.is_empty(), "nor when it is only ready")
	go(Vector3.ZERO)
	check(arena().stage == Judge.OPENS and arena().all.keys() == [1, 2], "those within ten metres, no rider: %s" % [arena().all.keys()])
	check(last(Judge.ARENA)[4] == Judge.OPENS and last(Judge.ARENA)[6] == PackedInt32Array([1, 2]), "and everybody hears who")
	# held and unhurt while it opens
	judge.hears(3, [Judge.LOADOUT, PackedInt32Array([4, 5, 8, 12, 14])])
	judge.hears(3, [Judge.HOLDS, true])
	judge.hears(2, [Judge.LOADOUT, PackedInt32Array([4, 5, 8, 12, 14])])
	judge.hears(2, [Judge.HOLDS, true])
	check(starts(5, Vector3.ZERO, 2) == "busy", "whoever is held casts nothing")
	field.at[3] = Vector3(8, 0, -9.9)
	check(starts(12, Vector3(0, 1.0, -9.9), 3) == "", "somebody outside tries to hurt them")
	lasts(1.22)
	go(Vector3(0, 1.0, -9.9), 3)
	lasts(0.22)
	check(hits(2).is_empty() and judge.of(3).run.remaining(12) > 0.0, "nothing hurts them")
	lasts(0.08)
	check(arena().stage == Judge.STANDS and judge.of(1).run.status("dominion"), "a second and a half later it stands")
	check(absf(judge.of(1).run.remaining(16) - 110.0) < 0.1, "110 seconds: %.2f" % judge.of(1).run.remaining(16))
	enters()
	lasts(0.5)
	check(judge.of(1).run.casts.size() == 1, "nobody has left")
	# only its caster is stronger
	cast(12, field.at[2] + Vector3.UP)
	lasts(0.5)
	check(is_equal_approx(harm(2), 16.8), "five of a hundred stronger: %.2f" % harm(2))
	check(absf(judge.of(1).run.remaining(12) - 6.5) < 0.1, "and it rests as long as ever: %.2f" % judge.of(1).run.remaining(12))
	cast(12, field.at[1] + Vector3.UP, 2)
	lasts(0.5)
	check(is_equal_approx(harm(1), 16.0), "whoever was captured is not: %.2f" % harm(1))
	field.at[3] = Vector3(0, 0, -5)
	check(cast(5, Vector3(0, 0, 0), 3) == "", "and outside")
	lasts(2.0)
	check(not told.any(func(v: Array) -> bool: return v[0] == Judge.HIT and v[1] == 3), "nobody in there feels it")
	# thirty seconds
	var left: float = 30.0 - arena().t
	lasts(left - 0.1)
	check(arena().stage == Judge.STANDS, "thirty seconds")
	lasts(0.2)
	check(arena().stage == Judge.CLOSES and count(Judge.END, "expired") >= 1, "then it closes")
	check(last(Judge.ARENA)[6] == PackedInt32Array([1, 2]), "for both")
	field.at[1] = Vector3.ZERO
	field.at[2] = Vector3(0, 0, -9.9)
	lasts(0.5)
	check(starts(12, Vector3(0, 1.0, -9.9)) == "busy" and judge.of(1).run.casts.is_empty(), "as long as the sand lets them go nobody casts")
	lasts(8.0)
	check(judge.arenas.is_empty(), "its place is free again")
	cast(12, Vector3(0, 1.0, -9.9))
	lasts(0.5)
	check(is_equal_approx(harm(2), 16.0), "and nobody is stronger: %.2f" % harm(2))
	check(cast(16, Vector3.ZERO) == "cooldown", "it still rests")

	# the caster dies, or leaves
	for how: String in ["dies", "leaves", "goes"]:
		anew(FIVE)
		field.at[2] = Vector3(0, 0, -5)
		cast(16, Vector3.ZERO)
		lasts(1.6)
		enters()
		lasts(1.0)
		told.clear()
		match how:
			"dies":
				field.at[1] = null
			"leaves":
				field.at.erase(1)
				judge.drop(1)
			"goes":
				field.at[1] = Vector3.ZERO
		lasts(0.1)
		check(arena().stage == Judge.CLOSES and 2 in last(Judge.ARENA)[6], "the caster %s: it closes, the other one comes home" % how)

	# the captured die, leave, or never come
	for how: String in ["dies", "leaves", "away", "asks"]:
		anew(FIVE)
		field.at = {1: Vector3.ZERO, 2: Vector3(0, 0, -5), 3: Vector3(4, 0, 0)}
		cast(16, Vector3.ZERO)
		lasts(1.6)
		enters()
		lasts(1.0)
		field.at[3] = null
		lasts(0.1)
		check(arena().stage == Judge.STANDS and last(Judge.ARENA)[6] == PackedInt32Array([1, 2]), "one is dead, one still there")
		field.at[3] = Vector3(4, 0, 0)
		lasts(0.5)
		check(arena().all.keys() == [1, 2], "whoever died is not brought back")
		match how:
			"dies":
				field.at[2] = null
			"leaves":
				field.at.erase(2)
			"away":
				field.at[2] = Vector3.ZERO
			"asks":
				judge.hears(2, [Judge.OUT])
		lasts(0.1)
		check(arena().stage == Judge.CLOSES and last(Judge.ARENA)[6] == PackedInt32Array([1]), "the last one %s: it closes" % how)
	anew(FIVE)
	field.at[2] = Vector3(0, 0, -5)
	cast(16, Vector3.ZERO)
	lasts(1.6)
	field.at[1] = Vector3(10001, 0, 5)
	lasts(4.5)
	check(arena().stage == Judge.CLOSES, "somebody whose game never answers does not hold it open")

	# alone
	anew(FIVE)
	field.at.erase(2)
	cast(16, Vector3.ZERO)
	lasts(1.6)
	enters()
	lasts(29.0)
	check(arena().stage == Judge.STANDS and arena().all.size() == 1, "nobody near: it opens for the caster alone, for thirty seconds")
	judge.of(1).run.ready.clear()
	check(starts(16, field.at[1]) == "dominion", "no second one")
	judge.hears(2, [Judge.LOADOUT, PackedInt32Array(FIVE)])
	judge.hears(2, [Judge.HOLDS, true])
	field.at[2] = Vector3(10003, 0, 5)
	check(starts(16, Vector3(10003, 0, 5), 2) == "no arena", "nor one inside of it")
	anew(FIVE)
	field.fights = false
	cast(16, Vector3.ZERO)
	lasts(1.6)
	check(arena().all.keys() == [1], "in peace nobody is taken along")

	# broken off while it opens
	anew(FIVE)
	field.at[2] = Vector3(0, 0, -5)
	cast(16, Vector3.ZERO)
	lasts(0.3)
	judge.hears(1, [Judge.STOP])
	check(arena().stage == Judge.CLOSES and judge.of(1).run.remaining(16) == 0.0, "broken off: everybody is let go")

	# two at the same time
	anew(FIVE)
	field.at = {1: Vector3.ZERO, 2: Vector3(0, 0, -5), 3: Vector3(100, 0, 0), 4: Vector3(100, 0, -5)}
	judge.hears(3, [Judge.LOADOUT, PackedInt32Array(FIVE)])
	judge.hears(3, [Judge.HOLDS, true])
	starts(16, Vector3.ZERO)
	starts(16, field.at[3], 3)
	lasts(2.72)
	go(Vector3.ZERO)
	go(field.at[3], 3)
	lasts(1.58)
	check(judge.arenas.size() == 2 and arena(0).all.keys() == [1, 2] and arena(1).all.keys() == [3, 4], "two arenas, each with its own")
	enters(0)
	enters(1)
	lasts(1.0)
	cast(12, field.at[2] + Vector3.UP)
	lasts(0.5)
	check(hits(2).size() == 1 and hits(3).is_empty() and hits(4).is_empty(), "nobody strikes into the other")
	field.at[2] = null
	lasts(0.1)
	check(arena(0).stage == Judge.CLOSES and arena(1).stage == Judge.STANDS, "one ends, the other goes on")
	check(
		judge.snapshot().filter(func(v: Array) -> bool: return v[0] == Judge.ARENA).size() == 1,
		"whoever comes later hears of the one that stands"
	)


func stand_() -> Array:  # the figures that stand
	return judge.clones.keys().filter(func(n: int) -> bool: return judge.clones[n].stands)


func clones() -> void:
	anew([1, 4, 5, 12, 14])
	field.at[2] = Vector3(0, 0, -30)
	cast(1, Vector3.ZERO)
	lasts(0.1)
	check(stand_().size() == 4 and count(Judge.CLONE) >= 4, "four figures")
	check(judge.snapshot().filter(func(v: Array) -> bool: return v[0] == Judge.CLONE).size() == 4, "also for whoever comes later")
	var ways := {}
	for i in 20:
		lasts(0.1)
		for n: int in stand_():
			var p := judge._feet(n)
			check(Vector2(p.x, p.z).length() <= 10.0, "they stay in the storm")
			ways.get_or_add(n, []).append(p)
	for n: int in ways:
		var far := 0.0
		for i in range(1, ways[n].size()):
			far += ways[n][i].distance_to(ways[n][i - 1])
		check(far > 10.0, "each of them runs: %.1f m" % far)
	# somebody strikes one
	judge.hears(2, [Judge.LOADOUT, PackedInt32Array([1, 4, 5, 12, 14])])
	judge.hears(2, [Judge.HOLDS, true])
	var one: int = stand_()[0]
	judge.clones[one].from = Vector3(0, 0, -8)
	judge.clones[one].to = Vector3(0, 0, -8)
	judge.clones[one].t = 0.0
	judge.clones[one].long = 60.0
	told.clear()
	judge.hears(1, [Judge.STOP])
	field.at[1] = Vector3(0, 0, 9)
	check(cast(4, Vector3(0, 1.0, -8), 2) == "", "a boulder at it")
	judge.hears(2, [Judge.RELEASE, Vector3(0, 1.7, -30), Vector3(0, 1.0, -8)])
	lasts(1.0)
	check(not one in stand_() or judge.clones[one].from != Vector3(0, 0, -8), "it has fallen apart")
	check(count(Judge.HIT) == 0 and judge.of(2).stacks == 0, "nobody is hurt, no shard for it")
	var fell := told.filter(func(v: Array) -> bool: return v[0] == Judge.CLONE and not v[4])
	check(fell.size() == 1 and count(Judge.END, "struck") == 1, "one of them, and the stone lies there")
	lasts(1.2)
	check(stand_().size() == 4, "a second later there are four again")
	# a word of Kirren, not the one of its own caster
	anew([1, 4, 5, 12, 14])
	cast(1, Vector3.ZERO)
	lasts(0.1)
	one = stand_()[0]
	judge.word_strikes(judge._feet(one), 0.5, 1)
	check(one in stand_(), "their own words do nothing to them")
	judge.word_strikes(judge._feet(one), 0.5, 2)
	check(not one in stand_(), "those of others do")
	lasts(0.9)
	check(not one in stand_(), "one second")
	lasts(0.2)
	check(one in stand_(), "then it rises")
	# never sought by the Leviathan
	anew([1, 4, 5, 12, 14])
	field.at = {1: Vector3.ZERO, 2: Vector3(0, 0, -15)}
	judge.hears(2, [Judge.LOADOUT, PackedInt32Array([1, 4, 5, 12, 14])])
	judge.hears(2, [Judge.HOLDS, true])
	cast(1, Vector3.ZERO)
	field.at[1] = null  # dead: only the figures would be there
	judge.casters[1].run.casts.values()
	field.at[1] = Vector3(0, 0, 60)
	cast(14, Vector3.ZERO, 2)
	var token: int = judge.of(2).run.serial
	for i in 40:
		var goal: Vector3 = judge._lock(token, 0, 2)
		check(not stand_().any(func(n: int) -> bool: return judge._feet(n).distance_to(goal) < 0.001), "it never seeks one")
	# the storm ends
	anew([1, 4, 5, 12, 14])
	cast(1, Vector3.ZERO)
	lasts(6.1)
	check(judge.clones.is_empty() and judge.of(1).run.casts.is_empty(), "with the storm they are gone")


func rules() -> void:
	# who may
	anew()
	check(cast(11, AHEAD) == "not chosen", "a skill that is in no place")
	field.strangers = [1]
	check(cast(4, AHEAD) == "unknown", "without a God Shard")
	field.strangers = []
	judge.hears(1, [Judge.LOADOUT, PackedInt32Array([4, 4, 8, 12, 14])])
	judge.hears(1, [Judge.LOADOUT, PackedInt32Array([4, 5, 8, 14, 12])])
	check(judge.of(1).loadout == PackedInt32Array([4, 5, 8, 12, 14]), "a loadout that does not fit")
	judge.hears(1, [Judge.BEGIN, 90, 4, Vector3(30, 1.7, 0), AHEAD])
	check(judge.of(1).run.casts.is_empty(), "eyes far from the body")
	field.at[1] = null
	judge.hears(1, [Judge.BEGIN, 91, 4, EYES, AHEAD])
	check(judge.of(1).run.casts.is_empty(), "the dead cast nothing")

	# 1 Sandstorm, 2 Shifting Sands, 7 Quicksand: no harm, they end
	for q: Array in [[1, 6.0], [2, 2.0], [7, 5.0]]:
		anew([q[0], 4, 5, 12, 14])
		check(cast(q[0], field.at[2] if q[0] == 7 else Vector3.ZERO) == "", "cast %d" % q[0])
		lasts(q[1] - 0.1)
		check(judge.of(1).run.casts.size() == 1, "%d goes on" % q[0])
		if q[0] == 2:
			check(cast(4, AHEAD) == "busy", "sand on the wind attacks nobody")
		lasts(0.2)
		check(judge.of(1).run.casts.is_empty() and hits().is_empty(), "%d ends, nobody is hurt" % q[0])

	# 3 Dust Devil
	anew([3, 4, 5, 12, 14])
	field.at[2] = Vector3(0, 0, -8)
	cast(3, Vector3(0, 1.7, -20))
	lasts(4.2)
	check(hits().size() >= 1 and hits().size() <= 2 and hits()[0][9] == 0.0, "Dust Devil passes over, without stun: %d" % hits().size())
	anew([3, 4, 5, 12, 14])
	field.wall_z = -6.0
	field.at[2] = Vector3(0, 0, -20)
	cast(3, Vector3(0, 1.7, -20))
	lasts(4.2)
	check(hits().is_empty() and told.filter(func(v: Array) -> bool: return v[0] == Judge.BEAT)[-1][5].z > -6.0, "it stops at a wall")

	# 4 Boulder Hurl
	anew()
	cast(4, AHEAD)
	lasts(1.0)
	check(hits().is_empty() and judge.of(1).run.hands > 0, "it waits as long as the button is held")
	lasts(2.0)
	judge.hears(1, [Judge.RELEASE, EYES, AHEAD])
	lasts(1.0)
	check(hits().size() == 1 and is_equal_approx(harm(), 20.0) and count(Judge.END, "struck") == 1, "a full one: %.1f" % harm())
	lasts(8.0)
	cast(4, AHEAD)
	judge.hears(1, [Judge.RELEASE, EYES, AHEAD])
	lasts(1.0)
	check(absf(harm() - 12.0) < 0.05, "a quick one: %.1f" % harm())
	check(cast(4, AHEAD) == "cooldown", "it rests")
	lasts(8.0)
	field.wall_z = -5.0
	cast(4, AHEAD)
	judge.hears(1, [Judge.RELEASE, EYES, AHEAD])
	lasts(1.0)
	check(hits().is_empty() and count(Judge.END, "struck") == 1, "a wall stops it")
	lasts(8.0)
	cast(4, AHEAD)
	judge.hears(1, [Judge.STOP])
	check(judge.of(1).run.casts.is_empty() and cast(4, AHEAD) == "", "left alone it costs nothing")

	# 5 Sand Spikes, at the rim
	for far: float in [2.95, 3.05]:
		anew()
		field.at[2] = Vector3(far, 0, -10)
		cast(5, Vector3(0, 0, -10))
		lasts(1.45)
		check(hits().is_empty(), "the warning hurts nobody")
		lasts(1.0)
		check(hits().size() == (1 if far < 3.0 else 0), "the rim of the spikes at %.2f m" % far)
	check(cast(12, AHEAD) == "" and cast(5, Vector3(0, 0, -80)) != "", "too far")

	# 6 Stone Barrage: one aims between the stones
	anew([6, 4, 5, 12, 14])
	field.at[3] = Vector3(-10, 0, 0)
	cast(6, AHEAD)
	lasts(1.0)
	judge.hears(1, [Judge.AIM, EYES, Vector3(-10, 1.2, 0)])
	lasts(3.0)
	check(hits(2).size() == 2 and hits(3).size() == 3, "five stones, turned in the middle: %d and %d" % [hits(2).size(), hits(3).size()])
	check(judge.of(1).stacks == 1, "one cast, one shard")

	# 8 Sandstone Armor
	anew()
	cast(8, Vector3.ZERO)
	judge.hears(1, [Judge.SHELL, 0.4])
	judge.hears(1, [Judge.SHELL, 0.9])
	check(count(Judge.ARMOR) == 1 and judge.of(1).run.status("armor"), "the armor only gets less")
	judge.hears(1, [Judge.SHELL, 0.0])
	check(count(Judge.END, "broken") == 1 and not judge.of(1).run.status("armor"), "and breaks")

	# 9 Burrowing Strike
	anew([9, 4, 5, 12, 14])
	check(cast(9, Vector3(0, 0, -10)) == "", "it dives")
	lasts(0.6)
	check(hits().is_empty() and cast(4, AHEAD) == "busy", "under the ground")
	lasts(0.2)
	check(hits().size() == 1, "and comes up")
	anew([9, 4, 5, 12, 14])
	field.wall_z = -5.0
	check(cast(9, Vector3(0, 0, -10)) == "blocked", "not through a wall")

	# 10 Fissure, 12 Sand Lance: everybody on the way, once
	for id: int in [10, 12]:
		anew([id, 4, 5, 1, 14])
		field.at = {1: Vector3.ZERO, 2: Vector3(0, 0, -10), 3: Vector3(0.2, 0, -20), 4: Vector3(6, 0, -15)}
		cast(id, Vector3(0, 1.0, -30))
		lasts(2.2)
		check(hits(2).size() == 1 and hits(3).size() == 1 and hits(4).is_empty(), "%d: each once, and not beside it" % id)
	anew([12, 4, 5, 1, 14])
	field.at[3] = Vector3(0, 0, -20)
	field.wall_z = -15.0
	cast(12, Vector3(0, 1.0, -30))
	lasts(1.5)
	check(hits(2).size() == 1 and hits(3).is_empty() and count(Judge.END, "struck") == 1, "the lance stops at a wall")

	# 11 Scorching Sands
	anew([11, 4, 5, 12, 14])
	cast(11, Vector3(0, 0, -10))
	lasts(2.1)
	var burnt := hits().size()
	field.at[2] = Vector3(0, 0, -20)
	lasts(4.0)
	check(burnt == 5 and hits().size() == 5, "it burns only whoever stands on it: %d" % burnt)

	# 13 Rockfall
	anew([13, 4, 5, 12, 14])
	cast(13, Vector3(0, 0, -10))
	lasts(4.5)
	var rocks := told.filter(func(v: Array) -> bool: return v[0] == Judge.BEAT and v[3] == "impact")
	check(rocks.size() == 3 and hits().size() == 1 and rocks[1][5].distance_to(rocks[0][5]) > 3.0, "three rocks at three places")

	# 14 Call of the Leviathan
	anew()
	check(cast(14, AHEAD) == "", "it is called")
	field.at[2] = Vector3(0, 0, -20)  # they run out of the first circle
	lasts(2.1)
	check(hits().is_empty() and count(Judge.BEAT) == 2 and told[-1][5].z == -10.0, "the circle stays where it was")
	lasts(3.0)
	check(hits().size() == 1, "whoever stays is hit")
	lasts(10.6)
	check(hits().size() == 4 and judge.of(1).run.casts.is_empty(), "five times, once missed: %d" % hits().size())

	# 15 Judgment of the Sun
	anew([4, 5, 8, 12, 15])
	cast(15, Vector3(0, 0, -10))
	lasts(1.9)
	check(hits().is_empty() and count(Judge.CAST) == 3, "the sun is summoned")
	check(absf(Catalog.rite(15) + Catalog.definition(15).cast_time - 4.5) < 0.5, "about four and a half seconds until it burns")
	lasts(1.0)
	check(hits().size() >= 2 and cast(8, Vector3.ZERO) == "busy", "it burns, and the hands are bound")
	told.clear()
	field.at[2] = Vector3(0, 0, -40)
	judge.hears(1, [Judge.AIM, EYES, Vector3(0, 0, -30)])
	lasts(1.0)
	var beam: Vector3 = told.filter(func(v: Array) -> bool: return v[0] == Judge.BEAM)[-1][3]
	check(beam.z < -16.5 and beam.z > -18.2, "slower than somebody who runs: %.1f" % beam.z)
	field.at[2] = Vector3(0, 0, -12)
	told.clear()
	lasts(0.8)
	check(not hits().is_empty() and hits()[0][5] == 2.0, "the glass it leaves burns a little")
	judge.hears(1, [Judge.STOP])
	told.clear()
	lasts(4.0)
	check(judge.of(1).run.casts.is_empty() and judge.trails.is_empty(), "broken off, and nothing goes on burning")

	# 16 Dominion of the Sands
	anew([4, 6, 13, 12, 16])
	field.stays = 0
	cast(12, Vector3(10, 1.7, 0))
	lasts(1.5)
	var rests := judge.of(1).run.remaining(12)
	check(cast(16, Vector3.ZERO) == "", "the sand form")
	lasts(1.6)
	check(absf(rests - judge.of(1).run.remaining(12) - 1.6 - Catalog.rite(16)) < 0.03, "what rested already goes on as it was")
	cast(4, AHEAD)
	lasts(2.0)
	judge.hears(1, [Judge.RELEASE, EYES, AHEAD])
	field.at[3] = Vector3(2, 0, -10)
	lasts(1.0)
	check(is_equal_approx(harm(2), 21.0) and hits(3).size() == 1, "stronger, and stones fly: %.1f" % harm(2))
	check(absf(judge.of(1).run.remaining(4) - 7.0) < 0.05, "ready as late as ever: %.2f" % judge.of(1).run.remaining(4))
	cast(6, AHEAD)
	lasts(0.1)
	cast(13, Vector3(0, 0, -10))
	lasts(5.0)
	rocks = told.filter(func(v: Array) -> bool: return v[0] == Judge.BEAT and v[3] == "impact" and v[2] == told[0][2])
	check(rocks.size() == 4, "four rocks: %d" % rocks.size())
	judge.of(1).loadout = PackedInt32Array([4, 6, 13, 12, 14])
	check(cast(14, AHEAD) == "dominion", "no other ultimate")
	lasts(24.0)
	check(not judge.of(1).run.status("dominion"), "it ends")

	# the same with spikes, a lance and a crack
	anew([5, 10, 12, 4, 16])
	field.stays = 0
	cast(16, Vector3.ZERO)
	lasts(1.6)
	field.at = {1: Vector3.ZERO, 2: Vector3(4.2, 0, -10)}
	cast(5, Vector3(0, 0, -10))
	lasts(2.0)
	check(hits().size() == 1, "wider spikes")
	var side := Vector3(0, 0, -1).rotated(Vector3.UP, 0.5)
	field.at[2] = Vector3(0, 0, -10) + side * 8.0
	cast(10, Vector3(0, 1.0, -30))
	lasts(2.2)
	check(hits().size() == 1, "a branch of the crack")
	field.at[2] = Vector3(0, 0, -6)
	cast(12, Vector3(0, 1.0, -30))
	lasts(1.5)
	check(hits().size() >= 2, "the lance leaves something behind: %d" % hits().size())

	# 17 Desert Resonance
	anew([11, 4, 5, 12, 14])
	judge.of(1).stacks = 5
	cast(4, AHEAD)
	lasts(2.0)
	check(judge.of(1).stacks == 5, "charging takes no shard")
	judge.hears(1, [Judge.RELEASE, EYES, AHEAD])
	lasts(1.0)
	check(is_equal_approx(harm(), 22.0) and judge.of(1).stacks == 1, "a tenth stronger, then from the beginning: %.1f" % harm())
	lasts(8.0)
	cast(4, AHEAD)
	judge.hears(1, [Judge.RELEASE, EYES, AHEAD])
	lasts(1.0, false)
	var n: int = hits()[0][4]
	judge.hears(3, [Judge.FELT, n, 20.0])
	check(judge.of(1).stacks == 1, "only whoever was hit says so")
	judge.hears(2, [Judge.FELT, n, 0.0])
	judge.hears(2, [Judge.FELT, n, 20.0])
	check(judge.of(1).stacks == 1, "a blow that a shield caught brings nothing")

	# peace, death, those who leave and those who come later
	anew()
	field.fights = false
	cast(5, Vector3(0, 0, -10))
	lasts(2.0)
	check(hits().is_empty() and cast(14, AHEAD) == "", "where nobody may hurt anybody")
	lasts(15.5)
	check(count(Judge.HIT) == 0 and beats_("impact").size() == 5, "it leaps there too, and hurts nobody")
	anew([4, 5, 8, 12, 16])
	cast(16, Vector3.ZERO)
	lasts(2.0)
	judge.of(1).stacks = 3
	var late := judge.snapshot()
	check(late.size() == 4 and late[1][4] == Judge.ACTIVE and late[1][7] > 0.4, "somebody who comes later sees it")
	field.at[1] = null
	told.clear()
	lasts(0.1)
	check(count(Judge.END) == 1 and judge.of(1).stacks == 0 and judge.snapshot().size() == 1, "death ends everything, only the shard stays")
	anew()
	cast(5, Vector3(0, 0, -10))
	judge.drop(1)
	lasts(2.0)
	check(hits().is_empty() and judge.casters.is_empty(), "whoever leaves takes it along")
	anew()  # two at once
	judge.hears(2, [Judge.LOADOUT, PackedInt32Array([4, 5, 8, 12, 14])])
	judge.hears(2, [Judge.HOLDS, true])
	starts(5, Vector3(0, 0, -10))
	asks += 1
	judge.hears(2, [Judge.BEGIN, asks, 5, Vector3(0, 1.7, -10), Vector3.ZERO])
	lasts(Catalog.rite(5) + 0.01)
	go(Vector3(0, 0, -10))
	go(Vector3.ZERO, 2)
	lasts(2.0)
	check(hits(1).size() == 1 and hits(2).size() == 1, "two at the same time")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		faults += 1
		printerr("FAILED ", label)


func contact(token: int, kind: String, index: int, at: float, from: Vector3, to: Vector3) -> void:
	events.append([kind, index, at, from, to])
	run.hit(token, 2)
	check(not run.hit(token, 2), "duplicate contact")


func apply_hit(token: int, target: int, amount: float) -> bool:
	check(not run.hit(token, target), "reentrant contact")
	damage += amount
	return true


func confirms(token: int, from: Vector3, to: Vector3) -> bool:  # the ritual is spoken to its end, and it is cast
	var yes := run.confirm(token, from, to)
	if yes:
		var long := Catalog.rite(run.casts[token].skill.id)
		run.advance(long - 0.001)
		check(run.casts[token].stage == "ritual", "nothing before the ritual is over")
		check(not run.go(token), "nor can it be cast")
		run.advance(0.001 + 1e-9)
		check(run.casts[token].stage == "ready" and run.go(token), "then it can")
	return yes


func _initialize() -> void:
	rituals()
	shard()
	leviathan()
	devil()
	quicksand()
	dominion()
	clones()
	rules()
	for id in range(1, 18):
		var d := Catalog.definition(id)
		check(d.id == id and d.phrase == d.phrase.to_lower() and not d.phrase.contains("*"), "invocation %d" % id)
	check(Catalog.definition(10).phrase == "mor vem", "the phrase of Fissure")
	var words: Dictionary = (load("res://words/words.gd") as Script).get_script_constant_map().LIST
	for id in range(1, 17):
		check(not words.has(Catalog.definition(id).phrase), "no skill is spoken like a word that is thrown: %d" % id)
	check(run.begin(4, 1) == 0, "missing host validator")
	run.validate = func(_id: int, _point: Variant) -> bool: return allowed
	run.resolve = apply_hit
	run.effect.connect(contact)
	for id in [-1, 0, 17, 18]:
		check(run.begin(id, 1) == 0, "non-castable ID")
	var token := run.begin(4, 1)
	check(token > 0 and run.begin(4, 1) == 0 and run.begin(5, 2) == 0, "exclusive targeting")
	check(not run.confirm(token, Vector3.ZERO, Vector3.INF), "invalid target")
	check(not run.confirm(token, Vector3.ZERO, Vector3.RIGHT * 41), "out of range")
	run.cancel(token)
	check(run.remaining(4) == 0 and run.begin(4, 1) == 0, "cancel and replay")
	token = run.begin(4, 2)
	check(confirms(token, Vector3.ZERO, Vector3.RIGHT), "begin charge")
	run.advance(3)
	check(events.is_empty() and run.release(token) and not run.release(token), "manual release once")
	check(run.casts[token].charge == 2 and is_equal_approx(run.remaining(4), 8.0), "charge cap")
	run.advance(0.5)
	run.advance(2)
	check(events.size() == 2 and events[0][4] == events[1][3] and events[1][4] == Vector3.RIGHT * 40, "continuous sweep")
	check(damage == 20 and not run.hit(token, 2) and run.casts.is_empty(), "one projectile hit per target")
	check(run.begin(4, 3) == 0, "cooldown")
	run.advance(6)
	token = run.begin(4, 3)
	check(token > 0, "cooldown expiry")
	confirms(token, Vector3.ZERO, Vector3.RIGHT)
	allowed = false
	check(not run.release(token) and run.hands == 0, "revalidate at release")
	allowed = true
	token = run.begin(5, 4)
	confirms(token, Vector3.ZERO, Vector3.RIGHT)
	run.advance(1)
	run.cancel(token)
	run.advance(1)
	check(damage == 20 and run.remaining(5) == 0, "windup interrupted")
	token = run.begin(8, 5)
	confirms(token, Vector3.ZERO, Vector3.ZERO)
	check(run.status("armor"), "buff begins")
	run.advance(5)
	check(not run.status("armor") and run.casts.is_empty(), "buff expiry")
	token = run.begin(11, 6)
	confirms(token, Vector3.ZERO, Vector3.RIGHT)
	run.advance(6)
	check(damage == 60 and run.casts.is_empty(), "ten ticks despite frame gap")
	token = run.begin(15, 7)
	confirms(token, Vector3.ZERO, Vector3.RIGHT)
	run.advance(2.0)
	check(run.hands == token and run.begin(8, 8) == 0, "exclusive channel")
	run.cancel(token, "interrupted")
	run.advance(7)
	check(damage == 65, "channel stopped")
	run.clear()
	events.clear()
	damage = 0
	var start := run.now
	run.retarget = func(_token: int, i: int) -> Variant: return null if i == 1 else Vector3.RIGHT * (i + 1)
	token = run.begin(14, 1)
	confirms(token, Vector3.ZERO, Vector3.RIGHT)
	start += Catalog.rite(14)
	check(events.size() == 1 and damage == 0, "immediate warning without damage")
	run.advance(14)
	var offsets := [0, 2, 6, 8, 9, 11, 12, 14]
	check(events.size() == offsets.size() and damage == 100, "skip invalid slot")
	for i in mini(events.size(), offsets.size()):
		check(is_equal_approx(events[i][2], start + offsets[i]) and events[i][4] == events[i - i % 2][4], "fixed warning %d" % i)
	check(run.casts.has(token), "last dive")
	run.advance(1.4)
	check(run.casts.is_empty(), "dive finished")
	run.clear()
	events.clear()
	damage = 0
	start = run.now
	run.retarget = func(_token: int, i: int) -> Vector3: return Vector3.RIGHT * (i + 1)
	token = run.begin(14, 1)
	confirms(token, Vector3.ZERO, Vector3.RIGHT)
	start += Catalog.rite(14)
	for step in [2, 1, 2, 1, 2, 1, 2, 1, 2]:
		run.advance(step)
	check(events.size() == 10 and damage == 125, "all five eruptions hit once each")
	for i in mini(10, events.size()):
		var expected := [0, 2, 3, 5, 6, 8, 9, 11, 12, 14]
		check(is_equal_approx(events[i][2], start + expected[i]), "eruption schedule %d" % i)
	run.clear()
	check(run.ready.is_empty() and run.hands == 0, "session cleanup")
	print("Skill execution: %d checks, %d failures" % [checks, faults])
	quit(1 if faults else 0)
