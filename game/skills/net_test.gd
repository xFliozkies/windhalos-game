extends "play_test.gd"
# Two copies of the game on one computer, also without a picture (--headless): --skills DIR --as host and --skills DIR --as guest, and for both --part blows (Leviathan, blows in both directions, Dust Devil, the figures of the storm)
# --part far (the host judges a guest 700 m away) or --part dome (a whole Dominion; whoever is in it dies, leaves, comes late; the host vanishes). Both print where the circles were (SKILLS circle ...): these lines must be the same.
const Show := preload("show.gd")
var circles := 0
var ends_ := 0
var lost := 0.0
var last := 100.0
var refused := ""


func run(m: Node3D) -> void:
	main = m
	dir = main.args.skills
	s = main.skills
	var host: bool = main.args.as == "host"
	main.get_tree().create_timer(170.0).timeout.connect(main.get_tree().quit)
	s.judge.told.connect(func(v: Array, _to: int) -> void: _hears(v))
	main.net.skill_told.connect(func(v: Array) -> void: _hears(v))
	main.get_tree().process_frame.connect(_counts)
	main.menu.who.text = "Mara" if host else "Ilo"
	main.menu.show_home()
	var blows: bool = main.args.get("part", "blows") == "blows"
	var far: bool = main.args.get("part", "blows") == "far"
	if host:
		await comes_host()
		if far:
			await host_far()
		elif blows:
			await host_blows()
		else:
			await host_dome()
	else:
		await comes_guest()
		if far:
			await guest_far()
		elif blows:
			await guest_blows()
		else:
			await guest_dome()
	print("SKILLS %s: %d checks, %d faults" % [main.args.as, count, faults])
	main.get_tree().quit()


func _hears(v: Array) -> void:
	if v[0] == Judge.BEAT and v[1] == 1 and s.show_.live.has(Vector2i(1, v[2])) and s.show_.live[Vector2i(1, v[2])].id == 14:
		circles += 1 if v[3] == "impact" else 0
		print("SKILLS circle %s %d %.2f %.2f %.2f" % [v[3], v[4], v[6].x, v[6].y, v[6].z])
	if v[0] == Judge.END and v[1] == 1:
		ends_ += 1
	if v[0] == Judge.NO:
		refused = v[2]


func _counts() -> void:  # how much health this one has lost. It does not die here
	if main.life.health < last:
		lost += last - main.life.health
	if main.life.health < 60.0 and main.args.get("part", "blows") == "blows":
		main.life.forget()
	last = main.life.health


func at_other(id: int) -> void:
	look(main.friends.head(id) - Vector3.UP * 0.6)
	await frames(2)


func other() -> Vector3:
	return main.friends.all.values()[0].node.position


func comes_host() -> void:
	main.net.my_name = "Mara"
	main.net.host(false)  # no invite code: the online service is not asked
	main.play()
	main.ritual.holds = 1
	main.life.safe = false
	ok("the guest comes", await until_(func() -> bool: return main.net.players.size() == 2, 60.0))
	stand()
	await fresh([4, 5, 1, 12, 14])
	main.life.safe = false
	ok(
		"the guest holds the shard of memory, and one sees it",
		await until_(func() -> bool: return s.judge.of(2).holds and s.show_.gems.has(2), 8.0)
	)
	await wait(1.0)


func comes_guest() -> void:
	await wait(2.0)
	main.menu.go_to("127.0.0.1")
	ok("inside", await until_(func() -> bool: return main.net.state == "visiting", 50.0))
	main.ritual.holds = 1
	await fresh([3, 5, 12, 7, 16])
	main.life.safe = false
	put(0.0, -6.0, 180.0)
	await wait(1.0)


func there() -> Vector3:  # the guest, as the host knows them
	return main.net.players[2].at


func meets() -> bool:  # does the host find the land under the guest, though its own player is far away (firm.gd)
	var p := there()
	var hit: Variant = s.wall(p + Vector3.UP * 2.0, p + Vector3.DOWN * 4.0)
	return hit != null and absf(hit.y - p.y) < 0.6


func host_far() -> void:
	var here: Vector3 = main.walker.position
	ok("the guest is far away", await until_(func() -> bool: return there().distance_to(here) > 600.0, 30.0))
	ok("and what is solid there stops a skill", await until_(meets, 6.0))
	ok("they put the shard away", await until_(func() -> bool: return not s.judge.of(2).holds, 30.0))
	ok("then the land there is put away too", await until_(func() -> bool: return not meets(), 6.0))
	await wait(2.0)


func guest_far() -> void:
	put(700.0, 200.0, 0.0)
	await wait(14.0)
	main.words.away()
	await wait(12.0)


func rested(who: int) -> void:  # the host: everything of theirs is ready again
	s.judge.of(who).run.ready.clear()


func host_blows() -> void:
	await at_other(2)
	await use(14)
	ok(
		"Leviathan begins",
		await until_(
			func() -> bool: return s.show_.live.values().any(func(c: Dictionary) -> bool: return c.id == 14 and c.stage == Judge.ACTIVE),
			4.0
		)
	)
	await wait(1.7)
	await shot("host-1-leviathan")
	ok("and ends", await until_(func() -> bool: return ends_ > 0, 20.0))
	ok("five strikes: %d" % circles, circles == 5)
	ok("one stack at most for it: %d" % s.stacks, s.stacks == 1)
	lost = 0.0
	ok("the ritual of the guest is seen", await until_(func() -> bool: return s.show_.rites.has(2), 10.0))
	ok("the guest strikes this one: %.0f" % lost, await until_(func() -> bool: return lost > 0.0, 8.0))
	# the Dust Devil of the guest
	var ground: float = main.walker.position.y
	ok("the whirl of the guest throws this one up", await until_(func() -> bool: return main.walker.position.y > ground + 0.3, 12.0))
	var t0: float = s.now
	await until_(func() -> bool: return main.walker.position.y < main.ground_at(main.walker.position.x, main.walker.position.z) + 0.06, 5.0)
	ok("%.2f s from ground to ground" % (s.now - t0), absf(s.now - t0 - 2.5) < 0.3)
	# the storm of this one: the guest breaks a figure
	put(0.0, 0.0, 0.0)
	await fresh_([4, 5, 1, 12, 14])
	await use(1)
	ok("four figures", await until_(func() -> bool: return s.show_.clones.stand().size() == 4, 3.0))
	var before: int = s.judge.of(2).stacks
	var hurt := lost
	for i in 60:
		if s.show_.clones.stand().size() < 4:
			break
		rested(2)
		await wait(0.15)
	var age: float = s.show_.live.values().reduce(func(m: float, c: Dictionary) -> float: return c.t if c.id == 1 else m, -1.0)
	ok(
		"the guest breaks one, %.1f s after the storm began (-1: it was over, every lance has missed)" % age,
		age >= 0.0 and s.show_.clones.stand().size() < 4
	)
	# the lance goes on through the figure: whoever stands behind it is struck too, and only that brings a stack
	var struck := lost > hurt
	ok(
		"no stack for it: %d before, %d now, this one lost %.0f" % [before, s.judge.of(2).stacks, lost - hurt],
		s.judge.of(2).stacks - before == int(struck) or not struck and s.judge.of(2).stacks < before
	)
	ok(
		"another one rises, unless the storm ends first",
		await until_(func() -> bool: return s.show_.clones.stand().size() == 4, 2.5) or age > 4.8
	)
	ok("all go with the storm", await until_(func() -> bool: return s.show_.clones.all.is_empty(), 9.0))
	await wait(2.0)


func fresh_(loadout: Array) -> void:  # as fresh(), but what the host knows of the others stays
	s.loadout = PackedInt32Array(loadout)
	s._tell_loadout()
	s.cools.clear()
	if main.net.me == 1:
		rested(1)
		rested(2)
	main.words.chosen = s.SHARD
	await frames(3)


func guest_blows() -> void:
	var lies: float = s.judge.casters.size()
	ok(
		"the circles come",
		await until_(
			func() -> bool: return s.show_.live.values().any(func(c: Dictionary) -> bool: return c.id == 14 and c.stage == Judge.ACTIVE),
			15.0
		)
	)
	press(KEY_D, true)
	await wait(1.7)
	press(KEY_D, false)
	await shot("guest-1-leviathan")
	ok("in the desert of the host", s.show_.deserts.size() == 1)
	ok("Leviathan ends", await until_(func() -> bool: return ends_ > 0, 20.0))
	ok("five strikes: %d" % circles, circles == 5)
	ok("this one lost %.0f of the health" % lost, lost > 0.0)
	ok("a guest judges nothing", s.judge.casters.size() == lies)
	put(0.0, -6.0, 180.0)
	main.words.away()
	await wait(0.6)
	s.ask([Judge.BEGIN, s.request + 1, 12, main.walker.cam.global_position, main.friends.head(1)])
	ok(
		"without the shard the host refuses: " + refused,
		await until_(func() -> bool: return refused == "not held", 2.0) and not rite(main.net.me)
	)
	main.words.chosen = s.SHARD
	await wait(0.8)
	await at_other(1)
	await asks(12)  # many clicks during the ritual change nothing
	for i in 6:
		click([MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT][i % 2], true)
		await frames(1)
		click([MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT][i % 2], false)
		await tap(KEY_3)
	await spoken(2)
	await wait(0.6)
	ok("the lance has struck, a stack: %d" % s.stacks, s.stacks == 1 and s.left(12) > 0.0)
	await wait(1.0)
	# the whirl
	var ground: float = main.ground_at(other().x, other().z)
	await at_other(1)
	await use(3)
	ok("one sees the host fly up", await until_(func() -> bool: return other().y > ground + 1.0, 5.0))
	await wait(1.6)
	ok("and still up there: %.1f m" % (other().y - ground), other().y > ground + 1.0)
	# the figures
	put(0.0, -13.0, 180.0)
	await until_(func() -> bool: return rite(1), 12.0)
	s.cools.clear()
	await asks(12)  # it is ready before the figures are there: the storm is short
	await said_()
	ok("the lance waits", waits())
	ok("four figures", await until_(func() -> bool: return s.show_.clones.stand().size() == 4, 12.0))
	ok("they wear the name of the host", s.show_.clones.all.values().all(func(q: Dictionary) -> bool: return q.f.label.text == "Mara"))
	await wait(0.6)
	await shot("guest-3-clones")
	for i in 4:
		if s.show_.clones.stand().size() < 4:
			break
		s.cools.clear()
		if not waits():
			await asks(12)
		var t0: float = s.now
		while rite(2) or s.now - t0 < 0.1:  # the eyes follow the nearest until the lance flies
			var all: Array = s.show_.clones.stand()
			var from: Vector3 = main.walker.position
			all.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_to(from) < b.distance_to(from))
			if not all.is_empty():
				look(all[0] + Vector3.UP * 1.0)
			await main.get_tree().process_frame
		await goes()
		await until_(func() -> bool: return s.show_.clones.stand().size() < 4, 0.6)
	var age: float = s.show_.live.values().reduce(func(m: float, c: Dictionary) -> float: return c.t if c.id == 1 else m, -1.0)
	ok(
		"one falls apart, %.1f s after the storm began (-1: it was over, every lance has missed)" % age,
		age >= 0.0 and s.show_.clones.stand().size() < 4
	)
	ok(
		"another one rises, unless the storm ends first",
		await until_(func() -> bool: return s.show_.clones.stand().size() == 4, 2.5) or age > 4.8
	)
	ok("all go with the storm", await until_(func() -> bool: return s.show_.clones.all.is_empty(), 9.0))


# ---- Dominion
var between := 0  # pictures in which somebody was seen on the way between two places


func _watch() -> void:
	for id: int in main.friends.all:
		var at: Vector3 = main.friends.all[id].node.position
		if at.z > 200.0 and (main.space_at(at) < main.ARENA or at.distance_to(main.arena_at(main.space_at(at) - main.ARENA)) > 16.0):
			between += 1


func in_it() -> bool:
	return s.arena.inside() and main.space >= main.ARENA


func out() -> bool:
	return not s.arena.inside() and not s.arena.holds() and main.space == 0


func host_dome() -> void:
	main.get_tree().process_frame.connect(_watch)
	await fresh_([4, 5, 1, 12, 16])
	var home: Vector3 = main.walker.position
	await at_other(2)
	var turn: float = main.walker.turn
	await use(16)
	ok("in the arena", await until_(in_it, 4.0))
	var t0: float = s.now
	await wait(0.8)
	ok(
		"the guest too, on the other side: %.1f m" % other().distance_to(main.walker.position),
		absf(other().distance_to(main.walker.position) - 18.0) < 9.0
	)
	ok("fifteen of a hundred quicker", is_equal_approx(s.pace(), 1.15))
	await until_(out, 33.0)
	ok("the sand runs out after %.1f s" % (s.now - t0), absf(s.now - t0 - 31.0) < 1.5)
	ok(
		"back: %.2f m" % main.walker.position.distance_to(home),
		main.walker.position.distance_to(home) < 0.1 and absf(main.walker.turn - turn) < 0.01
	)
	ok("as fast as before", s.pace() == 1.0)
	await wait(0.7)
	ok("the guest is back too: %.1f m" % other().distance_to(home), other().distance_to(home) < 12.0)
	# that of the guest: this one dies in it
	await fresh_([4, 5, 1, 12, 16])
	ok("taken into that of the guest", await until_(in_it, 9.0))
	ok("no quicker for it", s.pace() == 1.0)
	await wait(1.0)
	main.life.becomes(0.0)
	await until_(func() -> bool: return not main.life.dead() and main.space == 0, 9.0)
	await wait(0.5)
	ok(
		"wakes outside, at %s, space %d, %s" % [main.walker.position, main.space, s.arena.mine],
		await until_(func() -> bool: return out() and main.walker.is_on_floor(), 3.0)
	)
	# the guest leaves in the middle of it
	await wait(2.5)
	put(0.0, 0.0, 0.0)
	await fresh_([4, 5, 1, 12, 16])
	await wait(1.0)
	await use(16)
	var here: bool = await until_(in_it, 4.0)
	ok("again: %s %s" % [s.hud.line.text, refused], here)
	ok("the guest leaves in it", await until_(func() -> bool: return main.net.players.size() == 1, 8.0))
	ok(
		"it closes at once",
		await until_(out, 3.0) and s.judge.arenas.values().all(func(a: Dictionary) -> bool: return a.stage == Judge.CLOSES)
	)
	ok("nothing of them is left", not s.judge.casters.has(2) and s.show_.live.keys().all(func(k: Vector2i) -> bool: return k.x != 2))
	# alone in one, while somebody comes
	await wait(1.0)
	await fresh_([4, 5, 1, 12, 16])
	await use(16)
	ok("alone in it", await until_(in_it, 4.0))
	ok("the guest comes back", await until_(func() -> bool: return main.net.players.size() == 2, 12.0))
	await until_(out, 32.0)
	await wait(2.5)
	await fresh_([4, 5, 1, 12, 16])
	await use(16)
	ok("a last time", await until_(in_it, 4.0))
	await wait(1.0)
	main.get_tree().process_frame.disconnect(_watch)
	ok("nobody was seen flying across the world: %d" % between, between == 0)


func guest_dome() -> void:
	main.get_tree().process_frame.connect(_watch)
	var home: Vector3 = main.walker.position
	ok("the sand closes round this one", await until_(func() -> bool: return s.arena.holds(), 14.0))
	var turn: float = main.walker.turn
	press(KEY_W, true)
	await wait(0.6)
	ok("held: %.2f m" % main.walker.position.distance_to(home), main.walker.position.distance_to(home) < 0.1)
	press(KEY_W, false)
	ok("in the arena", await until_(in_it, 3.0))
	ok("no quicker for it", s.pace() == 1.0)
	press(KEY_W, true)
	await wait(1.0)
	press(KEY_W, false)
	await wait(0.5)
	ok("one sees the host in it", main.space_at(other()) == main.space)
	await shot("guest-4-arena")
	ok("it ends", await until_(out, 33.0))
	ok(
		"back: %.2f m" % main.walker.position.distance_to(home),
		main.walker.position.distance_to(home) < 0.1 and absf(main.walker.turn - turn) < 0.01
	)
	await wait(1.6)
	# the own one, in which the host dies
	home = main.walker.position
	await fresh_([3, 5, 12, 7, 16])
	await use(16)
	ok("the own one", await until_(in_it, 4.0))
	var t0: float = s.now
	ok("in which this one is quicker", await until_(func() -> bool: return is_equal_approx(s.pace(), 1.15), 0.5))
	ok("the host dies in it, and it is over", await until_(out, 6.0) and s.now - t0 < 5.0)
	ok("back: %.2f m" % main.walker.position.distance_to(home), main.walker.position.distance_to(home) < 0.1)
	# away in the middle of it
	ok("into that of the host", await until_(in_it, 25.0))
	await wait(1.0)
	main.net.stop()
	await wait(0.5)
	ok("whoever leaves the game is outside", out() and main.walker.position.z < 200.0 and s.show_.live.is_empty())
	main.menu.show_home()
	await wait(4.5)  # until the host is in the next one
	main.menu.go_to("127.0.0.1")
	ok("inside again", await until_(func() -> bool: return main.net.state == "visiting", 12.0))
	await wait(1.0)
	ok("whoever comes late is not in it, and not held", out())
	ok("the host is in their own one, far from here", await until_(func() -> bool: return main.space_at(other()) >= main.ARENA, 6.0))
	ok("this one still not", out())
	put(0.0, -6.0, 180.0)
	home = main.walker.position
	press(KEY_D, true)
	await wait(0.5)
	press(KEY_D, false)
	ok("they walk", main.walker.position.distance_to(home) > 0.5)
	put(0.0, -6.0, 180.0)
	ok("into the last one", await until_(in_it, 50.0))
	ok("the host vanishes", await until_(func() -> bool: return main.net.state != "visiting", 30.0))
	await wait(0.5)
	ok("this one is outside", out() and main.walker.position.z < 200.0)
	ok("nobody was seen flying across the world: %d" % between, between == 0)
