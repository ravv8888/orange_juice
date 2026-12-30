/* The little that Goose has no operator or library call for: the bits of a
   float, the machine's time zone, and opening a link in the browser. */
#include <string.h>
#include <stdint.h>
#include <time.h>
static inline double gander_f32(uint32_t x) { float f; memcpy(&f, &x, 4); return f; }
static inline double gander_f64(uint64_t x) { double f; memcpy(&f, &x, 8); return f; }
static inline uint64_t gander_bits(double x) { uint64_t u; memcpy(&u, &x, 8); return u; }

/* Minutes east of UTC, now. */
static inline double gander_zone(void) {
    time_t t = time(NULL);
    struct tm l, g;
#ifdef _WIN32
    localtime_s(&l, &t); gmtime_s(&g, &t);
#else
    localtime_r(&t, &l); gmtime_r(&t, &g);
#endif
    int d = l.tm_yday - g.tm_yday;
    if (d > 1) d = -1; else if (d < -1) d = 1;
    return d * 1440 + (l.tm_hour - g.tm_hour) * 60 + (l.tm_min - g.tm_min);
}
static inline uint32_t gander_f32_bits(double x) { float f = (float)x; uint32_t u; memcpy(&u, &f, 4); return u; }

/* When a file was last changed, in milliseconds since 1970; -1 if there is none. */
#include <sys/types.h>
#include <sys/stat.h>
static inline double gander_file_time(sl_u8 s) {
    char p[4096];
    if (s.len <= 0 || s.len >= (int64_t)sizeof p) return -1;
    memcpy(p, s.data, (size_t)s.len);
    p[s.len] = 0;
#ifdef _WIN32
    struct _stat64 q;
    return _stat64(p, &q) == 0 ? (double)q.st_mtime * 1000.0 : -1;
#else
    struct stat q;
    return stat(p, &q) == 0 ? (double)q.st_mtime * 1000.0 : -1;
#endif
}
