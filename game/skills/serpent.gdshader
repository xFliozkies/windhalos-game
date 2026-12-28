shader_type spatial;
render_mode ambient_light_disabled;
// The Leviathan. Its model is stiff and bent in a circle about its middle; here every point is taken off that circle, by angle and distance, and laid along the way of the leap:
// a larger circle whose middle hangs LIFT over the sand. So it swims through the air, the head first. The node stands in the middle between the place where it leaves the sand (-x) and the one it strikes (+x).
#include "stone.gdshaderinc"
const float ROUND = 4.1;  // the middle of its body in the model
const float HEAD = -0.43;  // and the angle of its mouth
uniform float bend = 9.0;  // show.gd, LEAP
uniform float lift = 6.0;
uniform float big = 2.0;
instance uniform float gone = 0.0;  // metres of its way the mouth has behind it

void vertex() {
	float a = atan(VERTEX.y, VERTEX.x);
	a += a < -1.4 ? TAU : 0.0;
	float back = (a - HEAD) * ROUND * big, turn = (gone - back) / bend - asin(lift / bend);
	vec2 out_ = vec2(cos(a), sin(a)), along = vec2(-sin(a), cos(a));
	vec2 up = vec2(-cos(turn), sin(turn)), tail = -vec2(sin(turn), cos(turn));
	vec2 n = vec2(dot(NORMAL.xy, out_), dot(NORMAL.xy, along));
	at = VERTEX * big;
	side = NORMAL;
	float sway = sin(back * 0.30 - TIME * 5.0) * 0.55 * smoothstep(2.0, 12.0, back);
	vec2 p = up * (bend + (length(VERTEX.xy) - ROUND) * big);
	VERTEX = vec3(p.x, p.y + lift, VERTEX.z * big + sway);
	NORMAL = normalize(vec3(up * n.x + tail * n.y, NORMAL.z));
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
