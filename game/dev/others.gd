extends RefCounted
# Commands about players, as one knows them from Minecraft (director, 2026-12-28):
#   give [NAME] SKILL or THING [how many]    tp [NAME] PLACE, NAME or x z    clear [NAME]    kick NAME [why]    ban NAME [why]    unban NAME    op NAME    deop NAME
# Without a name it is about oneself. "@a", "everybody" or "all" is everybody, "@s" or "me" oneself. A name may have several words: the longest that fits counts.
# The host can use them, and guests whom the host has allowed it with op (trusted): their line goes to the host, who does it for them (caller). Only the host itself says op and deop. What concerns a guest is sent as an order (ORDER in net/session.gd), and the computer of the guest carries it out: obey().
# A ban holds for the token by which a game is known in the worlds of this host, and only there (remembrance/store.gd). It stands in user://banned.json.
const EVERYBODY := ["@a", "everybody", "everyone", "all"]
const MYSELF := ["@s", "me", "myself"]
const BY_GUESTS := ["give", "clear", "tp", "kick", "ban", "unban", "hour", "fights"]  # what guests with op may use
const SHARDS := 12
const MOST := 64
const BESIDE := 1.3  # metres from the player one is sent to
var parts: Node
var main: Node3D
var file := "user://banned.json"
var banned: Array = []  # {name, token}
var trusted := {}  # numbers of guests who may use commands. Until they leave
var caller := 0  # the guest whose command is carried out just now. 0: the one who plays here


func _init(p: Node) -> void:
	parts = p
	main = p.main
	if main.menu.testing:  # tests never touch the list of the player
		file = OS.get_temp_dir().path_join("windhalos-banned-%d.json" % OS.get_process_id())
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(file)) if FileAccess.file_exists(file) else null
	if v is Array:
		banned = v.filter(func(b: Variant) -> bool: return b is Dictionary and b.get("name") is String and b.get("token") is String)
	main.net.ordered.connect(obey.bind(true))
	main.net.commanded.connect(_commanded)
	main.net.left.connect(func(id: int) -> void: trusted.erase(id))
	_listen.call_deferred()


func _listen() -> void:
	if main.remembrance:
		main.remembrance.bridge.admitted.connect(_admitted)


# ---- guests who may use commands
func op(text: String) -> String:
	return _trust(text, true)


func deop(text: String) -> String:
	return _trust(text, false)


func _trust(text: String, on: bool) -> String:
	var g := _guest(text)
	if g.has("no"):
		return g.no
	if on:
		trusted[g.id] = true
	else:
		trusted.erase(g.id)
	main.net.order(g.id, ["may", on])
	return "%s can %s" % [called(g.id), "use commands now" if on else "no longer use commands"]


func _commanded(id: int, text: String) -> void:
	if not trusted.has(id):
		return
	var said := "Only the host can do this"
	if parts.dev.name_in(text) in BY_GUESTS:
		caller = id
		said = parts.dev.run(text)
		caller = 0
	if said and main.net.players.has(id):
		main.net.order(id, ["says", said.left(300)])


# ---- who is meant
func mine() -> int:  # whoever gives the command
	return caller if caller else main.net.me


func guests() -> Array:  # the others, as the palette offers them
	if main.net.state == "visiting":
		return main.net.players.keys().filter(func(id: int) -> bool: return id != main.net.me)
	return main.net.guests()


func called(id: int) -> String:
	return main.net.my_name if id == main.net.me else main.net.players[id].name


func whom(text: String) -> Dictionary:  # {ids, said, rest}: the players a text begins with, how it was written, and what follows. Nothing: no player
	text = text.strip_edges(true, false)
	var low := text.to_lower()
	var best := {}
	for id: int in [main.net.me] + guests():
		var n := called(id).to_lower()
		if (low == n or low.begins_with(n + " ")) and n.length() > best.get("said", "").length():
			best = {"ids": [id], "said": text.left(n.length()), "rest": text.substr(n.length()).strip_edges()}
	if best:
		return best
	var first := low.get_slice(" ", 0)
	var after := text.substr(first.length()).strip_edges()
	if first in EVERYBODY:
		return {"ids": [main.net.me] + guests(), "said": text.left(first.length()), "rest": after, "all": true}
	if first in MYSELF:
		return {"ids": [mine()], "said": text.left(first.length()), "rest": after}
	return {}


func names(ids: Array) -> String:
	return "Everybody" if ids.size() > 1 else called(ids[0])


# ---- give and clear
func what(text: String) -> Array:  # "tak mor", "hammer stone 5", "all", "all things" -> orders
	var t := text.to_lower().replace("_", " ").strip_edges()
	if t == "all":
		return [["skill", "all"]]
	if t in parts.skills():
		return [["skill", t]]
	var many := 1
	var last := t.get_slice(" ", t.get_slice_count(" ") - 1)
	if last != t and last.is_valid_int():
		many = clampi(int(last), 1, MOST)
		t = t.left(-last.length()).strip_edges()
	if t in ["god shard", "god shards", "shard", "shards"]:
		return [["shards", mini(many, SHARDS)]]
	var list: Dictionary = main.hom.Goods.list
	if t in ["all things", "everything"]:
		return list.keys().map(func(n: String) -> Array: return ["thing", n, many])
	var n: String = parts.name_of(list, t)
	return [["thing", n, many]] if n else []


func give(text: String) -> String:
	if text == "":
		return "No player or thing yet. For example:  give tak mor,  or  give NAME hammer stone 5"
	var gifts_ := what(text)
	var to := {"ids": [mine()], "rest": text}
	if gifts_.is_empty():
		to = whom(text)
		if to.is_empty():
			return 'No player, skill or thing is called "%s"' % text
		gifts_ = what(to.rest)
		if gifts_.is_empty():
			return 'No skill or thing is called "%s"' % to.rest
	for id: int in to.ids:
		for v: Array in gifts_:
			_order(id, v)
	if to.ids == [mine()]:
		if caller:  # they hear it already
			return ""
		return _thanks(gifts_[0], gifts_.size())
	return "%s got %s" % [names(to.ids), _spoken(gifts_[0], gifts_.size())]


func clear(text: String) -> String:
	var to := whom(text) if text else {"ids": [mine()], "rest": ""}
	if to.is_empty() or to.rest != "":
		return 'No player is called "%s"' % text
	for id: int in to.ids:
		_order(id, ["clear"])
	return "%s: only what they have won themselves" % names(to.ids)


func _spoken(v: Array, how_many := 1) -> String:
	if v[0] == "skill":
		return "every skill" if v[1] == "all" else v[1]
	if v[0] == "shards":
		return "a God Shard" if v[1] == 1 else "%d God Shards" % v[1]
	if how_many > 1:
		return "all things"
	var n: String = v[1].trim_suffix("_a").replace("_", " ")
	return n if v[2] == 1 else "%d x %s" % [v[2], n]


func _thanks(v: Array, how_many := 1) -> String:
	if v[0] == "shards":
		return _spoken(v) + ": hold E to see it. It brings every skill"
	return _spoken(v, how_many) + (": turn the mouse wheel" if v[0] == "skill" else ": in the void, hold F")


# ---- to a place, to a player, a player to somewhere
func tp(text: String) -> String:
	if text == "":
		return "No goal yet. For example:  tp pond,  tp NAME,  or  tp NAME me"
	if mine() == main.net.me and parts.sight(text):
		return parts.go(text)
	var who := {"ids": [mine()], "rest": text}
	if _spot(text).is_empty() or not whom(text).is_empty():
		who = whom(text)
		if who.is_empty():
			return 'No place or player is called "%s"' % text
		if who.rest == "":  # to them
			who = {"ids": [mine()], "rest": text}
	var to := _spot(who.rest)
	if to.is_empty():
		return 'No place or player is called "%s"' % who.rest
	if to.has("why"):
		return to.why
	var goes: Array = who.ids.filter(func(id: int) -> bool: return id != to.get("id", 0))
	if goes.is_empty():
		return "Nobody has to go anywhere for that"
	for id: int in goes:
		_order(id, ["tp", to.at, to.has("id")])
	var place: String = parts.PLACES.get(who.rest.replace(" ", "_"), who.rest)
	return "%s went to %s" % [names(goes), called(to.id) if to.has("id") else place.left(1).to_lower() + place.substr(1)]


func _spot(text: String) -> Dictionary:  # {at, id: of the player who stands there}, {why: it cannot be}, or nothing
	var v: Array = parts.sight(text)
	if v:
		return {"at": Vector3(v[0], main.ground_at(v[0], v[1]) + 0.05, v[1])}
	var n := text.replace(":", " ").replace(",", " ").split(" ", false)
	if n.size() in [2, 3] and Array(n).all(func(x: String) -> bool: return x.is_valid_float()):
		var at := Vector3(n[0].to_float(), -1e9, n[-1].to_float())
		if absf(at.x) + absf(at.z) > 1e5:
			return {"why": "No land there"}
		at.y = main.ground_at(at.x, at.z) + 0.05
		if n.size() == 3:
			at.y = clampf(n[1].to_float(), at.y, 1e4)
		return {"at": at}
	var who := whom(text)
	if who.is_empty() or who.rest != "" or who.has("all"):
		return {}
	var id: int = who.ids[0]
	var there: Variant = main.walker.position if id == main.net.me else main.net.players[id].get("at")
	if there == null:
		return {"why": "No word yet from %s about where they are" % called(id)}
	if main.space_at(there) == 3:  # there everybody meets only those of the own run
		return {"why": "No way there: %s is in the sanctuary" % called(id)}
	return {"at": there, "id": id}


func arrive(at: Vector3, beside: bool) -> void:
	var w: CharacterBody3D = main.walker
	if w.rides:
		w.rides.let_go()
	var to := at
	if beside:  # not into them, and not through a wall. Several stand round them
		var a: float = main.net.me * 2.4
		to += Vector3(cos(a), 0, sin(a)) * BESIDE
		var space := w.get_world_3d().direct_space_state
		var ask := PhysicsRayQueryParameters3D.create(at + Vector3.UP, to + Vector3.UP, main.felt_at(at), [w.get_rid()])
		if space.intersect_ray(ask):
			to = at
		ask.from = to + Vector3.UP
		ask.to = to + Vector3.DOWN * 4.0
		var floor_ := space.intersect_ray(ask)
		var ground: float = main.ground_at(to.x, to.z)
		if floor_:
			to.y = floor_.position.y + 0.05
		elif ground < at.y + 1.5:  # they are in the air
			to.y = ground + 0.05
	w.velocity = Vector3.ZERO
	w.thrown = 0.0
	w.position = to
	w.step_y = to.y
	if to != at:
		w.turn = atan2(to.x - at.x, to.z - at.z)  # looks at them
	w.reset_physics_interpolation()


# ---- out
func _guest(text: String) -> Dictionary:  # {id, why}: one guest and what follows the name, or {no: what is wrong}
	if guests().is_empty():
		return {"no": "No guest is here"}
	var low := text.to_lower()
	var best := {}
	for id: int in guests():  # only real names: a guest may call themselves "all"
		var n := called(id).to_lower()
		if (low == n or low.begins_with(n + " ")) and n.length() > best.get("long", 0):
			best = {"id": id, "why": text.substr(n.length()).strip_edges(), "long": n.length()}
	return best if best else {"no": 'No guest is called "%s"' % text}


func kick(text: String) -> String:
	var g := _guest(text)
	if g.has("no"):
		return g.no
	var n := called(g.id)
	main.net.put_out(g.id, main.net.tidy("The host has sent you out of this world" + (": " + g.why if g.why else ".")))
	return "%s is out, and can come back" % n


func ban(text: String) -> String:
	var g := _guest(text)
	if g.has("no"):
		return g.no
	var n := called(g.id)
	var token: String = main.remembrance.bridge.tokens.get(g.id, "") if main.remembrance else ""
	if token:
		banned.append({"name": n, "token": token})
		_keep()
	main.net.put_out(g.id, main.net.tidy("The host has banned you from this world" + (": " + g.why if g.why else ".")))
	return "%s is banned" % n if token else "%s is out, but can come back: their game has not said yet who it is" % n


func unban(text: String) -> String:
	var stay := banned.filter(func(b: Dictionary) -> bool: return b.name.to_lower() != text.to_lower())
	if stay.size() == banned.size():
		return 'No banned player is called "%s"' % text
	banned = stay
	_keep()
	return "%s can come in again" % text


func _keep() -> void:
	var f := FileAccess.open(file, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(banned))
	else:
		push_warning("The list of banned players could not be saved.")


func _admitted(id: int, token: String) -> void:
	if banned.any(func(b: Dictionary) -> bool: return b.token == token):
		main.net.put_out.call_deferred(id, "The host has banned you from this world.")


# ---- done here, or by the computer of the guest
func _order(id: int, v: Array) -> void:
	if id == main.net.me:
		obey(v)
	else:
		main.net.order(id, v)


func obey(v: Array, from_host := false) -> void:
	var says := ""
	match v[0]:
		"skill":
			if v[1] != "all" and not v[1] in parts.skills():
				return
			for n: String in parts.skills() if v[1] == "all" else [v[1]]:
				main.words.given[n] = true
			says = "The host gave you " + _thanks(v)
		"thing":
			if not main.hom.Goods.list.has(v[1]):
				return
			main.hom.inside[v[1]] = main.hom.inside.get(v[1], 0) + v[2]
			says = "The host gave you " + _thanks(v)
		"shards":
			main.ritual.holds = mini(main.ritual.holds + v[1], SHARDS)
			main.life.heals()
			says = "The host gave you " + _thanks(v)
		"may":
			says = "The host lets you use commands" if v[1] else "The host no longer lets you use commands"
			if v[1]:
				says += ": press /" if parts.dev.allowed else ", but this version of the game has none"
		"says":
			says = v[1]
		"clear":
			parts.take_back()
			says = "The host took back the skills you had not won yourself"
		"tp":
			arrive(v[1], v[2])
			says = "The host brought you here"
	if from_host:
		main.panel.tell(says)


# ---- what the palette shows. text: what stands behind the name of the command
func _card(line: String, title: String, help: String, icon := "person", does := "run") -> Dictionary:
	return {"line": line, "title": title, "help": help, "icon": icon, "does": does, "sign": ""}


func _begun(text: String) -> Dictionary:  # the player is written, now comes the rest
	var w := whom(text)
	return w if w and (w.rest != "" or text.ends_with(" ")) else {}


func gifts(text: String) -> Array:
	var w := _begun(text)
	if w:
		return _goods("give %s " % w.said)
	var out := []
	var all: Array = guests()
	if all:
		out.append(_card("give me", "Me", "myself", "person", "into"))
		out.append(_card("give @a", "Everybody", "all who are here", "person", "into"))
		for id: int in all:
			out.append(_card("give " + called(id), called(id), "", "person", "into"))
	if all.is_empty() or text.strip_edges():
		out += _goods("give ")
	return out


func _goods(before: String) -> Array:
	var out := [_card(before + "all", "Every skill", "all at once", "spark")]
	out.append(_card(before + "god shard", "A God Shard", "as if they had absorbed it", "shard"))
	for n: String in parts.skills():
		out.append(_card(before + n, n, parts.means(n), "spark"))
		out[-1].sign = n
	out.append(_card(before + "all things", "All things", "one of each", "save"))
	for n: String in parts.spoken(main.hom.Goods.list):
		out.append(_card(before + n, n.capitalize(), "into the void", "save"))
	return out


func ways(text: String) -> Array:
	var w := _begun(text)
	var before: String = "tp " + (w.said + " " if w else "")
	var out := []
	var all: Array = guests()
	if w:
		if w.ids != [main.net.me]:
			out.append(_card(before + "me", "To me", "bring them here"))
		for id: int in all:
			if w.ids != [id]:
				out.append(_card(before + called(id), called(id), "to this player"))
	elif all:
		for id: int in all:
			out.append(_card("tp " + called(id), called(id), "go to them"))
		out.append(_card("tp @a me", "Everybody", "bring them here"))
		if all.size() <= 4:
			for id: int in all:
				out.append(_card("tp %s me" % called(id), called(id), "bring them here"))
	for p: String in parts.PLACES:
		out.append(
			{
				"line": before + p,
				"title": parts.PLACES[p],
				"help": "",
				"icon": "pin",
				"does": "run",
				"picture": "res://dev/places/%s.jpg" % p
			}
		)
	return out


func cleared(_text: String) -> Array:
	var out := [_card("clear me", "Me", "only what I have won stays")]
	if guests():
		out.append(_card("clear @a", "Everybody", "all who are here"))
	for id: int in guests():
		out.append(_card("clear " + called(id), called(id), ""))
	return out


func guests_to(text: String, does: String) -> Array:
	var out := []
	for id: int in guests():
		out.append(
			{"line": does + " " + called(id), "title": called(id), "help": parts.dev.commands[does].help, "icon": "person", "does": "run"}
		)
	if out.is_empty() and text.strip_edges() == "":
		out.append({"line": does, "plain": true, "title": "Nobody else is here", "help": "", "icon": "person", "does": "run"})
	return out


func banned_ones(text: String) -> Array:
	var out := banned.map(
		func(b: Dictionary) -> Dictionary:
			return {"line": "unban " + b.name, "title": b.name, "help": "can come in again", "icon": "back", "does": "run"}
	)
	if out.is_empty() and text.strip_edges() == "":
		out.append({"line": "unban", "plain": true, "title": "Nobody is banned", "help": "", "icon": "person", "does": "run"})
	return out
