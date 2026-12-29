extends Node3D
# Words of Kirren that the player throws. "mul" absorbs a God Shard, everybody has it from the beginning. Whoever carries the light of a God Shard (ritual/ritual.gd, holds) can speak in its voice. The first word that is won belongs to Wrath: "tak", break!
# No keys: the mouse wheel goes through the words (LIST), one of the places is empty hands. When it stands still, the hands make the seals of that word, and from then on it is ready, throw after throw,
# until the wheel turns again or the ritual needs the hands. The graver a word, the more seals; tak has one. Scrolling on breaks them off.
# Hold the left mouse button: the word writes itself between the hands, and a mark on the ground runs outward and shows how far it will fly. The right button as well: faster, but the word shakes and flies less straight.
# Let go: the palm throws it. It never leaves by itself. The throw is nothing but a thrust (_cast() in figure/gestures.gd).
# One number says what the hands do (_cast()). It goes over the network with the place; where the word strikes is a message of its own (net/session.gd, WORD).
signal struck(foot: Vector3, reaches: float, least: float, most: float, up: float, by: int, only: int, harm: float)  # any word, before it is asked whom it hits
const Cast := preload("cast.gd")
const Gestures := preload("../figure/gestures.gd")
const Wheel := preload("wheel.gd")
const Wake := preload("wake.gd")
const Grave := preload("grave.gd")
const Rift := preload("rift.gd")
const Ward := preload("ward.gd")
const Many := preload("many.gd")
const Later := preload("later.gd")
const Guard := preload("guard.gd")
const Fire := preload("fire.gd")
const Voice := preload("voice.gd")
const LIGHT := {
	"tak": 0.0, "take": Gestures.MANY, "taki": Gestures.LATER, "taku": Gestures.KEEPS, "gar": Gestures.FIRES, "ren": Gestures.VOICES
}  # the light words, one seal each: where the numbers of the hands begin
const LIST := {
	"pan": ["empty hands", 0],
	"mul": ["mul, sleep!  Absorb a God Shard", 0],
	"tak": ["tak, break!", 1],
	"take": ["take, break, all of you!", 1],
	"taki": ["taki, it will break!  Waits in the ground", 1],
	"taku": ["taku, do not break!  Catches blows, and gives them back", 1],
	"gar": ["gar, burn!  A wall of fire that follows where you look", 1],
	"ren": ["ren, speak!  Throws back everybody round you", 1],
	"rin rag": ["rin rag, wake, Wrath!  Calls the storm", 1],
	"tak mor": ["tak mor, break the land!", 1],
	"rag mulu": ["rag mulu, Wrath does not sleep!  Answers blows", 1],
	"malo kir": ["malo kir, shard of memory.  1 2 3 4 R: the skills of the desert, K: choose them", 1]  # no word that is thrown (skills/skills.gd)
}  # word: what it means, and how many God Shards one must have absorbed. "pan" is hand  # its seals and all that follows: ritual/ritual.gd. No right button
const PAUSE := 0.35  # seconds without the wheel until the seals begin: words one only passes start none
const FROM := 6.0  # metres: a word that is thrown at once
const TO := 42.0  # and the farthest
const FULL := 2.2  # seconds until then
const HURRY := 2.5  # with the right button so many times as fast
const WRITTEN := 0.30  # seconds until the hands are up and the word is there. Whoever lets go earlier throws it at this moment
const THROWN := 0.46  # seconds of the thrust
const SWEEPS := 0.62  # and of the sweep of "take"
const LEAVES := 0.05  # after so long the palm has it before it
const SHAKES := 0.055  # radians: so far beside its goal a word can fly that was hurried from beginning to end
const WIDE := 0.38  # metres: so far round its middle a body stops a word
const TALL := 1.85
const POOL := 14  # so many can be in the air or in the ground at the same time
var main: Node3D
var known := false  # they have turned the wheel: no more hint
var wheel: Wheel
var wake: Wake  # "rin rag" is a storm and has a file of its own
var ward: Ward
var many: Many
var later: Later
var guard: Guard
var fire: Fire
var voice: Voice
var graves: Array[Grave] = []  # the other gravest words, by rising base
var given := {}  # words they may use without having won them (dev/parts.gd, "give")
var chosen := "pan"
var made := ""  # the word for which the hands have made, or are making, their seals
var turned := 99.0  # seconds since the wheel moved
var gather := 0.0  # seconds of the seals; from Gestures.SEALED on it is ready
var charge := 0.0
var since := -1.0  # seconds since the throw; below 0: none
var held_for := 0.0
var hurried := 0.0  # part of the charge that was hurried
var wants := false  # let go before the word was written
var pool: Array[Cast] = []
var held := {}  # player: the word in their hands. The own one is 0
var coming := {}  # player: [goal, normal, power, seconds], a throw that waits until their palm is seen to throw
var marks: Array[MeshInstance3D] = []
var luck := RandomNumberGenerator.new()
var stun := 0.0  # up to 1 after a word has knocked this player, and it fades: the eye shakes, the world sounds dull
var dull := AudioEffectLowPassFilter.new()
var dull_at := 0


func _init(m: Node3D) -> void:
	main = m
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _ready() -> void:
	Cast.prepare(main)
	dull_at = AudioServer.get_bus_effect_count(0)
	AudioServer.add_bus_effect(0, dull)
	AudioServer.set_bus_effect_enabled(0, dull_at, false)
	for i in POOL:
		var c := Cast.new()
		c.main = main
		add_child(c)
		pool.append(c)
	wheel = Wheel.new(main)
	add_child(wheel)
	wake = Wake.new(main)
	add_child(wake)
	many = Many.new(main)
	add_child(many)
	later = Later.new(main)
	guard = Guard.new(main)
	add_child(guard)
	fire = Fire.new(main)
	add_child(fire)
	voice = Voice.new(main)
	add_child(voice)
	ward = Ward.new(main)
	for g: Grave in [Rift.new(main), ward]:
		add_child(g)
		graves.append(g)
	add_child(later)  # its slabs and their sounds are those of "tak mor"
	for i in Many.FIVE:
		var mark := MeshInstance3D.new()
		mark.mesh = Cast.box
		mark.material_override = Cast.look("scar", 1)
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mark.visible = false
		add_child(mark)
		marks.append(mark)
	main.net.thrown.connect(func(id: int, goal: Vector3, normal: Vector3, power: float) -> void: coming[id] = [goal, normal, power, 0.0])


# A word has struck at foot. Each computer asks only for its own player, whoever has thrown it, them too. least and most: metres a second at the rim and in the middle.
# by: who has done it, 0 this player, -1 nobody: "rag mulu" answers them (ward.gd). only: such an answer, it hits nobody else. harm: what it costs in its middle, of 100 (life/life.gd). -> it has hit
func knocks(foot: Vector3, reaches: float, least: float, most: float, up: float, seed_: int, by := -1, only := -1, harm := 0.0) -> bool:
	struck.emit(foot, reaches, least, most, up, by, only, harm)
	if only > 0:
		return false
	var w: CharacterBody3D = main.walker
	if w.held or main.space_at(w.position) != main.space_at(foot) or main.skills and main.skills.arena.holds():
		return false
	var off: Vector3 = w.position - foot
	off.y += clampf(-off.y, 0.0, 1.6)  # the nearest part of the body, not only the feet
	var near := 1.0 - off.length() / reaches
	if near <= 0.0 or only < 0 and (guard.catches(0, foot, by, most) or ward.catches(0, foot, by)):
		return false
	off.y = 0.0
	var to := off.normalized() if off.length() > 0.2 else Vector3(sin(seed_), 0, cos(seed_))
	var much := lerpf(least, most, near)
	if w.thrown <= 0.0 or much > (w.velocity * Vector3(1, 0, 1)).length():  # of several blows at once the strongest counts, they do not cancel each other
		w.velocity = to * much + Vector3.UP * up * (0.55 + 0.45 * near)
	w.thrown = 0.12
	stun = maxf(stun, clampf(most / 16.0, 0.0, 1.0) * (0.55 + 0.45 * near))
	charge = 0.0  # and the word in their hands goes out
	guard.lowers()
	wake.aims = 0.0
	if harm > 0.0:
		main.life.strikes(main.life.by_distance(harm, near), by)
	return true


func hushes() -> float:  # dB by which the world is quieter
	var out: float = minf(wake.hushes(), voice.hushes())
	for g in graves:
		out = minf(out, g.hushes())
	return minf(out, main.life.hushes()) if main.life else out


func forget() -> void:  # another world, or this one begins anew
	wake.forget()
	later.forget()
	guard.forget()
	fire.forget()
	voice.forget()
	for g in graves:
		g.forget()


func ends_with(id: int) -> void:  # this player has died: what they carried on their body is gone, and they will wake up with fresh hands. What stands in the land goes on
	fire.puts_out(id)
	ward.end(id)
	wake.tired.erase(id)
	if id != 0:
		return
	guard.lowers()
	gather = 0.0
	charge = 0.0
	since = -1.0
	wants = false
	stun = 0.0
	wake.y = 0.0
	wake.aims = 0.0
	for g in graves:
		g.y = 0.0


func shakes() -> Vector3:  # of the eye, metres
	var by: Vector3 = wake.shakes() + later.shakes() + guard.shakes() + fire.shakes() + voice.shakes()
	for g in graves:
		by += g.shakes()
	var t: float = main.time
	return by + Vector3(sin(t * 79.0), sin(t * 91.0 + 1.0), 0.6 * sin(t * 67.0)) * 0.10 * stun * stun


func state() -> float:
	if wake.y > 0.0:
		return Gestures.CALLS + wake.y
	for g in graves:
		if g.y > 0.0:
			return g.state()
	var base: float = LIGHT.get(made, 0.0)
	if guard.busy():
		return Gestures.KEEPS + guard.number()
	if since >= 0.0:
		return base + 2.5 + minf(maxf(since, 0.01), 0.8) if base > 0.0 else minf(1.0 + maxf(since, 0.01), 2.0)
	if charge > 0.0:
		return base + 1.0 + charge if base > 0.0 else charge
	if gather >= Gestures.SEALED:
		return Gestures.READY
	return (base if base > 0.0 else Gestures.GATHERS) + gather if gather > 0.0 else 0.0


func may() -> bool:
	return (
		not (main.hom and main.hom.busy())
		and not main.walker.held
		and main.walker.rides == null
		and not main.menu.open
		and not main.menu.typing
	)


func turn(by: int) -> void:  # the wheel
	var r: Node3D = main.ritual
	if r.t > Gestures.SEALS and r.t != Gestures.STANDS or r.s > 0.0 or not may():
		return
	if main.skills and main.skills.holds_hands():  # a skill of the desert needs them (skills/skills.gd)
		return
	if wake.heavy():
		wake.refuses()
		return
	var mine: Array = LIST.keys().filter(known_to_them)
	chosen = mine[posmod(mine.find(chosen) + by, mine.size())]
	turned = 0.0
	known = known or not chosen in ["pan", "mul"]
	main.walker.armed = false
	wheel.show_word(mine, mine.find(chosen), LIST[chosen][0])


func known_to_them(n: String) -> bool:
	return main.ritual.holds >= LIST[n][1] or given.has(n)


func away() -> void:  # empty hands
	chosen = "pan"
	main.walker.armed = false


func takes() -> bool:  # the hands make the seals of the ritual, or have made them
	return chosen == "mul" and turned > PAUSE and gather == 0.0 and since < 0.0


func pulls() -> bool:
	return main.walker.armed and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and may()


func _seals(dt: float) -> void:  # the hands make the chosen word ready, or put it away
	turned += dt
	if gather > 0.0 and made != chosen:
		if since >= 0.0 or guard.after >= 0.0:
			return  # first the thrust comes to its end
		if gather >= Gestures.SEALED:
			gather = 0.0
		elif gather < Gestures.LIFTS:  # broken off: the same way back, so no hand cuts through the other
			gather = maxf((gather if made == "gar" else minf(gather, 0.45)) - dt * 2.0, 0.0)
		else:
			gather += dt
	elif LIGHT.has(chosen) and (gather > 0.0 or turned > PAUSE) and main.ritual.t == 0.0:
		made = chosen
		gather = minf(gather + dt, Gestures.SEALED)


func tick(dt: float) -> void:  # after the walker, the body and the ritual
	var w: CharacterBody3D = main.walker
	if main.ritual.s > 0.0 and chosen != "mul":  # their own God Shard needs the hands
		chosen = "pan"
		gather = 0.0
		charge = 0.0
		since = -1.0
		w.armed = false
	var busy: bool = wake.tick(dt)
	for g in graves:
		busy = busy or g.tick(dt)
	if busy:
		guard.lowers()
		var lit := hold(0, state(), 0.0, main.me.palms(), w.cam.global_position, dt)
		main.me.shine(lit[0], lit[1], main.ritual.WRATH.glow_color)
		return
	_seals(dt)
	var down: bool = w.armed and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var ready_ := gather >= Gestures.SEALED and made == chosen
	if made == "taku" and ready_ and may():
		guard.tick(down, dt)
	elif guard.busy():
		guard.lowers()
		guard.after = -1.0
	if since >= 0.0:
		since += dt
		if made == "gar" and fire.steers():  # the arm stays stretched out while it leads the fire
			since = minf(since, Gestures.GUIDES)
		if since > (THROWN if made == "tak" else Gestures.SPOKEN if made == "ren" else SWEEPS):
			since = -1.0
	elif not ready_ or not may():  # another word, or the menu: this one goes out
		w.armed = w.armed and down and may()  # whoever presses during the seals already begins as soon as it is ready
		wants = false
		charge = move_toward(charge, 0.0, dt * 5.0) if ready_ else 0.0
	elif made == "taku":  # guard.gd
		wants = false
	elif down or wants:
		if charge == 0.0:
			held_for = 0.0
			hurried = 0.0
		held_for += dt
		if not wants:
			var fast := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
			var before := charge
			charge = minf(charge + dt / FULL * (HURRY if fast else 1.0), 1.0)
			if fast:
				hurried += charge - before
		wants = wants and held_for < WRITTEN
		if not wants and not down:
			_throw()
	elif charge > 0.0:
		wants = held_for < WRITTEN
		if not wants:
			_throw()
	if not down and since < 0.0 and not wants and not guard.busy():
		w.armed = false
	var now := state()
	var me: Node3D = main.me
	if now > 0.0:
		me.pose = "cast"
		me.seals = now
	var light := hold(0, now, hurried, me.palms(), w.cam.global_position, dt)
	if now > 0.0 or light[1] > 0.0:
		me.shine(light[0], light[1], main.ritual.WRATH.glow_color)
	var full: bool = guard.held >= 0.0 and guard.load_of(0) > 0.0
	_show_marks(full or charge > 0.0 and since < 0.0 and held_for > 0.12, full)


func reach() -> float:
	match made:
		"take":
			return many.reach(charge)
		"taki":
			return later.reach(charge)
		"gar":
			return fire.reach(charge)
		"ren":
			return voice.reach(charge)
	return lerpf(FROM, TO, charge)


# Where the way of a word meets a body that stands at feet. -> goal, normal, or nothing
static func meets(from: Vector3, end: Vector3, feet: Vector3) -> Array:
	var a := Vector2(from.x - feet.x, from.z - feet.z)  # from above: a line and a circle
	var way := Vector2(end.x - from.x, end.z - from.z)
	var u := 0.0
	if a.length() > WIDE:
		u = Geometry2D.segment_intersects_circle(a, a + way, Vector2.ZERO, WIDE)
	if u < 0.0:
		return []
	var at := from.lerp(end, u)
	if at.y < feet.y or at.y > feet.y + TALL:
		return []
	at.y = clampf(at.y, feet.y + 0.75, feet.y + 1.45)  # on the trunk: neither in the grass nor over the head
	var out := (from - feet) * Vector3(1, 0, 1)
	return [at, out.normalized() if out.length() > 0.05 else Vector3.BACK]


func _body(from: Vector3, end: Vector3) -> Array:  # the first of the other players on this way, where one sees them. -> goal, normal, feet
	var out := []
	for id: int in main.friends.all:
		var n: Node3D = main.friends.all[id].node
		if not n.visible:
			continue
		var hit := meets(from, end, n.global_position)
		if hit and (out.is_empty() or from.distance_squared_to(hit[0]) < from.distance_squared_to(out[0])):
			out = [hit[0], hit[1], n.global_position]
	for p: Vector3 in main.skills.show_.clones.stand() if main.skills else []:  # and the figures of a Sandstorm (skills/clones.gd)
		var hit := meets(from, end, p)
		if hit and (out.is_empty() or from.distance_squared_to(hit[0]) < from.distance_squared_to(out[0])):
			out = [hit[0], hit[1], p]
	return out


func in_air(at: Vector3) -> bool:  # it struck a body: here is no ground that a word could burn into
	if at.y - main.ground_at(at.x, at.z) < 0.6:
		return false
	var ball := SphereShape3D.new()
	ball.radius = 0.3
	var asks := PhysicsShapeQueryParameters3D.new()
	asks.shape = ball
	asks.transform.origin = at
	asks.collision_mask = 1 | main.ROCK
	asks.exclude = [main.walker.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(asks, 1).is_empty()


# Where a word strikes that is thrown now. -> goal, normal, whether there is anything to strike, and the feet of the player it strikes
func aim(beside := Vector2.ZERO, far := reach()) -> Array:
	var cam: Camera3D = main.walker.cam
	var from := cam.global_position
	var b := cam.global_basis
	var way := (-b.z + b.x * beside.x + b.y * beside.y).normalized()
	var end := from + way * far
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(from, end, 1 | main.ROCK, [main.walker.get_rid()])
	var hit := space.intersect_ray(ray)
	var body := _body(from, hit.position if hit else end)
	if body:
		return [body[0], body[1], true, body[2]]
	if hit:
		return [hit.position, _even(hit.position, hit.normal), true]
	ray.from = end  # nothing so near: at the end of its strength it falls on the ground there
	ray.to = end + Vector3.DOWN * (2.5 + 0.25 * far)
	hit = space.intersect_ray(ray)
	if hit:
		return [hit.position, _even(hit.position, hit.normal), true]
	return [end, -way, false]


func _even(at: Vector3, out: Vector3) -> Vector3:  # which way the place faces as a whole: one triangle of a rough rock says little
	var side := out.cross(Vector3.UP if absf(out.y) < 0.9 else Vector3.RIGHT).normalized()
	var sum := out
	for a in 5:
		var p := at + side.rotated(out, a * TAU / 5.0) * 0.8
		var ray := PhysicsRayQueryParameters3D.create(p + out * 1.2, p - out * 1.2, 1 | main.ROCK, [main.walker.get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if hit:
			sum += hit.normal
	return sum.normalized() if sum.length() > 0.5 else out


func _throw() -> void:
	var off := Vector2.from_angle(luck.randf() * TAU) * sqrt(luck.randf()) * SHAKES * clampf(hurried / maxf(charge, 0.01), 0.0, 1.0)
	if made == "take":
		many.throws(charge, off * 0.6)
	elif made == "taki":
		later.throws(charge)
	elif made == "gar":
		fire.throws(charge)
	elif made == "ren":
		voice.throws(charge)
	else:
		var to := aim(off)
		coming[0] = [to[0], to[1], charge if to[2] else 0.0, 0.0]  # power 0: it goes out in the air
		main.net.throw(to[0], to[1], coming[0][2])
	charge = 0.0
	since = 0.0
	wants = false


# What one sees and hears of the word in somebody's hands, every frame. -> its light for the clothes: place, strength
func hold(id: int, now: float, shaky: float, palms: Array[Vector3], eye: Vector3, dt: float) -> Array:
	for g in graves:
		if now >= g.base and now < g.base + Grave.SPAN or g.held.has(id):
			return g.shows(id, now if now >= g.base and now < g.base + Grave.SPAN else 0.0, palms, eye, dt)
	if now >= Gestures.VOICES or voice.held.has(id) or id == 0 and now == Gestures.READY and made == "ren":
		return voice.shows(id, now, shaky, palms, eye, dt)
	if now >= Gestures.FIRES or fire.held.has(id) or id == 0 and now == Gestures.READY and made == "gar":
		return fire.shows(id, now, shaky, palms, eye, dt)
	if now >= Gestures.KEEPS or guard.all.has(id) or id == 0 and now == Gestures.READY and made == "taku":
		return guard.shows(id, now, palms, eye, dt)
	if now >= Gestures.LATER or later.held.has(id) or id == 0 and now == Gestures.READY and made == "taki":
		return later.shows(id, now, shaky, palms, eye, dt)
	if now >= Gestures.MANY or many.held.has(id) or many.coming.has(id) or id == 0 and now == Gestures.READY and made == "take":
		return many.shows(id, now, shaky, palms, eye, dt)
	if now >= Gestures.CALLS or wake.held.has(id):
		return wake.shows(id, now, palms, eye, dt)
	var seat := (palms[0] + palms[1]) * 0.5 + Vector3.UP * 0.035
	var c: Cast = held.get(id)
	if c == null and (now > 0.0 and now <= 1.0 or now > 2.0 or coming.has(id)):
		c = _free()
		c.take(id == 0)
		held[id] = c
	if c == null:
		return [seat, 0.0]
	if now > 1.0 and now <= 2.0 and not coming.has(id) and c.charge == 0.0:  # nothing in the hands
		c.wait(0.0, seat, dt)
	elif now > 2.0:
		c.wait(now, seat, dt)
	else:
		c.keep(now if now <= 1.0 else c.charge, shaky, seat, eye, dt)
	if coming.has(id):
		var to: Array = coming[id]
		to[3] += dt
		if now > 1.0 + LEAVES or to[3] > 0.6:  # the palm of a friend is seen a little later than the message comes
			c.by = id
			c.fly(to[0], to[1], to[2])
			held.erase(id)
			coming.erase(id)
	elif now == 0.0 and c.gone_out():
		held.erase(id)
	return [seat, c.shines()]


func _process(dt: float) -> void:
	stun = maxf(stun - dt / 1.6, 0.0)
	dull.cutoff_hz = lerpf(20000.0, 500.0, smoothstep(0.25, 0.75, stun))
	AudioServer.set_bus_effect_enabled(0, dull_at, stun > 0.25)
	for id: int in coming.keys():  # somebody throws whom we do not see: nobody holds the word, it only strikes
		if id != 0 and not (main.friends.all.has(id) and main.friends.all[id].node.visible):
			coming.erase(id)
	for id: int in many.coming.keys():
		if id != 0 and not (main.friends.all.has(id) and main.friends.all[id].node.visible):
			many.drop(id)
	for c in pool:
		c.step(dt)


func _free() -> Cast:
	var oldest := pool[0]
	for c in pool:
		if c.phase == Cast.NONE:
			return c
		if c.phase != Cast.HELD and (oldest.phase == Cast.HELD or c.age > oldest.age):
			oldest = c
	if oldest.phase == Cast.HELD:  # more hands than places: a new one
		oldest = Cast.new()
		oldest.main = main
		add_child(oldest)
		pool.append(oldest)
	return oldest


func drop(id: int) -> void:
	wake.drop(id)
	many.drop(id)
	later.drop(id)
	guard.drop(id)
	fire.drop(id)
	voice.drop(id)
	for g in graves:
		g.drop(id)
	coming.erase(id)
	if held.has(id):
		held[id].stop()
		held.erase(id)


func _show_marks(on: bool, back := false) -> void:  # where it will strike; five for "take". back: what "taku" has caught
	for m in marks:
		m.visible = false
	fire.tells(on and not back and made == "gar", charge, smoothstep(0.12, 0.35, held_for) * (0.6 + 0.4 * charge))
	voice.tells(on and not back and made == "ren", charge, smoothstep(0.12, 0.35, held_for) * (0.6 + 0.4 * charge))
	if not on or made in ["gar", "ren"] and not back:
		return
	var all := guard.aims() if back else many.aims(charge) if made == "take" else [later.place(charge)] if made == "taki" else [aim()]
	for i in all.size():
		var to: Array = all[i]
		if to.is_empty() or not to[2]:
			continue
		var m := marks[i]
		if to.size() > 3:  # somebody stands in its way: the mark lies round their feet
			to[0] = to[3]
			to[1] = Vector3.UP
		m.visible = true
		var eye: Vector3 = main.walker.cam.global_position
		m.global_transform = Cast.laid(to[0], to[1], to[0] - eye, (1.0 + to[0].distance_to(eye) * 0.022) * (0.8 if all.size() > 1 else 1.0))
		m.set_instance_shader_parameter(&"kind", 1.0)
		m.set_instance_shader_parameter(&"age", main.time + i * 0.9)
		m.set_instance_shader_parameter(&"strength", 0.8 if back else smoothstep(0.12, 0.35, held_for) * (0.55 + 0.45 * charge))


func warm() -> void:  # behind the loading picture: every part of it is drawn once, or the first throw would stop the game for a moment
	var cam: Camera3D = main.walker.cam
	var ahead: Vector3 = cam.global_position - cam.global_basis.z * 3.0
	var c := pool[0]
	c.take(true)
	c.quiet = true
	for i in 3:
		c.keep(0.5, 0.0, ahead, cam.global_position, 0.05)
		await RenderingServer.frame_post_draw
	c.fly(ahead, Vector3.UP, 1.0)
	c.age = 1.0
	for i in 4:
		await RenderingServer.frame_post_draw
	c.stop()
	c.quiet = false
	await later.warm()
	await guard.warm()
	await fire.warm()
	await voice.warm()
	await wake.warm()
	for g in graves:
		await g.warm()
