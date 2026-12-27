shader_type canvas_item;
// The loading picture: the starting place, coming out of the mist from near to far. far.webp says how far off everything is (depth.gdshader).
uniform sampler2D place : source_color, filter_linear_mipmap;
uniform sampler2D far : filter_linear;
uniform float shape = 1.7778; // width to height of the screen
uniform float sight = 0.0;    // how far one sees: 0 nothing, 1 all
uniform float dawn = 0.0;     // how bright the mist is
uniform float parted = 0.0;   // 1: the picture is gone, the living world stands there
uniform float clock = 0.0;

// from whole numbers: with fractions two neighbors round differently, and the mist gets torn edges
float dice(ivec2 c) {
	uvec2 u = uvec2(c) * uvec2(1597334673u, 3812015801u);
	uint n = (u.x ^ u.y) * 1597334673u;
	n ^= n >> 16u;
	n *= 2246822519u;
	n ^= n >> 13u;
	return float(n >> 8u) / 16777215.0;
}

float grain(vec2 p) {
	ivec2 i = ivec2(floor(p));
	vec2 f = fract(p);
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	vec4 h = vec4(dice(i), dice(i + ivec2(1, 0)), dice(i + ivec2(0, 1)), dice(i + ivec2(1, 1)));
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

float cloud(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * grain(p);
		p = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 2.03 + 17.3;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	const float WIDE = 2560.0 / 1080.0;
	vec2 at = UV;
	if (shape < WIDE) {
		at.x = (UV.x - 0.5) * shape / WIDE + 0.5;
	} else {
		at.y = (UV.y - 0.5) * WIDE / shape + 0.5;
	}
	vec3 land = texture(place, at).rgb;
	float away = texture(far, at).r;
	// mist lies in long banks and drifts with the wind, each layer at its own pace
	vec2 p = vec2(UV.x * shape, UV.y);
	float slow = cloud(vec2(p.x * 1.1 - clock * 0.022, p.y * 3.0 + clock * 0.004));
	float bank = cloud(vec2(p.x * 2.1 - clock * 0.045 + slow * 1.3, p.y * 5.5 + slow));
	float m = slow * 0.6 + bank * 0.4 - 0.48;
	float reach = mix(0.22, 1.32, sight);
	float hidden = smoothstep(reach - 0.26, reach + 0.05, away + m * 0.42);
	// its color: night blue, then the pale light of the sky behind it; brighter toward the horizon, where the light comes from
	float height = smoothstep(0.9, 0.05, abs(UV.y - 0.44) * 1.6);
	vec3 night = mix(vec3(0.020, 0.036, 0.055), vec3(0.060, 0.100, 0.140), height * 0.8 + m * 0.9);
	vec3 day = mix(vec3(0.36, 0.49, 0.61), vec3(0.76, 0.84, 0.89), clamp(height * 0.8 + m * 1.1, 0.0, 1.0));
	vec3 mist = mix(night, day, dawn);
	// what one sees first lies in the light before the sun: dark and without much color
	float light = mix(0.10, 1.0, smoothstep(0.05, 1.0, dawn));
	vec3 seen = mix(vec3(dot(land, vec3(0.30, 0.59, 0.11))) * vec3(0.80, 0.95, 1.12), land, smoothstep(0.1, 0.9, dawn)) * light;
	vec3 c = mix(seen, mist, hidden);
	c += (fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) / 200.0;
	// the end: the mist takes the picture with it, in wisps, near things first
	float gone = smoothstep(0.0, 1.0, clamp(parted * 1.9 - 0.45 * away - 0.45 * clamp(0.5 + m, 0.0, 1.0), 0.0, 1.0));
	COLOR = vec4(c, 1.0 - gone);
}
