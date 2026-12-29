extends "res://remembrance/test_base.gd"
# Remembrance from one stage into the next, with real keys and real physics: the ways between parts that are each tested alone elsewhere. Where somebody is set down, the test says so.
# uv run play.py remembrance
# needs the land
# parts: end slow
const PLAYED := {
	"end": ["it_sleeps_until_somebody_comes", "from_the_gift_into_the_kingdom_and_home", "from_the_oasis_on_another_day"],
	"slow": ["the_walk_steers_as_well_on_a_slow_computer"]
}
var gift: Node3D
var city: Node3D
var news := []


func open_(file: String, stage := "") -> void:
	await begin(file, stage)
	gift = quest.get_node("gift")
	city = quest.get_node("kingdom")
	quest.bridge.event.connect(func(e: Dictionary) -> void: news.append(e.what))


func way(path: Array, near := 0.4) -> bool:  # on foot from point to point, from the middle of the sanctuary: [x, z]
	for q: Array in path:
		if not await go(main.SANCTUARY + Vector3(q[0], 0, q[1]), near, 16.0):
			print("    stands at %.2v, wanted %s" % [walker.position - main.SANCTUARY, q])
			return false
	return true


func use(what: String, p: Vector3, text: String) -> void:  # looks there and presses E
	await look_at_(p)
	var there := await until(func() -> bool: return quest.offered.get("text") == text)
	ok(what if there else "%s: E offers %s" % [what, quest.offered.get("text")], there)
	await tap(KEY_E)


func in_city() -> bool:
	return await until(func() -> bool: return quest.State.in_room(walker.position, "kingdom") and city.goes == "" and not walker.rooted)


func in_trial() -> bool:
	return await until(func() -> bool: return quest.State.in_room(walker.position, "trial") and city.goes == "" and not walker.rooted)


func on_the_bank() -> bool:
	return await until(func() -> bool: return main.space_at(walker.position) == 2 and city.goes == "" and not walker.rooted)


func asleep() -> bool:  # nobody sees it, so it needs no time: its people stand still
	var c: Node = city.citizens[0].body if city.citizens.size() > 0 else city.shell
	return not city.shell.visible and not city.shell.can_process() and not c.can_process()


func awake() -> bool:
	return city.shell.visible and city.shell.can_process() and city.citizens[0].body.can_process()


func test_it_sleeps_until_somebody_comes() -> void:  # it cost 8 ms of every picture in the whole desert
	await open_("end.json", "tablet")
	await stand(quest.place("marker_0") + Vector3(-3, 0.05, 0))
	await until(func() -> bool: return city.ready_to and city.citizens.size() > 0, 20.0)
	await frames(10)
	ok("the city is built", city.citizens.size() > 0)
	ok("and sleeps, though nobody has been there yet", asleep())
	var there := walker.position  # as warm() does behind the loading picture: there everything is drawn once, without a sound
	quest.warming = true
	walker.position = quest.place("kingdom_entry") + Vector3.UP * 0.05
	await frames(20)
	ok("behind the loading picture it is awake, and silent", awake() and city.sings.is_empty())
	quest.warming = false
	walker.position = there
	await frames(20)
	ok("and sleeps again after it", asleep() and city.sings.is_empty())
	main.net.players[77] = {"at": quest.place("kingdom_entry"), "name": "B"}  # each computer shows only what its own player sees
	await frames(20)
	ok("somebody else walks there: here it goes on sleeping", asleep() and city.sings.is_empty())
	main.net.players[77].at = there
	walker.position = quest.place("kingdom_entry") + Vector3.UP * 0.05
	await frames(20)
	ok("somebody else stays in the desert: for who is there it is awake, with its sounds", awake() and city.sings.size() == 4)
	main.net.players.erase(77)
	walker.position = there
	await frames(20)
	ok("and sleeps behind one", asleep() and city.sings.is_empty())


func out_by_the_arch() -> void:
	ok("through the market and back to the arch", await way([[136, 0], [143, 0], [152, 0], [143, 0], [136, 0], [129.4, 0]]))
	await use("the arch leads out", quest.place("return_arch") + Vector3.UP * 1.5, "DO_RETURN")


func test_from_the_gift_into_the_kingdom_and_home() -> void:  # set down before the door of the trial, and later at the oasis: between them lies only sand that test_desert.gd has walked
	await open_("end.json", "guardian")
	await stand(main.SANCTUARY + Vector3(0, 0.05, -62.0))
	ok("into the room", await way([[0, -66]]))
	ok("skipped", await until(func() -> bool: return quest.offered.get("text") == "DO_SKIP"))
	await long(KEY_E)
	ok("the shard is one's own", await until(func() -> bool: return quest.snap.mine.rewarded and quest.hud.card.visible))
	await tap(KEY_E)
	ok("the gate opens", await until(func() -> bool: return gift.gate.open))
	ok("on foot round the guardian", await way([[2.1, -80.4], [2.1, -87.6], [0.0, -88.2]]))
	await use("E leads on", quest.place("kingdom_gate") + Vector3.UP * 1.3, "DO_VISIT")
	ok("into the city", await in_city())
	ok("which is drawn, and has its people, awake", awake())
	ok("and its sounds", city.sings.size() == 4)
	await out_by_the_arch()
	ok("before the gate again", await in_trial())
	ok("the city is gone and sleeps, and its sounds are over", asleep() and city.sings.is_empty())
	await use("in once more", quest.place("kingdom_gate") + Vector3.UP * 1.3, "DO_VISIT")
	ok("the city", await in_city())
	ok("awake again, with its sounds", awake() and city.sings.size() == 4)
	await tap(KEY_J)
	var back: Array = quest.journal.foot.get_children().filter(func(b: Node) -> bool: return b is Button and b.text == tr("DO_RETURN"))
	same("the journal leads out as well", back.size(), 1)
	ok("while the city still speaks to one", quest.speaks == "KINGDOM_NAME" and not quest.spoken_.is_empty())
	if back.size() == 1:
		back[0].pressed.emit()
	ok("before the gate", await in_trial())
	ok("the journal is closed", not quest.journal.visible)
	ok("and what it still had to say is not said here", quest.spoken_.is_empty())
	var bank: Vector3 = quest.place("oasis") + Vector3(-23.0, 0, -4.0)
	await stand(Vector3(bank.x, main.ground_at(bank.x, bank.z) + 0.05, bank.z))
	await from_the_bank()
	same("one reward in all this", news.count("reward"), 1)
	same("the journey is whole", quest.snap.stage, "kingdom")


func from_the_bank() -> void:
	var stone: Vector3 = quest.get_node("desert").stone_at()
	await go(stone + Vector3(-2.2, 0, 0), 0.4)
	await use("the stone at the oasis", stone + Vector3.UP * 0.4, "DO_VISIT")
	ok("leads there too", await in_city())
	ok("and it is awake, with its sounds", awake() and city.sings.size() == 4)
	await out_by_the_arch()
	ok("and back to its bank", await on_the_bank())
	ok("behind one it sleeps", await until(asleep) and city.sings.is_empty())
	ok("beside the stone (%.1f m)" % walker.position.distance_to(stone), walker.position.distance_to(stone) < 3.5)
	ok("on the sand", absf(walker.position.y - main.ground_at(walker.position.x, walker.position.z)) < 0.2)


func test_from_the_oasis_on_another_day() -> void:  # the game was closed meanwhile
	news.clear()
	await open_("end.json")
	ok("the shard is still one's own", quest.snap.mine.rewarded)
	var bank: Vector3 = quest.place("oasis") + Vector3(-23.0, 0, -4.0)
	await stand(Vector3(bank.x, main.ground_at(bank.x, bank.z) + 0.05, bank.z))
	await from_the_bank()
	same("nothing is given a second time", news.count("reward"), 0)


func test_the_walk_steers_as_well_on_a_slow_computer() -> void:  # tour_journey.gd, --walk: with 25 pictures a second it went round a point on the free floor of a house until it gave up (2026-12-29)
	await open_("slow.json", "tablet")
	var tour: RefCounted = load("res://remembrance/tour_journey.gd").new()
	tour.main = main
	tour.walker = walker
	tour.quest = quest
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 120
	for each: int in [25, 60, 0]:
		Engine.max_fps = each
		tour.faults = 0
		await stand(tour.home("center", 3.1, -2.3) + Vector3.UP * 0.05, PI)
		var began := Time.get_ticks_msec()
		for q: Array in [[2.9, -1.0], [2.4, 1.6], [-1.2, 1.6], [-2.6, 2.4], [-2.6, 7.5]]:  # out of the merchant's house, as in the walk
			await tour.on(tour.home("center", q[0], q[1]), 0.35, 20.0)
		var s := (Time.get_ticks_msec() - began) / 1000.0
		ok("%d pictures a second: out of the house in %.1f s, %d times stuck" % [each, s, tour.faults], tour.faults == 0 and s < 9.0)
	Engine.max_fps = 0
	Engine.time_scale = FASTER
	Engine.physics_ticks_per_second = 120 * FASTER
