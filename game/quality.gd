extends RefCounted
# The graphics settings. High is the look the director approved. The rule for the others (director, 25 Dec 2026): the lowest one still has to look good. A weaker chip gets fewer pictures a second, never an ugly picture.
# So every setting draws every pixel, with the same light, colors and materials. What shrinks is the number of blades (then a little broader), how far the finest shapes reach, and the shadow map.
# less: how many of the finest sizes of each picture are left out (pictures.gd). smooth: MSAA 2 or 4. sharp: anisotropic filter of the textures. lod: pixels a coarser shape may be off. shadow: size of the map, reach in metres. soft: how its edge is smoothed, 0 to 5. dense, ends, joints, bold, room: the meadow (grass.gd).
# heather, juniper: metres at which each level hands over to the next, the last one where they end. tree: metres at which its finest leaves hand over to plain ones, and those to the far crown; never at the starting spot, 26 to 37 m from its boughs. crown: small leaves in the far crown.
const Pictures := preload("pictures.gd")
const LEVELS := {
	"low":
	{
		"less": 1,
		"smooth": 2,
		"sharp": 2,
		"lod": 1.5,
		"shadow": [2048, 110.0],
		"soft": 1,
		"room": 0.68,
		"dense": [430.0, 4.5, 1.55],
		"ends": [95.0, 140.0],
		"joints": [3.2, 9.0, 26.0],
		"bold": 1.3,
		"heather": [9.0, 105.0],
		"juniper": [16.0, 60.0, 140.0, 500.0, 1500.0],
		"tree": [5.0, 20.0],
		"crown": true
	},
	"medium":
	{
		"less": 1,
		"smooth": 2,
		"sharp": 3,
		"lod": 1.0,
		"shadow": [4096, 135.0],
		"soft": 1,
		"room": 0.8,
		"dense": [500.0, 4.4, 1.55],
		"ends": [108.0, 155.0],
		"joints": [3.8, 11.0, 30.0],
		"bold": 1.12,
		"heather": [12.0, 118.0],
		"juniper": [20.0, 78.0, 180.0, 900.0, 1500.0],
		"tree": [6.5, 21.0],
		"crown": true
	},
	"high":
	{
		"smooth": 4,
		"sharp": 3,
		"lod": 1.0,
		"shadow": [4096, 160.0],
		"soft": 1,
		"room": 1.0,
		"dense": [640.0, 4.4, 1.55],
		"ends": [120.0, 168.0],
		"joints": [4.5, 13.0, 34.0],
		"bold": 1.0,
		"heather": [15.0, 130.0],
		"juniper": [26.0, 95.0, 220.0, 1500.0, 1500.0],
		"tree": [8.0, 34.0],
		"crown": false
	}
}

static var soft := 1  # what the level now in use says; finer while one kneels (craft/craft.gd)


static func put(main: Node3D, v: Viewport, q: Dictionary) -> void:
	Pictures.fewer(q.get("less", 0))
	v.msaa_3d = Viewport.MSAA_4X if q.smooth == 4 else Viewport.MSAA_2X
	v.anisotropic_filtering_level = int(q.sharp) as Viewport.AnisotropicFiltering
	v.mesh_lod_threshold = q.lod
	v.scaling_3d_scale = q.get("scale", 1.0)
	RenderingServer.directional_shadow_atlas_set_size(int(q.shadow[0]), true)
	main.sun.directional_shadow_max_distance = q.shadow[1]
	soft = int(q.soft)
	RenderingServer.directional_soft_shadow_filter_set_quality(soft as RenderingServer.ShadowQuality)  # 0 leaves teeth on plain walls close by; 2 costs almost a millisecond more
	if main.meadow:
		main.meadow.quality(q)
	# the ground takes over the color where blades and bushes thin out
	var e: Array = q.ends
	var ground: ShaderMaterial = main.mats.ground
	ground.set_shader_parameter("grass_from", e[0] * 0.25)
	ground.set_shader_parameter("grass_to", e[0])
	ground.set_shader_parameter("bush_from", q.heather[1] * 0.31)
	ground.set_shader_parameter("bush_to", q.heather[1] * 0.85)
	if main.village:
		main.village.reach(1.0 if q.smooth == 4 else 0.8)
		main.flora.reach(1.0 if q.smooth == 4 else 0.8)
	if main.dune:
		main.dune.reach(1.0 if q.smooth == 4 else 0.75)
	if main.things:
		main.things.reach(main.things.plants[0], q.heather)
		main.things.reach(main.things.plants[1], q.juniper)
		main.things.tree_reach(q.tree, q.crown)
	main.last = Vector2(1e6, 1e6)
