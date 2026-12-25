/* The chisel. The whole mountain is one body: f(point) says how far a point lies outside the stone (less than 0: inside).
   Body, slabs and fallen blocks melt into each other there, faces break along the beds, the way is cut free. sculpt.py says what stands where. */
#include <math.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#ifdef _WIN32
#define API __declspec(dllexport)
#else
#define API
#endif
typedef struct { float x, y, z; } V;
static inline V v3(float x, float y, float z) { V a = {x, y, z}; return a; }
static inline float dot(V a, V b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
static inline V sub(V a, V b) { return v3(a.x - b.x, a.y - b.y, a.z - b.z); }
static inline V add(V a, V b, float k) { return v3(a.x + b.x * k, a.y + b.y * k, a.z + b.z * k); }
static inline float clampf(float a, float lo, float hi) { return a < lo ? lo : a > hi ? hi : a; }
static inline float smooth(float a, float b, float x) { float t = clampf((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); }
static inline float mixf(float a, float b, float t) { return a + (b - a) * t; }
static inline float smin(float a, float b, float k) { float h = k - fabsf(a - b); if (h < 0) h = 0; return (a < b ? a : b) - h * h * 0.25f / k; }
static inline float smax(float a, float b, float k) { return -smin(-a, -b, k); }
static inline uint32_t hash(int32_t a, int32_t b, int32_t c, uint32_t s) {
	uint32_t n = (uint32_t)a * 374761393u ^ (uint32_t)b * 668265263u ^ (uint32_t)c * 2147483647u ^ s * 1597334677u;
	n = (n ^ (n >> 13)) * 1274126177u; n = (n ^ (n >> 16)) * 2654435769u; return n ^ (n >> 15);
}
static inline float rnd(uint32_t n) { return (float)(n >> 8) * (1.0f / 16777216.0f); }
static inline uint32_t next(uint32_t n) { n ^= n << 13; n ^= n >> 17; n ^= n << 5; return n * 2654435769u + 77u; }

/* soft noise, -1..1 */
static float noise(float x, float y, float z, uint32_t s) {
	float a = floorf(x), b = floorf(y), c = floorf(z); int i = (int)a, j = (int)b, k = (int)c; float u = x - a, v = y - b, w = z - c;
	u = u * u * (3 - 2 * u); v = v * v * (3 - 2 * v); w = w * w * (3 - 2 * w); float r = 0;
	for (int q = 0; q < 8; q++) r += rnd(hash(i + (q & 1), j + (q >> 1 & 1), k + (q >> 2), s)) * ((q & 1) ? u : 1 - u) * ((q >> 1 & 1) ? v : 1 - v) * ((q >> 2) ? w : 1 - w);
	return r * 2 - 1;
}
/* Broken stone: space falls into blocks, each with a face of its own that leans a little. Out: how far this face stands out (-1..1); *seam: 0 on the joint between two blocks, 1 away from it.
   soft: over how much of a block one face goes over into the next. Never 0: a jump there would come out as saw teeth on the grid */
typedef struct { float d; uint32_t who; V at; } Cell;
static int cells(float x, float y, float z, uint32_t s, float lo, float soft, Cell *near, float *seam) { /* the blocks that count at this point; their shares are in d */
	float a = floorf(x), b = floorf(y), c = floorf(z); int i = (int)a, j = (int)b, k = (int)c, m = 0; float d1 = 9, d2 = 9; Cell all[27];
	for (int p = -1; p <= 1; p++) for (int q = -1; q <= 1; q++) for (int r = -1; r <= 1; r++) {
		uint32_t n = hash(i + p, j + q, k + r, s), l = next(n), o = next(l); Cell *e = &all[m++];
		e->at = v3(a + p + lo + (1 - 2 * lo) * rnd(n) - x, b + q + lo + (1 - 2 * lo) * rnd(l) - y, c + r + lo + (1 - 2 * lo) * rnd(o) - z); e->who = o; e->d = dot(e->at, e->at);
		if (e->d < d1) { d2 = d1; d1 = e->d; } else if (e->d < d2) d2 = e->d;
	}
	d1 = sqrtf(d1); *seam = smooth(0.0f, 0.15f, sqrtf(d2) - d1); float most = (d1 + soft) * (d1 + soft), sum = 0; int n = 0;
	for (int e = 0; e < 27; e++) if (all[e].d < most && n < 6) { float w = 1 - (sqrtf(all[e].d) - d1) / soft; w *= w; near[n] = all[e]; near[n++].d = w; sum += w; }
	for (int e = 0; e < n; e++) near[e].d /= sum;
	return n;
}
static float broken(float x, float y, float z, uint32_t s, float soft, float *seam) {
	Cell e[6]; int many = cells(x, y, z, s, 0.12f, soft, e, seam); float sum = 0;
	for (int i = 0; i < many; i++) { uint32_t n = next(e[i].who), m = next(n), o = next(m), l = next(o); V at = e[i].at;
		sum += e[i].d * clampf(-(at.x * (rnd(n) * 2 - 1) + at.y * (rnd(m) * 2 - 1) + at.z * (rnd(o) * 2 - 1)) * 1.1f + (rnd(l) - 0.5f) * 1.1f, -1, 1); }
	return sum;
}

/* ---- what stands where */
static const float *M_rock, *M_steep, *M_flat, *M_way, *M_wayy, *M_open, *M_rim, *M_bot; static int MX, MZ; static float M_x0, M_z0;
typedef struct { V at, u, v, w; float back, len, wide, thick, bend; uint32_t seed; int n; float reach; V mid; } Slab;
typedef struct { V at; float r; uint32_t seed; V n[11]; float h[11]; } Block;
static Slab *S; static int NS; static Block *B; static int NB; static V top_at; static float top_r;

API void setup(const float *rock, const float *steep, const float *flat, const float *way, const float *wayy, const float *open, const float *rim, const float *bot, int nx, int nz, float x0, float z0, const float *top) {
	M_rock = rock; M_steep = steep; M_flat = flat; M_way = way; M_wayy = wayy; M_open = open; M_rim = rim; M_bot = bot; MX = nx; MZ = nz; M_x0 = x0; M_z0 = z0; top_at = v3(top[0], top[1], top[2]); top_r = top[3];
}
API void slabs(const float *p, int n) { /* 18 numbers each: place, three axes, back, length, half width, half thickness, bend, seed */
	free(S); S = malloc(sizeof(Slab) * (n + 1)); NS = n;
	for (int i = 0; i < n; i++, p += 18) {
		Slab *s = &S[i]; s->at = v3(p[0], p[1], p[2]); s->u = v3(p[3], p[4], p[5]); s->v = v3(p[6], p[7], p[8]); s->w = v3(p[9], p[10], p[11]);
		s->back = p[12]; s->len = p[13]; s->wide = p[14]; s->thick = p[15]; s->bend = p[16]; s->seed = (uint32_t)p[17]; s->n = 3 + (int)(hash(s->seed, 1, 1, 5) % 3u);
		s->mid = add(s->at, s->u, (s->len - s->back) * 0.5f); s->reach = sqrtf((s->len + s->back) * (s->len + s->back) * 0.25f + s->wide * s->wide * 1.7f + s->thick * s->thick * 2.6f) + fabsf(s->bend) + 6;
	}
}
API void blocks(const float *p, int n) { /* place, size, seed */
	free(B); B = malloc(sizeof(Block) * (n + 1)); NB = n;
	for (int i = 0; i < n; i++, p += 5) {
		Block *b = &B[i]; b->at = v3(p[0], p[1], p[2]); b->r = p[3]; b->seed = (uint32_t)p[4]; uint32_t m = hash(b->seed, 3, 7, 11);
		for (int k = 0; k < 11; k++) { /* cut by planes on all sides, flatter than high */
			float y = 1 - 2 * (k + 0.5f) / 11, a = k * 2.399963f, q = sqrtf(1 - y * y); m = next(m); float j = rnd(m) - 0.5f; m = next(m); float l = rnd(m) - 0.5f; m = next(m);
			V e = v3(q * cosf(a + j) + l * 0.5f, y * 1.25f + j * 0.4f, q * sinf(a + j) - j * 0.5f); float g = 1 / sqrtf(dot(e, e)); b->n[k] = v3(e.x * g, e.y * g, e.z * g); b->h[k] = (0.62f + 0.36f * rnd(m)) * (1 - 0.30f * fabsf(b->n[k].y));
		}
	}
}
static inline float look(const float *m, float x, float z) {
	x = clampf(x - M_x0, 0, MX - 1.01f); z = clampf(z - M_z0, 0, MZ - 1.01f); int i = (int)x, j = (int)z; float u = x - i, v = z - j; m += (long)j * MX + i;
	return (m[0] * (1 - u) + m[1] * u) * (1 - v) + (m[MX] * (1 - u) + m[MX + 1] * u) * v;
}
/* A block of the mountain: which one this point belongs to, and the flat face it is cut with. The face goes through the land where the block sits and leans a little its own way */
static float faced(V p, float wx, float bed, float wz, float a, float t, uint32_t s, float *seam) {
	Cell e[6]; int many = cells(wx / a, bed / t, wz / a, s, 0.10f, 1.5f / a, e, seam); float sum = 0, g = a * 0.30f;
	for (int i = 0; i < many; i++) {
		V c = v3(p.x + e[i].at.x * a, p.y + e[i].at.y * t, p.z + e[i].at.z * a), q = v3(0, 1, 0); uint32_t n = next(e[i].who), m = next(n), o = next(m); float d = 0;
		/* the seat of the block is brought to the land, sideways where it is steep */
		for (int step = 0; step < 2; step++) { q = v3((look(M_rock, c.x - g, c.z) - look(M_rock, c.x + g, c.z)) / (2 * g), 1, (look(M_rock, c.x, c.z - g) - look(M_rock, c.x, c.z + g)) / (2 * g)); float l = 1 / sqrtf(dot(q, q)); q = v3(q.x * l, l, q.z * l); d = (c.y - look(M_rock, c.x, c.z)) * l; c = add(c, q, -clampf(d, -a * 0.5f, a * 0.5f)); }
		q = v3(q.x + (rnd(n) - 0.5f) * 0.42f, q.y + (rnd(m) - 0.5f) * 0.34f, q.z + (rnd(o) - 0.5f) * 0.42f); float l = 1 / sqrtf(dot(q, q)); q = v3(q.x * l, q.y * l, q.z * l);
		sum += e[i].d * (dot(sub(p, c), q) - (rnd(next(o)) - 0.45f) * a * 0.22f);
	}
	return sum;
}
typedef struct { int s[64], ns, b[256], nb; int under, fine; } Near;

static float slab(const Slab *s, V p, float *bed) {
	V d = sub(p, s->at); float u = dot(d, s->u), v = dot(d, s->v), w = dot(d, s->w); w -= s->bend * u * fabsf(u) / (s->len * s->len); float t = clampf(u / s->len, 0, 1), root = 1 - smooth(-0.1f, 0.42f, u / s->len);
	float sm, sm2, f1 = broken(u / 34 + s->seed * 0.37f, v / 19, w / 14, 21, 0.09f, &sm), f2 = broken(u / 9.5f, v / 6 + s->seed * 0.61f, w / 4.2f, 23, 0.22f, &sm2);
	float out = 1e9f, core = 1e9f, lo = -1, best = 0, half = 1; uint32_t m = hash(s->seed, 9, 2, 13); float cut[6], all = 0;
	for (int i = 0; i < s->n; i++) { m = next(m); cut[i] = 0.6f + rnd(m); all += cut[i]; }
	int longest = (int)(next(m) % (uint32_t)s->n);
	for (int i = 0; i < s->n; i++) { /* plates one on the other, each broken off somewhere else */
		float th = 2 * cut[i] / all, c = lo + th * 0.5f; lo += th; m = next(m); float end = s->len * (i == longest ? 1.0f : 0.60f + 0.34f * rnd(m)); m = next(m); float slant = (rnd(m) - 0.5f) * 1.5f; m = next(m); float off = (rnd(m) - 0.5f) * 0.22f * s->wide; m = next(m); float ww = s->wide * (0.86f + 0.22f * rnd(m));
		float T = s->thick * (1 - 0.40f * t) * (1 + 0.55f * root), W = ww * (1 - 0.42f * t * t) * (1 + 0.35f * root);
		float a = (u + v * slant + (w - c * T) * 0.5f - end) / sqrtf(1.25f + slant * slant), b = fabsf(v - off) - W, h = fabsf(w - c * T) - th * 0.5f * T, r = 0.9f, q = fmaxf(fmaxf(a, b) + 2.4f, h - 0.7f); if (q < core) core = q; /* the joint between two plates is a groove, never a slit */ a += r; b += r; h += r * 0.5f;
		float far = sqrtf((a > 0 ? a * a : 0) + (b > 0 ? b * b : 0) + (h > 0 ? h * h : 0)), in = a > b ? a : b; in = in > h ? in : h; float e = far + (in < 0 ? in : 0) - r;
		if (e < out) { out = e; best = w; half = th * 0.5f * T; }
	}
	float beds = noise(w * 0.62f + s->seed, u * 0.012f, 3, 31) * 0.5f + noise(w * 1.7f, u * 0.03f, s->seed, 33) * 0.22f;
	float deep = clampf(s->thick * (1 - 0.4f * t) / 15, 0.22f, 1.0f); /* thin slabs break less deeply, or they would have holes */
	float off = ((1 - sm) * 0.7f + (1 - sm2) * 0.2f - 2.3f * f1 - 0.5f * f2 - beds * 0.28f) * deep, most = fmaxf(half - 1.1f, 0.15f); out += off > 0 ? most * off / (most + off) : off; /* never deeper than the plate is thick, or it would have holes */ if (core < out) out = core; float back = -(u + s->back); *bed = best; return out > back ? out : back;
}
/* kind: 0 body, 1 slab, 2 block. bed: the place in the layers of stone, metres */
static float whole(V p, const Near *n, float *bed, float *kind) {
	float b = look(M_rock, p.x, p.z), e = look(M_steep, p.x, p.z), d = (p.y - b) * look(M_flat, p.x, p.z), rim = look(M_rim, p.x, p.z), deep = 0;
	*kind = 0; float dip = 3.5f * noise(p.x / 95, 0, p.z / 95, 41); *bed = p.y + dip;
	if (rim < 60 || n->under) { float bot = look(M_bot, p.x, p.z) - p.y, side = -rim * 0.92f; d = smax(d, smax(bot * 0.72f, side, 5), 2.5f); deep = smooth(1.5f, 7, b - p.y) * smooth(60, 30, rim); if (n->under) deep = smooth(1.5f, 7, b - p.y); if (deep > e) e = deep; }
	if (e > 0.02f && d < 14) {
		float sm, sm2, wx = p.x + 2.5f * noise(p.x / 23, p.y / 23, p.z / 23, 43), wz = p.z + 2.5f * noise(p.x / 23, p.y / 23, p.z / 23, 44), big = mixf(1, 1.7f, deep);
		float f1 = broken(wx / (17 * big), *bed / (38 * big), wz / (17 * big), 45, 0.10f, &sm), f2 = broken(wx / 6.5f, *bed / 12, wz / 6.5f, 47, 0.22f, &sm2), y = *bed / 7.5f, l = floorf(y), t = y - l;
		float ledge = mixf(rnd(hash((int)l, 0, 0, 49)), rnd(hash((int)l + 1, 0, 0, 49)), smooth(0.86f, 1.0f, t)) - 0.5f;
		if (deep > 0) d -= e * deep * 4.6f * big * f1;
		if (deep < 1) { float sf, g = faced(p, wx, *bed, wz, 23, 46, 51, &sf), g2 = faced(p, wx, *bed, wz, 8.0f, 13, 53, &sm2); g = mixf(g, g2, 0.38f); d = mixf(d, clampf(g, d - 5, d + 1.0f), e * (1 - deep)); sm = mixf(sf, sm, deep); }
		d -= e * (0.35f * f2 + 0.7f * ledge); d += e * ((1 - sm) * 0.9f + (1 - sm2) * 0.25f);
	}
	for (int i = 0; i < n->ns; i++) { const Slab *s = &S[n->s[i]]; V q = sub(p, s->mid); if (dot(q, q) > (s->reach + 9) * (s->reach + 9)) continue; float g, a = slab(s, p, &g); if (a < d) { *bed = g + s->seed * 13.0f; *kind = 1; } d = smin(d, a, 5.0f); }
	for (int i = 0; i < n->nb; i++) {
		const Block *q = &B[n->b[i]]; V e2 = sub(p, q->at); if (dot(e2, e2) > (q->r * 1.4f + 5) * (q->r * 1.4f + 5)) continue; float a = -1e9f;
		for (int k = 0; k < 11; k++) { float h = dot(e2, q->n[k]) - q->h[k] * q->r; a = a > -1e8f ? smax(a, h, 0.12f * q->r) : h; }
		{ float sm, g = broken(p.x / (q->r * 0.6f), p.y / (q->r * 0.45f), p.z / (q->r * 0.6f), q->seed, 0.16f, &sm); a -= g * q->r * 0.12f - (1 - sm) * 0.03f * fminf(q->r, 12); }
		if (a < d) { *bed = p.y * 0.8f + (q->seed % 97u) * 7.0f; *kind = 2; } d = smin(d, a, q->r > 9 ? 0.5f : 1.0f);
	}
	/* the way, with room above it, higher in the middle; and the free place at the top */
	float w = look(M_way, p.x, p.z);
	if (w < 7) { float y = p.y - look(M_wayy, p.x, p.z), rough = noise(p.x / 6, p.y / 7, p.z / 6, 61) * smooth(0.5f, 4, y), roof = look(M_open, p.x, p.z) + 0.30f * (w < 0 ? -w : 0) + 1.6f * rough, c = smax(w - 1.0f + 1.5f * rough, y - roof, 9.0f), h = -(y + 0.7f); if (h > c) c = h; d = smax(d, -c, 1.6f); }
	V q = sub(p, top_at); float c = sqrtf(q.x * q.x + q.z * q.z) - top_r, h = -(q.y + 0.7f); if (c < 9) d = smax(d, -(c > h ? c : h), 1.5f);
	return d;
}
/* What a hand can feel: small faces, chips and thin beds. Only where the skin is fine enough to show them (n->fine), and never on the way */
static float f(V p, const Near *n, float *bed, float *kind) {
	float d = whole(p, n, bed, kind); if (!n->fine || d > 2.5f || d < -2.5f) return d;
	float sm, sm2, wx = p.x + 0.5f * noise(p.x / 5, p.y / 5, p.z / 5, 71), wz = p.z + 0.5f * noise(p.x / 5, p.y / 5, p.z / 5, 72), b = *bed + 0.35f * noise(p.x / 7, p.y / 7, p.z / 7, 73);
	float f1 = broken(wx / 4.1f, b / 2.5f, wz / 4.1f, 75, 0.17f, &sm), y = b / 1.35f, l = floorf(y), t = y - l;
	float ledge = mixf(rnd(hash((int)l, 0, 0, 79)), rnd(hash((int)l + 1, 0, 0, 79)), smooth(0.62f, 1.0f, t)) - 0.5f, some = smooth(-0.35f, 0.45f, noise(p.x / 19, p.y / 13, p.z / 19, 81));
	float carve = 0.42f * f1 - (1 - sm) * 0.16f + 0.34f * ledge * some;
	if (n->fine > 1) carve += 0.13f * broken(wx / 1.35f, b / 0.8f, wz / 1.35f, 77, 0.30f, &sm2) - (1 - sm2) * 0.05f;
	return d - carve * smooth(-0.5f, 1.5f, look(M_way, p.x, p.z));
}
static void near_to(V c, float r, Near *n) {
	n->ns = n->nb = 0;
	for (int i = 0; i < NS; i++) { V q = sub(c, S[i].mid); float a = dot(q, S[i].u), k = r + 8; if (fabsf(a) > (S[i].len + S[i].back) * 0.5f + k) continue; float v = dot(q, S[i].v), w = dot(q, S[i].w); if (fabsf(v) > S[i].wide * 1.7f + k || fabsf(w) > S[i].thick * 1.8f + fabsf(S[i].bend) + k) continue; if (n->ns < 64) n->s[n->ns++] = i; }
	for (int i = 0; i < NB; i++) { V q = sub(c, B[i].at); float k = r + B[i].r * 1.3f + 3; if (dot(q, q) < k * k && n->nb < 256) n->b[n->nb++] = i; }
}
#define E 12
API void fill(int8_t *g, const float *o, float st, int nx, int ny, int nz, int k0, int k1, int under) { /* the grid holds the distance, +-3 steps wide; whole cubes far from any surface are not worked out */
	float unit = 127 / (3 * st);
	for (int c = k0; c < k1; c += E) for (int b = 0; b < ny; b += E) for (int a = 0; a < nx; a += E) {
		float x0 = o[0] + a * st, y0 = o[1] + b * st, z0 = o[2] + c * st, size = E * st, lo = 1e9f, hi = -1e9f, w = 99, rim = 1e9f, bl = 1e9f, bh = -1e9f; Near n; n.under = under; n.fine = 0;
		for (float z = z0 - 6; z <= z0 + size + 6; z += 2) for (float x = x0 - 6; x <= x0 + size + 6; x += 2) { float h = look(M_rock, x, z), t = look(M_rim, x, z); if (h < lo) lo = h; if (h > hi) hi = h; if (t < rim) rim = t; if (under) { h = look(M_bot, x, z); if (h < bl) bl = h; if (h > bh) bh = h; } }
		V m = v3(x0 + size / 2, y0 + size / 2, z0 + size / 2); near_to(m, size * 0.87f, &n);
		int air = y0 > hi + 7, stone = y0 + size < lo - 7 && rim > 9 && (!under || y0 > bh + 14); int8_t whole = 0; if (under && y0 + size < bl - 14) air = 1;
		if (air && !n.ns && !n.nb) whole = 127; else if (stone) whole = -127;
		int ka = c + E < k1 ? c + E : k1, jb = b + E < ny ? b + E : ny, ib = a + E < nx ? a + E : nx;
		for (int k = c; k < ka; k++) for (int j = b; j < jb; j++) { int8_t *q = g + ((long)k * ny + j) * nx; if (whole) { memset(q + a, whole, ib - a); continue; }
			for (int i = a; i < ib; i++) { float bed, kind; q[i] = (int8_t)clampf(f(v3(o[0] + i * st, o[1] + j * st, o[2] + k * st), &n, &bed, &kind) * unit, -127, 127); } }
	}
}
/* The skin of the grid: one point in every cell that the surface crosses, in the middle of its crossings */
API long skin(const int8_t *g, const float *o, float st, int nx, int ny, int nz, float *P, long most_p, int32_t *T, long most_t, long *tris) {
	long np = 0, nt = 0, layer = (long)nx * ny; int32_t *now = malloc(layer * 4), *was = malloc(layer * 4); long D[3] = {1, nx, layer};
	for (int k = 0; k < nz - 1; k++) {
		int32_t *t = was; was = now; now = t;
		for (int j = 0; j < ny - 1; j++) for (int i = 0; i < nx - 1; i++) {
			long c = ((long)k * ny + j) * nx + i; const int8_t *q = g + c; int mask = 0; float v[8];
			for (int e = 0; e < 8; e++) { int8_t a = q[(e & 1) + (e >> 1 & 1) * D[1] + (e >> 2) * D[2]]; v[e] = a; if (a < 0) mask |= 1 << e; }
			long id = (long)j * nx + i; now[id] = -1; if (mask == 0 || mask == 255) continue;
			float x = 0, y = 0, z = 0; int m = 0;
			for (int e = 0; e < 8; e++) for (int d = 0; d < 3; d++) { int h = e | 1 << d; if (h == e || (mask >> e & 1) == (mask >> h & 1)) continue; float s = v[e] / (v[e] - v[h]); x += (e & 1) + (d == 0 ? s : 0); y += (e >> 1 & 1) + (d == 1 ? s : 0); z += (e >> 2) + (d == 2 ? s : 0); m++; }
			if (np >= most_p) goto full; P[np * 3] = o[0] + (i + x / m) * st; P[np * 3 + 1] = o[1] + (j + y / m) * st; P[np * 3 + 2] = o[2] + (k + z / m) * st; now[id] = (int32_t)np++;
			for (int d = 0; d < 3; d++) { /* a square round each edge that is crossed; seen from outside its corners go left round */
				if ((mask & 1) == (mask >> (1 << d) & 1)) continue; if ((d != 0 && i == 0) || (d != 1 && j == 0) || (d != 2 && k == 0)) continue; int32_t a, b, e;
				int32_t s = now[id]; if (d == 0) { a = now[id - nx]; b = was[id - nx]; e = was[id]; } else if (d == 1) { a = was[id]; b = was[id - 1]; e = now[id - 1]; } else { a = now[id - 1]; b = now[id - 1 - nx]; e = now[id - nx]; }
				if (a < 0 || b < 0 || e < 0) continue; if (nt + 2 > most_t) goto full; int32_t *w = T + nt * 3; if (mask & 1) { w[0] = s; w[1] = a; w[2] = b; w[3] = s; w[4] = b; w[5] = e; } else { w[0] = s; w[1] = b; w[2] = a; w[3] = s; w[4] = e; w[5] = b; } nt += 2;
			}
		}
	}
full:
	free(now); free(was); *tris = nt; return np;
}
static float solid(const float *g, const float *o, float st, int nx, int ny, int nz, V p) {
	float x = (p.x - o[0]) / st, y = (p.y - o[1]) / st, z = (p.z - o[2]) / st; if (x < 0 || y < 0 || z < 0 || x >= nx - 1 || y >= ny - 1 || z >= nz - 1) return 0;
	int i = (int)x, j = (int)y, k = (int)z; x -= i; y -= j; z -= k; const float *q = g + ((long)k * ny + j) * nx + i; long l = (long)nx * ny;
	return ((q[0] * (1 - x) + q[1] * x) * (1 - y) + (q[nx] * (1 - x) + q[nx + 1] * x) * y) * (1 - z) + ((q[l] * (1 - x) + q[l + 1] * x) * (1 - y) + (q[l + nx] * (1 - x) + q[l + nx + 1] * x) * y) * z;
}
/* For each point: normal; how open it lies to the sky, how much it is an edge (more than 0.5) or a hollow (less); when the sun comes and goes (two shares of 90 degrees); bed, kind.
   c: a coarse grid with the share of stone. ways: directions to the sun on its way, first in the morning, then in the evening */
API void shade(const float *P, const uint8_t *fine, long from, long to, float *N, float *A, const float *c, const float *co, float cs, int cx, int cy, int cz, const float *ways, const float *angles, int na, int under) {
	V ray[40]; int nr = 40; for (int i = 0; i < nr; i++) { float y = 1 - (i + 0.5f) / nr * 1.25f, a = i * 2.399963f, q = sqrtf(1 - y * y); ray[i] = v3(q * cosf(a), y, q * sinf(a)); }
	for (long i = from; i < to; i++) {
		V p = v3(P[i * 3], P[i * 3 + 1], P[i * 3 + 2]); Near n; n.under = under; n.fine = fine[i]; near_to(p, 7, &n); float bed, kind, z, y; const float h = fine[i] > 1 ? 0.28f : fine[i] ? 0.45f : 0.9f; V g = {0, 0, 0};
		static const float q[4][3] = {{1, -1, -1}, {-1, -1, 1}, {-1, 1, -1}, {1, 1, 1}};
		for (int k = 0; k < 4; k++) { V d = v3(q[k][0], q[k][1], q[k][2]); g = add(g, d, f(add(p, d, h), &n, &z, &y)); }
		float l = 1 / sqrtf(dot(g, g) + 1e-9f); g = v3(g.x * l, g.y * l, g.z * l); N[i * 3] = g.x; N[i * 3 + 1] = g.y; N[i * 3 + 2] = g.z;
		f(p, &n, &bed, &kind); float in = -f(add(p, g, -2.6f), &n, &z, &y), out = f(add(p, g, 2.6f), &n, &z, &y);
		float edge = clampf(0.5f + (out - in) * 0.16f, 0, 1), sky = 0, full = 0; V s = add(p, g, cs * 0.9f);
		for (int k = 0; k < nr; k++) { float w = dot(ray[k], g) * 0.5f + 0.5f + ray[k].y * 0.4f; if (w <= 0.05f || dot(ray[k], g) < -0.1f) continue; full += w; float t = 1; for (float d = cs * 0.6f; d < 130 && t > 0.03f; d *= 1.45f) t *= 1 - clampf(solid(c, co, cs, cx, cy, cz, add(s, ray[k], d)) * 1.15f, 0, 1); sky += w * t; }
		float *a = A + i * 6; a[0] = full > 0 ? sky / full : 1; a[1] = edge; a[4] = bed; a[5] = kind;
		for (int side = 0; side < 2; side++) { float was = 0, when = 1; int k = na - 1;
			for (; k >= 0; k--) { V d = v3(ways[(side * na + k) * 3], ways[(side * na + k) * 3 + 1], ways[(side * na + k) * 3 + 2]); float t = 1; for (float r = cs * 0.5f; r < 620 && t > 0.05f; r += cs * 0.9f) { V e = add(s, d, r); if (e.y > 420) break; t *= 1 - clampf(solid(c, co, cs, cx, cy, cz, e), 0, 1); }
				if (t < 0.5f) { when = k == na - 1 ? 1 : mixf(angles[k + 1], angles[k], clampf((was - 0.5f) / (was - t + 1e-4f), 0, 1)) / 90; break; } was = t; when = angles[k] / 90; }
			a[2 + side] = when; }
	}
}
/* Moves each point onto the true surface. sharp: a point near an edge goes onto the edge itself, or it would become a row of teeth. It feels the faces round about and looks for the place where they meet */
API void settle(float *P, const uint8_t *fine, const uint8_t *sharp, long from, long to, int under, float step) {
	static const float q[4][3] = {{1, -1, -1}, {-1, -1, 1}, {-1, 1, -1}, {1, 1, 1}};
	for (long i = from; i < to; i++) { V p = v3(P[i * 3], P[i * 3 + 1], P[i * 3 + 2]); Near n; n.under = under; n.fine = fine[i]; near_to(p, 3, &n); float z, y, size = step / (1 << fine[i]), h = 0.23f * size;
		if (sharp[i]) {
			float A[6] = {0, 0, 0, 0, 0, 0}, B[3] = {0, 0, 0}, lam = 0.35f; /* the place x with the smallest sum of (n.x - n.c)^2, held a little at p */
			for (int e = 0; e < 8; e++) { V c = add(p, v3((e & 1) * 2 - 1, (e >> 1 & 1) * 2 - 1, (e >> 2) * 2 - 1), 0.45f * size), g = {0, 0, 0};
				for (int k = 0; k < 4; k++) { V d = v3(q[k][0], q[k][1], q[k][2]); g = add(g, d, f(add(c, d, h), &n, &z, &y)); }
				float l = 1 / sqrtf(dot(g, g) + 1e-9f); g = v3(g.x * l, g.y * l, g.z * l); float d = dot(g, sub(c, p)) - f(c, &n, &z, &y);
				A[0] += g.x * g.x; A[1] += g.x * g.y; A[2] += g.x * g.z; A[3] += g.y * g.y; A[4] += g.y * g.z; A[5] += g.z * g.z; B[0] += g.x * d; B[1] += g.y * d; B[2] += g.z * d; }
			A[0] += lam; A[3] += lam; A[5] += lam; float c0 = A[3] * A[5] - A[4] * A[4], c1 = A[2] * A[4] - A[1] * A[5], c2 = A[1] * A[4] - A[2] * A[3], det = A[0] * c0 + A[1] * c1 + A[2] * c2;
			V m = v3((c0 * B[0] + c1 * B[1] + c2 * B[2]) / det, (c1 * B[0] + (A[0] * A[5] - A[2] * A[2]) * B[1] + (A[1] * A[2] - A[0] * A[4]) * B[2]) / det, (c2 * B[0] + (A[1] * A[2] - A[0] * A[4]) * B[1] + (A[0] * A[3] - A[1] * A[1]) * B[2]) / det);
			float l = sqrtf(dot(m, m)), most = 0.65f * size; p = add(p, m, l > most ? most / l : 1);
		} else {
			V g = {0, 0, 0}; for (int k = 0; k < 4; k++) { V d = v3(q[k][0], q[k][1], q[k][2]); g = add(g, d, f(add(p, d, h), &n, &z, &y)); }
			float l = 1 / sqrtf(dot(g, g) + 1e-9f), d = clampf(f(p, &n, &z, &y), -0.55f * size, 0.55f * size); p = add(p, g, -l * d);
		}
		P[i * 3] = p.x; P[i * 3 + 1] = p.y; P[i * 3 + 2] = p.z; }
}
/* the highest stone over each point of the map: for the shadows on the earth */
API void roofs(const int8_t *g, const float *o, float st, int nx, int ny, int nz, float *out) { for (int k = 0; k < nz; k++) for (int i = 0; i < nx; i++) { int j = ny - 1; while (j >= 0 && g[((long)k * ny + j) * nx + i] >= 0) j--; out[(long)k * nx + i] = j < 0 ? -1e4f : o[1] + j * st; } }
/* is there stone on the whole way between two heights? */
API void through(const float *x, const float *z, const float *lo, const float *hi, long n, uint8_t *out) { for (long i = 0; i < n; i++) { Near q; q.under = q.fine = 0; out[i] = 1; for (float y = lo[i]; y <= hi[i]; y += 1.0f) { V p = v3(x[i], y, z[i]); float a, b; near_to(p, 1, &q); if (f(p, &q, &a, &b) > -0.5f) { out[i] = 0; break; } } } }
