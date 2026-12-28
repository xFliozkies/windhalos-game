extends SceneTree
# What nobody should be able to do in Remembrance, tried at every stage: from afar, too early, as a stranger, with nonsense. Nothing may change, and no secret may get out.
# uv run play.py remembrance
const State := preload("state.gd")
const A := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const B := "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
const FAR := Vector3(100000, 500, 100000)
# what each action needs; the others take nothing
const RIGHT := {
	"take_fragment": {"fragment": "left"},
	"place_fragment": {"fragment": "left", "slot": "left"},
	"request_gust": {"marker": 0},
	"reach_cairn": {"cairn": 1},
	"adjust_obelisk": {"which": "moon", "yaw": 10.0, "pitch": 1.0},
	"set_sundial": {"minutes": 1050},
	"slide": {"side": 3, "before": "", "index": 1},
	"swap_murals": {"mural": "spring", "slot": 1},
	"step_plate": {"plate": "moon", "occupied": true},
	"leave_echo": {"plate": "moon"},
	"dismiss_echo": {"plate": "moon"},
	"inspect_shard": {"slot": 0},
}
const FREE := ["hello", "disconnect", "leave_run", "clear_echoes", "dismiss_echo"]  # these need no place
var odd := [
	null, true, -1, 7, 1 << 40, 0.5, NAN, INF, -INF, 1e30, "", "x".repeat(5000), [], [[[]]], {}, {"a": [1]}, Vector3(NAN, 0, 0), &"left"
]
var fails := 0
var tried := 0
var bad := {}
var all: Array = (
	["hello", "take_book", "examine_tablet", "leave_run", "visit_kingdom", "return_present", "exit_sanctuary"] + State.FROM.keys()
)


func _initialize() -> void:
	for stage: String in State.quest.stages:
		at_stage(stage)
	for what: String in ["from afar", "with no known place", "as a stranger", "too early", "with nonsense", "a secret got out"]:
		var n: Array = bad.get(what, [])
		fails += 0 if n.is_empty() else 1
		print("  %s  %s %s" % ["pass" if n.is_empty() else "FAIL", what, n.slice(0, 5)])
	print("%d tries" % tried)
	print("All good." if fails == 0 else "%d faults." % fails)
	quit(0 if fails == 0 else 1)


func machine(stage: String) -> State:  # two players of one run at this stage
	var q := State.new()
	var here := {A: {"id": 1, "at": State.place("tablet")}, B: {"id": 2, "at": State.place("tablet")}}
	for t: String in here:
		q.apply(t, "hello", {}, here)
		if stage != "idle":
			q._me(t).book = true
			q.apply(t, "examine_tablet", {}, here)
	if stage != "idle":
		var run := q.run_of(A)
		run.stage = stage
		var reached: int = State.quest.stages.find(stage)
		run.oasis_seen = reached >= State.quest.stages.find("oasis")
		run.canyon_seen = reached >= State.quest.stages.find("court")
		run.seal_open = reached >= State.quest.stages.find("hall")
		run.hall_open = reached >= State.quest.stages.find("echo")
		run.echo_solved = reached >= State.quest.stages.find("trial")
		run.mirage_cleared = reached >= State.quest.stages.find("guardian")
	return q


var seen := {}
var kept := {}  # stage: a machine nobody has changed yet


func ready_at(stage: String) -> State:  # the same one again for as long as nothing has changed in it: making one takes longer than a try
	if not kept.has(stage):
		kept[stage] = machine(stage)
	return kept[stage]


func attempt(q: State, t: String, action: String, args: Dictionary, here: Dictionary) -> Array:  # the answer, and whether anything has changed
	tried += 1
	var was := [q.to_dict(), q.run_of(A).get("plates")].hash()
	var r := q.apply(t, action, args, here)
	for one: String in here:
		var text := var_to_str(r)
		var how := [[q.to_dict(), q.run_of(A).get("plates")].hash(), here, one].hash()
		if not seen.has(how):  # what they see follows from this alone, so each one is written out once
			seen[how] = var_to_str(q.snapshot(one, here))
		text += seen[how]
		var may_see: bool = (
			q.run_of(one).get("stage", "") == "trial" and here[one].get("at") is Vector3 and State.in_room(here[one].at, "trial")
		)
		if text.contains(A) or text.contains(B) or text.contains("true_pedestal") or text.contains("reflect_mask") != may_see:
			note("a secret got out", [action, one])
	var changed := was != [q.to_dict(), q.run_of(A).get("plates")].hash()
	if changed or r.code == "ok":
		kept.clear()
	return [r.code, changed]


func note(what: String, how: Variant) -> void:
	if not bad.has(what):
		bad[what] = []
	bad[what].append(how)


func at_stage(stage: String) -> void:
	var order: Array = State.quest.stages
	for action: String in all:
		var args: Dictionary = RIGHT.get(action, {})
		if not action in FREE:
			for here: Dictionary in [{A: {"id": 1, "at": FAR}}, {A: {"id": 1, "at": Vector3(NAN, NAN, NAN)}}, {A: {"id": 1}}]:
				var r := attempt(ready_at(stage), A, action, args, here)
				if r[0] in State.ACCEPTED and r[0] != "again" or r[1]:  # "again" has changed nothing
					note("with no known place" if not here[A].has("at") else "from afar", [stage, action, r])
			var stranger := attempt(ready_at(stage), A, action, args, {B: {"id": 2, "at": State.place("tablet")}})
			if stranger != ["stranger", false]:
				note("as a stranger", [stage, action, stranger])
		if State.FROM.has(action) and order.find(stage) < order.find(State.FROM[action]):
			for place: String in State.quest.places:
				var r := attempt(ready_at(stage), A, action, args, {A: {"id": 1, "at": State.place(place)}})
				if not r[0] in ["too_early", "no_run"] or r[1]:
					note("too early", [stage, action, place, r])
		for key: String in args:
			var q := ready_at(stage)
			for v: Variant in odd:
				if (
					typeof(v) == typeof(args[key])
					and (v is bool or v is int and v == 7 or v is float and absf(v) <= 45.0 or v is String and v == args[key])
				):
					continue  # that one may be meant
				var wrong := args.duplicate()
				wrong[key] = v
				for place: String in [
					"fragment_left",
					"elder_table",
					"marker_0",
					"obelisk_moon",
					"sun_dial",
					"leaf_village",
					"mural_1",
					"plate_moon",
					"shard_0"
				]:
					var r := attempt(q, A, action, wrong, {A: {"id": 1, "at": State.place(place)}})
					if (
						(
							r[0] in State.ACCEPTED
							and not (action == "slide" and r[0] == "again")
							and not (action == "adjust_obelisk" and (v is int or v is float) and is_finite(v))
						)
						or r[1] and not v is int
					):
						note("with nonsense", [stage, action, key, str(v).left(20), r])
