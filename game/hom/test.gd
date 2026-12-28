extends "../ritual/test.gd"
var strangers := 0


class Shield:  # somebody works at this computer while the test runs: their keys and mouse stay out
	extends Node
	var test: RefCounted

	func _input(e: InputEvent) -> void:
		if e.device != MINE and (e is InputEventKey or e is InputEventMouse):
			test.strangers += 1
			get_viewport().set_input_as_handled()


func click(b: MouseButton, on: bool) -> void:
	mouse[b] = on
	var e := InputEventMouseButton.new()
	e.device = MINE
	e.button_index = b
	e.pressed = on
	e.button_mask = (1 if mouse.get(MOUSE_BUTTON_LEFT, false) else 0) | (2 if mouse.get(MOUSE_BUTTON_RIGHT, false) else 0)
	e.position = Vector2(300, 200)
	Input.parse_input_event(e)


# uv run play.py --hom DIR [--part rules,stores,void,night,cost,craft,offer,pull,grass,cord,finds,stand,drop]: a player with real keys stores things, looks into the void and throws them out. Pictures go to DIR, which must exist
func run(m: Node3D) -> void:
	main = m
	dir = main.args.hom
	var shield := Shield.new()
	shield.test = self
	main.get_tree().root.add_child(shield)
	main.walker.begin()
	main.net.state = "alone"
	var part: String = main.args.get("part", "rules,stores,void,night")
	main.play(1)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE  # leaves the mouse to whoever works at this computer
	await wait(3.5)
	if "rules" in part:
		await rules()
	if "stores" in part:
		await stores()
	if "void" in part:
		await looks_in(false)
	if "night" in part:
		await looks_in(true)
	if "cost" in part:
		await costs()
	if "craft" in part:
		await crafts()
	if "offer" in part:
		await offers()
	if "grass" in part:
		await grass()
	if "friend" in part:
		await friend()
	if "held" in part:
		await holds()
	if "cut" in part:
		await cuts()
	if "cord" in part:
		await twists()
	if "work" in part:
		await workers()
	if "pull" in part:
		await pulls()
	if "arms" in part:
		await arms_reach()
	if "film" in part:
		await films()
	if "finds" in part:
		await finds()
	if "stand" in part:
		await stands()
	if "drop" in part:
		await drops()
	print("HOM kept out %d real keys and movements of the mouse" % strangers)
	main.get_tree().quit()


func ok(what: String, good: bool) -> void:
	print("HOM %s  %s" % ["pass" if good else "FAIL", what])
	if not good:
		var h: Node3D = main.hom
		var r: Node3D = main.ritual
		print(
			(
				"    may %s, F %.2f, open %.2f, acts %d, held %s, menu %s %s, rite %.2f %.2f, %s, at %s, %d fps"
				% [
					h.may(),
					h.down,
					h.open,
					h.acts.size(),
					main.walker.held,
					main.menu.open,
					main.menu.typing,
					r.t,
					r.s,
					main.net.state,
					main.walker.position,
					Engine.get_frames_per_second()
				]
			)
		)


func thing(kind: String) -> Node3D:
	for g: Node3D in main.hom.goods.loose:
		if g.kind == kind and not main.craft.finds.mine(g):  # not the stones along the path
			return g
	return null


func see(kind: String, away := 1.9, from := PI) -> void:  # stands before it and looks at it
	var c: Vector3 = thing(kind).center()
	var at := Vector2(c.x, c.z) + Vector2(sin(from), cos(from)) * away
	put(at.x, at.y, rad_to_deg(from))
	await wait(0.15)
	look(c)
	await wait(0.15)


func look(c: Vector3) -> void:
	var to: Vector3 = c - main.walker.cam.global_position
	main.walker.turn = atan2(-to.x, -to.z)
	main.walker.tilt = atan2(to.y, Vector2(to.x, to.z).length())


func turn_to(spot: Vector3) -> void:  # inside the void, with the mouse
	for i in 5:  # the window may be smaller than the picture, then the mouse counts more
		var to: Vector3 = spot - main.hom.space.cam.position
		var off: Vector2 = Vector2(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length())) - main.hom.space.look
		var e := InputEventMouseMotion.new()
		e.device = MINE
		e.relative = Vector2(-wrapf(off.x, -PI, PI), -off.y) / 0.0021 * 0.8
		Input.parse_input_event(e)
		await main.get_tree().process_frame
		await main.get_tree().process_frame


func see_all() -> void:  # looks at the pebble, wherever it was laid
	look(thing("cobble").center())
	await wait(0.5)


func tap(k := KEY_F) -> void:
	press(k, true)
	await wait(0.08)
	press(k, false)
	await main.get_tree().process_frame
	await main.get_tree().process_frame


func rules() -> void:
	var h: Node3D = main.hom
	var all: int = h.goods.loose.size()
	var stones: int = h.goods.loose.filter(func(g: Node3D) -> bool: return main.craft.finds.mine(g)).size()  # those along the path
	var low := 0.0
	for g: Node3D in h.goods.loose:
		var s: Vector3 = h.Goods.size(g.kind)
		var b := g.global_basis
		var half_ := (absf(b.x.y) * s.x + absf(b.y.y) * s.y + absf(b.z.y) * s.z) * 0.5
		low = maxf(low, absf(g.center().y - half_ - main.ground_at(g.center().x, g.center().z)))
	ok(
		"%d things and %d stones lie on the ground, at most %.2f m off it" % [all - stones, stones, low],
		all - stones == 13 and stones > 0 and low < 0.4
	)
	ok(
		"they rest: %d of them" % h.goods.loose.filter(func(g: RigidBody3D) -> bool: return g.linear_velocity.length() < 0.05).size(),
		h.goods.loose.all(func(g: RigidBody3D) -> bool: return g.linear_velocity.length() < 0.05)
	)
	main.walker.tilt = 1.2
	await wait(0.2)
	await tap()
	await wait(0.3)
	ok("F at the sky stores nothing", h.acts.is_empty() and h.inside.is_empty())
	for kind: String in ["jug_a", "wardrobe_a", "firewood", "firewood", "firewood"]:
		await see(kind, 1.5 if kind != "wardrobe_a" else 2.6)
		ok("%s: the eyes find it" % kind, h.target != null and h.target.kind == kind)
		if h.target == null:
			var cam: Camera3D = main.walker.cam
			var q := PhysicsRayQueryParameters3D.create(cam.global_position, thing(kind).center(), 7)
			print(
				(
					"    looks %.3f rad beside it, turn %.2f tilt %.2f"
					% [(-cam.global_basis.z).angle_to(thing(kind).center() - cam.global_position), main.walker.turn, main.walker.tilt]
				)
			)
			print(
				(
					"    eyes %s, thing %s, over the ground %.2f, between %s"
					% [
						cam.global_position,
						thing(kind).center(),
						thing(kind).center().y - main.ground_at(thing(kind).center().x, thing(kind).center().z),
						main.get_world_3d().direct_space_state.intersect_ray(q)
					]
				)
			)
			continue
		var g: Node3D = h.target
		await tap()
		await wait(0.1)
		ok("  it is on its way", h.acts.size() == 1 and g.freeze)
		await wait(1.7)
		ok("  and stored: %s" % h.inside, h.inside.has(kind) and not is_instance_valid(g))
	ok("three of the same are one bundle", h.inside.firewood == 3 and h.goods.loose.size() == all - 5)
	put(-3, 4, 180, -5)
	await wait(0.3)
	press(KEY_F, true)
	await wait(1.6)
	await turn_to(h.space.things[0].spot)
	await wait(0.2)
	ok("F held: the void is open, %s chosen" % h.chosen, h.open == 1.0 and h.chosen != "")
	var first: String = h.chosen
	var before: int = h.inside[first]
	click(MOUSE_BUTTON_LEFT, true)
	click(MOUSE_BUTTON_LEFT, false)
	await wait(0.7)
	ok("a click throws it out", h.inside.get(first, 0) == before - 1 and main.words.charge == 0.0)
	await wait(2.0)
	var g := thing(first)
	ok(
		"it lies %.1f m before the player" % g.global_position.distance_to(main.walker.position),
		g.laid and g.center().distance_to(main.walker.position) > 0.7 and g.center().distance_to(main.walker.position) < 3.5
	)
	for i in 40:  # looks round for the next one and clicks
		var rest: Array = h.space.things.filter(func(t: Object) -> bool: return t.age < 0.0)
		if rest.is_empty():
			break
		await turn_to(rest[0].spot)
		await wait(0.1)
		click(MOUSE_BUTTON_LEFT, true)
		click(MOUSE_BUTTON_LEFT, false)
		await wait(0.2)
	press(KEY_F, false)
	await wait(1.6)
	for q: Node3D in h.goods.loose:
		var up: Vector3 = q.global_basis.y
		print(
			(
				"HOM   %s %.1f m away, its middle %.2f m over the ground, leans %.0f degrees"
				% [
					q.kind,
					q.center().distance_to(main.walker.position),
					q.center().y - main.ground_at(q.center().x, q.center().z),
					rad_to_deg(up.angle_to(Vector3.UP))
				]
			)
		)
	ok("one click after the other empties it: %s" % h.inside, h.inside.is_empty() and h.open == 0.0 and h.goods.loose.size() == all)
	await wait(2.5)
	var worst := 0.0
	for q: Node3D in h.goods.loose:
		var deep: float = q.center().y - main.ground_at(q.center().x, q.center().z)
		worst = minf(worst, deep)
		if deep < -0.1:
			print("HOM   fell: %s, %.2f m, at %s, the player at %s" % [q.kind, deep, q.center(), main.walker.position])
	ok("nothing has fallen through the land: %.2f m; put back: %s" % [worst, h.goods.caught], worst > -0.1)
	ok(
		"20, 26, 28, 30 m³ with 0 to 3 God Shards",
		[0, 1, 2, 3].map(func(n: int) -> int: return roundi(h.holds_up_to(n))) == [20, 26, 28, 30]
	)
	h.inside = {"wardrobe_a": 18, "chest_a": 2}
	await see("stool_a", 1.5)
	var s: Node3D = h.target
	h.inside.wardrobe_a = floori(20.0 / h.Goods.room("wardrobe_a"))
	h.inside.chest_a = 0
	while h.full() + h.Goods.room("stool_a") <= 20.0:
		h.inside.chest_a += 1
		if h.full() > 20.0:
			break
	await tap()
	await wait(0.35)
	await shot("full")
	await wait(1.5)
	ok("full: %.2f m³, the stool stays outside" % h.full(), is_instance_valid(s) and not s.freeze and not h.inside.has("stool_a"))
	h.inside.clear()
	await see("stool_a", 1.5)
	main.menu.open = true
	await tap()
	await wait(0.3)
	main.menu.open = false
	ok("nothing is stored behind the menu", h.acts.is_empty())
	press(KEY_W, true)  # walks against things
	await see("chest_a", 3.0)
	var c := thing("chest_a").global_position
	await wait(2.0)
	press(KEY_W, false)
	ok(
		"walked against the chest: it moved %.2f m" % thing("chest_a").global_position.distance_to(c),
		main.walker.position.y - main.ground_at(main.walker.position.x, main.walker.position.z) < 1.0
	)


func stores() -> void:
	var h: Node3D = main.hom
	h.lay()  # everything stands where it stood in the beginning
	await wait(0.5)
	put(-2.6, 4.6, 172, -14)
	for g: Node3D in h.goods.loose:
		var x := g.global_position.x
		var z := g.global_position.z
		print(
			(
				"    %s stands %.0f degrees off, the land %.0f, turns %s"
				% [
					g.kind,
					rad_to_deg(g.global_basis.y.angle_to(Vector3.UP)),
					rad_to_deg(
						(
							Vector3(
								main.ground_at(x - 0.4, z) - main.ground_at(x + 0.4, z),
								0.8,
								main.ground_at(x, z - 0.4) - main.ground_at(x, z + 0.4)
							)
							. angle_to(Vector3.UP)
						)
					),
					g.sleeping
				]
			)
		)
	await wait(0.6)
	await shot("0-lies")
	for q: Array in [["stool_a", 1.7], ["wardrobe_a", 2.9], ["oak_log", 2.6]]:
		await see(q[0], q[1], 2.9)
		await wait(0.4)
		await shot("%s-0" % q[0])
		await tap()
		var a: Object = h.acts[0]
		for u: float in [0.10, 0.22, 0.36, 0.50, 0.62, 0.74, 0.86, 0.93]:
			while h.acts.size() and a.age / a.long < u:
				await main.get_tree().process_frame
			await shot("%s-%04.2f" % [q[0], u])
		await wait(1.2)


func looks_in(night: bool) -> void:
	var h: Node3D = main.hom
	h.inside = {"stool_a": 1, "wardrobe_a": 1, "oak_log": 1, "jug_a": 1, "chest_a": 1, "firewood": 2, "basket_a": 1}
	put(-3.0, 5.0, 178, -8)
	await wait(0.6)
	main.day.ahead = 60.0 * 18.0 if night else 0.0
	await wait(0.5)
	var n := "night" if night else "day"
	press(KEY_F, true)
	for u: float in [0.08, 0.2, 0.32, 0.45, 0.6, 0.8]:
		while h.open < u:
			await main.get_tree().process_frame
		await shot("open-%s-%04.2f" % [n, u])
	await wait(1.0)
	await shot("open-%s-1" % n)
	var t: Object = h.space.things.filter(func(q: Object) -> bool: return q.kind == ("chest_a" if night else "wardrobe_a"))[0]
	await turn_to(t.spot)
	await wait(0.4)
	await shot("throw-%s-0" % n)
	click(MOUSE_BUTTON_LEFT, true)
	click(MOUSE_BUTTON_LEFT, false)
	await wait(0.1)
	ok("the black hole takes the %s" % t.kind, t.age >= 0.0)
	if t.age < 0.0:
		return
	for u: float in [0.2, 0.35, 0.5, 0.65, 0.8, 1.0, 1.25, 1.6, 2.2]:
		var from: float = t.age
		while t.age < u * 0.85 and t.age < 0.85:
			await main.get_tree().process_frame
		if u > 1.0:
			await wait(0.25)
		await shot("throw-%s-%04.2f" % [n, u])
	press(KEY_F, false)
	while h.open > 0.35:
		await main.get_tree().process_frame
	await shot("throw-%s-back" % n)
	await wait(1.5)


# Whatever lies together and can become something says so
func offers() -> void:
	var h: Node3D = main.hom
	var c: Node3D = main.craft
	await see("cobble", 1.5)
	await wait(0.4)
	ok(
		"the four lie together: %s, %s" % [c.says.text, c.small.text],
		c.offer.get("miss", ["none"]).is_empty() and c.small.text.begins_with("E")
	)
	await shot("offer-all")
	await see("jug_a", 1.4)
	await wait(0.4)
	ok("a jug becomes nothing", c.offer.is_empty())
	for kind: String in ["cobble", "hammer_stone", "branch", "cord_coil"]:
		h.goods.drop(thing(kind))
	h.inside = {"cobble": 1, "branch": 1}
	put(-3.0, 4.5, 180.0, -30)
	await wait(0.4)
	await lay_out(2)
	await see("cobble", 1.4)
	await wait(0.4)
	ok("two of them: %s" % c.small.text, c.offer.get("miss", []).size() == 2)
	await shot("offer-two")
	await tap(KEY_E)
	await wait(0.3)
	ok("E makes nothing of it yet", not c.on() and thing("cobble") != null)
	main.walker.tilt = 0.5
	await wait(0.4)
	ok("looked away, and nothing is written there", c.offer.is_empty() and c.told == 0.0)
	var there: Vector3 = thing("cobble").center()
	var put_ := func(kind: String, x: float, z: float) -> void: h.goods.put(kind, Transform3D(Basis(), there + Vector3(x, 0.15, z)))
	put_.call("cord_coil", 0.35, 0.2)
	await wait(0.8)
	await see("cobble", 1.4)
	await wait(0.4)
	ok("one stone is not enough: %s" % c.small.text, c.small.text == "needs stone")
	put_.call("cobble", -0.35, 0.3)
	await wait(0.8)
	await see("cobble", 1.4)
	await wait(0.4)
	ok("two big stones are: %s" % c.small.text, c.small.text == "E   make it" and c.offer.have.size() == 4)
	await shot("offer-two-stones")
	h.goods.drop(thing("cobble"))
	h.goods.drop(thing("cobble"))
	put_.call("hammer_stone", 0.0, 0.0)
	await wait(0.8)
	await see("hammer_stone", 1.4)
	await wait(0.4)
	ok("a small one alone: %s" % c.small.text, c.small.text == "needs bigger stone")
	for kind: String in ["hammer_stone", "cord_coil"]:
		h.goods.drop(thing(kind))
	put_.call("cobble", 0.0, 0.0)
	await wait(0.8)
	h.goods.drop(thing("branch"))
	await see("cobble", 1.4)
	await wait(0.4)
	ok("one alone says nothing", c.offer.is_empty())
	# what it costs: a yard full of things
	var at: Vector3 = thing("cobble").center()
	for i in 300:
		var a := i * 2.4
		var r := 0.5 + 0.05 * i
		var kind: String = h.goods.list.keys()[i % h.goods.list.size()]
		h.goods.put(kind, Transform3D(Basis(), at + Vector3(cos(a) * r, 1.0, sin(a) * r))).freeze = i % 2 == 0
	var began := Time.get_ticks_usec()
	for i in 1000:
		c.find(thing("cobble"))
	print(
		"HOM looking what %d things could make: %.3f ms, ten times a second" % [h.goods.loose.size(), (Time.get_ticks_usec() - began) / 1e6]
	)


func pulls() -> void:  # the branch of the tree
	var h: Node3D = main.hom
	var c: Node3D = main.craft
	main.day.ahead = 60.0 * float(main.args.get("later", "0"))
	for i in c.pull.limbs.size():
		var l: RefCounted = c.pull.limbs[i]
		var eyes: Vector3 = l.eyes.origin
		var middle: Vector3 = l.foot * Vector3(0, 0.3, 0)
		var back := ((eyes - middle) * Vector3(1, 0, 1)).normalized()
		var at := middle + back * 2.0
		put(at.x, at.z, rad_to_deg(atan2(back.x, back.z)))
		await wait(0.3)
		look(middle)
		await shot("pull%d-far" % i)
		at = middle + back * 1.3
		put(at.x, at.z, rad_to_deg(atan2(back.x, back.z)))
		await wait(0.3)
		look(middle)
		await wait(0.5)
		ok("%d, one looks at it: %s, %s" % [i, c.says.text, c.small.text], c.offer.get("spot") == l and c.told == 1.0)
		await shot("pull%d-offer" % i)
		if not c.offer.has("spot"):
			continue
		click(MOUSE_BUTTON_LEFT, true)
		await wait(0.1)
		ok("%d, the button, and one steps up to it" % i, c.on())
		while c.on() and c.pull.s < 1.3:
			await main.get_tree().process_frame
		var feet: Vector3 = main.walker.position
		ok(
			(
				"%d, stands %.2f m beside the right place, eyes %.2f m lower than usual"
				% [i, Vector2(feet.x - eyes.x, feet.z - eyes.z).length(), feet.y + 1.7 - eyes.y]
			),
			Vector2(feet.x - eyes.x, feet.z - eyes.z).length() < 0.25 and absf(feet.y + 1.7 - eyes.y) < 0.25
		)
		if i == 0:
			click(MOUSE_BUTTON_LEFT, false)
			await wait(2.2)
			ok(
				"let go too early: nothing has happened",
				not c.on() and l.there() and h.goods.loose.filter(func(g: Node3D) -> bool: return g.kind == "branch").size() == 1
			)
			await shot("pull-letgo")
			look(middle)
			await wait(0.3)
			click(MOUSE_BUTTON_LEFT, true)
		for u: float in [0.15, 0.3, 0.45, 0.6, 0.75, 0.9, 1.5, 2.2, 2.35, 2.7, 3.3, 3.7]:
			while c.on() and c.pull.s < u:
				await main.get_tree().process_frame
			await shot("pull%d-%.2f" % [i, u])
		while c.on():
			await main.get_tree().process_frame
		click(MOUSE_BUTTON_LEFT, false)
		await wait(1.2)
		var new_: Array = h.goods.loose.filter(func(g: Node3D) -> bool: return g.kind == "branch")
		ok(
			(
				"%d, the branch is off: %d of them, %.2f m from the feet"
				% [i, new_.size(), new_[-1].center().distance_to(main.walker.position)]
			),
			not l.there() and new_.size() == 2
		)
		await shot("pull%d-off" % i)
		look(new_[-1].center())
		await wait(0.3)
		await tap()
		await wait(1.6)
		ok("%d, F, and it is in the void: %s" % [i, h.inside], h.inside.get("branch", 0) == i + 1)
		look(middle)
		await wait(0.3)
		await shot("pull%d-stump" % i)
	main.day.ahead += main.day.day.minutes_of_light * 60.0 * 4.0
	await wait(0.5)
	ok("days later, but one stands before it: nothing grows while one looks", not c.pull.limbs[0].there())
	put(0, 60, 0)
	await wait(0.5)
	ok("one was away, and it has grown again", c.pull.limbs.all(func(l: RefCounted) -> bool: return l.there()))


func twists() -> void:  # three handfuls of grass become a cord
	var h: Node3D = main.hom
	var c: Node3D = main.craft
	main.day.ahead = 60.0 * float(main.args.get("later", "0"))
	var at := Vector2(1.5, 10.0)
	h.goods.clear()
	for i in 3:
		put(at.x, at.y + 1.6, 0)
		h.goods.put(
			"long_grass",
			Transform3D(
				Basis(Vector3.BACK, PI * 0.5) * Basis(Vector3.UP, i),
				Vector3(at.x + 0.3, main.ground_at(at.x, at.y) + 0.12, at.y - 0.12 * i)
			)
		)
		await wait(1.2)
		look(thing("long_grass").center())
		await wait(0.5)
		if i == 0:
			ok("one handful alone says nothing", c.offer.is_empty())
		elif i == 1:
			ok(
				"two: %s, %s" % [c.says.text, c.small.text],
				c.offer.get("name", "") == "cord_coil" and c.small.text == "needs 1 more long grass"
			)
	ok("three: %s, %s" % [c.says.text, c.small.text], c.offer.get("name", "") == "cord_coil" and c.offer.miss.is_empty())
	await shot("cord-offer")
	await tap(KEY_E)
	await wait(2.2)
	ok("one kneels, the hands wait", c.now == "cord_coil" and c.near == 1.0 and c.flow == 1.0 and c.s == 0.0)
	click(MOUSE_BUTTON_LEFT, true)
	for u: float in [0.7, 1.2, 2.0, 2.3, 4.0, 5.2]:
		while c.on() and c.s < u:
			await main.get_tree().process_frame
		await shot("cord-%.1f" % u)
	click(MOUSE_BUTTON_LEFT, false)
	await tap(KEY_W)
	await wait(2.2)
	ok("W stands up, the work waits", not c.on() and c.begun.has("cord_coil"))
	await shot("cord-waits")
	look(c.works.cord_coil.parts[2].global_position)
	await wait(0.4)
	ok("and says so: %s, %s" % [c.says.text, c.small.text], c.offer.get("name", "") == "cord_coil" and c.small.text.contains("go on"))
	await tap(KEY_E)
	await wait(2.2)
	click(MOUSE_BUTTON_LEFT, true)
	for u: float in [6.5, 8.0, 8.8, 9.4, 10.0]:
		while c.on() and c.s < u:
			await main.get_tree().process_frame
		await shot("cord-%.1f" % u)
	while c.on():
		await main.get_tree().process_frame
	click(MOUSE_BUTTON_LEFT, false)
	await wait(0.6)
	ok("a cord lies there, the grass is gone", thing("cord_coil") != null and thing("long_grass") == null)
	look(thing("cord_coil").center())
	await wait(0.4)
	await shot("cord-done")
	await tap()
	await wait(1.4)
	ok("F, and it is in the void: %s" % h.inside, h.inside.get("cord_coil", 0) == 1)


func grass() -> void:  # long grass by the handful
	var h: Node3D = main.hom
	var c: Node3D = main.craft
	main.day.ahead = 60.0 * float(main.args.get("later", "0"))
	var p: Node3D = c.pick
	var near: Array = p.tufts.duplicate()
	near.sort_custom(func(a: RefCounted, b: RefCounted) -> bool: return a.foot.origin.length_squared() < b.foot.origin.length_squared())
	var first: Vector3 = near[0].foot.origin
	ok(
		(
			"%d clumps, the first %.0f m from the middle of the start, %d within 40 m"
			% [p.tufts.size(), first.length(), near.filter(func(t: RefCounted) -> bool: return t.foot.origin.length() < 40.0).size()]
		),
		first.length() < 30.0
	)
	put(first.x, first.z + 7.0, 0, -8)
	await wait(1.0)
	await shot("grass-far")
	put(first.x, first.z + 3.0, 0, -14)
	await wait(0.6)
	await shot("grass-near")
	for i in 3:
		var t: RefCounted = near[i]
		var from: Vector3 = t.foot.origin + Vector3(0, 0, 1.5)
		put(from.x, from.z, 0)
		await wait(0.4)
		look(t.foot * Vector3(0, 0.5, 0))
		await wait(0.5)
		ok("%d, one looks at it: %s" % [i, c.says.text], c.offer.get("spot") == t and c.told == 1.0)
		if not c.offer.has("spot"):
			continue
		if i == 0:
			await shot("grass-offer")
			click(MOUSE_BUTTON_LEFT, true)
			while c.on() and p.s < 0.9:
				await main.get_tree().process_frame
			click(MOUSE_BUTTON_LEFT, false)
			while c.on():
				await main.get_tree().process_frame
			ok(
				"let go too early: it stands there as before",
				t.there() and t.tall == 1.0 and h.goods.loose.all(func(g: Node3D) -> bool: return g.kind != "long_grass")
			)
			await wait(0.5)
		click(MOUSE_BUTTON_LEFT, true)
		await wait(0.1)
		if i == 0:
			for u: float in [0.3, 0.5, 0.7, 1.0, 1.35, 1.5, 1.7, 2.1, 2.45, 2.7]:
				while c.on() and p.s < u:
					await main.get_tree().process_frame
				await shot("grass-%.2f" % u)
		while c.on():
			await main.get_tree().process_frame
		click(MOUSE_BUTTON_LEFT, false)
		await wait(1.0)
		if i == 0:
			await shot("grass-off")
		var g: Node3D = thing("long_grass")
		ok(
			"%d, a handful lies there, %.2f m from the feet" % [i, g.center().distance_to(main.walker.position) if g else -1.0],
			g != null and not t.there()
		)
		if g:
			look(g.center())
			await wait(0.4)
			await tap()
			await wait(1.5)
		ok("%d, F, and it is in the void: %s" % [i, h.inside], h.inside.get("long_grass", 0) == i + 1)
	put(near[0].foot.origin.x + 130.0, near[0].foot.origin.z, 0)
	main.day.ahead += main.day.day.minutes_of_light * 60.0 * 4.0
	await wait(1.0)
	ok("one was away, and they have grown again", near[0].there() and near[1].there() and near[2].there())


func out_of_void(kind: String) -> void:  # hold F, look at it, click, let go
	press(KEY_F, true)
	await wait(1.7)
	for t: Object in main.hom.space.things:
		if t.kind == kind and t.age < 0.0:
			await turn_to(t.spot)
			break
	await wait(0.15)
	click(MOUSE_BUTTON_LEFT, true)
	click(MOUSE_BUTTON_LEFT, false)
	await wait(0.3)
	press(KEY_F, false)
	await wait(1.6)


func friend() -> void:  # a friend with the axe, as this player sees them: carries it, cuts the air, cuts the tree, looks up and down, walks
	var d: Node = main.dev.parts
	var t: Node3D = main.craft.held
	main.day.ahead = 60.0 * float(main.args.get("later", "0"))
	main.hom.lay()
	var from_side := func(turn: float, far: float) -> void:  # the eyes go round them
		var p: Dictionary = d.partner
		var a: float = p.turn + turn
		put(p.at.x + sin(a) * far, p.at.z + cos(a) * far, rad_to_deg(a), 0)
		var eye: float = main.walker.position.y + main.walker.EYE
		main.walker.tilt = atan2(p.at.y + 1.25 - eye, far)
	put(-9.0, 4.5, 60.0, 0)
	await wait(0.4)
	print(d.act_partner("axe"))
	d.partner.turn = 0.4
	d.act_partner("stands")
	from_side.call(PI + 0.5, 2.9)
	await wait(1.2)
	await shot("friend-stands")
	d.act_partner("axe")
	for q: Array in [["front", PI + 0.5, 2.9], ["side", PI * 0.5, 2.9], ["behind", -0.6, 2.9]]:
		from_side.call(q[1], q[2])
		await wait(0.8)
		for u: float in [0.42, 0.68, 0.86, 1.03, 1.12, 1.18, 1.3, 1.55]:
			while main.friends.all[d.PARTNER].tool.y > 0.45:  # each one in a stroke of its own, or taking the picture would slow it down
				await main.get_tree().process_frame
			while main.friends.all[d.PARTNER].tool.y < u:
				await main.get_tree().process_frame
			await shot("friend-%s-%.2f" % [q[0], u])
	var hand: Node3D = main.friends.all[d.PARTNER].figure.tool
	ok("it hangs in the hand", hand != null and hand.is_visible_in_tree())
	ok("one hears the friend swing", main.craft.voices.has("swish"))
	from_side.call(PI * 0.6, 3.0)
	for q: Array in [["up", 0.6], ["down", -0.8]]:
		d.partner.tilt = q[1]
		while main.friends.all[d.PARTNER].tool.y > 0.45:
			await main.get_tree().process_frame
		while main.friends.all[d.PARTNER].tool.y < 0.9:
			await main.get_tree().process_frame
		await shot("friend-" + q[0])
	d.partner.tilt = 0.0
	var tree: Vector3 = main.things.tree.position
	d.partner.at = Vector3(tree.x - 1.75, 0, tree.z)
	d.partner.at.y = main.ground_at(d.partner.at.x, d.partner.at.z)
	d.partner.turn = -PI * 0.5
	d.partner.cuts = true
	from_side.call(PI * 0.62, 3.2)
	await wait(0.5)
	d.partner.since = 0.5
	while main.friends.all[d.PARTNER].tool.y > 0.7:
		d.partner.since = 0.5
		await main.get_tree().process_frame
	main.craft.voices.erase("chop")
	while main.friends.all[d.PARTNER].tool.y < t.book.bites:
		await main.get_tree().process_frame
	await shot("friend-cuts")
	await wait(0.1)
	await shot("friend-cuts-after")
	ok("and cut the tree: the blow is heard here", main.craft.voices.has("chop"))
	d.act_partner("goes")
	# the own body, from outside, and its shadow
	main.hom.inside = {"stone_axe": 1}
	put(-9.0, 4.5, 60.0, -35)
	main.net.state = "hosting"
	await out_of_void("stone_axe")
	ok("with friends the void gives the axe", t.on() and t.s == t.book.rests)
	ok("and the others are told: %s" % main.net.pose.call()[7], main.net.pose.call()[7].x == 1.0)
	await shot("friend-own-shadow")
	main.net.state = "alone"


var apart := 0.0  # metres: how far the hand ever was from where it holds the handle


func _apart() -> float:
	var t: Node3D = main.craft.held
	var h: RefCounted = main.me.hands.gestures.both[1]
	return (Transform3D(Basis(h.turn), h.place) * t.grip_at(t.drawn)).origin.distance_to(t.tool.transform.origin)


func swings(name_: String, at: Array) -> bool:  # one stroke. -> did it meet something?
	var t: Node3D = main.craft.held
	var met := false
	click(MOUSE_BUTTON_LEFT, true)
	await wait(0.1)
	click(MOUSE_BUTTON_LEFT, false)
	for u: float in at:
		while t.strikes and t.s < u:
			await main.get_tree().process_frame
			apart = maxf(apart, _apart())
			met = met or t.s >= t.book.bites
		if t.strikes:
			await shot("held-%s-%.2f" % [name_, u])
	while t.strikes or t.s > t.book.rests:  # and the left hand has let go
		await main.get_tree().process_frame
		met = met or t.s >= t.book.bites
	return met


func holds() -> void:  # the axe in the hand
	var h: Node3D = main.hom
	var c: Node3D = main.craft
	var t: Node3D = c.held
	main.day.ahead = 60.0 * float(main.args.get("later", "0"))
	h.inside = {"stone_axe": 1, "basket_a": 1}
	put(-3.0, 4.5, 60.0, -4)
	await wait(0.4)
	await out_of_void("stone_axe")
	ok(
		"clicked in the void, and it is in the hand: %s, %s" % [t.kind, h.inside],
		t.kind == "stone_axe" and t.s == t.book.rests and not h.inside.has("stone_axe")
	)
	await shot("held")
	var met: bool = await swings("air", [0.58, 0.68, 0.86, 1.03, 1.12, 1.18, 1.3, 1.55])
	ok("a stroke through the air meets nothing", not met and t.s == t.book.rests)
	main.walker.tilt = -1.1
	await wait(0.3)
	met = await swings("ground", [1.95, 2.05])
	ok("into the ground", met and c.voices.has("thud"))
	var tree: Vector3 = main.things.tree.position
	for i in 12:  # on that side of the trunk where nothing else is offered
		var a := i * TAU / 12.0
		var from := Vector2(tree.x + sin(a) * 1.75, tree.z + cos(a) * 1.75)
		put(from.x, from.y, rad_to_deg(a), -2)
		look(tree + Vector3.UP * 1.35)
		await wait(0.5)
		var q := PhysicsRayQueryParameters3D.create(
			main.walker.cam.global_position, main.walker.cam.global_position - main.walker.cam.global_basis.z * t.REACH, 3
		)
		var hit := main.get_world_3d().direct_space_state.intersect_ray(q)
		if c.offer.is_empty() and hit and t.made_of(hit) == "wood":
			break
	met = await swings("tree", [1.12, 1.92, 2.05, 2.16, 2.3])
	ok("into the tree", met and c.voices.has("chop"))
	ok("the hand never leaves the handle: %.1f mm" % (apart * 1000.0), apart < 0.004)
	put(-3.0, 4.5, 60.0, -30)
	h.goods.put("jug_a", Transform3D(Basis(), main.walker.position + Vector3(-1.5, 0.1, -0.9)))
	await wait(0.8)
	await see("jug_a", 1.5)
	await tap()
	await wait(0.35)
	await shot("held-stores")
	await wait(1.6)
	ok("F at a thing: the left hand stores it, the axe stays: %s" % h.inside, h.inside.has("jug_a") and t.on() and t.s == t.book.rests)
	press(KEY_F, true)
	await wait(1.7)
	await shot("held-void")
	ok("F held: the void opens as always", h.open == 1.0 and t.on())
	press(KEY_F, false)
	await wait(1.0)
	put(-9.0, 4.5, 60.0, 5)
	await wait(0.4)
	await tap()
	await wait(0.6)
	ok("F at nothing: it is in the void again: %s" % h.inside, not t.on() and h.inside.get("stone_axe", 0) == 1 and main.me.pose == "away")
	await out_of_void("stone_axe")
	c.give("cord_coil")
	await wait(2.0)
	await shot("held-works")
	ok("hands that work do not hold it", c.on() and t.on() and t.s == 0.0 and not t.tool.visible)
	c.clear()
	await wait(1.0)
	ok("and it is back when they are free", t.on() and t.s == t.book.rests)
	h.lay()
	await wait(0.5)
	ok("a new beginning: empty hands", not t.on())
	h.inside = {"stone_axe": 1}
	put(-9.0, 4.5, 60.0, -10)
	await out_of_void("stone_axe")
	await tap(KEY_G)
	await wait(1.6)
	ok("G: it lies on the ground", not t.on() and thing("stone_axe") != null)
	look(thing("stone_axe").center())
	await wait(0.5)
	await shot("held-dropped")
	h.goods.drop(thing("stone_axe"))
	h.inside = {"stone_axe": 1}
	await out_of_void("stone_axe")
	click(MOUSE_BUTTON_WHEEL_DOWN, true)
	click(MOUSE_BUTTON_WHEEL_DOWN, false)
	await wait(1.2)
	ok(
		"the wheel: a word, and the axe is in the void: %s" % main.words.chosen,
		main.words.chosen != "pan" and not t.on() and h.inside.has("stone_axe")
	)
	main.words.chosen = "pan"
	h.inside.clear()


func before_limb(node: int, away := 1.25) -> bool:  # stands beside this place of the tree and looks at it
	var w: RefCounted = main.craft.cut.wood
	var tree: Transform3D = main.things.tree.transform
	var c: Vector3 = tree * w.middle[node]
	var along: Vector3 = (tree * w.middle[node + 1] - tree * w.middle[w.parent[node]]) * Vector3(1, 0, 1)
	for i in 16:
		var side := along.normalized().rotated(Vector3.UP, PI * 0.5 * (1 - 2 * (i % 2)) + (i / 2) * 0.25 * (1 - 2 * (i / 2 % 2)))
		var from := c + side * away
		put(from.x, from.z, rad_to_deg(atan2(side.x, side.z)), 0)
		await wait(0.2)
		look(c)
		await wait(0.4)
		var eye: Vector3 = main.walker.cam.global_position
		var hit := main.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(eye, eye - main.walker.cam.global_basis.z * main.craft.held.REACH, 3)
		)
		if hit and hit.position.distance_to(c) < 0.35 and main.craft.offer.is_empty() and main.craft.held.made_of(hit) == "wood":
			return true
		print(
			(
				"HOM not from here: %s, offer %s"
				% [
					[hit.position.distance_to(c), main.craft.held.made_of(hit)] if hit else "nothing met, eye %s limb %s" % [eye, c],
					main.craft.offer
				]
			)
		)
	return false


func witness(n: String, eye: Vector3, at: Vector3, wide := 45.0) -> void:  # from another place. The own body as from outside: without that it has no head, and its hands are elsewhere. What friends see: friends_view
	var cam: Camera3D = main.walker.cam
	var other := Camera3D.new()
	main.add_child(other)
	other.fov = wide
	other.near = 0.05
	other.far = cam.far
	other.look_at_from_position(eye, at)
	other.make_current()
	main.me.outside(true)
	if main.meadow:
		main.meadow.camera = other
	for i in 24:  # until the shadows are calm
		await main.get_tree().process_frame
	await shot(n)
	cam.make_current()
	main.me.outside(false)
	if main.meadow:
		main.meadow.camera = cam
	other.queue_free()


func chops() -> int:  # until it is wood. -> how many blows
	var cut: Node3D = main.craft.cut
	var many := 0
	var was: float = cut.gone
	cut.gone = -1.0
	while many < 12 and cut.gone < 0.0:
		if cut.cut and cut.blows == cut.cut.need - 1:  # how long does it hold up the game?
			var a := Time.get_ticks_usec()
			cut.strike(cut.cut.at, 1)
			cut.tick()
			print("HOM turned into wood in %.1f ms" % ((Time.get_ticks_usec() - a) * 0.001))
			many += 1
			break
		await swings("cut", [])
		many += 1
	if cut.gone < 0.0:
		cut.gone = was
	return many


func woods() -> Dictionary:
	var got := {}
	for g: Node3D in main.hom.goods.loose:
		if g.kind in ["oak_log", "log", "pole", "branch"]:
			got[g.kind] = got.get(g.kind, 0) + 1
	return got


func hillside() -> Array:  # x, z and degrees: across a slope of about 18 degrees
	for k in 4000:
		var a := k * 2.4
		var p := Vector2(cos(a), sin(a)) * (8.0 + k * 0.05)
		var fall := (
			Vector2(
				main.ground_at(p.x + 0.8, p.y) - main.ground_at(p.x - 0.8, p.y),
				main.ground_at(p.x, p.y + 0.8) - main.ground_at(p.x, p.y - 0.8)
			)
			/ 1.6
		)
		if fall.length() > 0.30 and fall.length() < 0.36:
			print("HOM kneels on a slope of %.0f degrees at %s" % [rad_to_deg(atan(fall.length())), p])
			return [p.x, p.y, rad_to_deg(atan2(fall.y, -fall.x))]
	return [-3.0, 4.5, 180.0]


func workers() -> void:  # how friends see somebody who makes something with their hands
	var d: Node = main.dev.parts
	d.act_partner("stands")
	var spot: Array = hillside() if main.args.has("spot") else [1.2, 8.6, 0.0]
	d.partner.at = Vector3(spot[0], main.ground_at(spot[0], spot[1]), spot[1])
	d.partner.home = d.partner.at
	d.partner.turn = deg_to_rad(spot[2] + float(main.args.get("turned", "0")))
	for q: Array in [["stone_axe", [0.2, 0.35, 0.5, 0.7, 3.0, 8.0, 14.0]], ["cord_coil", [4.0]], ["pick", [0.9, 2.0]], ["pull", [1.6]]]:
		if q[0] == "pull":
			var l: RefCounted = main.craft.pull.limbs[0]
			d.partner.at = Vector3(l.eyes.origin.x, main.ground_at(l.eyes.origin.x, l.eyes.origin.z), l.eyes.origin.z)
			d.partner.home = d.partner.at
			d.partner.turn = l.eyes.basis.get_euler().y
		for side: Array in [["front", PI + 0.5], ["side", PI * 0.5]]:
			var a: float = side[1] + d.partner.turn
			var from: Vector3 = d.partner.at + Vector3(sin(a), 0, cos(a)) * (1.7 if q[0] != "pull" else 2.6)
			put(from.x, from.z, rad_to_deg(a))
			await wait(0.2)
			look(d.partner.at + Vector3.UP * (0.45 if q[0] != "pull" else 1.2))
			for u: float in q[1]:
				if u < 0.8:
					d.act_partner("stands")
					await wait(0.8)
				d.act_partner(q[0])
				d.partner.since = maxf(u + 0.8 - 1.5, 0.0) if u > 0.8 else 0.0
				await wait(1.5 if u > 0.8 else u)
				await shot("work-%s-%s-%.1f" % [q[0], side[0], u])
	d.act_partner("goes")


func arms_reach() -> void:  # do the arms of a friend at work reach what they hold? Else it floats beside the hand
	var d: Node = main.dev.parts
	for n: String in ["stone_axe", "cord_coil"]:
		d.act_partner("stands")
		var p: Dictionary = d.partner
		p.at = Vector3(1.2, main.ground_at(1.2, 8.6), 8.6)
		p.turn = 0.0
		p.home = p.at
		put(1.2, 6.0, 180.0)
		await wait(0.5)
		d.act_partner(n)
		await wait(1.6)
		var arms: Object = main.friends.all[d.PARTNER].figure.arms
		var worst := [0.0, 0.0]
		var bad := [[], []]
		var last := 0.0
		while main.friends.all[d.PARTNER].tool.y >= last:
			last = main.friends.all[d.PARTNER].tool.y
			for k in 2:
				worst[k] = maxf(worst[k], arms.short[k])
				if arms.short[k] > 0.03 and (bad[k].is_empty() or last - bad[k][-1][0] > 0.25):
					bad[k].append([snappedf(last, 0.01), snappedf(arms.short[k], 0.01)])
			await main.get_tree().process_frame
		for k in 2:
			print("HOM %s, %s arm too short by %.2f m at most, more than 3 cm at %s" % [n, ["left", "right"][k], worst[k], bad[k]])
	d.act_partner("goes")


const THROWS := {
	"tak": 5.6, "ren": 7.0, "take": 5.6, "taki": 5.6, "taku": 7.0, "gar": 6.0, "rin_rag": 12.6, "tak_mor": 9.4, "rag_mulu": 9.6
}  # seconds of each word in a film


# Films with sound: what a friend sees who stands beside somebody at work, and one's own view. ../tools/craft/film.py starts it with the movie writer of the engine and cuts it.
# --shots chop,stone_axe,cord_coil,pick,pull,own_axe,own_chop
func films() -> void:
	var d: Node = main.dev.parts
	main.day.ahead = 60.0 * float(main.args.get("later", "0"))
	main.hom.lay()
	var cam := Camera3D.new()  # a friend's eyes, nearer than one's own view would show it
	cam.near = 0.05
	cam.far = main.walker.cam.far
	main.add_child(cam)
	for n: String in (main.args.get("shots", "chop") as String).split(","):
		if n.trim_suffix("_side") == "mul":
			await _ritual_film(cam, n)
			continue
		if n.begins_with("own"):
			if d.partner:
				d.act_partner("goes")
			await _own_film(n)
			continue
		d.act_partner("stands")
		var p: Dictionary = d.partner
		p.erase("cuts")
		p.erase("keeps")
		main.craft.cut.clear()
		var way := []  # where the friend stands: angle at the beginning and at the end, metres, how high they look, how high their eyes are, field of view
		if n == "chop":
			var tree: Vector3 = main.things.tree.position
			p.at = Vector3(tree.x - 1.75, main.ground_at(tree.x - 1.75, tree.z), tree.z)
			p.turn = -PI * 0.5
			p.cuts = true
			p.keeps = true
			way = [1.75, 0.95, 3.3, 1.1, 1.6, 44.0]
		elif n == "pull":
			var l: RefCounted = main.craft.pull.limbs[0]
			p.at = Vector3(l.eyes.origin.x, main.ground_at(l.eyes.origin.x, l.eyes.origin.z), l.eyes.origin.z)
			p.turn = l.eyes.basis.get_euler().y
			way = [1.25, 0.55, 2.7, 1.25, 1.6, 44.0]
		elif n.trim_suffix("_side") in THROWS:  # the whole body throws a word: from ahead, then from the side. A long one in two films
			var name_ := n.trim_suffix("_side")
			p.at = Vector3(-2.7, main.ground_at(-2.7, -4.3), -4.3)  # on the path, where no grass hides the feet
			p.turn = PI
			p.home = p.at
			var high := 1.0 if name_ == "rin_rag" else 0.0  # there the sky belongs to it
			way = [PI - 0.65, PI - 0.35, 3.9 + 1.6 * high, 0.98 + 0.5 * high, 1.65 - 0.6 * high, 36.0 + 12.0 * high]
			var side := way.duplicate()
			side[0] = PI - 1.65
			side[1] = PI - 1.35
			if name_ == "gar":  # its fire would stand between them and a friend ahead: from behind the shoulder
				way[0] = 0.95
				way[1] = 0.6
			var lasts: float = THROWS[name_]
			await _goes_round(cam, p, side if n != name_ else way, 1.2, 0.0)
			d.act_partner(name_.replace("_", " "))
			var begins := Engine.get_frames_drawn()
			await _goes_round(cam, p, side if n != name_ else way, lasts, 1.0)
			if lasts <= 7.0:
				d.act_partner("stands")
				d.act_partner(name_)
				await _goes_round(cam, p, side, lasts, 1.0)
			print("FILM %s %d %d" % [n, begins, Engine.get_frames_drawn()])
			continue
		else:
			p.at = Vector3(1.2, main.ground_at(1.2, 8.6), 8.6)
			p.turn = 0.0
			way = [PI + 0.95, PI + 0.2, 2.0, 0.42, 0.95, 36.0]
		p.home = p.at
		var secs: float = {"chop": 9.0, "stone_axe": 20.3, "cord_coil": 12.0, "pick": 5.0, "pull": 5.0}[n]
		await _goes_round(cam, p, way, 1.2, 0.0)
		d.act_partner("axe" if n == "chop" else n)
		var from := Engine.get_frames_drawn()
		await _goes_round(cam, p, way, secs, 1.0)
		print("FILM %s %d %d" % [n, from, Engine.get_frames_drawn()])
	if d.partner:
		d.act_partner("goes")
	main.walker.cam.make_current()


func _ritual_film(cam: Camera3D, n: String) -> void:  # a friend who is only made of messages takes the light out of the God Shard, as in ../ritual/test.gd
	const G := preload("res://figure/gestures.gd")
	if main.dev.parts.partner:
		main.dev.parts.act_partner("goes")
	main.ritual.again()
	main.ritual.holds = 0
	var h: Vector3 = main.storm.heart
	var at := Vector3(h.x, main.ground_at(h.x, h.z + 6.6), h.z + 6.6)
	var rest := {G.SEALS: 0.4, G.HELD: 0.7, G.STANDS: 0.8}  # there they wait
	var t := -2.0
	var begins := 0
	while t < 18.6:
		var next: float = t + main.get_process_delta_time()
		if t < 0.0 and next >= 0.0:
			begins = Engine.get_frames_drawn()
		for at_: float in rest:
			if next >= at_ and rest[at_] > 0.0:
				rest[at_] -= next - t
				next = at_
				break
		t = next
		var a := (
			lerpf(PI - 1.75, PI - 1.25, clampf(t / 18.0, 0.0, 1.0))
			if n == "mul_side"
			else lerpf(PI - 0.95, PI - 0.6, clampf(t / 18.0, 0.0, 1.0))
		)
		var from := at + Vector3(sin(a), 0, cos(a)) * 4.2 + Vector3.UP * 1.6
		put(at.x + sin(a) * 8.0, at.z + cos(a) * 8.0, rad_to_deg(a))
		cam.fov = 36.0
		cam.look_at_from_position(from, at + Vector3.UP * 1.0)
		cam.make_current()
		main.friends.moved(2, Time.get_ticks_msec(), at, 0.0, 0.0, 0, Vector3(maxf(t, 0.0), 0.0, 0))
		_bare()
		await main.get_tree().process_frame
	print("FILM %s %d %d" % [n, begins, Engine.get_frames_drawn()])
	main.friends.drop(2)


var _layers: Array[Node] = []


func _bare() -> void:  # no name over the head, no writing
	for f: Dictionary in main.friends.all.values():
		f.label.layers = 0
		f.mic.layers = 0
	if not _layers:  # looked for once: the world is large
		_layers = main.find_children("*", "CanvasLayer", true, false)
	for l: Node in _layers:
		if is_instance_valid(l):
			l.visible = false


func _goes_round(cam: Camera3D, p: Dictionary, way: Array, secs: float, much: float) -> void:
	var t := 0.0
	while t < secs:
		var a: float = p.turn + lerpf(way[0], way[1], smoothstep(0.0, 1.0, t / secs) * much)
		var kneels := 0.0 if way[3] > 1.0 else 1.0 - smoothstep(0.3, 1.8, t * much)  # at first the friend still stands: from farther away
		var far: float = way[2] + 1.3 * kneels
		put(p.at.x + sin(a) * (way[2] + 4.0), p.at.z + cos(a) * (way[2] + 4.0), rad_to_deg(a))  # the own body is not to stand in the picture
		cam.fov = way[5]
		var eyes: Vector3 = p.at + Vector3(sin(a) * far, way[4] + 0.4 * kneels, cos(a) * far)
		if way[3] > 0.9:  # whoever looks at somebody standing has their eyes over the grass, also where the land rises
			eyes.y = maxf(eyes.y, main.ground_at(eyes.x, eyes.z) + 1.5)
		cam.look_at_from_position(eyes, p.at + Vector3.UP * (way[3] + 0.45 * kneels))
		cam.make_current()
		if main.meadow:
			main.meadow.camera = cam
		_bare()
		await main.get_tree().process_frame
		t += main.get_process_delta_time()


func _own_film(n: String) -> void:
	var c: Node3D = main.craft
	main.walker.cam.make_current()
	if main.meadow:
		main.meadow.camera = main.walker.cam
	if n == "own_axe":
		put(1.2, 8.6, 0.0, -35)
		await wait(0.5)
		print(c.give("stone_axe"))
		while c.flow < 1.0:
			await main.get_tree().process_frame
		var from := Engine.get_frames_drawn()
		click(MOUSE_BUTTON_LEFT, true)
		var t := 0.0
		while c.on() and t < 30.0:
			await main.get_tree().process_frame
			t += main.get_process_delta_time()
		click(MOUSE_BUTTON_LEFT, false)
		print("FILM %s %d %d" % [n, from, Engine.get_frames_drawn()])
		return
	main.hom.inside = {"stone_axe": 1}
	put(-3.0, 4.5, 60.0, -4)
	await out_of_void("stone_axe")
	var foot: Vector3 = main.things.tree.position
	put(foot.x + sin(0.9) * 1.75, foot.z + cos(0.9) * 1.75, rad_to_deg(0.9), 0)
	await wait(0.4)
	look(foot + Vector3.UP * 1.2)
	await wait(0.4)
	var from := Engine.get_frames_drawn()
	click(MOUSE_BUTTON_LEFT, true)
	var t := 0.0
	while c.cut.gone < 0.0 and t < 20.0:
		await main.get_tree().process_frame
		t += main.get_process_delta_time()
	click(MOUSE_BUTTON_LEFT, false)
	await wait(2.0)
	ok("the tree is wood", c.cut.gone >= 0.0)
	print("FILM %s %d %d" % [n, from, Engine.get_frames_drawn()])


func friends_view(foot: Vector3) -> void:  # somebody with the axe beside the stump, as a friend sees them, with a friend's own eyes
	var d: Node = main.dev.parts
	d.act_partner("axe")
	d.partner.at = foot + Vector3(sin(0.9), 0, cos(0.9)) * 1.75
	d.partner.at.y = main.ground_at(d.partner.at.x, d.partner.at.z)
	d.partner.home = d.partner.at
	d.partner.turn = 0.9
	for q: Array in [["behind", 0.55, 4.2], ["side", 1.9, 3.6], ["front", 3.6, 4.6]]:
		var from: Vector3 = foot + Vector3(sin(q[1]), 0, cos(q[1])) * q[2]
		put(from.x, from.z, rad_to_deg(q[1]), 0)
		await wait(0.3)
		look(d.partner.at + Vector3.UP * 0.7)
		await wait(1.0)
		await shot("cut-friend-" + q[0])
	d.act_partner("goes")


func cuts() -> void:  # the axe turns a limb into wood, then the whole tree
	var h: Node3D = main.hom
	var cut: Node3D = main.craft.cut
	var foot: Vector3 = main.things.tree.position
	main.day.ahead = 60.0 * float(main.args.get("later", "0"))
	h.inside = {"stone_axe": 1}
	put(-3.0, 4.5, 60.0, -4)
	await out_of_void("stone_axe")
	h.goods.clear()
	var there := await before_limb(int(main.args.get("node", "1366")))
	ok("stands before the limb", there)
	if not there:
		await shot("cut-0")
		return
	var c: Vector3 = main.things.tree.transform * cut.wood.middle[1366]
	var eye: Vector3 = main.walker.cam.global_position
	var from := c + (eye - c) * Vector3(2.6, 0, 2.6) + Vector3.DOWN * 0.7
	await witness("cut-before", from, c + Vector3.DOWN * 0.9, 65.0)
	var many := await chops()
	ok("the limb is wood after %d blows: %s" % [many, woods()], cut.gone >= 0.0 and not woods().is_empty())
	await shot("cut-limb")
	await witness("cut-turns", from, c + Vector3.DOWN * 0.9, 65.0)
	await wait(2.5)
	await witness("cut-wood", from, c + Vector3.DOWN * 0.9, 65.0)
	var end: Vector3 = main.things.tree.transform * cut.wood.rest[1].v[-1]
	await witness("cut-end", end + ((c - foot) * Vector3(1, 0, 1)).normalized() * 0.42 + (eye - c) * 0.18, end)
	var a := 0.9
	put(foot.x + sin(a) * 1.75, foot.z + cos(a) * 1.75, rad_to_deg(a), 0)
	await wait(0.3)
	look(foot + Vector3.UP * 1.2)
	await wait(0.3)
	many = await chops()
	ok("the tree is wood after %d blows: %s" % [many, woods()], cut.gone >= 0.0 and woods().get("oak_log", 0) > 1)
	await shot("cut-tree")
	await wait(3.0)
	await shot("cut-tree-lies")
	await witness("cut-stump", foot + Vector3(3.2, 2.4, 3.2), foot + Vector3.UP * 0.4, 60.0)
	await witness("cut-far", foot + Vector3(-9, 3.0, 12), foot + Vector3.UP * 1.5, 60.0)
	await friends_view(foot)
	var sunk: Array = h.goods.loose.filter(func(g: Node3D) -> bool: return g.center().y < main.floor_at(g.center().x, g.center().z) - 0.1)
	ok("nothing sank into the ground", sunk.is_empty())
	h.lay()
	await wait(0.5)
	ok("a new beginning: it has grown again", cut.gone < 0.0 and cut.stump[0].mesh == null)
	await witness("cut-again", foot + Vector3(-9, 3.0, 12), foot + Vector3.UP * 1.5, 60.0)


func finds() -> void:  # the stones along the path and at the pond
	var f: Node3D = main.craft.finds
	var h: Node3D = main.hom
	var out: Array = f.spots.filter(func(s: RefCounted) -> bool: return s.out)
	var kinds := {}
	for s: RefCounted in out:
		if s.at.distance_to(main.walker.position) < 40.0:
			kinds[s.kind] = kinds.get(s.kind, 0) + 1
	ok("%d places, %d stones there now, within 40 m: %s" % [f.spots.size(), out.size(), kinds], kinds.size() == 2)
	out.sort_custom(
		func(a: RefCounted, b: RefCounted) -> bool: return a.at.distance_to(main.walker.position) < b.at.distance_to(main.walker.position)
	)
	for i in mini(6, out.size()):
		var s: RefCounted = out[i]
		put(s.at.x, s.at.z + 1.7, 0)
		await wait(0.2)
		look(s.at)
		await wait(0.3)
		await shot("find%d" % i)
	var alone := func(q: RefCounted) -> bool:  # none of the things of the other tests beside it
		return h.goods.loose.all(func(g: Node3D) -> bool: return f.mine(g) or g.center().distance_to(q.at) > 4.0)
	var one: RefCounted = out.filter(alone)[0]
	put(one.at.x, one.at.z + 1.7, 0)
	await wait(0.2)
	look(one.at)
	await wait(0.4)
	await tap()
	await wait(1.6)
	ok("F takes it: %s" % h.inside, h.inside.has(one.kind) and not one.out and one.gone >= 0.0)
	put(one.at.x + 130.0, one.at.z, 0)
	await wait(1.0)
	put(one.at.x, one.at.z + 8.0, 0)
	await wait(1.0)
	ok("one comes back: it is still gone", not one.out)
	main.day.ahead += main.day.day.minutes_of_light * 60.0 * 4.0
	await wait(0.6)
	ok("days later, but one stands there: still gone", not one.out)
	put(one.at.x + 130.0, one.at.z, 0)
	await wait(1.0)
	put(one.at.x, one.at.z + 8.0, 0)
	await wait(4.0)
	ok("one was away: another one lies there", one.out)
	var red: float = f.spots.reduce(func(m: float, q: RefCounted) -> float: return maxf(m, main.share_at(q.at.x, q.at.z)), 0.0)
	ok("none in the red land: at most %.2f red" % red, red < 0.03)
	var pond: Dictionary = main.place.pond
	var shore: Array = f.spots.filter(func(s: RefCounted) -> bool: return Vector2(s.at.x - pond.x, s.at.z - pond.z).length() < 80.0)
	ok(
		"%d at the pond, none in the water" % shore.size(),
		shore.size() > 15 and shore.all(func(s: RefCounted) -> bool: return main.depth_at(s.at.x, s.at.z) < 0.05)
	)
	for i: int in [2, 9]:
		var s: RefCounted = shore[i]
		put(s.at.x, s.at.z + 2.4, 0)
		await wait(2.5)
		look(s.at)
		await wait(0.3)
		await shot("shore%d" % i)


func stands() -> void:  # what is laid down stands as it should, on flat ground and on a slope
	var h: Node3D = main.hom
	for spot: Array in [[-3.0, 4.5, 180.0], [-6.0, -8.0, 40.0]]:
		for kind: String in ["wardrobe_a", "chest_a", "stool_a", "basket_a", "jug_a", "oak_log"]:
			h.goods.clear()
			h.inside = {kind: 1}
			put(spot[0], spot[1], spot[2], -30)
			await wait(0.3)
			await lay_out(1)
			var g := thing(kind)
			var c: Vector3 = g.center()
			var ground: Vector3 = h._slope(c, 0.5)
			var leans := rad_to_deg(g.global_basis.y.angle_to(ground))
			ok("%s stands, leans %.0f degrees on a slope of %.0f" % [kind, leans, rad_to_deg(ground.angle_to(Vector3.UP))], leans < 8.0)
			if kind == "wardrobe_a":
				await shot("stands-%d" % spot[2])
			if kind == "stool_a":
				await see(kind, 1.6)
				press(KEY_W, true)
				var from: Vector3 = main.walker.position
				for i in 25:
					await wait(0.1)
					if i % 6 == 5:
						print(
							(
								"HOM stool %.2f m, player %.2f m, leans %.0f"
								% [
									g.center().distance_to(c),
									main.walker.position.distance_to(from),
									rad_to_deg(g.global_basis.y.angle_to(Vector3.UP))
								]
							)
						)
				press(KEY_W, false)
				await shot("slides-%d" % spot[2])
				var pushed: float = g.center().distance_to(c)
				ok("and slides along when one walks against it: %.2f m" % pushed, not g.laid and pushed > 1.0)
			if kind == "chest_a":
				await see(kind, 1.6)
				press(KEY_W, true)
				await wait(1.5)
				press(KEY_W, false)
				ok("too heavy to slide: %.2f m" % g.center().distance_to(c), g.center().distance_to(c) < 0.6)


func lay_out(many: int) -> void:  # out of the void, one after the other, with the mouse
	var h: Node3D = main.hom
	press(KEY_F, true)
	await wait(1.7)
	for i in many:
		var rest: Array = h.space.things.filter(func(t: Object) -> bool: return t.age < 0.0)
		if rest.is_empty():
			break
		await turn_to(rest[0].spot)
		await wait(0.15)
		click(MOUSE_BUTTON_LEFT, true)
		click(MOUSE_BUTTON_LEFT, false)
		await wait(0.3)
	press(KEY_F, false)
	await wait(2.6)


# Real keys: lays the four things out of the void onto the ground, E, kneels down and makes a stone axe
func crafts() -> void:
	var h: Node3D = main.hom
	var c: Node3D = main.craft
	var second := "cobble" if main.args.get("stones", "") == "same" else "hammer_stone"  # to strike with: two big ones must do as well
	for kind: String in ["cobble", "hammer_stone", "branch", "cord_coil"]:
		h.goods.drop(thing(kind))
	h.inside = {"cobble": 1, "branch": 1, "cord_coil": 1}
	h.inside[second] = h.inside.get(second, 0) + 1
	var spot: Array = [-3.0, 4.5, 180.0]
	if main.args.get("spot", "") == "slope":  # the nearest hillside, and across it: the hardest place to kneel
		spot = hillside()
	put(spot[0], spot[1], spot[2], -35)
	main.day.ahead = 60.0 * float(main.args.get("later", "0"))
	await wait(0.4)
	await lay_out(4)
	var where := []
	for kind: String in ["cobble", second, "branch", "cord_coil"]:
		var g := thing(kind)
		where.append(Vector2(g.center().x - main.walker.position.x, g.center().z - main.walker.position.z).length())
	ok("laid down before the player, %.1f to %.1f m away" % [where.min(), where.max()], h.inside.is_empty() and where.max() < 3.2)
	await see_all()
	ok("together they are enough: %s, %s" % [c.says.text, c.small.text], not c.offer.is_empty() and c.offer.miss.is_empty())
	await shot("craft-offer")
	await tap(KEY_E)
	ok("E, and the hands take them", c.on() and thing("cobble") == null and thing("branch") == null)
	if not c.on():
		return
	await shot("craft-taken")
	var slow := []  # the longest pictures while one kneels down for the first time: nothing may hang
	while c.flow < 1.0:
		var was := Time.get_ticks_usec()
		await main.get_tree().process_frame
		slow.append([(Time.get_ticks_usec() - was) / 1000.0, c.near, c.flow])
	slow.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("HOM kneeling down: %d pictures, one in the middle %.1f ms, the longest " % [slow.size(), slow[slow.size() / 2][0]])
	for q: Array in slow.slice(0, 5):
		print("HOM   %.1f ms, down %.2f, things %.2f" % q)
	await wait(0.6)
	await shot("craft-00")
	ok("nothing moves until the button is held", c.s == 0.0)
	click(MOUSE_BUTTON_LEFT, true)
	var from := Time.get_ticks_msec()
	var moments := [
		0.4, 0.75, 1.5, 1.86, 2.35, 3.1, 4.3, 5.1, 6.0, 6.8, 7.6, 7.9, 8.7, 9.6, 10.2, 11.0, 12.0, 13.0, 14.5, 16.0, 17.6, 18.6, 19.4, 20.4
	]
	for u: float in moments:
		while c.s < u and c.on():
			await main.get_tree().process_frame
		if u == 8.7:
			click(MOUSE_BUTTON_LEFT, false)
			await wait(0.4)
			var rests: float = c.s
			await wait(0.5)
			ok("let go: the hands rest at %.2f" % c.s, c.s == rests)
			press(KEY_W, true)
			press(KEY_W, false)
			await wait(2.6)
			ok(
				"walked away: it lies there at %.2f" % c.begun.get("stone_axe", -1.0),
				not c.on() and c.begun.has("stone_axe") and c.works.stone_axe.parts[1].visible
			)
			await wait(0.4)
			ok("and says so: %s" % c.small.text, not c.offer.is_empty() and c.offer.have.is_empty())
			await shot("craft-away")
			await tap(KEY_E)
			ok("E, and the hands go on", c.on())
			if not c.on():
				return
			while c.near < 0.5:
				await main.get_tree().process_frame
			await shot("craft-kneels")
			while c.flow < 0.5:
				await main.get_tree().process_frame
			await shot("craft-flows")
			await wait(2.0)
			click(MOUSE_BUTTON_LEFT, true)
			await wait(0.2)
		await shot("craft-%04.1f" % u)
	while c.on() and Time.get_ticks_msec() - from < 60000:
		await main.get_tree().process_frame
	click(MOUSE_BUTTON_LEFT, false)
	await wait(0.6)
	ok("the axe lies there, the stone to strike with too", thing("stone_axe") != null and thing(second) != null and not c.on())
	await shot("craft-made")
	await see("stone_axe", 1.0)
	await shot("craft-axe")
	await tap()
	await wait(1.6)
	ok("and goes into the void: %s" % h.inside, h.inside.has("stone_axe"))


func costs() -> void:  # on the graphics card, and how long a whole picture takes
	var id: RID = main.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(id, true)
	RenderingServer.viewport_set_measure_render_time(main.hom.space.view.get_viewport_rid(), true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	put(24.0, -14.0, 0, 4)  # the tree with its branch, and the stones by the path: there, away, there, away
	await wait(1.5)
	var more := [[], []]  # card and processor: how much more a picture takes with them, pair by pair, so that a card that gets warm or slow does not count
	var was := [0.0, 0.0]
	for turn in 61:
		var there := turn % 2 == 0
		for n: Node in main.craft.pull.get_children():
			if n is Node3D:
				n.visible = there
		for q: RefCounted in main.craft.finds.spots:
			if q.good:
				q.good.visible = there
		var took := [[], []]
		for i in 36:
			await main.get_tree().process_frame
			if i > 5:
				took[0].append(RenderingServer.viewport_get_measured_render_time_gpu(id))
				took[1].append(RenderingServer.viewport_get_measured_render_time_cpu(id))
		for k in 2:
			took[k].sort()
			var here: float = took[k][15]
			if turn > 0:
				more[k].append((here - was[k]) * (1.0 if there else -1.0))
			was[k] = here
	for k in 2:
		more[k].sort()
	print(
		(
			"HOM the branch and the stones by the path cost %.3f ms on the card, %.3f ms on the processor; a whole picture %.1f ms"
			% [more[0][30], more[1][30], was[0]]
		)
	)
	var h: Node3D = main.hom
	h.inside = {"stool_a": 3, "jug_a": 3, "chest_a": 3, "wardrobe_a": 1, "oak_log": 3, "basket_a": 3, "firewood": 3}
	put(-3, 5, 178, -8)
	await wait(1.0)
	for turn in 2:
		for what: String in ["land", "flies in", "inside"]:
			var land := []
			var void_ := []
			var whole := []
			if what == "flies in":
				press(KEY_F, true)
				while h.open < 0.1:
					await main.get_tree().process_frame
			if what == "inside":
				await wait(1.3)
			var from := Time.get_ticks_usec()
			while whole.size() < 120 and not (what == "flies in" and h.open > 0.95):
				await main.get_tree().process_frame
				land.append(RenderingServer.viewport_get_measured_render_time_gpu(id))
				void_.append(RenderingServer.viewport_get_measured_render_time_gpu(h.space.view.get_viewport_rid()))
				whole.append((Time.get_ticks_usec() - from) / 1000.0)
				from = Time.get_ticks_usec()
			for l: Array in [land, void_, whole]:
				l.sort()
			@warning_ignore("integer_division")
			var k := whole.size() / 2
			print(
				(
					"COST %s: card %.2f ms for the land, %.2f for the void; whole picture %.2f, slow tenth %.2f (%d pictures)"
					% [what, land[k], void_[k], whole[k], whole[whole.size() * 9 / 10], whole.size()]
				)
			)
		press(KEY_F, false)
		await wait(1.5)


func drops() -> void:  # everything falls and is thrown onto the land, again and again: nothing may slip through it
	var goods: Node3D = main.hom.goods
	put(-3, 0, 180, -10)
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	var many := 0
	for turn in int(main.args.get("turns", "6")):
		goods.clear()
		for kind: String in goods.list:
			for k in 20:
				var x := dice.randf_range(-40.0, 40.0)
				var z := dice.randf_range(10.0, 60.0)
				var b := Basis.from_euler(Vector3(dice.randf() * TAU, dice.randf() * TAU, dice.randf() * TAU))
				var up: float = goods.size(kind).length() * 0.5 + dice.randf_range(0.05, 1.5)
				var g: Node3D = goods.put(kind, Transform3D(b, Vector3(x, main.ground_at(x, z) + up, z) - b * goods.middle(kind)))
				g.linear_velocity = Vector3(dice.randfn(), dice.randf_range(-3.0, 1.0), dice.randfn()) * 2.0
				g.angular_velocity = Vector3(dice.randfn(), dice.randfn(), dice.randfn()) * 4.0
				many += 1
		await wait(4.0)
	print("HOM %d things fell, slipped through the land and were put back: %s" % [many, goods.caught])
	var lost := 0
	for g: Node3D in goods.loose:
		var c: Vector3 = g.center()
		if c.y < main.ground_at(c.x, c.z) - 0.4:
			lost += 1
	ok("nothing is lost under the land", lost == 0)
