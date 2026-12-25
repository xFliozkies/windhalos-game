// Light, air and sky for everything in this place: ground, cliffs, grass, bushes and water fade into the same blue.
// The values live in look.json, main.gd hands them over.
global uniform vec4 air_near;      // the blue veil at some hundred metres
global uniform vec4 air_far;       // the veil at the horizon
global uniform vec4 air_set;                      // 1 / distance of the veil, largest amount, height where it has thinned to a third, how quickly it begins (measured in the picture: .64)
global uniform vec4 sky_low;
global uniform vec4 sky_10;
global uniform vec4 sky_25;
global uniform vec4 sky_45;
global uniform vec4 sky_top;
global uniform vec4 shade_color;   // light of the sky, where the sun does not reach
global uniform vec4 bounce_color;  // light from the ground, on undersides
global uniform vec4 sun_dir;                      // towards the sun; w: nothing
global uniform vec4 wind;                         // direction x z, strength, time

vec4 air(vec3 world, vec3 eye) {
	vec3 v = world - eye; float d = length(v), h = max(air_set.z, 1.0);
	float up = v.y / h; float thin = exp(-max(eye.y, 0.0) / h) * (abs(up) > 0.001 ? (1.0 - exp(-up)) / up : 1.0);   // thinner higher up, summed along the way
	float a = 1.0 - exp(-pow(max(d - 40.0, 0.0) * thin * air_set.x, air_set.w));
	return vec4(mix(air_near.rgb, air_far.rgb, a * a), min(a, air_set.y));
}
vec3 sky_color(vec3 dir) {
	float e = degrees(asin(clamp(dir.y, -1.0, 1.0)));
	vec3 c = mix(sky_low.rgb, sky_10.rgb, smoothstep(-1.0, 11.0, e));
	c = mix(c, sky_25.rgb, smoothstep(7.0, 28.0, e)); c = mix(c, sky_45.rgb, smoothstep(20.0, 52.0, e)); return mix(c, sky_top.rgb, smoothstep(42.0, 90.0, e));
}
vec3 ambient(vec3 n) { return mix(bounce_color.rgb, shade_color.rgb, smoothstep(-1.0, 0.6, n.y)); }
