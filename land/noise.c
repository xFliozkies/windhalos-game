// The same gradient noise as in noise.py, only fast. compiled.py compiles it.
#include <math.h>
#include <stdint.h>
#ifdef _WIN32
#define API __declspec(dllexport)      /* Windows shows only what is named */
#else
#define API
#endif
static inline uint32_t h(int32_t i, int32_t j, uint32_t s) { uint32_t n = ((uint32_t)i * 374761393u) ^ ((uint32_t)j * 668265263u) ^ s; n = (n ^ (n >> 13)) * 1274126177u; n = (n ^ (n >> 16)) * 2654435769u; return n ^ (n >> 15); }
API void grad(const float *x, const float *z, long n, uint32_t s, const float *gx, const float *gz, float *out) {
	for (long k = 0; k < n; k++) {
		float a = floorf(x[k]), b = floorf(z[k]), fx = x[k] - a, fz = z[k] - b; int32_t i = (int32_t)a, j = (int32_t)b;
		float u = fx * fx * fx * (fx * (fx * 6 - 15) + 10), v = fz * fz * fz * (fz * (fz * 6 - 15) + 10); uint32_t p = h(i, j, s) & 255, q = h(i + 1, j, s) & 255, r = h(i, j + 1, s) & 255, t = h(i + 1, j + 1, s) & 255;
		float c0 = gx[p] * fx + gz[p] * fz, c1 = gx[q] * (fx - 1) + gz[q] * fz, c2 = gx[r] * fx + gz[r] * (fz - 1), c3 = gx[t] * (fx - 1) + gz[t] * (fz - 1); out[k] = 1.5f * ((c0 + (c1 - c0) * u) * (1 - v) + (c2 + (c3 - c2) * u) * v);
	}
}
