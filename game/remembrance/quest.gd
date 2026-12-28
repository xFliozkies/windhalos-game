extends Node3D
# Remembrance in the running game. main.gd adds it once; without it everything else goes on as before.
# It holds the bridge to the rules (net_bridge.gd), the things (kit.gd), the sounds (audio.gd), what is written over the picture (hud.gd, journal.gd)
# and the parts: desert.gd and sanctuary.gd. All of it is read beside the game, and built in pieces: of LOADING microseconds a frame behind the loading picture, of BUDGET while one plays.
#
# A PART is a script that begins with: extends "res://remembrance/quest.gd".Part
# It may answer to these; all but plan() can stay as they are:
#     plan()          once, when the kit is there: jobs.append(some Callable) for each small piece of work. One should take less than 2 ms
#     follow(snap)    how the own run stands, see snapshot() in state.gd. Also after loading: build that state, play no scene
#     event(e)        something has just happened: {what, who, ...}. Here belong scenes and sounds
#     answer(action, code)    to a wish of ours, see ACCEPTED in state.gd
#     warm(on)        behind the loading picture: show everything once that is not always to be seen, so that nothing has to be prepared later
#     near(eye, way)  the thing one stands at and looks at, or {}. The common one chooses from "offers", which is nearly always enough
#     tick(dt)        each frame while one is in its space
#     leave()         one has just left its space
#     beyond(p)       p, or where one is after a step through a door of this part
#     begins(stage)   where a run begins that was put at this stage by --quest; Vector3.INF: this part does not know
#     views()         [place in the world, turn]: from where everything of it is seen once, behind the loading picture
# and has: quest, main, space (2 the desert, 3 the sanctuary; it counts from the middle of that space), look (of the kit), shell, jobs, offers, put(), dark
# A room under the sand is a part too, see Room in sanctuary.gd.
# An offer: {"at": place in the world, "text": key of strings.json, "use": Callable, "reach": metres from the eye, "when": Callable -> bool, or nothing,
#     "thick": how far before "at" the thing itself may begin, 0.4 if nothing is said
#     "aimed": true, where several lie close together: only the way of the eye counts, not what is a little nearer}
#
# For the parts: do(), snap, play(), keep(), say(), voice(), read(), place(), calm(), and hold(): the feet stand still, and W A S D move a thing until E lets go. Angles and other things that glide go to do() when the hand lets go:
# a host hears at most ten wishes a second.
const DIR := "res://remembrance/"
const PARTS := ["desert", "sanctuary", "hall", "echo", "trial", "gift", "kingdom"]
const FILES := ["net_bridge", "kit", "audio", "hud", "journal", "book", "vision", "people", "guide", "guardian", "threads"] + PARTS
const TEXTS := ["strings.json", "strings_kingdom.json"]
const BUDGET := 1000
const LOADING := 8000
const PATIENCE := 20000  # milliseconds
const LONG := 0.9  # seconds one holds E to skip a scene, so that nobody does it who only wants to see their God Shard
const VAULT := 3  # the number of the sanctuary among the spaces, see space_at() in main.gd
static var spoken := false
var main: Node3D
var file := ""
var stage := ""  # a stage to begin with, only for tests
var State: GDScript
var bridge: Node
var kit: Node
var audio: Node
var hud: CanvasLayer
var journal: CanvasLayer
var book: Node3D  # the Ancient Book in the hands
var vision: Node3D  # what the water shows, and the drawings on the pages
var people: Node3D  # the echoes one meets
var guide: Node3D  # the one who goes ahead over the dunes
var parts: Array[Node] = []
var snap := {}
var offered := {}  # what E would use now
var down := false  # E went down for something of the quest: until it is let go it shows no God Shard (walker.gd, using)
var pressing := -1.0  # seconds E is held for what needs a long press, "long" in an offer: skipping a scene. Below 0: it is not
var hands := {}  # what one holds, see hold()
var kept := {}  # key of a line -> Callable: what one has heard and seen, to be called up again in the journal
var held := 0  # the longest time the main thread was needed at once while everything was built, behind the loading picture; microseconds
var busy := 0  # and since then, while one plays
var waited := 0  # so long the loading picture stood only for the quest, milliseconds
var dark := 0.0  # on the way through a dark door
var planned := false
var plans := 0  # so many parts have said what they need
var budget := LOADING
var lamps_of := -1
var was_in := -1


class Part:
	extends Node3D
	var quest: Node3D
	var main: Node3D
	var space := 2
	var jobs: Array[Callable] = []
	var offers: Array[Dictionary] = []
	var dark := 0.0  # 0 to 1: how dark it is before the eye
	var look := "desert"  # what its things wear, see LOOKS in kit.gd
	var shell: Node3D = self  # what its things hang on

	func plan() -> void:
		pass

	func follow(_snap: Dictionary) -> void:
		pass

	func event(_e: Dictionary) -> void:
		pass

	func answer(_action: String, _code: String) -> void:
		pass

	func warm(_on: bool) -> void:
		pass

	func tick(_dt: float) -> void:
		pass

	func leave() -> void:
		pass

	func beyond(p: Vector3) -> Vector3:
		return p

	func begins(_stage: String) -> Vector3:
		return Vector3.INF

	func views() -> Array:
		return []

	func near(eye: Vector3, way: Vector3) -> Dictionary:
		var best := {}
		var most := 0.0
		for o in offers:
			var to: Vector3 = o.at - eye
			var d := to.length()
			if d > o.reach or o.has("when") and not o.when.call():
				continue
			var k := way.dot(to / maxf(d, 0.01))
			var worth := k if o.get("aimed", false) else k - d * 0.05
			if k > 0.82 and worth > most:
				most = worth
				best = o
		return best

	# a thing of the kit, with what one bumps into. at: from the middle of the space; turn: degrees; open: how much sky reaches it; far: from there on it is not drawn, 0: always
	# size: larger or smaller than in the kit. Then only its body is solid, not a leaf or lid that turns
	func put(thing: String, at: Vector3, turn := 0.0, solid := true, open := 1.0, far := 0.0, size := 1.0) -> Node3D:
		var m: Node3D = quest.kit.make(thing, look)
		if m == null:
			return null
		m.position = at
		m.rotation.y = deg_to_rad(turn)
		if open < 1.0:
			quest.kit.tell(m, &"open", open)
		if far > 0.0:
			for e: GeometryInstance3D in m.find_children("*", "GeometryInstance3D", true, false):
				e.visibility_range_end = far
		shell.add_child(m)
		var shapes: Dictionary = quest.kit.solid(thing) if solid else {}
		for part: String in shapes:
			if size != 1.0 and part != "Body":
				continue
			var body := StaticBody3D.new()
			body.collision_layer = main.ROCK
			for q: Array in shapes[part]:
				shape(body, q[0] if size == 1.0 else resized(q[0], size), Transform3D(q[1].basis, q[1].origin * size))
			if size == 1.0:
				m.get_node(part).add_child(body)
			else:  # beside it: the engine wants no shape on something that is stretched
				body.transform = m.transform
				shell.add_child(body)
		m.scale = Vector3.ONE * size
		return m

	static func resized(s: Shape3D, by: float) -> Shape3D:
		var out: Shape3D = s.duplicate()
		if out is BoxShape3D:
			out.size *= by
		elif out is CylinderShape3D:
			out.radius *= by
			out.height *= by
		return out

	func night(at: Vector3, size: Vector2) -> Node3D:  # the black of a door that leads into another space, seen from both sides
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = Color.BLACK
		var q := QuadMesh.new()
		q.size = size
		var e := MeshInstance3D.new()
		e.mesh = q
		e.material_override = m
		e.position = at + Vector3.UP * size.y * 0.5
		shell.add_child(e)
		return e

	func shape(body: StaticBody3D, s: Shape3D, at: Transform3D) -> void:
		var c := CollisionShape3D.new()
		c.shape = s
		c.transform = at
		body.add_child(c)


# ---- what must be there before anything begins
static func fault(from := DIR) -> String:  # "" if everything can be read
	for f: String in ["quest.json"] + TEXTS:
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(from + f)) != OK or not json.data is Dictionary:
			return f + " cannot be read"
	for f: String in FILES:
		var s := load(DIR + f + ".gd") as GDScript
		if s == null or not s.can_instantiate():
			return f + ".gd cannot be read"
	return ""


static func speak() -> void:  # strings.json for tr(). English is what the engine falls back to
	if spoken:
		return
	spoken = true
	for f: String in TEXTS:
		var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + f))
		for l: String in all:
			var t := Translation.new()
			t.locale = l
			for k: String in all[l]:
				t.add_message(k, all[l][k])
			TranslationServer.add_translation(t)


static func file_for(m: Node3D, stage_: String) -> String:  # tests and trials never touch what the player has reached
	if stage_ == "" and not m.menu.testing:
		return "user://remembrance.json"
	return OS.get_temp_dir().path_join("windhalos-quest-%d.json" % OS.get_process_id())


func _init(m: Node3D, file_ := "", stage_ := "") -> void:
	main = m
	stage = stage_
	file = file_ if file_ != "" else file_for(m, stage_)
	passing = file_ == "" and file != "user://remembrance.json"


var passing := false  # the file goes when the game ends


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	speak()
	State = load(DIR + "state.gd")
	bridge = load(DIR + "net_bridge.gd").new(main.net, file)
	if stage != "":
		var fresh: RefCounted = beginning(bridge.store.token, stage)
		if fresh == null:
			print("--quest: there is no stage %s. There are: %s" % [stage, ", ".join(State.quest.stages)])
			stage = ""
		else:
			bridge.store.state = fresh
	bridge.sky = sun
	bridge.told.connect(_told)
	bridge.event.connect(_event)
	bridge.answered.connect(_answered)
	hud = load(DIR + "hud.gd").new(self)
	add_child(hud)
	journal = load(DIR + "journal.gd").new(self)
	add_child(journal)
	book = load(DIR + "book.gd").new(self)
	add_child(book)
	kit = load(DIR + "kit.gd").new()
	audio = load(DIR + "audio.gd").new()
	audio.sounded.connect(hud.sound)
	for n: String in PARTS:
		var p: Part = load(DIR + n + ".gd").new()
		p.name = n
		p.quest = self
		p.main = main
		parts.append(p)
		add_child(p)
	for n: Node in [kit, audio, bridge]:
		add_child(n)
	kit.begin()
	audio.begin()
	vision = load(DIR + "vision.gd").new(self)
	people = load(DIR + "people.gd").new(self)
	people.position = main.DESERT
	guide = load(DIR + "guide.gd").new(self)
	guide.position = main.DESERT
	bridge.guided.connect(guide.hear)
	vision.position = main.DESERT
	add_child(vision)
	add_child(people)
	add_child(guide)


func _exit_tree() -> void:
	if passing:
		bridge.store.finish()
		bridge.store.state.dirty = false
		for f: String in [file, file + ".tmp"]:
			if FileAccess.file_exists(f):
				DirAccess.remove_absolute(f)


# A run that has just come to this stage, by the rules themselves: one player does all that leads there. null: there is no such stage
static func beginning(token: String, to: String) -> RefCounted:
	var rules: GDScript = load(DIR + "state.gd")
	var q: Dictionary = rules.quest
	if not to in q.stages:
		return null
	var state: RefCounted = rules.new()
	var act := func(action: String, args: Dictionary, where: String) -> void:
		state.apply(token, action, args, {token: {"id": 1, "at": rules.place(where)}}, rules.noon())
	var echoes := func() -> void:
		for p: String in q.plates:
			act.call("step_plate", {"plate": p, "occupied": true}, "plate_" + p)
			if p != q.plates[-1]:
				act.call("leave_echo", {"plate": p}, "plate_" + p)
		state.tick(q.hold_seconds + 0.1, {token: {"id": 1, "at": rules.place("plate_" + q.plates[-1])}})
	var steps := {
		"tablet":
		func() -> void:
			act.call("take_book", {}, "lectern")
			act.call("examine_tablet", {}, "tablet"),
		"veyrath": func() -> void: act.call("take_fragment", {"fragment": "left"}, "fragment_left"),
		"dunes":
		func() -> void:
			for f: String in q.fragments:
				act.call("take_fragment", {"fragment": f}, "fragment_" + f)
				act.call("place_fragment", {"fragment": f, "slot": f}, "elder_table"),
		"oasis":
		func() -> void:
			for i in int(q.markers):
				act.call("request_gust", {"marker": i}, rules.cairn(i))
				act.call("reach_cairn", {"cairn": i + 1}, rules.cairn(i + 1))
			act.call("inspect_oasis", {}, "oasis"),
		"court": func() -> void: act.call("inspect_canyon", {}, "reading_stone"),
		"seal":
		func() -> void:
			for o: String in q.obelisks.order:
				var turned: Vector2 = rules.aim(o, rules.noon().to)
				act.call("adjust_obelisk", {"which": o, "yaw": turned.x, "pitch": turned.y}, "obelisk_" + o)
				state.tick(q.light.steady, {token: {"id": 1, "at": rules.place("court")}}, rules.noon()),
		"hall":
		func() -> void:
			for side: int in [3, 4]:
				var path := []
				rules.Slides.scramble(side, 18 if side == 3 else 36, path)
				for index: int in path:
					var before: String = state.run_of(token)["picture" if side == 3 else "inscription"]
					act.call("slide", {"side": side, "before": before, "index": index}, "leaf_village" if side == 3 else "leaf_shard"),
		"echo":
		func() -> void:
			for i in q.murals.size():
				act.call("swap_murals", {"mural": q.murals[i], "slot": i}, "mural_%d" % i),
		"trial": echoes,
		"guardian":
		func() -> void:
			var slot: int = state.run_of(token).true_pedestal
			act.call("inspect_shard", {"slot": slot}, "shard_%d" % slot),
		"kingdom": func() -> void: act.call("finish_guardian", {}, "shards")
	}
	for s: String in steps:
		if state.run_of(token).get("stage", "idle") == to:
			break
		steps[s].call()
	return state


func sun() -> Dictionary:  # of the desert, wherever one is: the real way of the day, neither the moon that lights the night nor the afternoon that is painted over the kingdom
	return {"hour": main.day.hour(), "to": main.day.way(main.day.angle)} if main.day else {}


# ---- for the parts
func do(action: String, args := {}) -> void:
	bridge.do(action, args)


func place(n: String) -> Vector3:  # one of quest.json, in the world
	return State.place(n)


func play(n: String, at: Variant = null, again := true) -> Node:  # again: one can hear it once more in the journal
	if warming:
		return null
	if again:
		keep(audio.LINES[n], func() -> void: audio.play(n))
	return audio.play(n, at)


func keep(line: String, again: Callable) -> void:
	kept[line] = again


func task() -> String:  # what is to be done now, in one line: from how the run stands and nothing else. The book and the journal say the same
	var stage_: String = snap.get("stage", "idle")
	var left := func(how: Array) -> int: return snap.get("fragments", {}).values().filter(func(f: String) -> bool: return f in how).size()
	match stage_:
		"idle":
			return tr("EXPEDITION_FOLIO_TASK_LECTERN" if snap.get("mine", {}).get("book", false) else "GOAL_IDLE")
		"tablet":
			return tr("EXPEDITION_FOLIO_TASK_SURVEY")
		"veyrath":
			var hidden: int = left.call(["hidden"])
			return tr("EXPEDITION_FOLIO_TASK_HOMES") % hidden if hidden else tr("EXPEDITION_FOLIO_TASK_TABLE") % left.call(["found"])
		"dunes":
			var cairn := int(snap.get("cairn", 0))
			return tr("EXPEDITION_FOLIO_TASK_FOOTSTEPS_%d" % cairn if cairn < int(State.quest.markers) else "EXPEDITION_FOLIO_TASK_WATER")
	return tr("GOAL_" + stage_.to_upper())


func say(key: String) -> void:
	hud.say(tr(key))


func read(title: String, big: String, note: String, at: Vector3, picture: Control = null) -> void:  # what stands on a thing, until one goes on
	hud.read(tr(title), tr(big), tr(note), at, picture)


func recall(title: String, big: String, note: String, picture: Callable) -> void:  # the same page out of the journal, wherever one is
	journal.close()
	hud.card.visible = false
	read(title, big, note, main.walker.position, picture.call())


var spoken_ := []  # what a voice still has to say
var speaks := ""  # the name of that voice
var breath := 0.0


func voice(name_: String, lines: Array) -> void:  # one line after the other; again in the journal
	keep(name_, voice.bind(name_, lines))
	speaks = name_
	spoken_ = lines.duplicate()
	breath = 0.0


func hush(names: Array) -> void:  # one has gone away from these voices: what they still had to say is not said elsewhere
	if speaks in names:
		spoken_.clear()


# Takes something in the hands. at: where it is; reach: metres, further away one lets go; words() -> what stands beside the key E;
# move(way, dt): x to the right, y forward, each frame; done(): E, or one was taken away. long: E must be held for LONG
func hold(at: Vector3, reach: float, words: Callable, move: Callable, done: Callable, long := false) -> void:
	let_go()
	hands = {"at": at, "reach": reach, "words": words, "move": move, "done": done, "long": long}


func let_go() -> void:
	if hands.is_empty():
		return
	var done: Callable = hands.done
	hands = {}
	main.walker.rooted = false
	done.call()


func calm() -> bool:  # the player wants little motion
	return main.menu.wants("calm")


func has(key: String) -> bool:
	return tr(key) != key


# ---- what the rest of the game asks
func ready_() -> bool:
	return planned and parts.all(func(p: Part) -> bool: return p.jobs.is_empty())


func with_me(id: int) -> bool:  # does this player go the same way?
	return id in snap.get("members", [])


func below(p: Vector3) -> bool:  # inside the box of the stair, where the land has a hole for us
	return parts.size() > 0 and parts[0].below(p)


func through(p: Vector3) -> Vector3:  # like through() in main.gd: by the dark door from the foot of the stair into the sanctuary, and back
	if parts.is_empty():
		return p
	var to: Vector3 = parts[0].through(p)
	for q: Part in parts:
		if to != p:
			break
		to = q.beyond(p)
	return to


func start() -> Vector3:  # where a run begins that was put at a stage by --quest; not finite: where everybody begins
	if stage == "":
		return Vector3.INF
	for q: Part in parts:
		var at := q.begins(stage)
		if at.is_finite():
			return at
	var i: int = State.quest.stages.find(stage)
	var p := place(
		(
			"archivist_door"
			if i < 2
			else "elder_table" if i < 3 else "marker_0" if i < 4 else "reading_stone" if i < 5 else "sun_dial" if i < 7 else "stair_top"
		)
	)
	if i < 2:
		p += Vector3(0, 0, 3.4).rotated(Vector3.UP, deg_to_rad(State.quest.places.archivist_door.turn))
	elif i == 4:
		p.z -= 3.0
	elif i < 7:
		p.z -= 2.5
	else:
		p.z += 2.3
	return p


func outside() -> void:  # onto the sand before the door: whoever has nothing more to seek down there
	var w: CharacterBody3D = main.walker
	var p := place("stair_top") + Vector3(0, 0, 2.3)
	w.position = Vector3(p.x, main.ground_at(p.x, p.z) + 0.05, p.z)
	w.velocity = Vector3.ZERO
	w.step_y = w.position.y
	w.turn = PI
	w.reset_physics_interpolation()
	dark = 1.0


func at_stones() -> bool:  # does one push the stones of the door?
	return not parts.is_empty() and parts[0].door != null and parts[0].door.side > 0


func leave_run() -> void:
	do("leave_run")


func can_return() -> bool:  # out of the memory into the present
	return State.in_room(main.walker.position, "kingdom")


func companions() -> Array:
	return (
		Array(snap.get("members", []))
		. filter(func(id: int) -> bool: return id != main.net.me and main.net.players.has(id))
		. map(func(id: int) -> String: return main.net.players[id].name)
	)


# Behind the loading picture: every look of the things is drawn once, or the first step down would stop the game for a moment
var warming := false


func warm() -> void:
	if not await waits_for(ready_):  # a very slow computer: the rest is built while one plays, far from here
		budget = BUDGET
		return
	var w: Node3D = main.walker
	warming = true
	book.warm(true)
	for p: Part in parts:
		p.follow({"seal_open": true, "hall_open": true, "echo_solved": true})
		p.warm(true)
	var views := [
		[place("archivist_door"), 0.0],
		[place("elder_table") + Vector3(0, 0, 3), 0.0],
		[place("marker_0") + Vector3(8, 0, 6), 0.9],
		[place("oasis") + Vector3(0, 0, 13), 0.0],
		[place("court") + Vector3(3, 0, -9), PI],
		[place("stair_top") + Vector3(0, 2, 1), 0.0],
		[place("vestibule"), 0.0],
		[place("vestibule"), PI],
		[place("hall_door") + Vector3(0, 0, 14), 0.0],
		[place("mural_1") + Vector3(4, 0, 0), PI / 2.0],
		[place("plates") + Vector3(0, 0, 9), 0.0],
		[place("plates") + Vector3(0, 0, -6), PI],
		[place("shards") + Vector3(0, 0, 6), 0.0],
		[place("shards") + Vector3(0, 0, -4), PI]
	]
	for p: Part in parts:
		views.append_array(p.views())
	for q: Array in views:
		w.position = q[0]
		w.turn = q[1]
		w.tilt = -0.35
		w.reset_physics_interpolation()
		for i in 4:
			await RenderingServer.frame_post_draw
	book.warm(false)
	for p: Part in parts:
		p.warm(false)
		p.follow(snap)
	warming = false
	budget = BUDGET
	await waits_for(func() -> bool: return audio.done)


func waits_for(good: Callable) -> bool:  # behind the loading picture, but in all no longer than PATIENCE
	var before := waited
	var began := Time.get_ticks_msec()
	while not good.call() and waited < PATIENCE:
		await get_tree().process_frame
		waited = before + Time.get_ticks_msec() - began
	return good.call()


# ---- news
func _told(s: Dictionary) -> void:
	snap = s
	book.follow()
	for p: Part in parts:
		p.follow(s)
	# whoever has left the run stands outside again; who carries the shard may stay
	if not warming and main.space_at(main.walker.position) == VAULT and not s.get("seal_open", false) and not s.mine.rewarded:
		outside()
	journal.fresh()


func _event(e: Dictionary) -> void:
	for p: Part in parts:
		p.event(e)
	if e.what == "clue_shown":
		clue_shown(e)
		return
	if e.what == "reward":  # each hears of it at the end of their own scene, see gift.gd
		return
	var key: String = "NEWS_" + e.what.to_upper()
	if not has(key):
		return
	var line := tr(key)
	if "%s" in line:
		if e.who == main.net.me or not main.net.players.has(e.who):
			return
		line = line % main.net.players[e.who].name
	hud.say(line)


func clue_shown(e: Dictionary) -> void:
	if not e.get("clue") is String or not e.clue in State.quest.clues:  # a host may say what it likes
		return
	if e.who == main.net.me:
		say("NEWS_CLUE_SENT")
	elif main.net.players.has(e.who):
		hud.say(tr("NEWS_CLUE_SHOWN") % [main.net.players[e.who].name, tr("CLUE_" + e.clue.to_upper())])


func _answered(action: String, code: String) -> void:
	for p: Part in parts:
		p.answer(action, code)
	var key := "SAY_" + code.to_upper()
	if has(key):
		say(key)


# ---- each frame
func _process(dt: float) -> void:
	var began := Time.get_ticks_usec()
	if not planned and kit.done:  # the sounds may still be on their way: until then play() is silent
		parts[plans].plan()  # one in each picture
		plans += 1
		planned = plans == parts.size()
	for p: Part in parts:
		if not planned:
			break
		while not p.jobs.is_empty() and Time.get_ticks_usec() - began < budget:
			p.jobs.pop_front().call()
	if not ready_():
		held = maxi(maxi(held, Time.get_ticks_usec() - began), maxi(kit.held, audio.held))
	var w: Node3D = main.walker
	var here: int = main.space_at(w.position)
	var to := 0.0
	for p: Part in parts:
		p.visible = p.space == here
		if p.space == here:
			p.tick(dt)
			to = maxf(to, p.dark)
		elif p.space == was_in:
			p.leave()
	was_in = here
	dark = maxf(to, dark - dt * 2.0)
	w.dim = dark
	if kit.done and main.dune and main.dune.near_ != lamps_of:  # the fires of the village light its things too
		lamps_of = main.dune.near_
		kit.light("desert", {"lamps": main.dune.fires})
	if not spoken_.is_empty():
		breath -= dt
		if breath <= 0.0:
			var line := tr(spoken_.pop_front())
			hud.say(line)
			breath = 1.8 + line.length() * 0.045
	if not hands.is_empty():
		move_hands(dt)
	offered = (
		{"words": hands.words.call(), "text": "", "use": let_go, "long": hands.long} if not hands.is_empty() else look() if may() else {}
	)
	if offered.is_empty() and hud.card.visible and may():  # a page called up in the journal lies on nothing
		offered = {"text": "DO_CLOSE", "use": func() -> void: hud.card.visible = false}
	presses(dt)
	hud.offer(offered, pressing / LONG)
	if ready_() and not warming and not main.walker.held:
		busy = maxi(busy, Time.get_ticks_usec() - began)


func presses(dt: float) -> void:  # E belongs to what one stands at, and stays with it until it is let go
	var w: Node3D = main.walker
	if w.key(KEY_E) == 0.0:
		down = false
	if pressing >= 0.0:
		pressing = pressing + dt if down and offered.get("long", false) else -1.0
		if pressing >= LONG:
			pressing = -1.0
			offered.use.call()
	w.using = down or not offered.is_empty()


func move_hands(dt: float) -> void:
	var w: Node3D = main.walker
	if w.held or w.position.distance_to(hands.at) > hands.reach:
		let_go()
		return
	w.rooted = true  # said anew each frame: the ritual says it too
	hands.move.call(Vector2(w.key(KEY_D) - w.key(KEY_A), w.key(KEY_W) - w.key(KEY_S)), dt)


func may() -> bool:
	return (
		not main.walker.held
		and main.walker.rides == null
		and not main.walker.rooted
		and not main.menu.open
		and not main.menu.typing
		and not (main.hom and main.hom.busy())
	)  # one looks into the void


func look() -> Dictionary:  # what one stands at and looks at, with nothing in between
	var cam: Camera3D = main.walker.cam
	var eye := cam.global_position
	for p: Part in parts:
		if p.space != was_in:
			continue
		var o := p.near(eye, -cam.global_basis.z)
		if o.is_empty():
			continue
		var ray := PhysicsRayQueryParameters3D.create(eye, o.at, main.ROCK)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty() or hit.position.distance_to(o.at) < o.get("thick", 0.4):
			return o
	return {}


func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo:
		return
	if (
		e.physical_keycode == KEY_E
		and not offered.is_empty()
		and (may() or not hands.is_empty() and not main.menu.open and not main.menu.typing)
	):
		down = true
		book.close()
		if offered.get("long", false):
			pressing = 0.0
		else:
			offered.use.call()
		get_viewport().set_input_as_handled()
	elif e.physical_keycode == KEY_B and hands.is_empty() and may():
		if book.open:
			book.close()
		else:
			book.take_up()
		get_viewport().set_input_as_handled()
	elif e.physical_keycode == KEY_J and hands.is_empty() and may():
		journal.open()
		get_viewport().set_input_as_handled()
