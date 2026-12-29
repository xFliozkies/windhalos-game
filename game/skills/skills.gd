extends Node
# The skills of the Desert Sorcerer, as the player has them. They answer only while the mouse wheel stands on the God Shard of Memory (SHARD, a place in LIST of words/words.gd). 1 2 3 4 choose a normal skill, R the ultimate, K opens the list to put others in their places (hud.gd).
# A key begins the ritual of its skill at once, one seal for each word of Kirren. Then the skill waits in the hands, for as long as they like, and the left button casts it. Its goal lies on the ground until then and follows the eyes.
# Whatever else is pressed meanwhile does nothing. Only a stun, death, the menu or the wheel that puts the shard away break it off, and it costs nothing. Boulder Hurl charges as long as the left button is held.
# Who may cast what, and whom it hits, the host decides (judge.gd). Here are the keys, the words to and from the host, and what a blow does to the player of this computer.
# What one sees and hears: show.gd. What is still missing: ../../docs/desert-sorcerer/
const Judge := preload("judge.gd")
const Catalog := preload("catalog.gd")
const Show := preload("show.gd")
const Hud := preload("hud.gd")
const Arena := preload("arena.gd")
const SHARD := "malo kir"
const KEYS := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_R]
const MARK := -7  # the marks of a goal belong to no cast
const PATIENCE := 0.7  # seconds a skill waits for the hands to be free
const HANDS := [KEY_E, KEY_F]  # keys that want the hands too
const WHY := {
	"not chosen": "This skill is in none of your places",
	"unknown": "Absorb a God Shard first",
	"not held": "Turn the wheel to the God Shard of Memory",
	"busy": "Your hands are not free",
	"cooldown": "Not ready yet",
	"dominion": "No other ultimate during Dominion",
	"too far": "Too far",
	"blocked": "Something is in the way",
	"no ground": "There is no ground",
	"no arena": "The arena cannot open here"
}
var main: Node3D
var judge: Judge
var show_: Show
var hud: Hud
var arena: Arena
var loadout := PackedInt32Array(Catalog.FIRST)
var aiming := 0  # the skill that waits for free hands
var charging := 0.0  # seconds the left button has been held for the boulder
var swallowed := {}  # buttons that went down while the hands were bound: nobody hears of them, nor that they are let go
var waits := 0.0  # seconds it still waits
var request := 0
var asked := 0.0  # seconds since the host was asked and has not answered
var now := 0.0
var cools := {}  # skill: [second it is ready again, how long it takes]
var stacks := 0
var said := 0.0
var shell := 0.0  # what Sandstone Armor can still bear
const UP_BEFORE := 1.3
var visits := false
var dug := {}  # Burrowing Strike: {from, to, t, long}
var under := 0.0
var soars := {}  # Judgment of the Sun: {from: height of the ground they left, t, ends: "", "sinks" or "falls", pictures: since it ended}
var whirled := {}  # Dust Devil has thrown them up: {t, hung, falls}
var tells := false  # what the host knows about the shard in this hand
var given := false  # without a God Shard: tests
var free := {}  # skills without cooldown: only the tests


func _init(world: Node3D) -> void:
	main = world


func _ready() -> void:
	process_physics_priority = 5  # after the walker
	judge = Judge.new(self)
	judge.told.connect(_tell)
	show_ = Show.new(self)
	add_child(show_)
	arena = Arena.new(self)
	add_child(arena)
	hud = Hud.new(self)
	add_child(hud)
	var kept: Variant = main.menu.kept.get("skills", []) if main.menu else []
	if kept is Array and kept.all(func(n: Variant) -> bool: return n is float or n is int):
		var l := PackedInt32Array(kept)
		if Catalog.fits(l):
			loadout = l
	main.net.skill_asked.connect(func(who: int, v: Array) -> void: judge.hears(who, v))
	main.net.skill_told.connect(hears)
	main.net.changed.connect(_moves_out)
	main.net.left.connect(_left)
	main.net.joined.connect(_joined)
	main.net.ended.connect(func(_why: String) -> void: forget())
	main.words.struck.connect(_word)


func warm() -> void:  # behind the loading picture
	await show_.warm()


func _moves_out() -> void:  # a guest has left the world of the host: what they were there ends too
	if visits and main.net.state != "visiting":
		forget()
	visits = main.net.state == "visiting"


func forget() -> void:  # another world, or this one begins anew
	arena.forget()
	judge.forget()
	show_.forget()
	cools.clear()
	aiming = 0
	charging = 0.0
	waits = 0.0
	stacks = 0
	shell = 0.0
	lands()
	request = 0
	tells = false
	_tell_loadout()


# ---- to the host and back
func ask(v: Array) -> void:
	if main.net.state == "visiting":
		main.net.skill_ask(v)
	elif main.net.state in ["alone", "hosting"]:
		judge.hears(main.net.me, v)


func _tell(v: Array, to: int) -> void:  # the judge has spoken
	main.net.skill_tell(v, to)
	if to == 0 or to == main.net.me:
		hears(v)


func _tell_loadout() -> void:
	ask([Judge.LOADOUT, loadout])


func _joined(who: int) -> void:
	if main.net.state == "hosting":
		for v: Array in judge.snapshot():
			main.net.skill_tell(v, who)


func _left(who: int) -> void:
	judge.drop(who)
	show_.drop(who)


func choose(slot: int, id: int) -> void:  # another skill in this place. One that is already there changes places with it
	if slot < 4 and not Catalog.normal(id) or slot == 4 and not Catalog.ultimate(id):
		return
	var l := loadout.duplicate()
	var was := l.find(id)
	if was >= 0:
		l[was] = l[slot]
	l[slot] = id
	loadout = l
	leave()
	main.menu.kept.skills = Array(loadout)
	main.menu.keep()
	_tell_loadout()


func lands() -> void:  # whatever has carried them lets go
	dug = {}
	soars = {}
	whirled = {}


func _word(foot: Vector3, reaches: float, _least: float, _most: float, _up: float, by: int, only: int, _harm: float) -> void:  # a word of Kirren breaks the figures of a Sandstorm too
	if only < 0 and main.net.state in ["alone", "hosting"]:
		judge.word_strikes(foot, reaches, main.net.me if by == 0 else by)


func hears(v: Array) -> void:
	var me: bool = v[1] == main.net.me
	match v[0]:
		Judge.ARENA:
			var late: float = (
				maxf(main.net.players.get(main.net.me, {}).get("ping", 0), 0.0) / 2000.0 if main.net.state == "visiting" else 0.0
			)
			v = v.duplicate()
			v[5] += late
			arena.hears(v)
			return
		Judge.CAST:
			if me:
				if v[4] == Judge.ACTIVE:
					cools[v[3]] = [now + v[11] - v[7], maxf(v[11], 0.01)]
					charging = 0.0
				asked = 0.0
				if v[3] == 8 and v[4] == Judge.ACTIVE:
					shell = Catalog.ARMOR.bears
				if v[3] == 9 and v[4] == Judge.ACTIVE:
					_dives(v[6])
				hud.casts(v[3], v[4] == Judge.READY)
		Judge.END:
			var c: Dictionary = show_.live.get(Vector2i(v[1], v[2]), {})
			if me and not c.is_empty():
				if c.id == 8:
					shell = 0.0
				if c.id == 4 and not c.begun:
					charging = 0.0
				if c.id == 15 and soars:
					soars.ends = "sinks" if v[3] == "expired" else "falls"
		Judge.HIT:
			_struck(v)
		Judge.STACKS:
			if me:
				if v[2] == Catalog.STACKS and stacks < v[2]:
					hud.ready_five()
				stacks = v[2]
		Judge.NO:
			charging = 0.0
			asked = 0.0
			say(WHY.get(v[2], v[2]))
			return
	show_.hears(v)


func say(text: String) -> void:
	hud.say(text)


# ---- what the judge asks about the world
func needs_firm() -> Array[Vector3]:  # where the land must be solid though this player is not there (firm.gd): where they come back to from an arena, and round the guests whose skills this host judges
	var out: Array[Vector3] = []
	if not arena.mine.is_empty():
		out.append(arena.mine.home[0])
	if main.net.state == "hosting":
		for who: int in judge.casters:
			if who != main.net.me and judge.casters[who].holds:
				var at: Variant = feet(who)
				if at != null and main.space_at(at) < 3:
					out.append(at)
	return out


func feet(who: int) -> Variant:  # where they stand. null: dead, or not here
	if who == main.net.me:
		return null if main.life.dead() or main.menu.at_home else main.walker.position
	var f: Dictionary = main.friends.all.get(who, {})
	if f.is_empty() or f.life <= 0.0:
		return null
	return main.net.players[who].at if main.net.players.has(who) and main.net.players[who].has("at") else f.node.position


func enemies(who: int, near: Vector3) -> Array:  # everybody a blow at this place could hurt
	var out := []
	var space: int = main.space_at(near)
	if not main.net.fights or space == 3:
		return out
	for id: int in [main.net.me] + main.friends.all.keys():
		var p: Variant = feet(id) if id != who else null
		if p != null and main.space_at(p) == space:
			out.append(id)
	return out


func outside(p: Vector3) -> bool:  # neither in the rooms of Remembrance nor in an arena
	return main.space_at(p) < 3


func place_of(p: Vector3) -> int:  # the number of the arena, below 0: this place lies in none
	return maxi(main.space_at(p) - main.ARENA, -1)


func hurts(p: Vector3, q: Vector3) -> bool:  # can a blow from here reach there
	return main.net.fights and main.space_at(p) == main.space_at(q) and main.space_at(p) != 3


func may_take(id: int) -> bool:  # into an arena. Whoever sits on the dragon stays there; a guest who does says so themself (arena.gd)
	return id != main.net.me or main.walker.rides == null and not main.walker.held


func knows(who: int) -> bool:  # like the words, they belong to whoever has absorbed a God Shard
	if who == main.net.me:
		return given or main.words.known_to_them(SHARD)
	return main.friends.all.has(who) and main.friends.all[who].rows and main.friends.all[who].rows[-1][4].z > 0.0


func holding() -> bool:  # the God Shard of Memory is in their hand
	return main.words.chosen == SHARD and knows(main.net.me) and not main.life.dead()


func same(who: int, p: Vector3) -> bool:
	var at: Variant = feet(who)
	return at != null and main.space_at(at) == main.space_at(p) and main.space_at(p) != 3


func wall(from: Vector3, to: Vector3) -> Variant:  # where something solid stands in this way
	if from.is_equal_approx(to):
		return null
	var ray := PhysicsRayQueryParameters3D.create(from, to, main.felt_at(from) & ~main.THINGS, [main.walker.get_rid()])
	var hit := main.get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.position if hit else null


func floor_(p: Vector3) -> Vector3:  # the ground at this place, or the stone or roof that lies on it
	var hit: Variant = wall(p + Vector3.UP * 2.0, p + Vector3.DOWN * 8.0)
	return hit if hit != null else Vector3(p.x, main.ground_at(p.x, p.z), p.z)


func tunnel(from: Vector3, to: Vector3) -> bool:  # is there a way through the ground, and room at its end
	var many := maxi(1, ceili(from.distance_to(to)))
	var last := from
	for i in range(1, many + 1):
		var p := floor_(from.lerp(to, float(i) / many) + Vector3.UP * 0.5)
		if absf(p.y - last.y) > 1.6 or wall(last + Vector3.UP * 0.9, p + Vector3.UP * 0.9) != null:
			return false
		last = p
	return main.walker.fits(last)


# ---- a blow meets the player of this computer
func _struck(v: Array) -> void:  # [HIT, who, skill, victim, number, harm, from where, push, burns, stun]
	if v[3] != main.net.me:
		if main.net.state in ["alone", "hosting"] and main.dev and v[3] == main.dev.parts.PARTNER:
			judge.hears(v[3], [Judge.FELT, v[4], main.dev.parts.takes(v[5], v[7], v[1], Catalog.HANGS if v[2] == 3 else 0.0)])
		return
	if arena.holds():
		return
	var by: int = v[1]
	var words: Node3D = main.words
	if not v[8] and (words.guard.catches(0, v[6], by, 6.0 + v[7].length()) or words.ward.catches(0, v[6], by)):
		ask([Judge.FELT, v[4], 0.0])
		return
	var before: float = main.life.health
	main.life.strikes(v[5], by, v[8])
	ask([Judge.FELT, v[4], maxf(before - main.life.health, 0.0)])
	if main.walker.held or main.life.safe:
		return
	if v[7] != Vector3.ZERO and dug.is_empty():
		main.walker.velocity = v[7]
		main.walker.thrown = 0.12
		if v[2] == 3 and soars.is_empty():
			main.walker.thrown = 0.0
			whirled = {"t": 0.0, "hung": 0.0}
	if v[9] > 0.0:
		words.stun = maxf(words.stun, v[9])
		words.charge = 0.0
		words.guard.lowers()
		words.wake.aims = 0.0


func shields(much: float) -> float:  # Sandstone Armor keeps a part of every blow off, until it has borne enough
	if shell <= 0.0 or much <= 0.0:
		return much
	var off := minf(much * Catalog.ARMOR.takes, shell)
	shell -= off
	ask([Judge.SHELL, shell / Catalog.ARMOR.bears])
	return much - off


# ---- what a skill does to the feet and the eyes
func pace() -> float:
	var out := 1.0
	var here: Vector3 = main.walker.position
	for c: Dictionary in show_.live.values():
		if not c.begun:
			continue
		if c.id == 2 and c.who == main.net.me:
			out *= Catalog.RUSH
		elif c.id == 16 and c.who == main.net.me:
			out *= Catalog.DOMINION.speed
		elif c.id == 7 and c.who != main.net.me and main.net.fights and _in(c, here):
			out = minf(out, Catalog.SLOW)
	return out


func _in(c: Dictionary, p: Vector3) -> bool:
	return Judge.Execution._far(c.at, p) <= c.d.radius and absf(c.at.y - p.y) < 3.0


func in_storm() -> bool:  # somebody else's sand is in their eyes
	return (
		main.net.fights
		and show_.live.values().any(
			func(c: Dictionary) -> bool: return c.id == 1 and c.begun and c.who != main.net.me and _in(c, main.walker.position)
		)
	)


func _dives(to: Vector3) -> void:
	var from: Vector3 = main.walker.position
	var way := Vector3(to.x - from.x, 0, to.z - from.z)
	to -= way.limit_length(UP_BEFORE)  # not inside the one who is struck
	dug = {"from": from, "to": to, "t": 0.0, "long": maxf(Judge.Execution._far(from, to) / Catalog.definition(9).speed, 0.05)}


func carries(dt: float) -> bool:  # under the sand and in the air the feet do not walk
	if arena.carries():
		return true
	if dug.is_empty():
		return _hangs(dt) or _soars(dt)
	var w: CharacterBody3D = main.walker
	dug.t += dt
	var k := minf(dug.t / dug.long, 1.0)
	w.position = floor_(dug.from.lerp(dug.to, k) + Vector3.UP * 0.5) + Vector3.UP * 0.03
	w.velocity = Vector3.ZERO
	if k >= 1.0:
		dug = {}
	return true


func _hangs(dt: float) -> bool:  # Dust Devil: up, there it holds and turns them, and down again. They can look round, but not steer; and landing costs nothing, for the walker never hears of it
	if whirled.is_empty():
		return false
	var w: CharacterBody3D = main.walker
	if w.thrown > 0.0 or main.life.dead() or w.held or whirled.t > 8.0:  # another blow has torn them out of it
		whirled = {}
		return false
	whirled.t += dt
	if w.velocity.y > 0.0 or whirled.hung >= Catalog.HANGS:
		w.velocity.y -= 13.0 * dt
	else:
		whirled.hung += dt
		w.velocity = Vector3(1.5, 0.0, 0.0).rotated(Vector3.UP, whirled.t * 5.0)
	var hit := w.move_and_collide(w.velocity * dt)
	if hit:
		if hit.get_normal().y > 0.6 and w.velocity.y < 0.0:
			w.velocity = Vector3.ZERO
			w.air = 0.0
			whirled = {}
		else:
			w.velocity = w.velocity.slide(hit.get_normal())
	return true


func _soars(dt: float) -> bool:  # Judgment of the Sun: they rise off the ground, really, so that what strikes there misses them
	var w: CharacterBody3D = main.walker
	var c := casting()
	if soars.is_empty():
		if c.get("id", 0) != 15 or c.stage in [Judge.RITE, Judge.READY]:
			return false
		soars = {"from": w.position.y, "t": 0.0, "ends": "", "pictures": 0}
	soars.t += dt
	if soars.ends == "" and c.is_empty():
		soars.ends = "falls"
	if soars.ends == "":
		var high: float = (
			soars.from + Catalog.SUN.high * smoothstep(0.0, 1.3, soars.t) + 0.10 * sin(soars.t * 1.9) * smoothstep(1.3, 2.3, soars.t)
		)
		w.velocity = Vector3.ZERO
		w.move_and_collide(Vector3.UP * clampf(high - w.position.y, -4.0 * dt, 8.0 * dt))  # a ceiling stops them
		return true
	soars.pictures += 1
	if soars.ends == "sinks":
		w.velocity = Vector3.ZERO
		if w.move_and_collide(Vector3.DOWN * 3.2 * dt) == null and soars.pictures < 600:
			return true
		soars = {}
		return false
	w.velocity.y = maxf(w.velocity.y, -9.0)  # slower than a fall that hurts (life/life.gd)
	if soars.pictures > 3 and w.is_on_floor():
		soars = {}
	return false


func shakes() -> Vector3:
	return Vector3.ZERO if main.menu.wants("calm") else show_.shakes()


# ---- the hands
func casting() -> Dictionary:  # the own cast that needs the hands
	for c: Dictionary in show_.live.values():
		if c.who == main.net.me and (not c.begun or c.id == 15):
			return c
	return {}


func binds() -> bool:  # the hands perform a skill, or are about to, or the sand of an arena closes round them: whatever else is pressed does nothing
	return aiming > 0 or asked > 0.0 or arena.holds() or not casting().is_empty()


func lies_ready() -> bool:  # its ritual is over, it waits for the left button
	return casting().get("stage", Judge.RITE) == Judge.READY


func holds_hands() -> bool:  # they are sand, or under the ground: the wheel cannot put anything away
	return show_.has(main.net.me, 2) or not dug.is_empty()


func _breaks() -> bool:  # the only things that end a ritual before its time
	return (
		main.life.dead()
		or main.walker.held
		or main.walker.rides != null
		or main.menu.open
		or main.words.stun > 0.0
		or main.words.chosen != SHARD
	)


func _free_hands() -> bool:
	var w: CharacterBody3D = main.walker
	return (
		not main.life.dead()
		and main.words.may()
		and main.words.chosen == SHARD
		and main.words.state() == 0.0
		and not main.words.wake.heavy()
		and main.words.stun <= 0.0
		and main.ritual.s <= 0.0
		and main.ritual.t <= 0.0
		and not w.using
		and not w.armed
	)


func _awake() -> bool:  # the keys are for the game
	return not main.walker.held and main.walker.rides == null and not main.menu.open and not main.menu.typing


func pick(id: int) -> void:  # its key
	if binds():
		return
	var d := Catalog.definition(id)
	if not knows(main.net.me):
		say(WHY.unknown)
	elif not holding():
		say(WHY["not held"])
	elif left(id) > 0.0:
		say(WHY.cooldown)
	elif d.category == "ultimate" and show_.has(main.net.me, 16):
		say(WHY.dominion)
	elif id == 16 and not outside(main.walker.position):
		say(WHY["no arena"])
	elif holds_hands() or main.words.stun > 0.0:
		say(WHY.busy)
	else:
		aiming = id
		waits = PATIENCE
		if _free_hands():
			_commit()


func left(id: int) -> float:  # seconds until it is ready
	return maxf(cools[id][0] - now, 0.0) if cools.has(id) and not free.has(id) else 0.0


func leave() -> void:  # not now
	if charging > 0.0:
		ask([Judge.STOP])
	aiming = 0
	charging = 0.0
	waits = 0.0


func _commit() -> void:  # the hands are free: the ritual begins, or one hears why not
	var d := Catalog.definition(aiming)
	var spot := _spot(d)
	aiming = 0
	waits = 0.0
	if spot[1] != "":
		say(WHY[spot[1]])
		return
	request += 1
	asked = 0.001
	if free:
		judge.of(main.net.me).run.ready.clear()
	ask([Judge.BEGIN, request, d.id, main.walker.cam.global_position, spot[0]])


func _spot(d: Dictionary) -> Array:  # where it would go now. -> goal, why not
	var w: CharacterBody3D = main.walker
	var eye: Vector3 = w.cam.global_position
	match d.targeting:
		"direction", "charged":
			return [eye - w.cam.global_basis.z * d.range, ""]
		"ground", "channel":
			var to: Array = main.words.aim(Vector2.ZERO, d.range)
			var p: Vector3 = to[3] if to.size() > 3 else to[0]
			if not to[2]:
				return [p, "no ground"]
			if to.size() < 4 and to[1].y < 0.5:  # a wall: at its foot
				p += to[1] * 0.6
			p = floor_(p)
			if d.id == 9 and not tunnel(w.position, p):
				return [p, "blocked"]
			return [p, ""]
	return [w.position, ""]


func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton and not e.pressed and swallowed.erase(e.button_index):
		get_viewport().set_input_as_handled()
		return
	if hud.is_open():
		hud.hears(e)
		return
	if not _awake() or main.hom.open > 0.0:
		return
	if binds() and _is_swallowed(e):
		if lies_ready() and e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			_goes()
		get_viewport().set_input_as_handled()
		return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode in KEYS:
			pick(loadout[KEYS.find(e.physical_keycode)])
			get_viewport().set_input_as_handled()
		elif e.physical_keycode == KEY_K:
			leave()
			if holding():
				hud.open()
			else:
				say(WHY["not held"] if knows(main.net.me) else WHY.unknown)
			get_viewport().set_input_as_handled()


func _is_swallowed(e: InputEvent) -> bool:  # what the hands do not do while they are bound
	if e is InputEventKey:
		return e.pressed and (e.physical_keycode in KEYS or e.physical_keycode in HANDS or e.physical_keycode == KEY_K)
	if not e is InputEventMouseButton or not e.pressed:
		return false
	if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		return false
	if not main.menu.testing and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:  # this click only catches the mouse
		return false
	swallowed[e.button_index] = true
	return true


func _goes() -> void:  # the left button: now it is cast. The boulder is lifted, and charges until the button is let go
	var c := casting()
	var spot := _spot(c.d)
	if spot[1] != "":
		say(WHY[spot[1]])
		return
	if c.id == 4:
		charging = 0.001
	ask([Judge.GO, main.walker.cam.global_position, spot[0]])


func _throws() -> void:
	var eye: Vector3 = main.walker.cam.global_position
	ask([Judge.RELEASE, eye, eye - main.walker.cam.global_basis.z * Catalog.definition(4).range])
	charging = 0.0


# ---- every picture, after the walker, the body, the ritual and the words
func tick(dt: float) -> void:
	now += dt
	if holding() != tells and main.net.state in ["alone", "hosting", "visiting"]:
		tells = not tells
		ask([Judge.HOLDS, tells])
	if asked > 0.0:
		asked += dt
		if asked > 3.0:  # nobody answers
			asked = 0.0
			charging = 0.0
	if aiming and (not _awake() or main.life.dead() or main.words.stun > 0.0 or not holding()):
		leave()
	if waits > 0.0:
		if _free_hands():
			_commit()
		else:
			waits -= dt
			if waits <= 0.0:
				leave()
				say(WHY.busy)
	if charging > 0.0:
		charging += dt
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_throws()
	var c := casting()
	if not c.is_empty():
		main.walker.rooted = main.walker.rooted or c.id == 15 and c.stage != Judge.READY or Catalog.ultimate(c.id) and c.stage == Judge.RITE
		if _breaks():
			ask([Judge.STOP])
	said -= dt
	if said <= 0.0 and (c.get("id", 0) == 15 or c.get("stage", Judge.ACTIVE) == Judge.RITE or show_.has(main.net.me, 6)):  # these follow the eyes
		said = 0.06
		var spot := _spot(c.d if c else Catalog.definition(6))
		if spot[1] == "":
			ask([Judge.AIM, main.walker.cam.global_position, spot[0]])
	under = move_toward(under, 1.0 if dug else 0.0, dt * 7.0)
	main.walker.cam.position.y -= 1.15 * under
	arena.tick(dt)
	_marks()
	show_.mine(dt)


func _marks() -> void:  # the goal on the ground, and how far it can lie
	var all := []
	var c := casting()
	var id: int = c.id if c and (c.stage in [Judge.RITE, Judge.READY] or c.id == 4) else 0  # until it is cast one can still choose, and a boulder goes where one looks at last
	var d := Catalog.definition(id)
	if id and d.targeting != "self":
		var spot := _spot(d)
		var wide: float = d.radius
		if id == 5 and show_.has(main.net.me, 16):
			wide *= Catalog.WIDER
		var from: Vector3 = main.walker.position
		if d.targeting in ["ground", "channel"]:
			if spot[1] != "no ground":
				all.append(["target" if spot[1] == "" else "warning", spot[0], wide])
		else:
			var way: Vector3 = -main.walker.cam.global_basis.z
			var eye: Vector3 = main.walker.cam.global_position
			var hit: Variant = wall(eye, eye + way * d.range)
			var far: float = eye.distance_to(hit) if hit != null and not id in [3, 10] else d.range
			var flat := (way * Vector3(1, 0, 1)).normalized()
			for i in range(1, 7):
				all.append(["target", floor_(from + flat * far * i / 6.0), 0.22 if i < 6 else maxf(0.7, wide)])
	show_.marks(all)


func _physics_process(dt: float) -> void:
	if main.net.state in ["hosting", "alone"] and not main.menu.at_home:
		judge.advance(dt)
