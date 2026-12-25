/* Triangles only where the land bends: a net of right-angled triangles over a square grid of n x n quads (n a power of two), each split in half as long as it is off by more than allowed.
   After "Right-Triangulated Irregular Networks", Evans, Kirkpatrick and Townsend, 2001. */
#include <math.h>
#include <stdlib.h>
#include <string.h>
#ifdef _WIN32
#define API __declspec(dllexport)      /* Windows shows only what is named */
#else
#define API
#endif
static void at(int i, int n, int *ax, int *ay, int *bx, int *by) {      /* the i-th triangle of the tree, by its long side */
	int id = i + 2, cx = 0, cy = 0, x, y; *ax = *ay = *bx = *by = 0;
	if (id & 1) { *bx = *by = cx = n; } else { *ax = *ay = cy = n; }
	while ((id >>= 1) > 1) { x = (*ax + *bx) >> 1; y = (*ay + *by) >> 1; if (id & 1) { *bx = *ax; *by = *ay; *ax = cx; *ay = cy; } else { *ax = *bx; *ay = *by; *bx = cx; *by = cy; } cx = x; cy = y; }
}
API void errors(const float *h, int n, float *e) {      /* for each point: how far off the land is when no triangle has its corner there */
	int w = n + 1, all = n * n * 2 - 2, parents = all - n * n; memset(e, 0, sizeof(float) * w * w);
	for (int i = all - 1; i >= 0; i--) {
		int ax, ay, bx, by; at(i, n, &ax, &ay, &bx, &by); int mx = (ax + bx) >> 1, my = (ay + by) >> 1, cx = mx + my - ay, cy = my + ax - mx; float *m = e + my * w + mx, d = fabsf((h[ay * w + ax] + h[by * w + bx]) * 0.5f - h[my * w + mx]);
		if (i < parents) { float l = e[((ay + cy) >> 1) * w + ((ax + cx) >> 1)], r = e[((by + cy) >> 1) * w + ((bx + cx) >> 1)]; float most = l > r ? l : r; if (most > 0) d += most * 0.35f; if (most > d) d = most; }      /* what the smaller ones are off adds up in part */
		if (d > *m) *m = d;
	}
}
static const float *E; static int W, *O, K; static float M; static unsigned char U[4 * 4096];
static int border(int x, int y) { int n = W - 1; if (y == 0 && x < n) return x; if (x == n && y < n) return n + y; if (y == n && x > 0) return 2 * n + (n - x); if (x == 0) return 3 * n + (n - y); return -1; }
static void put(int x, int y) { int b = border(x, y); if (b >= 0) U[b] = 1; O[K++] = y * W + x; }
static void part(int ax, int ay, int bx, int by, int cx, int cy) {
	int mx = (ax + bx) >> 1, my = (ay + by) >> 1;
	if (abs(ax - cx) + abs(ay - cy) > 1 && E[my * W + mx] > M) { part(cx, cy, ax, ay, mx, my); part(bx, by, cx, cy, mx, my); } else { put(ax, ay); put(bx, by); put(cx, cy); }
}
API int list(const float *e, int n, float most, int *out) {      /* the triangles for one allowed error, with the curtain round the edge (its points follow the grid, in the order of ring() in mesh.py) */
	E = e; W = n + 1; O = out; K = 0; M = most; memset(U, 0, 4 * n); part(0, 0, n, n, n, 0); part(n, n, 0, 0, 0, n);
	for (int i = 0; i < K; i += 3) { int a = out[i], b = out[i + 1], c = out[i + 2], x1 = b % W - a % W, y1 = b / W - a / W, x2 = c % W - a % W, y2 = c / W - a / W; if (x1 * y2 - x2 * y1 < 0) { out[i + 1] = c; out[i + 2] = b; } }
	int first = 0, last = 0; U[0] = 1;
	for (int i = 1; i <= 4 * n; i++) { int k = i % (4 * n); if (!U[k]) continue; int s = last, t = k, side, r[2]; for (int q = 0; q < 2; q++) { int p = q ? t : s; side = p / n; int f = p % n; r[q] = side == 0 ? f : side == 1 ? f * W + n : side == 2 ? n * W + n - f : (n - f) * W; }
		int g = W * W; int v[6] = {r[0], g + s, r[1], r[1], g + s, g + t}; memcpy(out + K, v, sizeof v); K += 6; last = k; }
	(void)first; return K;
}
