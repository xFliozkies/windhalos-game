// The body of a shard in its own space, in which the large one is 3 m tall.
const vec3 AXIS = vec3(0.33871, 0.94086, 0.0); // its middle line
const vec3 FOOT = vec3(-0.298, -0.55, 0.0);
const float TALL = 3.7729; // from the foot to the tip along that line
const vec3 MIDDLE = vec3(0.404, 1.40, 0.0);

float from_tip(vec3 p) { // 0 at the tip, 1 at the foot
	return 1.0 - dot(p - FOOT, AXIS) / TALL;
}
