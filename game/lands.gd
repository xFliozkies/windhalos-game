extends RefCounted
# The graphics card holds only the lands one can see. The four spaces never see each other (main.gd), so the ground and the great rock of the others are given back
# when the game is ready, and are read again from the disk, in the background, before anybody comes to the crack or to an arch. Half a second each on a good computer.
# Whoever is suddenly there (a command) waits for it. What is small or lies in several lands stays.
const PER_FRAME := 40  # pieces that are put on or taken off in one frame


class Land:
	var files: Array[String] = []
	var nodes: Array = []  # for each file its pieces, in the order of the file
	var step := HERE  # what the card holds
	var at := 0  # how many pieces are done
	var read_: Array = []  # what has been read


enum { HERE, GOING, AWAY, READING, COMING }
var main: Node3D
var lands: Array[Land] = []  # by the number of their space: highland, island, desert
var on := false
var waited := 0  # how often the game stood still for a land (dev/ground.gd)


func _init(m: Node3D) -> void:
	main = m
	for i in 3:
		lands.append(Land.new())
		if not at_start(i):
			lands[i].step = AWAY


# The game begins in the highland; the others are not even read while it loads. A chip that shares 4 GB with the processor would be full before the player takes a step, and
# then the engine draws nothing of what it makes later: no letters, no opened door (players, 2026-12-28). Whoever begins elsewhere waits a moment in begin()
func at_start(i: int) -> bool:
	var all := OS.get_cmdline_user_args()
	return i == 0 or "--pics" in all or "--measure" in all or "--all-lands" in all


func add(space: int, file: String, pieces: Array) -> void:
	lands[space].files.append(file)
	lands[space].nodes.append(pieces)


func begin() -> void:  # from here on nothing lies on the card for nothing
	on = "--all-lands" not in OS.get_cmdline_user_args()  # --all-lands 1: to compare
	if main.walker:
		now(mini(main.space_at(main.walker.position), 2))
		waited = 0


func needed(i: int, p: Vector3) -> bool:
	var here: int = mini(main.space_at(p), 2)  # the rooms under the sand belong to the desert
	if i == here:
		return true
	var more := 1.0 if lands[i].step in [AWAY, GOING] else 1.4  # nobody walks to and fro over a line
	var crack := Vector3(main.crack_at(main.red.fog[1]), 0, main.red.fog[1])
	if i == 1 and here == 0:
		return flat(p, crack + main.OUT - main.IN) < 260.0 * more
	if i == 0 and here == 1:
		return flat(p, crack) < 260.0 * more
	if i == 2 and here == 0:
		return flat(p, Vector3(main.gates[0].x, 0, main.gates[0].z)) < (90.0 if more == 1.0 else 104.0)  # the start is 111 m away
	if i == 0 and here == 2 and p.z < main.VAULT_LINE:
		return flat(p, Vector3(main.gates[1].x, 0, main.gates[1].z)) < 140.0 * more
	return false


static func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func tick() -> void:  # every frame
	if not on or main.walker == null:
		return
	if main.space_at(main.walker.position) >= main.ARENA:  # an arena of the skill Dominion (skills/arena.gd): soon they are back where they stood, so that land stays
		return
	for i in 3:
		var l := lands[i]
		if needed(i, main.walker.position):
			if l.step in [AWAY, GOING]:
				fetch(l)
			elif (
				l.step == READING
				and l.files.all(
					func(f: String) -> bool: return ResourceLoader.load_threaded_get_status(f) != ResourceLoader.THREAD_LOAD_IN_PROGRESS
				)
			):
				take(l)
			elif l.step == COMING:
				put(l, PER_FRAME)
		elif l.step == HERE:
			l.step = GOING
			l.at = 0
		elif l.step == GOING:
			off(l)
		elif (
			l.step == READING
			and l.files.all(
				func(f: String) -> bool: return ResourceLoader.load_threaded_get_status(f) != ResourceLoader.THREAD_LOAD_IN_PROGRESS
			)
		):
			take(l)  # what has been asked for must be fetched, also when nobody wants it any more
		elif l.step == COMING:
			put(l, PER_FRAME)


func off(l: Land) -> void:
	var all := all_of(l)
	for n in range(l.at, mini(l.at + PER_FRAME, all.size())):
		all[n].mesh = null
	l.at += PER_FRAME
	if l.at >= all.size():
		l.step = AWAY


func all_of(l: Land) -> Array:
	var out := []
	for q: Array in l.nodes:
		out.append_array(q)
	return out


func fetch(l: Land) -> void:
	for f in l.files:
		ResourceLoader.load_threaded_request(f, "", false, ResourceLoader.CACHE_MODE_IGNORE)
	l.step = READING


func take(l: Land) -> void:  # waits, if it is not there yet
	l.read_ = []
	for f in l.files:
		l.read_.append_array(ResourceLoader.load_threaded_get(f).get_meta("pieces"))
	l.step = COMING
	l.at = 0


func put(l: Land, many: int) -> void:
	var all := all_of(l)
	for n in range(l.at, mini(l.at + many, all.size())):
		all[n].mesh = l.read_[n]
	l.at += many
	if l.at >= all.size():
		l.read_ = []
		l.step = HERE


func now(space: int) -> void:  # somebody is there
	if space > 2 or not on:
		return
	var l := lands[space]
	if l.step == HERE:
		return
	waited += 1
	if l.step in [AWAY, GOING]:
		fetch(l)
	if l.step == READING:
		take(l)
	put(l, 1 << 20)
