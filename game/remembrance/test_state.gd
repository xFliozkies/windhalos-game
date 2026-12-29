extends SceneTree
# The rules of Remembrance without a picture: every function test_* plays a small story and says what must come out.
# uv run play.py remembrance
const State := preload("state.gd")
const A := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const B := "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
const C := "cccccccccccccccccccccccccccccccc"
const D := "dddddddddddddddddddddddddddddddd"
var fails := 0
var q: State
var here := {}  # who is in the world, and where
var heard := []  # all events
var sky := {}  # the sun as the host sees it, see at_hour(); {}: nobody knows it, and then there is no light

const LEAF := {3: "leaf_village", 4: "leaf_shard"}  # each board is one leaf of the door
const KEY := {3: "picture", 4: "inscription"}


func path_of(side: int) -> Array:  # the stones one has to push, from the first look on
	var path := []
	State.Slides.scramble(side, 18 if side == 3 else 36, path)
	return path


func solve(t: String, side: int) -> void:  # stone after stone, at its leaf
	for index: int in path_of(side):
		act(t, "slide", {"side": side, "before": q.run_of(t)[KEY[side]], "index": index}, LEAF[side])


func test_saved_boards() -> void:
	to_seal(A)
	for side in [3, 4]:
		var key: String = KEY[side]
		var first := true
		for index: int in path_of(side):
			var args := {"side": side, "before": see(A).get(key), "index": index}
			same("slide", act(A, "slide", args, LEAF[side]), "ok")
			if first:
				same("stale move", act(A, "slide", args, LEAF[side]), "bad_args")
				var saved: String = see(A)[key]
				q = State.from_dict(JSON.parse_string(JSON.stringify(q.to_dict())))
				same("saved board", see(A)[key], saved)
				first = false
		same("restored board", q.run_of(A)[key], State.Slides.pack(State.Slides.solved(side)))


func test_no_board_away_from_the_door() -> void:
	to_water(A)
	var push := {"side": 3, "before": "", "index": path_of(3)[0]}
	for place: String in ["oasis", "sun_dial", "leaf_village"]:
		same("before the mirrors no stone moves: " + place, act(A, "slide", push, place), "too_early")
	same("the water needs no board", act(A, "inspect_oasis", {}, "oasis"), "ok")
	same("nor does the split rock", act(A, "inspect_canyon", {}, "reading_stone"), "ok")
	same("nor does a mirror", act(A, "adjust_obelisk", aim("moon"), "obelisk_moon"), "too_dark")
	ok("no board goes over the net yet", not see(A).has("picture") and not see(A).has("inscription"))

	fresh([A])
	to_seal(A)
	for place: String in ["oasis", "sun_dial", "obelisk_moon", "stair_foot"]:
		same("at the door only, not here: " + place, act(A, "slide", push, place), "too_far")
	same("both boards are told now", [see(A).get("picture"), see(A).get("inscription")], ["", ""])
	same("at the leaf it moves", act(A, "slide", push, "leaf_village"), "ok")


func test_first_the_village_then_the_shard() -> void:
	to_seal(A)
	var early := {"side": 4, "before": "", "index": path_of(4)[0]}
	same("the right leaf is dead stone", act(A, "slide", early, "leaf_shard"), "too_early")
	solve(A, 3)
	same("one picture opens nothing", [see(A).stage, see(A).seal_open, count("seal_opened")], ["seal", false, 0])
	same("it is finished for ever", act(A, "slide", {"side": 3, "before": see(A).picture, "index": 5}, "leaf_village"), "again")
	same("nor does a reset break it", act(A, "slide", {"side": 3, "before": see(A).picture, "reset": true}), "again")
	same("now the right one lives", act(A, "slide", early, "leaf_shard"), "ok")
	same("and begins anew", act(A, "slide", {"side": 4, "before": see(A).inscription, "index": -1, "reset": true}), "ok")
	same("as it was", see(A).inscription, State.Slides.pack(State.Slides.initial(4)))
	same("nobody turns a dial any more", [act(A, "set_sundial", {"minutes": 1050}, "sun_dial"), see(A).stage], ["bad_action", "seal"])
	solve(A, 4)
	same("both pictures do", [see(A).stage, see(A).seal_open, count("seal_opened")], ["hall", true, 1])
	ok("then no board goes over the net", not see(A).has("picture") and not see(A).has("inscription"))


func test_two_push_at_one_leaf() -> void:
	come(B)
	to_seal(A)
	q.run_of(A).members.append(B)
	q.member_of[B] = q.run_of(A).id
	at(B, "leaf_village")
	var path := path_of(3)
	same("one pushes", act(A, "slide", {"side": 3, "before": "", "index": path[0]}, "leaf_village"), "ok")
	same("the other sees the same stones", see(B).picture, see(A).picture)
	same("who still had the old ones before the eye is refused", act(B, "slide", {"side": 3, "before": "", "index": path[0]}), "bad_args")
	same("then pushes too", act(B, "slide", {"side": 3, "before": see(B).picture, "index": path[1]}), "ok")
	same("and is seen", see(A).picture, see(B).picture)


func test_whoever_solved_a_board_before_there_was_a_door() -> void:  # old saves: at the oasis and at the mirrors
	var village := State.Slides.pack(State.Slides.solved(3))
	var shard := State.Slides.pack(State.Slides.solved(4))
	var load_ := func(change: Dictionary) -> void:
		var d: Dictionary = JSON.parse_string(JSON.stringify(q.to_dict()))
		d.runs[q.member_of[A]].merge(change, true)
		q = State.from_dict(d)
	to_court(A)
	load_.call({"picture": village})
	turn_mirrors(A)
	same("the village is still whole at the door", [see(A).stage, see(A).picture], ["seal", village])
	same("only the shard is left", act(A, "slide", {"side": 4, "before": "", "index": path_of(4)[0]}, "leaf_shard"), "ok")

	fresh([A])
	to_court(A)
	load_.call({"picture": village, "inscription": shard})
	turn_mirrors(A)
	same("both whole: the last mirror opens the door", [see(A).stage, see(A).seal_open, count("seal_opened")], ["hall", true, 1])

	fresh([A])
	to_seal(A)
	load_.call({"picture": village, "inscription": shard})
	same("saved while it waited for the hour: the door is open", [see(A).stage, see(A).seal_open], ["hall", true])

	fresh([A])
	to_seal(A)
	load_.call({"picture": "412536708"})
	same("a half finished one goes on", see(A).picture, "412536708")


func test_slides() -> void:
	var slides := preload("res://remembrance/slides.gd")
	for side in [3, 4]:
		var path := []
		var cells: Array = slides.scramble(side, 32, path)
		var replay := slides.unpack(slides.pack(cells), side)
		for move in path:
			slides.shift(replay, side, move)
		same("legal path to solution", replay, slides.solved(side))
		same("shuffled", cells != slides.solved(side), true)
		var began: Array = slides.initial(side)
		var mine: Array = slides.initial(side)
		slides.shift(mine, side, mine.find(0) - 1 if mine.find(0) % side else mine.find(0) + 1)
		same(
			"a stone moved in one copy moves in no other",
			[mine != began, slides.initial(side)],
			[true, slides.scramble(side, 18 if side == 3 else 36)]
		)
		same("fixed seed", cells, slides.scramble(side, 32))
		var copy := cells.duplicate()
		copy.sort()
		same("all tiles", copy, range(side * side))
		same("no wrapping", slides.adjacent(side, side - 1, side), false)
		for index in cells.size():
			var after := cells.duplicate()
			if slides.shift(after, side, index):
				slides.shift(after, side, cells.find(0))
				same("reversible move", after, cells)


func _initialize() -> void:
	for m: Dictionary in get_method_list():
		if m.name.begins_with("test_"):
			fresh([A])
			print(m.name.trim_prefix("test_").replace("_", " "))
			call(m.name)
	print("All good." if fails == 0 else "%d faults." % fails)
	quit(0 if fails == 0 else 1)


func ok(what: String, good: bool) -> void:
	fails += 0 if good else 1
	print("  %s  %s" % ["pass" if good else "FAIL", what])


func same(what: String, is_: Variant, must: Variant) -> void:
	ok(what if is_ == must else "%s: is %s, must be %s" % [what, is_, must], is_ == must)


func fresh(who: Array) -> void:
	q = State.new()
	here = {}
	heard = []
	sky = {}
	for t: String in who:
		come(t)


func come(t: String, rewarded := false) -> void:
	here[t] = {"id": "abcd".find(t[0]) + 1, "at": Vector3.ZERO}
	q.apply(t, "hello", {"rewarded": rewarded}, here)


func gone(t: String) -> void:
	here.erase(t)
	q.apply(t, "disconnect", {}, here)


func at(t: String, place: String) -> void:
	here[t].at = State.place(place)


func act(t: String, action: String, args := {}, place := "") -> String:
	if action == "examine_tablet" and place == "tablet" and q.run_of(t).is_empty():
		act(t, "take_book", {}, "lectern")
	if place != "":
		at(t, place)
	var r := q.apply(t, action, args, here, sky)
	for id: String in r.news:
		heard.append_array(r.news[id])
	return r.code


func wait(seconds: float) -> void:
	for i in roundi(seconds * 10.0):
		var news := q.tick(0.1, here, sky)
		for id: String in news:
			heard.append_array(news[id])


func see(t: String) -> Dictionary:
	var s := q.snapshot(t, here)
	if s.has("members"):
		s.members = Array(s.members)
		for p: String in s.get("plates", {}):
			s.plates[p].live = Array(s.plates[p].live)
	return s


func count(what: String) -> int:
	return heard.filter(func(e: Dictionary) -> bool: return e.what == what).size()


# ---- the way through, up to a stage. The answers stand here as the brief of the quest gives them, not read from quest.json
func to_veyrath(t: String) -> void:
	act(t, "examine_tablet", {}, "tablet")


func to_dunes(t: String) -> void:
	to_veyrath(t)
	for f: String in ["left", "center", "right"]:
		act(t, "take_fragment", {"fragment": f}, "fragment_" + f)
	for f: String in ["left", "center", "right"]:
		act(t, "place_fragment", {"fragment": f, "slot": f}, "elder_table")


func to_water(t: String) -> void:  # from cairn to cairn behind the guide
	to_dunes(t)
	for i in 6:
		act(t, "request_gust", {"marker": i}, "marker_%d" % i)
		act(t, "reach_cairn", {"cairn": i + 1}, "marker_%d" % (i + 1) if i < 5 else "bank")


func to_court(t: String) -> void:
	to_water(t)
	act(t, "inspect_oasis", {}, "oasis")
	act(t, "inspect_canyon", {}, "reading_stone")


func to_seal(t: String) -> void:
	to_court(t)
	turn_mirrors(t)


# The sky as the game draws it: 15 degrees an hour, over the east, 78.7 degrees high at noon and then in the south (land/ground.py, SUN)
func at_hour(h: float) -> Dictionary:
	var a := deg_to_rad((h - 6.0) * 15.0)
	return {"hour": h, "to": Vector3(cos(a), sin(a) * 0.980581, sin(a) * 0.196116)}


# Where the middle of a mirror and of its cup are, from the measures of the models: a plinth of 8 cm, the axis 1.66 m over the foot, the cup 1.53 m, its face 11.8 cm before the axis
func pivot(which: String) -> Vector3:
	return State.place("obelisk_" + which) + Vector3(0, 1.74, 0)


func cup(which: String) -> Vector3:
	var turn := deg_to_rad(State.quest.places["cup_" + which].turn)
	return State.place("cup_" + which) + Vector3(sin(turn) * 0.118, 1.61, cos(turn) * 0.118)


func aim(which: String, hour := 12.0, to := Vector3.INF) -> Dictionary:  # half way between the sun and where the light shall go
	var way := ((cup(which) if to == Vector3.INF else to) - pivot(which)).normalized()
	var n: Vector3 = (at_hour(hour).to + way).normalized()
	return {"which": which, "yaw": rad_to_deg(atan2(n.x, n.z)), "pitch": rad_to_deg(asin(n.y))}


func turn(which: String, hour := 12.0, to := Vector3.INF) -> String:
	return act(A, "adjust_obelisk", aim(which, hour, to), "obelisk_" + which)


func caught(t := A) -> Array:
	return ["moon", "star", "sun"].filter(func(w: String) -> bool: return see(t).obelisks[w].latched)


func turn_mirrors(t: String) -> void:
	var before := sky
	sky = at_hour(12.0)
	for w: String in ["moon", "star", "sun"]:
		act(t, "adjust_obelisk", aim(w), "obelisk_" + w)
		wait(0.5)
	sky = before


func to_hall(t: String) -> void:
	to_seal(t)
	solve(t, 3)
	solve(t, 4)


func to_echo(t: String) -> void:
	to_hall(t)
	var order := ["spring", "kingdom", "fracture", "burial"]
	for i in 4:
		act(t, "swap_murals", {"mural": order[i], "slot": i}, "mural_%d" % i)


func leave_three(t: String) -> void:
	for p: String in ["moon", "star", "sun"]:
		act(t, "step_plate", {"plate": p, "occupied": true}, "plate_" + p)
		act(t, "leave_echo", {"plate": p})
		act(t, "step_plate", {"plate": p, "occupied": false})


func to_trial(t: String) -> void:
	to_echo(t)
	leave_three(t)
	act(t, "step_plate", {"plate": "water", "occupied": true}, "plate_water")
	wait(1.5)


func true_slot(t: String) -> int:  # found the way a player finds it: by what is seen in the room
	at(t, "shards")
	return roundi(log(see(t).get("reflect_mask", 0)) / log(2.0))


func test_alone_from_the_first_to_the_last_stage() -> void:
	same("no remote books", act(A, "read_volume", {"volume": "1"}, "oasis"), "too_far")
	for book in ["3", "2", "1", "2"]:
		same("read a volume", act(A, "read_volume", {"volume": book}, "library"), "ok")
	same("one copy per volume", see(A).mine.books, ["3", "2", "1"])
	same("the tablet can be read", act(A, "examine_tablet", {}, "tablet"), "ok")
	same("then the way is known", [see(A).stage, see(A).mine.clues], ["tablet", ["coord_147w_032n"]])
	for f: String in ["left", "center", "right"]:
		same("the piece %s is found" % f, act(A, "take_fragment", {"fragment": f}, "fragment_" + f), "ok")
	same("Veyrath is reached", see(A).stage, "veyrath")
	for f: String in ["left", "center", "right"]:
		same("the piece %s fits" % f, act(A, "place_fragment", {"fragment": f, "slot": f}, "elder_table"), "ok")
	same("the tablet is whole", [see(A).stage, see(A).mine.clues[-1]], ["dunes", "noon_riddle"])
	same("nobody goes ahead from a later stone", act(A, "request_gust", {"marker": 5}, "marker_5"), "too_early")
	for i in 6:
		same("the guide is called at stone %d" % i, act(A, "request_gust", {"marker": i}, "marker_%d" % i), "ok")
		same("and followed to the next", act(A, "reach_cairn", {"cairn": i + 1}, "marker_%d" % (i + 1) if i < 5 else "bank"), "ok")
	same("the oasis shows its picture", act(A, "inspect_oasis", {}, "oasis"), "ok")
	same("the order is known", [see(A).stage, see(A).mine.clues[-1]], ["oasis", "order_moon_star_sun"])
	same("the split rock shows the way on", act(A, "inspect_canyon", {}, "reading_stone"), "ok")
	same("into the court", [see(A).stage, see(A).canyon_seen], ["court", true])
	sky = at_hour(12.0)
	for w: String in ["moon", "star", "sun"]:
		same("noon in the mirror of the " + w, turn(w), "ok")
		wait(0.5)
	sky = {}
	same("the door waits for its pictures", [see(A).stage, see(A).seal_open], ["seal", false])
	solve(A, 3)
	solve(A, 4)
	same("the door is open", [see(A).stage, see(A).seal_open], ["hall", true])
	same("one goes down", act(A, "enter_sanctuary", {}, "stair_foot"), "ok")
	ok("the paintings hang in a wrong order", see(A).murals != ["spring", "kingdom", "fracture", "burial"])
	var order := ["spring", "kingdom", "fracture", "burial"]
	for i in 4:
		act(A, "swap_murals", {"mural": order[i], "slot": i}, "mural_%d" % i)
	same("the sun door is open", [see(A).stage, see(A).hall_open], ["echo", true])
	leave_three(A)
	same("three echoes hold three plates", see(A).plates.values().map(func(p: Dictionary) -> int: return p.echo), [1, 1, 1, 0])
	same("the player stands on the fourth", act(A, "step_plate", {"plate": "water", "occupied": true}, "plate_water"), "ok")
	wait(1.0)
	same("a second is not long enough", see(A).echo_solved, false)
	wait(0.4)
	same("a little later it is", [see(A).stage, see(A).echo_solved], ["trial", true])
	same("the true shard is under this one", act(A, "inspect_shard", {"slot": true_slot(A)}, "shard_%d" % true_slot(A)), "ok")
	same("the mirages are gone", [see(A).stage, see(A).mirage_cleared], ["guardian", true])
	same("no reward before the gift", see(A).mine.rewarded, false)
	same("the guardian gives", act(A, "finish_guardian", {}, "guardian"), "ok")
	same("the shard is there", [see(A).stage, see(A).mine.rewarded, q.has_shard(A, "remembrance")], ["kingdom", true, true])
	same("into the kingdom", act(A, "visit_kingdom", {}, "kingdom_gate"), "ok")
	same("back to the present", act(A, "return_present", {}, "return_arch"), "ok")
	same("up the stair", act(A, "exit_sanctuary", {}, "stair_up"), "ok")
	same("and once more from the oasis", act(A, "visit_kingdom", {}, "oasis"), "ok")
	same("one reward in all", count("reward"), 1)


func test_wrong_answers_teach_and_take_nothing() -> void:
	to_veyrath(A)
	act(A, "take_fragment", {"fragment": "left"}, "fragment_left")
	same("a piece nobody has found", act(A, "place_fragment", {"fragment": "right", "slot": "right"}, "elder_table"), "not_found")
	same("a piece in the wrong place", act(A, "place_fragment", {"fragment": "left", "slot": "right"}), "wrong_fragment")
	same("it is still in the hand", see(A).fragments.left, "found")
	same("and then it fits", act(A, "place_fragment", {"fragment": "left", "slot": "left"}), "ok")

	fresh([A])
	to_water(A)
	act(A, "inspect_oasis", {}, "oasis")
	act(A, "inspect_canyon", {}, "reading_stone")
	sky = at_hour(12.0)
	same("a mirror turned past", act(A, "adjust_obelisk", {"which": "moon", "yaw": 300, "pitch": 4}, "obelisk_moon"), "not_aligned")
	same("it stays where it was turned to", see(A).obelisks.moon, {"yaw": 300.0, "pitch": 4.0, "latched": false})
	same("the star before the moon", turn("star"), "wrong_order")
	wait(1.0)
	same("which wakes nothing", caught(), [])
	same("the moon", turn("moon"), "ok")
	wait(0.5)
	same("now the star, which waited where it was", caught(), ["moon"])
	wait(0.5)
	same("follows by itself", caught(), ["moon", "star"])
	same("a finished mirror does not turn", act(A, "adjust_obelisk", {"which": "moon", "yaw": 0, "pitch": 0}, "obelisk_moon"), "again")

	fresh([A])
	to_hall(A)
	var first: String = see(A).murals[0]
	var third: String = see(A).murals[2]
	act(A, "swap_murals", {"mural": first, "slot": 2}, "mural_1")
	same("two paintings change their places", [see(A).murals[0], see(A).murals[2]], [third, first])
	same("said twice it is done once", [act(A, "swap_murals", {"mural": first, "slot": 2}), see(A).murals[2]], ["again", first])


func test_the_echo_chamber_forgives() -> void:
	to_echo(A)
	act(A, "step_plate", {"plate": "moon", "occupied": true}, "plate_moon")
	same("the second plate is the star, not the sun", act(A, "step_plate", {"plate": "sun", "occupied": true}, "plate_sun"), "wrong_plate")
	same("the right beginning is kept", [see(A).echo_step, see(A).hall_open], [1, true])
	same("going on at once", act(A, "step_plate", {"plate": "star", "occupied": true}, "plate_star"), "ok")
	same("a plate counts once", [act(A, "step_plate", {"plate": "star", "occupied": true}), see(A).echo_step], ["again", 2])
	same("nobody stands on two", see(A).plates.values().map(func(p: Dictionary) -> int: return p.live.size()), [0, 1, 0, 0])
	act(A, "step_plate", {"plate": "star", "occupied": false})
	same("coming back to it is no mistake", [act(A, "step_plate", {"plate": "star", "occupied": true}), see(A).echo_step], ["ok", 2])
	same("an echo is left", act(A, "leave_echo", {"plate": "star"}), "ok")
	same("one is enough for a plate", act(A, "leave_echo", {"plate": "star"}), "again")
	same("none where one does not stand", act(A, "leave_echo", {"plate": "sun"}), "not_there")
	at(A, "plate_moon")
	wait(0.2)
	same("who walks away stands there no more, the echo does", see(A).plates.star, {"live": [], "echo": 1})
	same("an echo is sent away", [act(A, "dismiss_echo", {"plate": "star"}), see(A).plates.star.echo], ["ok", 0])
	same("twice changes nothing", act(A, "dismiss_echo", {"plate": "star"}), "again")
	act(A, "step_plate", {"plate": "sun", "occupied": true}, "plate_sun")
	act(A, "leave_echo", {"plate": "sun"})
	act(A, "step_plate", {"plate": "water", "occupied": true}, "plate_water")
	same("four in all", see(A).echo_step, 4)
	wait(3.0)
	same("the order alone is not enough, all four must be held", see(A).echo_solved, false)
	act(A, "leave_echo", {"plate": "water"})
	act(A, "step_plate", {"plate": "star", "occupied": true}, "plate_star")
	act(A, "leave_echo", {"plate": "star"})
	act(A, "step_plate", {"plate": "moon", "occupied": true}, "plate_moon")
	same("three echoes each", act(A, "leave_echo", {"plate": "moon"}), "no_more_echoes")
	wait(1.0)
	act(A, "step_plate", {"plate": "moon", "occupied": false})
	wait(0.3)
	act(A, "step_plate", {"plate": "moon", "occupied": true})
	wait(1.0)
	same("the time of holding begins again", see(A).echo_solved, false)
	at(A, "hall_door")
	here[A].at.z += 5.0
	wait(0.2)
	same(
		"whoever leaves the room takes the echoes along", see(A).plates.values().any(func(p: Dictionary) -> bool: return p.echo != 0), false
	)
	same("the reset clears the room", [act(A, "reset_echo", {}, "echo_reset"), see(A).echo_step, see(A).hall_open], ["ok", 0, true])
	same("twice changes nothing", act(A, "reset_echo"), "again")
	leave_three(A)
	act(A, "clear_echoes")
	same("all echoes at once", see(A).plates.moon.echo, 0)
	leave_three(A)
	act(A, "step_plate", {"plate": "water", "occupied": true}, "plate_water")
	wait(1.5)
	same("and it can still be solved", see(A).stage, "trial")


func test_two_and_four_players() -> void:
	for many: int in [2, 4]:
		fresh([A, B, C, D].slice(0, many))
		var all: Array = here.keys()
		to_echo_together(all)
		same("%d players are one run" % many, see(A).members, range(1, many + 1))
		var plates := ["moon", "star", "sun", "water"]
		for i in 4:
			var t: String = all[i % many]
			act(t, "step_plate", {"plate": plates[i], "occupied": true}, "plate_" + plates[i])
			if i + many < 4:
				act(t, "leave_echo", {"plate": plates[i]})
		wait(1.5)
		same("%d players hold the four plates" % many, see(B).stage, "trial")
		var slot := true_slot(B)
		act(B, "inspect_shard", {"slot": slot}, "shard_%d" % slot)
		act(B, "finish_guardian", {}, "guardian")
		same("everybody has the shard", all.all(func(t: String) -> bool: return see(t).mine.rewarded), true)
		same("each of them once", count("reward"), many)


func to_echo_together(all: Array) -> void:
	for t: String in all:
		act(t, "examine_tablet", {}, "tablet")
	to_echo(all[0])


func test_somebody_goes_while_standing_on_a_plate() -> void:
	fresh([A, B])
	to_echo_together([A, B])
	act(B, "step_plate", {"plate": "moon", "occupied": true}, "plate_moon")
	act(A, "step_plate", {"plate": "star", "occupied": true}, "plate_star")
	act(A, "leave_echo", {"plate": "star"})
	act(B, "leave_echo", {"plate": "moon"})
	gone(B)
	same("the plate is free", see(A).plates.moon, {"live": [], "echo": 0})
	same("what was right stays", [see(A).echo_step, see(A).members], [2, [1]])
	act(A, "step_plate", {"plate": "sun", "occupied": true}, "plate_sun")
	act(A, "leave_echo", {"plate": "sun"})
	act(A, "step_plate", {"plate": "water", "occupied": true}, "plate_water")
	act(A, "leave_echo", {"plate": "water"})
	wait(2.0)
	same("nobody unseen holds the plate of the one who went", see(A).echo_solved, false)
	act(A, "step_plate", {"plate": "moon", "occupied": true}, "plate_moon")
	wait(1.5)
	same("the other one finishes alone", see(A).stage, "trial")
	come(B)
	same("and who comes back finds it so", [see(B).stage, see(B).members], ["trial", [1, 2]])


func test_coming_late_and_other_runs() -> void:
	fresh([A, B, C])
	to_veyrath(A)
	act(A, "take_fragment", {"fragment": "left"}, "fragment_left")
	at(A, "tablet")
	act(B, "examine_tablet", {}, "tablet")
	same("whoever reads it beside a friend joins", [see(B).id == see(A).id, see(B).fragments.left], [true, "found"])
	at(A, "elder_table")
	at(B, "elder_table")
	act(C, "examine_tablet", {}, "tablet")
	ok("whoever is alone has an own run", see(C).id != see(A).id and see(C).fragments.left == "hidden")
	to_hall(A)
	var was := see(C)
	same("the other run has not moved", [was.stage, was.seal_open, was.members], ["tablet", false, [3]])
	same("the other run cannot use our stair", act(C, "enter_sanctuary", {}, "stair_foot"), "too_early")
	at(A, "tablet")
	same("a member stays in the own run", [act(C, "examine_tablet", {}, "tablet"), see(C).id == was.id], ["again", true])
	act(C, "leave_run")
	same("leaving", [see(C).stage, see(C).mine.clues], ["idle", ["coord_147w_032n"]])
	same("leaving twice", act(C, "leave_run"), "again")
	act(C, "examine_tablet")
	ok("nobody drops into a run that is far ahead", see(C).id != see(A).id)
	act(B, "leave_run")
	same("who leaves takes nothing from the others", [see(A).stage, see(A).members], ["hall", [1]])


func test_the_reward_comes_once() -> void:
	fresh([A, B])
	to_echo_together([A, B])
	leave_three(A)
	act(A, "step_plate", {"plate": "water", "occupied": true}, "plate_water")
	wait(1.5)
	var slot := true_slot(A)
	at(A, "shard_%d" % slot)
	at(B, "shard_%d" % slot)
	var both := [act(A, "inspect_shard", {"slot": slot}), act(B, "inspect_shard", {"slot": slot})]
	same("two choose in the same moment, one opens it", [both, count("true_shard")], [["ok", "again"], 1])
	both = [act(A, "finish_guardian", {}, "guardian"), act(B, "finish_guardian", {}, "guardian")]
	same("both have looked to the end", [both, count("reward")], [["ok", "again"], 2])
	act(A, "leave_run")
	heard.clear()
	to_trial(A)
	same("a new run begins after the first", [see(A).stage, see(A).mine.rewarded, see(A).mine.finished], ["trial", true, false])
	slot = true_slot(A)
	act(A, "inspect_shard", {"slot": slot}, "shard_%d" % slot)
	act(A, "finish_guardian", {}, "guardian")
	same("it brings no second shard", [see(A).mine.finished, count("reward"), q.players[A].shards], [true, 0, ["remembrance"]])
	same("both runs are in the history", q.players[A].finished.size(), 2)
	come(C, true)
	to_trial(C)
	slot = true_slot(C)
	act(C, "inspect_shard", {"slot": slot}, "shard_%d" % slot)
	act(C, "finish_guardian", {}, "guardian")
	same("nor for one who has it from another world", [see(C).stage, count("reward")], ["kingdom", 0])


func test_the_true_shard_is_a_secret() -> void:
	fresh([A, B])
	act(A, "examine_tablet", {}, "tablet")
	act(B, "examine_tablet", {}, "tablet")
	var loud := []
	var listen := func() -> void:
		for t: String in [A, B]:
			loud.append(var_to_str(see(t)))
	to_echo(A)
	listen.call()
	leave_three(A)
	act(A, "step_plate", {"plate": "water", "occupied": true}, "plate_water")
	listen.call()
	wait(1.5)
	listen.call()
	loud.append(var_to_str(heard))
	var text := "\n".join(loud)
	ok("before the room nobody hears of it", not text.contains("pedestal") and not text.contains("reflect_mask"))
	ok("no token is in it", not text.contains(A) and not text.contains(B))
	at(A, "shards")
	var news := q.tick(0.1, here)
	same("who comes into the room is told", news.keys(), [see(A).id])
	ok("only there one sees it", see(A).has("reflect_mask") and not see(B).has("reflect_mask"))
	var slot := true_slot(A)
	same("a false one", act(A, "inspect_shard", {"slot": (slot + 1) % 7}, "shard_%d" % ((slot + 1) % 7)), "false_shard")
	same("costs nothing", [see(A).stage, see(A).reflect_mask], ["trial", 1 << slot])
	same("and what was seen stays in the room", heard[-1].room, "trial")
	same("then the true one", act(A, "inspect_shard", {"slot": slot}, "shard_%d" % slot), "ok")
	ok("afterwards the mark is gone", not see(A).has("reflect_mask"))
	var seen := {}
	for i in 700:
		var s := State.new()
		s._me(A).book = true
		s.apply(A, "examine_tablet", {}, {A: {"id": 1, "at": State.place("tablet")}})
		var k: int = s.run_of(A).true_pedestal
		seen[k] = seen.get(k, 0) + 1
	same("every place can be the true one", range(7).all(func(k: int) -> bool: return seen.get(k, 0) > 50 and seen[k] < 160), true)


func test_the_ancient_book() -> void:
	at(A, "tablet")
	same("the stone says nothing without the book", act(A, "examine_tablet"), "too_early")
	same("sketch on site", act(A, "sketch", {"side": 3}, "wall_3"), "ok")
	same("cannot copy the opposite wall", act(A, "sketch", {"side": 4}), "too_far")
	same("nobody takes it from afar", act(A, "take_book", {}, "azhara"), "too_far")
	same("nor has it yet", see(A).mine.book, false)
	same("a lever is nothing one can do", act(A, "pull_lever", {"lever": 0}, "lectern"), "bad_action")
	same("it is taken from the lectern", [act(A, "take_book", {}, "lectern"), see(A).mine.book], ["ok", true])
	same("again changes nothing", act(A, "take_book"), "again")
	same("no volume is needed", see(A).mine.get("books", []), [])
	q = State.from_dict(JSON.parse_string(JSON.stringify(q.to_dict())))
	same("the book and the sketch after reload", [see(A).mine.book, see(A).mine.sketches], [true, 1])
	come(B)
	same("each takes an own one", [see(B).mine.book, act(B, "take_book", {}, "lectern")], [false, "ok"])
	at(A, "tablet")
	same("now the stone can be compared", act(A, "examine_tablet"), "ok")
	act(A, "leave_run")
	same("who leaves the journey keeps the book", see(A).mine.book, true)


func test_refused() -> void:
	same("a stranger", act_as(B, "examine_tablet", {}), "stranger")
	same("a word nobody knows", act(A, "win", {}), "bad_action")
	same("without a run", act(A, "take_fragment", {"fragment": "left"}, "fragment_left"), "no_run")
	same("too far from the tablet", act(A, "examine_tablet", {}, "azhara"), "too_far")
	here[A].erase("at")
	same("nobody knows where", act(A, "examine_tablet"), "too_far")
	to_veyrath(A)
	for a: String in [
		"request_gust",
		"reach_cairn",
		"inspect_oasis",
		"inspect_canyon",
		"adjust_obelisk",
		"slide",
		"enter_sanctuary",
		"swap_murals",
		"step_plate"
	]:
		same("too early: " + a, act(A, a), "too_early")
	for a: String in ["leave_echo", "dismiss_echo", "clear_echoes", "reset_echo", "inspect_shard", "finish_guardian", "visit_kingdom"]:
		same("too early: " + a, act(A, a, {}, "kingdom_gate"), "too_early")
	same("too far from a piece", act(A, "take_fragment", {"fragment": "left"}, "fragment_right"), "too_far")
	act(A, "leave_run")
	to_trial(A)
	at(A, "survey_stone")
	var far := {
		"place_fragment": {"fragment": "left", "slot": "left"},
		"request_gust": {"marker": 0},
		"reach_cairn": {"cairn": 6},
		"inspect_oasis": {},
		"inspect_canyon": {},
		"adjust_obelisk": {"which": "moon", "yaw": 0, "pitch": 0},
		"enter_sanctuary": {},
		"exit_sanctuary": {},
		"return_present": {},
		"swap_murals": {"mural": "spring", "slot": 1},
		"reset_echo": {},
		"inspect_shard": {"slot": 0},
	}
	for a: String in far:
		same("too far: " + a, act(A, a, far[a]), "too_far")
	var before := var_to_str(see(A))
	var bad := [
		["take_fragment", {"fragment": 3}],
		["take_fragment", {"fragment": "middle"}],
		["place_fragment", {"fragment": "left"}],
		["request_gust", {"marker": 6}],
		["request_gust", {"marker": "0"}],
		["reach_cairn", {"cairn": 7}],
		["reach_cairn", {"cairn": 0}],
		["reach_cairn", {"cairn": 1.0}],
		["adjust_obelisk", {"which": "moon", "yaw": NAN, "pitch": 0}],
		["adjust_obelisk", {"which": "moon", "yaw": INF, "pitch": 0}],
		["adjust_obelisk", {"which": "moon", "yaw": 0, "pitch": 80}],
		["adjust_obelisk", {"which": [], "yaw": 0, "pitch": 0}],
		["swap_murals", {"mural": "spring", "slot": 4}],
		["swap_murals", {"mural": null, "slot": 0}],
		["step_plate", {"plate": "moon", "occupied": 1}],
		["step_plate", {}],
		["leave_echo", {"plate": {}}],
		["dismiss_echo", {"plate": 1}],
		["inspect_shard", {"slot": 7}],
		["inspect_shard", {"slot": -1}],
		["inspect_shard", {"slot": "0"}],
	]
	same("nonsense", bad.filter(func(b: Array) -> bool: return act(A, b[0], b[1]) != "bad_args"), [])
	same("nothing of all that has changed the run", var_to_str(see(A)), before)


func act_as(t: String, action: String, args: Dictionary) -> String:
	return q.apply(t, action, args, here).code


# ---- the court and the sun
func test_only_the_sun_of_the_right_hour_wakes_a_cup() -> void:
	to_court(A)
	for h: float in [10.0 + 59.0 / 60.0, 13.0, 8.0, 15.0]:
		sky = at_hour(h)
		same("aimed without a fault at %.2f, and cold" % h, turn("moon", h), "wrong_hour")
		wait(3.0)
		same("nothing at %.2f" % h, caught(), [])
	for h: float in [0.0, 21.0, 4.0]:
		sky = at_hour(h)
		same("night at %d" % h, turn("moon", h), "too_dark")
		wait(3.0)
		same("nothing at %d" % h, caught(), [])
	sky = {}
	same("nobody knows the sun", turn("moon"), "too_dark")
	sky = at_hour(12.0)
	same("the same aim at noon", turn("moon"), "ok")
	wait(0.3)
	same("not at once", [caught(), count("obelisk")], [[], 0])
	wait(0.2)
	same("but when it has stayed", [caught(), count("obelisk")], [["moon"], 1])
	sky = at_hour(23.0)
	wait(1.0)
	same("a catch stays, also at night", caught(), ["moon"])


func test_the_window_from_edge_to_edge() -> void:
	for h: float in [11.0, 12.99]:
		fresh([A])
		to_court(A)
		sky = at_hour(h)
		for w: String in ["moon", "star", "sun"]:
			same("%s at %.2f" % [w, h], turn(w, h), "ok")
			wait(0.5)
		same("all three at %.2f wake the door" % h, [caught().size(), see(A).stage], [3, "seal"])


func test_a_guest_cannot_bring_the_sun() -> void:
	come(B)
	to_court(A)
	q.run_of(A).members.append(B)
	q.member_of[B] = q.run_of(A).id
	sky = at_hour(23.0)
	var lie := aim("moon")
	lie.merge({"hour": 12.0, "minutes": 720, "to": at_hour(12.0).to, "sun": at_hour(12.0), "aligned": true, "latched": true})
	same("the host's night counts", act(B, "adjust_obelisk", lie, "obelisk_moon"), "too_dark")
	wait(2.0)
	same("so nothing wakes", caught(), [])
	same("and nothing of it is kept", see(A).obelisks.moon.keys(), ["yaw", "pitch", "latched"])


func test_the_light_really_has_to_arrive() -> void:
	to_court(A)
	sky = at_hour(12.0)
	var side := Vector3(1, 0, 0)
	same("just inside the rim", turn("moon", 12.0, cup("moon") + Vector3.UP * 0.42), "ok")
	same("just beside it, below", turn("moon", 12.0, cup("moon") - Vector3.UP * 0.47), "not_aligned")
	same("just beside it, at the side", turn("moon", 12.0, cup("moon") + side * 0.50), "not_aligned")
	same("in the cup of another", turn("moon", 12.0, cup("star")), "not_aligned")
	var back := aim("moon")
	same("the back of a mirror", act(A, "adjust_obelisk", {"which": "moon", "yaw": back.yaw + 180.0, "pitch": -back.pitch}), "too_dark")
	wait(2.0)
	same("none of that wakes it", caught(), [])
	var stones: Array = State.quest.solids
	State.quest.solids = stones + [{"of": "test", "at": [-830.1, 746.7], "wide": 0.3, "from": 0, "to": 2.5}]
	State.stones = []
	same("a stone stands between", turn("moon"), "not_aligned")
	wait(1.0)
	State.quest.solids = stones + [{"of": "test", "at": [-831.0, 742.5], "wide": 3.0, "from": 4.0, "to": 4.3}]
	State.stones = []
	same("a roof over the mirror", turn("moon"), "too_dark")
	wait(1.0)
	State.quest.solids = stones
	State.stones = []
	same("and wakes nothing either", caught(), [])


func test_it_must_stay() -> void:
	to_court(A)
	sky = at_hour(12.0)
	for i in 6:
		turn("moon", 12.0, cup("moon") + Vector3(0, 0.02 * (i % 2), 0))
		wait(0.3)
	same("turned again before it had stayed", caught(), [])
	wait(0.2)
	same("then left alone", caught(), ["moon"])
	turn("star")
	wait(0.3)
	sky = at_hour(14.0)
	wait(0.2)
	sky = at_hour(12.0)
	wait(0.3)
	same("a cloud of an hour in between", caught(), ["moon"])
	wait(0.2)
	same("counts from the beginning", caught(), ["moon", "star"])


func test_aimed_at_night_it_catches_while_one_is_elsewhere() -> void:
	to_court(A)
	sky = at_hour(22.0)
	for w: String in ["moon", "star", "sun"]:
		turn(w, 11.5)
	at(A, "vestibule")
	for h: float in [2.0, 7.0, 10.9]:
		sky = at_hour(h)
		wait(0.5)
	same("still nothing in the morning", caught(), [])
	sky = at_hour(11.5)
	wait(1.6)
	same("then the sun comes by", [caught().size(), see(A).stage], [3, "seal"])


func test_the_sun_goes_on_past_a_mirror() -> void:  # one real second is 0.115 degrees of its way
	to_court(A)
	turn("moon", 12.0)
	var from := 0.0
	var to := 0.0
	for i in 1200:
		sky = at_hour(11.0 + i / 600.0)
		var lit := turn("moon", 12.0) == "ok"
		if lit and from == 0.0:
			from = sky.hour
		if lit:
			to = sky.hour
	var minutes := (to - from) * 60.0
	ok("it lies in the cup for %.0f minutes of the day" % minutes, minutes > 15.0 and minutes < 40.0)
	ok("and around the hour it was aimed for", from < 12.0 and to > 12.0)


func test_half_done_and_loaded_again() -> void:
	to_court(A)
	sky = at_hour(12.0)
	turn("moon")
	wait(0.5)
	turn("star")
	wait(0.3)
	q = State.from_dict(JSON.parse_string(JSON.stringify(q.to_dict())))
	wait(0.3)
	same("what was caught is caught, what had begun begins anew", caught(), ["moon"])
	wait(0.2)
	same("and the angle was kept", caught(), ["moon", "star"])


func test_the_split_rock() -> void:
	to_water(A)
	same("not before the water", act(A, "inspect_canyon", {}, "reading_stone"), "too_early")
	act(A, "inspect_oasis", {}, "oasis")
	same("no mirror before the rock", act(A, "adjust_obelisk", aim("moon"), "obelisk_moon"), "too_early")
	same("the bare stone says nothing", act(A, "inspect_canyon", {}, "bare_stone"), "too_far")
	same("the other does", act(A, "inspect_canyon", {}, "reading_stone"), "ok")
	same("one hears of it", [see(A).stage, count("canyon_seen")], ["court", 1])
	fresh([A])
	to_water(A)
	act(A, "inspect_oasis", {}, "oasis")
	q = State.from_dict(JSON.parse_string(JSON.stringify(q.to_dict())))
	same("saved before the rock, one still has to find it", [see(A).stage, see(A).canyon_seen], ["oasis", false])
	act(A, "inspect_canyon", {}, "reading_stone")
	same("once", [act(A, "inspect_canyon", {}, "reading_stone"), count("canyon_seen")], ["again", 1])


func test_what_was_saved_before_the_sun_counted() -> void:  # version 2, before 2026-12-28: with a dial, and with mirrors for other angles
	to_court(A)
	var load_ := func(change: Dictionary) -> void:
		var d: Dictionary = JSON.parse_string(JSON.stringify(q.to_dict()))
		d.runs[q.member_of[A]].merge(change, true)
		q = State.from_dict(d)
	var angles := {"moon": {"yaw": 247.7, "pitch": 9.2, "latched": true}, "star": {"yaw": 229.0, "pitch": 15.0, "latched": false}}
	load_.call({"stage": "oasis", "canyon_seen": false, "dial_minutes": 1050, "obelisks": angles})
	same("the oasis was seen: so is the canyon", [see(A).stage, see(A).canyon_seen], ["court", true])
	same("a caught mirror stays caught", caught(), ["moon"])
	ok("the old hour is forgotten", not q.run_of(A).has("dial_minutes"))
	sky = at_hour(12.0)
	turn("star")
	wait(0.5)
	turn("sun")
	wait(0.5)
	same("the others are aimed anew", see(A).stage, "seal")
	load_.call({"dial_minutes": 1050})
	same("the door stays where it was", see(A).stage, "seal")


# ---- the one who goes ahead over the dunes
func guide(t := A) -> Dictionary:
	return q.guides.get(q.member_of.get(t, ""), {})


func beside(t: String, metres: float) -> void:  # so far behind the guide, on its own way
	var g := guide()
	here[t].at = State.on_way(g.leg, maxf(g.s - metres, 0.0))


func test_the_guide_waits_for_whoever_follows() -> void:
	to_dunes(A)
	here[A].at = State.place("marker_0")
	act(A, "request_gust", {"marker": 0})
	same("it stands where it was called", [guide().leg, guide().s], [0, 0.0])
	for i in 80:
		beside(A, 5.0)
		wait(0.1)
	var s: float = guide().s
	ok("in eight seconds with somebody behind it, it has made %.1f m" % s, s > 14.0 and s < 32.0)
	here[A].at = State.on_way(0, 2.0)
	wait(6.0)
	s = guide().s
	ok("nobody within twelve metres: it waits", guide().waits)
	wait(5.0)
	same("and does not move", guide().s, s)
	beside(A, 10.0)
	wait(1.0)
	ok("ten metres are not near enough to go on", guide().waits)
	beside(A, 6.0)
	wait(1.0)
	ok("six are", not guide().waits and guide().s > s)
	same("asked again while it walks, nothing changes", [act(A, "request_gust", {"marker": 0}, "marker_0"), guide().s > s], ["again", true])
	wait(12.0)
	ok("whoever turned back finds it waiting", guide().waits)
	same("and calls it again at the last stone", [act(A, "request_gust", {"marker": 0}, "marker_0"), guide().s], ["ok", 0.0])
	here[A].at = State.place("azhara")
	wait(40.0)
	same("whoever goes home for good is not waited for", guide(), {})


func test_only_the_next_stone_on_the_way_counts() -> void:
	to_dunes(A)
	same("not before the guide was called", act(A, "reach_cairn", {"cairn": 1}, "marker_1"), "too_early")
	act(A, "request_gust", {"marker": 0}, "marker_0")
	same("not from afar", act(A, "reach_cairn", {"cairn": 1}, "marker_0"), "too_far")
	same("not a later one", act(A, "reach_cairn", {"cairn": 2}, "marker_2"), "too_early")
	same("the next", [act(A, "reach_cairn", {"cairn": 1}, "marker_1"), see(A).cairn], ["ok", 1])
	same("once", [act(A, "reach_cairn", {"cairn": 1}), see(A).cairn, count("cairn")], ["again", 1, 1])
	same("the water needs the last one", act(A, "inspect_oasis", {}, "oasis"), "too_early")
	q = State.from_dict(JSON.parse_string(JSON.stringify(q.to_dict())))
	same("after loading the stone is kept, the guide is not", [see(A).cairn, guide()], [1, {}])
	same("and one goes on from there", act(A, "request_gust", {"marker": 1}, "marker_1"), "ok")
	same("an earlier way may be gone again", [act(A, "request_gust", {"marker": 0}, "marker_0"), guide().leg, see(A).cairn], ["ok", 0, 1])


func test_two_runs_have_two_guides() -> void:
	come(B)
	to_dunes(A)
	at(A, "azhara")
	to_dunes(B)
	act(A, "request_gust", {"marker": 0}, "marker_0")
	at(B, "azhara")
	wait(1.0)
	same("the other run sees none", guide(B), {})
	act(B, "request_gust", {"marker": 0}, "marker_0")
	at(B, "azhara")
	var told := 0
	var most := 0
	for i in 100:
		beside(A, 4.0)
		q.tick(0.1, here)
		told += q.steps.size()
		for m: PackedInt32Array in q.steps.values():
			most = maxi(most, var_to_bytes({"guide": m}).size())
	ok("one walks, the other waits", guide(A).s > 15.0 and guide(B).waits and guide(B).s < 1.0)
	ok("few and small messages: %d in ten seconds for both, %d bytes" % [told, most], told <= 44 and most < 80)
	gone(B)
	wait(0.2)
	same("with nobody there it is gone", guide(B), {})


func test_the_guide_gets_to_every_stone() -> void:
	to_dunes(A)
	for leg in 6:
		at(A, "marker_%d" % leg)
		act(A, "request_gust", {"marker": leg})
		var most := 0.0
		var was: float = guide().s
		for i in 1200:
			if guide().s >= State.long(leg):
				break
			beside(A, 3.0)
			wait(0.1)
			most = maxf(most, (guide().s - was) * 10.0)
			was = guide().s
		ok("leg %d: at its end, never faster than %.1f m/s" % [leg, most], guide().s >= State.long(leg) and most < 4.2)
		wait(3.0)
		ok("there it waits", not guide().is_empty())
		same("until somebody has come", act(A, "reach_cairn", {"cairn": leg + 1}, "marker_%d" % (leg + 1) if leg < 5 else "bank"), "ok")
		wait(9.0)
		same("then it is gone", guide(), {})


func test_a_board_begun_before_there_was_a_guide() -> void:
	to_dunes(A)
	var d: Dictionary = JSON.parse_string(JSON.stringify(q.to_dict()))
	d.runs[q.member_of[A]].picture = "412536708"
	same("has the last stone", State.from_dict(d).run_of(A).cairn, 6)
	d.runs[q.member_of[A]].picture = ""
	d.runs[q.member_of[A]].oasis_seen = true
	same("so has whoever saw the water", State.from_dict(d).run_of(A).cairn, 6)


func test_a_snapshot_fits_into_one_message() -> void:
	here = {}
	for i in 60:
		var t := "%032x" % i
		here[t] = {"id": 1000000 + i, "at": State.place("tablet")}
		q._me(t).book = true
		q.apply(t, "examine_tablet", {}, here)
	var first := "%032x" % 0
	here[first].at = State.place("shards")
	q.run_of(first).stage = "trial"
	for p: String in q.run_of(first).plates:
		q.run_of(first).plates[p] = {"live": here.keys(), "echo": first}
	q.players[first].clues = State.quest.clues.duplicate()
	q.players[first].books = ["1", "2", "3"]
	var s := q.snapshot(first, here)
	var events := []
	for i in 3:
		events.append({"what": "fragment_placed", "who": 1000000, "fragment": "center", "room": "trial"})
	var size := var_to_bytes({"now": s, "events": events, "answer": ["finish_guardian", "wrong_fragment"]}).size()
	same("60 players are in one run", q.run_of(first).members.size(), 60)
	ok("the longest message is %d bytes, less than 2048" % size, s.has("reflect_mask") and size < 2048)
	q.run_of(first).stage = "seal"
	q.run_of(first).inscription = State.Slides.pack(State.Slides.initial(4))
	q.run_of(first).picture = State.Slides.pack(State.Slides.solved(3))
	here[first].at = State.place("leaf_shard")
	var door := q.snapshot(first, here)
	size = var_to_bytes({"now": door, "events": events, "answer": ["slide", "bad_args"]}).size()
	ok(
		"with both boards at the door %d, naming %d" % [size, door.members.size()],
		door.has("inscription") and size < 2048 and door.members.size() == 32
	)
	q.run_of(first).stage = "trial"
	var back := State.read_snapshot(bytes_to_var(var_to_bytes(s)))
	same("it is read as it was sent", [back.stage, back.members, back.reflect_mask], ["trial", s.members, s.reflect_mask])
	s.obelisks.moon.yaw = "east"
	same("a broken one is not read", State.read_snapshot(s), {})
	same("nor something else", [State.read_snapshot(null), State.read_snapshot({"id": 4})], [{}, {}])


# ---- saving, always in a folder of its own, never in the player's
const Store := preload("store.gd")
var folder := OS.get_temp_dir().path_join("windhalos-remembrance-%d" % OS.get_process_id())


func file() -> String:
	DirAccess.make_dir_recursive_absolute(folder)
	return folder.path_join("remembrance.json")


func clear() -> void:
	if not DirAccess.dir_exists_absolute(folder):
		return
	for f: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(f))
	DirAccess.remove_absolute(folder)


func again() -> Store:  # the game is closed and started again
	var s := Store.new(file())
	s.state = q
	s.save()
	s = Store.new(file())
	q = s.state
	gone(A)
	come(A)
	return s


func test_saved_and_loaded() -> void:
	clear()
	var s := Store.new(file())
	same("a new player gets a token of 32 signs", [s.token.length(), s.token.is_valid_hex_number()], [32, true])
	ok("nobody else gets the same", Store.new(folder.path_join("other.json")).token != s.token)
	s.save()
	same("it stays", Store.new(file()).token, s.token)
	ok("no second file is left over", not FileAccess.file_exists(file() + ".tmp"))

	to_veyrath(A)
	act(A, "take_fragment", {"fragment": "left"}, "fragment_left")
	act(A, "take_fragment", {"fragment": "center"}, "fragment_center")
	act(A, "place_fragment", {"fragment": "left", "slot": "left"}, "elder_table")
	var before := see(A)
	again()
	here[A].at = State.place("elder_table")
	same("half a tablet", see(A), before)
	same("and its pieces", see(A).fragments, {"left": "placed", "center": "found", "right": "hidden"})

	fresh([A])
	to_hall(A)
	before = see(A)
	again()
	same("an open seal", see(A), before)
	same(
		"it opens no second time",
		[act(A, "slide", {"side": 4, "before": "", "index": 0}, "leaf_shard"), count("seal_opened")],
		["again", 1]
	)
	same("the stair is there", act(A, "enter_sanctuary", {}, "stair_foot"), "ok")

	fresh([A])
	to_trial(A)
	var slot := true_slot(A)
	again()
	same("the true shard has not moved", [see(A).stage, true_slot(A)], ["trial", slot])
	act(A, "inspect_shard", {"slot": slot}, "shard_%d" % slot)
	again()
	same("closed during the gift", [see(A).stage, see(A).mine.rewarded], ["guardian", false])
	act(A, "finish_guardian", {}, "guardian")
	again()
	same("after the gift", [see(A).stage, see(A).mine.rewarded, act(A, "finish_guardian", {}, "guardian")], ["kingdom", true, "again"])
	same("one shard in all", [count("reward"), q.players[A].shards], [1, ["remembrance"]])
	clear()


func test_many_strangers_do_not_fill_the_file() -> void:
	clear()
	act(A, "examine_tablet", {}, "tablet")
	var mine: String = see(A).id
	at(A, "azhara")
	for i in 80:
		var t := "%032x" % i
		here[t] = {"id": 2, "at": State.place("tablet")}
		act(t, "examine_tablet", {}, "tablet")
		gone(t)
	same("the oldest runs make room, not the own one", [q.runs.size(), q.players.size(), see(A).id], [64, 64, mine])
	var s := Store.new(file())
	s.state = q
	s.save_soon()
	s.finish()
	same("and all can be read again", [Store.new(file()).state.runs.size(), q.dirty], [64, false])
	s.path = folder.path_join("nowhere/remembrance.json")
	Engine.print_error_messages = false
	same("what could not be written is not forgotten", [s.save(), q.dirty], [false, true])
	s.save_soon()
	s.finish()
	Engine.print_error_messages = true
	same("not in the thread either", q.dirty, true)
	clear()


func put(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func test_a_damaged_file_is_put_aside() -> void:
	clear()
	to_hall(A)
	var good := JSON.stringify({"v": 2, "token": A}.merged(q.to_dict()))
	var bad := {
		"cut off": good.left(good.length() / 2),
		"empty": "",
		"of another kind": "[1, 2]",
		"from a later game": good.replace('"v":2', '"v":3'),
		"with half a version": good.replace('"v":2', '"v":1.5'),
		"with a cairn too many": good.replace('"cairn":6', '"cairn":7'),
		"without a true shard": good.replace("true_pedestal", "nothing"),
		"with a stage nobody knows": good.replace('"stage":"hall"', '"stage":"moon"'),
		"without a token": good.replace('"token":"%s"' % A, '"token":"me"'),
	}
	Engine.print_error_messages = false  # the warnings are meant to come
	for what: String in bad:
		put(file(), bad[what])
		var s := Store.new(file())
		s.save()
		var aside := Array(DirAccess.get_files_at(folder)).filter(func(f: String) -> bool: return f.contains("damaged"))
		same("a file %s lies beside, whole" % what, aside.map(func(f: String) -> String: return text_of(f)), [bad[what]])
		ok("and one can play on", s.token.length() == 32 and s.token != A and Store.new(file()).token == s.token)
		clear()
	put(file(), "one")
	Store.new(file())
	put(file(), "two")
	Store.new(file())
	Engine.print_error_messages = true
	same("a second one does not cover the first", DirAccess.get_files_at(folder).size(), 2)
	clear()
	put(file() + ".tmp", good)
	same(
		"a game that broke off between the two files loses nothing",
		[Store.new(file()).token, Store.new(file()).state.run_of(A).stage],
		[A, "hall"]
	)
	for broken: String in ["", good.left(good.length() * 95 / 100)]:  # found by the QA of 2026-12-26
		clear()
		put(file(), broken)
		put(file() + ".tmp", good)
		Engine.print_error_messages = false
		var s := Store.new(file())
		Engine.print_error_messages = true
		same("a broken file with a whole second one loses nothing", [s.token, s.state.run_of(A).stage], [A, "hall"])
		var aside := Array(DirAccess.get_files_at(folder)).filter(func(f: String) -> bool: return f.contains("damaged"))
		same("and the broken one lies beside", aside.map(func(f: String) -> String: return text_of(f)), [broken])
		same("the whole one has taken its place at once", Store.new(file()).token, A)
	clear()


func test_two_games_with_one_file() -> void:  # found by the review of 2026-12-27: the last one to write won
	clear()
	to_veyrath(A)
	act(A, "examine_tablet", {}, "tablet")
	put(file(), JSON.stringify({"v": 2, "token": A}.merged(q.to_dict())))
	var one := Store.new(file())
	var two := Store.new(file())
	var run: String = one.state.member_of[A]
	one.state._put(one.state._me(A).shards, "remembrance")
	one.state.runs[run].stage = "oasis"
	same("the first writes", one.save(), true)
	two.state._put(two.state._me(A).clues, "time_1730")
	two.state._me(B).book = true
	two.state.apply(B, "examine_tablet", {}, {B: {"id": 2, "at": State.place("tablet")}})
	two.save_soon()
	two.finish()
	same("the second finds it, in its thread, and has not written over it", [two.written, two.state.dirty, two.failed], [false, true, 0])
	same("it writes both", two.save(), true)
	for s: Store in [two, Store.new(file())]:
		same(
			"shard, clue, the stage that was further, and the other run",
			[
				s.state.has_shard(A, "remembrance"),
				"time_1730" in s.state.players[A].clues,
				s.state.run_of(A).stage,
				s.state.member_of.has(B)
			],
			[true, true, "oasis", true]
		)
	one.state._put(one.state._me(A).clues, "order_moon_star_sun")
	same("the first again", one.save(), true)
	var s := Store.new(file())
	same("nothing is lost on the way back", [s.state.players[A].clues.size() >= 2, s.state.member_of.size()], [true, 2])

	clear()  # both began without a file: each has made up a token
	one = Store.new(file())
	two = Store.new(file())
	one.state._put(one.state._me(one.token).shards, "remembrance")
	one.save()
	two.save()
	s = Store.new(file())
	same(
		"two new games: the shard is there whoever wrote last",
		[s.token == two.token, s.state.has_shard(s.token, "remembrance")],
		[true, true]
	)
	clear()


func two_games() -> Array:  # both have read the same file, and go on from there
	put(file(), JSON.stringify({"v": 2, "token": A}.merged(q.to_dict())))
	return [Store.new(file()), Store.new(file())]


func plays(s: Store) -> void:  # what is done from now on is done in this one
	q = s.state


func test_two_games_in_the_same_stage() -> void:  # found by the review of 2026-12-29: a mirror caught in the other one was lost
	clear()
	to_court(A)
	sky = at_hour(12.0)
	turn("moon")
	wait(0.5)
	var games := two_games()
	plays(games[0])
	turn("star")
	wait(0.5)
	var angle: Array = [see(A).obelisks.star.yaw, see(A).obelisks.star.pitch]
	same("the first has caught two", [caught(), games[0].save()], [["moon", "star"], true])
	plays(games[1])
	turn("star", 12.0, cup("moon"))
	turn("sun", 12.0, cup("moon"))
	var own: float = see(A).obelisks.sun.yaw
	same("the second has one, and saves", [caught(), games[1].save()], [["moon"], true])
	for s: Store in [games[1], Store.new(file())]:
		plays(s)
		same(
			"no catch is lost, and its mirror stands as it did",
			[caught(), see(A).obelisks.star.yaw, see(A).obelisks.star.pitch],
			[["moon", "star"]] + angle
		)
		same("the one that nobody has caught stays as it was turned here", [see(A).stage, see(A).obelisks.sun.yaw], ["court", own])
	games = two_games()
	games[0].state.run_of(A).obelisks.star.latched = false  # each has one that the other has not
	games[0].state.run_of(A).obelisks.sun.latched = true
	games[0].save()
	games[1].state.dirty = true
	games[1].save()
	plays(Store.new(file()))
	same("together they have all three: the door wakes", [caught().size(), see(A).stage], [3, "seal"])
	clear()


func test_two_games_look_for_the_pieces() -> void:
	clear()
	to_veyrath(A)
	var games := two_games()
	for i in 2:
		plays(games[i])
		for f: String in [["left"], ["center", "right"]][i]:
			same("game %d finds %s" % [i, f], act(A, "take_fragment", {"fragment": f}, "fragment_" + f), "ok")
		games[i].save()
	plays(Store.new(file()))
	same("what either has found is found", see(A).fragments, {"left": "found", "center": "found", "right": "found"})
	games = two_games()
	for i in 2:
		plays(games[i])
		for f: String in [["left"], ["center", "right"]][i]:
			same("game %d lays %s" % [i, f], act(A, "place_fragment", {"fragment": f, "slot": f}, "elder_table"), "ok")
		games[i].save()
	for s: Store in [games[1], Store.new(file())]:
		plays(s)
		same(
			"the tablet is whole, and the dunes are open",
			[see(A).fragments.values(), see(A).stage],
			[["placed", "placed", "placed"], "dunes"]
		)
		ok("and what is written on it is known", "noon_riddle" in s.state.players[A].clues)
	clear()


func test_a_file_too_large_is_not_read() -> void:
	clear()
	var f := FileAccess.open(file(), FileAccess.WRITE)
	f.resize(Store.MOST + 1)
	f.close()
	Engine.print_error_messages = false
	var s := Store.new(file())
	Engine.print_error_messages = true
	same("it lies beside, and one can play", [s.token.length(), s.save(), DirAccess.get_files_at(folder).size()], [32, true, 2])
	clear()


func test_a_disk_that_fails_for_a_while() -> void:
	clear()
	var s := Store.new(file())
	s.path = folder.path_join("nowhere/remembrance.json")
	Engine.print_error_messages = false
	s.save_soon()
	for i in 200:
		s.look()
		if s.task < 0:
			break
		OS.delay_msec(5)
	Engine.print_error_messages = true
	same("one hears of it without another change", [s.task, s.state.dirty, s.failed], [-1, true, 1])
	s.path = file()
	same("and it is written as soon as it goes again", [s.save(), s.failed, FileAccess.file_exists(file())], [true, 0, true])
	clear()


func test_a_thousand_visitors() -> void:
	act(A, "examine_tablet", {}, "tablet")
	for i in State.MOST_PLAYERS + 50:
		var t := "%032x" % i
		q.apply(t, "hello", {"rewarded": true}, {A: here[A], t: {"id": 2}})
	same(
		"the oldest make room, whoever is on the way stays",
		[q.players.size(), q.players.has(A), q.players.has("%032x" % 0)],
		[State.MOST_PLAYERS, true, false]
	)


func text_of(f: String) -> String:
	return FileAccess.get_file_as_string(folder.path_join(f))


func test_every_word_is_there() -> void:
	var words: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://remembrance/strings.json"))
	var need := []
	for s: String in State.quest.hints:
		need.append_array(State.quest.hints[s])
	for c: String in State.quest.clues:
		need.append("CLUE_" + c.to_upper())
	for s: String in State.quest.stages:
		need.append("STAGE_" + s.to_upper())
	for c: String in [
		"wrong_fragment",
		"not_aligned",
		"wrong_order",
		"too_dark",
		"wrong_hour",
		"wrong_plate",
		"false_shard",
		"not_found",
		"no_more_echoes"
	]:
		need.append("SAY_" + c.to_upper())
	same("in English", need.filter(func(k: String) -> bool: return str(words.en.get(k, "")) == ""), [])
	var all := "\n".join(words.en.values())
	for t: String in ["Even the brightest light can deceive you. Look beneath it.", "847 W / 032 N"]:
		ok(t, all.contains(t))
	ok("nothing says an hour in numbers any more", not all.contains(":30") and not all.contains("17"))
	same("every stage has a hint", State.quest.stages.filter(func(s: String) -> bool: return not State.quest.hints.has(s)), [])


func test_a_clue_is_shown_only_to_the_own_run() -> void:
	fresh([A, B, C])
	same("without a journey there is nobody to show it to", act(A, "show_clue", {"clue": "coord_147w_032n"}), "no_run")
	act(A, "examine_tablet", {}, "tablet")
	act(B, "examine_tablet", {}, "tablet")
	at(A, "azhara")
	at(B, "azhara")
	act(C, "examine_tablet", {}, "tablet")
	ok("two walk together, the third alone", see(A).id == see(B).id and see(C).id != see(A).id)
	q.dirty = false
	var r := q.apply(A, "show_clue", {"clue": "coord_147w_032n"}, here)
	same("it is accepted", r.code, "ok")
	same("only the own run hears of it", r.news.keys(), [see(A).id])
	same("who and what", r.news.get(see(A).id), [{"what": "clue_shown", "who": 1, "clue": "coord_147w_032n"}])
	same("nothing is to be saved for it", [r.changed, q.dirty], [false, false])
	same("not again at once", act(A, "show_clue", {"clue": "coord_147w_032n"}), "too_soon")
	same("another may", act(B, "show_clue", {"clue": "coord_147w_032n"}), "ok")
	wait(3.2)
	same("after a while again", act(A, "show_clue", {"clue": "coord_147w_032n"}), "ok")
	wait(3.2)
	same("not what one has not found", act(A, "show_clue", {"clue": "time_1730"}), "bad_args")
	for odd: Variant in [null, 7, "", "x".repeat(4000), ["coord_147w_032n"]]:
		same("nor nonsense", act(A, "show_clue", {"clue": odd}), "bad_args")
	act(A, "show_clue", {"clue": "coord_147w_032n"})
	gone(A)
	come(A)
	wait(3.2)
	q.players[A].clues.append("time_1730")  # from an earlier journey
	same("nor what this journey has not found yet", act(A, "show_clue", {"clue": "time_1730"}), "too_early")
	q.run_of(A).stage = "dunes"
	same("but as soon as it has", act(A, "show_clue", {"clue": "time_1730"}), "ok")
	gone(A)
	come(A)
	same("going and coming back does not help", act(A, "show_clue", {"clue": "coord_147w_032n"}), "too_soon")


# ---- files of version 1, written by the game as it was at 41111722: with levers, and without the Ancient Book
const V1 := {
	"idle":
	'{"players":{"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa":{"books":["1","2","3"],"clues":[],"finished":[],"levers":5,"shards":[],"sketches":1}},"runs":{},"token":"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa","v":1}',
	"tablet":
	'{"players":{"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa":{"books":["1","2","3"],"clues":["coord_147w_032n"],"finished":[],"levers":15,"shards":[],"sketches":0}},"runs":{"5bc7ab35f257f121":{"cinematic_done":false,"dial_minutes":720,"echo_solved":false,"echo_step":0,"fragments":{"center":"hidden","left":"hidden","right":"hidden"},"hall_open":false,"id":"5bc7ab35f257f121","inscription":"","members":["aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"],"mirage_cleared":false,"murals":["burial","kingdom","spring","fracture"],"oasis_seen":false,"obelisks":{"moon":{"latched":false,"pitch":-24.0,"yaw":60.0},"star":{"latched":false,"pitch":28.0,"yaw":200.0},"sun":{"latched":false,"pitch":-18.0,"yaw":110.0}},"picture":"","seal_open":false,"stage":"tablet","true_pedestal":2}},"token":"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa","v":1}',
	"veyrath":
	'{"players":{"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa":{"books":["1","2","3"],"clues":["coord_147w_032n"],"finished":[],"levers":15,"shards":[],"sketches":0}},"runs":{"77c7c257d6c5f96e":{"cinematic_done":false,"dial_minutes":720,"echo_solved":false,"echo_step":0,"fragments":{"center":"hidden","left":"found","right":"hidden"},"hall_open":false,"id":"77c7c257d6c5f96e","inscription":"","members":["aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"],"mirage_cleared":false,"murals":["fracture","kingdom","spring","burial"],"oasis_seen":false,"obelisks":{"moon":{"latched":false,"pitch":-24.0,"yaw":60.0},"star":{"latched":false,"pitch":28.0,"yaw":200.0},"sun":{"latched":false,"pitch":-18.0,"yaw":110.0}},"picture":"","seal_open":false,"stage":"veyrath","true_pedestal":6}},"token":"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa","v":1}',
	"dunes":
	'{"players":{"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa":{"books":["1","2","3"],"clues":["coord_147w_032n","time_1730"],"finished":[],"levers":15,"shards":[],"sketches":0}},"runs":{"dff930d12ad0208e":{"cinematic_done":false,"dial_minutes":720,"echo_solved":false,"echo_step":0,"fragments":{"center":"placed","left":"placed","right":"placed"},"hall_open":false,"id":"dff930d12ad0208e","inscription":"","members":["aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"],"mirage_cleared":false,"murals":["kingdom","fracture","spring","burial"],"oasis_seen":false,"obelisks":{"moon":{"latched":false,"pitch":-24.0,"yaw":60.0},"star":{"latched":false,"pitch":28.0,"yaw":200.0},"sun":{"latched":false,"pitch":-18.0,"yaw":110.0}},"picture":"412536708","seal_open":false,"stage":"dunes","true_pedestal":4}},"token":"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa","v":1}',
	"oasis":
	'{"players":{"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa":{"books":["1","2","3"],"clues":["coord_147w_032n","time_1730","order_moon_star_sun"],"finished":[],"levers":15,"shards":[],"sketches":0}},"runs":{"dff930d12ad0208e":{"cinematic_done":false,"dial_minutes":720,"echo_solved":false,"echo_step":0,"fragments":{"center":"placed","left":"placed","right":"placed"},"hall_open":false,"id":"dff930d12ad0208e","inscription":"","members":["aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"],"mirage_cleared":false,"murals":["kingdom","fracture","spring","burial"],"oasis_seen":true,"obelisks":{"moon":{"latched":false,"pitch":-24.0,"yaw":60.0},"star":{"latched":false,"pitch":28.0,"yaw":200.0},"sun":{"latched":false,"pitch":-18.0,"yaw":110.0}},"picture":"123456780","seal_open":false,"stage":"oasis","true_pedestal":4}},"token":"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa","v":1}',
	"seal":
	'{"players":{"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa":{"books":["1","2","3"],"clues":["coord_147w_032n","time_1730","order_moon_star_sun"],"finished":[],"levers":15,"shards":[],"sketches":0}},"runs":{"dff930d12ad0208e":{"cinematic_done":false,"dial_minutes":720,"echo_solved":false,"echo_step":0,"fragments":{"center":"placed","left":"placed","right":"placed"},"hall_open":false,"id":"dff930d12ad0208e","inscription":"123456789abcdef0","members":["aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"],"mirage_cleared":false,"murals":["kingdom","fracture","spring","burial"],"oasis_seen":true,"obelisks":{"moon":{"latched":true,"pitch":4.1,"yaw":344.8},"star":{"latched":true,"pitch":0.5,"yaw":312.1},"sun":{"latched":true,"pitch":0.8,"yaw":285.9}},"picture":"123456780","seal_open":false,"stage":"seal","true_pedestal":4}},"token":"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa","v":1}',
	"hall":
	'{"players":{"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa":{"books":["1","2","3"],"clues":["coord_147w_032n","time_1730","order_moon_star_sun"],"finished":[],"levers":15,"shards":[],"sketches":0}},"runs":{"dff930d12ad0208e":{"cinematic_done":false,"dial_minutes":1050,"echo_solved":false,"echo_step":0,"fragments":{"center":"placed","left":"placed","right":"placed"},"hall_open":false,"id":"dff930d12ad0208e","inscription":"123456789abcdef0","members":["aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"],"mirage_cleared":false,"murals":["kingdom","fracture","spring","burial"],"oasis_seen":true,"obelisks":{"moon":{"latched":true,"pitch":4.1,"yaw":344.8},"star":{"latched":true,"pitch":0.5,"yaw":312.1},"sun":{"latched":true,"pitch":0.8,"yaw":285.9}},"picture":"123456780","seal_open":true,"stage":"hall","true_pedestal":4}},"token":"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa","v":1}',
	"kingdom":
	'{"players":{"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa":{"books":["1","2","3"],"clues":["coord_147w_032n","time_1730","order_moon_star_sun","kingdom_remembered"],"finished":["3071e2acece38df9"],"levers":15,"shards":["remembrance"],"sketches":0}},"runs":{"3071e2acece38df9":{"cinematic_done":true,"dial_minutes":1050,"echo_solved":true,"echo_step":4,"fragments":{"center":"placed","left":"placed","right":"placed"},"hall_open":true,"id":"3071e2acece38df9","inscription":"123456789abcdef0","members":["aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"],"mirage_cleared":true,"murals":["spring","kingdom","fracture","burial"],"oasis_seen":true,"obelisks":{"moon":{"latched":true,"pitch":4.1,"yaw":344.8},"star":{"latched":true,"pitch":0.5,"yaw":312.1},"sun":{"latched":true,"pitch":0.8,"yaw":285.9}},"picture":"123456780","seal_open":true,"stage":"kingdom","true_pedestal":5}},"token":"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa","v":1}',
}


func old(stage: String) -> Store:  # the real store opens a file that lies there since before
	clear()
	put(file(), V1[stage])
	return Store.new(file())


func test_a_journey_from_before_goes_on() -> void:
	var goes_on := {
		"idle": "idle",
		"tablet": "tablet",
		"veyrath": "veyrath",
		"dunes": "dunes",
		"oasis": "court",
		"seal": "hall",
		"hall": "hall",
		"kingdom": "kingdom"
	}
	for stage: String in goes_on:
		var was: Dictionary = JSON.parse_string(V1[stage])
		var s := old(stage)
		same("%s: the same player" % stage, s.token, A)
		q = s.state
		come(A)
		same("%s: goes on" % stage, see(A).stage, goes_on[stage])
		same("%s: has the Ancient Book" % stage, see(A).mine.book, true)
		var me: Dictionary = q.players[A]
		for k: String in ["books", "clues", "shards", "finished"]:
			same("%s: keeps %s" % [stage, k], me[k], was.players[A][k])
		same("%s: and the drawings" % stage, me.sketches, int(was.players[A].sketches))
		for id: String in was.runs:
			for k: String in ["id", "members", "fragments", "picture", "inscription", "murals", "echo_step", "hall_open", "cinematic_done"]:
				same("%s: the run keeps %s" % [stage, k], q.runs[id][k], int(was.runs[id][k]) if k == "echo_step" else was.runs[id][k])
			same("%s: and the true shard" % stage, q.runs[id].true_pedestal, int(was.runs[id].true_pedestal))
		same("%s: no second reward" % stage, count("reward"), 0)
		same("%s: is written anew" % stage, [q.dirty, s.save(), JSON.parse_string(text_of("remembrance.json")).v], [true, true, 2.0])
		var once := text_of("remembrance.json")
		s = Store.new(file())
		same("%s: read again nothing changes" % stage, [s.state.dirty, s.save(), text_of("remembrance.json")], [false, true, once])
	clear()


func test_what_an_old_journey_has_earned() -> void:
	q = old("hall").state
	come(A)
	same("the stair is open as before", act(A, "enter_sanctuary", {}, "stair_foot"), "ok")
	q = old("seal").state
	come(A)
	same("three mirrors and both boards open the stair", [see(A).seal_open, act(A, "enter_sanctuary", {}, "stair_foot")], [true, "ok"])
	q = old("oasis").state
	come(A)
	same("the canyon is credited", see(A).canyon_seen, true)
	q.run_of(A).inscription = State.Slides.pack(State.Slides.solved(4))
	same("nobody is stuck in the court", [turn("moon"), see(A).stage], ["too_dark", "court"])
	q = old("dunes").state
	come(A)
	same("a begun board has the last cairn", see(A).cairn, 6)
	same("the others the first", State.from_dict(JSON.parse_string(V1.dunes.replace("412536708", "")), 1).run_of(A).cairn, 0)
	var unsolved: State = State.from_dict(JSON.parse_string(V1.seal.replace("123456789abcdef0", "")), 1)
	same("without the count the seal stays shut", [unsolved.run_of(A).stage, unsolved.run_of(A).seal_open], ["seal", false])
	same(
		"who had only begun to read has the book, who had nothing has not",
		[
			State.from_dict(JSON.parse_string(V1.idle), 1).players[A].book,
			State.from_dict({"runs": {}, "players": {A: {}}}, 1).players[A].book
		],
		[true, false]
	)
	same("version 1 knew no court", State.from_dict(JSON.parse_string(V1.oasis.replace('"stage":"oasis"', '"stage":"court"')), 1), null)
	clear()


func test_an_old_journey_moves_once() -> void:
	q = old("hall").state
	come(A)
	same("the mark is there", see(A).mine.get("relocate"), true)
	q.dirty = false
	same("taken off once it is done", [act(A, "settle"), see(A).mine.get("relocate", false), q.dirty], ["ok", false, true])
	same("and only once", act(A, "settle"), "again")
	var again: State = State.from_dict(JSON.parse_string(JSON.stringify(q.to_dict())))
	same("it stays off when saved", again.players[A].relocate, false)
	fresh([A, B])
	same("a new journey has none", act(B, "settle"), "again")
	same("nor may a stranger", q.apply(C, "settle", {}, here).code, "stranger")
	clear()


func test_the_shore_is_the_one_of_the_land() -> void:
	var plan := FileAccess.get_file_as_string("res://../land/dune/dune_plan.py")
	var line := (
		RegEx
		. create_from_string("POND = dict\\(\\s*x=([-.\\d]+),\\s*z=([-.\\d]+),\\s*rx=([-.\\d]+),\\s*rz=([-.\\d]+),\\s*level=([-.\\d]+),")
		. search(plan)
	)
	ok("the plan says where the water is", line != null)
	var p: Dictionary = State.quest.places.oasis
	var has := range(1, 6).map(func(i: int) -> float: return line.get_string(i).to_float()) if line else []
	same("place, radii and level", has, [p.at[0], p.at[2], p.shore[0], p.shore[1], p.at[1]])


func test_an_old_file_beside_a_new_game() -> void:  # the second process wrote version 1 before this one saves
	clear()
	var s := Store.new(file())
	put(file(), V1.kingdom)
	same("it is taken over", [s.save(), s.state.has_shard(s.token, "remembrance"), s.state.players[s.token].book], [true, true, true])
	same("and lies there as version 2", JSON.parse_string(text_of("remembrance.json")).v, 2.0)
	ok("nothing was put aside", DirAccess.get_files_at(folder).size() == 1)
	clear()


func test_the_bookmark_is_the_readers_own() -> void:
	clear()
	var s := Store.new(file())
	same("at first there is none", s.bookmark, -1)
	s.bookmark = 7
	s.save()
	same("it is there after a new start", Store.new(file()).bookmark, 7)
	ok(
		"nobody else hears of it",
		not "bookmark" in var_to_str(s.state.snapshot(s.token, {})) and not "bookmark" in var_to_str(s.state.to_dict())
	)
	for odd: String in ["-4", "1e30", '"x"', "null", "99"]:
		put(file(), text_of("remembrance.json").replace('"bookmark":7', '"bookmark":' + odd))
		same("nonsense is none: " + odd, Store.new(file()).bookmark, -1)
		s.known = ""
		s.save()
	clear()
