extends SceneTree
# Remembrance in the game, without a picture: one walks to the tablet and reads it, down the stair and up again, with real keys and real physics.
# uv run play.py remembrance
# needs the land
# parts: tablet book stair
# With pictures, in the running game: uv run play.py --quest-tour DIR, see Tour below.
const Main := preload("res://main.gd")
const Walker := preload("res://walker.gd")
const Menu := preload("res://menu.gd")
const Dune := preload("res://dune.gd")
const Session := preload("res://net/session.gd")
const Friends := preload("res://net/friends.gd")
const QUEST := "res://remembrance/quest.gd"
const STAGES := ["idle", "tablet", "veyrath", "dunes", "oasis", "court", "seal", "hall", "echo", "trial", "guardian", "kingdom"]
const LOADING := 50000  # microseconds. Now and then one picture takes 14 to 43 ms while the game loads; nobody can see it there, and the owner has accepted it (2026-12-27)
const FASTER := 8  # the world runs so many times faster, each step of it as long as in the game
var folder := OS.get_temp_dir().path_join("windhalos-quest-test-%d" % OS.get_process_id())
var main: Node3D
var walker: CharacterBody3D
var quest: Node3D
var fails := 0


class Doll:  # stands for the figure of a friend
	extends "res://figure/figure.gd"

	func copy() -> Node3D:
		return Body.new()


class Body:
	extends Node3D

	func move(_way: Vector3, _air: bool, _dt: float) -> void:
		pass


# The same in the running game, with pictures: uv run play.py --quest-tour DIR [--part NAME,NAME] [--quality low] [--calm] [--quest-save FILE]. DIR must exist.
# Parts: church, church_tour, book, desert, azhara, veyrath, dunes, guide_waits, guide_hill, guide_two, oasis, water, canyon, court, court_dial, court_beams, court_cost,
# tablets, gate, leaves, seal, hall, echo, trial, mirage, rooms, cost, frames; and journey, gift, kingdom, each in its own file tour_NAME.gd.
# desert: to the tablet, the prompt, the page, the journal, the settings, the survey stone. gate: the door from afar. leaves: its two boards. seal: closed, open, down the stair, the vestibule and back.
# Every line begins with "tour:"; one that says FAULT is one.
class Tour:
	extends RefCounted
	var main: Node3D
	var walker: CharacterBody3D
	var quest: Node3D
	var slow := 0.0  # the longest picture since the last look, milliseconds
	var many := 0
	var was := 0

	func run(m: Node3D) -> void:
		main = m
		walker = m.walker
		quest = m.remembrance
		m.get_tree().create_timer(float(main.args.get("longest", "150"))).timeout.connect(m.get_tree().quit)
		main.play()
		main.get_tree().process_frame.connect(clock)
		tell(
			(
				"ready %s, the main thread held for %.1f ms at most (kit %.1f), saved in %s"
				% [quest.ready_(), quest.held / 1000.0, quest.kit.held / 1000.0, quest.file.get_file()]
			)
		)
		tell("loading took %.1f s, %.1f of them only for the quest" % [Time.get_ticks_msec() / 1000.0, quest.waited / 1000.0])
		tell("loading held no picture for 50 ms: %s" % fine(quest.held < LOADING))
		quest.busy = 0
		main.menu.kept.calm = main.args.has("calm") or main.menu.kept.get("calm", false)
		await wait(0.6)
		var hour: float = main.day.ahead
		for part: String in (main.args.get("part", "desert,seal") as String).split(","):
			var own := "res://remembrance/tour_%s.gd" % part  # a part may bring its own: extends test_base.gd's Tour, see() is run
			if ResourceLoader.exists(own):
				var t: RefCounted = load(own).new()
				t.main = main
				t.walker = walker
				t.quest = quest
				main.get_tree().process_frame.connect(t.clock)
				await t.see()
				main.get_tree().process_frame.disconnect(t.clock)
			else:
				await call(part)
		if not main.args.has("walk"):  # there T is held
			tell("the clock was never changed: %s" % fine(main.day.ahead == hour))
		tell(
			(
				"while playing the quest needed %.1f ms of one picture at most, less than 10: %s"
				% [quest.busy / 1000.0, fine(quest.busy < 10000)]
			)
		)
		main.get_tree().quit()

	func tell(t: String) -> void:
		print("tour: ", t)

	func fine(good: bool) -> String:
		return "yes" if good else "FAULT"

	func clock() -> void:
		var now := Time.get_ticks_usec()
		if was:
			slow = maxf(slow, (now - was) / 1000.0)
		many += 1
		was = now

	func fresh(what: String) -> void:  # how long pictures took since the last time
		tell("%s: %d pictures, the slowest %.1f ms" % [what, many, slow])
		slow = 0.0
		many = 0

	func wait(s: float) -> void:
		await walker.get_tree().create_timer(s).timeout

	func press(k: Key, on: bool) -> void:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.keycode = k
		e.pressed = on
		Input.parse_input_event(e)

	func tap(k: Key) -> void:
		press(k, true)
		await wait(0.06)
		press(k, false)
		await wait(0.3)

	func long(k: Key) -> void:  # held, until it has done what it does
		press(k, true)
		await wait(1.1)
		press(k, false)
		await wait(0.3)

	func shot(n: String) -> void:
		await RenderingServer.frame_post_draw
		main.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [main.args["quest-tour"], n])
		was = 0  # saving takes long, that is no slow picture

	func stand(p: Vector3, turn: float, tilt := 0.0) -> void:
		walker.position = Vector3(p.x, main.ground_at(p.x, p.z) + 0.05, p.z)
		walker.velocity = Vector3.ZERO
		walker.step_y = walker.position.y
		walker.turn = deg_to_rad(turn)
		walker.tilt = deg_to_rad(tilt)
		walker.reset_physics_interpolation()
		await wait(0.5)

	func go(to: Vector3) -> void:
		var space: int = main.space_at(walker.position)
		var end := Time.get_ticks_msec() + 9000
		while Time.get_ticks_msec() < end and main.space_at(walker.position) == space:
			var d := Vector2(to.x - walker.position.x, to.z - walker.position.z)
			if d.length() < 0.3:
				break
			press(KEY_W, true)  # again and again: a window that loses the focus lets go of all keys
			walker.turn = lerp_angle(walker.turn, atan2(-d.x, -d.y), 0.2)
			await main.get_tree().process_frame
		press(KEY_W, false)
		await main.get_tree().process_frame

	func look_at_(p: Vector3) -> void:
		var d: Vector3 = p - walker.cam.global_position
		walker.turn = atan2(-d.x, -d.z)
		walker.tilt = atan2(d.y, Vector2(d.x, d.z).length())
		await wait(0.4)

	func door(x: float, z: float) -> Vector3:
		return quest.place("archivist_house") + Vector3(x, 0, z).rotated(Vector3.UP, deg_to_rad(-14.0))

	func church_tour() -> void:
		await stand(quest.place("church") + Vector3(0, 0, 57), 0, 20)
		await shot("church-ascent")
		await stand(quest.place("church") + Vector3(0, 0, 24), 0, 26)
		await shot("church-front")
		# The ground below these views is occupied by houses.
		var overview := Camera3D.new()
		main.add_child(overview)
		overview.make_current()
		overview.fov = 61
		overview.global_position = quest.place("church") + Vector3(-19, 7, 24)
		overview.look_at(quest.place("church") + Vector3(0, 9.5, 4))
		await wait(0.5)
		await shot("church-porch")
		overview.fov = 39
		overview.global_position = quest.place("church") + Vector3(-65, 9, 150)
		overview.look_at(quest.place("church") + Vector3(0, -8, 52))
		await wait(0.5)
		await shot("azhara-hill")
		walker.cam.make_current()
		overview.queue_free()
		await stand(quest.place("church") + Vector3(0, 0.1, 8), 0)
		await shot("church-inside")
		await stand(quest.place("church") + Vector3(0, 0, 5), 0, 19)
		await shot("church-vault")
		for x in [-5, 5]:
			await stand(quest.place("church") + Vector3(x, 0, -6.8), 0, 16)
			await shot("church-wall-" + str(x))
		await stand(quest.place("library") + Vector3(2, -0.95, 0), 90)
		await look_at_(quest.place("library"))
		await shot("church-library")
		for i in 3:
			quest.do("read_volume", {"volume": str(i + 1)})
			await wait(0.2)
		await stand(quest.place("church") + Vector3(0, 0, -1.5), 0)
		await look_at_(quest.place("lectern") + Vector3.UP * 0.9)
		await shot("church-lectern")
		await stand(quest.place("church") + Vector3(-3, 0, 2), -90)
		await shot("church-side")
		quest.do("take_book")
		await wait(1.0)
		await shot("church-book")
		await tap(KEY_B)
		await stand(quest.place("tablet") + Vector3(0, 0.1, 1.7), 0)
		await wait(1.5)

	func desert() -> void:
		tell("clues at the beginning: %s" % [quest.snap.get("mine", {}).get("clues")])
		await stand(door(0.9, 6.0), -14.0)
		await shot("1-house")
		slow = 0.0
		await go(door(0.9, 0.0))
		await church_tour()
		await look_at_(quest.place("tablet") + Vector3.UP * 1.05)
		fresh("into the house")
		await shot("2-prompt")
		tell("E offers: %s" % quest.offered.get("text", "FAULT, nothing"))
		await tap(KEY_E)
		await wait(0.3)
		await shot("3-page")
		tell("stage %s, clues %s" % [quest.snap.stage, quest.snap.mine.clues])
		await tap(KEY_J)
		quest.journal.ask()
		await wait(0.3)
		await shot("4-journal")
		quest.journal.question(true)
		await wait(0.1)
		await shot("4-journal-leave")
		await tap(KEY_ESCAPE)
		await tap(KEY_ESCAPE)
		main.menu.kept.large = true
		await tap(KEY_J)
		await shot("4-journal-large")
		await tap(KEY_J)
		main.menu.kept.large = false
		main.menu.show_menu("settings")
		await wait(0.4)
		await shot("5-settings")
		main.menu.close()
		await stand(quest.place("survey_stone") + Vector3(0.3, 0, 2.2), 0.0, -14.0)
		await wait(0.5)
		await shot("6-survey")
		await stand(quest.place("survey_stone") + Vector3(3.0, 0, 5.0), 25.0, -4.0)
		await shot("6-survey-far")

	# --part book [--quality low] [--calm]: the Ancient Book in the hands, in the church and in the desert by day and by night, and what turning a page costs
	func book() -> void:
		await stand(quest.place("church") + Vector3(-3, 0, 2), -90)
		await wait(1.5)
		await shot("book-0-wall")
		await stand(quest.place("church") + Vector3(-3, 0, 2), 90)
		await shot("book-0-shelves")
		await stand(quest.place("lectern") + Vector3(0, 0.1, 1.5), 0)
		await look_at_(quest.place("lectern") + Vector3.UP * 0.9)
		await shot("book-0-lectern")
		await tap(KEY_E)
		await wait(1.0)
		walker.tilt = 0.0
		await wait(0.2)
		await shot("book-1-church")
		press(KEY_RIGHT, true)
		await wait(0.18)
		await shot("book-2-turning")
		press(KEY_RIGHT, false)
		await wait(0.6)
		await begin("tablet")
		await stand(quest.place("survey_stone") + Vector3(6, 0, 9), 60)
		for i in 10:
			quest.book.show_spread(i)
			await wait(0.3)
			await shot("book-3-page%02d" % i)
		main.menu.kept.large = true
		quest.book.show_spread(1)
		await wait(0.3)
		await shot("book-4-large")
		main.menu.kept.large = false
		quest.book.show_spread(1)
		await wait(0.5)
		for how: String in ["closed", "open", "turning", "closed", "open", "turning"]:  # the same way with and without: what do the pages cost?
			await stand(quest.place("survey_stone") + Vector3(6, 0, 9), 60)
			if quest.book.open != (how != "closed"):
				await tap(KEY_B)
			await wait(1.0)
			slow = 0.0
			many = 0
			var from := Time.get_ticks_msec()
			press(KEY_W, true)
			for i in 12:
				if how == "turning":
					await tap(KEY_LEFT if i % 2 else KEY_RIGHT)
				await wait(0.25)
			press(KEY_W, false)
			fresh("walking, the book %s, %.0f pictures a second" % [how, many * 1000.0 / (Time.get_ticks_msec() - from)])

	func begin(stage: String) -> void:
		quest.bridge.store.state = quest.beginning(quest.bridge.store.token, stage)
		quest.bridge.was = ""  # tells it anew
		await wait(0.6)

	func act(k: Key, s: float) -> void:
		press(k, true)
		await wait(s)
		press(k, false)

	func azhara() -> void:
		await stand(door(0.9, 11.0), -14.0)
		await shot("a1-far")
		await stand(door(0.9, 4.9), -14.0)
		await look_at_(door(0.9, 2.9) + Vector3.UP * 1.2)
		await shot("a2-door")
		await tap(KEY_E)
		await wait(1.6)
		await shot("a3-open")
		await go(door(0.4, 0.9))
		await look_at_(quest.place("desk") + Vector3.UP * 0.8)
		await shot("a4-desk")
		await stand(door(2.9, 1.9), 0.0)
		await look_at_(door(-2.4, -1.8) + Vector3.UP * 0.9)
		await shot("a5-room")
		await stand(door(0.4, -0.75), 0.0)
		await look_at_(quest.place("desk") + Vector3(-0.52, 0.86, 0.18).rotated(Vector3.UP, deg_to_rad(-14.0)))
		await shot("a6-map-on-desk")
		await tap(KEY_E)
		await shot("a7-map")
		await tap(KEY_E)
		await church_tour()
		await look_at_(quest.place("tablet") + Vector3.UP * 1.05)
		await tap(KEY_E)
		await wait(1.2)
		await tap(KEY_E)
		await shot("a8-voice")

	func home(f: String, x: float, z: float) -> Vector3:
		var part: Node3D = quest.parts[0]
		var kind: String = part.HOME[f] if part.HOME.has(f) else "house_a"
		return main.DESERT + part.house(kind, part.spot("fragment_" + f if part.HOME.has(f) else f)) * Vector3(x, 0, z)

	func veyrath() -> void:
		await begin("tablet")
		await stand(main.DESERT + Vector3(-103, 0, 237.5), 90.0, 2.0)
		await shot("b1-arch-far")
		await stand(main.DESERT + Vector3(-810.5, 0, 236.8), 90.0, 6.0)
		await shot("b1-arch")
		for f: String in ["left", "center", "right"]:
			var ways: Array = quest.parts[0].ways[f]
			quest.people.away()
			quest.parts[0].rest = 99.0
			await stand(main.DESERT + ways[1] + (ways[1] - ways[3]).normalized() * 7.0, 0.0)
			await look_at_(main.DESERT + ways[3] + Vector3.UP * 0.6)
			quest.people.play(ways)
			for i in 3:
				await wait(1.3)
				await shot("b2-%s-children%d" % [f, i])
			var at: Vector3 = main.DESERT + quest.parts[0].rests[f].hidden.origin
			var stands: Array = {"left": [1.6, 0.4], "center": [2.9, -1.0], "right": [0.9, 0.4]}[f]
			await stand(home(f, stands[0], stands[1]), 0.0)
			await look_at_(at)
			await shot("b3-%s-room" % f)
			await stand(home(f, at_in(f).x, at_in(f).z + 1.5), 0.0)
			await look_at_(at)
			await shot("b4-%s" % f)
			if f == "center":
				await tap(KEY_E)
				await wait(1.4)
				await shot("b4-center-open")
			await tap(KEY_E)
			await wait(0.4)
			tell("%s is %s" % [f, quest.snap.fragments[f]])
		await stand(home("elder_table", 0.0, 0.3), 0.0)
		await look_at_(quest.place("elder_table") + Vector3.UP * 0.95)
		await shot("b5-table")
		quest.parts[0].piece = "left"
		await wait(0.5)
		await shot("b5-hold")
		quest.do("place_fragment", {"fragment": "left", "slot": "left"})
		quest.do("place_fragment", {"fragment": "right", "slot": "center"})
		await wait(0.7)
		await shot("b5-one")
		quest.do("place_fragment", {"fragment": "center", "slot": "center"})
		quest.do("place_fragment", {"fragment": "right", "slot": "right"})
		await wait(0.9)
		await shot("b6-page")
		tell("stage %s" % quest.snap.stage)
		await tap(KEY_E)
		await wait(0.4)
		await shot("b7-whole")

	func at_in(f: String) -> Vector3:
		var part: Node3D = quest.parts[0]
		return part.house(part.HOME[f], part.spot("fragment_" + f)).affine_inverse() * part.rests[f].hidden.origin

	func dunes() -> void:  # the markers, and the one who goes ahead from each side, in all it does. The rest: test_guide.gd
		await begin("dunes")
		var g: Node3D = quest.guide
		for i: int in [0, 3, 5]:
			var a: Vector3 = quest.place("marker_%d" % i)
			var way: Vector3 = quest.State.on_way(i, 0.0).direction_to(quest.State.on_way(i, 9.0))
			await stand(a - way * 8.0 + way.cross(Vector3.UP) * 2.0, 0.0)
			await look_at_(a + Vector3.UP * 0.9)
			await shot("c1-marker%d" % i)
		await called(0)
		await wait(0.7)
		await shot("d0-forms")
		await wait(1.2)
		await shot("d0-there")
		await follow_(7.5, 4.0)
		await sides("d1-walks")
		for k in 8:  # one step after the other, seen from the side
			quest.process_mode = Node.PROCESS_MODE_INHERIT
			await beside_(3.0, 90.0)
			for n in 200:
				if g.true_.s >= 26.0 + k * g.STEP * 0.25:
					break
				await main.get_tree().process_frame
			quest.process_mode = Node.PROCESS_MODE_DISABLED
			await beside_(3.0, 90.0)
			await shot("d2-step%d" % k)
		quest.process_mode = Node.PROCESS_MODE_INHERIT
		quest.parts[0].leave()

	func guide_waits() -> void:
		await begin("dunes")
		var g: Node3D = quest.guide
		await called(0)
		await follow_(34.0, 3.0)
		quest.process_mode = Node.PROCESS_MODE_DISABLED
		await beside_(4.0, 180.0, -50.0)
		await shot("d3-prints")
		await beside_(9.0, 180.0, -14.0)
		await shot("d3-prints-far")
		quest.process_mode = Node.PROCESS_MODE_INHERIT
		var stays: Vector3 = quest.State.on_way(0, maxf(g.true_.s - 9.0, 0.0))
		await stand(stays, 0.0)
		await until_(func() -> bool: return g.idle > 3.0, 12.0)
		await sides("d4-waits")
		quest.process_mode = Node.PROCESS_MODE_INHERIT
		await stand(stays, 0.0)
		await until_(func() -> bool: return g.true_.arm > 0.98, 12.0)
		await sides("d5-points")
		quest.process_mode = Node.PROCESS_MODE_INHERIT
		await until_(func() -> bool: return absf(g.true_.look.x) > 1.2 and g.true_.walks > 0.9, 14.0, 4.0)
		await sides("d6-looks-back")
		quest.process_mode = Node.PROCESS_MODE_INHERIT
		quest.parts[0].leave()

	func guide_hill() -> void:  # up the steepest piece of its way, and the end of a leg
		await begin("dunes")
		var best := [0, 10, 0.0]
		for i in 6:
			for m in range(6, int(quest.State.long(i)) - 6):
				var up: float = quest.State.on_way(i, m + 1.0).y - quest.State.on_way(i, m - 1.0).y
				if up > best[2]:
					best = [i, m, up]
		quest.bridge.store.state.run_of(quest.bridge.store.token).cairn = best[0]
		await called(best[0])
		quest.bridge.store.state.guides[quest.snap.id].s = best[1] - 5.0
		await wait(0.6)
		await follow_(best[1], 3.0)
		tell("uphill: leg %d at %d m, %.1f degrees, %.2f m/s" % [best[0], best[1], rad_to_deg(atan(best[2] / 2.0)), quest.guide.true_.v])
		await sides("d7-uphill")
		quest.process_mode = Node.PROCESS_MODE_INHERIT
		await until_(func() -> bool: return quest.guide.state & 2 and quest.guide.true_.arm > 0.95, 40.0, 3.0)
		await sides("d8-at-the-stone")
		quest.process_mode = Node.PROCESS_MODE_INHERIT

	# --part guide_two [--calm]: the true and the false one at each marker, in the moment one has to choose, from where one has called
	func guide_two() -> void:
		await begin("dunes")
		var g: Node3D = quest.guide
		var store: RefCounted = quest.bridge.store.state
		for i in int(quest.State.quest.markers):
			store.run_of(quest.bridge.store.token).cairn = i
			await called(i)
			await until_(func() -> bool: return g.false_.s > 1.2, 6.0)
			var from: Vector3 = main.DESERT + g.true_.at(g.true_.s)
			var other: Vector3 = main.DESERT + g.false_.at(g.false_.s)
			tell("marker %d: %.1f m between the two: %s" % [i, from.distance_to(other), fine(from.distance_to(other) > 3.0)])
			await look_at_((from + other) * 0.5 + Vector3.UP)
			await shot("two-%d" % i)
			g.away()

	func called(i: int) -> void:
		await stand(quest.State.on_way(i, 0.0) - (quest.State.on_way(i, 3.0) - quest.State.on_way(i, 0.0)), 0.0)
		await look_at_(quest.State.on_way(i, 0.5) + Vector3.UP)
		quest.do("request_gust", {"marker": i})

	func follow_(to: float, behind: float) -> void:  # until it has come so far
		await until_(func() -> bool: return quest.guide.true_.s >= to, 60.0, behind)

	func until_(good: Callable, seconds: float, behind := 0.0) -> void:
		var end := Time.get_ticks_msec() + seconds * 1000.0
		while not good.call() and Time.get_ticks_msec() < end:
			if behind > 0.0:
				var p: Vector3 = quest.State.on_way(quest.guide.leg, maxf(quest.guide.true_.s - behind, 0.0))
				walker.position = Vector3(p.x, main.ground_at(p.x, p.z) + 0.03, p.z)
				walker.velocity = Vector3.ZERO
				walker.reset_physics_interpolation()
			await main.get_tree().process_frame

	func beside_(far: float, angle: float, tilt := 999.0) -> void:  # so far from it; 0 is before its face
		var g: Node3D = quest.guide
		var p: Vector3 = main.DESERT + g.true_.at(g.true_.s)
		var a: float = g.true_.face + deg_to_rad(angle)
		var from := p + Vector3(sin(a), 0, cos(a)) * far
		walker.position = Vector3(from.x, main.ground_at(from.x, from.z) + 0.03, from.z)
		walker.velocity = Vector3.ZERO
		walker.step_y = walker.position.y
		walker.reset_physics_interpolation()
		await wait(0.12)
		var d: Vector3 = p + Vector3.UP * (1.0 if far > 1.5 else 1.5) - walker.cam.global_position
		walker.turn = atan2(-d.x, -d.z)
		walker.tilt = atan2(d.y, Vector2(d.x, d.z).length())
		await wait(0.12)
		if tilt < 900.0:
			walker.tilt = deg_to_rad(tilt)
			await wait(0.2)

	func sides(n: String) -> void:
		quest.process_mode = Node.PROCESS_MODE_DISABLED
		for q: Array in [[1.4, 0], [2, 40], [2, 135], [5, 0], [5, 90], [5, 180], [5, 270], [15, 60]]:
			await beside_(q[0], q[1])
			await shot("%s-%dm-%03d" % [n, roundi(q[0]), q[1]])

	func oasis() -> void:
		await begin("dunes")
		quest.bridge.store.state.run_of(quest.bridge.store.token).cairn = 6  # or the water shows nothing
		quest.bridge.was = ""
		await wait(0.6)
		var at: Vector3 = quest.place("oasis")
		await stand(at + Vector3(-19.5, 0, 2.5), 0.0)
		await look_at_(at + Vector3(-9.0, 0.0, 1.0))
		await shot("d1-shore")
		await tap(KEY_E)
		for k in 4:
			await wait([1.8, 1.7, 1.7, 2.2][k])
			await shot("d2-water%d" % k)
		tell("clues %s" % [quest.snap.mine.clues])
		walker.tilt = deg_to_rad(-6.0)
		await wait(0.2)
		await shot("d2-water-level")
		quest.vision.end()
		await stand(at + Vector3(3.0, 0, 14.0), 0.0)
		await look_at_(at + Vector3(1.0, 0.0, 6.0))
		await tap(KEY_E)
		await wait(7.6)
		await shot("d3-south")
		quest.vision.end()
		await tap(KEY_J)
		await shot("d4-journal")
		quest.kept["KEPT_VISION"].call()
		await wait(7.5)
		await shot("d5-card")
		quest.hud.card.visible = false

	# --part water [--quality low]: the oasis from two banks, at dawn, noon, dusk and night. What stands before one's eyes must also stand in the water
	func water() -> void:
		await begin("oasis")
		var o: Vector3 = quest.place("oasis")
		for h: Array in [["dawn", 6.7], ["noon", 12.0], ["dusk", 17.3], ["night", 23.0]]:
			hour(h[1])
			await wait(0.5)
			for q: Array in [
				["south", Vector3(-1.0, 0, 13.4), Vector3(4, 0.4, -14)], ["west", Vector3(-13.5, 0, 9.6), Vector3(9, 0.4, -5)]
			]:
				await stand(o + q[1], 0.0)
				await look_at_(o + q[2])
				await wait(0.4)
				await shot("w-%s-%s" % [q[0], h[0]])
				if h[0] == "noon":
					mirrored(q[0], o.y)

	# --part above: the oasis as whoever stands on a high crest or flies there sees it
	func above() -> void:
		var o: Vector3 = quest.place("oasis")
		await stand(o + Vector3(0, 0, 16), 0.0)
		var cam := Camera3D.new()
		cam.far = 9000.0
		cam.fov = 60.0
		main.add_child(cam)
		for q: Array in [["high", Vector3(50, 75, 95)], ["crest", Vector3(-70, 26, 60)]]:
			cam.look_at_from_position(o + q[1], o)
			cam.make_current()
			await wait(1.0)
			await shot("above-" + q[0])
		cam.queue_free()
		walker.cam.make_current()

	func bright(d: PackedByteArray) -> float:
		var sum := 0.0
		for n in d:
			sum += n
		return sum / d.size()

	func mirrored(bank: String, level: float) -> void:  # every palm and acacia in the picture: is its crown darker than the sky over it, and is it so in the water too?
		var cam: Camera3D = walker.cam
		var p := main.get_viewport().get_texture().get_image()
		var share := p.get_height() / main.get_viewport().get_visible_rect().size.y
		var seen := 0
		for kind: Dictionary in main.dune.kinds_of("res://data/dune/grown.bin"):
			if not main.dune.TRUNKS.has(kind.name) or not (kind.name.begins_with("palm") or kind.name == "acacia"):
				continue
			var v: PackedFloat32Array = kind.rows
			for i in range(0, v.size(), 12):
				var size := Vector3(v[i], v[i + 4], v[i + 8]).length()
				var high: float = {"palm_a": 8.4, "palm_b": 6.2, "palm_c": 10.0, "acacia": 4.4}[kind.name] * size
				var crown: Vector3 = main.DESERT + Vector3(v[i + 3], v[i + 7] + high, v[i + 11])
				if crown.distance_to(cam.global_position) > 60.0:
					continue
				var pairs := []
				for y: float in [-1.0, 1.0]:  # in the water, and before the sky
					var a := Vector3(crown.x, level + y * (crown.y - level), crown.z)
					var b := a + Vector3.UP * y * 5.0
					var t := (cam.global_position.y - level) / maxf(cam.global_position.y - a.y, 0.01)
					var hit := cam.global_position.lerp(a, t)
					if cam.is_position_behind(a) or (y < 0.0 and main.depth_at(hit.x, hit.z) < 0.15):
						break
					var light := []
					for c: Vector3 in [a, b]:
						var at := Rect2i(Vector2i(cam.unproject_position(c) * share) - Vector2i(10, 10), Vector2i(20, 20))
						if Rect2i(Vector2i.ZERO, p.get_size()).encloses(at):
							light.append(p.get_region(at).get_data())
					if light.size() < 2:
						break
					pairs.append(light.map(bright))
				if pairs.size() < 2 or pairs[1][0] > pairs[1][1] * 0.9:
					continue
				seen += 1
				tell(
					(
						"%s bank, %s: %.0f before a sky of %.0f, in the water %.0f of %.0f: %s"
						% [bank, kind.name, pairs[1][0], pairs[1][1], pairs[0][0], pairs[0][1], fine(pairs[0][0] < pairs[0][1] * 0.93)]
					)
				)
		tell("%s bank, trees looked at: %d: %s" % [bank, seen, fine(seen > 0)])

	# --part canyon: the carved stone and the bare one. court: the court from 1, 2, 5 and 15 m on four sides at noon, in the morning, at dusk and at night. court_dial: the dial at both cuts, a cup. court_beams:
	# a beam that misses, one that catches, all three caught. The hours are set here, whatever --sun says
	func canyon() -> void:
		await begin("oasis")
		hour(15.0)
		var at: Vector3 = quest.place("reading_stone")
		var bare: Vector3 = quest.place("bare_stone")
		for q: Array in [
			["15m", Vector3(13, 0, -7)], ["5m", Vector3(1.5, 0, -4.8)], ["2m", Vector3(0.4, 0, -2.0)], ["1m", Vector3(0, 0, -1.2)]
		]:
			await stand(at + q[1], 0.0)
			await look_at_(at + Vector3.UP * 1.0)
			await shot("k-stone-" + q[0])
		await stand(bare + Vector3(1.0, 0, -4.0), 0.0)
		await look_at_(bare + Vector3.UP * 1.0)
		await shot("k-bare-4m")
		await stand(at + Vector3(0.2, 0, -1.8), 0.0)
		await look_at_(at + Vector3.UP * 1.1)
		await tap(KEY_E)
		await wait(0.6)
		await shot("k-page")
		tell("read: %s" % fine(quest.snap.stage == "court"))
		await tap(KEY_E)

	func hour(h: float) -> void:
		main.day.fixed = fposmod((h - 6.0) * 15.0, 360.0)

	func court() -> void:
		await begin("court")
		var o: Vector3 = quest.place("court")
		for h: Array in [["noon", 12.0], ["morning", 7.6], ["dusk", 17.2], ["night", 23.0]]:
			hour(h[1])
			await wait(0.5)
			for q: Array in [["n", Vector3(0, 0, -1)], ["e", Vector3(1, 0, 0)], ["s", Vector3(0, 0, 1)], ["w", Vector3(-1, 0, 0)]]:
				for d: float in [15.0, 5.0, 2.0, 1.0]:
					var to: Vector3 = o if d > 10.0 else quest.place("obelisk_moon")
					await stand(to + q[1] * d + (Vector3(0.6, 0, 0.4) if d > 10.0 else Vector3.ZERO), 0.0)
					await look_at_(to + Vector3.UP * (1.0 if d > 3.0 else 1.5))
					await shot("c-%s-%s-%02dm" % [h[0], q[0], d])

	func court_dial() -> void:
		await begin("court")
		hour(12.0)
		for q: Array in [["5m", Vector3(1.6, 0, -4.7)], ["2m", Vector3(0.3, 0, -2.0)], ["1m", Vector3(0.1, 0, -1.2)]]:
			await stand(quest.place("cup_star") + q[1], 0.0)
			await look_at_(quest.place("cup_star") + Vector3.UP * 1.2)
			await shot("c-cup-" + q[0])
		for h: Array in [["before", 9.5], ["opens", 11.0], ["noon", 12.0], ["shuts", 13.0], ["after", 15.0]]:
			hour(h[1])
			await stand(quest.place("sun_dial") + Vector3(0.35, 0, -1.35), 0.0)
			await look_at_(quest.place("sun_dial") + Vector3.UP * 0.95)
			await wait(0.3)
			await shot("d-dial-" + h[0])

	func court_beams() -> void:
		await begin("court")
		var o: Vector3 = quest.place("court")
		hour(12.0)
		await aimed("moon", Vector3(0.9, 0.5, 0), "miss")
		hour(10.0)
		await aimed("moon", Vector3.ZERO, "cold")
		hour(12.0)
		for w: String in ["moon", "star", "sun"]:
			await aimed(w, Vector3.ZERO, "catch")
			tell("%s caught: %s" % [w, fine(quest.snap.obelisks[w].latched)])
			if w == "moon":
				await stand(quest.place("cup_moon") + Vector3(1.2, 0, -2.4), 0.0)
				await look_at_(quest.place("cup_moon") + Vector3.UP * 1.3)
				await shot("e-caught-moon")
		await stand(o + Vector3(1.5, 0, -11.0), 0.0)
		await look_at_(o + Vector3(0, 0.8, 4.0))
		await shot("e-all")
		await stand(o + Vector3(3.4, 0, 5.2), 0.0)
		await look_at_(o + Vector3(-1.6, 0.0, 9.0))
		await shot("e-line")
		hour(23.0)
		await wait(0.5)
		await shot("e-line-night")
		tell("stage %s: %s" % [quest.snap.stage, fine(quest.snap.stage == "seal")])

	func court_cost() -> void:  # what mirrors, beams and dial need of a picture, in the game itself: T held, one mirror in the hand
		await begin("court")
		await stand(quest.place("court") + Vector3(4.5, 0, 0), 0.0)
		await look_at_(quest.place("cup_moon") + Vector3.UP)
		var c: Node3D = quest.parts[0].court
		var took := []
		for i in 600:
			hour(11.0 + i / 400.0)
			c.mirrors.moon.held = 0.0
			c.mirrors.moon.yaw += 0.2
			var from := Time.get_ticks_usec()
			c.tick(1.0 / 144.0)
			quest.State.light("moon", c.mirrors.moon.yaw, c.mirrors.moon.pitch, quest.bridge.sun())
			took.append(Time.get_ticks_usec() - from)
			await main.get_tree().process_frame
		c.mirrors.moon.erase("held")
		took.sort()
		tell(
			(
				"court: %.3f ms in the middle, 95 of 100 under %.3f, less than 0.3: %s"
				% [took[300] / 1000.0, took[570] / 1000.0, fine(took[570] < 300)]
			)
		)

	func tablets() -> void:  # the three pieces apart, before they are set together, and the whole
		await begin("veyrath")
		var kit: Node = quest.kit
		var at: Vector3 = main.DESERT + quest.parts[0].spot("marker_0") + Vector3(4, 1.2, 4)
		await stand(at + Vector3(0, -1.2, 1.35), 0.0)
		hour(9.0)
		var all := {"Fragment_Left": Vector3(-0.62, 0.0, 0), "Fragment_Center": Vector3(0, 0.0, 0), "Fragment_Right": Vector3(0.62, 0.0, 0)}
		var nodes := []
		for n: String in all:
			var m: Node3D = kit.make(n)
			main.add_child(m)
			m.global_position = at + all[n]
			nodes.append(m)
		await look_at_(at)
		await wait(0.4)
		await shot("t-apart")
		for i in 3:
			nodes[i].global_position = at  # each has its middle where the whole has it
		await stand(at + Vector3(0, -1.2, 0.95), 0.0)
		await look_at_(at)
		await shot("t-whole")
		for m: Node3D in nodes:
			m.queue_free()

	func aimed(w: String, off: Vector3, n: String) -> void:  # with E and the rules, but the angles are given
		await wait(0.3)  # until the hour has come
		var rules: GDScript = quest.State
		var sun: Vector3 = quest.bridge.sun().to
		var from: Vector3 = rules.pivot(w)
		var turned: Vector3 = (sun + (rules.cup(w) + off - from).normalized()).normalized()
		await stand(from + (from - rules.cup(w)).normalized() * Vector3(1, 0, 1) * 1.9 + Vector3(0.9, -1.74, 0), 0.0)
		await look_at_(from - Vector3.UP * 0.3)
		await wait(0.3)
		await tap(KEY_E)
		var o: Dictionary = quest.parts[0].court.mirrors[w]
		tell("held: %s" % fine(o.has("held")))
		o.yaw = fposmod(rad_to_deg(atan2(turned.x, turned.z)), 360.0)
		o.pitch = rad_to_deg(asin(turned.y))
		await wait(0.15)
		await look_at_(rules.cup(w) - Vector3.UP * 0.2)
		await shot("e-%s-%s-held" % [n, w])
		await tap(KEY_E)
		await wait(0.9)
		await shot("e-%s-%s" % [n, w])
		await stand(from.lerp(rules.cup(w), 0.5) + Vector3(-5.0, -1.7, 0), 0.0)
		await look_at_(from.lerp(rules.cup(w), 0.5))
		await shot("e-%s-%s-side" % [n, w])

	# --part gate: the door from 1, 2, 5 and 15 m, from the front, the side and behind. With --sun 90, 165 and 270
	func gate() -> void:
		await begin("seal")
		var seat: Vector3 = quest.place("solar_seal")
		for q: Array in [
			["15m", Vector3(3.0, 0, 18.6), Vector3(0, 1.6, 3.9)],
			["5m", Vector3(-1.2, 0, 8.8), Vector3(0, 1.6, 3.9)],
			["2m", Vector3(0.0, 0, 5.95), Vector3(0, 1.6, 3.9)],
			["1m", Vector3(0.75, 0, 5.0), Vector3(0.65, 1.55, 3.9)],
			["side-15m", Vector3(-16.0, 0, 8.0), Vector3(0, 1.4, 2.0)],
			["side-5m", Vector3(6.6, 0, 5.5), Vector3(1.6, 1.4, 2.6)],
			["side-1m", Vector3(-3.4, 0, 2.6), Vector3(-2.1, 0.5, 3.4)],
			["behind", Vector3(3.8, 0, -6.0), Vector3(0, 1.0, 0.5)],
			["foot", Vector3(-1.2, 0, 6.1), Vector3(-1.2, 0.0, 4.4)]
		]:
			await stand(seat + q[1], 0.0)
			await look_at_(seat + q[2])
			await shot("g-" + q[0])

	func at_leaf(n: int) -> void:  # E, and the view is there
		var seat: Vector3 = quest.place("leaf_village" if n == 3 else "leaf_shard")
		await stand(seat + Vector3(0, 0, 1.9), 0.0)
		await look_at_(seat + Vector3(0, 1.5, -0.1))
		await wait(0.6)
		slow = 0.0  # being set down there takes long, going there does not
		many = 0
		await tap(KEY_E)
		await wait(1.0)

	func click(n: int, i: int) -> void:  # the mouse on the stone at this place
		var cam: Camera3D = walker.cam
		var gate: Node3D = quest.parts[0].door
		var at := cam.unproject_position(gate.leaves[n].board.to_global(gate.place(n, i) + Vector3(0, 0, 0.018)))
		for down: bool in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = down
			e.position = at
			main.get_viewport().push_input(e, true)

	# --part leaves [--calm]: both pictures from the first stone to the last, then the leaves open, and the stair behind
	func leaves() -> void:
		await begin("seal")
		var part: Node3D = quest.parts[0]
		var gate: Node3D = part.door
		var Slides: GDScript = gate.Slides
		for n: int in [3, 4]:
			slow = 0.0
			many = 0
			await at_leaf(n)
			fresh("the view goes to the leaf")
			await shot("l%d-0-scrambled" % n)
			var path := []
			Slides.scramble(n, 18 if n == 3 else 36, path)
			for k in path.size():
				click(n, path[k])
				if k == 1:
					await wait(0.13)
					await shot("l%d-1-gliding" % n)
				if k == path.size() / 2:
					await wait(0.5)
					await shot("l%d-2-half" % n)
				await wait(0.33)
				if k == path.size() - 1:
					fresh("the stones")
					if n == 3:
						await wait(0.5)
						await shot("l3-3-joins")
						await wait(1.4)
						await shot("l3-4-whole")
						await wait(1.5)
						await stand(quest.place("stair_top") + Vector3(0, 0, 2.6), 0.0)
						await shot("l3-5-wakes")
		while part.scene < 0.0 and not part.open:
			await main.get_tree().process_frame
		for s: float in [0.2, 0.33, 0.5, 0.65, 0.8]:
			while part.scene >= 0.0 and part.scene < s * part.SCENE:
				await main.get_tree().process_frame
			await shot("o-%02d" % roundi(s * 100))
		await wait(2.5)
		fresh("the door opens")
		tell("the way is open: %s" % fine(part.open and part.scene < 0.0 and not walker.rooted))
		await stand(quest.place("stair_top") + Vector3(0, 0, 2.2), 0.0, -12.0)
		await shot("s1-stair")
		await stand(quest.place("stair_top") + Vector3(0.3, 0.1, -0.2), 0.0, -28.0)
		await shot("s2-down")
		await stand(quest.place("solar_seal") + Vector3(-6.5, 0, 10.5), 0.0)
		await look_at_(quest.place("solar_seal") + Vector3(0, 1.4, 3))
		await shot("s3-open")
		await stand(quest.place("wall_3") + Vector3(0, -2.4, 3.4), 0.0)
		await look_at_(quest.place("wall_3"))
		await shot("s4-church")

	# What the quest costs on the graphics card, in the size of the window. The same view with everything of it, and without: --part cost
	# --part church [--quality low]: what the church costs, always from the same three places
	func church() -> void:
		var port: RID = main.get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(port, true)
		var middle: Vector3 = quest.place("church")
		await wait(2.0)
		for q: Array in [
			["nave", Vector3(0, 0.1, 8), Vector3(0, 2.5, -9)],
			["walls", Vector3(0, 0.1, -1), Vector3(0, 2.2, -9.5)],
			["lectern", Vector3(1.6, 0.1, -3.6), Vector3(1.9, 1.0, -5.4)]
		]:
			await stand(middle + q[1], 0)
			await look_at_(middle + q[2])
			await wait(0.5)
			await shot("church-" + q[0])
			var card: Array[float] = []
			var whole: Array[float] = []
			for i in 400:
				var from := Time.get_ticks_usec()
				await RenderingServer.frame_post_draw
				whole.append((Time.get_ticks_usec() - from) / 1000.0)
				card.append(RenderingServer.viewport_get_measured_render_time_gpu(port))
			card.sort()
			whole.sort()
			tell(
				(
					"%s, %s: card %.2f ms, 95 of 100 under %.2f; picture %.2f ms, 95 of 100 under %.2f; %d draws"
					% [
						q[0],
						main.level,
						card[200],
						card[380],
						whole[200],
						whole[380],
						RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
					]
				)
			)

	func cost() -> void:
		var port: RID = main.get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(port, true)
		await begin("tablet")
		await stand(main.DESERT + Vector3(-150, 0, 243), 40.0)
		quest.people.play(quest.parts[0].ways.left)
		await measure("Veyrath, children", port)
		await begin("dunes")
		var a: Vector3 = quest.place("marker_0")
		await stand(a + Vector3(-2.5, 0, 0.5), -90.0, -12.0)
		quest.do("request_gust", {"marker": 0})
		await wait(4.0)
		await measure("the dunes, the guide and its prints", port)
		var took := []
		for i in 240:
			var t := Time.get_ticks_usec()
			quest.guide.tick(1.0 / 144.0)
			took.append(Time.get_ticks_usec() - t)
			await main.get_tree().process_frame
		took.sort()
		tell(
			(
				"the guide needs %.3f ms of the main thread in the middle, %.3f at most; less than 0.3: %s"
				% [took[120] / 1000.0, took[-1] / 1000.0, fine(took[120] < 300)]
			)
		)
		await begin("oasis")
		await stand(quest.place("oasis") + Vector3(3.0, 0, 13.0), 0.0, -8.0)
		quest.vision.begin()
		quest.vision.t = 7.0
		await measure("the oasis, all signs", port)
		await stand(quest.place("solar_seal") + Vector3(-9.4, 0, 10.6), -40.0, -4.0)
		await begin("hall")
		await wait(1.0)
		await measure("the door, everything open", port)

	# --part frames [--quality low]: how long whole pictures take in play along the way, at 1920 x 1080, with the quest and without it. Nothing else may run.
	# --only church,village,guide,oasis,court,door: some of them
	func frames() -> void:
		main.get_window().size = Vector2i(1920, 1080)
		var port: RID = main.get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(port, true)
		tell("%s, %s, %s" % [RenderingServer.get_video_adapter_name(), main.get_viewport().get_visible_rect().size, main.level])
		var only: String = main.args.get("only", "church,village,guide,oasis,court,door")
		for n: String in only.split(","):
			var each := Callable()
			match n:
				"church":
					await stand(quest.place("church") + Vector3(0, 0.1, 8), 0.0)
					await look_at_(quest.place("church") + Vector3(0, 2.5, -9))
				"village":
					await begin("tablet")
					await stand(main.DESERT + Vector3(-150, 0, 243), 40.0)
				"guide":
					await begin("dunes")
					await called(0)
					await follow_(20.0, 4.0)
					each = func(_i: int) -> void:
						var p: Vector3 = quest.State.on_way(0, maxf(quest.guide.true_.s - 4.0, 0.0))
						walker.position = Vector3(p.x, main.ground_at(p.x, p.z) + 0.03, p.z)
						walker.velocity = Vector3.ZERO
				"oasis":
					await begin("oasis")
					await stand(quest.place("oasis") + Vector3(-1.0, 0, 13.4), 0.0)
					await look_at_(quest.place("oasis") + Vector3(0, 0.4, -6))
				"court":
					await begin("court")
					hour(12.0)
					for w: String in ["moon", "star", "sun"]:
						await aimed(w, Vector3.ZERO, "f")
					await stand(quest.place("court") + Vector3(1.5, 0, -11.0), 0.0)
					await look_at_(quest.place("court") + Vector3(0, 0.8, 4.0))
				"door":
					await begin("seal")
					await at_leaf(4)
					each = func(i: int) -> void:
						if i % 60 == 0:  # to and fro: always a stone on its way
							var cells: Array = quest.parts[0].door.leaves[4].cells
							var free: int = cells.find(0)
							click(4, free - 1 if free % 4 > 0 else free + 1)
			await wait(1.5)
			# in turns, for what settles after one has come would count for the first: everything, nothing of it, only what is seen, only what works
			for how: String in ["with the quest", "without it", "only drawn", "only at work", "with the quest", "without it"]:
				if n in ["guide", "door"] and how.begins_with("only"):
					continue  # there the quest leads
				quest.visible = how in ["with the quest", "only drawn"]
				quest.process_mode = Node.PROCESS_MODE_INHERIT if how in ["with the quest", "only at work"] else Node.PROCESS_MODE_DISABLED
				await wait(0.3)
				var whole: Array[float] = []
				var card: Array[float] = []
				var last := Time.get_ticks_usec()
				for i in 700:
					if each.is_valid() and quest.process_mode == Node.PROCESS_MODE_INHERIT:
						each.call(i)
					var built := pipelines_()
					await RenderingServer.frame_post_draw
					var now := Time.get_ticks_usec()
					if i >= 30:
						whole.append((now - last) / 1000.0)
						if now - last > 20000:  # whose is it? A picture that is long with the quest asleep is not the quest's
							tell(
								(
									"%s %s: picture %d took %.1f ms, new pipelines %d"
									% [n, how, i, (now - last) / 1000.0, pipelines_() - built]
								)
							)
						card.append(RenderingServer.viewport_get_measured_render_time_gpu(port))
					last = now
				whole.sort()
				card.sort()
				var many_ := whole.size()
				tell(
					(
						"%s %s: picture %.2f ms in the middle, 95 of 100 under %.2f, 99 under %.2f, worst %.2f; card %.2f in the middle, 95 under %.2f; %s"
						% [
							n,
							how,
							whole[many_ / 2],
							whole[many_ * 95 / 100],
							whole[many_ * 99 / 100],
							whole[-1],
							card[many_ / 2],
							card[many_ * 95 / 100],
							"the card limits" if card[many_ / 2] > whole[many_ / 2] * 0.85 else "the processor limits"
						]
					)
				)
			quest.visible = true
			quest.process_mode = Node.PROCESS_MODE_INHERIT
			if n == "door":
				await tap(KEY_E)

	func pipelines_() -> int:  # compiled while playing: each may hold a picture
		var all := 0
		for i: int in [
			RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW,
			RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE,
			RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION
		]:
			all += RenderingServer.get_rendering_info(i)
		return all

	# --part each: who in the quest needs the time? One node after the other sleeps, in the village, and the middle of 200 pictures is told
	func each() -> void:
		main.get_window().size = Vector2i(1920, 1080)
		await begin("tablet")
		await stand(main.DESERT + Vector3(-150, 0, 243), 40.0)
		await wait(2.0)
		tell("everything at work: %.2f ms" % await middle())
		for c: Node in quest.get_children():
			var was_: int = c.process_mode
			c.process_mode = Node.PROCESS_MODE_DISABLED
			await wait(0.1)
			var took := await middle()
			c.process_mode = was_ as Node.ProcessMode
			tell(
				(
					"%s (%s) sleeps: %.2f ms"
					% [c.name, (c.get_script() as Script).resource_path.get_file() if c.get_script() else c.get_class(), took]
				)
			)
		quest.set_process(false)
		tell("quest.gd itself sleeps: %.2f ms" % await middle())
		quest.set_process(true)
		tell("everything at work: %.2f ms" % await middle())
		quest.process_mode = Node.PROCESS_MODE_DISABLED
		tell("all of it sleeps: %.2f ms" % await middle())
		quest.process_mode = Node.PROCESS_MODE_INHERIT

	func middle() -> float:
		var took: Array[float] = []
		var last := Time.get_ticks_usec()
		for i in 200:
			await RenderingServer.frame_post_draw
			took.append((Time.get_ticks_usec() - last) / 1000.0)
			last = Time.get_ticks_usec()
		took.sort()
		return took[100]

	func measure(what: String, port: RID) -> void:
		var got := []
		for with: bool in [true, false, true, false]:  # twice, in turns: a card that grows warm would only slow the second
			var sum := 0.0
			for i in 70:
				quest.visible = with
				await RenderingServer.frame_post_draw
				if i >= 10:
					sum += RenderingServer.viewport_get_measured_render_time_gpu(port)
			got.append(sum / 60.0)
		quest.visible = true
		var on: float = (got[0] + got[2]) / 2.0
		var off: float = (got[1] + got[3]) / 2.0
		tell(
			(
				"%s: %.2f ms with the quest, %.2f ms without, so %.2f ms (%d x %d, %s; the four: %s)"
				% [
					what,
					on,
					off,
					on - off,
					main.get_viewport().size.x,
					main.get_viewport().size.y,
					main.level,
					got.map(func(g: float) -> String: return "%.2f" % g)
				]
			)
		)

	# ---- under the sand
	func under(x: float, z: float, to: Vector3, y := 0.0) -> void:  # stands there and looks at a point, both from the middle of the sanctuary
		walker.position = main.SANCTUARY + Vector3(x, y + 0.03, z)
		walker.velocity = Vector3.ZERO
		walker.step_y = walker.position.y
		walker.reset_physics_interpolation()
		await main.get_tree().process_frame
		await main.get_tree().process_frame
		await look_at_(main.SANCTUARY + to)

	func hall() -> void:
		await begin("hall")
		await under(0, 2.0, Vector3(0, 1.8, -20))
		await shot("h0-from-the-vestibule")
		slow = 0.0
		await go(main.SANCTUARY + Vector3(0, 0, -6.0))
		fresh("into the hall")
		await look_at_(main.SANCTUARY + Vector3(0, 2.6, -28))
		await shot("h1-hall")
		await under(-3.5, -9.0, Vector3(10, 2.4, -15))
		await shot("h2-paintings")
		await under(3.5, -9.0, Vector3(-9, 2.0, -14))
		await shot("h3-statues")
		await under(0, -24.0, Vector3(0, 3.0, -4))
		await shot("h4-back")
		await under(0, -11.0, Vector3(0, 8.5, -17))
		await shot("h5-roof")
		await under(7.7, -8.0, Vector3(9.6, 2.1, -8))
		await tap(KEY_E)
		await shot("h6-page")
		await tap(KEY_E)
		await wait(0.6)
		await shot("h7-taken")
		await under(-7.6, -8.0, Vector3(-9, 2.0, -8))
		await shot("h8-statue-near")
		var names: Array = quest.State.quest.murals
		await under(8.0, -15.5, Vector3(9.6, 1.9, -13))
		for i in 4:
			if i == 3:
				await under(1.0, -18.5, Vector3(0.0, 1.9, -28))
			quest.do("swap_murals", {"mural": names[i], "slot": i})
			await wait(0.15)
			if i == 1:
				await shot("h9-they-pass")
		slow = 0.0
		for k in 4:
			await wait(1.2)
			await shot("h10-scene%d" % k)
		await under(0, -24.5, Vector3(0, 1.6, -40))
		await wait(1.0)
		await shot("h11-open")

	func echo() -> void:
		await begin("echo")
		var part: Node3D = quest.parts[3]
		await under(0.2, -26.5, Vector3(0, 1.7, -44))
		slow = 0.0
		await go(main.SANCTUARY + Vector3(0.2, 0, -34.5))
		fresh("into the chamber")
		await look_at_(main.SANCTUARY + Vector3(0, 1.8, -58))
		await shot("i1-enter")
		await under(7.0, -52.0, Vector3(-3, 2.4, -30))
		await shot("i2-balcony")
		await under(0, -31.6, Vector3(0, 0.6, -46), 2.6)
		for i in 4:
			await wait(1.35 if i else 0.9)
			await shot("i3-shown%d" % i)
		await under(-2.4, -31.2, Vector3(-2.9, 4.0, -32.9), 2.6)
		await shot("i4-bell")
		await under(-5.6, -36.6, Vector3(-8, 0.9, -36))
		await shot("i5-bowl")
		await under(-4.6, -39.4, Vector3(4.6, 0.6, -39.4), 0.15)
		await wait(0.6)
		await tap(KEY_E)
		await under(4.6, -39.4, Vector3(-4.6, 1.0, -39.4), 0.15)
		await wait(1.2)
		await shot("i6-echo")
		await under(-2.0, -37.6, Vector3(-4.6, 0.9, -39.4))
		await shot("i7-echo-near")
		await under(4.6, -39.4, Vector3(4.6, 0.6, -48.6), 0.15)
		await wait(0.4)
		await tap(KEY_E)
		await under(4.6, -48.6, Vector3(0, 1.8, -57), 0.15)
		await wait(0.4)
		await tap(KEY_E)
		await under(-4.6, -48.6, Vector3(1, 1.8, -57), 0.15)
		await wait(2.0)
		await shot("i8-solved")
		tell("solved: %s" % fine(quest.snap.get("echo_solved", false)))
		await under(0, -48.0, Vector3(0, 9.5, -43))
		await shot("i9-roof")
		await under(-9.0, -33.8, Vector3(-9.5, 1.4, -30.5))
		await shot("i10-stair")

	func trial() -> void:
		await begin("trial")
		var part: Node3D = quest.parts[4]
		await under(0.2, -56.0, Vector3(0, 1.7, -80))
		slow = 0.0
		await go(main.SANCTUARY + Vector3(0.2, 0, -64.5))
		fresh("into the trial")
		await look_at_(main.SANCTUARY + Vector3(0, 2.6, -90))
		await shot("j1-enter")
		await under(0, -74.0, Vector3(0, 1.2, -87))
		await shot("j2-middle")
		await tap(KEY_J)
		await shot("j2-journal")
		await tap(KEY_J)
		var it: int = part.slot_of(quest.snap.get("reflect_mask", 0))
		var a: float = part.angle(it)
		tell("the answer lies under %d" % it)
		for q: Array in [["true", a], ["false", part.angle((it + 1) % 7)]]:
			await under(sin(q[1]) * 4.5, -77.0 - cos(q[1]) * 4.5, Vector3(sin(q[1]) * 9.0, 0.5, -77.0 - cos(q[1]) * 9.0))
			await shot("j3-%s" % q[0])
			await under(sin(q[1]) * 7.0, -77.0 - cos(q[1]) * 7.0, Vector3(sin(q[1]) * 9.0, 0.6, -77.0 - cos(q[1]) * 9.0))
			await shot("j4-%s-near" % q[0])
		main.menu.kept.sign = true
		await under(sin(a) * 3.5, -77.0 - cos(a) * 3.5, Vector3(sin(a) * 9.0, 0.6, -77.0 - cos(a) * 9.0))
		await shot("j5-sign")
		main.menu.kept.erase("sign")
		var b: float = part.angle((it + 1) % 7)
		await under(sin(b) * 6.6, -77.0 - cos(b) * 6.6, Vector3(sin(b) * 9.0, 1.1, -77.0 - cos(b) * 9.0))
		await tap(KEY_E)
		for k in 3:
			await wait([0.1, 1.2, 2.2][k])
			await shot("j6-sand%d" % k)
		await under(-9.0, -66.0, Vector3(4, 2.0, -88))
		await shot("j7-aside")
		await under(0.6, -63.6, Vector3(2.0, 0.9, -65.0))
		await shot("j8-whisper-stone")
		await under(sin(a) * 6.6, -77.0 - cos(a) * 6.6, Vector3(sin(a) * 9.0, 1.4, -77.0 - cos(a) * 9.0))
		await tap(KEY_E)
		await under(0, -72.0, Vector3(0, 2.0, -88))
		for k in 3:
			await wait(1.6)
			await shot("j9-found%d" % k)
		tell("stage %s" % quest.snap.stage)

	# Do the seven differ in nothing but the reflection? The world stands still, the true one is set beneath each of them in turn.
	# From every place: without the reflection all pictures must be the same; with it only the place of the reflection may differ. And seen from the middle all seven are equally bright.
	func mirage() -> void:
		await begin("trial")
		var part: Node3D = quest.parts[4]
		main.menu.kept.calm = true
		var run: Dictionary = quest.bridge.store.state.run_of(quest.bridge.store.token)
		for l: CanvasLayer in [quest.hud, main.menu]:
			l.offset = Vector2(9999, 0)
		await under(0, -70, Vector3(0, 1, -86))
		await wait(6.0)
		var worst := 0.0
		var beside := 0.0
		var seen := 0
		var noise := 0.0
		for view: Array in [[0, -63.5, 0, 1.2, -86], [0, -77, 0, 1.0, -86], [-9, -68, 2, 1.0, -84], [8, -74, -6, 0.6, -82]]:
			Engine.time_scale = 1.0
			await under(view[0], view[1], Vector3(view[2], view[3], view[4]))
			await wait(0.8)
			Engine.time_scale = 0.0
			var first: Image
			for slot in 7:
				run.true_pedestal = slot
				quest.bridge.was = ""
				part.mirage.layers = 0
				var bare := await still_picture()
				if first == null:
					first = bare.duplicate()
					noise = maxf(noise, most(first, await still_picture()))
				if most(first, bare) > noise + 2.0:
					first.save_png("%s/mirage-fault-a.png" % main.args["quest-tour"])
					bare.save_png("%s/mirage-fault-b.png" % main.args["quest-tour"])
					tell("FAULT here: from %s, slot %d" % [view, slot])
				worst = maxf(worst, most(first, bare))
				part.mirage.layers = 1
				var with := await still_picture()
				if part.slot_of(quest.snap.reflect_mask) != slot:
					tell("FAULT the rules did not take slot %d" % slot)
				var there := place_of(part, slot, bare.get_size())
				if there.has_area():
					var a: Image = with.get_region(there)
					seen += 1 if most(a, bare.get_region(there)) > 12.0 else 0
					with.fill_rect(there, Color.BLACK)
					bare.fill_rect(there, Color.BLACK)
				beside = maxf(beside, most(with, bare))
		tell("two pictures of the same differ by %.0f of 255 at most" % noise)
		tell("without the reflection, wherever the true one is: %.0f of 255: %s" % [worst, fine(worst <= noise + 2.0)])
		tell("beside the reflection: %.0f of 255: %s" % [beside, fine(beside <= noise + 2.0)])
		tell("the reflection was seen in %d of 28 pictures: %s" % [seen, fine(seen >= 20)])
		# from the middle, one after the other, cut out: stone and platform
		part.mirage.layers = 0
		var light := []
		for slot in 7:
			Engine.time_scale = 1.0
			var a: float = part.angle(slot)
			await under(0, -77, Vector3(sin(a) * 9.0, 1.45, -77.0 - cos(a) * 9.0))
			await wait(0.3)
			Engine.time_scale = 0.0
			var p := await still_picture()
			var size := p.get_size()
			var sum := 0.0
			var many_ := 0
			var all := p.get_region(Rect2i(size.x / 2 - 12, size.y / 2 - 26, 24, 52))
			for y in all.get_height():
				for x in all.get_width():
					var c := all.get_pixel(x, y)
					if c.r > 0.55:
						sum += c.get_luminance()
						many_ += 1
			light.append([snappedf(sum / maxf(many_, 1), 0.001), many_])
		var l: Array = light.map(func(q: Array) -> float: return q[0])
		tell("the light of the seven, and how many points of the picture: %s" % [light])
		tell("they differ by %.1f %%: %s" % [(l.max() / l.min() - 1.0) * 100.0, fine(l.max() / l.min() < 1.02)])
		Engine.time_scale = 1.0
		part.mirage.layers = 1

	func still_picture() -> Image:  # the engine blends pictures one after the other: wait until nothing changes any more
		for i in 14:
			await RenderingServer.frame_post_draw
		var p := main.get_viewport().get_texture().get_image()
		p.convert(Image.FORMAT_RGB8)
		return p

	func most(a: Image, b: Image) -> float:
		return a.compute_image_metrics(b, false).max

	func place_of(part: Node3D, slot: int, whole: Vector2i) -> Rect2i:  # where the mirrored stone can be in the picture
		var cam: Camera3D = walker.cam
		var out := Rect2()
		for i in 8:
			var p: Vector3 = part.home(slot) + Vector3(0.36 if i & 1 else -0.36, 1.08 if i & 2 else -0.06, 0.36 if i & 4 else -0.36)
			p.y = 0.12 - p.y
			p += main.SANCTUARY
			if cam.is_position_behind(p):
				return Rect2i()
			var q: Vector2 = cam.unproject_position(p) * (whole.y / main.get_viewport().get_visible_rect().size.y)
			out = Rect2(q, Vector2.ZERO) if i == 0 else out.expand(q)
		return Rect2i(out.grow(8.0)).intersection(Rect2i(Vector2i.ZERO, whole))

	func rooms() -> void:  # what each room costs, at 1920 x 1080: --part rooms
		main.get_window().size = Vector2i(1920, 1080)
		await wait(1.0)
		var port: RID = main.get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(port, true)
		await begin("hall")
		await under(0, -5.5, Vector3(0, 2.0, -28))
		await measure("the hall", port)
		await begin("echo")
		await under(0, -31.4, Vector3(0, 0.6, -46), 2.6)
		quest.parts[3].begin_show()
		await measure("the chamber from the balcony", port)
		await begin("trial")
		await under(0, -64.5, Vector3(0, 2.0, -88))
		await measure("the trial", port)

	func seal() -> void:
		var top: Vector3 = quest.place("stair_top")
		await stand(top + Vector3(0, 0, 3.4), 0.0, -18.0)
		await shot("7-closed")
		quest.bridge.store.state = quest.beginning(quest.bridge.store.token, "hall")
		quest.bridge.was = ""  # tells it anew
		slow = 0.0
		await wait(0.5)
		fresh("the seal opens")
		await shot("8-open")
		await stand(top + Vector3(3.6, 0, 1.5), 60.0, -24.0)
		await shot("8-open-side")
		await stand(top + Vector3(0, 0, 0.6), 0.0, -48.0)
		await shot("8-down")
		await stand(top + Vector3(0, 0, 2.0), 0.0, -30.0)
		slow = 0.0
		await go(quest.place("stair_foot") + Vector3(0, 0, 0.6))
		walker.tilt = 0.0
		await wait(0.2)
		await shot("9-foot")
		await go(quest.place("stair_foot") + Vector3(0, 0, -4.0))
		tell("in the sanctuary: %s" % fine(main.space_at(walker.position) == 3))
		await go(main.SANCTUARY + Vector3(0, 0, 3.0))
		fresh("down the stair and in")
		walker.turn = 0.0
		await wait(0.6)
		await shot("10-vestibule")
		await go(main.SANCTUARY + Vector3(-2.6, 0, -2.6))
		walker.turn = deg_to_rad(215.0)
		await wait(0.4)
		await shot("11-way-out")
		walker.turn = deg_to_rad(-60.0)
		walker.tilt = deg_to_rad(-20.0)
		await wait(0.4)
		await shot("12-corner")
		walker.tilt = 0.0
		slow = 0.0
		await go(main.SANCTUARY + Vector3(0, 0, 2.0))
		await go(main.SANCTUARY + Vector3(0, 0, 9.0))
		await go(top + Vector3(0, 0, 2.5))
		fresh("out and up")
		tell(
			(
				"outside again: %s"
				% fine(
					(
						main.space_at(walker.position) == 2
						and absf(walker.position.y - main.ground_at(walker.position.x, walker.position.z)) < 0.12
					)
				)
			)
		)
		await wait(0.3)
		await shot("13-up")


func ok(what: String, good: bool) -> void:
	fails += 0 if good else 1
	print("  %s  %s" % ["pass" if good else "FAIL", what])


func same(what: String, is_: Variant, must: Variant) -> void:
	ok(what if is_ == must else "%s: is %s, must be %s" % [what, is_, must], is_ == must)


func until(good: Callable, seconds := 5.0) -> bool:
	var end := Time.get_ticks_msec() + seconds * 1000.0
	while not good.call():
		if Time.get_ticks_msec() > end:
			return false
		await process_frame
	return true


func frames(n: int) -> void:
	for i in n:
		await process_frame


func press(k: Key, on: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = on
	Input.parse_input_event(e)
	if not on:
		Input.flush_buffered_events()  # let go now, not with the next picture: until then a walker makes many steps here


func tap(k: Key) -> void:
	press(k, true)
	await frames(2)
	press(k, false)
	await frames(2)


func long(k: Key) -> void:  # held, until it has done what it does
	press(k, true)
	await frames(2)
	await until(func() -> bool: return quest.pressing < 0.0)
	press(k, false)
	await frames(2)


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	await process_frame
	if not ResourceLoader.exists(QUEST):
		ok("there is a quest.gd", false)
	else:
		world()
		for n: String in chosen(OS.get_cmdline_user_args()):
			print(n.trim_prefix("test_").replace("_", " "))
			var began := Time.get_ticks_msec()
			await call(n)
			print("  %.1f s" % ((Time.get_ticks_msec() - began) / 1000.0))
		end()
	for f in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(f))
	DirAccess.remove_absolute(folder)
	print("%s" % ["all good" if fails == 0 else "%d FAULTS" % fails])
	quit(mini(fails, 1))


func parts() -> Dictionary:  # name of a part: its tests. A file says it in PLAYED; here: "tablet" up to the book, "book" up to the stair, "stair" from there on
	var played: Dictionary = get_script().get_script_constant_map().get("PLAYED", {})
	if not played.is_empty():
		return played
	var out := {"tablet": [], "book": [], "stair": []}
	var now := "tablet"
	for m: Dictionary in get_script().get_script_method_list():
		if m.name == "test_the_book_is_read_while_one_walks":
			now = "book"
		if m.name == "test_down_the_stair_and_up_again_twenty_times":
			now = "stair"
		if m.name.begins_with("test_"):
			out[now].append(m.name.trim_prefix("test_"))
	return out


func chosen(which: PackedStringArray) -> Array:  # nothing: all. A part nobody knows is a fault, or a slip of the pen would look like a good test
	var all := parts()
	var out := []
	for p: String in which if not which.is_empty() else all.keys():
		ok("there is no part %s, only %s" % [p, ", ".join(all.keys())] if not all.has(p) else p, all.has(p))
		out.append_array(all.get(p, []).map(func(n: String) -> String: return "test_" + n))
	return out


func world() -> void:  # the desert as in the game, as far as one can bump into it
	main = Main.new()
	main.read_places()
	main.args = {"quest-tour": ""}
	main.menu = Menu.new(main)
	main.place_spaces()
	main.pattern = null
	main.dune = Dune.new(main)
	var f: Dictionary = main.sands.fine
	var n := int(f.nx)
	var land := HeightMapShape3D.new()
	land.map_width = n
	land.map_depth = n
	land.map_data = FileAccess.get_file_as_bytes(main.SANDS + "fine_solid.f32").to_float32_array()
	var c := CollisionShape3D.new()
	c.shape = land
	c.position = Vector3(f.x + (n - 1) * 0.5, 0, f.z + (n - 1) * 0.5)
	var body := StaticBody3D.new()
	body.add_child(c)
	root.add_child(body)
	for b: StaticBody3D in main.dune.solids():
		b.collision_layer = main.ROCK
		root.add_child(b)
	walker = Walker.new()
	root.add_child(walker)
	main.walker = walker
	walker.setup(main, by_seal(0.0, 10.65))
	walker.held = false
	main.net = Session.new()
	main.net.clock = func() -> Array: return [0.0, 0.0]
	main.net.pose = func() -> Array: return [walker.position, walker.turn, 0.0, 0, Vector3.ZERO, 0.0, 100.0, Vector3.ZERO]
	root.add_child(main.net)
	main.friends = Friends.new(main, main.net)
	root.add_child(main.friends)
	Engine.physics_ticks_per_second = 120 * FASTER
	Engine.max_physics_steps_per_frame = 64
	Engine.time_scale = FASTER


func end() -> void:
	away()
	for n: Node in [main.friends, main.net, walker, main.menu, main.dune, main]:
		n.free()


func made(file: String, stage := "") -> void:  # a quest with its own file; it still loads
	away()
	quest = load(QUEST).new(main, folder.path_join(file), stage)
	main.remembrance = quest
	root.add_child(quest)


func begin(file: String, stage := "") -> void:  # the same, all of it loaded
	Engine.physics_ticks_per_second = 30  # nobody walks while it loads, and then it takes a fraction of the time
	made(file, stage)
	ok("it is ready", await until(quest.ready_, 90.0))  # some seconds; more while several tests share one computer
	await until(func() -> bool: return not quest.snap.is_empty())
	Engine.physics_ticks_per_second = 120 * FASTER


func away() -> void:
	main.remembrance = null
	if quest:
		quest.free()
		quest = null


func at(x: float, z: float) -> Vector3:  # on the ground of the desert
	return Vector3(x + main.DESERT.x, main.ground_at(x + main.DESERT.x, z + main.DESERT.z) + 0.05, z + main.DESERT.z)


func by_seal(x: float, z: float) -> Vector3:  # on the ground beside the seal, from its middle
	var p: Vector3 = load("res://remembrance/state.gd").place("solar_seal") - main.DESERT
	return at(p.x + x, p.z + z)


func stand(p: Vector3, turn := 0.0) -> void:
	walker.position = p
	walker.velocity = Vector3.ZERO
	walker.step_y = p.y
	walker.turn = turn
	walker.tilt = 0.0
	walker.reset_physics_interpolation()
	await physics_frame
	await frames(3)


func go(to: Vector3, near := 0.25, seconds := 12.0) -> bool:  # with the key W. The way is given in the space where one is
	press(KEY_W, true)
	var space: int = main.space_at(walker.position)
	var end := Engine.get_physics_frames() + int(seconds * 120)
	var there := false
	while not there and Engine.get_physics_frames() < end:
		var d := Vector2(to.x - walker.position.x, to.z - walker.position.z)
		there = d.length() < near or main.space_at(walker.position) != space
		if not there:
			walker.turn = atan2(-d.x, -d.y)
		await physics_frame
	press(KEY_W, false)
	return there


func look_at_(p: Vector3) -> void:
	var d: Vector3 = p - (walker.position + Vector3.UP * 1.7)
	walker.turn = atan2(-d.x, -d.z)
	walker.tilt = atan2(d.y, Vector2(d.x, d.z).length())
	await frames(4)


func texts(n: Node) -> String:  # everything written there
	var out := ""
	for e: Node in n.find_children("*", "", true, false):
		if (e is Label or e is Button) and e.is_visible_in_tree():
			out += e.text + "\n"
	return out


func room(x: float, z: float) -> Vector3:  # in the archivist's house, from its middle
	return at(326.617, -76.686) + Vector3(x, 0, z).rotated(Vector3.UP, deg_to_rad(-14.0))


# ---- the tests, in this order
func test_the_fourth_space() -> void:
	var s: Vector3 = main.SANCTUARY
	same("it lies where quest.json says", s, Vector3(0, 0, 12288))
	same("and the desert still where it was", [main.space_at(s), main.space_at(main.DESERT), main.space_at(Vector3.ZERO)], [3, 2, 0])
	same("its floor is level", [main.ground_at(5, s.z - 40), main.floor_at(150, s.z)], [0.0, 0.0])
	same("no water, no red air", [main.depth_at(0, s.z), main.share_at(0, s.z)], [0.0, 0.0])
	same("stone under the foot", main.under(0, s.z).stone, 1.0)
	same("the arches and the crack do not reach it", main.through(s), s)
	same("nothing turns there", main.turned(s, main.DESERT), 0.0)


func test_a_quest_that_cannot_be_read_is_left_out() -> void:
	var made: GDScript = load(QUEST)
	same("this one is whole", made.fault(), "")
	var f := FileAccess.open(folder.path_join("quest.json"), FileAccess.WRITE)
	f.store_string("{ broken")
	f.close()
	ok("a broken one says which file", "quest.json" in made.fault(folder + "/"))
	same("and the game goes on without it", main.through(main.DESERT), main.DESERT)


func test_one_can_leave_while_it_loads() -> void:  # whoever waits for a thread has to answer it meanwhile, see threads.gd. Else this never ends
	var longest := 0
	var before := Node.get_orphan_node_ids().size()
	for ms: int in [0, 300, 1000, 2500]:
		made("leave.json")
		var end := Time.get_ticks_msec() + ms
		await until(func() -> bool: return Time.get_ticks_msec() >= end)
		var t := Time.get_ticks_msec()
		away()
		longest = maxi(longest, Time.get_ticks_msec() - t)
	ok("at four moments, and soon (%.1f s at most)" % (longest / 1000.0), longest < 8000)
	same("and nothing of it stays behind", Node.get_orphan_node_ids().size(), before)


func church() -> void:
	for i in 3:
		var book: Vector3 = quest.place("library") + Vector3(0, 0, 1.6 * (i - 1))
		await stand(book + Vector3(1.45, -0.95, 0))
		await look_at_(book)
		same("volume in reach", quest.offered.get("text"), "VOLUME_" + str(i + 1))
		await tap(KEY_E)
		ok("book opens", quest.hud.card.visible)
		if i == 2:
			await tap(KEY_RIGHT)
			same("turn the page", quest.hud.leaf, 1)
		await tap(KEY_E)
	await take_the_book()


func take_the_book() -> void:
	var stand_: Vector3 = quest.place("lectern")
	await stand(stand_ + Vector3(0, 0.05, 1.3))
	await look_at_(stand_ + Vector3.UP * quest.parts[0].LECTERN)
	same("the Ancient Book lies on the lectern", [quest.offered.get("text"), quest.parts[0].parts.book.visible], ["DO_TAKE_BOOK", true])
	await tap(KEY_E)
	ok("it is one's own and lies open in the hands", await until(func() -> bool: return quest.snap.mine.book and quest.book.open))
	var lines: Array = quest.hud.lines.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	ok("the keys are told, but nothing of news in it", tr("BOOK_KEYS") in lines and tr("BOOK_NEW") not in lines)


func test_walk_to_the_tablet_and_read_it() -> void:
	await begin("own.json")
	print(
		(
			"  the main thread was held for %.1f ms at most (kit %.1f, sounds %.1f)"
			% [quest.held / 1000.0, quest.kit.held / 1000.0, quest.audio.held / 1000.0]
		)
	)
	ok("no picture waits 50 ms for it, behind the loading picture", quest.held < LOADING)
	same("its words are there", tr("DO_READ"), "Read")
	TranslationServer.set_locale("de")
	same("also where nobody has translated them", tr("DO_READ"), "Read")
	TranslationServer.set_locale("en")
	var tablet: Vector3 = quest.place("tablet") + Vector3.UP * 1.1
	await stand(room(1.2, -4.2), 0.0)
	await look_at_(tablet)
	same("not through the wall of the house", quest.offered, {})
	await stand(room(0.9, 5.6), deg_to_rad(-14.0))
	ok("the door is shut", not await go(room(0.9, 1.6), 0.25, 3.0))
	await look_at_(room(0.9, 2.9) + Vector3.UP * 1.1)
	same("it can be opened", quest.offered.get("text"), "DO_OPEN")
	await tap(KEY_E)
	ok("one gets in by the door", await go(room(0.9, 0.0)))
	await look_at_(tablet)
	await church()
	await stand(quest.place("tablet") + Vector3(0, 0.05, 1.7))
	await look_at_(tablet)
	ok("before the tablet one can read it", "Read" in texts(quest.hud))
	walker.turn += PI
	await frames(4)
	same("not with the back to it", quest.offered, {})
	await look_at_(tablet)
	main.menu.typing = true
	await tap(KEY_E)
	same("not while one writes", quest.snap.stage, "idle")
	main.menu.typing = false
	await tap(KEY_E)
	ok("E begins the journey", await until(func() -> bool: return quest.snap.stage == "tablet"))
	ok("one sees what stands there", "847 W / 032 N" in texts(quest.hud))
	same("the clue is one's own", quest.snap.mine.clues, ["coord_147w_032n"])


func test_the_journal() -> void:
	await tap(KEY_J)
	ok("J opens it", quest.journal.visible)
	ok("it holds the clue", tr("CLUE_COORD_147W_032N") in texts(quest.journal))
	ok("and says where one is on the way", tr("STAGE_TABLET") in texts(quest.journal))
	ok("no hint before one asks", not tr("HINT_TABLET_1") in texts(quest.journal))
	quest.journal.ask()
	await frames(2)
	ok("then the first one", tr("HINT_TABLET_1") in texts(quest.journal) and not tr("HINT_TABLET_2") in texts(quest.journal))
	var p := walker.position
	press(KEY_W, true)
	await frames(20)
	press(KEY_W, false)
	ok("nobody walks meanwhile", walker.position.distance_to(p) < 0.05)
	await tap(KEY_ESCAPE)
	ok("Esc closes it", not quest.journal.visible and not main.menu.typing)
	await tap(KEY_J)
	await tap(KEY_J)
	ok("J too", not quest.journal.visible)
	main.menu.typing = true
	await tap(KEY_J)
	ok("not while one writes", not quest.journal.visible)
	main.menu.typing = false
	main.menu.open = true
	await tap(KEY_J)
	ok("nor in the menu", not quest.journal.visible)
	main.menu.open = false


func test_a_clue_can_be_shown_to_those_who_walk_along() -> void:
	var chat := []
	var shown := []
	var heard := func(_id: int, t: String) -> void: chat.append(t)
	var news := func(e: Dictionary) -> void: shown.append(e.what)
	quest.bridge.event.connect(news)
	main.net.said.connect(heard)
	var button := func() -> Button:
		for b: Button in quest.journal.left.find_children("*", "Button", true, false):
			if b.text == tr("DO_SHOW_CLUE"):
				return b
		return null
	quest.journal.open()
	ok("alone there is nobody to show it to", button.call() == null)
	main.net.state = "hosting"
	main.net.players[5] = {"name": "Ila"}
	var alone: Variant = quest.snap.members
	quest.snap.members = [1, 5]
	quest.journal.fresh()
	var b: Button = button.call()
	ok("together each clue has its button", b != null)
	if b:
		b.pressed.emit()
	await frames(3)
	same("those of the own run get it, and it stands in no chat", [shown, chat], [["clue_shown"], []])
	quest.bridge.event.disconnect(news)
	quest.journal.close()
	quest.snap.members = alone
	main.net.players.erase(5)
	main.net.state = "alone"
	main.net.said.disconnect(heard)


func test_it_is_still_there_after_a_new_start() -> void:
	var run: String = quest.snap.id
	await begin("own.json")
	same("the same journey", quest.snap.id, run)
	same("the clue", quest.snap.mine.clues, ["coord_147w_032n"])


func test_every_stage_can_be_the_beginning() -> void:
	var made: GDScript = load(QUEST)
	var got := STAGES.map(
		func(s: String) -> String:
			var state: RefCounted = made.beginning("a".repeat(32), s)
			return state.snapshot("a".repeat(32), {}).stage
	)
	same("each by its name", got, STAGES)
	same("an unknown one is refused", made.beginning("a".repeat(32), "nowhere"), null)
	ok("never in the file of the player", not "user://" in made.file_for(main, "hall") and not "user://" in made.file_for(main, ""))


func turn_page(k: Key) -> void:
	await tap(k)
	await until(func() -> bool: return quest.book.turning < 0.0)


func wheel(down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP
	e.pressed = true
	Input.parse_input_event(e)
	await frames(3)


func test_the_book_is_read_while_one_walks() -> void:
	await begin("book.json")
	var book: Node3D = quest.book
	await tap(KEY_B)
	ok("without it B does nothing", not book.open)
	same("one is told where it lies", quest.task(), tr("GOAL_IDLE"))
	await take_the_book()
	same("it opens at its first page", book.spread, 0)
	ok(
		"whose subject and text stand there",
		tr("EXPEDITION_FOLIO_TITLE_LECTERN") in book.written() and tr("EXPEDITION_FOLIO_LECTERN") in book.written()
	)
	ok("the lectern is empty", await until(func() -> bool: return not quest.parts[0].parts.book.visible))
	await stand(quest.place("church") + Vector3(0, 0.05, 6))
	walker.turn = PI
	var from := walker.position
	press(KEY_W, true)
	for i in 3:
		await turn_page(KEY_RIGHT)
	same("three pages on", book.spread, 3)
	await turn_page(KEY_LEFT)
	same("and one back", book.spread, 2)
	press(KEY_W, false)
	ok("while the feet go on (%.1f m)" % walker.position.distance_to(from), walker.position.distance_to(from) > 1.0 and book.open)
	await wheel(true)
	same("the wheel turns too", book.spread, 3)
	await wheel(false)
	await until(func() -> bool: return book.turning < 0.0)
	same("both ways", book.spread, 2)
	for i in 14:
		await turn_page(KEY_LEFT)
	same("before the first there is nothing", book.spread, 0)
	for i in 14:
		await turn_page(KEY_RIGHT)
	same("nor behind the last", book.spread, 9)
	for i in 10:
		ok("page %d says what is to be done" % (book.spread + 1), quest.task() in book.written())
		await turn_page(KEY_LEFT)
	for i in 4:
		await turn_page(KEY_RIGHT)
	await tap(KEY_B)
	ok("B closes it", not book.open)
	await tap(KEY_RIGHT)
	same("closed it does not turn", book.spread, 4)
	await tap(KEY_B)
	same("and opens it where it was", [book.open, book.spread], [true, 4])


func test_the_book_goes_away_for_everything_else() -> void:
	var book: Node3D = quest.book
	await tap(KEY_J)
	ok("for the journal", quest.journal.visible and not book.open)
	await tap(KEY_B)
	ok("which keeps B to itself", not book.open)
	await tap(KEY_J)
	await tap(KEY_B)
	main.menu.open = true
	await frames(3)
	ok("for the menu", not book.open)
	await tap(KEY_B)
	ok("in which it stays away", not book.open)
	main.menu.open = false
	main.menu.typing = true
	await tap(KEY_B)
	ok("nor while one writes", not book.open)
	main.menu.typing = false
	await tap(KEY_B)
	await stand(quest.place("tablet") + Vector3(0, 0.05, 1.3))
	await look_at_(quest.place("tablet") + Vector3.UP * 1.09)
	await tap(KEY_E)
	ok("and for what one reads with E", quest.hud.card.visible and not book.open)
	await tap(KEY_B)
	ok("B lays that page aside", book.open and not quest.hud.card.visible)
	quest.hud.say("A line over the book.")
	await frames(3)
	var row: Rect2 = quest.hud.lines.get_global_rect()
	ok("what is said stands over the pages, not on them", row.position.y >= 0.0 and row.end.y < 480.0)  # of 1080; the book begins at 590
	ok("and the row of keys is gone", not walker.note.visible)
	ok("the stone has begun the journey", await until(func() -> bool: return quest.snap.stage == "tablet"))
	same("no page was turned by it", book.spread, 4)
	ok(
		"but what is to be done is new, and leads to the survey stone and Veyrath",
		"survey stone" in quest.task() and "Veyrath" in quest.task() and quest.task() in book.written()
	)
	for i in 3:
		await turn_page(KEY_LEFT)
	same("the cuts of the stone are drawn there now, in their groups", book.now.drawing.measure(), [["W", [8, 4, 7]], ["N", [0, 3, 2]]])
	ok("but never as a number", "847" not in book.written() and "032" not in book.written())


func test_the_bookmark_after_a_new_start() -> void:
	await begin("book.json")
	var book: Node3D = quest.book
	same("closed at first, and still one's own", [book.open, quest.snap.mine.book], [false, true])
	await tap(KEY_B)
	same("it opens at the same page", book.spread, 1)
	main.menu.kept.calm = true
	await tap(KEY_RIGHT)
	same("with little motion the page is simply another", [book.spread, book.turning < 0.0], [2, true])
	main.menu.kept.calm = false
	main.menu.kept.large = true
	for i in 10:
		book.show_spread(i)
		await frames(2)
		ok("large letters fit on page %d" % (i + 1), book.fits())
	main.menu.kept.large = false
	await begin("late.json", "dunes")
	await tap(KEY_B)
	same("without a bookmark it opens where one is on the way", book_page(), "footsteps")


func book_page() -> String:
	return quest.State.quest.book.pages[quest.book.spread]


func test_nothing_is_left_of_the_levers() -> void:
	ok("nowhere in the scene", quest.find_children("*lever*", "", true, false).is_empty())
	for f: String in ["strings.json", "quest.json", "state.gd", "desert.gd"]:
		var text := FileAccess.get_file_as_string("res://remembrance/" + f).to_lower()
		if f == "state.gd":
			text = text.replace("p.levers", "").replace("a_player.levers", "").replace('"levers"', "").replace("four levers", "")
		ok("nor in " + f, not "lever" in text and not "four handles" in text)


func test_down_the_stair_and_up_again_twenty_times() -> void:
	await begin("hall.json", "hall")
	same("the door is open", quest.snap.get("seal_open"), true)
	var faults := []
	var was := {"p": Vector3.INF}
	var watch := func() -> void:
		var p := walker.position
		var before: Vector3 = was.p
		was.p = p
		if before.distance_to(p) < 100.0 and p.y - before.y > 0.45:
			faults.append("lifted from %.2v to %.2v" % [before, p])
		if p.y < (-0.2 if main.space_at(p) == 3 else quest.place("solar_seal").y - 2.27):
			faults.append("fell at %.2v" % p)
	var middle: Vector3 = main.SANCTUARY
	await stand(by_seal(0.0, 6.15))
	physics_frame.connect(watch)
	for i in 20:
		var x := 0.5 * sin(i * 2.4)  # not always on the same line, and every other time at a run
		press(KEY_SHIFT, i % 2 == 1)
		if not await go(by_seal(x, -3.35)) or main.space_at(walker.position) != 3:
			faults.append("round %d: did not come down, stands at %.2v" % [i, walker.position])
			break
		if not await go(middle + Vector3(x, 0, 0)):
			faults.append("round %d: did not come into the room, stands at %.2v" % [i, walker.position])
			break
		if not await go(middle + Vector3(x, 0, 9)) or main.space_at(walker.position) != 2:
			faults.append("round %d: did not get out, stands at %.2v" % [i, walker.position])
			break
		if not await go(by_seal(x, 6.15)):
			faults.append("round %d: did not come up, stands at %.2v" % [i, walker.position])
			break
	press(KEY_SHIFT, false)
	physics_frame.disconnect(watch)
	same("nobody fell, was lifted or got stuck", faults.slice(0, 6), [])
	var over: float = walker.position.y - main.ground_at(walker.position.x, walker.position.z)
	ok("in the end one stands on the sand (%.2f m)" % over, absf(over) < 0.12 and walker.collision_mask == 1 | main.ROCK | main.THINGS)


func test_who_is_seen_in_the_sanctuary() -> void:
	main.pattern = Doll.new()
	await stand(main.SANCTUARY + Vector3(0, 0.05, 0))
	await until(func() -> bool: return quest.snap.has("members"))
	quest.snap.members = PackedInt32Array([1, 5])
	var here: Vector3 = main.SANCTUARY + Vector3(1, 0, -2)
	for i in 3:
		main.friends.moved(5, 100 + i * 50, here, 0.0, 0.0, 0, Vector3.ZERO)
		main.friends.moved(6, 100 + i * 50, here, 0.0, 0.0, 0, Vector3.ZERO)
		main.friends.moved(7, 100 + i * 50, Vector3(1, 9, 2), 0.0, 0.0, 0, Vector3.ZERO)
		await frames(3)
	var seen := [5, 6, 7].map(func(id: int) -> bool: return main.friends.all[id].node.visible)
	same("one of the same run, not one of another, nobody in the highland", seen, [true, false, false])
	ok("nor heard", main.friends.head(6).distance_to(here) > 1000.0)
	for id in [5, 6, 7]:
		main.friends.drop(id)
	main.pattern.free()
	main.pattern = null


func test_whoever_leaves_the_run_down_there_stands_outside() -> void:
	quest.leave_run()
	ok("the run is left", await until(func() -> bool: return quest.snap.id == ""))
	await frames(30)
	var p := walker.position
	same("back in the desert", main.space_at(p), 2)
	ok("at the door, on the sand", absf(p.x - quest.place("solar_seal").x) < 2.0 and absf(p.y - main.ground_at(p.x, p.z)) < 0.12)
	ok("the clues stay", "noon_riddle" in quest.snap.mine.clues)


func test_whoever_stands_in_the_box_when_it_closes_stands_outside() -> void:
	await begin("shut.json", "hall")
	await stand(by_seal(0.0, 6.15))
	ok("down to its foot", await go(by_seal(0.0, -0.15)))
	ok("under the sand", walker.position.y < quest.place("solar_seal").y - 1.67)
	quest.leave_run()
	await until(func() -> bool: return quest.snap.id == "")
	await frames(30)
	var p := walker.position
	ok("stands on the sand", absf(p.y - main.ground_at(p.x, p.z)) < 0.12)
