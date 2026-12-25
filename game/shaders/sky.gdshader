shader_type spatial;      // a sheet over the whole picture, drawn where nothing else stands
render_mode unshaded, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
#include "air.gdshaderinc"
uniform sampler2D feathers : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 cloud : source_color; uniform vec4 cloud_low : source_color; uniform float amount = 1.0; uniform vec4 lay = vec4(0.30, 0.0, 0.0, 0.0);
global uniform sampler2D noise : filter_linear_mipmap_anisotropic, repeat_enable; global uniform vec4 sky_halo; global uniform vec4 sky_stars;      // stars: how many show, how far the heaven has turned
varying vec3 dir;
vec4 rnd(vec3 c) { uvec3 v = uvec3(ivec3(c) + 4096); v = v * 1664525u + 1013904223u; v.x += v.y * v.z; v.y += v.z * v.x; v.z += v.x * v.y; v ^= v >> 16u; v.x += v.y * v.z; v.y += v.z * v.x; v.z += v.x * v.y; return vec4(vec3(v >> 8u) / 16777216.0, float((v.x ^ v.y) >> 8u) / 16777216.0); }
float stars(vec3 d, float n, float some, float px) {      // one star at most in each cell of a grid through which the heaven cuts; never smaller than a pixel, so that none flickers
	vec3 p = d * n, c = floor(p); vec4 r = rnd(c); vec3 s = normalize(c + 0.25 + r.xyz * 0.5) * n; if (r.w > some || abs(length(c + 0.25 + r.xyz * 0.5) - n) > 0.45) return 0.0; float size = max(px * n * 0.62, 0.0008 * n); float bright = pow(r.x * 0.98 + 0.02, 3.5) * 1.6 + 0.12; return bright * (1.0 - smoothstep(size * 0.35, size * 1.3, distance(p, s)));
}
vec3 turned(vec3 d) { vec3 e = vec3(0.0, 0.0, 1.0); float c = cos(sky_stars.y), s = sin(sky_stars.y); vec3 k = normalize(vec3(0.0, 0.35, -1.0)); return d * c + cross(k, d) * s + k * dot(k, d) * (1.0 - c); }
void vertex() { POSITION = vec4(VERTEX.xy, 0.0, 1.0); vec4 v = INV_PROJECTION_MATRIX * vec4(VERTEX.xy, 0.5, 1.0); dir = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 0.0)).xyz; }
float layer(vec3 d, float scale, vec2 off, float turn) {
	vec2 q = d.xz / (d.y + 0.16) * scale; float c = cos(turn), s = sin(turn); q = vec2(q.x * c - q.y * s, q.x * s + q.y * c) + off + wind.xy * wind.w * 0.00045 * scale; return texture(feathers, q).r;
}
void fragment() {
	vec3 d = normalize(dir); vec3 c = sky_color(d) + glow(d);
	vec3 moon = -sky_sun.xyz; float m = dot(d, moon), up = smoothstep(0.0, 0.12, d.y), px = length(fwidth(d));
	if (sky_stars.x > 0.0) {
		vec3 h = turned(d); float band = exp(-pow(dot(h, normalize(vec3(0.55, 0.62, 0.35))) * 3.4, 2.0)), cloud_ = texture(feathers, h.xy * 0.42 + h.z * 0.3).r; float here = smoothstep(0.35, 1.0, sky_stars.x) * smoothstep(0.01, 0.30, d.y) * (1.0 - 0.75 * smoothstep(0.90, 0.999, m));
		c += (stars(h, 46.0, 0.11, px) * vec3(0.95, 0.97, 1.0) + stars(h, 120.0, 0.035 + 0.26 * band, px) * vec3(0.42, 0.50, 0.70)) * here * 0.85; c += vec3(0.022, 0.026, 0.042) * band * (0.5 + 0.9 * cloud_) * here;
	}
	float a = layer(d, lay.x, lay.yz, lay.w), b = layer(d, lay.x * 0.62, vec2(0.41, 0.13) - lay.yz, lay.w + 0.5); float veil = 1.0 - (1.0 - a * 0.85) * (1.0 - b * 0.55);
	veil *= smoothstep(0.015, 0.20, d.y) * amount; c = mix(c, mix(cloud_low.rgb, cloud.rgb, smoothstep(0.05, 0.5, d.y)), veil);
	float s = max(dot(d, sky_sun.xyz), 0.0); c += sky_halo.rgb * (pow(s, 6.0) * 0.05 + pow(s, 60.0) * 0.12 + smoothstep(0.99985, 0.99992, s) * 1.5);
	float shown = smoothstep(-0.03, 0.05, moon.y) * (0.35 + 0.65 * sky_stars.x);      // the full moon, with its dark seas
	if (shown > 0.0 && m > 0.9) {
		vec3 a = normalize(cross(moon, vec3(0.0, 0.0, 1.0))), b = cross(moon, a); vec2 q = vec2(dot(d, a), dot(d, b)) / 0.021; float r = length(q), edge = fwidth(r); float disc = 1.0 - smoothstep(1.0 - edge, 1.0 + edge, r);
		float sea = smoothstep(0.38, 0.62, texture(noise, q * 0.11 + 0.31).r * 0.7 + texture(noise, q * 0.31 + 0.12).g * 0.3); vec3 face = mix(vec3(0.90, 0.89, 0.83), vec3(0.58, 0.61, 0.67), sea) * (1.0 - 0.18 * r * r);
		c += vec3(0.40, 0.52, 0.80) * (pow(m, 260.0) * 0.10 + pow(m, 2600.0) * 0.16) * shown; c = mix(c, face, disc * shown * (1.0 - veil * 0.45));
	}
	ALBEDO = c;
}
