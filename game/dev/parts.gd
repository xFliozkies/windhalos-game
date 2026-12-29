extends Node
# What the developer tool can do, group by group (tool.gd). A new command: one call in the function of its group, and a line in SHOWN.
const Gestures := preload("../figure/gestures.gd")
const Others := preload("others.gd")
const LOOKS := ["res://look.json", "res://look_red.json"]
const PARTNER := 99
# what one needs most stands there before anything is written, in this order
const FIRST := ["tp", "give", "hour", "fly", "partner", "fps"]
# the headings of the rest, and the drawing of a command that has none of its own (palette.gd, ICONS)
const GROUPS := {
	"Moving": "pin",
	"Time and wind": "clock",
	"Skills": "shard",
	"Health": "shard",
	"Players": "person",
	"Crafting": "copy",
	"Colors and light": "drop",
	"Sound": "sound",
	"Testing": "curve"
}
const SHOWN := {  # command: title, drawing, other words somebody might write for it
	"tp": ["Go to a place or a player", "pin", "teleport go travel place map position move bring"],
	"fly": ["Fly", "wing", "noclip ghost creative freecam"],
	"fly speed": ["Speed of flying", "wing", "faster"],
	"copy place": ["Copy where I stand", "copy", "position coordinates location"],
	"hide all": ["Hide hands and writing", "eye", "hud clean interface"],
	"picture": ["Take a picture", "camera", "screenshot photo image"],
	"start again": ["Start again", "back", "restart reset reload"],
	"hour": ["Hour of the day", "sun", "time clock night noon morning evening"],
	"hold the sun": ["Stop the sun", "sun", "freeze time pause"],
	"speed": ["Speed of the game", "clock", "slow motion timescale fast"],
	"wind": ["Wind", "wind", "storm grass sway"],
	"give": ["Give a skill or a thing", "shard", "spell word ability unlock store item inventory materials spawn void"],
	"clear": ["Take the skills back", "back", "remove reset"],
	"word": ["Hold a word at once", "spark", "skill spell instant cast"],
	"storm": ["Call the storm", "bolt", "lightning ultimate wrath"],
	"calm": ["End the storm", "stop", "stop weather"],
	"shards": ["God Shards I hold", "shard", "absorb"],
	"fill the shard": ["Fill the God Shard with light", "shard", "refill again"],
	"make": ["Make a thing by hand", "copy", "craft crafting stone axe tool build recipe"],
	"op": ["Let a player use commands", "spark", "permission allow admin operator rights trust"],
	"deop": ["No more commands for a player", "back", "permission forbid admin rights"],
	"kick": ["Send a player out", "stop", "remove throw out"],
	"ban": ["Ban a player", "warn", "block forbid"],
	"unban": ["Let a banned player in again", "back", "pardon allow forgive"],
	"dragon": ["Ven Tur, the dragon", "wing", "beast creature fly ride summon spawn monster"],
	"partner": ["A partner to try things on", "person", "enemy dummy npc player bot friend"],
	"look": ["Colors and light", "drop", "sky fog sun grass tune edit"],
	"save look": ["Save the colors", "save", "write keep"],
	"undo look": ["Undo all changes of the colors", "back", "revert reset"],
	"play": ["Listen to a sound", "sound", "audio hear music"],
	"silence": ["Stop the sound", "stop", "quiet mute"],
	"volume": ["Volume", "sound", "loud quiet mix audio"],
	"fps": ["Show FPS and costs", "curve", "performance frames measure stats numbers"],
	"graphics": ["Graphics quality", "eye", "settings low high"],
	"draw": ["Draw the picture differently", "eye", "wireframe unlit overdraw debug"],
	"show": ["Show or hide parts of the world", "eye", "visible toggle grass shadows"],
	"vsync": ["Wait for the screen (VSync)", "curve", "limit unlock frames"],
	"numbers": ["Copy all numbers", "copy", "measure stats performance"],
	"errors": ["Errors and warnings", "warn", "log console bugs problems"]
}
const PLACES := {  # their photographs: dev/places, made by --devtest DIR --part places
	"start": "The start",
	"shard": "The God Shard",
	"red_plain": "The red plain",
	"pond": "The pond",
	"under": "Under the tree",
	"knob": "The gray rock",
	"cliff": "Foot of the cliff",
	"rim": "On the table mountain",
	"high": "High over the start",
	"red_way": "The way to the red land",
	"red_reveal": "First sight of the crater",
	"red_words": "The carved gate",
	"red_hall": "The red tree",
	"red_village": "The village",
	"red_shelf": "The red crystals",
	"red_behind": "Under the great rock",
	"red_climb": "The way up",
	"red_far": "The island from afar"
}
const DOES := {
	"stands": ["Stands before me", "person"],
	"tak": ["Throws tak at me", "spark"],
	"take": ["Throws take, five at once", "spark"],
	"taki": ["Hides taki in the ground before me", "spark"],
	"taku": ["Holds taku against my blows, and gives them back", "spark"],
	"gar": ["Draws a wall of fire past me", "spark"],
	"ren": ["Shouts, and throws me back", "spark"],
	"walks": ["Walks up to me", "person"],
	"rin rag": ["Calls the storm on me", "bolt"],
	"tak mor": ["Tears the land open", "shard"],
	"rag mulu": ["Answers my blows", "shard"],
	"goes": ["Goes away", "back"]
}
const DRAGON := {
	"flies over": ["Crosses the sky over me, and roars", "wing"],
	"lands": ["Comes down before me", "pin"],
	"knows me": ["Lets me ride, as if I had been near a God Shard", "shard"],
	"goes": ["Flies away", "back"]
}
const HOW := {
	"low": "Fast, for weak graphics chips",
	"medium": "The middle",
	"high": "Everything",
	"normal": "As the game is played",
	"plain": "Only the colors, without any light",
	"light": "Only the light, without colors",
	"overdraw": "What is drawn more than once is brighter"
}
var dev: CanvasLayer
var main: Node3D
var flies := false
var haste := 4.0  # times as fast as running, while flying
var clear := false  # everything but the world is hidden
var hidden := {}
var partner := {}  # {at, speed, turn, does, since}: a made-up second player, to try things on
var changed := {}  # look file: {section: {key: value}}, not saved yet
var times := PackedFloat32Array()  # milliseconds of the last frames
var others: Others  # give, tp, kick, ban: whatever is about players
var speaker := AudioStreamPlayer.new()


func _init(d: CanvasLayer) -> void:
	dev = d
	main = d.main


func _ready() -> void:
	process_priority = -10
	add_child(speaker)
	speaker.bus = "Sounds" if AudioServer.get_bus_index("Sounds") >= 0 else "Master"
	main.words.struck.connect(_struck)
	others = Others.new(self)
	_go()
	_sky()
	_words()
	_life()
	_crafts()
	_look()
	_sound()
	_measure()
	dev.group("Testing", "errors", "what went wrong since the start, the newest first", Callable(), errors, true)
	dev.act("Testing", "clear errors", "forgets them", _forget, true)
	dev.act(
		"Testing",
		"copy errors",
		"all of them, for an agent",
		func() -> void:
			DisplayServer.clipboard_set("\n".join(dev.ear.list().map(func(e: Array) -> String: return "%dx %s" % [e[1], e[0]]))),
		true
	)


# ---- Go: places, flying, pictures
func _go() -> void:
	dev.words("Moving", "tp", "photographs of all places. Also:  tp NAME,  tp NAME me,  tp NAME pond", others.tp, others.ways)
	dev.toggle("Moving", "fly", "Space goes up, Shift is faster", func() -> bool: return flies, fly)
	dev.number("Moving", "fly speed", "compared with running", 0.2, 60.0, func() -> float: return haste, func(v: float) -> void: haste = v)
	dev.pick("Moving", "dragon", "he flies over, or lands", DRAGON.keys(), dragon)
	dev.act("Moving", "copy place", "for a report, or to come back with go", copy_place, true)
	dev.toggle("Moving", "hide all", "only the world stays", func() -> bool: return clear, hide_all, true)
	dev.act("Moving", "picture", "without hands and writing, into Pictures/Windhalos", picture, true)
	dev.act("Moving", "start again", "a new day, the God Shard is full of light", func() -> void: main.play())


func dragon(does: String) -> String:
	match does:
		"flies over":
			return main.dragon.visits.over()
		"lands":
			return main.dragon.visits.lands()
		"knows me":
			main.dragon.scent.much = 1.0
			return "I smell of a God Shard. He finds it when I stand before him"
		"goes":
			return main.dragon.visits.goes()
	return "The dragon: %s" % ", ".join(DRAGON.keys())


func sight(where: String) -> Array:  # a place by its name, or x:z:height:turn:tilt -> the same as numbers, or nothing
	where = where.replace(" ", "_")
	if where == "shard":
		var h: Vector3 = main.storm.heart
		return [h.x, h.z + 14.0, 1.7, 0.0, 0.0]
	if main.VIEWS.has(where) or where.count(":") == 4:
		return main.view(where)
	return []


func go(where: String) -> String:
	var v := sight(where)
	if v.is_empty():
		return "No place: %s" % where
	var w: CharacterBody3D = main.walker
	var high: float = v[2] - 1.7
	if high > 5.0 and not flies:
		fly(true)
	w.velocity = Vector3.ZERO
	w.position = Vector3(v[0], main.ground_at(v[0], v[1]) + 0.05 + (high if high > 5.0 else 0.0), v[1])
	w.step_y = w.position.y
	w.turn = deg_to_rad(v[3])
	w.tilt = deg_to_rad(v[4])
	w.reset_physics_interpolation()
	return "tp " + where


func fly(on: bool) -> void:
	flies = on
	main.walker.set_physics_process(not on)
	main.walker.velocity = Vector3.ZERO


func _physics_process(dt: float) -> void:
	var w: CharacterBody3D = main.walker
	if not flies or w == null:
		return
	var b := Basis.from_euler(Vector3(w.tilt, w.turn, 0))
	var way: Vector3 = (
		b * Vector3(w.key(KEY_D) - w.key(KEY_A), 0, w.key(KEY_S) - w.key(KEY_W)) + Vector3.UP * (w.key(KEY_SPACE) - w.key(KEY_CTRL))
	)
	var there: Vector3 = main.through(w.position)
	if there != w.position:
		w.position = there
		w.reset_physics_interpolation()
	w.position += way.limit_length(1.0) * w.RUN * haste * (4.0 if w.key(KEY_SHIFT) > 0.0 else 1.0) * dt / maxf(Engine.time_scale, 0.01)


func here() -> String:
	var w: CharacterBody3D = main.walker
	var by: Vector3 = main.IN if main.within(w.position) else Vector3.ZERO
	var high: float = w.position.y - main.ground_at(w.position.x, w.position.z) + 1.7
	return (
		"%.1f:%.1f:%.1f:%.0f:%.0f" % [w.position.x, w.position.z, maxf(high, 1.7), rad_to_deg(wrapf(w.turn, -PI, PI)), rad_to_deg(w.tilt)]
		+ (" (on the island, x %.0f z %.0f from its middle)" % [w.position.x - by.x, w.position.z - by.z] if by != Vector3.ZERO else "")
	)


func copy_place() -> String:
	var p := here().get_slice(" ", 0)
	DisplayServer.clipboard_set(p)
	return "Copied: " + p


func hide_all(on: bool) -> void:
	clear = on
	for n: Node in [main.menu, main.panel, main.me, main.words.wheel, main.ritual.hint, main.walker.note, main.walker.rate]:
		if on:
			hidden[n] = n.visible
			n.visible = false
		elif hidden.has(n):
			n.visible = hidden[n]


func picture() -> String:
	var was := clear
	if not was:
		hide_all(true)
	dev.visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var folder := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join("Windhalos")
	DirAccess.make_dir_recursive_absolute(folder)
	var file := folder.path_join("%s.png" % Time.get_datetime_string_from_system().replace(":", "-"))
	var image := get_viewport().get_texture().get_image()
	WorkerThreadPool.add_task(func() -> void: image.save_png(file))
	dev.visible = true
	if not was:
		hide_all(false)
	dev.say(file)
	return file


# ---- Sky: hour, speed, wind
func _sky() -> void:
	dev.number("Time and wind", "hour", "the sun moves while I drag", 0.0, 24.0, func() -> float: return main.day.hour(), hour)
	dev.toggle(
		"Time and wind",
		"hold the sun",
		"it stays where it is now",
		func() -> bool: return main.day.fixed >= 0.0,
		func(on: bool) -> void: main.day.fixed = main.day.angle if on else -1.0
	)
	dev.number(
		"Time and wind",
		"speed",
		"slow to look at an effect, fast to wait less",
		0.05,
		4.0,
		func() -> float: return Engine.time_scale,
		func(v: float) -> void: Engine.time_scale = v
	)
	dev.number(
		"Time and wind",
		"wind",
		"how hard it blows",
		0.0,
		3.0,
		func() -> float: return main.look.wind.strength,
		func(v: float) -> void: main.look.wind.strength = v
	)


func hour(h: float) -> void:
	var a := fposmod((h - 6.0) * 15.0, 360.0)
	if main.day.fixed >= 0.0:
		main.day.fixed = a
		return
	var by: float = main.day.day.minutes_of_light * 60.0
	var night: float = main.day.day.minutes_of_night * 60.0
	var to := a / 180.0 * by if a < 180.0 else by + (a - 180.0) / 180.0 * night
	main.day.ahead = to - main.time - main.day.day.start / 180.0 * by


# ---- Words: shards, skills without seals, somebody to try them on
func _words() -> void:
	dev.number(
		"Skills",
		"shards",
		"as if I had absorbed them",
		0,
		12,
		func() -> float: return main.ritual.holds,
		func(v: float) -> void: main.ritual.holds = int(v)
	)
	dev.words("Skills", "give", "to me or another player:  give NAME tak mor", others.give, others.gifts)
	dev.words("Skills", "clear", "only what was won stays", others.clear, others.cleared)
	dev.pick("Skills", "word", "without the hand seals", main.words.LIST.keys(), word)
	dev.act("Skills", "storm", "rin rag stands in the sky, I aim the lightning", storm)
	dev.act("Skills", "calm", "and hands of stone are hands again", func() -> void: main.words.forget())
	dev.act("Skills", "fill the shard", "so that I can absorb it again", func() -> void: main.ritual.again())
	dev.pick(
		"Skills",
		"partner",
		"a made-up second player before me",
		["stands", "tak", "take", "taki", "taku", "gar", "ren", "rin rag", "tak mor", "rag mulu", "walks", "goes"],
		act_partner
	)


func _life() -> void:
	dev.number("Health", "health", "of 100, at 0 my shard shatters", 0, 100, func() -> float: return main.life.health, main.life.becomes)
	dev.number("Health", "hurt", "as a blow of so much", 0, 100, func() -> float: return 0.0, func(v: float) -> void: main.life.hurts(v))
	dev.number(
		"Health",
		"danger",
		"how fast my shard beats, -1: by itself",
		-1,
		1,
		func() -> float: return main.life.says_danger,
		func(v: float) -> void: main.life.says_danger = v
	)
	dev.number(
		"Health",
		"partner health",
		"of the made-up second player",
		0,
		100,
		func() -> float: return partner.life if partner else 0.0,
		func(v: float) -> String:
			if partner.is_empty():
				return "No partner here:  partner stands"
			partner.life = v
			partner.rest = 0.0
			return "Partner: %d" % v
	)
	dev.toggle("Health", "unhurt", "nothing hurts me", func() -> bool: return main.life.safe, func(on: bool) -> void: main.life.safe = on)
	dev.toggle(
		"Health",
		"fights",
		"players can hurt each other",
		func() -> bool: return main.net.fights,
		func(on: bool) -> void: main.net.fights = on
	)


func _crafts() -> void:
	dev.pick("Crafting", "make", "with everything it needs, here on the ground", spoken(main.craft.book), make)
	dev.words("Players", "op", "until they leave: give, clear, tp, kick, ban, unban, hour, fights", others.op, others.guests_to.bind("op"))
	dev.words("Players", "deop", "takes it back", others.deop, others.guests_to.bind("deop"))
	dev.words("Players", "kick", "they can come back. A reason may follow the name", others.kick, others.guests_to.bind("kick"))
	dev.words("Players", "ban", "they cannot come back into my worlds", others.ban, others.guests_to.bind("ban"))
	dev.words("Players", "unban", "with an invite they can come in again", others.unban, others.banned_ones)


func spoken(names: Dictionary) -> Array:  # as one says it, without the marks of the files
	return names.keys().map(func(n: String) -> String: return n.trim_suffix("_a").replace("_", " "))


func name_of(names: Dictionary, said_: String) -> String:
	for n: String in names:
		if n.trim_suffix("_a").replace("_", " ") == said_:
			return n
	return ""


func make(said_: String) -> String:
	var n := name_of(main.craft.book, said_)
	if n == "":
		return "Nobody knows how to make this: " + said_
	if main.craft.on():
		return "The hands are at work already"
	if main.net.state != "alone":
		return "Only when I play alone"
	var why: String = main.craft.give(n)
	return "Hold the left mouse button" if why == "" else why


func skills() -> Array:  # those that must be won
	return main.words.LIST.keys().filter(func(n: String) -> bool: return main.words.LIST[n][1] > 0)


func take_back() -> String:
	var w: Node3D = main.words
	w.given.clear()
	if not w.known_to_them(w.chosen):
		w.forget()
		w.away()
		w.gather = 0.0
		w.charge = 0.0
	return "Only what they have won themselves"


func word(n: String) -> String:
	var w: Node3D = main.words
	if not w.LIST.has(n):
		return "No word: " + n
	w.given[n] = true
	if w.wake.heavy():
		w.forget()
	w.away()
	w.gather = 0.0
	w.charge = 0.0
	w.chosen = n
	w.turned = 99.0
	w.known = true
	if w.LIGHT.has(n):
		w.made = n
		w.gather = Gestures.SEALED
	elif n == "rin rag":
		w.wake.y = Gestures.SEALS
	else:
		for g in w.graves:
			if g.title == n:
				g.forget()
				g.y = Gestures.SEALS
	if n == "mul":
		main.ritual.t = Gestures.SEALS
	return n


func storm() -> void:
	var w: CharacterBody3D = main.walker
	var k: Node3D = main.words.wake
	k.forget()
	main.words.given[k.NAME] = true
	main.words.away()
	main.words.gather = 0.0
	main.words.chosen = k.NAME
	main.words.turned = 99.0
	var to := Vector3(-sin(w.turn), 0, -cos(w.turn))
	var v := [k.BEGIN, w.position, atan2(to.x, to.z), randi() & 0x7fffffff, main.time]
	k.begin(0, v[1], to, v[3], v[4] - Gestures.DONE - 0.05)
	k.y = Gestures.WIELDS


func act_partner(does: String) -> String:
	if does == "goes":
		partner.clear()
		main.friends.drop(PARTNER)
		main.net.players.erase(PARTNER)
		return "gone"
	if partner.is_empty():
		var w: CharacterBody3D = main.walker
		var to := Vector3(-sin(w.turn), 0, -cos(w.turn))
		var at := w.position + to * 7.0
		at.y = main.ground_at(at.x, at.z)
		main.net.players[PARTNER] = {"name": "Partner", "ping": 0}
		partner = {"at": at, "speed": Vector3.ZERO, "turn": w.turn + PI, "life": 100.0, "rest": 99.0, "home": at}
	if not (
		does
		in [
			"stands",
			"tak",
			"take",
			"taki",
			"taku",
			"gar",
			"ren",
			"rin rag",
			"tak mor",
			"rag mulu",
			"axe",
			"stone_axe",
			"cord_coil",
			"pull",
			"pick",
			"walks"
		]
	):
		return "The partner can: stands, tak, take, taki, taku, gar, ren, rin rag, tak mor, rag mulu, axe, stone_axe, cord_coil, pull, pick, walks, goes"
	for g: Node3D in main.hom.goods.loose.duplicate():
		if g.under == PARTNER and does != partner.get("does", ""):
			main.hom.goods.drop(g)
	partner.does = does
	partner.since = 0.0
	partner.did = false
	return "partner " + does


func _struck(foot: Vector3, reaches: float, least: float, most: float, up: float, by: int, only: int, harm: float) -> void:  # a word of anybody: the partner feels it as a player would
	if partner.is_empty() or only >= 0 and only != PARTNER:
		return
	var off: Vector3 = partner.at - foot
	off.y += clampf(-off.y, 0.0, 1.6)  # the nearest part of the body, as in words.gd
	var near := 1.0 - off.length() / reaches
	var caught: bool = near > 0.0 and only < 0 and main.words.guard.catches(PARTNER, foot, by, most)
	if caught or near > 0.0 and only < 0 and main.words.ward.catches(PARTNER, foot, by):
		dev.say("A word has caught it")
	elif near > 0.0:
		off.y = 0.0
		partner.speed = (
			(off.normalized() if off.length() > 0.2 else Vector3.RIGHT) * lerpf(least, most, near) + Vector3.UP * up * (0.55 + 0.45 * near)
		)
		_partner_hurt(main.life.by_distance(harm, near), by)
		dev.say("The partner is hit, %.1f m from the middle, health %d" % [off.length(), ceili(partner.life)])


func takes(harm: float, push: Vector3, by: int, hangs := 0.0) -> float:  # a skill of the desert has struck it (skills/skills.gd). -> health it cost
	if partner.is_empty():
		return 0.0
	var before: float = partner.life
	_partner_hurt(harm, by)
	if push != Vector3.ZERO and partner.life > 0.0:
		partner.speed = push
		partner.hangs = hangs  # a whirlwind holds it up there so long
	dev.say("The partner is hit, health %d" % ceili(partner.life))
	return before - partner.life


func _partner_hurt(much: float, by: int) -> void:
	if partner.life > 0.0 and by != PARTNER and main.net.fights or by == PARTNER:
		partner.life = maxf(partner.life - much, 0.0)
		partner.rest = 0.0


func _partner(dt: float) -> void:
	var p := partner
	p.since += dt
	p.rest += dt
	if p.life <= 0.0:  # their shard shatters, and they wake up where they first stood
		if p.rest > main.life.WAKES:
			p.life = 100.0
			p.at = p.home
			p.speed = Vector3.ZERO
			p.does = "stands"
		else:
			main.friends.moved(PARTNER, Time.get_ticks_msec(), p.at, p.turn, 0.0, 0, Vector3(0, 0, 1), 0.0, 0)
			return
	if main.words.fire.burns_now(PARTNER):
		_partner_hurt(main.life.BURNS * dt, main.words.fire.alight[PARTNER].by)
	elif p.rest > main.life.RESTS:
		p.life = minf(p.life + main.life.HEALS * dt, 100.0)
	var under: float = main.craft._floor(p.at.x, p.at.z, p.at.y)
	if p.get("hangs", 0.0) > 0.0 and p.speed.y <= 0.0 and p.at.y > under:
		p.hangs -= dt
		p.speed = Vector3.DOWN * 0.01
	elif p.speed != Vector3.ZERO:
		p.speed.y -= 13.0 * dt
		p.at += p.speed * dt
		under = main.craft._floor(p.at.x, p.at.z, p.at.y)
		if p.at.y <= under and p.speed.y < 0.0:
			p.speed = p.speed.move_toward(Vector3.ZERO, 34.0 * dt) * Vector3(1, 0, 1)
	p.at.y = maxf(p.at.y, under)
	var x: float = p.since
	var now := 0.0
	var to := Vector3(sin(p.turn), 0, cos(p.turn)) * -1.0
	if p.does == "tak":
		if x < Gestures.SEALED:
			now = Gestures.GATHERS + maxf(x, 0.01)
		elif x < 2.4:
			now = clampf((x - Gestures.SEALED) / 2.0, 0.02, 0.7)
		elif x < 2.86:
			now = 1.0 + x - 2.4
			if not p.did:
				p.did = true
				var goal: Vector3 = p.at + to * 8.5  # beside whoever stands seven metres before them
				goal.y = main.ground_at(goal.x, goal.z)
				var from: Vector3 = p.at + Vector3.UP * 1.46
				var chest: Vector3 = main.walker.position + Vector3.UP * 1.1
				var away := maxf(((chest - from) * Vector3(1, 0, 1)).length(), 1.0)
				var end := from + (to + Vector3.UP * (chest.y - from.y) / away) * minf(away + 1.0, 24.0)
				var hit: Array = main.words.meets(from, end, main.walker.position)
				main.net.thrown.emit(PARTNER, hit[0] if hit else goal, hit[1] if hit else Vector3.UP, 0.7)
		elif x < 5.0:  # the word stays in the hands, as with a player
			now = Gestures.READY
	elif p.does == "walks":
		var off: Vector3 = (main.walker.position - p.at) * Vector3(1, 0, 1)
		p.turn = atan2(-off.x, -off.z)
		if off.length() > 2.2 and p.speed == Vector3.ZERO:
			p.at += off.normalized() * 3.2 * dt
			p.at.y = main.ground_at(p.at.x, p.at.z)
	elif p.does == "taku":  # up for 3.4 seconds, then what was caught comes back; again and again
		var g: Node3D = main.words.guard
		var y := fposmod(x - 1.0, 6.0) if x > 1.0 else 0.0
		if x < Gestures.SEALED:
			now = Gestures.KEEPS + maxf(x, 0.01)
		elif x < 1.0:
			now = Gestures.READY
		elif y < 3.4:
			p.did = false
			var s: RefCounted = g.all.get(PARTNER)
			var hit: float = main.time - s.hit if s else 9.0
			now = Gestures.KEEPS + (2.0 + maxf(hit, 0.01) if hit < 0.38 else 1.0 + clampf(y, 0.01, 0.99))
			if s and s.load > g.LIMIT + 0.01:
				p.since = 1.0 + 4.2
				p.broke = 0.0
				main.net.waked.emit(PARTNER, [g.BREAKS])
		elif p.get("broke", -1.0) >= 0.0:
			p.broke += dt
			now = Gestures.KEEPS + 3.5 + minf(p.broke, 0.8)
			if p.broke > 0.6:
				p.broke = -1.0
		elif y < 4.0:
			now = Gestures.KEEPS + 2.5 + maxf(y - 3.4, 0.01)
			if not p.did:
				p.did = true
				var goals := PackedVector3Array()
				var normals := PackedVector3Array()
				var s: RefCounted = g.all.get(PARTNER)
				for i in mini(s.hits, g.MANY) if s else 0:
					var from: Vector3 = p.at + Vector3.UP * 1.3
					var chest: Vector3 = main.walker.position + Vector3.UP * 1.1
					var hit: Array = main.words.meets(from, from + (chest - from) * 1.2, main.walker.position)
					goals.append(hit[0] if hit else chest)
					normals.append(hit[1] if hit else Vector3.UP)
				main.net.waked.emit(PARTNER, [g.RETURNS, goals, normals, 0.8])
		else:
			now = Gestures.READY
	elif p.does == "gar":
		if x < Gestures.SEALED:
			now = Gestures.FIRES + maxf(x, 0.01)
		elif x < 2.4:
			now = Gestures.FIRES + 1.0 + clampf((x - Gestures.SEALED) / 2.0, 0.02, 0.7)
		elif x < 3.0:
			now = Gestures.FIRES + 2.5 + x - 2.4
			if not p.did:
				p.did = true
				var q: Vector3 = p.at + to * 1.6 + to.cross(Vector3.UP) * 1.2  # past whoever stands before them, in a bend
				var way := PackedVector3Array()
				for i in 17:
					way.append(Vector3(q.x, main.ground_at(q.x, q.z), q.z))
					q += to.rotated(Vector3.UP, 0.35 - i * 0.09)
				main.net.waked.emit(PARTNER, [15, way[0], p.turn, 16.0, main.time])
				main.net.waked.emit(PARTNER, [16, 1, way.slice(1), 16.0])
	elif p.does == "ren":
		if x < Gestures.SEALED:
			now = Gestures.VOICES + maxf(x, 0.01)
		elif x < 2.8:
			now = Gestures.VOICES + 1.0 + clampf((x - Gestures.SEALED) / 2.2, 0.02, 0.99)
		elif x < 2.8 + Gestures.SPOKEN:
			now = Gestures.VOICES + 2.5 + x - 2.8
			if not p.did:
				p.did = true
				main.net.waked.emit(PARTNER, [18, p.at, p.turn, 12.0, main.time])
		elif x < 6.4:
			now = Gestures.READY
	elif p.does == "taki":
		if x < Gestures.SEALED:
			now = Gestures.LATER + maxf(x, 0.01)
		elif x < 2.4:
			now = Gestures.LATER + 1.0 + clampf((x - Gestures.SEALED) / 2.0, 0.02, 0.7)
		elif x < 3.0:
			now = Gestures.LATER + 2.5 + x - 2.4
			if not p.did:
				p.did = true
				var goal: Vector3 = p.at.lerp(main.walker.position, 0.5)
				goal.y = main.ground_at(goal.x, goal.z)
				p.next = p.get("next", 0) + 1
				main.net.waked.emit(PARTNER, [10, p.next, goal, main.words._even(goal, Vector3.UP), p.turn, main.time])
	elif p.does == "take":
		if x < Gestures.SEALED:
			now = Gestures.MANY + maxf(x, 0.01)
		elif x < 2.4:
			now = Gestures.MANY + 1.0 + clampf((x - Gestures.SEALED) / 2.0, 0.02, 0.7)
		elif x < 3.0:
			now = Gestures.MANY + 2.5 + x - 2.4
			if not p.did:
				p.did = true
				var goals := PackedVector3Array()
				var normals := PackedVector3Array()
				var from: Vector3 = p.at + Vector3.UP * 1.46
				var away := maxf(((main.walker.position - p.at) * Vector3(1, 0, 1)).length(), 1.0)
				for i in 5:
					var way := to + to.cross(Vector3.UP) * (i - 2) * 0.135
					var goal: Vector3 = p.at + way * (away + 1.5)
					goal.y = main.ground_at(goal.x, goal.z)
					var slope: float = (main.walker.position.y + 1.1 - from.y) / away
					var hit: Array = main.words.meets(from, from + (way + Vector3.UP * slope) * (away + 1.0), main.walker.position)
					goals.append(hit[0] if hit else goal)
					normals.append(hit[1] if hit else Vector3.UP)
				main.net.waked.emit(PARTNER, [9, goals, normals, 0.7])
	elif p.does == "rin rag":
		var k: Node3D = main.words.wake
		if x < Gestures.SEALS:
			now = Gestures.CALLS + maxf(x, 0.01)
		elif x < Gestures.SEALS + 1.0:
			now = Gestures.CALLS + Gestures.SPEAKS + x - Gestures.SEALS
		else:
			if not p.did:
				p.did = true
				k.forget()
				main.net.waked.emit(PARTNER, [k.BEGIN, p.at, atan2(to.x, to.z), 5, main.time])
				p.next = 0
			var s: float = k.since()
			if k.caller == PARTNER and s >= 0.0:
				if s < Gestures.DONE:
					now = Gestures.CALLS + Gestures.RISES + s
				elif s < k.LAST + 0.4:
					var at: float = 6.0 + p.next * 2.0  # every two seconds a bolt at the feet of the player
					var till := at - s
					now = (
						Gestures.CALLS
						+ (Gestures.FALLS + k.LEAD - till if till < k.LEAD else Gestures.WIELDS + clampf(2.0 - till, 0.0, 0.99))
					)
					if till < k.LEAD and not k.strikes.has(p.next) and p.next < 5:
						main.net.waked.emit(PARTNER, [k.STRIKE, p.next, main.walker.position, at])
					if till < -0.2:
						p.next += 1
	elif p.does == "tak mor":
		var g: Node3D = main.words.graves[0]
		if x < Gestures.SEALS:
			now = g.base + maxf(x, 0.01)
		elif x < Gestures.SEALS + 1.0:
			now = g.base + Gestures.SPEAKS + x - Gestures.SEALS
		else:
			if not p.did:
				p.did = true
				p.next = 0
				main.words.forget()
				main.net.waked.emit(PARTNER, [g.BEGIN, p.at, p.turn, 5, main.time])
			var s: float = g.since()
			if g.caller == PARTNER and s >= 0.0:
				now = g.base + Gestures.RISES + s if s < g.DONE else 0.0
				if s > g.LOCKS and p.next == 0:
					p.next = 1
					main.net.waked.emit(PARTNER, [g.TEAR, p.turn])
	elif p.does == "rag mulu":
		var g: Node3D = main.words.ward
		if x < Gestures.SEALS:
			now = g.base + maxf(x, 0.01)
		elif x < Gestures.SEALS + 1.0:
			now = g.base + Gestures.SPEAKS + x - Gestures.SEALS
		else:
			if not p.did:
				p.did = true
				main.net.waked.emit(PARTNER, [g.BEGIN, main.time])
			var s := x - Gestures.SEALS - 1.0
			now = g.base + Gestures.RISES + s if s < g.DONE else 0.0
	var tool := Vector3.ZERO
	if p.does == "axe":  # it swings; if something is before them, they cut it. Now and then they rest
		var b: Dictionary = main.craft.held.book
		var s := x
		if x > b.rests:
			var ends: float = b.hits + (b.ends - b.bites if p.get("cuts", false) else b.calm - b.hits)
			s = b.rests + fposmod(x - b.rests, 3.4)
			if s > ends:  # the left hand lets go again
				s = maxf(b.ready - (s - ends) * main.craft.held.LETS, b.rests)
			elif s > b.hits and p.get("cuts", false):
				s = s - b.hits + b.bites
		if x > b.ready and p.get("keeps", false):  # the button stays down: one blow after the other
			var falls: float = b.hits - b.ready
			var u := fposmod(x - b.ready, falls + b.ends - b.bites)
			s = b.ready + u if u < falls else b.bites + u - falls
		tool = Vector3(1, s, p.get("tilt", 0.0))
	if p.does in main.craft.held.WORKS:  # their hands make something, again and again
		tool = _partner_works(p.does, x)
	main.words.later.steps(PARTNER, p.at)
	main.words.fire.steps(PARTNER, p.at)
	for q: RefCounted in main.words.voice.all:
		main.words.voice.reaches(q, main.time - q.born - main.words.voice.GASP, PARTNER, p.at)
	main.friends.moved(
		PARTNER, Time.get_ticks_msec(), p.at, p.turn, 0.0, 0 if p.at.y - under < 0.1 else 4, Vector3(0, 0, 1), now, ceili(p.life), tool
	)


func _partner_works(what: String, x: float) -> Vector3:
	var h: Node3D = main.craft.held
	var i: int = h.WORKS.find(what) + 1
	var deep: float = {"pull": 0.0, "pick": 0.92}.get(what, h.DEEP)
	var down := smoothstep(0.0, 0.8, x) * deep
	if x < 0.8:
		return Vector3(h.WORK, 0.0, down)
	if main.craft.book.has(what) and not main.hom.goods.loose.any(func(g: Node3D) -> bool: return g.under == PARTNER):
		_partner_takes(what)
	var book: Dictionary = main.craft.book.get(what, main.craft.pull.book if what == "pull" else main.craft.pick.book)
	var fast: float = main.craft.PACE if main.craft.book.has(what) else 1.0  # as fast as somebody who plays it
	return Vector3(h.WORK + i, fposmod((x - 0.8) * fast, (book.moments - 1) / float(book.rate)), down)


func _partner_takes(what: String) -> void:  # everything for it lies before them
	for g: Node3D in main.hom.goods.loose.duplicate():
		if g.under == PARTNER:
			main.hom.goods.drop(g)
	var kinds: Array = main.craft.book[what].parts
	var at: Transform3D = main.craft.ground(partner.at, partner.turn)[0]
	for i in kinds.size():
		if main.craft._own(what, i) >= 0:
			var g: Node3D = main.hom.goods.put(kinds[i], at * Transform3D(Basis(Vector3.UP, i), Vector3(i * 0.16 - 0.3, 0.08, -0.7)), true)
			g.freeze = true
			g.lend(true)
			g.under = PARTNER


# ---- Look: the values of look.json, live
func _look() -> void:
	dev.act("Colors and light", "save look", "into look.json and look_red.json", save_look)
	dev.act("Colors and light", "undo look", "as they were last saved", undo_look)
	dev.group("Colors and light", "look", "of the land around me, changed while I look at it", set_look, looks)


func set_look(t: String) -> String:
	var w := t.split(" ", false)
	if w.size() != 4 or not w[0] in ["highland", "red"]:
		return "No such line. As an example: look red air distance 900"
	var l: Dictionary = main.look if w[0] == "highland" else main.look_red
	if not l.has(w[1]) or not l[w[1]].has(w[2]):
		return "No value: %s %s" % [w[1], w[2]]
	var v: Variant = w[3] if l[w[1]][w[2]] is String else w[3].to_float()
	if v is String and not Color.html_is_valid(v):
		return "No color: " + v
	put_look(0 if w[0] == "highland" else 1, w[1], w[2], v)
	return t


func put_look(land_: int, part: String, key: String, v: Variant) -> void:
	var l: Dictionary = [main.look, main.look_red][land_]
	l[part][key] = v
	changed.get_or_add(LOOKS[land_], {}).get_or_add(part, {})[key] = v
	_apply(main.look, main.look_red)


func _apply(l: Dictionary, r: Dictionary) -> void:  # it makes a new day: the hour stays
	var d: RefCounted = main.day
	main.apply(l, r)
	main.day.ahead = d.ahead
	main.day.fixed = d.fixed
	main.day.gloom = d.gloom
	main.day.tell(main.time)


func undo_look() -> void:
	changed.clear()
	_apply(main.read(LOOKS[0]), main.read(LOOKS[1]))


func save_look() -> String:  # only the changed values, so that the rest of the file stays as somebody has written it
	var done := 0
	for file: String in changed:
		var s := FileAccess.get_file_as_string(file)
		for part: String in changed[file]:
			for key: String in changed[file][part]:
				var v: Variant = changed[file][part][key]
				var re := RegEx.create_from_string('(\\n "%s": \\{[^}]*?"%s": )("[^"]*"|[-0-9.e]+)' % [part, key])
				var hit := re.search(s)
				if hit:
					s = s.substr(0, hit.get_start(2)) + ('"%s"' % v if v is String else String.num(v, 4)) + s.substr(hit.get_end(2))
					done += 1
				else:
					return "Not found in %s: %s %s. Nothing of this file is saved" % [file, part, key]
		var f := FileAccess.open(file, FileAccess.WRITE)
		if f == null:
			return "Cannot write " + file
		f.store_string(s)
	changed.clear()
	return "%d values saved" % done


func looks() -> Array:  # every value of the land one stands in
	var red: bool = main.share > 0.5
	var l: Dictionary = main.look_red if red else main.look
	var before := "look %s " % ("red" if red else "highland")
	var out := []
	if changed:
		out += [dev.item("save look"), dev.item("undo look")]
	for part: String in l:
		if not l[part] is Dictionary:
			continue
		for key: String in l[part]:
			var v: Variant = l[part][key]
			var title := "%s, %s" % [part.replace("_", " ").capitalize(), key.replace("_", " ")]
			var i := {"line": before + part + " " + key, "plain": true, "title": title, "help": "", "icon": "drop", "does": "dial"}
			# asked by name each time: undo reads the files again
			var get_ := func() -> Variant: return (main.look_red if red else main.look)[part][key]
			var set_ := func(x: Variant) -> void: put_look(int(red), part, key, "#" + x.to_html(false) if x is Color else x)
			if v is String and Color.html_is_valid(v):
				i.color = func() -> Color: return Color(get_.call())
				i.dial = {
					"title": title,
					"color": true,
					"get": i.color,
					"set": set_,
					"says": func(x: Color) -> String: return "#" + x.to_html(false)
				}
			elif v is float or v is int:
				i.icon = "curve"
				i.value = func() -> String: return String.num(get_.call(), 4).trim_suffix(".0")
				var top := maxf(absf(v) * 3.0, 1.0)
				i.dial = {
					"title": title,
					"low": -top if v < 0.0 else 0.0,
					"high": top,
					"get": get_,
					"set": set_,
					"says": func(x: float) -> String: return String.num(x, 0 if top > 50.0 else 3).trim_suffix(".0")
				}
			else:
				continue
			out.append(i)
	return out


# ---- Sound: every file by itself, and how loud the parts of the mix are
func _sound() -> void:
	dev.pick("Sound", "play", "any sound of the game by itself", _files("res://sound"), play_sound, true)
	dev.act("Sound", "silence", "the one I listen to", func() -> void: speaker.stop(), true)
	dev.group("Sound", "volume", "how loud each part of the mix is", Callable(), Callable(), true)
	for i in AudioServer.bus_count:
		dev.number(
			"Sound",
			"volume " + AudioServer.get_bus_name(i).to_lower(),
			"",
			-60.0,
			12.0,
			func() -> float: return AudioServer.get_bus_volume_db(i),
			func(v: float) -> void: AudioServer.set_bus_volume_db(i, v),
			true
		)


func _files(from: String, under := "") -> Array:
	var out := []
	for d in DirAccess.get_directories_at(from.path_join(under)):
		out += _files(from, under.path_join(d))
	for f in DirAccess.get_files_at(from.path_join(under)):
		if f.get_extension() in ["wav", "ogg", "mp3"]:
			out.append(under.path_join(f))
	return out


func play_sound(n: String) -> String:
	var file := "res://sound".path_join(n)
	if not FileAccess.file_exists(file):
		return "No sound: " + n
	match n.get_extension():
		"wav":
			speaker.stream = AudioStreamWAV.load_from_file(file)
		"ogg":
			speaker.stream = AudioStreamOggVorbis.load_from_file(file)
		"mp3":
			speaker.stream = AudioStreamMP3.load_from_file(file)
	speaker.play()
	return "%s   %.2f s" % [n, speaker.stream.get_length()]


# ---- Measure: what a frame costs, and what each part of the world costs: switch it off
func _measure() -> void:
	dev.pick("Testing", "graphics", "until the next start", ["low", "medium", "high"], func(l: String) -> String: return _quality(l), true)
	dev.toggle(
		"Testing",
		"fps",
		"in the corner, while I play on",
		func() -> bool: return dev.corner.costs,
		func(on: bool) -> void: dev.corner.measure(on),
		true
	)
	dev.group("Testing", "show", "to see what each of them costs", Callable(), Callable(), true)
	dev.pick("Testing", "draw", "to find what costs or looks wrong", ["normal", "plain", "light", "overdraw"], _draw_as, true)
	for q: Array in [
		["meadow", "the grass"],
		["things", "trees, bushes, stones"],
		["village", "the ruins"],
		["flora", "plants of the red land"],
		["storm", "bolts and rain of the red land"],
		["friends", "other players"]
	]:
		dev.toggle(
			"Testing",
			"show " + q[0],
			q[1],
			func() -> bool: return main.get(q[0]) != null and main.get(q[0]).visible,
			func(on: bool) -> void: main.get(q[0]).visible = on,
			true
		)
	dev.toggle(
		"Testing",
		"show shadows",
		"of the sun and the moon",
		func() -> bool: return main.sun.shadow_enabled,
		func(on: bool) -> void: main.sun.shadow_enabled = on,
		true
	)
	dev.toggle(
		"Testing",
		"vsync",
		"off: as fast as it can",
		func() -> bool: return DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED,
		func(on: bool) -> void: DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if on else DisplayServer.VSYNC_DISABLED),
		true
	)
	dev.act("Testing", "numbers", "into the clipboard, for a report", numbers, true)


func _quality(l: String) -> String:
	if not l in ["low", "medium", "high"]:
		return "low, medium or high"
	main.quality(l)
	return l


func _draw_as(n: String) -> String:
	var all := {
		"normal": Viewport.DEBUG_DRAW_DISABLED,
		"plain": Viewport.DEBUG_DRAW_UNSHADED,
		"light": Viewport.DEBUG_DRAW_LIGHTING,
		"overdraw": Viewport.DEBUG_DRAW_OVERDRAW
	}
	if not all.has(n):
		return "One of: " + ", ".join(all.keys())
	get_viewport().debug_draw = all[n]
	return n


func costs() -> Dictionary:  # of the last frames
	var id := get_viewport().get_viewport_rid()
	var sorted := times.duplicate()
	sorted.sort()
	return {
		"fps": Engine.get_frames_per_second(),
		"worst": sorted[sorted.size() * 99 / 100] if sorted.size() > 10 else 0.0,
		"card": RenderingServer.viewport_get_measured_render_time_gpu(id),
		"processor": RenderingServer.viewport_get_measured_render_time_cpu(id),
		"scripts": Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		"physics": Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		"calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"triangles": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1e6
	}


func numbers() -> String:  # for agents and reports
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var n := costs()
	var out := (
		"%d FPS, 1 of 100 frames longer than %.1f ms\ncard %.2f ms, processor %.2f ms, of it scripts %.2f, physics %.2f\n%d draw calls, %.2f million triangles, %.0f MB on the card, %d nodes\nday %s, storm %.1f s, red %.0f %%, %s\nplace %s"
		% [
			n.fps,
			n.worst,
			n.card,
			n.processor,
			n.scripts,
			n.physics,
			n.calls,
			n.triangles,
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
			Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			main.day.clock(),
			main.words.wake.since(),
			main.share * 100.0,
			"alone" if main.net.state == "alone" else "%s, %d players" % [main.net.state, main.net.players.size()],
			here()
		]
	)
	DisplayServer.clipboard_set(out)
	return out


# ---- Errors
func _forget() -> void:
	dev.ear.lock.lock()
	dev.ear.all.clear()
	dev.ear.lock.unlock()


func errors() -> Array:
	var all: Array = dev.ear.list()
	all.reverse()
	var out: Array = all.map(
		func(e: Array) -> Dictionary:
			var p: PackedStringArray = e[0].split("\n")
			var what: String = p[0].trim_prefix("Warning").trim_prefix("ERROR").strip_edges()
			return {
				"line": "copy errors",
				"plain": true,
				"title": what,
				"help": ("%d times, " % e[1] if e[1] > 1 else "") + p[-1].trim_prefix("res://"),
				"icon": "warn",
				"does": "run"
			}
	)
	if out.is_empty():
		out.append({"line": "errors", "plain": true, "title": "Nothing went wrong", "help": "", "icon": "spark", "does": "run"})
	return out


# ---- for the palette
func said(n: String, v: float) -> String:  # a value as one reads it
	match n:
		"hour":
			var m := int(fposmod(v, 24.0) * 60.0)
			return "%d:%02d %s" % [(m / 60 + 11) % 12 + 1, m % 60, "AM" if m < 720 else "PM"]
		"shards":
			return str(int(v))
		"speed", "wind", "fly speed":
			return "%s times" % String.num(v, 2)
	if n.begins_with("volume "):
		return "%.0f dB" % v
	return String.num(v, 3)


func option(n: String, o: String) -> Dictionary:  # one choice of a command
	var i := {"line": n + " " + o, "title": o.capitalize(), "help": "", "icon": dev.commands[n].icon, "does": "run"}
	match n:
		"word":
			i.sign = o
			i.title = o
			i.help = means(o)
			i.icon = "spark"
		"dragon":
			i.title = DRAGON[o][0]
			i.icon = DRAGON[o][1]
		"partner":
			i.title = DOES[o][0]
			i.icon = DOES[o][1]
		"graphics", "draw":
			i.help = HOW[o]
		"play":
			i.title = o.get_file().get_basename().replace("-", " ").replace("_", " ").capitalize()
			i.help = o.get_base_dir().capitalize()
			i.stays = true
	return i


func means(n: String) -> String:
	var t: String = main.words.LIST[n][0].trim_prefix(n).trim_prefix(",").get_slice("  ", 0).strip_edges()
	return t.left(1).to_upper() + t.substr(1)


func _process(dt: float) -> void:
	times.append(dt / maxf(Engine.time_scale, 0.001) * 1000.0)
	if times.size() > 300:
		times = times.slice(times.size() - 300)
	if not partner.is_empty():
		_partner(dt)
