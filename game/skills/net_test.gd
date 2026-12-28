extends "play_test.gd"
# Two copies of the game on one computer: --skills DIR --as host and --skills DIR --as guest. Leviathan, blows in both directions, somebody who leaves in the middle of Dominion, and comes back in the middle of the other one's.
# Both print where the circles were (SKILLS circle ...): these lines must be the same.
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
	main.get_tree().create_timer(150.0).timeout.connect(main.get_tree().quit)
	s.judge.told.connect(func(v: Array, _to: int) -> void: _hears(v))
	main.net.skill_told.connect(func(v: Array) -> void: _hears(v))
	main.get_tree().process_frame.connect(_counts)
	main.menu.who.text = "Mara" if host else "Ilo"
	main.menu.show_home()
	if host:
		await as_host()
	else:
		await as_guest()
	print("SKILLS %s: %d checks, %d faults" % [main.args.as, count, faults])
	main.get_tree().quit()


func _hears(v: Array) -> void:
	if v[0] == Judge.BEAT and v[1] == 1 and s.show_.live.has(Vector2i(1, v[2])) and s.show_.live[Vector2i(1, v[2])].id == 14:
		circles += 1
		print("SKILLS circle %s %d %.2f %.2f %.2f" % [v[3], v[4], v[6].x, v[6].y, v[6].z])
	if v[0] == Judge.END and v[1] == 1:
		ends_ += 1
	if v[0] == Judge.NO:
		refused = v[2]


func _counts() -> void:  # how much health this one has lost. It does not die here
	if main.life.health < last:
		lost += last - main.life.health
	if main.life.health < 60.0:
		main.life.forget()
	last = main.life.health


func until_(what: Callable, most: float) -> bool:
	var t := 0.0
	while not what.call() and t < most:
		await main.get_tree().process_frame
		t += main.get_process_delta_time()
	return what.call()


func at_other(id: int) -> void:
	look(main.friends.head(id) - Vector3.UP * 0.6)
	await frames(2)


func as_host() -> void:
	main.net.my_name = "Mara"
	main.net.host(false)  # no invite code: the online service is not asked
	main.play()
	main.ritual.holds = 1
	main.life.safe = false
	ok("the guest comes", await until_(func() -> bool: return main.net.players.size() == 2, 60.0))
	stand()
	await fresh([4, 5, 7, 12, 14])
	main.life.safe = false
	await wait(3.0)
	await at_other(2)
	ok(
		"the guest holds the shard of memory, and one sees it",
		await until_(func() -> bool: return s.judge.of(2).holds and s.show_.gems.has(2), 5.0)
	)
	await use(14)
	ok("Leviathan begins", await until_(func() -> bool: return circles > 0, 4.0))
	await wait(1.7)
	await shot("host-1-leviathan")
	ok("and ends", await until_(func() -> bool: return ends_ > 0, 20.0))
	ok("five strikes: %d" % circles, circles == 5)
	ok("one stack at most for it: %d" % s.stacks, s.stacks == 1)
	lost = 0.0
	ok("the ritual of the guest is seen", await until_(func() -> bool: return s.show_.rites.has(2), 8.0))
	await shot("host-3-ritual")
	ok("the guest strikes this one: %.0f" % lost, await until_(func() -> bool: return lost > 0.0, 8.0))
	ok("the guest becomes sand", await until_(func() -> bool: return s.show_.forms.has(2) and s.show_.forms[2].sand > 0.6, 10.0))
	await at_other(2)
	await shot("host-2-dominion")
	ok("the guest leaves in it", await until_(func() -> bool: return main.net.players.size() == 1, 8.0))
	await wait(0.3)
	ok(
		"nothing of them is left",
		not s.show_.forms.has(2) and not s.judge.casters.has(2) and s.show_.live.keys().all(func(k: Vector2i) -> bool: return k.x != 2)
	)
	await fresh([4, 5, 7, 12, 16])
	await use(16)
	await wait(1.6)
	ok("the guest comes back", await until_(func() -> bool: return main.net.players.size() == 2, 9.0))
	await use(7)
	await wait(7.0)
	ok("this one is still here", main.net.state == "hosting" or main.net.players.size() >= 1)


func as_guest() -> void:
	await wait(3.0)
	main.menu.go_to("127.0.0.1")
	ok("inside", await until_(func() -> bool: return main.net.state == "visiting", 50.0))
	main.ritual.holds = 1
	await fresh([4, 5, 12, 7, 16])
	main.life.safe = false
	put(0.0, -6.0, 180.0)
	var lies: float = s.judge.casters.size()
	ok("the circles come", await until_(func() -> bool: return circles > 0, 15.0))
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
	await use(12)
	await wait(0.6)
	ok("the lance has struck, a stack: %d" % s.stacks, s.stacks == 1 and s.left(12) > 0.0)
	await use(16)
	ok("sand", await until_(func() -> bool: return s.show_.forms.has(main.net.me), 4.0))
	await wait(2.0)
	main.net.stop()
	await wait(0.5)
	ok("the own body is as before", s.show_.forms.is_empty() and s.show_.live.is_empty())
	main.menu.show_home()
	await wait(3.8)  # the host needs its ritual
	main.menu.go_to("127.0.0.1")
	ok("inside again", await until_(func() -> bool: return main.net.state == "visiting", 12.0))
	ok(
		"the host is sand, also for one who comes late",
		await until_(func() -> bool: return s.show_.forms.has(1) and s.show_.forms[1].sand > 0.9, 5.0)
	)
	put(0.0, -6.0, 180.0)
	await wait(1.0)
	await at_other(1)
	await shot("guest-2-late")
	ok("until it is over", await until_(func() -> bool: return not s.show_.forms.has(1), 14.0) or main.net.state != "visiting")
