extends Node
# Looks for a newer version and, only when the player asks, brings it. Nothing here draws anything.
# Order: every changed file goes into .update/ first and is checked. Only when all are there, they take their places.
# If the power goes off in between, finish() completes it at the next start. So the game is always either the old one or the new one.
signal changed

const REPO := "xFliozkies/windhalos-game"
const HAVE := "version.json"  # what is installed: the list that came with it
const STAGE := ".update"
const PLAN := ".update/apply.json"  # exists only when everything has arrived
const LINES := 5  # downloads at once
const TRIES := 4
const STALL := 30.0  # seconds without a byte: ask again

var home := ""  # the folder with Windhalos.exe, ends with /
var bases := {
	"git": "https://raw.githubusercontent.com/%s/" % REPO,
	"land": "https://github.com/%s/releases/download/land/" % REPO,
	"live": "https://github.com/%s/releases/download/live/" % REPO,
}
var state := "looking"  # looking, offline, current, ready, loading, placing, done, fault
var fault := ""
var have := {}
var latest := {}
var todo := {}  # sha256: what has to be downloaded
var total := 0
var got := 0
var speed := 0.0
var queue_ := []
var lines_ := []  # {node, item, seen, since}
var checking := 0
var ask: HTTPRequest
var last_got := 0
var last_time := 0.0
var run_ := 0  # goes up when a download is broken off: answers of an older one do not count


func begin(folder: String) -> void:
	home = folder if folder.ends_with("/") else folder + "/"
	if FileAccess.file_exists(home + PLAN):
		var plan := read(home + PLAN)
		if sound(plan):
			latest = plan
			await place()
			if state == "fault":
				return
	have = read(home + HAVE)
	sweep_old()
	look()


static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}


# The list comes from the internet: no name in it may lead out of the folder of the game
static func sound(list: Dictionary) -> bool:
	if int(list.get("format", 0)) != 1 or not list.get("files") is Dictionary or list.files.is_empty():
		return false
	if not hex(str(list.get("commit", "")), 40):
		return false
	for n: String in list.files:
		var f: Variant = list.files[n]
		if not f is Dictionary or not hex(str(f.get("sha256", "")), 64) or not f.get("from", "") in ["git", "land", "live"]:
			return false
		if n == "" or n.begins_with("/") or n.contains("\\") or n.contains(":") or n.begins_with(STAGE):
			return false
		for part in n.split("/"):
			if part in ["", ".", ".."]:
				return false
	return true


static func hex(t: String, long: int) -> bool:
	return t.length() == long and t.is_valid_hex_number() and not t.begins_with("-") and not t.begins_with("+")


func look() -> void:
	go("looking")
	if ask:
		ask.queue_free()
	ask = HTTPRequest.new()
	ask.timeout = 12.0
	ask.use_threads = true
	add_child(ask)
	ask.request_completed.connect(answered)
	if ask.request(bases.live + "latest.json") != OK:
		go("offline")


func answered(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	var list: Variant = JSON.parse_string(body.get_string_from_utf8()) if result == HTTPRequest.RESULT_SUCCESS and code == 200 else null
	if not list is Dictionary or not sound(list):
		return go("offline")
	latest = list
	compare()
	# a game packed from something newer than main is not offered the older one
	var newer: bool = int(latest.get("time", 0)) > int(have.get("time", 0))
	go("ready" if not todo.is_empty() and (newer or missing()) or newer and not gone().is_empty() else "current")


func compare() -> void:
	todo = {}
	total = 0
	var old: Dictionary = have.get("files", {})
	for n: String in latest.files:
		var f: Dictionary = latest.files[n]
		if old.has(n) and old[n].get("sha256") == f.sha256 and FileAccess.file_exists(home + n):
			continue
		if not todo.has(f.sha256):
			todo[f.sha256] = f
			total += int(f.packed)


func missing() -> bool:
	for n: String in have.get("files", {}):
		if not FileAccess.file_exists(home + n):
			return true
	return have.is_empty()


func gone() -> Array:  # what the new version no longer has. Only files that came with the game, never something a player put there
	return have.get("files", {}).keys().filter(func(n: String) -> bool: return not latest.files.has(n))


func news() -> Array:  # what one does not have yet; the newest first
	return latest.get("news", []).filter(func(n: Dictionary) -> bool: return int(n.time) > int(have.get("time", 0)))


func meets_others() -> bool:  # can one still play with those who have the newest version?
	return latest.is_empty() or int(latest.get("protocol", 0)) == int(have.get("protocol", 0))


# ---- the download
func update() -> void:
	if state not in ["ready", "fault"] or latest.is_empty():
		return
	compare()
	if DirAccess.make_dir_recursive_absolute(home + STAGE) != OK:
		return fail("This folder cannot be changed. Move the game to a place of your own, for example Documents.")
	if FileAccess.open(home + STAGE + "/.gdignore", FileAccess.WRITE) == null:
		return fail("This folder cannot be changed. Move the game to a place of your own, for example Documents.")
	var need := 0
	for s: String in todo:
		need += int(todo[s].size) + int(todo[s].packed)
	var free := DirAccess.open(home).get_space_left()
	if free > 0 and free < need + 200_000_000:
		return fail("There is not enough free space. The update needs %s." % size(need + 200_000_000))
	run_ += 1
	got = 0
	last_got = 0
	speed = 0.0
	last_time = Time.get_ticks_msec() / 1000.0
	queue_ = []
	for s: String in todo:
		if FileAccess.file_exists(staged(s)):  # already here from the last time, checked before it got this name
			got += int(todo[s].packed)
		else:
			queue_.append({"sha": s, "file": todo[s], "tries": 0})
	queue_.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.file.packed) > int(b.file.packed))
	go("loading")
	for i in LINES:
		var r := HTTPRequest.new()
		r.use_threads = true
		r.accept_gzip = false
		r.download_chunk_size = 1 << 19
		add_child(r)
		var line := {"node": r, "item": {}, "seen": 0, "since": 0.0}
		r.request_completed.connect(arrived.bind(line, run_))
		lines_.append(line)
	feed()


func staged(s: String) -> String:
	return home + STAGE + "/" + s


func address(f: Dictionary) -> String:
	var name_ := "/".join(Array(str(f.name).split("/")).map(func(p: String) -> String: return p.uri_encode()))
	return bases[f.from] + (latest.commit + "/" if f.from == "git" else "") + name_


func feed() -> void:
	for l: Dictionary in lines_:
		if l.item.is_empty() and not queue_.is_empty():
			l.item = queue_.pop_front()
			l.seen = 0
			l.since = Time.get_ticks_msec() / 1000.0
			l.node.download_file = staged(l.item.sha) + ".part"
			if l.node.request(address(l.item.file)) != OK:
				again(l)
	if queue_.is_empty() and checking == 0 and lines_.all(func(l: Dictionary) -> bool: return l.item.is_empty()):
		complete()


func arrived(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray, l: Dictionary, run: int) -> void:
	if run != run_ or l.item.is_empty():
		return
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return again(l)
	var item: Dictionary = l.item
	l.item = {}
	l.node.download_file = ""  # lets go of the file: Windows does not rename an open one
	checking += 1
	got += int(item.file.packed)
	WorkerThreadPool.add_task(
		func() -> void:
			var good := unpack(staged(item.sha), item.file)
			checked.call_deferred(item, good, run)
	)
	feed()


# in a thread: unpacks what came packed and compares it with the list
static func unpack(path: String, file: Dictionary) -> bool:
	var part := path + ".part"
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	var from := FileAccess.open(part, FileAccess.READ)
	if from == null:
		return false
	var packed: bool = file.get("gz", false)
	var to: FileAccess = null
	var gz := StreamPeerGZIP.new()
	if packed:
		to = FileAccess.open(path + ".plain", FileAccess.WRITE)
		if to == null or gz.start_decompression(false, 1 << 20) != OK:
			return false
	while from.get_position() < from.get_length():
		var block := from.get_buffer(1 << 18)
		if not packed:
			h.update(block)
			continue
		var at := 0
		while at < block.size():
			var put := gz.put_partial_data(block.slice(at))
			if put[0] != OK:
				return false
			at += put[1]
			var plain := gz.get_partial_data(1 << 20)
			while plain[0] == OK and plain[1].size() > 0:
				h.update(plain[1])
				if not to.store_buffer(plain[1]):
					return false
				plain = gz.get_partial_data(1 << 20)
			if plain[0] != OK or put[1] == 0:
				break
	from.close()
	if to:
		to.close()
		DirAccess.remove_absolute(part)
	var made := path + ".plain" if packed else part
	if h.finish().hex_encode() != file.sha256:
		DirAccess.remove_absolute(made)
		return false
	return DirAccess.rename_absolute(made, path) == OK


func checked(item: Dictionary, good: bool, run: int) -> void:
	checking -= 1
	if run != run_:
		return
	if not good:
		got -= int(item.file.packed)
		item.tries += 1
		if item.tries >= TRIES:
			return fail("Part of the update did not arrive whole. Your game is unchanged.")
		queue_.append(item)
	feed()


func again(l: Dictionary) -> void:
	var item: Dictionary = l.item
	l.item = {}
	item.tries += 1
	if item.tries >= TRIES:
		return fail("The connection was lost. Your game is unchanged, and what has arrived is kept.")
	var run := run_
	await get_tree().create_timer(1.5 * item.tries).timeout
	if run == run_ and state == "loading":
		queue_.push_front(item)
		feed()


func _process(_dt: float) -> void:
	if state != "loading":
		return
	var now := Time.get_ticks_msec() / 1000.0
	for l: Dictionary in lines_:
		if l.item.is_empty():
			continue
		var here: int = l.node.get_downloaded_bytes()
		if here != l.seen:
			l.seen = here
			l.since = now
		elif now - l.since > STALL:
			l.node.cancel_request()
			again(l)
			if state != "loading":
				return
	if now - last_time > 0.5:
		var rate := maxf(0.0, (arrived_bytes() - last_got) / (now - last_time))
		speed = rate if speed == 0.0 else lerpf(speed, rate, 0.25)
		last_got = arrived_bytes()
		last_time = now


func arrived_bytes() -> int:
	var n := got
	for l: Dictionary in lines_:
		if not l.item.is_empty():
			n += int(l.seen)
	return n


func part() -> float:
	return clampf(float(arrived_bytes()) / maxf(total, 1), 0.0, 1.0)


func clear_lines() -> void:
	run_ += 1
	for l: Dictionary in lines_:
		l.node.cancel_request()
		l.node.queue_free()
	lines_ = []
	queue_ = []


func stop() -> void:  # the player broke off. What has arrived whole stays for the next time
	if state == "loading":
		clear_lines()
		go("ready")


func fail(why: String) -> void:
	clear_lines()
	fault = why
	go("fault")


# ---- taking their places
func complete() -> void:
	clear_lines()
	if not write(home + PLAN, latest):
		return fail("The update could not be saved. Your game is unchanged.")
	await place()
	if state != "fault":
		go("done")


static func write(path: String, d: Dictionary) -> bool:
	var f := FileAccess.open(path + ".new", FileAccess.WRITE)
	if f == null or not f.store_string(JSON.stringify(d)):
		return false
	f.close()
	return DirAccess.rename_absolute(path + ".new", path) == OK


func place() -> void:
	have = read(home + HAVE)
	go("placing")
	var t := Thread.new()
	t.start(put_all.bind(home, latest, have))
	while t.is_alive():
		await get_tree().process_frame
	var stuck: String = t.wait_to_finish()
	if stuck != "":
		return fail("“%s” is in use. Close the game, then open this again: the update is finished then." % stuck)
	have = latest


# in a thread. "" or the name of the file that does not let itself be replaced. Can be done again at any point
static func put_all(home_: String, list: Dictionary, old: Dictionary) -> String:
	var uses := {}
	for n: String in list.files:
		uses[list.files[n].sha256] = uses.get(list.files[n].sha256, 0) + 1
	for n: String in list.files:
		var from: String = home_ + STAGE + "/" + list.files[n].sha256
		if not FileAccess.file_exists(from):
			continue  # unchanged, or already in its place
		var to := home_ + n
		DirAccess.make_dir_recursive_absolute(to.get_base_dir())
		if n.ends_with(".exe") and FileAccess.file_exists(to):  # the program that runs right now: Windows lets it be renamed, not replaced
			DirAccess.remove_absolute(to + ".old")
			if DirAccess.rename_absolute(to, to + ".old") != OK:
				return n
		var e := DirAccess.copy_absolute(from, to) if uses[list.files[n].sha256] > 1 else DirAccess.rename_absolute(from, to)
		if e != OK:
			if n.ends_with(".exe") and not FileAccess.file_exists(to):
				DirAccess.rename_absolute(to + ".old", to)
			return n
	for n: String in old.get("files", {}):
		if not list.files.has(n) and FileAccess.file_exists(home_ + n):
			if DirAccess.remove_absolute(home_ + n) != OK:
				return n
	if not write(home_ + HAVE, list):
		return HAVE
	DirAccess.remove_absolute(home_ + PLAN)
	for f in DirAccess.get_files_at(home_ + STAGE):
		DirAccess.remove_absolute(home_ + STAGE + "/" + f)
	DirAccess.remove_absolute(home_ + STAGE + "/.gdignore")
	DirAccess.remove_absolute(home_ + STAGE)
	return ""


func sweep_old() -> void:  # the program of the last version, which ran while it was replaced
	for f in DirAccess.get_files_at(home):
		if f.ends_with(".exe.old"):
			DirAccess.remove_absolute(home + f)


func go(s: String) -> void:
	state = s
	changed.emit()


static func size(b: float) -> String:
	if b >= 1e9:
		return "%.1f GB" % (b / 1e9)
	return "%d MB" % roundi(b / 1e6) if b >= 1e7 else "%.1f MB" % maxf(b / 1e6, 0.1)
