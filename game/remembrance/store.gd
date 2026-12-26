extends RefCounted
# Keeps what is reached in Remembrance: the token that tells who comes back, the runs we have the say over, and what each player has reached.
# Written to a second file first and then renamed. A file that cannot be read is put aside and never overwritten.
const State := preload("state.gd")
const Threads := preload("threads.gd")
var path: String
var token := ""
var state: State
var task := -1  # the thread that writes
var written := true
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


func _open(file: String) -> bool:
	if not FileAccess.file_exists(file):
		return false
	var json := JSON.new()  # unlike parse_string() it is silent about a damaged file
	if json.parse(FileAccess.get_file_as_string(file)) != OK:
		return false
	var d: Variant = json.data
	if not d is Dictionary or not (d.get("v") is float or d.get("v") is int) or int(d.v) != State.VERSION or not is_token(d.get("token")):
		return false
	state = State.from_dict(d)
	token = d.token
	return state != null


func _put_aside() -> void:
	if not FileAccess.file_exists(path):
		return
	var to := "%s.damaged-%d" % [path, int(Time.get_unix_time_from_system())]
	while FileAccess.file_exists(to):
		to += "-2"
	locked = DirAccess.rename_absolute(path, to) != OK
	push_warning("%s could not be read. %s" % [path, "Nothing is saved." if locked else "It lies now beside it: " + to])


func save_soon() -> void:  # in a thread: the disk takes up to 10 ms, longer than a frame. Whoever uses it calls finish() at the end
	if locked or task >= 0 and not WorkerThreadPool.is_task_completed(task):
		return
	finish()
	state.dirty = false
	task = WorkerThreadPool.add_task(_write.bind(state.to_dict()))


func finish() -> void:
	if task < 0:
		return
	Threads.finish(task)
	task = -1
	if not written:
		state.dirty = true
		push_warning("%s could not be saved." % path)


func save() -> bool:  # at once
	finish()
	if locked:
		return false
	_write(state.to_dict())
	state.dirty = not written
	return written


func _write(d: Dictionary) -> void:
	written = false
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		return
	var good := f.store_string(JSON.stringify({"v": State.VERSION, "token": token}.merged(d)))
	f.close()
	written = good and DirAccess.rename_absolute(path + ".tmp", path) == OK
