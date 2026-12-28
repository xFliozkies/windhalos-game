extends Node
# Between the rules of Remembrance (state.gd) and the players: alone and as a host our own state machine decides, as a guest the one of the host.
# The rest of the game asks with do() and hears by signals; it need not know who decides.
# A guest never says where it stands: the session knows that. It greets, hears which world this is, and says once its token for this world: no host learns the one of another.
signal told(snap: Dictionary)  # how the own run stands now, see snapshot() in state.gd
signal event(e: Dictionary)  # something has happened in the own run: {what, who: number of the player, ...}
signal guided(step: PackedInt32Array)  # who goes ahead of the own run: see _step_of() in state.gd; empty: nobody
signal answered(action: String, code: String)  # to do(), see ACCEPTED in state.gd
const State := preload("state.gd")
const Store := preload("store.gd")
const BEAT := 0.1  # seconds between two looks at who stands where
const SAVE := 1.0  # seconds until a change is written, longer after each time it could not be
const ANSWER := 10.0  # seconds a host may take to answer
var net: Node
var sky := Callable()  # -> what the desert of this world sees of the sun now, see "sun" in state.gd. quest.gd sets it; tests may set another. Only of the own clock, never out of a message
var store: Store
var snap := {}
var tokens := {}  # host only. number of a guest: token
var waiting := {}  # number of a guest whose token is still in use: {token, rewarded}
var beat := 0.0
var unsaved := 0.0
var was := ""
var asked := {}  # what we have asked a host: when, each time (ms). An answer to anything else is none
var named := false  # this host has heard our token


func _init(session: Node, path := "user://remembrance.json") -> void:
	net = session
	store = Store.new(path)
	net.quest_acted.connect(_acted)
	net.quest_told.connect(_hear)
	net.left.connect(_left)
	net.apart = apart


func apart(a: int, b: int, at: Vector3) -> bool:  # host only. In the sanctuary everybody meets only those of the own run, like in main.gd, meets()
	var o: Array = State.quest.spaces.sanctuary
	if at.distance_to(Vector3(o[0], o[1], o[2])) > 1000.0:
		return false
	var run := run_with(a)
	return run == "" or run != run_with(b)


func run_with(id: int) -> String:
	return store.state.member_of.get(store.token if id == net.me else tokens.get(id, ""), "")


func has_shard() -> bool:
	return store.state.has_shard(store.token, State.quest.shard)


# what the own player wants to do. Send an angle when the hand lets go, not while it turns: a host hears at most ten wishes a second
func do(action: String, args := {}) -> void:
	if net.state == "visiting":
		ask(action, args)
	else:
		_decide(net.me, store.token, action, args)


func ask(action: String, args: Dictionary) -> void:
	asked.get_or_add(action, []).append(Time.get_ticks_msec())
	net.quest_act(action, args)


func was_asked(action: String) -> bool:  # each only once
	var list: Array = asked.get(action, [])
	while not list.is_empty():
		if Time.get_ticks_msec() - list.pop_front() < ANSWER * 1000.0:
			return true
	return false


func sun() -> Dictionary:
	return sky.call() if sky.is_valid() else {}


func here() -> Dictionary:
	var out := {}
	if net.pose.is_valid():
		out[store.token] = {"id": net.me, "at": net.pose.call()[0]}
	for id: int in tokens:
		if net.players.has(id):
			out[tokens[id]] = {"id": id}
			if net.players[id].has("at"):
				out[tokens[id]].at = net.players[id].at
	return out


func _decide(id: int, token: String, action: String, args: Dictionary) -> void:
	var now := here()
	var r := store.state.apply(token, action, args, now, sun())
	_spread(r.news, now, id, [action, r.code])
	_guide(now)


func _spread(news: Dictionary, now: Dictionary, asked := 0, answer := []) -> void:  # to the members of the runs, and to the one who has asked
	for t: String in now:
		var id: int = now[t].id
		var run: String = store.state.member_of.get(t, "")
		if id != asked and not news.has(run):
			continue
		var m := {"now": store.state.snapshot(t, now)}
		var events: Array = news.get(run, []).filter(
			func(e: Dictionary) -> bool: return not e.has("room") or now[t].has("at") and State.in_room(now[t].at, e.room)
		)
		if not events.is_empty():
			m.events = events
		if id == asked:
			m.answer = answer
		if t == store.token:
			_hear(m)
		else:
			net.quest_tell(id, m)


func _guide(now: Dictionary) -> void:  # some thirty bytes, only to the members of its run
	for t: String in now if not store.state.steps.is_empty() else {}:
		var run: String = store.state.member_of.get(t, "")
		if not store.state.steps.has(run):
			continue
		var m := {"guide": store.state.steps[run]}
		if t == store.token:
			_hear(m)
		else:
			net.quest_tell(now[t].id, m)


func _hear(m: Dictionary) -> void:
	if net.state == "visiting" and not named and Store.is_token(m.get("world")):  # only once, or a host could ask for the tokens of all worlds it knows
		named = true
		ask("hello", {"token": Store.token_for(store.token, m.world), "rewarded": has_shard()})
	if m.has("now"):
		var s := State.read_snapshot(m.now)
		if not s.is_empty():
			snap = s
			if net.state == "visiting":
				store.state.merge(store.token, s.mine, s.id)
			told.emit(s)
	if m.get("events") is Array:
		for e: Variant in m.events:
			if e is Dictionary and e.get("what") is String and e.get("who") is int:
				event.emit(e)
	if m.get("guide") is PackedInt32Array and not snap.get("id", "").is_empty():
		guided.emit(State.read_step(m.guide))
	var a: Variant = m.get("answer")
	if a is Array and a.size() == 2 and a[0] is String and a[1] is String and (net.state != "visiting" or was_asked(a[0])):
		answered.emit(a[0], a[1])


# ---- the host and the guests
func _acted(id: int, action: String, args: Dictionary) -> void:
	if tokens.has(id):
		_decide(id, tokens[id], action, args)
	elif action == "hello" and args.is_empty():
		net.quest_tell(id, {"world": store.world()})
	elif action != "hello" or waiting.has(id) or not Store.is_token(args.get("token")):
		net.quest_tell(id, {"answer": [action.left(32), "stranger"]})
	elif args.token == store.token or args.token in tokens.values():
		waiting[id] = args  # perhaps the same player, whose old line is not yet known to be cut
		net.quest_tell(id, {"answer": [action, "in_use"]})
	else:
		_admit(id, args)


func _admit(id: int, args: Dictionary) -> void:
	tokens[id] = args.token
	_decide(id, args.token, "hello", {"rewarded": args.get("rewarded")})


func _left(id: int) -> void:
	waiting.erase(id)
	if not tokens.has(id):
		return
	var token: String = tokens[id]
	tokens.erase(id)
	_decide(0, token, "disconnect", {})
	for w: int in waiting:
		if waiting[w].token == token:
			var args: Dictionary = waiting[w]
			waiting.erase(w)
			_admit(w, args)
			break


func _process(dt: float) -> void:
	store.look()
	if store.state.dirty:
		unsaved += dt
		if unsaved > SAVE * mini(1 << store.failed, 64):
			unsaved = 0.0
			store.save_soon()
	var visiting: bool = net.state == "visiting"
	if was == "" or visiting != (was == "visiting"):
		if visiting:  # from now on the host decides
			store.state.apply(store.token, "disconnect", {}, {})
			snap = {}
			asked = {}
			named = false
			net.quest_act("hello", {})
		else:
			_spread({}, here(), net.me)
	was = net.state
	if visiting:
		return
	beat += dt
	if beat < BEAT:
		return
	var now := here()
	_spread(store.state.tick(beat, now, sun()), now)
	_guide(now)
	beat = 0.0


func _exit_tree() -> void:
	store.finish()
	if store.state.dirty:
		store.save()
