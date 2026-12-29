extends Node3D
# The starting place. ./launch opens it to walk; ./launch --pics DIR [--views a,b] [--looks one.json,two.json] takes pictures.
# What lies outside (data/highland: the start, the way, the red plain and its range) and what lies behind the crack (data/red: the island in the clouds)
const LAND := "res://data/highland/"
const ISLAND := "res://data/red/"
const SANDS := "res://data/dune/"  # the desert behind the arch full of dust
const Pictures := preload("pictures.gd")
const Spots := preload("spots.gd")
const Firm := preload("firm.gd")
const Lands := preload("lands.gd")
const Meadow := preload("grass.gd")
const Things := preload("things.gd")
const Walker := preload("walker.gd")
const Quality := preload("quality.gd")
const Storm := preload("storm.gd")
var storm: Storm
const Village := preload("village.gd")
var village: Village
const Flora := preload("flora.gd")
var flora: Flora
const Dune := preload("dune.gd")
var dune: Dune
const Dragon := preload("dragon/dragon.gd")
var dragon: Dragon
const Menu := preload("menu.gd")
const Day := preload("day.gd")
const Settle := preload("town/settle.gd")
const Town := preload("town/town.gd")
const TownHands := preload("town/hands.gd")
const Session := preload("net/session.gd")
const Friends := preload("net/friends.gd")
const Figure := preload("figure/figure.gd")
const Me := preload("figure/me.gd")
const Ritual := preload("ritual/ritual.gd")
const Words := preload("words/words.gd")
const Skills := preload("skills/skills.gd")
const Life := preload("life/life.gd")
const Hom := preload("hom/hom.gd")
const Craft := preload("craft/craft.gd")
const Panel_ := preload("net/panel.gd")
const Bans := preload("net/bans.gd")
const Dev := preload("dev/tool.gd")
const Voice := preload("net/voice.gd")
const VIEWS := {  # x, z, eye above the ground, turn (degrees, + = left), tilt (+ = up)
	"start": [0, 0, 1.7, 0, 0],
	"grass": [0, 0, 1.7, -8, -28],
	"left": [0, 0, 1.7, 62, 0],
	"right": [0, 0, 1.7, -62, 0],
	"back": [0, 0, 1.7, 180, 0],
	"pond": [6, -84, 1.7, -30, -4],
	"table": [120, -430, 1.7, -40, 6],
	"near": [-1.4, 1.2, 1.0, 35, -42],
	"stones": [0.6, -1.6, 1.5, -40, -22],
	"heath": [2.4, -1.4, 1.2, -38, -25],
	"tree": [13.8, -10, 1.7, -24, 8],
	"under": [18.3, -19.5, 1.7, -22, 12],
	"crag": [-12, -14, 1.7, 38, -2],
	"shore": [18, -121, 1.7, -25, -8],
	"bush": [-36.5, -86.2, 1.7, 0, -6],
	"bush_far": [-36.5, -74.7, 1.7, 0, 0],
	"sprig": [2.6, -2.7, 1.1, -45, -38],
	"cliff": [270, -880, 1.7, 20, 14],
	"knob": [140, -290, 1.7, 0, 8],
	"slope": [330, -640, 1.7, -10, 10],
	"rim": [285, -900, 1.7, 200, -17],
	"brink": [330, -752, 1.7, 235, -14],
	"leaf": [17.0, -19.0, 1.7, -30, 28],
	"turf": [-1.2, -1.0, 1.7, 20, -40],
	"high": [-20, 60, 60, -8, -14],
	"dragon": [2, -36, 1.7, 4, 9],
	"dragon_side": [9, -72, 1.7, 180, 9],
	"dragon_head": [-4, -45, 1.7, -62, 24],
	"dragon_back": [24, -60, 1.7, 62, 10],
	"town": [330, -66, 1.7, -14, 1],
	"town_street": [347, -128, 1.7, -8, 3],
	"town_green": [357, -176, 1.7, -120, 2],
	"town_end": [340, -252, 1.7, 192, 2],
	"town_lane": [374, -186, 1.7, -88, 3],
	"town_high": [300, -80, 45, -35, -22],
	"town_from_start": [0, 0, 1.7, -63, 2],
	"red_way": [-14, -150, 1.7, -8, 4],
	"red_gate": [4, -330, 1.7, -2, 14],
	"red_fog": [0, -452, 1.7, -22, 4],
	"red_reveal": [9, -560, 1.7, -4, 8],
	"red_back": [14, -600, 1.7, 180, 6],
	"red_plain": [-20, -800, 1.7, -8, 14],
	"red_climb": [59, -900, 1.7, -71, 10],
	"red_shelf": [-78, -1018, 1.7, 48, 8],
	"red_behind": [-50, -1327, 1.7, -64, 10],
	"red_side": [181, -1163, 1.7, 156, 2],
	"red_top": [52, -1163, 1.7, 0, 8],
	"red_edge": [330, -640, 1.7, -60, -8],
	"red_foot": [-30, -835, 1.7, -20, 16],
	"red_over": [-330, -700, 150, -38, -4],
	"red_ruin": [58, -699, 1.7, 46, 4],
	"red_words": [26.5, -731.5, 1.7, 44, 12],
	"red_hall": [-50, -776, 1.7, 65, 4],
	"red_village": [-98, -1026, 1.7, 30, 6],
	"red_old": [-52, -1322, 1.7, -72, 4],
	"red_far": [-900, -900, 520, -72, -6],
	"dune_out": [-84, 30, 1.7, 94, 3],  # the arch in the highland
	"dune_main": [0, 300, 1.7, 0, -9.5],
	"dune_back": [2, 296, 1.7, 180, 4],
	"dune_ground": [-3, 288, 1.7, 20, -38],
	"dune_slabs": [2.2, 297.5, 1.6, -55, -14],
	"dune_boulder": [-3.2, 296, 1.5, 48, -12],
	"dune_oasis": [-10, 212, 1.7, 34, -2],
	"dune_shore": [-44, 203, 1.7, -40, -5],
	"dune_arch": [58, 186, 1.7, -36, 5],
	"dune_crest": [-176, -30, 1.7, 80, 2],
	"dune_high": [-330, 60, 55, -60, -10],
	"dune_village": [-108, 235, 1.7, 88, 2],
	"dune_square": [-139, 228, 1.7, 40, 3],
	"dune_house": [-147, 224.5, 1.7, 20, 2],
	"dune_roofs": [-104, 268, 16, 58, -14],
	"dune_well": [296, -52, 1.7, -66, 1],
	"dune_wellside": [317, -61, 1.7, -30, 2]
}
var look := {}  # look.json, the highland; look_red.json, the red land
var look_red := {}
var look_dune := {}  # look_dune.json, the desert
var args := {}
var dev: Dev
var place := {}  # data/highland/place.json
var red := {}  # data/red/place.json, moved to where the island lies
var height := PackedFloat32Array()  # of the land outside
var height_in := PackedFloat32Array()  # and of the island
var sands := {}  # data/dune/place.json, moved to where the desert lies
var height_dune := PackedFloat32Array()
var gates: Array[Dictionary] = []  # the arch in the highland and the one in the desert: x, z, turn (as of a player who walks into the desert), y
var realm: Image  # how red the land is; alpha: how much of the red air there is for an eye at that place
var share := 0.0  # that, where the eye is now: 0 highland, 1 the red land
var sand := 0.0  # and how much of the desert's light there is: 1 in the desert, and already in the dust of the arch that leads there
var mats := {}
var sun: DirectionalLight3D
var time := 0.0
var picturing := false
var noise: ImageTexture
var meadow: Meadow
var things: Things
var walker: Walker
var menu: Menu
var day: Day
var town: Town  # houses one can enter, with all that is in them (town/)
var town_hands: TownHands  # E opens doors, lids, shutters
var seen := Vector3()  # where the eye is
var net: Session
var friends: Friends
var voice: Voice
var panel: Panel_
var bans: Bans  # whom the host has sent away for good
var pattern: Figure  # the body of every player, once; each one gets a copy
var me: Me
var ritual: Ritual
var words: Words
var skills: Skills
var life: Life  # health
var hom: Hom
var craft: Craft
var remembrance: Node3D  # the quest of the desert (remembrance/quest.gd); null in pictures, and where it cannot be read


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		if a[i].begins_with("--"):
			args[a[i].substr(2)] = a[i + 1] if i + 1 < a.size() and not a[i + 1].begins_with("--") else "1"
	picturing = args.has("pics") or args.has("measure")
	var quiet := (
		picturing
		or args.has("tour")
		or args.has("meet")
		or args.has("rite")
		or args.has("words")
		or args.has("quest-tour")
		or args.has("devtest")
		or args.has("life")
		or args.has("hom")
		or args.has("skills")
	)
	if quiet:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	look = read(args.get("look", "res://look.json"))
	look_red = read(args.get("look-red", "res://look_red.json"))
	look_dune = read(args.get("look-dune", "res://look_dune.json"))
	read_places()
	for n in ["far_grows", "far_light", "far_sun", "realm"]:
		add(n, RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, picture(LAND + n + ".png"))
	noise = picture("res://data/noise.png")
	add("noise", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, noise)
	for i in 3:
		var from: String = [LAND, ISLAND, SANDS][i]
		var g: Dictionary = [place, red, sands][i].fine
		var h: PackedFloat32Array = [height, height_in, height_dune][i]
		for n in ["fine_grows", "fine_light", "fine_more", "fine_sun"]:
			sheets[i][n] = picture(from + n + ".png")
		sheets[i].fine_height = ImageTexture.create_from_image(
			Image.create_from_data(int(g.nx), int(g.nz), false, Image.FORMAT_RF, h.to_byte_array())
		)
	for n: String in sheets[0]:  # both lands at once; LAND() in shaders/place.gdshaderinc takes the one where the eye is
		add(n, RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, sheets[0][n])
		add(n.replace("fine_", "isle_"), RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, sheets[1][n])
	add("plant_glow", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, picture(ISLAND + "plant_glow.png"))  # only the island has it
	add("fine_map", RenderingServer.GLOBAL_VAR_TYPE_VEC4, spread(place.fine))
	add("far_map", RenderingServer.GLOBAL_VAR_TYPE_VEC4, spread(place.far))
	for n in [
		"air_near",
		"air_far",
		"sky_low",
		"sky_10",
		"sky_25",
		"sky_45",
		"sky_top",
		"shade_color",
		"bounce_color",
		"air_set",
		"sun_dir",
		"wind",
		"sun_arc",
		"sky_glow",
		"sky_sun",
		"sky_halo",
		"sky_stars",
		"day_tint",
		"storm",
		"dust_set",
		"dust_color",
		"shard_light",
		"flash_at",
		"flash_color",
		"flash_dir",
		"charge_at",
		"sheet_at",
		"lost_at",
		"isle_set",
		"lamps_mid",
		"dune_gate"
	]:
		add(n, RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)
	add("kneels", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)
	add("shouts", RenderingServer.GLOBAL_VAR_TYPE_MAT4, Projection(Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO))
	add("struck_at", RenderingServer.GLOBAL_VAR_TYPE_MAT4, Projection(Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO))


var sheets := [{}, {}, {}]  # the maps the shaders read: outside, on the island, and in the desert
var laid := 0  # whose maps lie under the names fine_...: 0 outside, 2 the desert


func read_places() -> void:
	place = read(LAND + "place.json")
	height = FileAccess.get_file_as_bytes(LAND + "fine_height.f32").to_float32_array()
	height_in = FileAccess.get_file_as_bytes(ISLAND + "fine_height.f32").to_float32_array()
	realm = Image.load_from_file(ProjectSettings.globalize_path(LAND + "realm.png"))
	red = read(ISLAND + "place.json")
	for g: Dictionary in [red.fine, red.isle]:
		g.x += IN.x
		g.z += IN.z
	for p: Array in [red.storm, red.fog, red.isle.middle] + red.places + red.path:
		p[0] += IN.x
		p[1] += IN.z
	sands = read(SANDS + "place.json")
	height_dune = FileAccess.get_file_as_bytes(SANDS + "fine_height.f32").to_float32_array()
	for g: Dictionary in [sands.fine, sands.pond, sands.gate]:
		g.x += DESERT.x
		g.z += DESERT.z
	gates.assign([place.gate.duplicate(), sands.gate.duplicate()])
	for g in gates:
		g.turn = deg_to_rad(g.turn)
		g.y = ground_at(g.x, g.z)


func spread(g: Dictionary) -> Vector4:  # see on() in shaders/place.gdshaderinc
	return Vector4(g.x - 0.5 * g.s, g.z - 0.5 * g.s, 1.0 / (g.s * g.nx), 1.0 / (g.s * g.nz))


# a name, or x:z:eye:turn:tilt. Those of the red land count from its own middle
func view(n: String) -> Array:
	if not VIEWS.has(n):
		return Array(n.split(":")).map(func(k: String) -> float: return float(k))
	var v: Array = VIEWS[n].duplicate()
	if n.begins_with("red_"):
		var by := OUT if v[1] > -494 else IN
		v[0] += by.x
		v[1] += by.z
	elif n.begins_with("dune_") and n != "dune_out":
		v[0] += DESERT.x
		v[1] += DESERT.z
	return v


func has_view(n: String) -> bool:  # a name of VIEWS, or five numbers
	return VIEWS.has(n) or numbers(n, 5)


static func numbers(n: String, many: int) -> bool:
	var q := n.split(":")
	return q.size() == many and Array(q).all(func(k: String) -> bool: return k.is_valid_float())


func add(n: String, type: int, v: Variant) -> void:
	RenderingServer.global_shader_parameter_add(n, type, v)


func read(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func picture(path: String) -> Texture2D:
	return Pictures.read(path)


func grid(z: float) -> Dictionary:
	return ARENAS if z > ARENA_LINE else VAULT if z > VAULT_LINE else red.fine if z < LINE else sands.fine if z > BORDER else place.fine


func heights(z: float) -> PackedFloat32Array:
	return height_in if z < LINE else height_dune if z > BORDER else height


func ground_at(x: float, z: float) -> float:
	if z > VAULT_LINE:
		return city().height(x - SANCTUARY.x, z - SANCTUARY.z) if golden_at(Vector3(x, 0, z)) and city() else 0.0
	var g := grid(z)
	var h := heights(z)
	var n := int(g.nx)
	var a := clampf((x - g.x) / g.s, 0, n - 1.001)
	var b := clampf((z - g.z) / g.s, 0, g.nz - 1.001)
	var i := int(a)
	var j := int(b)
	a -= i
	b -= j
	i += j * n
	# at the edge of a rock wall the turf ends level
	var p := h[i]
	var q := h[i + 1]
	var r := h[i + n]
	var s := h[i + n + 1]
	var most := maxf(maxf(p, q), maxf(r, s))
	if most - minf(minf(p, q), minf(r, s)) > 2.5:
		return most
	return lerpf(lerpf(p, q, a), lerpf(r, s, a), b)


func floor_at(x: float, z: float) -> float:  # the lowest ground near a point: nobody falls below it
	if z > VAULT_LINE:
		return 0.0
	var g := grid(z)
	var h := heights(z)
	var n := int(g.nx)
	var i := int(clampf((x - g.x) / g.s, 0, n - 1.001)) + int(clampf((z - g.z) / g.s, 0, g.nz - 1.001)) * n
	return minf(minf(h[i], h[i + 1]), minf(h[i + n], h[i + n + 1]))


func share_at(x: float, z: float) -> float:  # how much of the red air, light and storm there is at a place
	if z < LINE:
		return 1.0
	if z > BORDER:
		return 0.0
	var g: Dictionary = place.far
	var u := clampf((x - g.x) / g.s, 0.0, g.nx - 1.001)
	var v := clampf((z - g.z) / g.s, 0.0, g.nz - 1.001)
	var i := int(u)
	var j := int(v)
	return lerpf(
		lerpf(realm.get_pixel(i, j).a, realm.get_pixel(i + 1, j).a, u - i),
		lerpf(realm.get_pixel(i, j + 1).a, realm.get_pixel(i + 1, j + 1).a, u - i),
		v - j
	)


# ---- questions other parts may ask (sound, later the game)
var maps := {}


# a point of fine_grows (red gold, green path, blue heather, alpha bare stone) or fine_more (red how close the path is, green how tall the meadow, blue flowers, alpha wet shore)
func value(n: String, x: float, z: float) -> Color:
	var from := ISLAND if z < LINE else SANDS if z > BORDER else LAND
	if not maps.has(from + n):
		maps[from + n] = Spots.read(from + n + ".png")
	var g := grid(z)
	var i: Spots = maps[from + n]
	return i.at(clampi(roundi((x - g.x) / g.s), 0, i.wide - 1), clampi(roundi((z - g.z) / g.s), 0, i.high - 1))


func read_maps() -> void:  # behind the loading picture, each on another core: later the first step into a land would stand still for them
	var names := []
	for from: String in [LAND, ISLAND, SANDS]:
		for n: String in ["fine_grows", "fine_more"]:
			if not maps.has(from + n):
				names.append(from + n)
	var got: Array = await asides(names.map(func(n: String) -> Callable: return Spots.read.bind(n + ".png")))
	for i in names.size():
		maps[names[i]] = got[i]


# metres of water
func pond_at(z: float) -> Dictionary:  # the water of the space where this place lies; the island and the sanctuary have none
	return DRY if z > VAULT_LINE else sands.pond if z > BORDER else place.pond


func depth_at(x: float, z: float) -> float:
	var p := pond_at(z)  # elsewhere a hollow may lie lower than the lake and is still dry
	if absf(x - p.x) > p.rx * 1.3 or absf(z - p.z) > p.rz * 1.3:
		return 0.0
	return maxf(p.level - ground_at(x, z), 0.0)


func under(x: float, z: float) -> Dictionary:  # what lies under a foot, each 0..1; water in metres
	if z > VAULT_LINE:
		var deep: float = maxf(city().WATER - ground_at(x, z), 0.0) if golden_at(Vector3(x, 0, z)) and city() else 0.0
		return {"path": 0.0, "turf": 0.0, "tall": 0.0, "heather": 0.0, "stone": 1.0, "wet": 0.0, "water": deep}
	var g := value("fine_grows", x, z)
	var m := value("fine_more", x, z)
	if z > BORDER:  # the maps of the desert say other things: green, path, bare ground; path, ripples, slip face, wet
		return {
			"path": g.g,
			"turf": 0.0,
			"tall": smoothstep(0.5, 0.9, g.r) * 0.5,
			"heather": 0.0,
			"stone": 0.0,
			"wet": m.a,
			"water": depth_at(x, z),
			"sand": 1.0 - 0.6 * g.b
		}
	return {
		"path": smoothstep(0.36, 0.64, g.g),
		"turf": m.r,
		"tall": m.g * (1.0 - m.r),
		"heather": g.b,
		"stone": g.a,
		"wet": m.a,
		"water": depth_at(x, z)
	}


var breeze: Array[PackedByteArray] = []


# the wide slow gust: 0 calm, 1 it blows
func front_at(x: float, z: float) -> float:
	read_wind()
	return smoothstep(0.30, 0.70, _wave(0, 128, (x - look.wind.x * time * 7.0) / 330.0, (z - look.wind.z * time * 7.0) / 330.0, 0))


# the wind in the meadow at this place and moment, about -0.6 (calm) to 1.0: small waves of 3 to 5 m that ride on a gust of about 75 m. The same sum as in shaders/sow.glsl
func gust_at(x: float, z: float) -> float:
	read_wind()
	var f := front_at(x, z)
	return (
		(
			(
				(
					_wave(0, 128, (x - look.wind.x * time * 5.5) / 83.0, (z - look.wind.z * time * 5.5) / 83.0) * 0.75
					+ _wave(1, 256, (x - look.wind.x * time * 3.6) / 31.0, (z - look.wind.z * time * 3.6) / 31.0) * 0.45
					- 0.6
				)
				* (0.6 + 0.8 * f)
			)
			+ (f - 0.5) * 0.5
		)
		* look.wind.strength
		* blow
	)


func read_wind() -> void:
	if breeze.is_empty():
		for n: int in [128, 256]:
			var i := Image.load_from_file(ProjectSettings.globalize_path("res://data/noise.png"))
			i.resize(n, n, Image.INTERPOLATE_BILINEAR)
			i.convert(Image.FORMAT_RGBA8)
			breeze.append(i.get_data())


func _wave(k: int, n: int, u: float, v: float, part := 1) -> float:
	u = fposmod(u, 1.0) * n - 0.5
	v = fposmod(v, 1.0) * n - 0.5
	var i := floori(u)
	var j := floori(v)
	u -= i
	v -= j
	var b := breeze[k]
	var a := posmod(i, n) * 4 + part
	var d := (i + 1) % n * 4 + part
	var c := posmod(j, n) * n * 4
	var e := (j + 1) % n * n * 4
	return lerpf(lerpf(b[c + a], b[c + d], u), lerpf(b[e + a], b[e + d], u), v) / 255.0


# ---- loading without holding up the picture. Only behind the loading picture: elsewhere (tests, pictures) all of this happens at once, as if it were not there
var waits := DisplayServer.VSYNC_ENABLED  # what the player chose
var most := 0
const PIECE := 14000  # microseconds of work between two pictures
var loading := false
var since := 0
var added: Array[Node] = []
var held: Array[Node] = []


func breathe() -> void:  # between two pieces of work: lets a picture through when it is time
	if loading and Time.get_ticks_usec() - since > PIECE:
		await frame()


func frame() -> void:
	for n in added:  # what has come in is not complete yet and must not begin to live
		if is_instance_valid(n) and n.is_processing() and not menu.is_ancestor_of(n):
			n.set_process(false)
			held.append(n)
	added.clear()
	if args.has("loading"):
		var from := get_stack().slice(1).filter(func(f: Dictionary) -> bool: return f.function not in ["breathe", "step", "frame"])
		menu.cover.note_gap("%s:%d" % [from[0].source.get_file(), from[0].line] if from else "")
	await get_tree().process_frame
	since = Time.get_ticks_usec()
	menu.cover.note_picture()


func aside(work: Callable) -> Variant:  # work that touches nothing on the screen: on another core meanwhile
	return (await asides([work]))[0]


func asides(works: Array) -> Array:  # several at once, each on a core of its own
	var out := []
	out.resize(works.size())
	if not loading:
		for i in works.size():
			out[i] = works[i].call()
		return out
	var ids := range(works.size()).map(func(i: int) -> int: return WorkerThreadPool.add_task(func() -> void: out[i] = works[i].call()))
	for id: int in ids:
		while not WorkerThreadPool.is_task_completed(id):
			await frame()
		WorkerThreadPool.wait_for_task_completion(id)
	return out


func bring(path: String) -> Resource:  # a large file
	if not loading:
		return load(path)
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await frame()
	return ResourceLoader.load_threaded_get(path)


func pieces_of(space_: int, file: String, small: String) -> Array:  # as many empty ones, if nobody is in that land yet: then lands.gd reads them later
	if lands.at_start(space_):
		return (await bring(file)).get_meta("pieces")
	var none := []
	none.resize(load(file.replace(".res", small + ".res")).get_meta("boxes").size())
	return none


func begin_loading() -> void:
	loading = true
	get_tree().auto_accept_quit = false  # leave() ends the game
	since = Time.get_ticks_usec()
	set_process(false)
	waits = DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)  # waiting for the screen after each piece of work would add seconds
	most = Engine.max_fps
	Engine.max_fps = 60  # while only the other cores work, the card must not race
	PhysicsServer3D.set_active(false)  # nothing moves yet; it would sort the whole land anew at every picture
	get_viewport().disable_3d = true
	get_tree().node_added.connect(came)
	for f: String in [ISLAND + "isle_solid.res", LAND + "range_solid.res"]:
		ResourceLoader.load_threaded_request(f)
	for i in 3:
		for f: String in [[LAND + "ground.res", LAND + "range.res"], [ISLAND + "ground.res", ISLAND + "isle.res"], [SANDS + "ground.res"]][i]:
			if lands.at_start(i):
				ResourceLoader.load_threaded_request(f)


func came(n: Node) -> void:  # a function of its own: "added.append" would not be found again once the list has changed, and would go on collecting forever
	added.append(n)


func end_loading() -> void:
	loading = false
	get_tree().node_added.disconnect(came)
	added.clear()
	for n in held:
		if is_instance_valid(n):
			n.set_process(true)
	held.clear()
	set_process(true)
	DisplayServer.window_set_vsync_mode(waits)
	Engine.max_fps = most
	PhysicsServer3D.set_active(true)
	get_viewport().disable_3d = false


func weigh(n: String) -> void:  # --memory 1: how much memory the game holds before each step of the loading, in MB
	if not args.has("memory"):
		return
	# Linux tells of what kind it is. File: mostly a view of the card's own memory, which is not taken from the computer. Shmem: what the driver keeps
	var kinds := ""
	if FileAccess.file_exists("/proc/self/status"):
		var f := FileAccess.open("/proc/self/status", FileAccess.READ)
		while f and not f.eof_reached():
			var l := f.get_line()
			if l.begins_with("VmRSS") or l.begins_with("Rss"):
				kinds += "%s %d  " % [l.get_slice(":", 0), l.get_slice(":", 1).strip_edges().to_int() / 1000]
			if l.begins_with("RssShmem"):
				break
	var rd := RenderingServer.get_rendering_device()
	var card := rd.get_memory_usage(RenderingDevice.MEMORY_TOTAL) / 1e6 if rd else 0.0
	print("MEMORY %-12s at %5d ms  engine %5.0f  card %5.0f  %s" % [n, Time.get_ticks_msec(), OS.get_static_memory_usage() / 1e6, card, kinds])


func step(n: String) -> void:
	weigh(n)
	if menu and menu.cover:
		menu.cover.step(n)
	await breathe()


func _ready() -> void:
	if DisplayServer.get_name() == "headless":  # nothing is drawn there, so nobody would ever say that a picture is done. Tests of two games without a window need it (skills/net_test.gd)
		get_tree().process_frame.connect(func() -> void: RenderingServer.frame_post_draw.emit())
	if picturing and args.has("views"):  # an unknown one stops the run at once: it would stand idle and hold up everybody else
		var unknown := Array((args.views as String).split(",")).filter(func(w: String) -> bool: return not has_view(w.get_slice("@", 0)))
		if not unknown.is_empty():
			printerr("unknown views: ", ", ".join(unknown))
			set_process(false)
			set_physics_process(false)
			get_tree().quit(2)
			return
	# the loading picture has to be on the screen before the long work begins
	if not picturing:
		menu = Menu.new(self)
		add_child(menu)
		menu.show_cover()
		for i in 3:
			await RenderingServer.frame_post_draw
			if i == 2 and args.has("tour"):
				get_viewport().get_texture().get_image().save_png(args.tour + "/cover.png")
		begin_loading()
	Pictures.less = Quality.LEVELS[args.get("quality", menu.level() if menu else "high")].get("less", 0)  # so nothing is read twice
	var t := Time.get_ticks_msec()
	var body := -1
	if not picturing:  # beside everything else
		pattern = Figure.new()
		body = WorkerThreadPool.add_task(pattern.read.bind("res://assets/figure/character.glb", load("res://shaders/figure.gdshader")))
		rest_ = WorkerThreadPool.add_task(
			func() -> void:
				Ritual.prepare()
				Life.prepare()
		)
	dragon = Dragon.new(self)
	var beast := WorkerThreadPool.add_task(dragon.prepare)
	place_spaces()
	for n: Node in [outer, inner, desert]:  # only walkers glide between two steps of the physics. Lists of many plants must not: when their order changes, each one would fly across to the place of another
		n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for n in ["ground", "sky", "grass", "crag", "crag_wall", "cliff"]:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/%s.gdshader" % n)
		mats[n] = m
	mats.ground.set_shader_parameter("rock", picture("res://data/cliff_near.png"))
	await breathe()
	mats.ground.set_shader_parameter("straw", picture("res://data/straw.png"))
	await breathe()
	mats.ground.set_shader_parameter("pebbles", picture("res://assets/soil_pebbles.png"))
	await breathe()
	mats.ground.set_shader_parameter("soil", picture("res://assets/soil_relief.png"))
	await breathe()
	var hewn := picture("res://data/hewn.png")
	await breathe()
	var grain := picture("res://assets/rocks/normal.png")
	await breathe()
	for m: ShaderMaterial in [mats.crag, mats.crag_wall]:
		m.set_shader_parameter("grain", grain)
		m.set_shader_parameter("hewn", hewn)
		# where rock comes out of the earth it carries the earth's own relief
		m.set_shader_parameter("pebbles", mats.ground.get_shader_parameter("pebbles"))
		m.set_shader_parameter("soil_relief", mats.ground.get_shader_parameter("soil"))
	mats.crag_wall.set_shader_parameter("baked", 0.0)
	mats.cliff.set_shader_parameter("rock", picture("res://data/cliff.png"))
	await breathe()
	mats.cliff.set_shader_parameter("close_rock", mats.ground.get_shader_parameter("rock"))
	mats.cliff.set_shader_parameter("grain", grain)
	mats.cliff_small = mats.cliff.duplicate()
	mats.cliff_small.set_shader_parameter("size", 17.0)
	mats.sky.set_shader_parameter("feathers", picture("res://data/cirrus.png"))
	await breathe()
	mats.sky.set_shader_parameter("galaxy", picture("res://assets/sky/galaxy.webp"))
	await breathe()
	mats.sky.render_priority = -128
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color.BLACK
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.0
	env.environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	add_child(env)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 160
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_split_1 = 0.06
	sun.directional_shadow_split_2 = 0.18
	sun.directional_shadow_split_3 = 0.45
	sun.directional_shadow_blend_splits = true
	sun.shadow_blur = 1.4
	sun.shadow_normal_bias = 1.2
	add_child(sun)
	var s := Vector3(place.sun[0], place.sun[1], place.sun[2])
	sun.look_at_from_position(s * 10, Vector3.ZERO)
	var sheet := MeshInstance3D.new()
	sky = sheet
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	sheet.mesh = q
	sheet.material_override = mats.sky
	sheet.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sheet)
	for i in 2:
		await step("ground")
		var grounds := []
		for piece: Mesh in await pieces_of(i, [LAND, ISLAND][i] + "ground.res", "_where"):
			await breathe()
			var e := MeshInstance3D.new()
			e.mesh = piece
			e.material_override = mats.ground
			e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			[outer, inner][i].add_child(e)
			grounds.append(e)
		lands.add(i, [LAND, ISLAND][i] + "ground.res", grounds)
	if picturing or args.has("tour") or args.has("rite") or args.has("words") or args.has("quest-tour") or args.has("devtest") or args.has("life") or args.has("hom") or args.has("skills"):
		get_window().unfocusable = true
		get_window().mouse_passthrough = true
	if args.get("town", "1") != "0":  # --town 0: the land without its town, to compare
		var all := homes()
		await step("town")
		town = await Settle.begin_slowly(self, outer, all.houses, all.paths)  # its houses are put together beside all that follows
	if not args.has("bare"):
		meadow = Meadow.new()
		add_child(meadow)
		await step("meadow")
		meadow.setup(mats.grass, place, noise, sheets.slice(0, 2))  # none is sown in the desert
	if not args.has("empty"):
		things = Things.new()
		things.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(things)
		await step("things")
		await things.setup(self)
	await step("cliffs")
	cliffs()
	await step("stones")
	await stones()
	await step("storm")
	storm = Storm.new(self)
	add_child(storm)
	await step("village")
	village = Village.new(self)
	inner.add_child(village)
	await breathe()
	village.setup()
	await step("flora")
	flora = Flora.new(self)
	inner.add_child(flora)
	await breathe()
	flora.setup()
	weigh("dragon")
	await breathe()
	while loading and not WorkerThreadPool.is_task_completed(beast):
		await frame()
	WorkerThreadPool.wait_for_task_completion(beast)
	outer.add_child(dragon)
	await breathe()
	dragon.setup()
	weigh("town finish")
	await breathe()
	if town:
		town.finish()
		town.kit.put_away()
	weigh("dune")
	await breathe()
	dune = Dune.new(self)
	desert.add_child(dune)
	await breathe()
	await dune.setup()
	weigh("dune done")
	await breathe()
	apply(look, look_red)
	print("place ready in %d ms" % (Time.get_ticks_msec() - t))
	if args.has("dragon"):
		set_meta("test", load("res://dragon/test.gd").new())
		get_meta("test").run(self)
	elif args.has("pics"):
		pictures()
	elif args.has("measure"):
		measure()
	else:
		var a := Time.get_ticks_msec()
		await breathe()
		quality(args.get("quality", menu.level()))
		await step("solids")
		await read_maps()
		await things.solids()
		weigh("solids done")
		await step("walker")
		walker = Walker.new()
		add_child(walker)
		walker.setup(self, Vector3(0, ground_at(0, 0) + 0.05, 0))
		weigh("walker done")
		walker.stepped.connect(dune.step)
		if meadow:
			meadow.camera = walker.cam
		# the sound designer's part
		if ResourceLoader.exists("res://sounds.gd"):
			add_child(load("res://sounds.gd").new(self))
			add_child(load("res://storm_wind.gd").new(self))  # after it: it plays through its bus
			menu.loudness(0.0)
		while not WorkerThreadPool.is_task_completed(body):
			await frame()
		WorkerThreadPool.wait_for_task_completion(body)
		pattern.dress()
		await breathe()
		together()
		me = Me.new(walker, pattern)
		weigh("me done")
		walker.add_child(me)
		while not WorkerThreadPool.is_task_completed(rest_):
			await frame()
		WorkerThreadPool.wait_for_task_completion(rest_)
		ritual = Ritual.new(self)
		weigh("ritual")
		add_child(ritual)
		await breathe()
		words = Words.new(self)
		add_child(words)
		await breathe()
		life = Life.new(self)
		add_child(life)
		await breathe()
		craft = Craft.new(self)
		add_child(craft)
		await breathe()
		hom = Hom.new(self)
		add_child(hom)
		skills = Skills.new(self)
		add_child(skills)
		await breathe()
		quest()
		weigh("quest done")
		var b := Time.get_ticks_msec()
		await step("warm")
		end_loading()
		await warm()
		lands.begin()
		if args.has("memory"):
			for i in 60:
				await get_tree().process_frame
		weigh("ready")
		if args.has("memory"):
			print("NODES %d, objects %d" % [get_tree().get_node_count(), Performance.get_monitor(Performance.OBJECT_COUNT)])
			load("res://dev/holds.gd").new().tell(get_tree().root)
			var card: RefCounted = load("res://dev/card.gd").new()
			for d: Dictionary in sheets:
				for n: String in d:
					card.picture(d[n], "maps of the lands", n)
			card.tell(get_tree().root)
		print("ready to walk after %d ms more, once round %d ms" % [b - a, Time.get_ticks_msec() - b])
		time = 0.0
		if args.has("loading"):
			menu.cover.report()
			get_tree().create_timer(9.0).timeout.connect(leave)
		menu.begin()
		dev = Dev.new(self)  # F1: the tool for developers
		add_child(dev)
		if args.has("tour"):
			walker.begin()
			tour()
		elif args.has("rite"):
			set_meta("test", load("res://ritual/test.gd").new())
			get_meta("test").run(self)
		elif args.has("words"):
			set_meta("test", load("res://words/test.gd").new())
			get_meta("test").run(self)
		elif args.has("life"):
			set_meta("test", load("res://life/test.gd").new())
			get_meta("test").run(self)
		elif args.has("hom"):
			set_meta("test", load("res://hom/share_test.gd" if args.has("as") else "res://hom/test.gd").new())
			get_meta("test").run(self)
		elif args.has("skills"):
			set_meta("test", load("res://skills/play_test.gd").new())
			get_meta("test").run(self)
		elif args.has("devtest"):
			set_meta("test", load("res://dev/test.gd").new())
			get_meta("test").run(self)
		elif args.has("meet"):
			set_meta("test", load("res://net/meet.gd").new())
			get_meta("test").run(self)
		elif args.has("quest-tour") and remembrance:
			set_meta("test", load("res://remembrance/test_base.gd").Tour.new())
			get_meta("test").run(self)
		else:
			menu.show_home()
			if args.has("dev"):
				play()
				if args.dev != "1" and dev.allowed:
					dev.many(args.dev)
		set_meta("home", true)


func homes() -> Dictionary:  # which houses stand where, and the paths between them. town/test.gd has others
	return read(Settle.LIST)


var rest_ := -1


func _exit_tree() -> void:
	if pattern:
		pattern.free()


var going := false


# The end, from the menu and from the button of the window. What still sounds when the engine stops is never given back, so silence comes first
func leave() -> void:
	if going:
		return
	going = true
	process_mode = Node.PROCESS_MODE_DISABLED  # nobody begins a new sound
	for p: Node in find_children("*", "", true, false):
		if p is AudioStreamPlayer or p is AudioStreamPlayer2D or p is AudioStreamPlayer3D:
			p.stop()
	await get_tree().create_timer(0.15).timeout
	get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		leave()


func quest() -> void:  # whatever is wrong with it, the rest of the game stays whole
	var made := load("res://remembrance/quest.gd") as GDScript
	var why: String = "quest.gd cannot be read" if made == null or not made.can_instantiate() else made.fault()
	if why != "":
		push_warning("The quest Remembrance is left out: %s." % why)
		return
	remembrance = made.new(self, args.get("quest-save", ""), args.get("quest", ""))
	add_child(remembrance)
	bans.listen()


func together() -> void:  # everything for playing with others, see net/session.gd
	net = Session.new()
	net.name = "Session"
	add_child(net)
	friends = Friends.new(self, net)
	add_child(friends)
	voice = Voice.new(net, friends, func() -> Vector3: return walker.cam.position)
	add_child(voice)
	bans = Bans.new(self)
	panel = Panel_.new(self, net, friends, voice)
	add_child(panel)
	net.clock = func() -> Array: return [time, day.ahead]
	net.pose = func() -> Array:
		return [
			walker.position,
			walker.turn,
			Vector2(walker.velocity.x, walker.velocity.z).length(),
			voice.flags() | (0 if walker.is_on_floor() else 4),
			ritual.state() if ritual else Vector3.ZERO,
			words.state() if words else 0.0,
			life.tells() if life else 100,
			craft.held.tells() if craft else Vector3.ZERO
		]
	# everybody has the time of the host: the same sun, the same gusts
	net.clocked.connect(
		func(t: float, a: float) -> void:
			late = t - time
			behind = a - day.ahead
			if absf(late) > 1.5:
				time = t
				late = 0.0
				day.ahead = a
				behind = 0.0
	)
	net.changed.connect(enter)
	net.ended.connect(func(why: String) -> void: menu.show_home(why))


var late := 0.0
var behind := 0.0
var was := "alone"


func enter() -> void:  # we have come into the world of another
	if net.state == "visiting" and was != "visiting":
		play(net.me)
	was = net.state


func stand(id: int) -> void:  # at the starting place, guests round the host. Also whoever wakes up after death (life/life.gd)
	var a := id * 2.4
	var r := 0.0 if id == 1 else 1.3 + 0.12 * (id % 12)
	var x := cos(a) * r
	var z := sin(a) * r
	if args.get("at", "") == "shard":  # to try the ritual without the long way up
		x += storm.heart.x
		z += storm.heart.z + 14.0
	if remembrance and remembrance.start().is_finite():  # --quest
		x += remembrance.start().x
		z += remembrance.start().z
	if walker.rides:
		walker.rides.let_go()
	walker.velocity = Vector3.ZERO
	walker.position = Vector3(x, ground_at(x, z) + 0.05, z)
	walker.step_y = walker.position.y
	walker.turn = 0.0
	walker.tilt = 0.0
	walker.thrown = 0.0
	walker.reset_physics_interpolation()


func play(id := 1) -> void:
	if skills:
		skills.forget()
	stand(id)
	if id == 1:
		time = 0.0
		day.ahead = 0.0
		if ritual:
			ritual.again()
		if hom:
			hom.lay()
	elif hom:
		hom.lay(false)
	if dragon:
		dragon.visits.forget()
	if words:
		words.forget()
	if life:
		life.forget()
	menu.away()
	walker.begin()


# looks round once behind the loading picture: whatever the graphics driver still has to prepare is prepared now and not on the first steps. The menu and the line with the keys too
func warm() -> void:
	menu.build()
	menu.page.visible = true
	walker.shown = 3.0
	var far := []
	if menu.first_time():  # on a chip that has never drawn this place: everything once, however far off it is
		for n: GeometryInstance3D in things.find_children("*", "GeometryInstance3D", true, false):
			if n.visible and n.visibility_range_begin + n.visibility_range_end > 0.0:
				far.append([n, n.visibility_range_begin, n.visibility_range_end])
				n.visibility_range_begin = 0.0
				n.visibility_range_end = 0.0
	for i in 16:
		walker.turn = i * TAU / 8.0
		walker.tilt = 0.05 if i < 8 else -0.7
		await RenderingServer.frame_post_draw
		if i == 7:
			for q: Array in far:
				q[0].visibility_range_begin = q[1]
				q[0].visibility_range_end = q[2]
	# the red land and the island as well, or the step through the fog would stop for a moment
	var home := walker.position
	walker.set_physics_process(false)
	var stops := [
		[354.0, -168.0],
		[OUT.x - 14.0, -150.0],
		[OUT.x + 4.0, -430.0],
		[red.fog[0], red.fog[1] - 126.0],
		[red.places[1][0], red.places[1][1]]
	]
	for p: Array in [sands.stand, [sands.villages.oasis.x, sands.villages.oasis.z]]:
		stops.append([p[0] + DESERT.x, p[1] + DESERT.z])
	for x: Array in stops:
		walker.position = Vector3(x[0], ground_at(x[0], x[1]) + 0.1, x[1])
		walker.reset_physics_interpolation()
		for i in 6:
			walker.turn = i * TAU / 6.0
			await RenderingServer.frame_post_draw
	# and the light of the ritual in all its moments
	walker.position = Vector3(storm.heart.x, ground_at(storm.heart.x, storm.heart.z + 7.0) + 0.1, storm.heart.z + 7.0)
	walker.reset_physics_interpolation()
	walker.turn = 0.0
	me.pose = "draw"
	for x: float in [0.0, 0.5, 1.6, 5.0, 8.5, 11.0, 11.7, 13.0]:
		ritual.t = x + ritual.LIGHT if x > 0.0 else 0.0
		await RenderingServer.frame_post_draw
	ritual.t = 0.0
	await words.warm()
	await skills.warm()
	await life.warm()
	await hom.warm()
	await craft.warm()
	if remembrance:
		await remembrance.warm()
	walker.position = home
	walker.reset_physics_interpolation()
	walker.set_physics_process(true)
	menu.page.visible = false
	walker.turn = 0.0
	walker.tilt = 0.0
	for i in 3:
		await RenderingServer.frame_post_draw


func cliffs() -> void:
	var f := FileAccess.open(LAND + "cliffs.bin", FileAccess.READ)
	for i in f.get_32():
		var n := f.get_buffer(8).get_string_from_ascii()
		var c := f.get_32()
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		var v := f.get_buffer(c * 12).to_vector3_array()
		var nr := f.get_buffer(c * 12).to_vector3_array()
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = nr
		a[Mesh.ARRAY_TEX_UV] = f.get_buffer(c * 8).to_vector2_array()
		var kind := f.get_buffer(c * 4).to_float32_array()
		var col := PackedColorArray()
		col.resize(c)
		for k in c:
			col[k] = Color(kind[k], 0, 0)
		a[Mesh.ARRAY_COLOR] = col
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var e := MeshInstance3D.new()
		e.name = "cliff_" + n
		e.mesh = m
		e.material_override = mats.ground if n.begins_with("turf") else rock_of(n)
		outer.add_child(e)


func rock_of(n: String) -> Material:  # slabs: the great stones that lean away from the shard
	return mats.crag_wall if n.begins_with("slab") else mats.cliff_small if n == "knob" else mats.cliff


var lands := Lands.new(self)  # what of the lands lies on the graphics card
var firm := []  # what one cannot walk through of it (firm.gd)


func stones() -> void:  # the sculpted rock: the island (land/red/sculpt.py), and the range outside (land/red/range.py)
	await stone(ISLAND + "isle.res", inner)
	await stone(LAND + "range.res", ranges)


func stone(file: String, into: Node3D) -> void:
	var r: Resource = await bring(file.replace(".res", "_solid.res"))
	var names: Array = r.get_meta("names")
	var boxes: Array = r.get_meta("boxes")
	var pieces := await pieces_of(1 if into == inner else 0, file, "_solid")
	if not picturing:
		var works := []
		var solid: Array = r.get_meta("solid")
		for i in names.size():
			var faces: PackedVector3Array = solid[i]
			if not names[i].begins_with("root") and not faces.is_empty():
				works.append(Firm.pack.bind(faces, boxes[i], into.position))
		firm.append_array(await asides(works))
	var rocks := []
	for i in names.size():
		await breathe()
		var e := MeshInstance3D.new()
		rocks.append(e)
		e.name = "crag_" + names[i]
		e.mesh = pieces[i]
		e.material_override = mats.crag
		e.lod_bias = 0.33  # with more, most triangles of the red rock are smaller than a pixel: 0.4 ms for nothing one can see
		if names[i].begins_with("root"):
			e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var c: Vector3 = boxes[i].get_center() + into.position
			if Vector2(c.x - red.isle.middle[0], c.z - red.isle.middle[1]).length() < 440.0:
				deep_down.append(e)
		into.add_child(e)
	lands.add(1 if into == inner else 0, file, rocks)


# ---- the four spaces: the land outside, the island in the clouds, the desert, and the sanctuary beneath its sand. They lie in one and the same world, far apart; one never sees or meets the other.
# Which one a place belongs to follows from the place alone. In the crack, where the fog is so dense that nobody sees anything, through() moves whoever walks there from one to the other;
# in the same way in the dust of the two arches between highland and desert, and in the dark door under the solar seal (remembrance/desert.gd).
const OUT := Vector3(2048, 0, 0)  # here the middle of the red land lies outside (AT in land/red/plain.py)
const IN := Vector3(0, 0, -2048)  # and here the island
const LINE := -1900.0  # smaller z: the space of the island
const DESERT := Vector3(0, 0, 4096)  # and here the desert
const BORDER := 2600.0  # greater z: the space of the desert
const SANCTUARY := Vector3(0, 0, 12288)  # and the rooms of Remembrance (remembrance/sanctuary.gd): no land, no sky, no wind; its floor is at 0. Only the kingdom has a sky, see golden_at()
const VAULT_LINE := 9000.0  # greater z: the space of the sanctuary
const VAULT := {"x": -1024.0, "z": 11264.0, "s": 1.0, "nx": 2048.0, "nz": 2048.0}  # how far one could walk there, like the maps of the others
const ARENA_LINE := 14336.0  # greater z: the arenas of the skill Dominion (skills/arena.gd), one beside the other in x. Each is a space of its own: 4, 5, 6 ...
const ARENAS := {"x": -4096.0, "z": 14848.0, "s": 1.0, "nx": 8192.0, "nz": 1024.0}
const ARENA_WIDE := 1024.0  # metres from the middle of one to that of the next
const DRY := {"x": 0.0, "z": 12288.0, "rx": 1.0, "rz": 1.0, "level": -100.0}
const ROCK := 2  # collision layer; 1: the ground
const THINGS := 4  # and this one: what one can carry (hom/goods.gd, LAYER)
var outer := Node3D.new()
var inner := Node3D.new()
var desert := Node3D.new()
var ranges := Node3D.new()  # the range outside
var sky: MeshInstance3D
var inside := false  # on the island
var space := 0  # where the eye is: 0 outside, 1 on the island, 2 in the desert, 3 in the sanctuary, from ARENA on in one of the arenas
var golden := false  # and in the sanctuary: is it in the kingdom remembered? There, and only there, the space has a sky and a day of its own


func place_spaces() -> void:
	inner.position = IN
	ranges.position = OUT
	outer.add_child(ranges)
	add_child(outer)
	add_child(inner)
	desert.position = DESERT
	add_child(desert)


var deep_down: Array[MeshInstance3D] = []  # the middle of the underside: nobody who stands on the island can see it


func within(p: Vector3) -> bool:
	return p.z < LINE


const ARENA := 4  # the number of the first arena among the spaces


func space_at(p: Vector3) -> int:
	if p.z > ARENA_LINE:
		return ARENA + clampi(floori((p.x - ARENAS.x) / ARENA_WIDE), 0, int(ARENAS.nx / ARENA_WIDE) - 1)
	return 1 if p.z < LINE else 3 if p.z > VAULT_LINE else 2 if p.z > BORDER else 0


func arena_at(place_: int) -> Vector3:  # the middle of its floor
	return Vector3(ARENAS.x + ARENA_WIDE * (place_ + 0.5), 0.0, ARENAS.z + ARENAS.nz * 0.5)


func golden_at(p: Vector3) -> bool:  # the kingdom remembered (remembrance/kingdom.gd) lies beside the rooms, far off in x
	return p.z > VAULT_LINE and p.z < ARENA_LINE and p.x > SANCTUARY.x + 100.0


func city() -> Node3D:  # the part of the quest that knows its ground; null: there is no quest
	return remembrance.get_node_or_null(^"kingdom") if remembrance else null


# Can one player see and hear another? Nobody sees into another space, and in the sanctuary everybody meets only those of the own run
func meets(id: int, there: Vector3, here: Vector3) -> bool:
	var k := space_at(there)
	return k == space_at(here) and (k != 3 or remembrance != null and remembrance.with_me(id))


func felt_at(p: Vector3) -> int:  # the layers a walker feels: the land, what stands on it, and the things that lie there; in the box of the stair under the seal no land
	return (ROCK if remembrance and remembrance.below(p) else 1 | ROCK) | THINGS


func gate_way(p: Vector3) -> Vector3:  # through the arch of the desert, or back. The step happens a little behind the middle, so that nobody is sent back at once
	var here := space_at(p)
	if here != 0 and here != 2:
		return p
	var g := gates[here / 2]
	if absf(p.x - g.x) > 9.0 or absf(p.z - g.z) > 9.0 or p.y > g.y + 9.0:
		return p
	var q := Vector2(p.x - g.x, p.z - g.z).rotated(g.turn)  # x to the right, y towards whoever comes into the desert
	var on := -q.y if here == 0 else q.y
	if on < 0.5 or on > 6.0 or absf(q.x) > 4.3:
		return p
	var to := gates[1 - here / 2]
	q = q.rotated(-to.turn)
	return Vector3(to.x + q.x, 0, to.z + q.y) + Vector3.UP * (ground_at(to.x + q.x, to.z + q.y) + p.y - ground_at(p.x, p.z))


func turned(from: Vector3, to: Vector3) -> float:  # how far one is turned by such a step
	var a := space_at(from)
	var b := space_at(to)
	return gates[b / 2].turn - gates[a / 2].turn if a != b and a in [0, 2] and b in [0, 2] else 0.0


func through(p: Vector3) -> Vector3:  # where one is after a step: the same place, or the one that belongs to it in the other space
	if remembrance:
		var down: Vector3 = remembrance.through(p)
		if down != p:
			return down
	if p.z > VAULT_LINE:
		return p
	var f: float = red.fog[1]
	if within(p):
		var free := absf(p.x - crack_at(p.z)) < 11.0  # no wider than the crack is free to walk: beside it is only the edge of the island
		return p + OUT - IN if p.z > f + 0.5 and p.z < f + 60.0 and free and p.y > red.low - 3.0 else p
	var other := gate_way(p)
	if other != p:
		return other
	var q := p + IN - OUT
	return q if q.z < f - 0.5 and q.z > f - 31.0 and absf(q.x - crack_at(q.z)) < 14.0 else p


func middle_at(p: Vector3) -> float:  # x of the middle of the crack, in the space where p is
	return crack_at(p.z) if within(p) else crack_at(p.z + IN.z - OUT.z) + OUT.x - IN.x


var crack := PackedVector2Array()


func crack_at(z: float) -> float:  # x of the middle of the crack, in the space of the island; it bends
	if crack.is_empty():
		for q: Array in red.path:
			if q[1] < red.fog[1] + 74.0 and q[1] > red.fog[1] - 40.0:
				crack.append(Vector2(q[0], q[1]))
	for i in range(1, crack.size()):
		if crack[i].y <= z:
			return remap(z, crack[i - 1].y, crack[i].y, crack[i - 1].x, crack[i].x)
	return crack[-1].x


func open_land() -> Vector4:  # like spread(), for the kingdom, which has no map of its own: all of it lies on one bare place of the desert, where no hill ever stands in the way of the sun
	const FAR := 1e7
	return Vector4(-0.488 * FAR, SANCTUARY.z - 0.684 * FAR, 1.0 / FAR, 1.0 / FAR)


func enter_space(eye: Vector3, now := false) -> void:
	if not deep_down.is_empty():
		var off := Vector2(eye.x - red.isle.middle[0], eye.z - red.isle.middle[1]).length() > 650.0 or eye.y < 0.0
		if off != deep_down[0].visible:
			for e in deep_down:
				e.visible = off
	var k := space_at(eye)
	var bright := golden_at(eye)
	if k == space and not now:
		if bright != golden:  # from the rooms into the kingdom or back: nothing changes but the sky
			golden = bright
			sky.visible = golden
			RenderingServer.global_shader_parameter_set("fine_map", open_land() if golden else spread(sands.fine))
		return
	space = k
	lands.now(k)
	golden = bright
	var i := k == 1
	inside = i
	outer.visible = k == 0
	inner.visible = i
	desert.visible = k == 2
	if things:
		things.outer.visible = k == 0
		things.inner.visible = i
	sky.visible = k < 3 or golden  # an arena has one of its own
	var set := RenderingServer.global_shader_parameter_set
	var m: Array = red.isle.middle
	set.call("isle_set", Vector4(m[0], m[1], 640.0, 1.0 if i else 0.0))
	var maps_of := mini(k, 2)  # the sanctuary and the arenas have none of their own
	var under := laid if k >= ARENA else 2 if k >= 2 else 0  # in an arena nothing of the land is seen, so everything stays laid as it is: to and fro costs nothing. The island has names of its own (LAND() in shaders/place.gdshaderinc), so only the desert is laid over the outside
	if under != laid:  # handing over a map makes the engine look at every material that uses it
		laid = under
		for n: String in sheets[under]:
			set.call(n, sheets[under][n])
	var g: Dictionary = [place, red, sands][maps_of].fine
	set.call("fine_map", open_land() if golden else spread(g))
	var arch: Dictionary = gates[maps_of / 2]
	set.call("dune_gate", Vector4(arch.x, arch.y + 2.7, arch.z, 0.0 if i or k >= 3 else 1.0))
	if meadow:
		meadow.enter(k, g)
	storm.enter(OUT - IN if not i else Vector3.ZERO)


var tops := PackedFloat32Array()


func top_at(x: float, z: float) -> float:  # the highest thing over a place of the island, stone or earth
	var g: Dictionary = red.isle
	if tops.is_empty():
		tops = FileAccess.get_file_as_bytes(ISLAND + "isle_top.f32").to_float32_array()
	var i := roundi((x - g.x) / g.s)
	var j := roundi((z - g.z) / g.s)
	if i < 0 or j < 0 or i >= int(g.nx) or j >= int(g.nz):
		return ground_at(x, z)
	return tops[j * int(g.nx) + i]


func apply(l: Dictionary, r: Dictionary) -> void:  # hands the values of look.json and look_red.json to the shaders
	# the engine does not convert shared colors
	look = l
	look_red = r
	for p: String in mats:  # a material takes the section with its own name, or with the part before the "_"
		if p == "sky":
			continue
		var part := p if r.has(p) else p.get_slice("_", 0)
		if part == "crag":  # only in the red land
			dress(p, r.crag)
			continue
		dress(p, l.get(part, {}))
		if part in ["ground", "grass", "stone", "heather", "juniper"]:  # these grow and lie in both, see red_at() in the shaders
			dress(p, r[part], "red_")
	for p: String in ["crag", "crag_wall", "building"]:  # the same earth on rock, walls and ground
		for k: String in ["dirt", "dirt_dark", "stone"] if mats.has(p) else []:
			mats[p].set_shader_parameter(k, Color(r.ground[k]))
	storm.apply(r)
	flora.apply(r)
	dune.apply(look_dune)
	day = Day.new(self)
	day.tell(time)


func dress(p: String, values: Dictionary, before := "") -> void:
	for k: String in values:
		var v: Variant = values[k]
		if v is String:
			v = Color(v)
		elif v is Array:
			v = Vector2(v[0], v[1]) if v.size() == 2 else Vector3(v[0], v[1], v[2]) if v.size() == 3 else Vector4(v[0], v[1], v[2], v[3])
		mats[p].set_shader_parameter(before + k, v)


var level := "high"


func quality(n: String, v: Viewport = get_viewport()) -> void:
	level = n
	var q: Dictionary = Quality.LEVELS[n]
	# --change "scale=0.7&bold=1.2": other values for a test
	if args.has("change"):
		q = q.duplicate()
		for t in (args.change as String).split("&"):
			q[t.get_slice("=", 0)] = str_to_var(t.get_slice("=", 1).replace(";", ","))
	Quality.put(self, v, q)
	if town:
		# leaving out what stands behind the walls of the houses (town.gd, erect) costs more than it saves, in the town as well; --hide-behind 1 to measure it again
		v.use_occlusion_culling = args.has("hide-behind")
		town.reach(1.0 if n == "high" else 0.8)


func _process(dt: float) -> void:
	lands.tick()
	Pictures.tick()
	# T: time runs faster, to see the day go by
	time += 0.0 if picturing else dt
	if walker and day and walker.key(KEY_T) > 0.0 and (net == null or net.state != "visiting"):
		day.ahead += dt * (float(args.get("fast", "40")) - 1.0)
	if late != 0.0 or behind != 0.0:
		var k := 1.0 - exp(-dt * 4.0)
		time += late * k
		late -= late * k
		day.ahead += behind * k
		behind -= behind * k
	if day:
		day.tell(time)
		if space >= ARENA and skills:
			skills.arena.lights()
	var blows: float = look.wind.strength * blow
	RenderingServer.global_shader_parameter_set("wind", Vector4(look.wind.x, look.wind.z, blows, time))
	if meadow:
		meadow.wind = Vector4(look.wind.x, look.wind.z, blows, time)
		if walker:
			meadow.player = Vector2(walker.cam.position.x, walker.cam.position.z)
			moved(walker.cam.position)
	if town_hands:
		town_hands.visible = space == 0
		if space != 0:
			walker.at_hand = false
	if town and day and space == 0:
		var feet: Array[Vector3] = []
		if walker:
			feet.append(walker.position)
			if town_hands == null:
				town_hands = TownHands.new(self, town)
				add_child(town_hands)
			town_hands.tick(dt)
		town.tick(dt, seen, feet)


func stage() -> Array:  # a hidden full-size picture with its own camera
	var v := SubViewport.new()
	var wh := (args.get("size", "1920x1080") as String).split("x")
	v.size = Vector2i(int(wh[0]), int(wh[1]))
	v.msaa_3d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	v.positional_shadow_atlas_size = 0
	add_child(v)
	get_viewport().disable_3d = true
	var cam := Camera3D.new()
	cam.fov = 70
	cam.near = 0.08
	cam.far = 20000
	v.add_child(cam)
	cam.current = true
	time = float(args.get("time", "7.0"))
	if meadow:
		meadow.camera = cam
	quality(args.get("quality", "high"), v)
	return [v, cam]


func parts(which: String) -> Array:  # everything that is drawn with one shader: ground, cliff, stone, heather, leaves, water ...
	return find_children("*", "GeometryInstance3D", true, false).filter(
		func(n: GeometryInstance3D) -> bool:
			return (
				(
					n.material_override is ShaderMaterial
					and n.material_override.shader.resource_path.get_file().get_basename().begins_with(which)
				)
				or which == "core" and n.material_override is StandardMaterial3D
			)
	)


# ./launch --measure 1 [--views a,b] [--frames 40] [--quality low] [--sweep "all,-meadow,low,low&scale=0.7"]: milliseconds on the graphics card at 1920 x 1080. A sweep hides parts (-) or changes values of quality.gd (; instead of a comma in lists)
func measure() -> void:
	var s := stage()
	var v: SubViewport = s[0]
	var cam: Camera3D = s[1]
	var id := v.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(id, true)
	if args.has("hills"):
		await hills(v, cam)
		return
	if args.has("versus"):
		await versus(cam, id)
		return
	var many := int(args.get("frames", "150"))
	if args.has("passes") and EngineDebugger.has_profiler("visual"):
		EngineDebugger.profiler_enable("visual", true)
	for test in (args.get("sweep", "all") as String).strip_edges().split(","):
		var hidden := []
		var q: Dictionary = Quality.LEVELS[args.get("quality", "high")].duplicate()
		for t in test.split("&"):
			if Quality.LEVELS.has(t):
				q = Quality.LEVELS[t].duplicate()
			elif "=" in t:
				q[t.get_slice("=", 0)] = str_to_var(t.get_slice("=", 1).replace(";", ","))
		Quality.put(self, v, q)
		for t in test.split("&"):
			if t == "-meadow":
				meadow.visible = false
				hidden.append(meadow)
				for i in meadow.shown:
					RenderingServer.instance_set_visible(i, false)
			elif t.begins_with("-"):
				for n: Node3D in parts(t.substr(1)):
					if n.visible:
						n.visible = false
						hidden.append(n)
		for n in (args.views as String).split(",") if args.has("views") else ["start", "grass", "left", "right", "back", "pond"]:
			var a: Array = view(n)
			cam.position = Vector3(a[0], ground_at(a[0], a[1]) + a[2], a[1])
			cam.rotation_degrees = Vector3(a[4], a[3], 0)
			moved(cam.position)
			storm.look(cam.position)
			time += 1.0
			for i in mini(30, many):
				await RenderingServer.frame_post_draw
			var g := []
			var c := 0.0
			var began := Time.get_ticks_usec()
			for i in many:
				await RenderingServer.frame_post_draw
				g.append(RenderingServer.viewport_get_measured_render_time_gpu(id))
				c += RenderingServer.viewport_get_measured_render_time_cpu(id)
			var real := (Time.get_ticks_usec() - began) / 1000.0 / many
			var rd := RenderingServer.get_rendering_device()
			var sow := 0.0
			var from := 0
			for i in rd.get_captured_timestamps_count():
				if rd.get_captured_timestamp_name(i) == "sow a":
					from = rd.get_captured_timestamp_gpu_time(i)
				if rd.get_captured_timestamp_name(i) == "sow b":
					sow = (rd.get_captured_timestamp_gpu_time(i) - from) / 1e6
			if args.has("passes"):  # what the card does one after the other, everything over 0.05 ms. Only the engine's own -d names the steps
				var steps := ""
				for i in range(1, rd.get_captured_timestamps_count()):
					var ms := (rd.get_captured_timestamp_gpu_time(i) - rd.get_captured_timestamp_gpu_time(i - 1)) / 1e6
					if ms > 0.05:
						steps += "  %s %.2f" % [rd.get_captured_timestamp_name(i - 1), ms]
				print(steps)
			g.sort()
			print(
				(
					"%-16s %-7s one every %5.2f ms: card %5.2f (slow tenth %5.2f) + sowing %.2f, processor %.2f ms, %d calls, %.2f million triangles, blades %s"
					% [
						test,
						n,
						real,
						g[many / 2],
						g[many * 9 / 10],
						sow,
						c / many,
						RenderingServer.viewport_get_render_info(
							id, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME
						),
						(
							RenderingServer.viewport_get_render_info(
								id,
								RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,
								RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME
							)
							/ 1e6
						),
						meadow.count() if meadow else []
					]
				)
			)
		for n: Variant in hidden:
			if not is_instance_valid(n):  # a part of a house that has been set up anew since
				continue
			n.visible = true
			if n == meadow:
				for i in meadow.shown:
					RenderingServer.instance_set_visible(i, true)
	get_tree().quit()


# ./launch --measure 1 --versus "shaders,try/a" --views start,red_plain [--rounds 8]: is a rewritten shader faster? Folders with other versions of shaders/, which take turns at the same place and moment.
# The difference to the first folder is taken within each round, so a card that grows warm or slow does not count as a gain
func versus(cam: Camera3D, id: RID) -> void:
	var names := (args.versus as String).split(",")
	var looks: Array[ShaderMaterial] = []
	for m: Material in mats.values():
		if m is ShaderMaterial:
			looks.append(m)
	for n: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		if n.material_override is ShaderMaterial and not looks.has(n.material_override):
			looks.append(n.material_override)
	looks = looks.filter(func(m: ShaderMaterial) -> bool: return m.shader.resource_path.begins_with("res://shaders/"))
	var files := looks.map(func(m: ShaderMaterial) -> String: return m.shader.resource_path.get_file())
	var kept := {}  # every version stays loaded, so that no round compiles anything
	for n in (args.get("views", "start") as String).split(","):
		var a: Array = view(n)
		cam.position = Vector3(a[0], ground_at(a[0], a[1]) + a[2], a[1])
		cam.rotation_degrees = Vector3(a[4], a[3], 0)
		moved(cam.position)
		storm.look(cam.position)
		var took := names.duplicate() as Array
		var blades := {}
		var sown := {}
		for i in names.size():
			took[i] = []
		for r in int(args.get("rounds", "8")) + 1:
			for i in names.size():
				if meadow:
					meadow.hills = 0.0 if "&open" in names[i] else 1.0
				for k in looks.size():
					var path := "res://%s/%s" % [names[i].get_slice("&", 0), files[k]]
					if not kept.has(path):
						kept[path] = load(path) if ResourceLoader.exists(path) else load("res://shaders/" + files[k])
					looks[k].shader = kept[path]
				for f in (
					25
					if r > 0
					else (
						300
						if (
							took[0].is_empty()
							and kept.size() <= looks.size() * names.size()
							and n == (args.views as String).get_slice(",", 0)
						)
						else 60
					)
				):
					await RenderingServer.frame_post_draw
				var g := []
				for f in 50:
					await RenderingServer.frame_post_draw
					g.append(RenderingServer.viewport_get_measured_render_time_gpu(id))
				g.sort()
				var rd := RenderingServer.get_rendering_device()
				var began := 0
				for c in rd.get_captured_timestamps_count():  # sowing the meadow is not in the time of the viewport
					if rd.get_captured_timestamp_name(c) == "sow a":
						began = rd.get_captured_timestamp_gpu_time(c)
					if rd.get_captured_timestamp_name(c) == "sow b":
						sown[i] = sown.get(i, []) + [(rd.get_captured_timestamp_gpu_time(c) - began) / 1e6]
				if r > 0:
					took[i].append(g[25])
				else:
					blades[i] = meadow.count() if meadow else []
		for i in names.size():
			sown[i].sort()
			var less := []
			for r in took[i].size():
				less.append(took[0][r] - took[i][r])
			var all: Array = took[i].duplicate()
			all.sort()
			less.sort()
			var h: int = less.size() / 2
			print(
				(
					"%-12s %-14s card %5.2f ms, saves %5.2f (rounds %5.2f to %5.2f), sowing %.3f, blades %s"
					% [n, names[i], all[h], less[h], less[0], less[-1], sown[i][sown[i].size() / 2], blades[i]]
				)
			)
	get_tree().quit()


# ./launch --measure 1 --hills 200 [--seed 1]: does the meadow ever leave out a blade that one could see? Random places on both lands, standing and jumping, each with and without hidden() in sow.glsl. Must say: 0 places differ
func hills(v: SubViewport, cam: Camera3D) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = int(args.get("seed", "1"))
	var many := int(args.hills)
	var wrong := 0
	var sown := [0, 0]
	for n in many:
		var at: Array = view(["start", "red_plain"][n % 2])
		var x: float = at[0] + dice.randf_range(-450, 450)
		var z: float = at[1] + dice.randf_range(-450, 450)
		if ground_at(x, z) < -100.0 or (z < LINE) != (at[1] < LINE):  # over the edge of the island
			continue
		cam.position = Vector3(x, ground_at(x, z) + dice.randf_range(1.0, 3.2), z)
		cam.rotation_degrees = Vector3(dice.randf_range(-25, 10), dice.randf_range(-180, 180), 0)
		moved(cam.position)
		storm.look(cam.position)
		var shots: Array[Image] = []
		for on: float in [0.0, 0.0, 0.0 if args.has("same") else 1.0]:  # the first one only lets everything arrive. --same 1: compares without the test twice, so one sees what is only noise
			meadow.hills = on
			for f in 6:
				await RenderingServer.frame_post_draw
			shots.append(v.get_texture().get_image())
			if shots.size() > 1:
				sown[int(on)] += (meadow.count() as Array).reduce(func(s: int, c: int) -> int: return s + c)
		var off: Dictionary = shots[1].compute_image_metrics(shots[2], false)
		if off.mean > 0.0005:  # below that it is a pixel or two, where two blades stand at the same depth: that differs with --same too
			wrong += 1
			print(
				(
					"differs at %.1f, %.1f, eye %.2f, turn %.0f, tilt %.0f: largest %d of 255, mean %.5f"
					% [x, z, cam.position.y - ground_at(x, z), cam.rotation_degrees.y, cam.rotation_degrees.x, off.max, off.mean]
				)
			)
			if args.has("into"):
				for i in 2:
					shots[i + 1].save_png("%s/%d_%s.png" % [args.into, n, ["all", "hills"][i]])
	print("hills: %d places, %d places differ, blades %d without the test, %d with it" % [many, wrong, sown[0], sown[1]])
	get_tree().quit()


func pictures() -> void:
	for k: Array in [["open", ["door", "cupboard", "lid"]], ["shutters", ["shutter"]], ["curtains", ["curtain"]]]:
		if args.has(k[0]) and town:
			town.leaves.open(float(args[k[0]]), k[1])
	var s := stage()
	var v: SubViewport = s[0]
	var cam: Camera3D = s[1]
	if args.has("soft"):
		RenderingServer.directional_soft_shadow_filter_set_quality(int(args.soft) as RenderingServer.ShadowQuality)
	if args.has("blur"):
		sun.shadow_blur = float(args.blur)
	for file in (args.get("looks", "") as String).split(",") if args.has("looks") else [""]:
		if file != "":
			var red_: bool = "red" in file.get_file()
			if "dune" in file.get_file():
				look_dune = read(file)
				apply(look, look_red)
			else:
				apply(look if red_ else read(file), read(file) if red_ else look_red)
		for w in (args.views as String).split(",") if args.has("views") else VIEWS.keys():  # start@176: with the sun at that angle
			var n: String = w.get_slice("@", 0)
			if "@" in w:
				day.fixed = float(w.get_slice("@", 1))
			var a: Array = view(n)
			cam.position = Vector3(a[0], ground_at(a[0], a[1]) + a[2], a[1])
			cam.rotation_degrees = Vector3(a[4], a[3], 0)
			moved(cam.position)
			day.tell(time)
			storm.look(cam.position)
			for i in 4:
				await RenderingServer.frame_post_draw
			v.get_texture().get_image().save_png(
				"%s/%s%s.png" % [args.pics, "" if file == "" else file.get_file().get_basename() + "-", w.replace(":", "_")]
			)
			print("picture %s, wind %.2f, gust %.2f" % [n, gust_at(a[0], a[1]), front_at(a[0], a[1])])
			if args.has("depth"):  # how far off everything is, for the mist of the loading picture (loading/README.md)
				var q := MeshInstance3D.new()
				q.mesh = QuadMesh.new()
				q.mesh.size = Vector2(2, 2)
				q.material_override = ShaderMaterial.new()
				q.material_override.shader = load("res://loading/depth.gdshader")
				q.extra_cull_margin = 16384.0
				q.position.z = -1.0
				cam.add_child(q)
				for i in 3:
					await RenderingServer.frame_post_draw
				v.get_texture().get_image().save_png("%s/%s-depth.png" % [args.pics, w.replace(":", "_")])
				q.free()
	get_tree().quit()


var last := Vector2(1e6, 1e6)
var blow := 1.0  # how hard the wind blows: a storm that is called holds its breath first (words/wake.gd)


func moved(eye: Vector3) -> void:  # the meadow leaves room for the stones nearest to the eye
	var p := Vector2(eye.x, eye.z)
	enter_space(eye, last.x > 9e5)
	share = share_at(eye.x, eye.z)
	sand = 1.0 if space == 2 or golden else 0.0 if inside else 1.0 - smoothstep(2.0, 15.0, eye.distance_to(Vector3(gates[0].x, gates[0].y + 1.7, gates[0].z)))
	if space == 2:
		dune.lamps(eye - DESERT)
		dune.near(p - Vector2(DESERT.x, DESERT.z))
	if space >= 2:
		return
	village.look(eye - IN)
	if town and (picturing or eye.distance_to(seen) > 30.0):  # after a jump everything at once, on foot a little in each frame (town.tick)
		town.look_in(eye, true)
	seen = eye
	if inside:
		flora.near(p - Vector2(IN.x, IN.z))
	if things:
		things.near_plants(p)
	if things == null or meadow == null or p.distance_to(last) < 4.0:
		return
	last = p
	meadow.combed = Vector3(storm.heart.x + storm.shift.x, storm.heart.z + storm.shift.z, 0.8 * share)
	meadow.tall = lerpf(look.grass.tall, look_red.grass.tall, share)
	meadow.sway = look.grass.sway
	meadow.stones = things.near_places(p)
	RenderingServer.call_on_render_thread(meadow.tell)


func journey() -> Array:  # the whole way, a point each metre: from the start to the crack, and on the island up to the shard
	var all: Array = place.way.filter(func(q: Array) -> bool: return q[1] > red.fog[1] - IN.z + OUT.z - 3.0)
	all.append_array(red.path.filter(func(q: Array) -> bool: return q[1] < red.fog[1] - 3.0))
	return all


# ./launch --tour DIR --walk 360,640: runs along the way from one of its points to another and tells where a picture took long
func walk(press: Callable) -> void:
	var way := journey()
	var from := int((args.walk as String).get_slice(",", 0))
	var to := mini(int((args.walk as String).get_slice(",", 1)), way.size() - 1)
	walker.position = Vector3(way[from][0], ground_at(way[from][0], way[from][1]) + 0.1, way[from][1])
	walker.reset_physics_interpolation()
	for i in 40:
		await get_tree().process_frame
	var all := []
	var i := from + 2
	var shots := 0
	var gone := 0.0
	var was := Time.get_ticks_usec()
	while i < to and gone < 100.0:
		for k: Key in [KEY_W, KEY_SHIFT]:
			if not Input.is_physical_key_pressed(k):
				press.call(k, true)
		var go := Vector2(way[i][0], way[i][1]) - Vector2(walker.position.x, walker.position.z)
		if go.length() < 2.5:
			i += 1
			continue
		walker.turn = lerp_angle(walker.turn, atan2(-go.x, -go.y), 0.2)
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var d := (now - was) / 1000.0
		was = now
		gone += d / 1000.0
		all.append(d)
		if d > 25.0:
			print(
				(
					"   a long picture of %.0f ms at %.0f, %.0f, %s"
					% [d, walker.position.x, walker.position.z, "inside" if inside else "outside"]
				)
			)
		if gone > shots * 3.0:
			get_viewport().get_texture().get_image().save_png("%s/walk-%02d.png" % [args.tour, shots])
			shots += 1
			await get_tree().process_frame
			was = Time.get_ticks_usec()
	all.sort()
	print(
		(
			"walked to point %d in %.1f s: %d pictures, the middle one %.1f ms, one in a hundred over %.1f ms, slowest %.1f ms"
			% [i, gone, all.size(), all[all.size() / 2], all[all.size() * 99 / 100], all[-1]]
		)
	)
	get_tree().quit()


# ./launch --tour DIR: walks by itself, a test of legs, solid things and hitches. With --fast 400 a whole day goes by in its last part
func tour() -> void:
	var press := func(k: Key, on: bool) -> void:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.pressed = on
		Input.parse_input_event(e)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if args.has("walk"):
		await walk(press)
		return
	if args.has("ride"):
		set_meta("test", load("res://dragon/test.gd").new())
		await get_meta("test").ride(self, press)
		return
	var n := 0
	press.call(KEY_F3, true)
	press.call(KEY_F3, false)
	for part: Array in [
		[3.0, [KEY_W], 0],
		[3.0, [KEY_W, KEY_SHIFT], -40],
		[1.2, [KEY_W, KEY_SPACE], -40],
		[4.0, [KEY_W, KEY_SHIFT], -48],
		[3.0, [KEY_W], -90],
		[4.0, [KEY_W, KEY_SHIFT], 0],
		[5.0, [KEY_W, KEY_SHIFT], 12],
		[6.0, [KEY_W, KEY_T], 40]
	]:
		walker.turn = deg_to_rad(part[2])
		for k: Key in part[1]:
			press.call(k, true)
		var t := 0.0
		var worst := 0.0
		var sum := 0.0
		var c := 0
		var last_ := Time.get_ticks_usec()
		while t < part[0]:
			# a window that loses the focus lets go of all keys
			for k: Key in part[1]:
				if not Input.is_physical_key_pressed(k):
					press.call(k, true)
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			var d := (now - last_) / 1000.0
			last_ = now
			t += d / 1000.0
			worst = maxf(worst, d)
			sum += d
			c += 1
			if d > 40.0:
				print("   a long picture of %.0f ms after %.2f s (picture %d)" % [d, t, c])
		var p := walker.position
		print(
			(
				"%s o'clock; %.1f s: at %.1f %.1f, %.2f m over the ground, on the floor %s, picture %.1f ms, slowest %.1f ms"
				% [day.clock(), t, p.x, p.z, p.y - ground_at(p.x, p.z), walker.is_on_floor(), sum / c, worst]
			)
		)
		get_viewport().get_texture().get_image().save_png("%s/%d.png" % [args.tour, n])
		n += 1
		for k: Key in part[1]:
			press.call(k, false)
	for c: Node in get_children():  # the sound tells what it has played
		if not c.get("log_") is Array:
			continue
		var many := {}
		for k: String in c.log_:
			many[k] = int(many.get(k, 0)) + 1
		print("sounds played, %.1f dB on their bus: %s" % [AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Sounds")), many])
	var shot := func(name_: String) -> void: get_viewport().get_texture().get_image().save_png("%s/%s.png" % [args.tour, name_])
	press.call(KEY_ESCAPE, true)
	await get_tree().create_timer(0.5).timeout
	shot.call("menu")
	press.call(KEY_ESCAPE, false)
	var p := walker.position
	press.call(KEY_W, true)
	for l: String in ["low", "medium", "high", args.get("quality", menu.level())]:
		var a := Time.get_ticks_usec()
		menu.choose(l)
		var worst := 0.0
		for i in 30:
			await get_tree().process_frame
			var b := Time.get_ticks_usec()
			worst = maxf(worst, (b - a) / 1000.0)
			a = b
		print("switched to %s, longest picture %.0f ms, then %d a second" % [l, worst, Engine.get_frames_per_second()])
		menu.levels[l].button_pressed = true
		await get_tree().process_frame
		shot.call("menu-" + l)
	var still := walker.position.distance_to(p)
	press.call(KEY_ESCAPE, true)
	await get_tree().create_timer(0.5).timeout
	print("menu closed: %s; walked behind the menu %.2f m, afterwards %.2f m" % [not menu.open, still, walker.position.distance_to(p)])
	get_tree().quit()
