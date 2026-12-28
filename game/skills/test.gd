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

	func enemies(id: int, _near: Vector3) -> Array:
		return at.keys().filter(func(k: int) -> bool: return k != id and at[k] != null) if fights else []

	func knows(id: int) -> bool:
		return not id in strangers

	func same(_id: int, _p: Vector3) -> bool:
		return true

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


func cast(id: int, goal: Vector3, who := 1) -> String:  # -> why not
	asks += 1
	told.clear()
	var eyes: Vector3 = field.at[who] + Vector3.UP * 1.7
	judge.hears(who, [Judge.BEGIN, asks, id, eyes, goal])
	for v: Array in told:
		if v[0] == Judge.NO:
			return v[2]
	return ""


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
	check(is_equal_approx(harm(), 12.0), "a quick one: %.1f" % harm())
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
	field.at.erase(2)
	check(cast(14, AHEAD) == "nobody" and judge.of(1).run.remaining(14) == 0.0, "nobody is there")
	field.at[2] = Vector3(0, 0, -10)
	check(cast(14, AHEAD) == "", "it is called")
	field.at[2] = Vector3(0, 0, -20)  # they run out of the first circle
	lasts(2.1)
	check(hits().is_empty() and count(Judge.BEAT) == 2 and told[-1][5].z == -10.0, "the circle stays where it was")
	lasts(3.0)
	check(hits().size() == 1, "whoever stays is hit")
	lasts(7.6)
	check(hits().size() == 3 and judge.of(1).run.casts.is_empty(), "four times: %d" % hits().size())

	# 15 Judgment of the Sun
	anew([4, 5, 8, 12, 15])
	cast(15, Vector3(0, 0, -10))
	lasts(3.4)
	check(hits().is_empty() and count(Judge.CAST) == 1, "the sun is summoned")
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
	cast(12, Vector3(10, 1.7, 0))
	lasts(1.5)
	var rests := judge.of(1).run.remaining(12)
	check(cast(16, Vector3.ZERO) == "", "the sand form")
	lasts(1.1)
	check(absf(rests - judge.of(1).run.remaining(12) - 1.1) < 0.02, "what rested already goes on as it was")
	cast(4, AHEAD)
	lasts(2.0)
	judge.hears(1, [Judge.RELEASE, EYES, AHEAD])
	field.at[3] = Vector3(2, 0, -10)
	lasts(1.0)
	check(is_equal_approx(harm(2), 23.0) and hits(3).size() == 1, "stronger, and stones fly: %.1f" % harm(2))
	check(absf(judge.of(1).run.remaining(4) - 5.4) < 0.05, "ready sooner: %.2f" % judge.of(1).run.remaining(4))
	cast(6, AHEAD)
	lasts(0.1)
	cast(13, Vector3(0, 0, -10))
	lasts(5.0)
	rocks = told.filter(func(v: Array) -> bool: return v[0] == Judge.BEAT and v[3] == "impact" and v[2] == told[0][2])
	check(rocks.size() == 4, "four rocks: %d" % rocks.size())
	judge.of(1).loadout = PackedInt32Array([4, 6, 13, 12, 14])
	check(cast(14, AHEAD) == "dominion", "no other ultimate")
	lasts(6.0)
	check(not judge.of(1).run.status("dominion"), "it ends")

	# the same with spikes, a lance and a crack
	anew([5, 10, 12, 4, 16])
	cast(16, Vector3.ZERO)
	lasts(1.1)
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
	check(hits().is_empty() and cast(14, AHEAD) == "nobody", "where nobody may hurt anybody")
	anew([4, 5, 8, 12, 16])
	cast(16, Vector3.ZERO)
	lasts(2.0)
	judge.of(1).stacks = 3
	check(judge.snapshot().size() == 2 and judge.snapshot()[0][7] > 0.9, "somebody who comes later sees it")
	field.at[1] = null
	told.clear()
	lasts(0.1)
	check(count(Judge.END) == 1 and judge.of(1).stacks == 0 and judge.snapshot().is_empty(), "death ends everything")
	anew()
	cast(5, Vector3(0, 0, -10))
	judge.drop(1)
	lasts(2.0)
	check(hits().is_empty() and judge.casters.is_empty(), "whoever leaves takes it along")
	anew()  # two at once
	judge.hears(2, [Judge.LOADOUT, PackedInt32Array([4, 5, 8, 12, 14])])
	cast(5, Vector3(0, 0, -10))
	asks += 1
	judge.hears(2, [Judge.BEGIN, asks, 5, Vector3(0, 1.7, -10), Vector3.ZERO])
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


func _initialize() -> void:
	rules()
	for id in range(1, 18):
		var d := Catalog.definition(id)
		check(d.id == id and d.phrase == d.phrase.to_lower() and not d.phrase.contains("*"), "invocation %d" % id)
	check(Catalog.definition(10).phrase == "tak mor", "rift phrase")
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
	check(run.confirm(token, Vector3.ZERO, Vector3.RIGHT), "begin charge")
	run.advance(3)
	check(events.is_empty() and run.release(token) and not run.release(token), "manual release once")
	check(run.casts[token].charge == 2 and run.remaining(4) == 8, "charge cap")
	run.advance(0.5)
	run.advance(2)
	check(events.size() == 2 and events[0][4] == events[1][3] and events[1][4] == Vector3.RIGHT * 40, "continuous sweep")
	check(damage == 20 and not run.hit(token, 2) and run.casts.is_empty(), "one projectile hit per target")
	check(run.begin(4, 3) == 0, "cooldown")
	run.advance(6)
	token = run.begin(4, 3)
	check(token > 0, "cooldown expiry")
	run.confirm(token, Vector3.ZERO, Vector3.RIGHT)
	allowed = false
	check(not run.release(token) and run.hands == 0, "revalidate at release")
	allowed = true
	token = run.begin(5, 4)
	run.confirm(token, Vector3.ZERO, Vector3.RIGHT)
	run.advance(1)
	run.cancel(token)
	run.advance(1)
	check(damage == 20 and run.remaining(5) == 0, "windup interrupted")
	token = run.begin(8, 5)
	run.confirm(token, Vector3.ZERO, Vector3.ZERO)
	check(run.status("armor"), "buff begins")
	run.advance(5)
	check(not run.status("armor") and run.casts.is_empty(), "buff expiry")
	token = run.begin(11, 6)
	run.confirm(token, Vector3.ZERO, Vector3.RIGHT)
	run.advance(6)
	check(damage == 60 and run.casts.is_empty(), "ten ticks despite frame gap")
	token = run.begin(15, 7)
	run.confirm(token, Vector3.ZERO, Vector3.RIGHT)
	run.advance(3.5)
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
	run.confirm(token, Vector3.ZERO, Vector3.RIGHT)
	check(events.size() == 1 and damage == 0, "immediate warning without damage")
	run.advance(11)
	var offsets := [0, 2, 6, 8, 9, 11]
	check(events.size() == offsets.size() and damage == 75, "skip invalid slot")
	for i in mini(events.size(), offsets.size()):
		check(events[i][2] == start + offsets[i] and events[i][4] == events[i - i % 2][4], "fixed warning %d" % i)
	check(run.casts.has(token), "last dive")
	run.advance(1.4)
	check(run.casts.is_empty(), "dive finished")
	run.clear()
	events.clear()
	damage = 0
	start = run.now
	run.retarget = func(_token: int, i: int) -> Vector3: return Vector3.RIGHT * (i + 1)
	token = run.begin(14, 1)
	run.confirm(token, Vector3.ZERO, Vector3.RIGHT)
	for step in [2, 1, 2, 1, 2, 1, 2]:
		run.advance(step)
	check(events.size() == 8 and damage == 100, "all four eruptions hit once each")
	for i in mini(8, events.size()):
		var expected := [0, 2, 3, 5, 6, 8, 9, 11]
		check(events[i][2] == start + expected[i], "eruption schedule %d" % i)
	run.clear()
	check(run.ready.is_empty() and run.hands == 0, "session cleanup")
	print("Skill execution: %d checks, %d failures" % [checks, faults])
	quit(1 if faults else 0)
