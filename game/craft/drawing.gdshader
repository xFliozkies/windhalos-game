// How a thing is made, seen in the void: a figure of light, drawn with fine lines (craft.gd, hom/space.gd). Dim while something for it is missing.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
instance uniform float chosen = 0.0;
instance uniform float ready = 0.0;
varying vec3 place;
varying vec3 out_;

float line(float x) { // thin, as wide on the screen from near and from far
	float w = fwidth(x);
	return (1.0 - smoothstep(0.6, 1.8, abs(fract(x) - 0.5) / max(w, 1e-5))) * clamp(0.35 / max(w, 1e-5), 0.0, 1.0);
}

void vertex() {
	place = VERTEX;
	out_ = NORMAL;
}

void fragment() {
	float rim = 1.0 - abs(dot(normalize(NORMAL), VIEW));
	float around = atan(out_.z, out_.x) / 6.28318;
	float lines = line(place.y * 42.0) * 0.55 + line(around * 9.0) * 0.40;
	float run = smoothstep(0.94, 1.0, fract(place.y * 0.9 - TIME * 0.22)); // a light runs along it
	float much = pow(rim, 2.2) * 0.85 + lines * (0.30 + 0.5 * rim) + run * 0.35;
	ALBEDO = vec3(0.50, 0.74, 1.0) * much * mix(0.20, 0.85, ready) * mix(0.75, 1.35, chosen);
}
