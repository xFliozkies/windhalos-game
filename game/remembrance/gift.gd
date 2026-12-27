extends "res://remembrance/sanctuary.gd".Room
# The Guardian's Gift, stage 9, in the room of the seven stones (trial.gd). The true shard floats before the rings. They turn into one plane, a giant of sandstone rises
# out of the water, kneels, says three sentences and holds its open hands under the shard. Whoever takes it, or skips all this, has the God Shard of Memory for good.
# The scene belongs to each player alone: it begins when they are in the room, their feet stay free, and it goes on when somebody else of the run has taken the shard already.
# What is given, and to whom, only the rules say (state.gd, finish_guardian): the first who takes it gives it to all of the run. Nobody ever gets a second one.
# Then the sanctuary is as it was in the days of the kingdom: more light in all rooms, clear water, colors, and people of long ago. And a door of light behind the guardian leads on.
# After loading, and for whoever comes back, all of that simply stands there.
const Guardian := preload("guardian.gd")
const STANDS := Vector3(0, 0, -83.6)  # so that its hands are under REST_AT
const ROOM := 2.5  # metres round STANDS that must be free of the own feet before it rises
# seconds of the scene
const RISE := 1.5
const BREATHES := 4.6  # its sound: the knee meets the floor 4.75 s later
const KNEEL := 6.5
const OFFER := 9.5
const READY := 12.0  # now one can take it
const CALM := {"comes": 1.0, "ready": 4.2}  # little motion: it fades in as it will stay
const SPOKEN := 21.0  # and until here one can skip: E held
const GATE := Vector3(0, 0, -89.55)
const SIZE := 1.2  # of the door
const DOOR_AT := {"light": 2.0, "stands": 3.4, "opens": 4.6, "end": 7.0}  # seconds after the gift
const GLOWS := 0.19  # of all the light a second
# how a room looks when it is restored: these times what it was
const MORE := {"candle_strong": 1.55, "shaft_strong": 1.5}
# and these instead of what was
const THEN := {
	"hall_up": Color(0.44, 0.45, 0.41),
	"hall_down": Color(0.50, 0.38, 0.25),
	"hall_air": Vector4(0.085, 0.068, 0.045, 0.008),
	"candle": Color(1.0, 0.75, 0.48)
}
const PLAIN := {  # what the shaders take where a room says nothing
	"candle_strong": 1.5,
	"shaft_strong": 1.5,
	"hall_up": Color(0.30, 0.35, 0.40),
	"hall_down": Color(0.33, 0.24, 0.17),
	"hall_air": Vector4(0.030, 0.026, 0.024, 0.006),
	"candle": Color(1.0, 0.68, 0.40)
}
const FRESH := {"Lapis": 1.45, "Turquoise": 1.45, "Blue": 1.45, "Indigo": 1.35, "Bronze": 1.25}  # colors that were pale
const ROOMS := ["vestibule", "hall", "echo", "trial"]  # by their number, see room_at()
const WHOLE := Color(1.18, 1.08, 0.92)  # plaster without stains: the picture of the limestone, a little paler
const CLEAR := Color(0.03, 0.40, 0.43)  # the water
# the people of long ago in each room: from, to, how tall, a child. Where both places are the same they only stand there
const CITIZENS := {
	"hall":
	[
		[Vector3(-7.6, 0, -11.2), Vector3(-7.6, 0, -19.4), 0.96, false],
		[Vector3(7.9, 0, -20.6), Vector3(7.9, 0, -20.6), 0.92, false],
		[Vector3(3.6, 0, -9.0), Vector3(3.6, 0, -23.0), 0.60, true],
		[Vector3(4.3, 0, -9.6), Vector3(4.3, 0, -23.6), 0.54, true],
		[Vector3(-3.4, 0, -25.6), Vector3(-3.4, 0, -25.6), 0.98, false]
	],
	"echo":
	[
		[Vector3(-11.6, 0, -47.8), Vector3(-11.6, 0, -40.2), 0.96, false],
		[Vector3(11.3, 0, -44.0), Vector3(11.3, 0, -44.0), 0.92, false],
		[Vector3(11.6, 0, -43.0), Vector3(11.6, 0, -43.0), 0.58, true],
		[Vector3(-8.6, 0, -54.4), Vector3(-8.6, 0, -54.4), 0.98, false],
		[Vector3(5.6, 0, -55.0), Vector3(10.6, 0, -50.0), 0.94, false]
	],
	"trial":
	[
		[Vector3(-9.8, 0, -69.4), Vector3(-9.8, 0, -69.4), 0.96, false],
		[Vector3(9.6, 0, -70.2), Vector3(9.6, 0, -70.2), 0.92, false],
		[Vector3(8.9, 0, -69.4), Vector3(8.9, 0, -69.4), 0.58, true],
		[Vector3(-13.6, 0, -86.0), Vector3(-13.6, 0, -77.6), 0.98, false],
		[Vector3(13.6, 0, -78.0), Vector3(13.6, 0, -86.4), 0.94, false]
	]
}
const STROLL := 0.75  # metres a second
var figure: Node3D = Guardian.new()
var trial: Node3D
var t := -1.0  # seconds of the own scene; below 0: there is none
var offered := false  # the shard lies ready
var got := false  # the rules have given it to us in this run
var asked := 0.0  # seconds until one may ask again
var since := -1.0  # seconds since it was taken; below 0: nothing happens
var page := false  # it is still to be told what one got
var solid := false
var solids: Array[CollisionShape3D] = []
var stirs := 0.0
var glow := 0.0  # 0: as one found it, 1: all restored
var glow_to := 0.0
var lit_up := {}  # look -> the glow its materials have now
var base := {}  # look -> what kit and rooms had said
var tints := {}
var plaster := {}  # look -> the pictures of its walls as they were found
var whole := {}  # look -> its walls are repaired
var gate := {"open": false, "door": null, "leaf": null, "cover": null, "light": null, "shapes": []}
var crowd: Array[Dictionary] = []  # body, at, back, rests
var crowd_in := ""
var crowd_seen := 0.0
var frame := 0
var lamp := Vector3.INF


func _init() -> void:
	super()
	number = 3
	name_ = "trial"


func _ready() -> void:
	super()
	figure.position = STANDS
	shell.add_child(figure)
	figure.begin()


func plan() -> void:
	trial = quest.get_node("trial")
	jobs.append(wait_for_it)
	jobs.append(func() -> void: jobs = figure.dress(quest.kit, look) + jobs)
	jobs.append(in_the_way)
	jobs.append(func() -> void: gate.light = sheet_of_light(Vector2(1.30, 2.24) * SIZE, GATE + Vector3(0, 0, -0.12)))
	jobs.append(func() -> void: gate.cover = sheet_of_light(Vector2(2.04, 3.02) * SIZE, GATE + Vector3(0, 0, 0.30)))
	jobs.append(door_of_light)
	for i in CITIZENS.trial.size():
		jobs.append(
			func() -> void: crowd.append({"body": quest.people.body(1.0, i == 2), "small": i == 2, "at": 0.0, "back": false, "rests": 0.0})
		)
		jobs.append(func() -> void: quest.kit.tell(crowd[i].body, &"woken", Color(1.0, 0.72, 0.36, 1.9)))
	jobs.append(remember)
	sun_over(trial.REST_AT + Vector3.UP * 0.5, "DO_TAKE", 3.4, take, func() -> bool: return offered and asked <= 0.0, {"thick": 1.2})
	sun_over(
		GATE + Vector3.UP * 1.3,
		"DO_VISIT",
		3.0,
		func() -> void: quest.do("visit_kingdom"),
		func() -> bool: return gate.open and t < 0.0,
		{"thick": 0.9}
	)


func wait_for_it() -> void:  # its shape is worked out on threads
	if not figure.done:
		jobs.push_front(wait_for_it)
		OS.delay_usec(50)


func in_the_way() -> void:
	var body := StaticBody3D.new()
	body.collision_layer = main.ROCK
	var trunk := CylinderShape3D.new()
	trunk.radius = 1.2
	trunk.height = 4.0
	shape(body, trunk, Transform3D(Basis(), STANDS + Vector3(0, 2.0, -0.1)))
	var hands_ := BoxShape3D.new()
	hands_.size = Vector3(1.2, 0.5, 0.8)
	shape(body, hands_, Transform3D(Basis(), STANDS + Vector3(0, 0.85, 1.35)))
	add_child(body)
	for c: CollisionShape3D in body.get_children():
		c.disabled = true
		solids.append(c)


func sheet_of_light(size: Vector2, at: Vector3) -> MeshInstance3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	m.render_priority = 3
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.93, 0.74))
	ramp.set_color(1, Color(1.0, 0.66, 0.32))
	var picture := GradientTexture2D.new()
	picture.gradient = ramp
	picture.fill = GradientTexture2D.FILL_RADIAL
	picture.fill_from = Vector2(0.5, 0.45)
	picture.fill_to = Vector2(0.5, 1.15)
	m.albedo_texture = picture
	var q := QuadMesh.new()
	q.size = size
	var e := MeshInstance3D.new()
	e.mesh = q
	e.material_override = m
	e.position = at + Vector3.UP * size.y * 0.5
	e.visible = false
	shell.add_child(e)
	return e


func door_of_light() -> void:
	gate.door = put("Sun_Door", GATE, 0.0, true, 1.0, 0.0, SIZE)
	if gate.door:
		gate.leaf = gate.door.get_node("Swing")
		gate.door.visible = false
	for b: Node in shell.get_children():
		if b is StaticBody3D:
			gate.shapes.append_array(b.find_children("*", "CollisionShape3D", false, false))
	for c: CollisionShape3D in gate.shapes:
		c.disabled = true


func remember() -> void:  # what the rooms look like now. Runs last, when each has its light. Nothing is written into them: until the gift all stays as it was
	for l: String in ROOMS:
		whole[l] = false
		lit_up[l] = 0.0
		plaster[l] = {}
		for k: String in ["base", "relief", "orm", "tint"]:
			plaster[l][k] = quest.kit.mats[l].Plaster.get_shader_parameter(k)
		var one: ShaderMaterial = quest.kit.mats[l].Limestone
		base[l] = {}
		tints[l] = {}
		for k: String in PLAIN:
			var v: Variant = one.get_shader_parameter(k)
			base[l][k] = v if v != null else PLAIN[k]
		for n: String in FRESH:
			if quest.kit.mats[l].has(n):
				tints[l][n] = quest.kit.mats[l][n].get_shader_parameter("tint")
	var now: Dictionary = base[look].merged({"lamps": quest.kit.mats[look].Limestone.get_shader_parameter("lamps")})
	for m: ShaderMaterial in figure.skins + figure.clear:
		for k: String in now:
			m.set_shader_parameter(k, now[k])
	known = "?"
	follow.call_deferred(quest.snap)


# ---- how the run stands
func done() -> bool:
	return snap.get("cinematic_done", false) or behind()


func follow(s: Dictionary) -> void:
	super(s)
	if quest.warming and not s.has("mine") or base.is_empty():  # what warm() in quest.gd says is no run. Its last word is one again
		known = "?"
		return
	var id: String = s.get("id", "")
	var fresh := known == "?" or id != known
	var first := known in ["?", ""]  # just loaded, or just come into a run
	if fresh:
		var was := known
		known = id
		if was != "?" and done() and glow_to == 1.0:  # the run was left, and who has the shard may stay
			return
		t = -1.0
		since = -1.0
		offered = false
		got = false
		page = false
	if t >= 0.0:
		return  # the own scene goes on
	if done():
		if since < 0.0:
			settle(fresh and first)
	elif fresh:
		glow_to = 0.0
		glow = 0.0
		_walls(false)
		figure.be("sleep")
		figure.show_(0.0)
		trial.aligned = 0.0
		trial.given = -1.0
		_gate(-1.0)
		firm(false)


func settle(at_once := false) -> void:  # all of it is over: so it stands there. The light glides for whoever sees it
	glow_to = 1.0
	if at_once or not in_space():
		glow = 1.0
		_walls(true)
	trial.aligned = 1.0
	trial.given = 1e3
	figure.be("rest")
	figure.show_(1.0)
	_gate(1e3)
	quest.keep("VOICE_GUARDIAN", speak)
	quest.keep("KEPT_GIFT", again)


func speak() -> void:
	quest.voice("VOICE_GUARDIAN", ["GUARDIAN_1", "GUARDIAN_2", "GUARDIAN_3"])


func again() -> void:  # out of the journal
	quest.recall("GIFT_TITLE", "SHARD_FULL", "GIFT_NOTE", func() -> Control: return null)


func event(e: Dictionary) -> void:
	if e.what != "reward" or e.who != main.net.me:
		return
	got = true
	if t < 0.0:  # in the own scene one hears of it at the end
		quest.say("NEWS_REWARD")


func answer(action: String, code: String) -> void:
	if action == "finish_guardian":
		asked = 0.0
		if t >= 0.0 and code in ["ok", "again"]:
			receive()
	elif action == "visit_kingdom" and code in ["ok", "again"]:
		quest.get_node("kingdom").enter()


func take() -> void:  # also to skip: it asks for the same
	asked = 1.5
	quest.do("finish_guardian")


func receive() -> void:
	var calm: bool = quest.calm()
	var seen: float = figure.seen if figure.visible else 0.0
	t = -1.0
	since = 0.0
	offered = false
	page = true
	quest.spoken_.clear()
	quest.keep("VOICE_GUARDIAN", speak)
	quest.keep("KEPT_GIFT", again)
	trial.given = 0.0
	glow_to = 1.0
	quest.play("reward", null, false)
	if seen <= 0.0:
		figure.be("rest")
		figure.show_(0.0)
		figure.fade(1.0, 2.0)
	elif calm:  # it goes, and comes again as it will stay, see _after()
		figure.fade(0.0, 1.0)
	else:
		figure.go("rest", 3.0)


func comes(in_: bool) -> void:
	stirs = 0.0
	if in_ or t < 0.0:
		return
	quest.spoken_.clear()
	if snap.get("cinematic_done", false):  # somebody has taken it meanwhile, and we have gone: then it is over
		t = -1.0
		if got:
			quest.say("NEWS_REWARD")
		settle()
	else:  # whoever comes back finds it waiting
		t = 1e3
		offered = true
		figure.be("offer")
		figure.show_(1.0)


# ---- each frame
func begins(stage: String) -> Vector3:
	return main.SANCTUARY + Vector3(0, 0.05, -64.0) if stage == "guardian" else Vector3.INF


func views() -> Array:
	return [[main.SANCTUARY + Vector3(0, 0.05, -76.5), 0.0], [main.SANCTUARY + Vector3(2.0, 0.05, -87.0), 0.7]]


func warm(on: bool) -> void:
	if on:
		figure.be("offer")
		if gate.door:
			gate.door.visible = true
		for e: MeshInstance3D in [gate.light, gate.cover]:
			e.visible = true
	else:
		figure.show_(0.0)
		_gate(-1.0)


func near(eye: Vector3, way: Vector3) -> Dictionary:
	var o := super(eye, way)
	if o.is_empty() and t >= 0.0 and t < SPOKEN and asked <= 0.0:
		o = {"at": eye + way * 0.5, "text": "DO_SKIP", "use": take, "reach": 1.0, "long": true}
	return o


func tick(dt: float) -> void:
	shell.visible = shown()
	if base.is_empty():  # still being built
		return
	if quest.warming:
		frame += 1
		figure.show_(0.5 if frame % 2 else 1.0)  # both of its shaders
		figure.tick(dt, true)
		return
	_step_in(here() == number)
	asked = maxf(asked - dt, 0.0)
	if glow != glow_to:
		glow = move_toward(glow, glow_to, dt * GLOWS)
	if lit_up.values().any(func(k: float) -> bool: return k != glow):
		frame += 1
		for i in ROOMS.size():  # while it glides the own room, and of the others one in each picture, in turns: nobody sees those. A jump is for all
			var l: String = ROOMS[i]
			if lit_up[l] != glow and (i == here() or i == frame % ROOMS.size() or absf(lit_up[l] - glow) > 0.1):
				_restore(l, smoothstep(0.0, 1.0, glow))
				lit_up[l] = glow
	elif glow == 1.0 and whole.values().has(false):
		_walls(true, true)
	_people(dt)
	if not shell.visible:
		return
	if t >= 0.0:
		_scene(dt)
	elif since >= 0.0:
		_after(dt)
	elif inside and not done() and snap.get("stage", "") == "guardian" and trial.goes > trial.RESTS:
		_wait(dt)
	var eye: Vector3 = main.walker.position + Vector3.UP * 1.6
	var held: Vector3 = trial.shard_at()
	figure.held = move_toward(figure.held, 1.0 if held.is_finite() and figure.pose == "offer" else 0.0, dt * 0.8)
	if held.is_finite():
		figure.held_at = held + main.SANCTUARY
	figure.tick(dt, quest.calm(), eye if inside else Vector3.INF)
	_lamp()
	if figure.visible and not solid and _apart() > 1.75:
		firm(true)


func _step_in(now: bool) -> void:  # the sound of the water comes from trial.gd
	if now != inside:
		inside = now
		comes(inside)


func leave() -> void:
	shell.visible = false
	_step_in(false)
	_people(1e3)


func _apart() -> float:
	var p := me() - STANDS
	return minf(Vector2(p.x, p.z).length(), Vector2(p.x, p.z - 1.35).length() + 0.6)


func firm(on: bool) -> void:
	solid = on
	for c in solids:
		c.set_deferred("disabled", not on)


func _wait(dt: float) -> void:  # it never rises where somebody stands
	if _apart() > ROOM:
		t = 0.0
		return
	stirs -= dt
	if stirs <= 0.0:
		stirs = 3.0
		quest.say("GUARDIAN_ROOM")
		trial.ring(STANDS, 0.8)


func passed(was: float, at: float) -> bool:
	return was < at and t >= at


func _scene(dt: float) -> void:
	var was := t
	t += dt
	var calm: bool = quest.calm()
	trial.aligned = maxf(trial.aligned, smoothstep(0.0, 5.0 if calm else 2.8, t))
	if t >= 1e3:
		return
	if calm and not figure.visible and passed(was, CALM.comes):
		figure.be("offer")
		figure.show_(0.01)
		figure.fade(1.0, 3.0)
		quest.play("guardian", STANDS + main.SANCTUARY, false)
		t = OFFER  # from here on it is the same scene, only that nothing moves
		return
	if figure.pose == "offer" and figure.seen < 1.0:
		t = minf(t, READY - 0.01)
	if not calm or figure.visible:
		if passed(was, RISE) and not figure.visible:
			figure.be("sleep")
			figure.show_(1.0)
			figure.go("wake", 4.6)
		if passed(was, BREATHES):
			quest.play("guardian", STANDS + main.SANCTUARY, false)
		if passed(was, KNEEL):
			figure.go("kneel", 2.9)
		if passed(was, OFFER) and figure.pose != "offer":
			figure.go("offer", 2.5)
		if passed(was, OFFER + 0.6):
			speak()
		if figure.pose == "wake" and floorf(was * 1.4) != floorf(t * 1.4):
			trial.ring(STANDS + Vector3(sin(t * 5.0) * 0.6, 0, cos(t * 5.0) * 0.6), 0.45)
		if passed(was, KNEEL + 2.6):
			trial.ring(STANDS + Vector3(0, 0, 0.4), 0.6)
	if t >= READY:
		offered = true


func _after(dt: float) -> void:
	since += dt
	if figure.pose != "rest" and figure.seen <= 0.0:
		figure.be("rest")
		figure.fade(1.0, 1.6)
	if page and since > 1.5:
		page = false
		quest.hud.card.visible = false
		quest.hud.read(tr("GIFT_TITLE"), tr("SHARD_FULL"), tr("GIFT_NOTE" if got else "GIFT_AGAIN"), main.walker.position)
	trial.aligned = move_toward(trial.aligned, 1.0, dt * 0.5)
	trial.to = me() + Vector3.UP * 1.15
	_gate(since)
	if since > DOOR_AT.end and glow == glow_to:
		since = -1.0


func _gate(s: float) -> void:  # a door comes out of light. s: seconds since the gift
	if gate.door == null:
		return
	var there: bool = s >= DOOR_AT.stands
	if there != gate.door.visible:
		gate.door.visible = there
		for c: CollisionShape3D in gate.shapes:
			c.set_deferred("disabled", not there)
	var bright := smoothstep(DOOR_AT.light, DOOR_AT.stands - 0.1, s) * (1.0 - smoothstep(DOOR_AT.stands + 0.1, DOOR_AT.opens + 0.4, s))
	gate.cover.visible = bright > 0.003
	gate.cover.material_override.albedo_color.a = bright
	gate.light.visible = there
	if s >= DOOR_AT.opens and not gate.open and s < 100.0:
		quest.play("door", GATE + main.SANCTUARY, false)
	gate.open = s >= DOOR_AT.opens
	var wide := smoothstep(DOOR_AT.opens, DOOR_AT.end, s)
	if quest.calm():
		wide = 1.0 if gate.open else 0.0
	gate.leaf.rotation.y = wide * preload("sanctuary.gd").LEAF


func _lamp() -> void:  # its heart is one more lamp of the room. It comes from far below, where no light reaches the floor, so it never jumps
	var at: Vector3 = figure.core() - main.SANCTUARY + Vector3(0, -0.2, 0.8)
	at.y -= (1.0 - figure.light()) * 14.0 if figure.light() < 0.7 or figure.pose in ["sleep", "wake"] else 0.0
	if not figure.visible:
		if lamp == Vector3.INF:
			return
		at.y = -14.0
	if at.distance_to(lamp) < 0.004:
		return
	lamp = at
	var all: PackedVector4Array = quest.kit.mats[look].Limestone.get_shader_parameter("lamps")
	all[10] = Vector4(at.x + main.SANCTUARY.x, at.y, at.z + main.SANCTUARY.z, 0.41)
	quest.kit.light(look, {"lamps": all})


# ---- the rooms as they once were
func _restore(l: String, k: float) -> void:
	var now := {}
	for n: String in base[l]:
		now[n] = lerp(base[l][n], base[l][n] * MORE[n] if MORE.has(n) else THEN[n], k)
	quest.kit.light(l, now)
	for n: String in tints[l]:
		var c: Color = tints[l][n]
		quest.kit.mats[l][n].set_shader_parameter("tint", c.lerp(Color(c.r * FRESH[n], c.g * FRESH[n], c.b * FRESH[n], c.a), k))
	var room_ := quest.get_node_or_null(l) as Room
	if room_ and room_.water:
		for n: String in now:
			room_.water.set_shader_parameter(n, now[n])
		room_.water.set_shader_parameter("deep", Color(0.05, 0.25, 0.26).lerp(CLEAR, k))


func _walls(good: bool, unseen := false) -> void:  # unseen: only where nobody can watch them change, two rooms away
	for i in ROOMS.size():
		var l: String = ROOMS[i]
		if whole[l] == good or unseen and absi(here() - i) < 2:
			continue
		whole[l] = good
		var from: ShaderMaterial = quest.kit.mats[l].Limestone
		for k: String in plaster[l]:
			quest.kit.mats[l].Plaster.set_shader_parameter(
				k, plaster[l][k] if not good else WHOLE if k == "tint" else from.get_shader_parameter(k)
			)


func people_in(room_: String) -> int:
	return crowd.filter(func(c: Dictionary) -> bool: return c.body.visible).size() if crowd_in == room_ else 0


func _people(dt: float) -> void:  # always the same five, in the room where one is
	if crowd.is_empty():
		return
	var room_: String = ROOMS[here()] if here() in [1, 2, 3] and glow > 0.55 and in_space() else ""
	if room_ != crowd_in:
		crowd_seen = move_toward(crowd_seen, 0.0, dt * 1.2)
		if crowd_seen <= 0.0:
			crowd_in = room_
			for c in crowd:
				c.at = 0.0
				c.back = false
				c.rests = 0.0
	elif crowd_in != "":
		crowd_seen = move_toward(crowd_seen, 1.0, dt * 0.4)
	for i in crowd.size():
		var c := crowd[i]
		if crowd_in == "" or crowd_seen <= 0.0:
			if c.body.visible:
				quest.people.show_(c.body, 0.0)
			continue
		_citizen(c, CITIZENS[crowd_in][i], i, dt)


func in_space() -> bool:
	return main.space_at(main.walker.position) == space


func _citizen(c: Dictionary, q: Array, i: int, dt: float) -> void:
	var from: Vector3 = q[0]
	var to: Vector3 = q[1]
	var long := from.distance_to(to)
	var walks: bool = long > 0.1 and not quest.calm() and c.rests <= 0.0
	var pace: float = STROLL * (1.35 if q[3] else 1.0)
	if walks:
		c.at += pace * dt * (-1.0 if c.back else 1.0)
		if c.at <= 0.0 and c.back or c.at >= long and not c.back:
			c.at = clampf(c.at, 0.0, long)
			c.back = not c.back
			c.rests = 3.0 + i
	else:
		c.rests -= dt
	var b: Node3D = c.body
	var p: Vector3 = from.lerp(to, c.at / long) if long > 0.1 else from
	var on := (to - from) * (-1.0 if c.back else 1.0) if long > 0.1 else Vector3(-signf(p.x), 0, 0.25 * (1 if i % 2 else -1))
	b.global_position = p + main.SANCTUARY
	b.rotation.y = lerp_angle(b.rotation.y, atan2(on.x, on.z), 1.0 - exp(-dt * 3.0))
	b.scale = Vector3.ONE * q[2]
	if b.has_method("move"):
		b.move(Vector3(0, 0, pace / q[2]) if walks else Vector3.ZERO, false, dt)
	var near_ := smoothstep(1.3, 3.0, me().distance_to(p))  # they are gone before anybody walks through them
	quest.people.show_(b, crowd_seen * near_ * 0.85)
