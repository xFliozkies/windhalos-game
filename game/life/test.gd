extends "../ritual/test.gd"
var fails := 0


# uv run play.py --life DIR [--part rules,looks,dies,bare,void,skills,partner,menu,cost]: wounds, healing, death and waking up. Pictures go to DIR, which must exist. Also --night 1, --at-red 1, --quality low
func run(m: Node3D) -> void:
	main = m
	dir = main.args.life
	main.walker.begin()
	main.net.state = "alone"
	main.play(1)
	await wait(0.6)
	var part: String = main.args.get("part", "rules,looks,dies,partner")
	place()
	if "looks" in part:
		await looks()
	if "dies" in part:
		await dies()
	if "bare" in part:
		await bare()
	if "void" in part:
		await void_open()
	if "rules" in part:
		await rules()
	if "skills" in part:
		await skills()
	if "menu" in part:
		await menus()
	if "partner" in part:
		await partner()
	if "cost" in part:
		await cost()
	print("LIFE %d faults" % fails)
	main.get_tree().quit()


func ok(what: String, good: bool) -> void:
	fails += 0 if good else 1
	print("LIFE %s  %s" % ["pass" if good else "FAIL", what])


func place() -> void:
	if main.args.has("at-red"):
		put(main.storm.heart.x + 6, main.storm.heart.z + 16, 40, -4)
	else:
		put(0, 4, 0, -4)
	main.dev.run("hour 22" if main.args.has("night") else "hour 10")
	main.life.forget()


func looks() -> void:
	var l: Node3D = main.life
	l.rest = 0.0
	main.ritual.holds = 1
	for h: float in [100.0, 85.0, 60.0, 35.0, 12.0]:
		l.health = h
		l.says_danger = 0.4
		for i in 90:
			l.rest = 0.0
			await main.get_tree().process_frame
		while l.own.beat < 0.7:
			await main.get_tree().process_frame
		await shot("own-%03d" % h)
	l.says_danger = 0.0
	for h: float in [100.0, 30.0]:  # the same shard, brought out with E
		l.health = h
		l.rest = 0.0
		await wait(0.6)
		press(KEY_E, true)
		await wait(1.0)
		await shot("own-out-%03d-comes" % h)
		await wait(1.6)
		l.rest = 0.0
		await shot("own-out-%03d" % h)
		press(KEY_E, false)
		await wait(2.4)
	l.hurts(5.0)
	await wait(0.05)
	await shot("own-struck")
	main.dev.run("word tak")  # does it stand in the way of the hands?
	await wait(0.4)
	click(MOUSE_BUTTON_LEFT, true)
	await wait(1.2)
	await shot("own-hands")
	click(MOUSE_BUTTON_LEFT, false)
	await wait(0.6)
	main.words.away()
	main.walker.tilt = -1.2
	await wait(0.6)
	await shot("own-down")
	l.says_danger = -1.0


func dies() -> void:
	var l: Node3D = main.life
	main.ritual.holds = 1
	l.hurts(70.0)
	await wait(0.8)
	l.hurts(100.0)
	for t: float in [0.3, 0.58, 0.66, 0.75, 0.95, 1.3, 1.9, 2.6]:
		while l.died < t:
			await main.get_tree().process_frame
		await shot("dies-%04.2f" % t)
	while l.dead():
		await main.get_tree().process_frame
	for t: float in [0.3, 0.7, 1.0, 1.4, 2.2]:
		while l.woke < t:
			await main.get_tree().process_frame
		await shot("wakes-%04.2f" % t)


func bare() -> void:  # death without a God Shard
	var l: Node3D = main.life
	main.ritual.holds = 0
	l.strikes(5.0, 7)
	ok("dead at once", l.dead())
	for t: float in [0.3, 0.7, 1.3, 2.4]:
		while l.died < t:
			await main.get_tree().process_frame
		await shot("bare-%04.2f" % t)
	while l.dead():
		await main.get_tree().process_frame
	await wait(0.8)
	await shot("bare-wakes")


func void_open() -> void:  # hurt and dying while they look into the void (hom/hom.gd)
	var l: Node3D = main.life
	var h: Node3D = main.hom
	place()
	main.ritual.holds = 1
	await wait(3.0)
	press(KEY_F, true)
	while h.open < 1.0:
		await main.get_tree().process_frame
	l.hurts(60.0)
	await wait(1.0)
	ok("the void stands open, the shard is not before it: %.2f" % l.own.shows, h.open == 1.0 and l.own.shows == 0.0)
	await shot("void-hurt")
	l.hurts(100.0)
	await wait(1.5)
	ok("death shuts the void: %.2f" % h.open, l.dead() and h.open == 0.0)
	press(KEY_F, false)
	while l.dead():
		await main.get_tree().process_frame
	await wait(1.0)
	ok("they can walk and use the void again", not main.walker.held and not main.walker.rooted and h.may())


func rules() -> void:
	var l: Node3D = main.life
	var w: CharacterBody3D = main.walker
	place()
	await wait(0.5)
	ok("all fresh: %d" % l.health, l.health == 100.0 and not l.dead())
	main.ritual.holds = 0
	main.words.knocks(w.position + Vector3(2.2, 0, 0), 2.5, 4.0, 7.0, 3.4, 1, 7, -1, 5.0)
	ok("without a God Shard any power kills at once", l.dead())
	await wait(1.0)
	ok("and there is no shard that breaks", not l.own.glass.visible)
	await wait(4.2)
	place()
	l.hurts(20.0)
	ok("but a fall costs them only what it costs everybody", l.health == 80.0)
	main.ritual.holds = 1
	place()
	main.words.knocks(w.position + Vector3(0.3, 0, 0), 2.5, 4.0, 7.0, 3.4, 1, -1, -1, 20.0)
	ok("a tak in the middle: %.0f" % l.health, absf(l.health - 80.0) < 1.0)
	await wait(0.7)
	place()
	main.words.knocks(w.position + Vector3(2.2, 0, 0), 2.5, 4.0, 7.0, 3.4, 1, -1, -1, 20.0)
	ok("at its rim far less: %.0f" % l.health, l.health > 90.0 and l.health < 97.0)
	main.net.fights = false
	place()
	main.words.knocks(w.position + Vector3(0.3, 0, 0), 2.5, 4.0, 7.0, 3.4, 1, 7, -1, 20.0)
	ok("fights off: another player pushes, but does not hurt: %.0f" % l.health, l.health == 100.0 and w.thrown > 0.0)
	main.net.fights = true
	await wait(0.7)
	place()
	main.words.fire._catches_fire(0, 7)
	await wait(4.0)
	ok("three seconds of fire: %.0f" % l.health, l.health > 62.0 and l.health < 76.0)
	var before: float = l.health
	await wait(2.0)
	ok("no healing yet: %.0f" % l.health, l.health == before)
	await wait(6.5)
	ok("then it heals: %.0f" % l.health, l.health > before + 2.0)
	l.health = 99.0
	await wait(0.6)
	ok("and is whole again", l.health == 100.0)
	for q: Array in [[4.0, true], [9.0, false]]:
		place()
		await wait(0.2)
		w.position.y += q[0]
		w.velocity = Vector3.ZERO
		await wait(1.8)
		ok("a fall of %.0f m: %.0f" % [q[0], l.health], (l.health == 100.0) == q[1] and l.health > 40.0)
	place()
	w.position.y += 24.0
	await wait(2.6)
	ok("a fall of 24 m kills", l.dead())
	main.words.knocks(w.position, 2.5, 4.0, 7.0, 3.4, 1, -1, -1, 20.0)
	ok("whoever is dead is not struck", w.thrown <= 0.0)
	ok("the others are told 0", l.tells() == 0)
	var clock: float = main.time
	main.ritual.holds = 2
	await wait(4.4)
	ok(
		"they wake up at the start, %.1f m from the middle" % Vector2(w.position.x, w.position.z).length(),
		w.position.length() < 60.0 and not l.dead()
	)
	ok("all fresh, and can walk", l.health == 100.0 and not w.held)
	ok("their God Shards are still theirs, and the day went on", main.ritual.holds == 2 and main.time > clock)
	await wait(2.5)
	ok("calm and whole, nothing is seen of it", not l.own.visible and not l.sheet.visible)
	l.threats.beast = [w.position + Vector3(5, 0, 0), 30.0]
	await wait(1.6)
	ok("something dangerous near: it shows and beats faster, %d a minute" % l.rate(l.health, l.danger), l.own.visible and l.danger > 0.6)
	l.threats.clear()


func skills() -> void:  # what the words of a partner cost, thrown at this player as in the game
	var l: Node3D = main.life
	var d: Node = main.dev.parts
	main.ritual.holds = 1
	for q: Array in [["tak", 3.4, 10, 21], ["take", 3.6, 8, 41], ["ren", 4.6, 1, 6], ["gar", 6.0, 15, 60], ["tak mor", 8.0, 15, 46]]:
		d.act_partner("goes")
		main.words.forget()
		place()
		await wait(0.3)
		d.act_partner(q[0])
		var least := 100.0
		var t := 0.0
		while t < q[1]:
			await main.get_tree().process_frame
			t += main.get_process_delta_time()
			least = minf(least, l.health)
		ok("%s of the partner costs %.0f" % [q[0], 100.0 - least], 100.0 - least >= q[2] and 100.0 - least <= q[3])
	d.act_partner("goes")


func menus() -> void:
	main.ritual.holds = 1
	main.life.hurts(38.0)
	press(KEY_TAB, true)
	await wait(0.5)
	await shot("menu-players")
	press(KEY_TAB, false)
	await wait(0.3)
	main.menu.show_menu("host")
	await wait(0.3)
	await shot("menu-host")
	main.net.state = "hosting"
	main.menu.show_sheet("world")
	await wait(0.3)
	await shot("menu-world")
	main.net.state = "alone"


func partner() -> void:
	var l: Node3D = main.life
	var d: Node = main.dev.parts
	place()
	main.ritual.holds = 1
	d.act_partner("stands")
	var ahead := Vector3(-sin(main.walker.turn), 0, -cos(main.walker.turn))
	d.partner.at = main.walker.position + ahead * 3.0
	d.partner.home = d.partner.at
	await wait(0.6)
	for h: float in [85.0, 50.0, 15.0]:
		d.partner.life = h
		d.partner.rest = 0.0
		await wait(0.8)
		var c: Node3D = l.others[d.PARTNER]
		while c.beat < 0.7:
			await main.get_tree().process_frame
		await shot("partner-%03d" % h)
	d.partner.turn += PI
	await wait(0.6)
	await shot("partner-behind")
	d.partner.turn -= PI
	await wait(0.4)
	d.partner.life = 30.0
	main.words.knocks(d.partner.at + Vector3(0.2, 0, 0), 2.5, 0.0, 0.0, 0.0, 1, 0, -1, 20.0)
	ok("my tak hurts the partner: %.0f" % d.partner.life, d.partner.life < 13.0 and d.partner.life > 5.0)
	main.words.knocks(d.partner.at + Vector3(0.2, 0, 0), 2.5, 0.0, 0.0, 0.0, 1, 0, -1, 20.0)
	ok("and kills them", d.partner.life <= 0.0)
	while not l.others.has(d.PARTNER) or l.others[d.PARTNER].died < 0.0:
		await main.get_tree().process_frame
	var c: Node3D = l.others[d.PARTNER]
	for t: float in [0.4, 0.66, 0.8, 1.1, 1.6]:
		while c.died < t:
			await main.get_tree().process_frame
		await shot("partner-dies-%04.2f" % t)
	ok("their body is gone", not main.friends.all[d.PARTNER].figure.visible)
	await wait(4.0)
	ok("they are back, whole", main.friends.all[d.PARTNER].figure.visible and main.friends.all[d.PARTNER].life == 100.0)
	await shot("partner-back")
	d.act_partner("goes")


func cost() -> void:  # milliseconds, every other moment with it. Only the difference counts: on an invisible screen whole pictures are slow, and the card, which waits for them, runs slowly too
	var l: Node3D = main.life
	var id: RID = main.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(id, true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	main.dev.parts.act_partner("stands")
	await wait(1.0)
	var card := [[], []]
	var whole := [[], []]
	for turn in 8:
		l.health = 100.0 if turn % 2 == 0 else 15.0
		main.dev.parts.partner.life = l.health
		for i in 90:
			l.rest = 0.0
			main.dev.parts.partner.rest = 0.0
			var was := Time.get_ticks_usec()
			await main.get_tree().process_frame
			if i >= 50:
				card[turn % 2].append(RenderingServer.viewport_get_measured_render_time_gpu(id))
				whole[turn % 2].append((Time.get_ticks_usec() - was) / 1000.0)
	for a: Array in card + whole:
		a.sort()
	var mid := func(a: Array) -> float: return a[a.size() / 2]
	print(
		(
			"COST life: card %.2f ms without, %.2f ms badly hurt with a hurt partner; whole pictures %.2f and %.2f ms"
			% [mid.call(card[0]), mid.call(card[1]), mid.call(whole[0]), mid.call(whole[1])]
		)
	)
