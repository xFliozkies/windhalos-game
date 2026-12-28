extends RefCounted
# Keeps what is reached in Remembrance: the token that tells who comes back, the runs we have the say over, and what each player has reached.
# Written to a second file first and then renamed. A file that cannot be read is put aside and never overwritten.
# Two games may have the same file open: before writing each looks whether the other has written, and takes over what it finds there.
const State := preload("state.gd")
const Threads := preload("threads.gd")
const MOST := 4 << 20  # bytes. 64 runs and 1000 players need less than a tenth of it
var path: String
var token := ""
var state: State
var bookmark := -1  # where the Ancient Book was last open. -1: never. It is no part of the rules, and nobody else hears of it
var task := -1  # the thread that writes
var written := true
var failed := 0  # so many times in a row it could not be written
var known := ""  # hash of what lies in the file, as far as we know
var theirs: State  # what another game has written there
var their_token := ""
var locked := false  # a file nobody can read could not be put aside either: then nothing is saved


func _init(file: String) -> void:
	path = file
	if _open(path):
		return
	# the second file may still be whole: the game broke off between the two, or the first was damaged
	var second := _open(path + ".tmp")
	_put_aside()
	if second:
		if not locked and DirAccess.rename_absolute(path + ".tmp", path) != OK:  # at once, or the next writing would begin by emptying the only good one
			state.dirty = true
		return
	token = Crypto.new().generate_random_bytes(16).hex_encode()
	state = State.new()
	state.dirty = true


static func is_token(v: Variant) -> bool:
	return v is String and v.length() == 32 and v == v.to_lower() and v.is_valid_hex_number() and not v[0] in "+-"


func world() -> String:  # the name of our world among those who host one: everybody may know it, and nobody finds the token by it
	return token_for(token, "world")


static func token_for(token_: String, world_: String) -> String:  # who we are in that world, and only there
	return (token_ + " in " + world_).sha256_text().left(32)


static func _good(d: Variant) -> bool:
	return (
		d is Dictionary
		and (d.get("v") is float or d.get("v") is int)
		and d.v == int(d.v)
		and int(d.v) in [1, State.VERSION]
		and is_token(d.get("token"))
	)


func _open(file: String) -> bool:
	var f := FileAccess.open(file, FileAccess.READ)
	if f == null or f.get_length() > MOST:
		return false
	var text := f.get_as_text()
	f.close()
	var json := JSON.new()  # unlike parse_string() it is silent about a damaged file
	if json.parse(text) != OK or not _good(json.data):
		return false
	state = State.from_dict(json.data, int(json.data.v))
	var at: Variant = json.data.get("bookmark")
	bookmark = int(at) if (at is float or at is int) and at >= 0 and at < State.quest.book.pages.size() else -1
	token = json.data.token
	known = text.sha256_text()
	return state != null


func _put_aside() -> void:
	if not FileAccess.file_exists(path):
		return
	var to := "%s.damaged-%d" % [path, int(Time.get_unix_time_from_system())]
	while FileAccess.file_exists(to):
		to += "-2"
	locked = DirAccess.rename_absolute(path, to) != OK
	push_warning("%s could not be read. %s" % [path, "Nothing is saved." if locked else "It lies now beside it: " + to])


func look() -> void:  # each frame: has the thread done it?
	if task >= 0 and WorkerThreadPool.is_task_completed(task):
		finish()


func save_soon() -> void:  # in a thread: the disk takes up to 10 ms, longer than a frame. Whoever uses it calls finish() at the end
	if locked or task >= 0 and not WorkerThreadPool.is_task_completed(task):
		return
	finish()
	state.dirty = false
	task = WorkerThreadPool.add_task(_write.bind(_all()))


func finish() -> void:
	if task < 0:
		return
	Threads.finish(task)
	task = -1
	_written()


func save() -> bool:  # at once
	finish()
	if locked:
		return false
	for i in 3:  # once more for each game that has written meanwhile
		state.dirty = false
		_write(_all())
		var again := theirs != null
		_written()
		if not again:
			break
	return written


func _all() -> Dictionary:
	return {"v": State.VERSION, "token": token, "bookmark": bookmark}.merged(state.to_dict())


func _written() -> void:
	if written:
		failed = 0
		return
	state.dirty = true
	if theirs != null:  # not a failure: the next writing holds both
		state.join(theirs, their_token, token)
		theirs = null
		return
	failed = mini(failed + 1, 16)
	if failed == 1:
		push_warning("%s could not be saved." % path)


func _write(d: Dictionary) -> void:  # on a thread, or while none is at work
	written = false
	var there := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
	if there != "" and there.length() <= MOST and there.sha256_text() != known:  # a second game on the same file has written since: what it has reached must not be lost
		known = there.sha256_text()
		var json := JSON.new()
		if json.parse(there) == OK and _good(json.data):
			theirs = State.from_dict(json.data, int(json.data.v))
			their_token = json.data.token
			if theirs != null:
				return
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		return
	var text := JSON.stringify(d)
	var good := f.store_string(text)
	f.close()
	written = good and DirAccess.rename_absolute(path + ".tmp", path) == OK
	if written:
		known = text.sha256_text()
