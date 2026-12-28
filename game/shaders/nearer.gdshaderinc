// The stole lies over the coat. Where the back bends more than the stored cloth knows of (somebody walks and throws a word), the coat would come through.
// So its depth, and only that, moves this many metres towards the eye: no point moves in the picture, and nothing in the shadow.
vec4 nearer_by(float metres, mat4 view, mat4 lens, vec3 at) {
    vec4 q = view * vec4(at, 1.0);
    if (lens[3][3] < 0.5)  // the picture of the sun has no perspective
        q.xyz *= 1.0 - min(metres / max(length(q.xyz), 0.01), 0.06);
    return lens * q;
}
