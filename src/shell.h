/* What a window needs from the desktop beyond gfx: files dropped on it, the
   light or dark theme, the language, its size and icon, and starting the
   player anew with another file. SDL is in the program already; only what is
   used of its headers is repeated here. */
#include <stdint.h>
#include <stdbool.h>
#include <string.h>
#include <stdlib.h>
#include <stdio.h>
#ifdef _WIN32
#include <windows.h>
#include <process.h>
#define OJ_CALL __cdecl
#else
#include <unistd.h>
#define OJ_CALL
#endif

typedef struct { uint32_t type, reserved; uint64_t time; uint32_t window; float x, y; const char *source, *data; } oj_drop;
typedef struct { const char *language, *country; } oj_locale;
typedef struct { int x, y, w, h; } oj_rect;
typedef bool (OJ_CALL *oj_watch)(void *, void *);
extern bool OJ_CALL SDL_AddEventWatch(oj_watch, void *);
extern int OJ_CALL SDL_GetSystemTheme(void);
extern oj_locale **OJ_CALL SDL_GetPreferredLocales(int *);
extern void **OJ_CALL SDL_GetWindows(int *);
extern bool OJ_CALL SDL_SetWindowSize(void *, int, int);
extern bool OJ_CALL SDL_GetWindowSize(void *, int *, int *);
extern bool OJ_CALL SDL_SetWindowPosition(void *, int, int);
extern bool OJ_CALL SDL_GetWindowPosition(void *, int *, int *);
extern uint32_t OJ_CALL SDL_GetDisplayForWindow(void *);
extern bool OJ_CALL SDL_GetDisplayUsableBounds(uint32_t, oj_rect *);
extern void *OJ_CALL SDL_CreateSurfaceFrom(int, int, uint32_t, void *, int);
extern void OJ_CALL SDL_DestroySurface(void *);
extern bool OJ_CALL SDL_SetWindowIcon(void *, void *);
extern uint64_t OJ_CALL SDL_GetTicks(void);
extern void OJ_CALL SDL_free(void *);

static char oj_path[8192];
static int oj_len;                   /* a file waits to be taken */
static bool oj_over;
static uint64_t oj_seen;
static bool oj_swf(const char *s) {
    size_t n = strlen(s);
    return n > 4 && s[n - 4] == '.' && (s[n - 3] | 32) == 's' && (s[n - 2] | 32) == 'w' && (s[n - 1] | 32) == 'f';
}
static bool OJ_CALL oj_event(void *u, void *e) {
    const oj_drop *d = (const oj_drop *)e;
    (void)u;
    switch (d->type) {
        case 0x1000:                 /* a file; of several the first movie counts */
            if (d->data && strlen(d->data) < sizeof oj_path && (!oj_len || (!oj_swf(oj_path) && oj_swf(d->data)))) {
                strcpy(oj_path, d->data);
                oj_len = (int)strlen(oj_path);
            }
            break;
        case 0x1002: case 0x1004: oj_over = true; oj_seen = SDL_GetTicks(); break;
        case 0x1003: oj_over = false; break;
    }
    return true;
}
static void *oj_window(void) {
    int n = 0;
    void **w = SDL_GetWindows(&n), *r = w && n > 0 ? w[0] : NULL;
    SDL_free(w);
    return r;
}
static inline void gander_drops(void) { SDL_AddEventWatch(oj_event, NULL); }
static inline uint8_t gander_hover(void) { return oj_over && SDL_GetTicks() - oj_seen < 1500; }
/* The bytes of a dropped file's path, or 0. */
static inline int64_t gander_dropped(sl_u8 out) {
    int64_t n = oj_len <= out.len ? oj_len : 0;
    if (n > 0) memcpy(out.data, oj_path, (size_t)n);
    oj_len = 0;
    return n;
}

static bool oj_read(const char *dir, const char *name, char *buf, size_t cap) {
    char p[4096];
    if (!dir || snprintf(p, sizeof p, "%s/%s", dir, name) >= (int)sizeof p) return false;
    FILE *f = fopen(p, "rb");
    if (!f) return false;
    size_t n = fread(buf, 1, cap - 1, f);
    buf[n] = 0;
    fclose(f);
    return n > 0;
}
/* Where the desktop does not tell SDL its theme: what its settings say. */
static int oj_guess(void) {
#if !defined(_WIN32) && !defined(__APPLE__)
    static char b[65536];
    char cfg[2048];
    const char *g = getenv("GTK_THEME"), *x = getenv("XDG_CONFIG_HOME"), *h = getenv("HOME"), *d = getenv("XDG_CURRENT_DESKTOP");
    if (g && *g) return strstr(g, "dark") || strstr(g, "Dark") ? 2 : 1;
    if (x && *x) snprintf(cfg, sizeof cfg, "%s", x); else snprintf(cfg, sizeof cfg, "%s/.config", h ? h : "");
    if (d && strstr(d, "KDE") && oj_read(cfg, "kdeglobals", b, sizeof b)) {
        char *s = strstr(b, "[Colors:Window]"), *e = s ? strstr(s + 1, "\n[") : NULL, *k;
        if (e) *e = 0;
        int r, gr, bl;
        if (s && (k = strstr(s, "\nBackgroundNormal=")) && sscanf(k + 18, "%d,%d,%d", &r, &gr, &bl) == 3) return r * 3 + gr * 6 + bl < 1280 ? 2 : 1;
    }
    FILE *p = popen("gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null", "r");
    if (p) {
        size_t n = fread(b, 1, 255, p);
        b[n] = 0;
        pclose(p);
        if (strstr(b, "prefer-dark")) return 2;
        if (strstr(b, "prefer-light")) return 1;
    }
    for (int i = 0; i < 2; i++)
        if (oj_read(cfg, i ? "gtk-3.0/settings.ini" : "gtk-4.0/settings.ini", b, sizeof b)) {
            char *k = strstr(b, "gtk-application-prefer-dark-theme"), *t = strstr(b, "gtk-theme-name");
            if (k && (k = strchr(k, '=')) && (strspn(k, "= ") , k += strspn(k, "= "), *k == '1' || *k == 't')) return 2;
            if (t) { t[strcspn(t, "\n")] = 0; if (strstr(t, "dark") || strstr(t, "Dark")) return 2; }
        }
#endif
    return 1;
}
static inline uint8_t gander_dark(void) {
    static int guess;
    int t = SDL_GetSystemTheme();
    if (t == 0) { if (!guess) guess = oj_guess(); t = guess; }
    return t == 2;
}
static inline uint8_t gander_polish(void) {
    int n = 0;
    oj_locale **l = SDL_GetPreferredLocales(&n);
    bool r = l && n > 0 && l[0]->language && !strcmp(l[0]->language, "pl");
    SDL_free(l);
    return r;
}
/* Gives the window a size, about the same middle and inside the screen. */
static inline void gander_size(int64_t w, int64_t h) {
    void *win = oj_window();
    int x, y, ow, oh;
    oj_rect r;
    if (!win) return;
    bool at = SDL_GetWindowPosition(win, &x, &y) && SDL_GetWindowSize(win, &ow, &oh);
    if (SDL_GetDisplayUsableBounds(SDL_GetDisplayForWindow(win), &r) && r.w > 200 && r.h > 200) {
        double k = 1;                /* room for the frame */
        if (w > r.w - 16) k = (r.w - 16) / (double)w;
        if (h * k > r.h - 48) k = (r.h - 48) / (double)h;
        w = (int64_t)(w * k); h = (int64_t)(h * k);
        if (at) {
            x += (int)((ow - w) / 2); y += (int)((oh - h) / 2);
            if (x + w > r.x + r.w) x = (int)(r.x + r.w - w);
            if (y + h > r.y + r.h) y = (int)(r.y + r.h - h);
            if (x < r.x) x = r.x;
            if (y < r.y + 36) y = r.y + 36;
        }
    } else at = false;
    SDL_SetWindowSize(win, (int)w, (int)h);
    if (at) SDL_SetWindowPosition(win, x, y);
}
static inline void gander_icon(sl_u32 px, int64_t w, int64_t h) {
    void *win = oj_window(), *s = win && px.len == w * h ? SDL_CreateSurfaceFrom((int)w, (int)h, 0x16362004u, px.data, (int)w * 4) : NULL;
    if (s) { SDL_SetWindowIcon(win, s); SDL_DestroySurface(s); }
}
/* Starts this program again with these arguments, one a line, the program
   itself first. Comes back only if that fails, or on Windows once it runs. */
static inline void gander_again(sl_u8 args) {
    char *b = (char *)malloc((size_t)args.len + 1), *v[64];
    int n = 0;
    if (!b) return;
    memcpy(b, args.data, (size_t)args.len);
    b[args.len] = 0;
    for (char *p = b; *p && n < 63; ) {
        char *e = strchr(p, '\n');
        v[n++] = p;
        if (!e) break;
        *e = 0;
        p = e + 1;
    }
    v[n] = NULL;
    if (n) {
#ifdef _WIN32
        static wchar_t w[64][2100]; const wchar_t *wv[64]; wchar_t self[4096];
        for (int i = 0; i < n; i++) {   /* a file name holds no quotes */
            w[i][0] = '"';
            int k = MultiByteToWideChar(CP_UTF8, 0, v[i], -1, w[i] + 1, 2090);
            if (k < 1) { free(b); return; }
            w[i][k] = '"'; w[i][k + 1] = 0;
            wv[i] = w[i];
        }
        wv[n] = NULL;
        GetModuleFileNameW(NULL, self, 4096);
        _wspawnv(_P_NOWAIT, self, wv);
#else
        fflush(NULL);
        execv("/proc/self/exe", v);
        execvp(v[0], v);
#endif
    }
    free(b);
}
