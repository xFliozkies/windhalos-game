extends "../ritual/test.gd"
# uv run play.py --skills DIR [--part keys,hits,hurt,looks,theirs,cost,page]: a player with real keys and a real mouse uses the skills of the Desert Sorcerer on the partner of the developer tool, and the partner uses them on the player.
# keys: choosing, leaving, resting, the list. once: one press is one cast, whatever else is pressed. hangs: Dust Devil holds up whoever it throws. dome: a whole Dominion with the partner, its three ends, its pictures. clones: the figures of a Sandstorm.
# dive: the Leviathan from the side. sky: Judgment from far away. hand: the shard over the open palm. hits: every skill strikes. hurt: what they do to this player. looks, theirs: pictures into DIR, which must exist. --at-dune 1: in the desert.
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
	main.get_tree().create_timer(float(main.args.get("most", "240"))).timeout.connect(
		func() -> void:
			print("SKILLS FAIL  it hangs, and is ended")
			main.leave()
	)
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
	s.judge.hears(99, [Judge.HOLDS, true])
	await wait(0.4)
	look(at + Vector3.UP * 0.9)
	await wait(0.2)


func look(at: Vector3) -> void:
	var to: Vector3 = at - main.walker.cam.global_position
	main.walker.turn = atan2(-to.x, -to.z)
	main.walker.tilt = atan2(to.y, Vector2(to.x, to.z).length())


func life() -> float:
	return main.dev.parts.partner.life


func shot(n: String) -> void:
	if DisplayServer.get_name() != "headless":  # there is no picture
		await super.shot(n)


func use(id: int, long := 0.0) -> void:  # with the keys, as a player does
	await asks(id)
	await spoken()
	if id == 4:
		await wait(maxf(long, 0.05))
		await lets_go()


func asks(id: int) -> void:  # its key: the ritual begins
	var k: Key = s.KEYS[s.loadout.find(id)]
	await tap(k)
	await frames(4)


func lets_go() -> void:
	click(MOUSE_BUTTON_LEFT, false)
	await frames(2)


func rite(who := 0) -> bool:  # 0: this player
	who = who if who else main.net.me
	return s.show_.live.values().any(func(c: Dictionary) -> bool: return c.who == who and c.stage == Judge.RITE)


func waits(who := 0) -> bool:  # it is ready, and waits for the left button
	who = who if who else main.net.me
	return s.show_.live.values().any(func(c: Dictionary) -> bool: return c.who == who and c.stage == Judge.READY)


func spoken(who := 0) -> void:  # until the ritual is over, and then it is cast
	await said_(who)
	await goes(who)


func goes(who := 0) -> void:  # the left button. For the boulder it stays down
	if not waits(who):
		return
	if who and who != main.net.me:
		s.judge.hears(who, [Judge.GO, s.judge.of(who).eyes, s.judge.of(who).goal])
		return
	var heavy: bool = s.casting().id == 4
	click(MOUSE_BUTTON_LEFT, true)
	await frames(2)
	if not heavy:
		click(MOUSE_BUTTON_LEFT, false)
		await frames(1)


func said_(who := 0) -> void:  # until the ritual is over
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
	main.words.known = false
	main.ritual.told = 10.0
	await wait(0.6)
	ok("whoever never turned the wheel is told of it", main.ritual.shown > 0.9 and "wheel" in main.ritual.hint.text)
	await word(s.SHARD)
	await wait(0.6)
	main.words.known = false  # also when it was not the wheel that brought it
	main.ritual.told = 10.0
	await wait(0.6)
	ok("with the shard in the hand nobody is told to turn it", main.ritual.shown == 0.0)
	ok(
		"the wheel brings the God Shard of Memory, and the bar",
		main.words.chosen == s.SHARD and s.hud.bar.visible and s.judge.of(1).holds and s.show_.gems.has(1) and s.show_.gems[1].visible
	)
	main.walker.tilt = 0.9
	await frames(3)
	await tap(KEY_3)
	await frames(3)
	ok("up in the sky is no goal, and one hears why: " + s.hud.line.text, not rite() and s.hud.line.text in s.WHY.values())
	main.walker.tilt = deg_to_rad(-10.0)
	await frames(3)
	await tap(KEY_3)
	await wait(0.6)
	ok("one press: the ritual", rite() and not s.show_.has(1, 11) and s.left(11) == 0.0 and s.show_.rites.has(1))
	var lies := func() -> Vector3: return s.show_.shown[0].node.global_position if s.show_.shown and s.show_.shown[0].node else Vector3.INF
	var lay: Vector3 = lies.call()
	main.walker.turn += 0.3
	await frames(3)
	ok("its goal lies on the ground and follows the eyes", lay.is_finite() and lay.distance_to(lies.call()) > 0.5)
	await shot("keys-2-ritual")
	await right()
	press(KEY_E, true)
	await tap(KEY_F)
	await wait(0.2)
	press(KEY_E, false)
	ok("the right button and other hands change nothing", rite() and main.ritual.s == 0.0)
	scroll()
	await frames(4)
	ok("the wheel puts the shard away: broken off", main.words.chosen != s.SHARD and s.casting().is_empty() and s.left(11) == 0.0)
	await wait(0.6)
	ok("nothing of it is left", s.show_.rites.is_empty() and s.show_.live.is_empty())
	await word(s.SHARD)
	await wait(0.4)
	await tap(KEY_3)
	await frames(2)
	await said_()
	await wait(1.2)
	ok(
		"spoken to its end it waits: " + s.hud.under.text,
		waits() and s.left(11) == 0.0 and s.show_.rites.has(1) and "Left" in s.hud.under.text
	)
	await shot("keys-2-ready")
	await right()
	await tap(KEY_1)
	ok("the right button and the keys do not take it away", waits() and s.casting().id == 11)
	main.walker.tilt = 0.9
	await frames(3)
	await goes()
	ok("into the sky it does not go, and stays ready: " + s.hud.line.text, waits() and s.hud.line.text in s.WHY.values())
	main.walker.tilt = deg_to_rad(-10.0)
	await frames(3)
	await goes()
	await frames(2)
	ok("the left button casts it", s.show_.has(1, 11) and s.left(11) > 12.0)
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
	ok("the right button does not lay it down", s.casting().get("id", 0) == 4)
	main.words.stun = 0.5
	await wait(0.2)
	await lets_go()
	ok("a blow does", s.casting().is_empty() and s.left(4) == 0.0)
	main.words.stun = 0.0
	await asks(4)
	await wait(0.4)
	main.words.stun = 0.5
	await wait(0.2)
	await lets_go()
	ok("and breaks the ritual off too", s.casting().is_empty() and s.left(4) == 0.0)
	main.words.stun = 0.0
	await asks(4)
	await wait(0.3)
	main.menu.open = true
	await wait(0.2)
	main.menu.open = false
	await lets_go()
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
	click(MOUSE_BUTTON_LEFT, true)
	await frames(2)
	await lets_go()
	await said_()
	await wait(0.3)
	ok("a click during the ritual throws nothing", waits())
	await goes()
	await lets_go()
	var flies: Array = s.show_.live.values().filter(func(c: Dictionary) -> bool: return c.id == 4 and c.begun)
	ok("a short click after it does, weakly", flies.size() == 1 and flies[0].charge < 0.3)
	await wait(2.2)
	await word("tak")
	await wait(1.2)
	ok("the words still come: %s" % main.words.chosen, main.words.state() == 3.0)
	await tap(KEY_2)
	await wait(0.3)
	ok("with a word in the hands the keys cast nothing", main.words.chosen == "tak" and not s.binds())
	await word(s.SHARD)
	await wait(1.0)
	await tap(KEY_2)
	await wait(0.1)
	ok("back at the shard they do", s.casting().get("id", 0) == 5)
	scroll()
	await frames(4)
	ok("the wheel leaves the skill", not s.binds())
	main.words.chosen = s.SHARD
	await wait(0.3)
	press(KEY_E, true)
	await wait(0.6)
	await tap(KEY_2)
	await wait(0.8)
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
	from = main.walker.position
	await use(16)
	await wait(2.8)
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
	ok("ready as late as ever: %.1f s" % s.left(8), absf(s.left(8) - 22.0 + 0.6) < 0.5)
	await wait(29.0)
	ok("and what was before", hat.visible and s.show_.forms.is_empty() and main.friends.all.size() == many)
	ok("back where they stood", main.walker.position.distance_to(from) < 0.3 and main.space == main.space_at(from))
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
		main.dev.parts.hour(0.0)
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
	main.life.becomes(0.0)
	await wait(0.3)
	ok("death ends the own skills", s.show_.live.keys().all(func(k: Vector2i) -> bool: return k.x != 1) and s.aiming == 0)
	await wait(5.5)
	main.net.fights = false
	stand()
	await wait(0.4)
	s.judge.of(99).loadout = PackedInt32Array([4, 5, 8, 12, 15])
	s.judge.hears(99, [Judge.BEGIN, 200, 5, p.at + Vector3.UP * 1.7, main.walker.position])
	await spoken(99)
	await wait(2.2)
	ok("in peace nobody is hurt", main.life.health == 100.0)
	main.net.fights = true
	main.life.safe = true
	main.dev.parts.act_partner("goes")


func looks() -> void:  # as the player sees it
	var hour: String = main.args.get("name", "")
	if main.args.has("night"):
		main.dev.parts.hour(0.0)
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
		await spoken()
		if id == 4:
			await wait(1.8)
			await shot("%s%02d-0" % [hour, id])
			await lets_go()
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
		main.dev.parts.hour(0.0)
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


func once() -> void:  # one press is one cast: whatever else is pressed meanwhile neither breaks it nor doubles it
	stand()
	for id: int in [5, 12, 14, 15]:
		await fresh([5, 12, 11, 4, id if Catalog.ultimate(id) else 14])
		await partner(12.0)
		look(main.dev.parts.partner.at + Vector3.UP * 0.2)
		await frames(3)
		var begun := {}
		var said := []
		var hears := func(v: Array, _to: int) -> void:
			if v[0] == Judge.CAST and v[1] == 1 and v[4] == Judge.ACTIVE:
				begun[v[2]] = v[3]
			elif v[0] == Judge.NO:
				said.append(v[2])
		s.judge.told.connect(hears)
		await asks(id)
		var began := rite()
		s.hud.line.text = ""
		var text := ""
		var t := 0.0
		while t < Catalog.rite(id) + Catalog.definition(id).cast_time + 0.6:
			var t0: float = s.now
			for b: int in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
				click(b, true)
				await frames(2)
				click(b, false)
				await frames(1)
			await tap(s.KEYS[s.loadout.find(id)])
			await tap(KEY_1)
			t += s.now - t0
			if begun.is_empty():  # afterwards it rests, and says so
				text = s.hud.line.text
		ok(
			(
				'%s: clicked on and on, it comes after the ritual, and once: %s, said %s, "%s"'
				% [Catalog.definition(id).name, begun, said, text]
			),
			began and begun.values() == [id] and said.is_empty() and not text in s.WHY.values()
		)
		s.judge.told.disconnect(hears)
	main.dev.parts.act_partner("goes")


func hour_() -> String:  # --night 1, --quality low: into the names of the pictures
	if main.args.has("night"):
		main.dev.parts.hour(0.0)
	return ("night-" if main.args.has("night") else "") + (main.args.quality + "-" if main.args.has("quality") else "")


func until_(what: Callable, most: float) -> bool:
	var t0: float = s.now
	while not what.call() and s.now - t0 < most:
		await main.get_tree().process_frame
	return what.call()


func after(t0: float, t: float) -> void:  # so many seconds after this moment
	while s.now - t0 < t:
		await main.get_tree().process_frame


func hangs() -> void:  # Dust Devil: up, held there, down again
	stand()
	await fresh([3, 5, 8, 12, 14])
	await partner(10.0)
	main.life.safe = false
	var p: Dictionary = main.dev.parts.partner
	s.judge.of(99).loadout = PackedInt32Array([3, 2, 8, 9, 15])
	var pushes := []
	var hears := func(v: Array, _to: int) -> void:
		if v[0] == Judge.HIT:
			pushes.append(v[7].y)
	s.judge.told.connect(hears)
	s.judge.hears(99, [Judge.BEGIN, 1, 3, p.at + Vector3.UP * 1.7, main.walker.position + Vector3.UP * 1.0])
	await spoken(99)
	var ground: float = main.walker.position.y
	await until_(func() -> bool: return main.walker.position.y > ground + 0.05, 4.0)
	var t0: float = s.now
	var top := 0.0
	var steered: Vector3 = main.walker.position
	press(KEY_W, true)
	while s.now - t0 < 6.0 and (s.now - t0 < 0.3 or not s.whirled.is_empty()):
		await main.get_tree().process_frame
		top = maxf(top, main.walker.position.y - ground)
	press(KEY_W, false)
	var long: float = s.now - t0
	ok("thrown up %.1f m and held there: %.2f s from ground to ground" % [top, long], absf(long - 2.53) < 0.2 and top > 2.0)
	ok("they do not steer: %.1f m" % main.walker.position.distance_to(steered), main.walker.position.distance_to(steered) < 3.5)
	await wait(2.5)
	ok("thrown once for each cast, struck %d times" % pushes.size(), pushes.filter(func(y: float) -> bool: return y > 0.0).size() == 1)
	ok("the fall costs nothing: %.0f" % main.life.health, is_equal_approx(main.life.health, 100.0 - 4.0 * pushes.size()))
	ok("and the feet walk again", s.whirled.is_empty() and main.walker.is_on_floor())
	# the made-up player
	await fresh([3, 5, 8, 12, 14])
	main.life.safe = true
	stand()
	await partner(11.0)
	p = main.dev.parts.partner
	pushes.clear()
	await use(3)
	await until_(func() -> bool: return p.at.y > main.ground_at(p.at.x, p.at.z) + 0.05, 4.0)
	t0 = s.now
	await wait(1.0)
	await shot(hour_() + "hangs")
	await until_(func() -> bool: return p.at.y < main.ground_at(p.at.x, p.at.z) + 0.02, 4.0)
	ok("somebody else hangs as long: %.2f s" % (s.now - t0), absf(s.now - t0 - 2.53) < 0.25)
	s.judge.told.disconnect(hears)
	main.dev.parts.act_partner("goes")


func dome() -> void:  # Dominion with the partner in reach
	var hour := hour_()
	stand()
	await fresh([4, 5, 8, 12, 16])
	await partner(6.0)
	main.life.safe = true
	var p: Dictionary = main.dev.parts.partner
	var home: Vector3 = main.walker.position
	var turn: float = main.walker.turn
	var theirs_: Vector3 = p.at
	var pose: Array = [main.walker.turn, main.walker.tilt]
	await asks(16)
	await spoken()
	var t0: float = s.now
	press(KEY_W, true)
	for q: Array in [[0.35, "1"], [0.75, "2"], [1.15, "3"]]:
		await after(t0, q[0])
		await shot(hour + "dome-opens-" + q[1])
	ok("held while it opens", main.walker.position.distance_to(home) < 0.05 and s.arena.holds())
	press(KEY_W, false)
	ok("both are in it", await until_(func() -> bool: return s.arena.inside() and main.space >= main.ARENA, 3.0))
	var arrived: float = s.now
	await frames(2)
	await wait(0.6)
	await shot(hour + "dome-opens-4")
	var mid: Vector3 = main.arena_at(main.space - main.ARENA)
	ok("nine metres from the middle: %.1f" % main.walker.position.distance_to(mid), absf(main.walker.position.distance_to(mid) - 9.0) < 0.3)
	ok("the other one too", main.space_at(p.at) == main.space and absf(p.at.distance_to(mid) - 9.0) < 0.3)
	ok("the sky and the grass of the world are not seen", not main.sky.visible and not main.meadow.visible)
	await after(arrived, 1.6)
	await shot(hour + "dome-glass-00")
	# solid, and nobody gets out
	look(mid + Vector3.UP * 1.5)
	press(KEY_W, true)
	press(KEY_SHIFT, true)
	await wait(0.4)
	var fast := Vector2(main.walker.velocity.x, main.walker.velocity.z).length()
	ok("fifteen of a hundred quicker: %.2f m/s" % fast, absf(fast - 7.6 * 1.15) < 0.15)
	await wait(1.6)
	var near: float = ((main.walker.position - mid) * Vector3(1, 0, 1)).length()
	ok("the table stands in the way: %.2f m" % near, near > 1.5)
	ok("and in that of a blow", s.wall(mid + Vector3(0, 2.4, 6), mid + Vector3(0, 2.4, -6)) != null)
	main.walker.turn += PI * 0.5
	await wait(3.0)
	near = ((main.walker.position - mid) * Vector3(1, 0, 1)).length()
	ok("nor does one pass the wall: %.2f m" % near, near < 15.0 and near > 13.0)
	press(KEY_W, false)
	press(KEY_SHIFT, false)
	main.walker.position = mid + Vector3(0, 1, 60)  # as a word that opens a door might do
	await wait(0.4)
	ok("whatever carries them out, they stay", ((main.walker.position - mid) * Vector3(1, 0, 1)).length() < 15.0)
	main.walker.position = mid + Vector3(8, 0.05, -4)  # the glass does not stand between them
	main.walker.velocity = Vector3.ZERO
	await frames(4)
	look(p.at + Vector3.UP)
	await use(12)
	await wait(0.6)
	ok("skills strike in there: %.1f" % p.life, absf(p.life - 83.2) < 0.2)
	ok("no second one: %s" % s.hud.line.text, not s.outside(main.walker.position))
	main.walker.position = mid + Vector3(1.5, 0.05, 6.2)
	await frames(4)
	look(mid + Vector3.UP * 2.3)
	await wait(0.5)
	await after(arrived, 15.0)
	await shot(hour + "dome-glass-15")
	main.walker.position = mid + Vector3(-9.0, 0.05, 8.5)
	await frames(4)
	look(mid + Vector3.UP * 3.0)
	await wait(0.6)
	await shot(hour + "dome-wide")
	main.walker.position = mid + Vector3(1.5, 0.05, 6.2)
	await frames(4)
	look(mid + Vector3.UP * 2.3)
	await after(arrived, 28.7)
	await shot(hour + "dome-glass-29")
	ok("it closes after thirty seconds", await until_(func() -> bool: return s.arena.holds(), 3.0))
	ok("%.1f s" % (s.now - arrived), absf(s.now - arrived - 30.0) < 0.7)
	await wait(0.3)
	await shot(hour + "dome-closes")
	ok("everybody is home", await until_(func() -> bool: return main.space == 0 and not s.arena.inside(), 3.0))
	ok(
		"the land was kept for them: the game waited for it %d times" % main.lands.waited,
		main.lands.waited == 0 and main.lands.lands[0].step == main.lands.HERE
	)
	await wait(0.3)
	ok("exactly where they stood: %.2f m" % main.walker.position.distance_to(home), main.walker.position.distance_to(home) < 0.1)
	ok(
		"and look where they looked",
		absf(main.walker.turn - pose[0]) < 0.01 and absf(main.walker.tilt - pose[1]) < 0.01 and turn == pose[0]
	)
	ok("the partner too", p.at.distance_to(theirs_) < 0.1)
	await shot(hour + "dome-home")
	press(KEY_W, true)
	await wait(0.6)
	press(KEY_W, false)
	fast = main.walker.position.distance_to(home)
	ok("they walk, as fast as ever: %.1f m" % fast, fast > 1.0 and s.pace() == 1.0 and main.sky.visible)
	main.dev.parts.act_partner("goes")


func domes() -> void:  # the partner dies in it, the caster dies in it, the world begins anew
	for how: String in ["partner", "caster", "home"]:
		stand()
		await fresh([4, 5, 8, 12, 16])
		await partner(6.0)
		main.life.safe = true
		var p: Dictionary = main.dev.parts.partner
		p.home = p.at + Vector3(20, 0, 0)
		var home: Vector3 = main.walker.position
		var stood_still: Array = [main.lands.waited, main.things.firm.waited]
		await use(16)
		await until_(func() -> bool: return s.arena.inside(), 4.0)
		await wait(1.5)
		ok("the land outside stays on the card, and no other is read", main.lands.lands[0].step == 0 and main.lands.lands[2].step in [1, 2])
		if how == "partner":
			p.life = 0.0
			p.rest = 0.0
			ok("somebody dies in it: it closes", await until_(func() -> bool: return main.space == 0, 3.0))
			ok("whoever lives is home", main.walker.position.distance_to(home) < 0.1)
			await wait(0.3)
			ok("and nothing had to be fetched for it", [main.lands.waited, main.things.firm.waited] == stood_still)
			await wait(5.0)
			ok("whoever died wakes where the dead wake", p.life > 0.0 and p.at.distance_to(p.home) < 0.5)
		elif how == "caster":
			main.life.safe = false
			main.life.becomes(0.0)
			await wait(1.5)
			ok("the caster dies: the other one is home", main.space_at(p.at) == 0)
			await until_(func() -> bool: return not main.life.dead(), 6.0)
			await wait(0.5)
			ok(
				"the caster wakes where the dead wake, not in there, not where it began",
				main.space == 0 and main.walker.position.distance_to(home) > 1.0 and not s.arena.inside()
			)
			main.life.safe = true
		else:
			main.play(1)
			await wait(0.6)
			ok("a new beginning in the middle of it: outside", main.space == 0 and not s.arena.inside() and s.arena.all.is_empty())
	main.dev.parts.act_partner("goes")


func clones() -> void:
	var hour := hour_()
	stand()
	await fresh([1, 5, 8, 12, 14])
	main.life.safe = true
	await use(1)
	await wait(0.8)
	var all: Dictionary = s.show_.clones.all
	ok("four figures: %d" % s.show_.clones.stand().size(), s.show_.clones.stand().size() == 4)
	ok("with this name", all.values().all(func(q: Dictionary) -> bool: return q.f.label.text == main.menu.player_name()))
	var off := 0.0
	for i in 40:
		await main.get_tree().process_frame
		for k: Vector3i in all:
			for n: int in s.judge.clones:
				if s.judge.clones[n].i == k.z and s.judge.clones[n].stands and all[k].stands:
					off = maxf(off, Judge.Execution._far(s.judge._feet(n), all[k].f.node.position))
	ok("one sees them where they are: %.2f m" % off, off < 0.6)
	look(s.show_.clones.stand()[0] + Vector3.UP * 1.2)
	await shot(hour + "clones-in")
	main.walker.turn = 2.3  # to the chest and the boxes at the beginning of the path: the mark must not color them
	main.walker.tilt = -0.25
	await frames(3)
	await shot(hour + "clones-things")
	var one: Vector3 = s.show_.clones.stand()[0]
	main.words.knocks(one, 1.5, 0.0, 0.0, 0.0, 1, 99, -1, 10.0)
	await frames(2)
	ok("a word of somebody else breaks one", s.show_.clones.stand().size() < 4)
	await shot(hour + "clones-breaks")
	await wait(1.4)
	ok("another one rises", s.show_.clones.stand().size() == 4)
	await until_(func() -> bool: return not s.show_.has(1, 1), 8.0)
	await wait(0.2)
	ok("with the storm they are gone", s.show_.clones.all.is_empty() and s.judge.clones.is_empty())
	# that of somebody else, from outside
	await partner(15.0)
	s.judge.of(99).loadout = PackedInt32Array([1, 2, 8, 9, 15])
	var p: Dictionary = main.dev.parts.partner
	s.judge.hears(99, [Judge.BEGIN, 1, 1, p.at + Vector3.UP * 1.7, p.at])
	main.walker.position = p.at + Vector3(0, 0.1, 12.5)
	await frames(4)
	look(p.at + Vector3.UP)
	await spoken(99)
	await wait(1.6)
	await shot(hour + "clones-out-1")
	await wait(1.2)
	await shot(hour + "clones-out-2")
	ok("they wear the name of the partner", all.values().all(func(q: Dictionary) -> bool: return q.f.label.text == "Partner"))
	one = s.show_.clones.stand()[0]
	look(one + Vector3.UP)
	await frames(1)
	var hit: Array = main.words._body(
		main.walker.cam.global_position, one + Vector3.UP * 1.0 + main.walker.cam.global_position.direction_to(one) * 3.0
	)
	ok("a word aims at them as at a body", not hit.is_empty())
	main.dev.parts.act_partner("goes")


func dive() -> void:  # the partner calls the Leviathan at this place, the eyes stand to the side
	var hour := hour_()
	stand()
	await fresh([4, 5, 8, 12, 14])
	await partner(26.0)
	main.life.safe = true
	var p: Dictionary = main.dev.parts.partner
	s.judge.of(99).loadout = PackedInt32Array([4, 5, 6, 7, 14])
	s.judge.hears(99, [Judge.BEGIN, 1, 14, p.at + Vector3.UP * 1.7, p.at])
	await until_(func() -> bool: return s.show_.live.values().any(func(c: Dictionary) -> bool: return c.id == 14 and c.has("under")), 9.0)
	var t0: float = s.now
	var c: Dictionary = s.show_.live.values().filter(func(x: Dictionary) -> bool: return x.id == 14)[0]
	var goal: Vector3 = c.under
	var way: Vector3 = (goal - p.at) * Vector3(1, 0, 1)
	var side: Vector3 = way.normalized().rotated(Vector3.UP, 1.2) if way.length() > 1.0 else Vector3.BACK
	for i in s.show_.acts:
		if i.node is MeshInstance3D and i.node.mesh == s.show_.effects.cache.things.serpent[0]:
			side = i.node.global_basis.z.normalized()
	var at: Vector3 = goal + side * 27.0
	main.walker.position = Vector3(at.x, main.ground_at(at.x, at.z) + 0.1, at.z)
	await frames(3)
	look(goal + Vector3.UP * 7.5)
	var i := 0
	for t: float in [0.6, 0.8, 1.0, 1.2, 1.4, 1.6, 1.8, 2.0, 2.3, 2.6, 2.9]:
		i += 1
		await after(t0, t)
		await shot("%sdive-%02d" % [hour, i])
	main.dev.parts.act_partner("goes")


func sky() -> void:  # Judgment, from near, from 120 m and from 400 m
	var hour := hour_()
	for far: float in [30.0, 120.0, 380.0]:
		stand()
		await fresh([4, 5, 8, 12, 15])
		await partner(8.0)
		main.life.safe = true
		var p: Dictionary = main.dev.parts.partner
		p.at = main.walker.position + Vector3(0, 0, -far)
		p.at.y = main.ground_at(p.at.x, p.at.z)
		await wait(0.4)
		look(p.at + Vector3.UP * [36.0, 60.0, 60.0][[30.0, 120.0, 380.0].find(far)])
		s.judge.of(99).loadout = PackedInt32Array([4, 5, 6, 7, 15])
		s.judge.hears(99, [Judge.BEGIN, 1, 15, p.at + Vector3.UP * 1.7, p.at + Vector3(4, 0, 0)])
		await spoken(99)
		await wait(1.2)
		await shot("%ssky-%d-1" % [hour, far])
		await wait(2.6)
		await shot("%ssky-%d-2" % [hour, far])
	main.dev.parts.act_partner("goes")


func hand() -> void:  # the shard over the palm, the own one and that of somebody else
	var hour := hour_()
	stand(0.0, -4.0)
	await fresh([4, 5, 8, 12, 14])
	await wait(1.2)
	await shot(hour + "hand-own")
	ok("the hand is raised", main.me.pose == "bears")
	await asks(5)
	await wait(0.7)
	await shot(hour + "hand-ritual")
	await said_()
	await wait(0.6)
	await shot(hour + "hand-ready")
	await goes()
	await wait(2.0)
	await partner(2.6)
	main.dev.parts.partner.turn = main.walker.turn + PI * 0.85
	await wait(1.4)
	await shot(hour + "hand-theirs")
	main.words.chosen = "pan"
	await wait(1.0)
	ok("put away it sinks", main.me.pose != "bears")
	main.dev.parts.act_partner("goes")
