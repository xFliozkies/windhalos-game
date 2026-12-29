extends RefCounted
# Times in seconds, lengths in metres. Unspecified balance values are playtest defaults.
const LEVIATHAN := 14
const RESONANCE := 17
const LOCKS := [0.0, 3.0, 6.0, 9.0, 12.0]
const WARNING := 2.0
const DIVE := 2.0 / 1.5
const SLOTS := 5  # four normal skills, then one ultimate
const FIRST := [4, 5, 7, 12, 14]  # what one begins with
const STACKS := 5  # Desert Resonance
const RESONATES := 1.10  # so much stronger is the cast it empowers
const DOMINION := {"damage": 1.05, "speed": 1.15, "catches": 10.0, "wide": 15.0, "closes": 1.0, "arrives": 4.0, "rests": 6.0}  # for the caster: damage and speed. Metres round them in which everybody is taken along, metres of the arena, seconds in which it closes, in which the host waits until somebody has come in, and until its place is given to another
const PLACES := 8  # so many Dominions can stand at the same time
const CLONES := {"many": 4, "speed": 7.6, "rises": 1.0, "rim": 0.85, "short": 3.0, "long": 9.0}  # Sandstorm: metres a second, seconds until a struck one stands again, how far out they run (1: to the rim), metres they run straight on
const ARMOR := {"takes": 0.25, "bears": 30.0}  # share of a blow it keeps off, and how much of that until it breaks
const SLOW := 0.7  # Quicksand
const RUSH := 1.4  # Shifting Sands
const SHOTS := [5, 7]  # Stone Barrage, and under Dominion
const VOLLEY := 2.4  # seconds from the first stone to the last
const DROPS := [3, 4]  # Rockfall
const DROP := 0.9  # seconds between two of them
const FALLS := 1.5  # seconds a warning stands before spikes or a rock
const WIDER := 1.5  # Sand Spikes under Dominion
const SPLASH := 3.0  # metres round a boulder under Dominion
const BRANCH := {"from": 10.0, "to": 24.0, "turn": 0.5}  # Fissure under Dominion: metres along it, radians to each side
const SUN := {"summons": 0.5, "high": 5.0}  # seconds until the place on the ground is told; metres the caster floats
const THROWS := 8.0  # metres a second: so fast Dust Devil throws people up
const HANGS := 1.3  # seconds it holds them up there, once for each cast
const EMPTY := [8.0, 24.0]  # Leviathan with nobody there: so far from the middle it comes up
const SPEAKS := {"normal": [0.5, 0.2], "ultimate": [0.7, 0.6]}  # the ritual before a skill: seconds for each word of Kirren, and for the end of it
const TRAIL := {"lasts": 3.0, "every": 0.5, "lance": 3.0, "glass": 2.0, "wide": 1.0}  # what a lance or the sun leaves behind; damage each time
# name, invocation, gesture, description, cooldown, windup, duration, reach, radius, speed, damage, targeting, effect, status
const ROWS := [
	[
		"Sandstorm",
		"rin hal",
		"spread_palms",
		"Obscure enemy vision. Four figures of sand that look like you run about in it.",
		18,
		0,
		6,
		0,
		10,
		0,
		0,
		"self",
		"dust",
		"obscured"
	],
	["Shifting Sands", "tur mi hal", "slip_wrist", "Leave a decoy and move faster.", 14, 0, 2, 0, 0, 0, 0, "self", "grains", "sand_form"],
	[
		"Dust Devil",
		"nim halo los",
		"spin_palms",
		"A whirlwind that runs on, throws people up and holds them in the air.",
		12,
		0,
		4,
		32,
		2,
		8,
		4,
		"direction",
		"tornado",
		"displace"
	],
	["Boulder Hurl", "ves gor", "lift_fist", "Charge and throw a boulder.", 8, 0, 2, 40, 1, 24, 20, "charged", "boulder", ""],
	["Sand Spikes", "ves kire", "snap_up", "Warn, then erupt once.", 10, 1.5, 0, 30, 3, 0, 18, "ground", "sand-spikes", ""],
	["Stone Barrage", "wor gore", "fan_fingers", "Fire five stones in sequence.", 10, 0, 3.8, 40, 0.3, 30, 6, "direction", "shard-a", ""],
	["Quicksand", "kap mi mor", "curl_in", "Slow enemies inside the pool.", 16, 0, 5, 30, 5, 0, 0, "ground", "quicksand", "slow"],
	[
		"Sandstone Armor",
		"nim goro pan",
		"brace_fist",
		"Reduce damage until the shell breaks.",
		22,
		0,
		5,
		0,
		0,
		0,
		0,
		"self",
		"sandstone-armor",
		"armor"
	],
	[
		"Burrowing Strike",
		"tur mi mor",
		"dive_split",
		"Burrow and strike on emergence.",
		15,
		0,
		1.05,
		15,
		3,
		15,
		20,
		"ground",
		"eruption",
		""
	],
	["Fissure", "mor vem", "chop", "Advance a fracture along the ground.", 12, 0, 2, 32, 2, 16, 16, "direction", "cracks", ""],
	["Scorching Sands", "gar mor", "rub_palms", "Burn enemies on heated sand.", 14, 0, 5, 30, 4, 0, 4, "ground", "embers", "burn"],
	["Sand Lance", "nim kir", "pinch_thrust", "Pierce distinct enemies.", 7, 0, 1, 42, 0.2, 42, 16, "direction", "sand-lance", ""],
	["Rockfall", "gore tur", "three_taps", "Drop three boulders.", 18, 0, 4.3, 36, 3, 0, 14, "ground", "crater", ""],
	[
		"Call of the Leviathan",
		"rin moro rag",
		"horns_arc",
		"A desert round you. Five times it leaps out of the sand at one of your enemies in there.",
		120,
		0,
		14 + DIVE,
		26,
		6.5,
		0,
		25,
		"self",
		"leviathan-breach",
		"knock_up"
	],
	[
		"Judgment of the Sun",
		"wor veno sil",
		"frame_sun",
		"Rise into the air and guide a beam of the sun.",
		100,
		2.0,
		6,
		42,
		2,
		8,
		5,
		"channel",
		"beam",
		"molten"
	],
	[
		"Dominion of the Sands",
		"tol moro hale",
		"cross_spread",
		"Take everybody within ten metres into your own arena until the hourglass has run out. There you are quicker, and your skills are stronger.",
		110,
		1.5,
		30,
		0,
		0,
		0,
		0,
		"self",
		"rune",
		"dominion"
	],
	[
		"Desert Resonance",
		"kire mal",
		"pulse_fingers",
		"Empower a normal skill after five stacks.",
		0,
		0,
		0,
		0,
		0,
		0,
		0,
		"passive",
		"shard-b",
		"resonance"
	],
]


static func definition(id: int) -> Dictionary:
	if id < 1 or id > ROWS.size():
		return {}
	var row: Array = ROWS[id - 1]
	var key: String = row[0].to_lower().replace(" ", "_")
	return {
		"id": id,
		"name": row[0],
		"description": row[3],
		"category": "normal" if id < LEVIATHAN else ("passive" if id == RESONANCE else "ultimate"),
		"icon": "%02d-%s" % [id, row[0].replace(" ", "-")],
		"phrase": row[1],
		"animation": row[2],
		"release": "automatic" if id == RESONANCE else ("on_release" if id == 4 else "cast_end"),
		"audio": key,
		"cooldown": float(row[4]),
		"cast_time": float(row[5]),
		"duration": float(row[6]),
		"range": float(row[7]),
		"radius": float(row[8]),
		"speed": float(row[9]),
		"damage": float(row[10]),
		"targeting": row[11],
		"effects": [row[12]],
		"status": row[13],
		"network": "host",
		"charge_limit": 2.0 if id == 4 else 0.0,
		"interval": 0.5 if id in [3, 11, 15] else 0.0,
		"locks": LOCKS.duplicate() if id == LEVIATHAN else [],
	}


static func words(id: int) -> PackedStringArray:
	return ROWS[id - 1][1].split(" ")


static func word(id: int) -> float:  # seconds for each word of the ritual
	return SPEAKS.normal[0] if normal(id) or id == RESONANCE else SPEAKS.ultimate[0]


static func rite(id: int) -> float:  # seconds the ritual takes before the skill does anything
	if id == RESONANCE:
		return 0.0
	return words(id).size() * word(id) + (SPEAKS.normal[1] if normal(id) else SPEAKS.ultimate[1])


static func normal(id: int) -> bool:
	return id >= 1 and id < LEVIATHAN


static func ultimate(id: int) -> bool:
	return id >= LEVIATHAN and id < RESONANCE


static func fits(loadout: Variant) -> bool:  # four different normal skills and one ultimate
	if not loadout is PackedInt32Array or loadout.size() != SLOTS or not ultimate(loadout[4]):
		return false
	for i in 4:
		if not normal(loadout[i]) or loadout.find(loadout[i]) != i:
			return false
	return true


# Everything that happens at a known second of a cast: [second, kind, index]. What flies in a line has none, it is swept
static func beats(id: int, dominion: bool, travel: float) -> Array:
	var d := definition(id)
	var out := []
	match id:
		6:
			var many: int = SHOTS[int(dominion)]
			for i in many:
				out.append([VOLLEY * i / (many - 1), "shot", i])
		9:
			out.append([travel, "apply", 0])
		13:
			for i: int in DROPS[int(dominion)]:
				out.append([DROP * i, "warning", i])
				out.append([DROP * i + FALLS, "impact", i])
			out.sort()
		14:
			for i in LOCKS.size():
				out.append([LOCKS[i], "warning", i])
				out.append([LOCKS[i] + WARNING, "impact", i])
		_:
			if d.interval > 0.0:
				for i in ceili(d.duration / d.interval):
					out.append([i * d.interval, "tick", i])
			elif d.speed == 0.0 or not d.targeting in ["direction", "charged"]:
				out.append([0.0, "apply", 0])
	return out
