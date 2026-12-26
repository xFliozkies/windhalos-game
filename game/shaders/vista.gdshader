shader_type canvas_item;
// The plate behind the list of players (net/players.gd): a small view of the place one stands in, under the sky of this hour. All in formulas.
// Colors come in as they are shown (sRGB), already dark enough for light letters.
uniform vec2 size = vec2(880.0, 600.0); // of the plate, without the margin
uniform float margin = 40.0; // room for the shadow round it
uniform float head = 176.0; // height of the view
uniform vec4 sky_top : source_color;
uniform vec4 sky_low : source_color;
uniform vec4 far : source_color;
uniform vec4 body : source_color;
uniform vec4 light : source_color; // sun or moon
uniform vec4 rim : source_color;
uniform vec2 lamp; // where sun or moon stands
uniform float moon = 0.0;
uniform float stars = 0.0;
uniform float red = 0.0; // 0 highland, 1 red land
uniform float now = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5);
}

float blades(float x, float wide, float seed) { // rocks that lean to the right, each of another height
	float i = floor(x / wide);
	float f = x / wide - i;
	float top = 0.62 + 0.24 * hash(vec2(i, seed + 5.0));
	return (f < top ? f / top : (1.0 - f) / (1.0 - top)) * (0.25 + 0.75 * hash(vec2(i, seed)));
}

float hills(float x, float k) { // height over the foot of the view, highland
	float h = 26.0 - 11.0 * k + 9.0 * sin(x * 0.0062 + k * 2.1) + 4.0 * sin(x * 0.0171 + k * 4.7);
	// the table mountain
	float table = smoothstep(520.0, 548.0, x) * (1.0 - smoothstep(668.0, 706.0, x)) * (33.0 + 2.0 * sin(x * 0.11));
	return h + (k == 0.0 ? table : 0.0);
}

float peaks(float x, float k) { // the same for the red land
	float a = blades(x + 31.0 * k, 118.0 - 22.0 * k, 3.0 + k);
	float b = blades(x + 57.0 * k, 61.0 - 9.0 * k, 11.0 + k);
	return 13.0 - 5.0 * k + max((58.0 - 19.0 * k) * a, (34.0 - 9.0 * k) * b) + 3.0 * blades(x, 17.0, 23.0 + k);
}

float cut(vec2 p, vec2 s) { // distance to the plate: two corners are broken off
	vec2 q = abs(p - s * 0.5) - s * 0.5;
	float d = max(q.x, q.y);
	d = max(d, (34.0 - p.x - p.y) * 0.7071);
	return max(d, (34.0 - (s.x - p.x) - (s.y - p.y)) * 0.7071);
}

void fragment() {
	vec2 p = UV * (size + 2.0 * margin) - margin;
	float px = max(fwidth(p.x), 0.0001);
	float d = cut(p, size);
	vec3 c = mix(sky_top.rgb, sky_low.rgb, smoothstep(0.0, head - 14.0, p.y));
	// stars, one in each cell of 26
	vec2 cell = floor(p / 26.0);
	vec2 at = (cell + 0.2 + 0.6 * vec2(hash(cell), hash(cell + 7.7))) * 26.0;
	float big = 0.6 + 0.9 * hash(cell + 3.1);
	float shine = 1.0 - smoothstep(big - 0.5 * px, big + px, length(p - at));
	shine *= smoothstep(360.0, 480.0, p.x); // none behind the letters
	c += stars * shine * step(0.45, hash(cell + 1.9)) * (0.45 + 0.25 * sin(now * 1.3 + 40.0 * hash(cell)));
	// sun or moon with its glow
	float r = length(p - lamp);
	c += light.rgb * (0.42 * exp(-r / 46.0) + 0.20 * exp(-r / 150.0)) * mix(1.0, 0.45, moon);
	float disc = 1.0 - smoothstep(13.0 - px, 13.0 + px, r);
	disc *= 1.0 - moon * (1.0 - smoothstep(12.0 - px, 12.0 + px, length(p - lamp - vec2(6.0, -4.0))));
	c = mix(c, mix(light.rgb, vec3(1.0), 0.45), disc);
	// three ridges, the nearest goes over into the plate
	for (float k = 0.0; k < 3.0; k++) {
		float h = head - 6.0 - mix(hills(p.x, k), peaks(p.x, k), red);
		vec3 to = mix(far.rgb, body.rgb, k * 0.5);
		to += light.rgb * 0.10 * (1.0 - k * 0.4) * exp(-abs(p.x - lamp.x) / 170.0) * exp(-max(p.y - h, 0.0) / 14.0);
		c = mix(c, to, smoothstep(-px, px, p.y - h));
	}
	// below: a little lighter where the light comes from
	c *= 1.0 - 0.14 * smoothstep(head, size.y, p.y);
	// a fine rim, brightest beside the light
	float edge = 1.0 - smoothstep(0.75, 0.75 + px, abs(d + 1.0));
	c = mix(c, rim.rgb, edge * (0.28 + 0.55 * exp(-length(p - lamp) / 330.0)));
	float inside = 1.0 - smoothstep(-px, 0.0, d);
	float shadow = 0.34 * pow(1.0 - clamp(cut(p - vec2(0.0, 8.0), size) / 32.0, 0.0, 1.0), 2.0);
	float a = mix(shadow, 0.97, inside);
	COLOR = vec4(mix(vec3(0.0), c, inside), a * COLOR.a);
}
