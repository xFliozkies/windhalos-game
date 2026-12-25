// The lightning itself: thin strips that turn to the eye, never thinner than a pixel or two. storm.gd says at every moment how far it has come and how bright it is.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
uniform float power = 1.0;  // the stroke
uniform float grown = 1.0;  // how far it has felt its way down
uniform float ember = 0.0;  // the air that goes on glowing when the stroke is over
varying float side;
varying float far;
varying float rank;
varying float bead;

void vertex() {  // color: which side, how thick, when the way gets here, 1 for the trunk and less for branches and twigs
    vec3 to = CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    vec3 s = normalize(cross(NORMAL, to));
    side = COLOR.r * 2.0 - 1.0;
    far = COLOR.b;
    rank = COLOR.a;
    bead = UV.x;
    float wide = 1.0 + 0.7 * power * rank;
    VERTEX += s * side * max(1.5 * COLOR.g, length(to) * 0.0068 * sqrt(COLOR.g)) * wide;
}

void fragment() {
    if (far > grown)
        discard;
    float a = min(abs(side), 1.0);
    float core = 1.0 - smoothstep(0.05, 0.13, a);
    float tight = exp(-a * 7.0) * (1.0 - a);
    float halo = pow(1.0 - a, 3.0);
    float now = pow(power, 1.0 + 1.6 * (1.0 - rank)) * mix(0.28, 1.0, rank);  // twigs die first
    now *= 0.78 + 0.45 * bead;
    float tip = exp(-(grown - far) * 26.0) * step(grown, 0.999) * 1.2;
    vec3 c = (vec3(1.0, 0.98, 1.0) * core * 2.0 + vec3(0.52, 0.60, 1.0) * tight * 0.9 + vec3(0.24, 0.27, 1.0) * halo * 0.22) * (now + tip * rank);
    float left = ember * rank * smoothstep(1.0 - ember * 1.3, 1.25 - ember * 1.3, bead);  // it breaks up into pieces
    c += vec3(1.0, 0.30, 0.42) * (core * 0.9 + tight * 0.5) * left;
    ALBEDO = c;
    FOG = vec4(0.0);
}
