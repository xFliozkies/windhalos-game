extends "../ritual/test.gd"
# uv run play.py --skills DIR [--part keys,hits,hurt,looks,theirs,cost,page]: a player with real keys and a real mouse uses the skills of the Desert Sorcerer on the partner of the developer tool, and the partner uses them on the player.
# keys: choosing, aiming, leaving, resting, the list. hits: every skill strikes. hurt: what they do to this player. looks, theirs: pictures into DIR, which must exist. --at-dune 1: in the desert.
# --as host | guest: two copies of the game, see net_test.gd
const Judge := preload("judge.gd")
const Catalog := preload("catalog.gd")
var s: Node
var faults := 0
var count := 0


func ok(what: String, good: bool) -> void:
	count += 1
	faults += 0 if good else 1
	print("SKILLS %s  %s" % ["pass" if good else "FAIL", what])


func run(m: Node3D) -> void:
	main = m
	dir = main.args.skills
	s = main.skills
	if main.args.has("as"):
		main.set_meta("net_test", load("res://skills/net_test.gd").new())
		main.get_meta("net_test").run(main)
		return
	main.walker.begin()
	main.net.state = "alone"
	main.play(1)
	await wait(3.0)  # the loading picture fades
	main.ritual.holds = 1
	for n: String in (main.args.get("part", "keys,hits,hurt") as String).split(","):
		await call(n)
	print("SKILLS: %d checks, %d faults" % [count, faults])
	main.leave()


func stand(turn := 0.0, tilt := -10.0) -> void:
	if main.args.has("at-dune"):
		put(-106, 4180, turn, tilt)
	else:
		put(0, 4, turn, tilt)


func tap(k: Key) -> void:
	press(k, true)
	await frames(2)
	press(k, false)
	down.erase(k)
	await frames(1)


func frames(n: int) -> void:
	for i in n:
		await main.get_tree().process_frame


func fresh(loadout: Array) -> void:  # nothing rests, nothing goes on
	s.forget()
	s.loadout = PackedInt32Array(loadout)
	s._tell_loadout()
	main.life.forget()
	main.words.stun = 0.0
	main.words.chosen = s.SHARD
	if main.dev and main.dev.parts.partner:
		s.judge.hears(99, [Judge.HOLDS, true])
	await frames(3)


func partner(far: float, side := 0.0) -> void:
	main.dev.parts.act_partner("goes")
	main.dev.parts.act_partner("stands")
	var w: Node3D = main.walker
	var at: Vector3 = w.position + Vector3(side, 0, -far).rotated(Vector3.UP, w.turn)
	at.y = main.ground_at(at.x, at.z)
	main.dev.parts.partner.at = at
	main.dev.parts.partner.home = at
	await wait(0.4)
	look(at + Vector3.UP * 0.9)
	await wait(0.2)


func look(at: Vector3) -> void:
	var to: Vector3 = at - main.walker.cam.global_position
	main.walker.turn = atan2(-to.x, -to.z)
	main.walker.tilt = atan2(to.y, Vector2(to.x, to.z).length())


func life() -> float:
	return main.dev.parts.partner.life


func shot_(n: String) -> void:
	await shot(n)


func use(id: int, long := 0.0) -> void:  # with the keys, as a player does
	await asks(id)
	if id != 4:
		click(MOUSE_BUTTON_LEFT, false)
	await spoken()
	if id == 4:
		await wait(maxf(long, 0.05))
		click(MOUSE_BUTTON_LEFT, false)
		await frames(2)


func asks(id: int) -> void:  # its key and the button: the ritual begins
	await tap(s.KEYS[s.loadout.find(id)])
	await frames(2)
	if Catalog.definition(id).targeting != "self":
		click(MOUSE_BUTTON_LEFT, true)
		await wait(0.05)
	await frames(2)


func rite(who := 1) -> bool:
	return s.show_.live.values().any(func(c: Dictionary) -> bool: return c.who == who and c.stage == Judge.RITE)


func spoken(who := 1) -> void:  # until the ritual is over
	var t := 0.0
	while rite(who) and t < 6.0:
		await main.get_tree().process_frame
		t += main.get_process_delta_time()


func right() -> void:
	click(MOUSE_BUTTON_RIGHT, true)
	await frames(2)
	click(MOUSE_BUTTON_RIGHT, false)
	await frames(2)


func keys() -> void:
	stand()
	await fresh([4, 5, 11, 12, 14])
	main.ritual.holds = 0
	await tap(KEY_1)
	ok("without a God Shard there is no skill", s.aiming == 0)
	await wait(0.5)  # it fades
	ok("and no bar", not s.hud.bar.visible)
	main.ritual.holds = 1
	main.words.away()
	await wait(0.5)
	ok("with empty hands there is no bar", not s.hud.bar.visible and not s.show_.gems.has(1))
	await tap(KEY_3)
	ok("and no skill, only a hint: " + s.hud.line.text, s.aiming == 0 and "wheel" in s.hud.line.text)
	await shot("keys-0-hint")
	await tap(KEY_K)
	ok("nor the list", not s.hud.is_open())
	await word(s.SHARD)
	await wait(0.6)
	ok(
		"the wheel brings the God Shard of Memory, and the bar",
		main.words.chosen == s.SHARD and s.hud.bar.visible and s.judge.of(1).holds and s.show_.gems.has(1) and s.show_.gems[1].visible
	)
	await tap(KEY_3)
	ok("a key: the goal lies on the ground", s.aiming == 11 and s.show_.shown.any(func(q: Dictionary) -> bool: return q.node != null))
	await shot("keys-1-aims")
	await right()
	ok(
		"the right button leaves it",
		s.aiming == 0 and s.left(11) == 0.0 and s.show_.shown.all(func(q: Dictionary) -> bool: return q.node == null)
	)
	await tap(KEY_3)
	await tap(KEY_3)
	await wait(0.6)
	ok("the same key once more: first the ritual", rite() and not s.show_.has(1, 11) and s.left(11) == 0.0 and s.show_.rites.has(1))
	await shot("keys-2-ritual")
	scroll()
	await frames(3)
	ok("the wheel waits for it", main.words.chosen == s.SHARD and rite())
	await right()
	ok("the right button breaks it off, and it costs nothing", s.casting().is_empty() and s.left(11) == 0.0 and not s.show_.has(1, 11))
	await wait(0.6)
	ok("nothing of it is left", s.show_.rites.is_empty() and s.show_.live.is_empty())
	await tap(KEY_3)
	await tap(KEY_3)
	await frames(2)
	await spoken()
	await frames(2)
	ok("spoken to its end it casts", s.show_.has(1, 11) and s.left(11) > 12.0)
	await shot("keys-3-rests")
	await tap(KEY_3)
	ok("it rests: no goal", s.aiming == 0)
	main.words.away()
	await wait(0.6)
	ok(
		"the shard is put away: what burns goes on, the bar is gone",
		s.show_.has(1, 11) and not s.hud.bar.visible and not s.judge.of(1).holds
	)
	await tap(KEY_1)
	ok("and nothing new begins", s.aiming == 0 and s.casting().is_empty())
	await word(s.SHARD)
	await wait(0.3)
	await asks(4)
	await spoken()
	await wait(0.8)
	ok("the boulder is lifted", s.casting().get("id", 0) == 4 and main.me.pose == "skill")
	await shot("keys-4-lifts")
	await right()
	click(MOUSE_BUTTON_LEFT, false)
	await wait(0.2)
	ok("and laid down again", s.casting().is_empty() and s.left(4) == 0.0)
	await asks(4)
	await wait(0.4)
	main.words.stun = 0.5
	await wait(0.2)
	click(MOUSE_BUTTON_LEFT, false)
	ok("a blow breaks the ritual off", s.casting().is_empty() and s.left(4) == 0.0)
	main.words.stun = 0.0
	await asks(4)
	await wait(0.3)
	main.menu.open = true
	await wait(0.2)
	main.menu.open = false
	click(MOUSE_BUTTON_LEFT, false)
	ok("so does the menu", s.casting().is_empty() and s.left(4) == 0.0)
	await wait(0.4)
	await use(4, 0.6)
	await wait(0.1)
	ok("let go, it flies", s.show_.has(1, 4) and s.left(4) > 7.0)
	await wait(2.0)
	ok("and is gone", not s.show_.has(1, 4))
	s.cools.clear()
	s.judge.of(1).run.ready.clear()
	await asks(4)
	click(MOUSE_BUTTON_LEFT, false)
	await spoken()
	await frames(2)
	var flies: Array = s.show_.live.values().filter(func(c: Dictionary) -> bool: return c.id == 4 and c.begun)
	ok("let go too early it flies after the ritual, weakly", flies.size() == 1 and flies[0].charge == 0.0)
	await wait(2.2)
	await word("tak")
	await wait(1.2)
	ok("the words still come: %s" % main.words.chosen, main.words.state() == 3.0)
	await tap(KEY_2)
	await wait(0.3)
	ok("with a word in the hands the keys cast nothing", main.words.chosen == "tak" and s.aiming == 0)
	await word(s.SHARD)
	await wait(1.0)
	await tap(KEY_2)
	await wait(0.1)
	ok("back at the shard they do", s.aiming == 5)
	scroll()
	await frames(3)
	ok("the wheel leaves the skill", s.aiming == 0)
	main.words.chosen = s.SHARD
	await wait(0.3)
	press(KEY_E, true)
	await wait(0.6)
	await tap(KEY_2)
	click(MOUSE_BUTTON_LEFT, true)
	await frames(2)
	click(MOUSE_BUTTON_LEFT, false)
	ok("while they hold their own God Shard the hands cast nothing", s.casting().is_empty() and s.left(5) == 0.0)
	press(KEY_E, false)
	s.leave()
	await wait(2.5)
	main.words.chosen = s.SHARD
	await wait(0.3)
	var stood: Vector3 = main.walker.position
	await tap(KEY_R)
	press(KEY_W, true)
	await wait(0.7)
	ok("Leviathan needs nobody, and in its ritual the feet stand", rite() and main.walker.position.distance_to(stood) < 0.15)
	press(KEY_W, false)
	await spoken()
	await wait(0.3)
	ok("then the desert is there, also without an enemy", s.show_.has(1, 14) and s.show_.deserts.size() == 1 and s.left(14) > 100.0)
	await wait(2.2)
	ok("and it strikes", s.show_.live.values().any(func(c: Dictionary) -> bool: return c.id == 14 and c.has("under")))
	await tap(KEY_K)
	await wait(0.3)
	ok("the list is open, nobody walks", s.hud.is_open() and main.menu.typing)
	await shot("keys-5-list")
	s.hud._place(1)
	s.hud._choose(13)
	ok("another skill in the second place", s.loadout[1] == 13 and s.judge.of(1).loadout == s.loadout)
	s.hud._choose(12)
	ok("one that is there already changes places", s.loadout[1] == 12 and s.loadout[3] == 13 and Catalog.fits(s.loadout))
	s.hud._choose(16)
	ok("an ultimate goes to its own place", s.loadout[4] == 16)
	await tap(KEY_K)
	ok("closed, and one walks again", not s.hud.is_open() and not main.menu.typing)


func hits() -> void:
	stand()
	for q: Array in [
		[3, 12.0, 4.5],
		[4, 12.0, 1.5],
		[5, 10.0, 2.2],
		[6, 12.0, 4.2],
		[9, 9.0, 1.6],
		[10, 12.0, 2.4],
		[11, 9.0, 2.0],
		[12, 14.0, 1.0],
		[13, 12.0, 4.6]
	]:
		stand()
		await fresh([q[0], 1, 2, 7, 14])
		await partner(q[1])
		if q[0] in [5, 9, 11, 13]:
			look(main.dev.parts.partner.at)
			await frames(3)
		var before := life()
		await use(q[0], 1.0 if q[0] == 4 else 0.0)
		if q[0] == 3:
			ok("Dust Devil throws them up: %.1f m" % await rises(q[2]), thrown > 1.5)
		else:
			await wait(q[2])
		ok("%s: %.0f of the partner's health" % [Catalog.definition(q[0]).name, before - life()], life() < before and s.stacks == 1)
	stand()
	await fresh([4, 5, 8, 12, 14])
	await partner(14.0)
	var began := life()
	main.dev.parts.partner.life = 1000.0  # or it does not live to the last of them
	main.dev.parts.partner.rest = -99.0
	began = life()
	await use(14)
	await wait(15.6)
	ok("Call of the Leviathan, five strikes: %.0f" % (began - life()), began - life() >= 75.0 and s.show_.live.is_empty())
	ok("and not one at whoever called it", main.life.health == 100.0)
	await wait(2.0)
	ok("the desert has gone", s.show_.deserts.is_empty())
	main.dev.parts.partner.life = 100.0
	stand()
	await fresh([4, 5, 8, 12, 15])
	await partner(12.0)
	look(main.dev.parts.partner.at)
	await frames(3)
	began = life()
	var from: Vector3 = main.walker.position
	await use(15)
	press(KEY_W, true)
	await wait(5.0)
	var high: Vector3 = main.walker.position - from
	ok(
		"Judgment of the Sun: %.0f, they float %.1f m high and do not walk" % [began - life(), high.y],
		life() < began and Vector2(high.x, high.z).length() < 0.3 and absf(high.y - Catalog.SUN.high) < 0.3
	)
	press(KEY_W, false)
	await wait(8.0)  # the glass lies three seconds longer
	ok("they are down again and whole", main.walker.is_on_floor() and main.walker.position.y - from.y < 0.2 and main.life.health == 100.0)
	ok("it goes out", s.show_.live.is_empty() and s.show_.effects.active.is_empty())
	# what does not strike
	stand()
	await fresh([1, 2, 7, 8, 16])
	from = main.walker.position
	await use(2)
	press(KEY_W, true)
	await wait(0.6)
	var fast := Vector2(main.walker.velocity.x, main.walker.velocity.z).length()
	ok("Shifting Sands: %.1f m/s" % fast, absf(fast - 4.2 * 1.4) < 0.3 and not main.me.figure.visible)
	await tap(KEY_4)
	ok("and attacks nobody", not s.show_.has(1, 8))
	press(KEY_W, false)
	await wait(1.8)
	ok("one is whole again", main.me.figure.visible and not s.show_.has(1, 2))
	stand()
	var hat: MeshInstance3D = main.me.figure.parts().filter(func(i: MeshInstance3D) -> bool: return i.has_meta("kind") and i.get_meta("kind") == "hat")[0]
	await use(16)
	await wait(2.2)
	var many: int = main.friends.all.size()
	ok(
		"Dominion: the sand form",
		s.show_.forms.has(1) and not hat.visible and main.life.health == 100.0 and main.walker.get_child_count() > 0
	)
	press(KEY_W, true)
	await wait(1.2)
	press(KEY_W, false)
	ok("sand where they stepped: %d" % s.show_.steps.size(), s.show_.steps.size() >= 3)
	await use(8)
	await wait(0.5)
	ok("ready sooner: %.1f s" % s.left(8), absf(s.left(8) - 22.0 * 0.8 + 0.6) < 0.5)
	await wait(12.0)
	ok("and what was before", hat.visible and s.show_.forms.is_empty() and main.friends.all.size() == many)
	main.dev.parts.act_partner("goes")


var thrown := 0.0


func rises(secs: float) -> float:  # how high the partner comes in this time
	thrown = 0.0
	var p: Dictionary = main.dev.parts.partner
	var t := 0.0
	while t < secs:
		await main.get_tree().process_frame
		t += main.get_process_delta_time()
		thrown = maxf(thrown, p.at.y - main.ground_at(p.at.x, p.at.z))
	return thrown


func hurt() -> void:  # the partner does it to this player
	if main.args.has("night"):
		main.day.ahead = 60.0 * 18.0
	stand()
	await fresh([4, 5, 8, 12, 14])
	await partner(10.0)
	main.life.safe = false
	var p: Dictionary = main.dev.parts.partner
	var i := 100
	for id: int in [4, 12, 5, 11, 7, 1]:
		await fresh([4, 5, 8, 12, 14])
		stand()
		s.judge.of(99).loadout = PackedInt32Array([id, 2, 8, 9, 15])
		await wait(0.6)
		i += 1
		var eyes: Vector3 = p.at + Vector3.UP * 1.7
		var goal: Vector3 = main.walker.position + (Vector3.UP * 1.1 if id in [4, 12] else Vector3.ZERO)
		if id == 1:
			p.at = main.walker.position + Vector3(0, 0, -4)
			await wait(0.6)
			eyes = p.at + Vector3.UP * 1.7
		s.judge.hears(99, [Judge.BEGIN, i, id, eyes, goal])
		ok("%s: first their ritual, and it hurts nobody" % Catalog.definition(id).name, rite(99) and main.life.health == 100.0)
		await spoken(99)
		if id == 4:
			await wait(0.5)
			s.judge.hears(99, [Judge.RELEASE, eyes, goal])
		await wait(1.0)
		if id == 7:
			press(KEY_W, true)
			await wait(0.35)
			var v := Vector2(main.walker.velocity.x, main.walker.velocity.z).length()
			press(KEY_W, false)
			ok("Quicksand holds the feet: %.1f m/s" % v, absf(v - 4.2 * 0.7) < 0.25)
		elif id == 1:
			await wait(0.6)
			ok("Sandstorm in the eyes", s.show_.sheet.visible)
			await shot("hurt-storm")
			main.walker.turn += 0.35  # the sand hangs in the world, not on the screen
			await frames(2)
			await shot("hurt-storm-turned")
			main.walker.turn -= 0.35
		else:
			await wait(0.9)
			ok("%s costs this player %.0f" % [Catalog.definition(id).name, 100.0 - main.life.health], main.life.health < 99.0)
	await fresh([4, 5, 8, 12, 14])  # without the shard the host lets nobody begin
	s.judge.of(99).loadout = PackedInt32Array([3, 2, 8, 9, 15])
	s.judge.hears(99, [Judge.HOLDS, false])
	p.at = main.walker.position + Vector3(0, 0, -8)
	await wait(0.5)
	s.judge.hears(99, [Judge.BEGIN, 150, 3, p.at + Vector3.UP * 1.7, main.walker.position])
	await wait(0.2)
	ok("whoever does not hold the shard casts nothing", not rite(99) and s.show_.live.is_empty() and not s.show_.gems.has(99))
	s.judge.hears(99, [Judge.HOLDS, true])
	var ground: float = main.walker.position.y
	s.judge.hears(99, [Judge.BEGIN, 151, 3, p.at + Vector3.UP * 1.7, main.walker.position + Vector3.UP * 1.7])
	await spoken(99)
	var top := 0.0
	var t := 0.0
	while t < 2.0:
		await main.get_tree().process_frame
		t += main.get_process_delta_time()
		top = maxf(top, main.walker.position.y - ground)
	ok("Dust Devil throws this player %.1f m up" % top, top > 1.0 and main.life.health < 100.0)
	await fresh([4, 5, 8, 12, 14])
	stand()
	p.at = main.walker.position + Vector3(0, 0, -8)
	s.judge.of(99).loadout = PackedInt32Array([3, 2, 8, 9, 15])
	main.words.chosen = "taku"
	look(p.at + Vector3.UP)
	await wait(1.6)
	s.judge.hears(99, [Judge.BEGIN, 152, 3, p.at + Vector3.UP * 1.7, main.walker.position + Vector3.UP * 1.7])
	await spoken(99)
	click(MOUSE_BUTTON_LEFT, true)
	await wait(1.1)
	ok("the Guard catches it: %.0f" % main.life.health, main.life.health == 100.0 and main.walker.position.y - ground < 0.5)
	click(MOUSE_BUTTON_LEFT, false)
	await wait(1.0)
	await fresh([4, 5, 8, 12, 14])
	stand()
	await wait(0.6)
	ok("the sand is out of the eyes, the feet are free", s.pace() == 1.0 and not s.in_storm())
	await use(8)
	await wait(0.4)
	main.life.strikes(40.0, 99)
	ok(
		"Sandstone Armor: 40 costs %.0f" % (100.0 - main.life.health),
		is_equal_approx(main.life.health, 70.0) and s.show_.forms[1].share < 1.0
	)
	main.life.forget()
	main.life.strikes(90.0, 99)
	await wait(0.3)
	ok(
		"then it breaks: 90 costs %.0f" % (100.0 - main.life.health),
		is_equal_approx(main.life.health, 30.0) and s.shell == 0.0 and not s.show_.has(1, 8)
	)
	await asks(5)
	click(MOUSE_BUTTON_LEFT, false)
	main.life.becomes(0.0)
	await wait(0.3)
	ok("death ends the own skills", s.show_.live.keys().all(func(k: Vector2i) -> bool: return k.x != 1) and s.aiming == 0)
	await wait(5.5)
	main.net.fights = false
	stand()
	await wait(0.4)
	s.judge.of(99).loadout = PackedInt32Array([4, 5, 8, 12, 15])
	s.judge.hears(99, [Judge.BEGIN, 200, 5, p.at + Vector3.UP * 1.7, main.walker.position])
	await wait(2.2)
	ok("in peace nobody is hurt", main.life.health == 100.0)
	main.net.fights = true
	main.life.safe = true
	main.dev.parts.act_partner("goes")


func looks() -> void:  # as the player sees it
	var hour: String = main.args.get("name", "")
	if main.args.has("night"):
		main.day.ahead = 60.0 * 18.0
	var all := {
		1: [0.5, 2.0],
		2: [0.3, 1.2],
		3: [0.6, 1.6],
		4: [-0.9, 0.25, 0.75],
		5: [0.8, 1.62, 2.0],
		6: [0.5, 1.5],
		7: [0.6, 2.5],
		8: [0.6],
		9: [0.3, 0.85],
		10: [0.4, 1.1],
		11: [0.6, 2.0],
		12: [0.08, 0.3],
		13: [1.2, 1.55, 2.5],
		14: [0.7, 1.0, 1.4, 2.04, 2.5, 4.4, 7.3],
		15: [0.9, 2.2, 3.4, 6.5],
		16: [0.6, 1.5, 4.0]
	}
	for id: int in all:
		if main.args.has("only") and not str(id) in (main.args.only as String).split(","):
			continue
		stand()
		var l := [4, 5, 8, 12, 14]
		if Catalog.ultimate(id):
			l[4] = id
		elif not id in l:
			l[0] = id
		await fresh(l)
		if id not in [1, 2, 8, 16]:
			await partner(13.0)
			look(main.dev.parts.partner.at + Vector3.UP * 0.4)
		main.life.safe = true
		await wait(0.2)
		var t0: float = s.now
		await asks(id)
		await wait(Catalog.rite(id) * 0.6)
		await shot("%s%02d-ritual" % [hour, id])
		if id != 4:
			click(MOUSE_BUTTON_LEFT, false)
		await spoken()
		if id == 4:
			await wait(1.8)
			await shot("%s%02d-0" % [hour, id])
			click(MOUSE_BUTTON_LEFT, false)
			await frames(1)
		if id in [1, 8, 16]:
			main.walker.tilt = deg_to_rad(-55.0 if id == 8 else -20.0)
		t0 = s.now
		var i := 0
		for t: float in all[id]:
			i += 1
			while s.now - t0 < t:
				await main.get_tree().process_frame
			await shot("%s%02d-%d" % [hour, id, i])
		await wait(0.3)
	main.dev.parts.act_partner("goes")


func theirs() -> void:  # the partner does them, seen from the side
	var all := {
		1: [0.8],
		2: [0.5],
		3: [0.3, 0.9],
		4: [1.0, -0.12],
		5: [0.6, 1.62],
		6: [0.5],
		7: [0.4],
		8: [0.8],
		9: [0.4],
		10: [0.3],
		11: [0.5],
		12: [0.1],
		13: [0.5],
		16: [0.5, 1.4, 3.0],
		14: [0.8, 1.35, 2.05, 4.0, 4.5],  # these two stand somewhere else
		15: [0.8, 2.0, 5.0]
	}
	var hour: String = main.args.get("name", "")
	if main.args.has("night"):
		main.day.ahead = 60.0 * 18.0
	stand()
	await fresh([4, 5, 8, 12, 14])
	await partner(4.2)
	main.life.safe = true
	var p: Dictionary = main.dev.parts.partner
	p.turn = main.walker.turn + PI * 0.75
	var i := 300
	for id: int in all:
		if main.args.has("only") and not str(id) in (main.args.only as String).split(","):
			continue
		await fresh([4, 5, 8, 12, 14])
		var l := PackedInt32Array([id, 4, 5, 6, 14]) if Catalog.normal(id) else PackedInt32Array([4, 5, 6, 7, id])
		if id in [4, 5, 6]:
			l = PackedInt32Array([4, 5, 6, 7, 14])
		s.judge.of(99).loadout = l
		if id in [14, 15]:  # from far off, with their whole size
			await partner(52.0 if id == 14 else 17.0, 3.0)
			main.walker.tilt = deg_to_rad(5.0 if id == 14 else 14.0)
			p = main.dev.parts.partner
			p.turn = main.walker.turn + PI * 0.75
			await fresh([4, 5, 8, 12, 14])
			s.judge.of(99).loadout = l
		await wait(0.6)
		if not id in [14, 15]:
			look(p.at + Vector3.UP * 1.0)
		i += 1
		var eyes: Vector3 = p.at + Vector3.UP * 1.7
		var ahead := Vector3(-sin(p.turn), 0, -cos(p.turn))
		var goal: Vector3 = (
			main.skills.floor_(p.at + ahead * 7.0) if Catalog.definition(id).targeting in ["ground", "channel"] else eyes + ahead * 20.0
		)
		s.judge.hears(99, [Judge.BEGIN, i, id, eyes, goal])
		await wait(Catalog.rite(id) * 0.6)
		await shot("%stheirs-%02d-ritual" % [hour, id])
		await spoken(99)
		var t0: float = s.now
		var k := 0
		for t: float in all[id]:
			k += 1
			if t < 0.0:
				s.judge.hears(99, [Judge.RELEASE, eyes, goal])
				t0 = s.now
				t = -t
			while s.now - t0 < t:
				await main.get_tree().process_frame
				if id == 15:  # a made-up player does not rise by themself
					p.at.y = main.ground_at(p.at.x, p.at.z) + Catalog.SUN.high * smoothstep(0.0, 1.3, s.now - t0)
					p.speed = Vector3.ZERO
			await shot("%stheirs-%02d-%d" % [hour, id, k])
	main.dev.parts.act_partner("goes")


func cost() -> void:  # the same place without and with skills, and what is left afterwards
	stand()
	await partner(14.0)
	main.life.safe = true
	main.dev.parts.partner.rest = -99.0
	var times := []  # every picture, also while a ritual is spoken
	var calls := [0]
	var last := [Time.get_ticks_usec()]  # by the real clock: the engine shortens long steps
	var slow := []
	var each := func() -> void:
		var now := Time.get_ticks_usec()
		times.append((now - last[0]) / 1000.0)
		last[0] = now
		if times[-1] > 21.0:
			var on: Array = s.show_.live.values().map(
				func(c: Dictionary) -> String: return "%d %s %.2f" % [c.d.id, c.get("begun", false), c.t]
			)
			slow.append("%.0f ms, picture %d, %s" % [times[-1], times.size(), on])
		calls[0] = maxi(calls[0], int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)))
	main.get_tree().process_frame.connect(each)
	var anew := func() -> void:
		await wait(0.3)  # telling the last result stops the picture itself
		times.clear()
		slow.clear()
		calls[0] = 0
	var measure := func(seconds: float) -> Array:
		if seconds > 0.0:
			await anew.call()
			await wait(seconds)
		var q := times.duplicate()
		q.sort()
		return [q[q.size() / 2], q[int(q.size() * 0.99)], q[-1], calls[0]]
	var tell := func(n: String, q: Array) -> void:
		print("SKILLS cost %-28s middle %.2f ms, 99 of 100 below %.2f ms, longest %.2f ms, at most %d calls" % [n, q[0], q[1], q[2], q[3]])
		for t: String in slow:
			print("SKILLS cost     slow: ", t)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)  # or one measures the screen
	Engine.max_fps = 0
	await fresh([1, 13, 11, 4, 14])
	await wait(2.0)
	tell.call("nothing", await measure.call(4.0))
	var nodes := func() -> int: return s.show_.find_children("*", "", true, false).size()  # with the stones and sprites it keeps for the next time
	var levels := []
	var only: String = main.args.get("only", "1,14,15,16")  # to measure it in two parts
	for round_ in 3 if "14" in only else 0:
		await fresh([1, 13, 11, 6, 14])
		look(main.dev.parts.partner.at)
		main.dev.parts.partner.life = 100.0
		await anew.call()
		await use(14)
		await use(1)
		await use(13)
		await use(11)
		await use(6)
		await wait(4.0)
		var q: Array = await measure.call(0.0)
		tell.call("five skills at once, %d" % round_, q)
		await wait(12.0)
		levels.append(
			[
				nodes.call(),
				int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
				int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0)
			]
		)
	print("SKILLS cost after each round: [own nodes, all nodes, MB on the card] ", levels)
	await wait(1.0)
	ok("nothing is left of them", s.show_.live.is_empty() and s.show_.effects.active.is_empty() and s.show_.bits.is_empty())
	if levels:
		ok("outside of its own store it does not grow", levels[-1][1] - levels[-1][0] == levels[0][1] - levels[0][0])
	tell.call("nothing, afterwards", await measure.call(3.0))
	for id: int in [15, 16, 15, 16]:  # the other two by themselves, twice: the first time shows what was not ready
		if not str(id) in only:
			continue
		await fresh([1, 13, 11, 4, id])
		look(main.dev.parts.partner.at)
		await anew.call()
		await use(id)
		if id == 16:
			press(KEY_W, true)
		await wait(6.0)
		press(KEY_W, false)
		tell.call(Catalog.definition(id).name, await measure.call(0.0))
		await wait(7.0)
	if "1" in only.split(","):  # inside the storm of somebody else: its veil lies over the whole picture
		await fresh([4, 5, 8, 12, 14])
		stand()
		var p: Dictionary = main.dev.parts.partner
		p.at = main.walker.position + Vector3(0, 0, -4)
		look(p.at + Vector3.UP * 1.2)
		s.judge.of(99).loadout = PackedInt32Array([1, 2, 8, 9, 15])
		await wait(0.6)
		s.judge.hears(99, [Judge.BEGIN, 900, 1, p.at + Vector3.UP * 1.7, main.walker.position])
		await spoken(99)
		await wait(1.0)
		var q: Array = await measure.call(4.0)
		ok("it was in the eyes all the time", s.show_.sheet.visible)
		tell.call("in the storm of another", q)
	main.get_tree().process_frame.disconnect(each)
	main.dev.parts.act_partner("goes")


func page() -> void:  # the settings: does everything fit?
	await tap(KEY_ESCAPE)
	await wait(0.5)
	main.menu.show_sheet("settings")
	await wait(1.5)
	await shot("settings")
	await tap(KEY_ESCAPE)
