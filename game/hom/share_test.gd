extends "test.gd"
# Two copies of the game play together, and whatever one of them does to things, stones, grass, branches and the tree must be the same in the other (share.gd).
# --part stored,torn,made,felled
# uv run play.py --hom DIR --as host   and, at the same time,   uv run play.py --hom DIR --as guest   Both use the same DIR: there they wait for each other, step by step
var host := true
var step := 0
var port := 24899


func run(m: Node3D) -> void:
	main = m
	dir = main.args.hom
	host = main.args.as == "host"
	port = int(main.args.get("port", "24899"))
	var shield := Shield.new()
	shield.test = self
	main.get_tree().root.add_child(shield)
	main.menu.who.text = "Mara" if host else "Ilo"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if host:
		main.play(1)
		await wait(2.0)
		await before()
		main.net.host(false, port)
		mark("open")
		while main.net.players.size() < 2:
			await wait(0.1)
	else:
		if not await other("open", 60.0):
			main.get_tree().quit()
			return
		main.net.join("127.0.0.1", port)
		while main.net.state == "joining":
			await wait(0.1)
	ok("together: %s" % main.net.state, main.net.together())
	await wait(3.0)
	await same("the newcomer sees the world as it is")
	var part: String = main.args.get("part", "stored,torn,made,felled")
	if "stored" in part:
		await stored()
		await pushed()
		await at_once()
	if "torn" in part:
		await torn()
		await stones()
	if "made" in part:
		await made()
	if "felled" in part:
		await felled()
	await leaves_()
	print("HOM kept out %d real keys and movements of the mouse" % strangers)
	main.get_tree().quit()


func mark(n: String, what := "") -> void:
	var f := FileAccess.open("%s/%s-%s.part" % [dir, "host" if host else "guest", n], FileAccess.WRITE)
	f.store_string(what)
	f.close()
	DirAccess.rename_absolute(f.get_path(), f.get_path().replace(".part", ".txt"))


func other(n: String, most := 25.0) -> bool:  # until the other copy is there too
	var file := "%s/%s-%s.txt" % [dir, "guest" if host else "host", n]
	while not FileAccess.file_exists(file) and most > 0.0:
		await wait(0.05)
		most -= 0.05
	if most <= 0.0:
		ok("the other one comes to %s" % n, false)
	return most > 0.0


func both() -> void:
	step += 1
	mark("step%d" % step)
	await other("step%d" % step)


func by(me: bool) -> bool:  # is it the turn of this copy?
	return host == me


func world() -> Dictionary:
	var out := {
		"things": {}, "finds": [], "pull": [], "pick": [], "cut": main.craft.cut.done.size(), "stump": main.craft.cut.stump[0].mesh != null
	}
	for n: int in main.hom.share.things:
		var g: Node3D = main.hom.share.things[n]
		if is_instance_valid(g):
			var c: Vector3 = g.center()
			out.things[str(n)] = [g.kind, c.x, c.y, c.z, not g.sleeping and not g.freeze]
	for i: int in main.craft.finds.spots.size():
		if main.craft.finds.spots[i].gone >= 0.0:
			out.finds.append(i)
	for what: String in ["pull", "pick"]:
		var spots: Array = main.craft.pull.limbs if what == "pull" else main.craft.pick.tufts
		for i: int in spots.size():
			if spots[i].gone >= 0.0:
				out[what].append(i)
	return out


func at_rest() -> void:  # until nothing rolls any more: a log on a slope takes its time
	var most := 12.0
	while most > 0.0:
		var some: Array = main.hom.goods.loose.filter(func(g: RigidBody3D) -> bool: return not g.sleeping and not g.freeze)
		if some.is_empty():
			return
		await wait(0.2)
		most -= 0.2


func same(what: String) -> void:  # both write down what they see
	await at_rest()
	await both()
	await wait(1.2)
	step += 1
	var here := world()
	mark("see%d" % step, JSON.stringify(here))
	if not await other("see%d" % step):
		return
	var there: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("%s/%s-see%d.txt" % [dir, "guest" if host else "host", step]))
	here = JSON.parse_string(JSON.stringify(here))
	var worst := 0.0
	var wrong := []
	var which := ""
	for n: String in here.things:
		if not there.things.has(n) or there.things[n][0] != here.things[n][0]:
			wrong.append([n, here.things[n]])
			continue
		var a: Array = here.things[n]
		var b: Array = there.things[n]
		var off := Vector3(a[1], a[2], a[3]).distance_to(Vector3(b[1], b[2], b[3]))
		if (a[4] or b[4]) and off < 0.4:  # it still rolls: the other one sees it a blink later
			continue
		if off > worst:
			worst = off
			which = "%s here %s there %s, owner %d" % [a[0], a.slice(1, 4), b.slice(1, 4), main.hom.share.things[int(n)].owner_]
	for k: String in ["finds", "pull", "pick", "cut", "stump"]:
		if here[k] != there[k]:
			wrong.append([k, here[k], there[k]])
	ok(
		"%s: %d things, the largest difference %.3f m (%s), wrong %s" % [what, here.things.size(), worst, which, wrong.slice(0, 4)],
		wrong.is_empty() and here.things.size() == there.things.size() and worst < 0.02
	)


func before() -> void:  # alone: a stone was taken, one limb was cut
	put(-3.0, 4.5, 60.0, -4)
	main.hom.inside = {"stone_axe": 1}
	await wait(0.3)
	var s: RefCounted = main.craft.finds.spots.filter(func(q: RefCounted) -> bool: return q.out)[0]
	main.hom.goods.drop(s.good)
	await wait(0.5)
	var c: Node3D = main.craft.cut
	for i in 9:
		c.strike(c.wood.middle[1366], 1)
		await wait(0.25)
	ok("alone a limb is cut: %s" % woods(), c.gone >= 0.0)
	await wait(3.0)


func eyes(at: Vector3, far: float, side: float) -> void:  # stands there and looks at it
	put(at.x + sin(side) * far, at.z + cos(side) * far, 0.0)
	await wait(0.2)
	look(at)
	await wait(0.2)


func stored() -> void:  # the guest stores the stool and lays it down again, the host looks on
	var c: Vector3 = thing("stool_a").center()
	await eyes(c, 1.9 if not host else 3.4, PI if not host else PI * 0.6)
	await both()
	if by(false):
		ok("the guest looks at the stool", main.hom.target != null and main.hom.target.kind == "stool_a")
		tap()
	else:
		await wait(0.55)
		ok("the host sees a tear open", main.hom.acts.size() == 1 and not main.hom.acts[0].mine)
		await shot("sees-store")
	await wait(2.5)
	ok("nobody sees the stool any more", thing("stool_a") == null)
	if by(false):
		ok("the guest has it", main.hom.inside.get("stool_a", 0) == 1)
	else:
		ok("the host does not", main.hom.inside.get("stool_a", 0) == 0)
	await same("after storing")
	if by(false):
		await out_of_void("stool_a")
	else:
		var most := 6.0
		while main.hom.acts.is_empty() and most > 0.0:
			await wait(0.05)
			most -= 0.05
		await wait(0.45)
		await shot("sees-out")
	await wait(2.0)
	await both()
	await wait(0.5)
	ok("both see the stool again", thing("stool_a") != null)
	await same("after laying down")


func pushed() -> void:  # the host runs into what the guest has laid down
	var g: Node3D = thing("stool_a")
	var c: Vector3 = g.center()
	ok("it belongs to the guest", (g.owner_ == main.net.me) == (not host))
	if by(true):
		await eyes(c, 1.6, 0.4)
	else:
		await eyes(c, 3.4, 1.9)
	await both()
	if by(true):
		press(KEY_W, true)
		await wait(1.6)
		press(KEY_W, false)
	else:
		await wait(1.6)
		await shot("sees-push")
	await wait(1.5)
	ok(
		"the stool has moved %.2f m, and belongs to the host" % g.center().distance_to(c),
		g.center().distance_to(c) > 0.03 and (g.owner_ == main.net.me) == host
	)
	await same("after pushing")
	g = thing("jug_a")
	if by(true):
		main.hom.share.mine(g)
		main.hom.goods.stir(g)
		g.apply_impulse(Vector3(1.0, 2.5, 0.6) * g.mass)
	await wait(4.0)
	await same("after a throw")
	if by(true):
		var log_: Node3D = thing("firewood")
		main.hom.share.mine(log_)
		var lay: Vector3 = log_.center()
		put(lay.x + 9.0, lay.z, 0.0)
		await wait(0.5)
		put(lay.x + 0.1, lay.z, 0.0)
		await wait(1.0)
		ok("a jump onto a thing does not fling it away: %.2f m" % lay.distance_to(log_.center()), lay.distance_to(log_.center()) < 1.5)
		put(lay.x + 4.0, lay.z, 0.0)
	else:
		await wait(1.6)


func at_once() -> void:  # both want the same thing in the same moment
	var g: Node3D = thing("basket_a")
	await eyes(g.center(), 1.7, 0.6 if host else 3.4)
	await both()
	var was: int = main.hom.inside.get("basket_a", 0)
	ok("both look at the basket", main.hom.target == g)
	main.hom.store()
	await wait(3.0)
	var got: int = main.hom.inside.get("basket_a", 0) - was
	mark("got", str(got))
	await other("got")
	var theirs := int(FileAccess.get_file_as_string("%s/%s-got.txt" % [dir, "guest" if host else "host"]))
	ok("only one of them has the basket: %d and %d" % [got, theirs], got + theirs == 1)
	await same("after both wanted it")


func torn() -> void:  # the guest breaks the branch off, the host sees it, then the host tears out grass
	var l: RefCounted = main.craft.pull.limbs[0]
	var middle: Vector3 = l.foot * Vector3(0, 0.3, 0)
	var back: Vector3 = ((l.eyes.origin - middle) * Vector3(1, 0, 1)).normalized()
	var cut: bool = l.cut
	if by(false):
		put(middle.x + back.x * 1.3, middle.z + back.z * 1.3, 0.0)
	else:
		var side := back.rotated(Vector3.UP, 1.1)
		put(middle.x + side.x * 3.2, middle.z + side.z * 3.2, 0.0)
	await wait(0.4)
	look(middle)
	await wait(0.4)
	await both()
	if not cut:
		if by(false):
			ok("the guest looks at the branch", main.craft.offer.get("spot") == l)
			click(MOUSE_BUTTON_LEFT, true)
			await wait(0.3)
			while l.gone < 0.0 and main.craft.on():
				await main.get_tree().process_frame
			await wait(1.6)
			click(MOUSE_BUTTON_LEFT, false)
		else:
			await wait(1.9)
			await shot("sees-pull")
			await wait(1.4)
			await shot("sees-snap")
		await wait(2.5)
		ok("it is off for both", l.gone >= 0.0 and not l.bough.visible)
	await same("after the branch")
	var t: RefCounted = main.craft.pick.tufts[0]
	await eyes(t.foot * Vector3(0, 0.55, 0), 1.6 if host else 3.2, 0.5 if host else 1.8)
	await wait(0.4)
	await both()
	if by(true):
		ok("the host looks at the grass", main.craft.offer.get("spot") is RefCounted)
		click(MOUSE_BUTTON_LEFT, true)
		await wait(2.6)
		click(MOUSE_BUTTON_LEFT, false)
	else:
		await wait(1.2)
		await shot("sees-pick")
		await wait(1.4)
	await wait(2.5)
	await same("after the grass")


func stones() -> void:  # the guest takes a stone from the path
	var near: Array = main.craft.finds.spots.filter(func(q: RefCounted) -> bool: return q.gone < 0.0)
	near.sort_custom(func(a: RefCounted, b: RefCounted) -> bool: return a.at.length_squared() < b.at.length_squared())
	var s: RefCounted = near[0]
	await eyes(s.at, 1.6 if not host else 3.0, 0.3 if not host else 2.0)
	await wait(0.6)
	await both()
	if by(false):
		ok("the guest looks at the stone", main.hom.target != null and main.hom.target == s.good)
		tap()
	await wait(2.5)
	ok("it is gone for both", s.gone >= 0.0 and s.good == null)
	await same("after the stone")


func made() -> void:  # the guest makes a cord, the host looks on
	if by(false):
		main.hom.inside = {}
	var at := Vector3(-7.0, 0, 3.0)
	at.y = main.ground_at(at.x, at.z)
	if by(false):
		put(at.x, at.z + 1.2, 0.0, -50)
		await wait(0.5)
		for i in 3:
			main.hom.goods.put("long_grass", Transform3D(Basis(Vector3.UP, i * 0.4), at + Vector3(i * 0.15 - 0.15, 0.10, 0)))
	else:
		put(at.x + 2.6, at.z - 0.4, 0.0)
		await wait(0.5)
		look(at)
	await wait(2.5)
	await same("three handfuls lie there")
	if by(false):
		look(thing("long_grass").center())
		await wait(0.5)
		ok("they can become a cord: %s" % [main.craft.offer.get("name")], main.craft.offer.get("name") == "cord_coil")
		press(KEY_E, true)
		press(KEY_E, false)
		await wait(0.3)
		click(MOUSE_BUTTON_LEFT, true)
		while main.craft.now != "":
			await wait(0.1)
		click(MOUSE_BUTTON_LEFT, false)
	else:
		await wait(4.0)
		var some: Array = main.hom.goods.loose.filter(func(g: Node3D) -> bool: return g.kind == "long_grass")
		ok(
			"the host sees the grass under their hands and cannot take it",
			some.size() >= 3 and some.filter(func(g: Node3D) -> bool: return g.taken).size() == 3
		)
		var f: Dictionary = main.friends.all.values()[0]
		ok(
			"the guest is seen kneeling at it: %.2f, %s" % [f.figure.arms.kneel, f.get("seen").now if f.has("seen") else "nothing"],
			f.figure.arms.kneel > 0.9 and f.has("seen") and f.seen.now == "cord_coil" and f.seen.have.size() == 3
		)
		await shot("sees-work")
	await both()
	await wait(1.0)
	if by(true):
		await wait(1.0)
		var f: Dictionary = main.friends.all.values()[0]
		ok("and gets up again", f.figure.arms.kneel == 0.0 and f.seen.now == "")
	ok("the grass has become a cord", main.hom.goods.loose.filter(func(g: Node3D) -> bool: return g.kind == "cord_coil").size() >= 1)
	await same("after making it")


func felled() -> void:  # both strike the trunk in turn, the guest has the last blow
	var c: Node3D = main.craft.cut
	var foot: Vector3 = main.things.tree.position
	main.hom.inside = {"stone_axe": 1}
	var a := 0.9 if not host else 2.6
	put(foot.x + sin(a) * 1.75, foot.z + cos(a) * 1.75, rad_to_deg(a), 0)
	await out_of_void("stone_axe")
	if host:  # the host stands farther off after its blows
		look(foot + Vector3.UP * 1.2)
	else:
		look(foot + Vector3.UP * 1.2)
	await wait(0.6)
	var was: int = c.done.size()
	var logs: int = woods().get("oak_log", 0)
	await both()
	if by(true):
		for i in 4:
			await swings("share", [])
	else:
		await wait(1.0)
		await shot("sees-axe")
	await both()
	if by(true):
		put(foot.x + sin(1.7) * 6.5, foot.z + cos(1.7) * 6.5, 0.0)
		await wait(0.3)
		look(foot + Vector3.UP * 1.0)
		ok("four blows of the host count", c.blows == 4)
	await both()
	ok("both see how far it is: %s" % c.left, c.left.get("blows", 0) == 4 and c.left.get("need", 0) == 10 and c.left.get("whole", false))
	if by(false):
		var many := 0
		while c.done.size() == was and many < 12:
			await swings("share", [])
			many += 1
		await wait(0.3)
		ok("the last six are struck by the guest: %d" % many, many in [6, 7])
	else:
		while c.done.size() == was and strangers < 1 << 30:
			await main.get_tree().process_frame
		await shot("sees-crash")
	await wait(6.0)
	await shot("sees-stump")
	ok("the stump stands here too: %s" % woods(), c.stump[1].mesh != null and woods().get("oak_log", 0) == logs + 8)
	await same("after the tree")
	await witness("share-stump", foot + Vector3(3.2, 2.4, 3.2), foot + Vector3.UP * 0.4, 60.0)


func leaves_() -> void:  # the guest goes: what was theirs belongs to the host
	await both()
	if by(false):
		main.net.stop()
		await wait(0.5)
		return
	await wait(2.0)
	ok(
		"alone again, everything belongs to the host",
		main.net.players.size() == 1 and main.hom.goods.loose.all(func(g: Node3D) -> bool: return g.owner_ == 1)
	)
