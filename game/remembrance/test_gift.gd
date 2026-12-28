extends "res://remembrance/test_base.gd"
# Remembrance, stage 9, played with real keys and real physics: the guardian wakes and kneels, one takes the shard, the rooms are restored, the gate opens. Where somebody is set down, the test says so.
# uv run play.py remembrance
# needs the land
# parts: scene skip calm saved again two rooms oasis picture
const PLAYED := {
	"scene": ["the_guardian_gives_the_shard", "the_gate_leads_to_the_kingdom"],
	"skip": ["skipped_and_still_rewarded", "nobody_is_in_the_way", "it_waits_until_there_is_room"],
	"calm": ["with_little_motion_and_no_sound"],
	"saved": ["loaded_before_in_and_after_the_scene"],
	"again": ["a_second_journey_gives_no_second_shard", "whoever_carries_it_and_has_no_journey"],
	"two": ["one_skips_and_the_other_looks_on", "whoever_was_away_finds_it_done"],
	"rooms": ["all_rooms_are_restored", "a_light_never_jumps"],
	"oasis": ["from_the_oasis_for_who_carries_the_shard"],
	"picture": ["as_the_loading_picture_leaves_it"]
}
const FRIEND := "b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0"
var trial: Node3D
var gift: Node3D
var desert: Node3D
var kingdom: Spy
var heard: Array[String] = []  # lines of sounds
var news: Array[Dictionary] = []


class Spy:  # stands for the kingdom: only whether somebody was sent there
	extends "res://remembrance/kingdom.gd"
	var came := 0

	func enter() -> void:
		came += 1


func open_(file: String, stage := "") -> void:
	await begin(file, stage)
	trial = quest.get_node("trial")
	gift = quest.get_node("gift")
	desert = quest.get_node("desert")
	var old: Node = quest.get_node("kingdom")
	kingdom = Spy.new()
	kingdom.quest = quest
	kingdom.main = main
	quest.parts[quest.parts.find(old)] = kingdom
	old.free()
	kingdom.name = "kingdom"
	quest.add_child(kingdom)
	heard.clear()
	news.clear()
	quest.audio.sounded.connect(func(line: String) -> void: heard.append(line))
	quest.bridge.event.connect(func(e: Dictionary) -> void: news.append(e))


func below(x: float, z: float) -> Vector3:  # from the middle of the sanctuary
	return main.SANCTUARY + Vector3(x, 0.05, z)


func way(path: Array, near := 0.3) -> bool:
	for q: Array in path:
		if not await go(below(q[0], q[1]), near, 14.0):
			print("    stands at %.2v, wanted %s" % [walker.position - main.SANCTUARY, q])
			return false
	return true


func said(key: String) -> bool:
	return tr(key) in texts(quest.hud)


func rewards() -> int:
	return news.filter(func(e: Dictionary) -> bool: return e.what == "reward" and e.who == main.net.me).size()


func offers(text: String, seconds := 5.0) -> bool:
	return await until(func() -> bool: return quest.offered.get("text") == text, seconds)


func hands() -> Vector3:  # where the shard floats
	return main.SANCTUARY + trial.REST_AT + Vector3.UP * 0.5


func to_the_hands() -> void:
	ok("on foot to the hands", await way([[0.0, -78.0], [0.0, -80.6]], 0.45))
	await look_at_(hands())
	ok("one may take it", await offers("DO_TAKE"))


func shard_there() -> bool:
	return trial.stones.any(func(s: Dictionary) -> bool: return s.node.visible)


func full() -> bool:  # is the light of all rooms the restored one?
	return is_equal_approx(gift.glow, 1.0)


# ---- the scene
func test_the_guardian_gives_the_shard() -> void:  # set down before the door of the trial
	await open_("scene.json", "guardian")
	ok("no guardian before anybody is there", not gift.figure.visible)
	await stand(below(0.2, -59.0))
	ok("on foot into the room", await way([[0.0, -66.0]]))
	ok("one may skip", await offers("DO_SKIP"))
	ok("and reads which key", "E" in texts(quest.hud) and said("DO_SKIP"))
	var poses := []
	var lines := []
	var free := [true]
	await until(
		func() -> bool:
			if not gift.figure.pose in poses:
				poses.append(gift.figure.pose)
			for i in [1, 2, 3]:
				if said("GUARDIAN_%d" % i) and not i in lines:
					lines.append(i)
			free[0] = free[0] and not walker.rooted
			return lines.size() == 3 and gift.offered,
		30.0
	)
	same("it wakes, kneels and offers", poses.filter(func(p: String) -> bool: return p != "" and p != "sleep"), ["wake", "kneel", "offer"])
	same("its three sentences, in their order", lines, [1, 2, 3])
	ok("one can walk all the time", free[0])
	ok("stone breathes, also in writing", "SOUND_GUARDIAN" in heard)
	ok("the rings stand in one plane", trial.rings_ == null or trial.aligned > 0.99)
	same("nothing has been given yet", [quest.snap.mine.rewarded, quest.snap.stage], [false, "guardian"])
	await to_the_hands()
	await tap(KEY_E)
	ok("the rules give it", await until(func() -> bool: return quest.snap.mine.rewarded))
	same("the reward, once", rewards(), 1)
	same("the stage", quest.snap.stage, "kingdom")
	ok("one reads what it is", await until(func() -> bool: return said("SHARD_FULL") and said("GIFT_NOTE")))
	ok("the shard has left the hands", await until(func() -> bool: return not shard_there()))
	ok("the guardian rests", await until(func() -> bool: return gift.figure.pose == "rest"))
	ok("the clue is one's own", "kingdom_remembered" in quest.snap.mine.clues)
	await tap(KEY_E)
	ok("E closes the page", not quest.hud.card.visible)
	await tap(KEY_J)
	ok("the journal has the clue", tr("CLUE_KINGDOM_REMEMBERED") in texts(quest.journal))
	ok("what one carries", tr("SHARD_FULL") in texts(quest.journal))
	ok("and what the guardian has said", tr("VOICE_GUARDIAN") in texts(quest.journal))
	await tap(KEY_J)
	quest.do("finish_guardian")
	await frames(10)
	same("asked for again, nothing more is given", rewards(), 1)


func test_the_gate_leads_to_the_kingdom() -> void:  # goes on where the last one ended
	ok("it stands open", await until(func() -> bool: return gift.gate.open))
	ok("on foot round the guardian", await way([[2.1, -80.4], [2.1, -87.6], [0.0, -88.2]]))
	await look_at_(quest.place("kingdom_gate") + Vector3.UP * 1.3)
	ok("E leads on", await offers("DO_VISIT"))
	await tap(KEY_E)
	ok("into the kingdom", await until(func() -> bool: return kingdom.came == 1))
	await stand(below(0.0, -70.0))
	await look_at_(quest.place("kingdom_gate") + Vector3.UP * 1.3)
	same("not from afar", quest.offered, {})


# ---- skipped
func test_skipped_and_still_rewarded() -> void:  # set down in the room
	await open_("skip.json", "guardian")
	await stand(below(0.0, -66.0))
	ok("one may skip", await offers("DO_SKIP"))
	await tap(KEY_E)
	await frames(20)
	ok("but not by a short press: that may be for the own God Shard", not quest.snap.mine.rewarded and gift.t >= 0.0)
	ok("which stays away as long as E belongs to the scene", walker.using)
	await long(KEY_E)
	ok("the reward comes all the same", await until(func() -> bool: return quest.snap.mine.rewarded))
	same("once", rewards(), 1)
	ok("and one reads what it is", await until(func() -> bool: return said("SHARD_FULL")))
	ok("no voice goes on", quest.spoken_.is_empty())
	ok(
		"the guardian rests, the shard is gone",
		await until(func() -> bool: return gift.figure.visible and gift.figure.pose == "rest" and not shard_there())
	)
	await tap(KEY_E)
	await frames(30)
	await tap(KEY_E)
	await frames(10)
	same("pressed again it does nothing", [rewards(), kingdom.came], [1, 0])


func test_nobody_is_in_the_way() -> void:  # the guardian is solid, and one gets round it on both sides
	await way([[0.0, -78.0]])
	ok("one does not walk through it", not await go(below(0.0, -84.5), 0.3, 4.0))
	ok("left of it", await way([[2.1, -80.0], [2.1, -87.6], [0.0, -88.2]]))
	ok("and right of it back", await way([[-2.1, -87.6], [-2.1, -80.0], [0.0, -70.0]]))


func test_it_waits_until_there_is_room() -> void:  # set down where it wants to rise, before it is loaded: else it could have begun already
	await stand(below(0.0, -83.6))
	await open_("room.json", "guardian")
	ok("one is asked to step back", await until(func() -> bool: return said("GUARDIAN_ROOM"), 8.0))
	ok("nothing comes up under one's feet", not gift.figure.visible and not gift.solid)
	ok("one walks away freely", await way([[0.0, -78.0]]))
	ok("then it rises", await until(func() -> bool: return gift.figure.visible))


# ---- little motion, no sound
func test_with_little_motion_and_no_sound() -> void:
	main.menu.kept.calm = true
	await stand(by_seal(0.0, 10.65))  # not where the test before has ended: the scene would begin before one looks
	await open_("calm.json", "guardian")
	await until(func() -> bool: return quest.audio.done, 40.0)
	quest.audio.streams.clear()  # nothing can be heard
	await stand(below(0.0, -66.0))
	ok("it comes by a fade", await until(func() -> bool: return gift.figure.visible))
	var moved := []
	var seen := []
	var was := [Vector3.INF]
	await until(
		func() -> bool:
			var p: Vector3 = gift.figure.joint("Head")
			if was[0].is_finite() and p.distance_to(was[0]) > 0.001:
				moved.append(p)
			was[0] = p
			seen.append(gift.figure.seen)
			return gift.offered and gift.figure.seen >= 1.0,
		20.0
	)
	same("it does not move", moved.size(), 0)
	ok("from nothing to all of it", seen.min() < 0.3 and seen.max() >= 1.0)
	ok("the sound is written", "SOUND_GUARDIAN" in heard)
	ok("so is the voice", await until(func() -> bool: return said("GUARDIAN_3"), 25.0))
	await to_the_hands()
	var jump := [0.0]
	var last := [gift.figure.seen]
	var bad := [""]
	var watch := func() -> void:  # every single picture, from before the key is pressed
		var now: float = gift.figure.seen
		jump[0] = maxf(jump[0], absf(now - last[0]) / maxf(root.get_process_delta_time(), 0.001))
		last[0] = now
		if gift.figure._k < 1.0:
			bad[0] = "it moved"
	process_frame.connect(watch)
	await tap(KEY_E)
	ok("the reward", await until(func() -> bool: return quest.snap.mine.rewarded))
	ok("it rests in the end", await until(func() -> bool: return gift.figure.pose == "rest" and gift.figure.seen >= 1.0, 10.0))
	process_frame.disconnect(watch)
	ok("and comes there by a fade, not at once (%.1f a second at most)" % jump[0], jump[0] < 3.0 and jump[0] > 0.0)
	same("without a movement", bad[0], "")
	ok("and what it is", await until(func() -> bool: return said("SHARD_FULL")))
	main.menu.kept.calm = false


# ---- saved and loaded
func again_from_file(file: String) -> void:
	quest.bridge.store.finish()
	await open_(file)


func test_loaded_before_in_and_after_the_scene() -> void:
	await open_("saved.json", "guardian")
	await again_from_file("saved.json")
	same("before the scene: the same stage", quest.snap.stage, "guardian")
	await stand(below(0.0, -66.0))
	ok("the scene comes", await until(func() -> bool: return gift.figure.visible))
	await until(func() -> bool: return gift.figure.pose == "kneel")
	await again_from_file("saved.json")
	same("in the middle: nothing is lost and nothing given", [quest.snap.stage, quest.snap.mine.rewarded], ["guardian", false])
	await stand(below(0.0, -66.0))
	ok("one may skip what one has seen", await offers("DO_SKIP"))
	await until(func() -> bool: return gift.offered, 20.0)
	await to_the_hands()
	await tap(KEY_E)
	ok("the shard is given", await until(func() -> bool: return quest.snap.mine.rewarded))
	await again_from_file("saved.json")
	await stand(below(0.0, -66.0))
	await frames(10)
	same("after it: no scene, and it rests there", [gift.t < 0.0, gift.figure.visible, gift.figure.pose], [true, true, "rest"])
	same("no second reward, no shard", [rewards(), shard_there()], [0, false])
	ok("all rooms are light", full())
	ok("the gate is open", gift.gate.open)
	await frames(60)
	same("nothing to skip", quest.offered, {})
	ok("what it said stands in the journal", quest.kept.has("VOICE_GUARDIAN"))


# ---- who has it already
func test_a_second_journey_gives_no_second_shard() -> void:
	await open_("again.json", "guardian")
	quest.bridge.store.state.players[quest.bridge.store.token].shards.append("remembrance")  # from an earlier journey
	quest.bridge.was = ""
	await until(func() -> bool: return quest.snap.mine.rewarded)
	await stand(below(0.0, -66.0))
	ok("the scene comes all the same", await until(func() -> bool: return gift.figure.visible))
	ok("the rooms are still as they were", gift.glow == 0.0)
	await until(func() -> bool: return gift.offered, 20.0)
	await to_the_hands()
	await tap(KEY_E)
	ok("the journey ends", await until(func() -> bool: return quest.snap.stage == "kingdom"))
	ok("one is told that one has it", await until(func() -> bool: return said("GIFT_AGAIN")))
	ok("and not that one gets it", not said("GIFT_NOTE") and rewards() == 0)
	same("one shard", quest.bridge.store.state.players[quest.bridge.store.token].shards, ["remembrance"])


func test_whoever_carries_it_and_has_no_journey() -> void:
	await until(func() -> bool: return full(), 10.0)
	quest.leave_run()
	await until(func() -> bool: return quest.snap.id == "")
	await frames(20)
	same("may stay", main.space_at(walker.position), 3)
	ok("everything is still restored", full() and gift.gate.open and gift.figure.pose == "rest" and not shard_there())


# ---- two of one journey. The friend is only known to the rules: what they do is told as the host would hear it
func with_friend(file: String) -> void:
	await open_(file, "guardian")
	var state: RefCounted = quest.bridge.store.state
	var run: Dictionary = state.run_of(quest.bridge.store.token)
	run.members.append(FRIEND)
	state.member_of[FRIEND] = run.id
	main.net.players[5] = {"name": "Ila", "at": below(1.5, -66.0)}
	quest.bridge.tokens[5] = FRIEND
	quest.bridge.was = ""
	await until(func() -> bool: return 5 in quest.snap.members)


func friend_gone() -> void:
	quest.bridge.tokens.clear()
	main.net.players.erase(5)


func test_one_skips_and_the_other_looks_on() -> void:
	await with_friend("two.json")
	await stand(below(0.0, -66.0))
	await until(func() -> bool: return gift.figure.pose == "kneel", 15.0)
	quest.bridge._acted(5, "finish_guardian", {})
	ok("the rules have given it to both", await until(func() -> bool: return quest.snap.mine.rewarded))
	same(
		"each once",
		news.filter(func(e: Dictionary) -> bool: return e.what == "reward").map(func(e: Dictionary) -> int: return e.who),
		[1, 5]
	)
	ok("the own scene goes on", gift.t >= 0.0 and gift.figure.pose == "kneel")
	ok("nothing is told before its time", not said("GIFT_NOTE") and not said("NEWS_REWARD"))
	ok("nor are the rooms light", gift.glow == 0.0)
	ok("the shard still waits", shard_there())
	await until(func() -> bool: return gift.offered, 20.0)
	await to_the_hands()
	await tap(KEY_E)
	ok("now one reads of it", await until(func() -> bool: return said("GIFT_NOTE")))
	ok("the rooms are restored", await until(full, 15.0))
	same("still once", rewards(), 1)
	friend_gone()


func test_whoever_was_away_finds_it_done() -> void:
	await with_friend("away.json")
	await stand(below(0.0, 0.0))
	quest.bridge._acted(5, "finish_guardian", {})
	ok("one hears of it wherever one is", await until(func() -> bool: return said("NEWS_REWARD")))
	await stand(below(0.0, -66.0))
	await frames(10)
	same("no scene any more", [gift.t < 0.0, gift.figure.pose, shard_there()], [true, "rest", false])
	friend_gone()


# ---- the restored rooms
func test_all_rooms_are_restored() -> void:
	await open_("rooms.json", "guardian")
	var before := lights()
	await stand(below(0.0, -66.0))
	await offers("DO_SKIP")
	await long(KEY_E)
	ok("the light has come", await until(full, 15.0))
	var after := lights()
	same("in every room", before.keys().filter(func(l: String) -> bool: return after[l] <= before[l]), [])
	same("no wall changes before one's eyes", [gift.whole.trial, gift.whole.echo], [false, false])
	for q: Array in [["trial", 0.0, -66.0], ["echo", 0.0, -44.0], ["hall", 0.0, -16.0]]:
		await stand(below(q[1], q[2]))
		ok("people of long ago in the %s" % q[0], await until(func() -> bool: return gift.people_in(q[0]) > 0))
	ok("the walls of the last room are whole again when one comes back", gift.whole.trial)
	var bodies: Array = gift.crowd.map(
		func(c: Dictionary) -> int: return c.body.find_children("*", "CollisionObject3D", true, false).size()
	)
	same("nobody can bump into them", bodies.max(), 0)


func lights() -> Dictionary:
	var out := {}
	for l: String in ["vestibule", "hall", "echo", "trial"]:
		var v: Variant = quest.kit.mats[l].Limestone.get_shader_parameter("candle_strong")
		out[l] = v if v != null else gift.PLAIN.candle_strong  # nobody has said anything yet: what the shader takes
	return out


func test_a_light_never_jumps() -> void:
	await open_("jump.json", "guardian")
	await stand(below(0.0, -66.0))
	await offers("DO_SKIP")
	var most := [0.0]
	var was := [lights().trial]
	var slowest := [0.0]
	await long(KEY_E)
	await until(
		func() -> bool:
			var now: float = lights().trial
			most[0] = maxf(most[0], absf(now - was[0]) / maxf(root.get_process_delta_time(), 0.001))
			slowest[0] = maxf(slowest[0], root.get_process_delta_time())
			was[0] = now
			return full(),
		15.0
	)
	ok("it grows by %.2f a second at most" % most[0], most[0] < 1.5 and most[0] > 0.0)


# ---- the oasis
func test_from_the_oasis_for_who_carries_the_shard() -> void:  # set down on the bank
	await open_("oasis.json", "oasis")
	var stone: Vector3 = desert.stone_at()
	await stand(stone + Vector3(-2.0, 0.4, 0.0))
	await frames(20)
	await look_at_(stone)
	ok("nobody else sees a stone or a prompt", quest.offered.get("text") != "DO_VISIT" and not desert.stone_shown())
	await open_("oasis.json", "kingdom")
	await stand(stone + Vector3(-2.0, 0.4, 0.0))
	await frames(20)
	await look_at_(stone)
	ok("the stone is there", desert.stone_shown())
	ok("E leads on", await offers("DO_VISIT"))
	await tap(KEY_E)
	ok("into the kingdom", await until(func() -> bool: return kingdom.came == 1))
	walker.turn += PI
	await frames(4)
	ok("not with the back to it", quest.offered.get("text") != "DO_VISIT")


# ---- behind the loading picture everything is shown once. Afterwards it must stand as the rules say, before any other news comes
func test_as_the_loading_picture_leaves_it() -> void:
	for q: Array in [["guardian", false], ["kingdom", true]]:
		await open_("picture-%s.json" % q[0], q[0])
		var start := walker.position
		quest.warming = true  # the steps of warm() in quest.gd. It waits for pictures, and here nothing is drawn
		for p: Node in quest.parts:
			p.follow({"seal_open": true, "hall_open": true, "echo_solved": true})
			p.warm(true)
		walker.position = below(0.0, -76.5)
		await frames(6)
		for p: Node in quest.parts:
			p.warm(false)
			p.follow(quest.snap)
		quest.warming = false
		walker.position = start
		same("%s: is the oasis stone there" % q[0], desert.back.node.visible, q[1])
		same("%s: is all restored" % q[0], [gift.glow, gift.gate.open, gift.whole.trial], [1.0 if q[1] else 0.0, q[1], q[1]])
		same("%s: is the guardian there" % q[0], [gift.figure.visible, gift.figure.seen], [q[1], 1.0 if q[1] else 0.0])
		ok("%s: no scene has begun" % q[0], gift.t < 0.0)
