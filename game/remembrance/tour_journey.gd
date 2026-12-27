extends "res://remembrance/test_base.gd".Tour
# Pictures of the ways between the parts, in the running game: from the hands of the guardian through the gate into the city, out by the arch, and from the oasis in and out again.
# --quest-tour DIR --part journey, also with --quality low, --calm, --sun 270. It tells how long the slowest picture of each step took.


func see() -> void:
	await begin("guardian")
	var gift: Node3D = quest.get_node("gift")
	var city: Node3D = quest.get_node("kingdom")
	await below(0.6, -73.0, Vector3(0, 2.4, -84))
	await long(KEY_E)
	await wait(2.5)
	await shot("j1-gift")
	await tap(KEY_E)
	await until(func() -> bool: return gift.gate.open)
	await below(2.1, -87.0, Vector3(0, 1.5, -90.5))
	await wait(0.5)
	await shot("j2-gate")
	fresh("the gift")
	await below(0.0, -88.2, Vector3(0, 1.3, -90.5))
	tell("before the gate E offers %s" % quest.offered.get("text", "FAULT, nothing"))
	await tap(KEY_E)
	await arrives(city, true)
	fresh("through the gate into the city")
	await wait(0.4)
	await shot("j3-city")
	walker.turn += PI
	await wait(0.4)
	await shot("j4-arch")
	fresh("in the city")
	tell("at the arch E offers %s" % quest.offered.get("text", "FAULT, nothing"))
	await tap(KEY_E)
	await arrives(city, false)
	fresh("out by the arch")
	await wait(0.4)
	await shot("j5-before-the-gate")
	var stone: Vector3 = quest.get_node("desert").stone_at()
	await stand(stone + Vector3(-9.0, 0, 5.0), 0.0)
	await look_at_(stone + Vector3.UP * 0.4)
	await wait(0.6)
	await shot("j6-stone-far")
	await stand(stone + Vector3(-2.2, 0, 0), 0.0)
	await look_at_(stone + Vector3.UP * 0.4)
	fresh("at the oasis")
	await shot("j7-stone")
	tell("at the stone E offers %s" % quest.offered.get("text", "FAULT, nothing"))
	await tap(KEY_E)
	await arrives(city, true)
	fresh("from the oasis into the city")
	await wait(0.4)
	await shot("j8-city")
	quest.journal.back()  # what the button of the journal does
	await arrives(city, false)
	fresh("home to the oasis")
	await wait(0.4)
	await shot("j9-oasis")
	tell("on the bank again: %s" % fine(main.space_at(walker.position) == 2 and walker.position.distance_to(stone) < 3.5))


func arrives(city: Node3D, there: bool) -> void:
	await until(func() -> bool: return quest.State.in_room(walker.position, "kingdom") == there and city.goes == "")
	tell("%s: %s" % ["in the city" if there else "out of it", fine(quest.State.in_room(walker.position, "kingdom") == there)])


func until(good: Callable) -> void:
	var end := Time.get_ticks_msec() + 9000
	while not good.call() and Time.get_ticks_msec() < end:
		await main.get_tree().process_frame


func below(x: float, z: float, to: Vector3) -> void:
	await stand(main.SANCTUARY + Vector3(x, 0, z), 0.0)
	await look_at_(main.SANCTUARY + to)
