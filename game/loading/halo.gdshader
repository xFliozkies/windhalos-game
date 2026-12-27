shader_type canvas_item;
// The name of the game. Light runs round its broken halo as far as the land is loaded.
uniform float done = 0.0;
uniform float clock = 0.0;
uniform vec3 gold : source_color = vec3(0.95, 0.83, 0.58);
const vec2 SIZE = vec2(1100.0, 388.0); // logo.png
const vec3 RING = vec3(549.0, 223.0, 157.0); // middle and radius of the halo in it, measured
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	float ink = texture(TEXTURE, UV).a;
	vec2 p = UV * SIZE - RING.xy;
	float on = smoothstep(9.0, 5.0, abs(length(p) - RING.z)) * step(50.0, abs(p.y));
	float shards = step(RING.z + 9.0, length(p)) * step(p.y, -90.0) * step(0.0, p.x); // the pieces that fly off, at the upper right
	float turn = fract(atan(p.x, -p.y) / TAU - 0.09); // begins at the break and goes round to it
	turn = mix(turn, 0.985, shards);
	float lit = smoothstep(turn - 0.012, turn + 0.012, done * 1.02);
	float head = exp(-pow((done - turn) * 26.0, 2.0)) * step(0.004, done) * (1.0 - step(0.999, done)) * (0.8 + 0.2 * sin(clock * 2.2));
	float part = max(on, shards);
	vec3 c = mix(tint.rgb, mix(tint.rgb * 0.9, gold, lit) + head * 0.35, part);
	float a = mix(1.0, mix(0.26, 1.0, max(lit, head)), part);
	COLOR = vec4(c, ink * a * tint.a);
}
