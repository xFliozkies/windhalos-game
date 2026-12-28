extends RefCounted
# The host sends guests out of the world, for now or for good: with the mouse in the list of players (Tab, net/players.gd), or with the commands kick and ban of the developer tool (dev/others.gd).
# A ban holds for the token by which a game is known in the worlds of this host, and only there (remembrance/store.gd). It stands in user://banned.json.
var main: Node3D
var file := "user://banned.json"
var list: Array = []  # {name, token}


func _init(m: Node3D) -> void:
	main = m
	if main.menu.testing:  # tests never touch the list of the player
		file = OS.get_temp_dir().path_join("windhalos-banned-%d.json" % OS.get_process_id())
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(file)) if FileAccess.file_exists(file) else null
	if v is Array:
		list = v.filter(func(b: Variant) -> bool: return b is Dictionary and b.get("name") is String and b.get("token") is String)


func listen() -> void:  # when the quest is there: it knows who comes in
	main.remembrance.bridge.admitted.connect(_admitted)


func kick(id: int, why := "") -> String:
	var n: String = main.net.players[id].name
	_out(id, "The host has sent you out of this world", why)
	return "%s is out, and can come back" % n


func ban(id: int, why := "") -> String:
	var n: String = main.net.players[id].name
	var token: String = main.remembrance.bridge.tokens.get(id, "") if main.remembrance else ""
	if token:
		list.append({"name": n, "token": token})
		_keep()
	_out(id, "The host has banned you from this world", why)
	return "%s is banned" % n if token else "%s is out, but can come back: their game has not said yet who it is" % n


func allow(n: int) -> String:  # n: place in the list
	var b: Dictionary = list.pop_at(n)
	_keep()
	return "%s can come in again" % b.name


func _out(id: int, says: String, why: String) -> void:
	main.net.put_out(id, main.net.tidy(says + (": " + why if why else ".")))


func _keep() -> void:
	var f := FileAccess.open(file, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(list))
	else:
		push_warning("The list of banned players could not be saved.")


func _admitted(id: int, token: String) -> void:
	if list.any(func(b: Dictionary) -> bool: return b.token == token):
		main.net.put_out.call_deferred(id, "The host has banned you from this world.")
