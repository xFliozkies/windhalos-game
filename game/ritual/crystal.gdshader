// A shard of light: clear glass that holds light. The first splinter is one, and the new God Shard between the hands.
// The view ray is followed through its faces by calculation, with two reflections inside, so it needs no picture of what lies behind it.
// The new shard is not there from the start: shards of light put themselves together (piece.gdshader), and when the last one has joined,
// a wave of light runs from the tip downward and melts them into one: this glass.
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, shadows_disabled, fog_disabled;
#include "crystal.gdshaderinc"
