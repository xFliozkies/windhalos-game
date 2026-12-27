// The own God Shard of a player: one and the same in the hands (E, ritual/ritual_light.gd) and in the chest, where it beats and is seen through the body (life.gd).
// The glass is that of ritual/crystal.gdshader. Every wound cracks it, and it breaks along these cracks (glass.gd).
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, shadows_disabled, fog_disabled, skip_vertex_transform;
#define CRACKED
#include "../ritual/crystal.gdshaderinc"
