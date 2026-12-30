/* A file dialog that does not hold up the movie. On Linux it is zenity or
   kdialog, started without a shell; elsewhere, or without those, SDL's.
   Filters come one a line: description, tab, patterns with spaces between. */
#include <stdint.h>
#include <stdbool.h>
#include <string.h>
#include <stdlib.h>
#include <stdio.h>
#ifndef _WIN32
#include <spawn.h>
#include <signal.h>
#include <unistd.h>
#include <fcntl.h>
#include <errno.h>
extern char **environ;
#endif

#define GD_MAX 65536
static char gd_out[GD_MAX];          /* the chosen paths, one a line */
static int gd_len;

/* ---- SDL: what of its header is needed ---- */
typedef struct { const char *name, *pattern; } gd_filter;
#ifdef _WIN32
#define GD_CALL __cdecl
#else
#define GD_CALL
#endif
typedef void (GD_CALL *gd_callback)(void *, const char *const *, int);
extern void GD_CALL SDL_ShowOpenFileDialog(gd_callback, void *, void *, const gd_filter *, int, const char *, bool);
extern void GD_CALL SDL_ShowSaveFileDialog(gd_callback, void *, void *, const gd_filter *, int, const char *);
extern void *GD_CALL SDL_GetKeyboardFocus(void);
extern const char *GD_CALL SDL_GetError(void);
extern void GD_CALL SDL_MemoryBarrierReleaseFunction(void);
extern void GD_CALL SDL_MemoryBarrierAcquireFunction(void);

static volatile int gd_sdl_done;     /* set from whatever thread SDL answers on */
static void GD_CALL gd_answer(void *u, const char *const *files, int filter) {
    (void)u; (void)filter;
    gd_len = 0;
    if (!files) fprintf(stderr, "gander: no file dialog: %s\n"
#if !defined(_WIN32) && !defined(__APPLE__)
        "gander: install zenity or kdialog\n"
#endif
        , SDL_GetError());
    else for (; *files; files++) {
        size_t n = strlen(*files);
        if (gd_len + n + 1 >= GD_MAX) break;
        memcpy(gd_out + gd_len, *files, n);
        gd_len += (int)n;
        gd_out[gd_len++] = '\n';
    }
    SDL_MemoryBarrierReleaseFunction();
    gd_sdl_done = 1;
}
static void gd_sdl(bool save, bool many, const char *name, const char *filters) {
    static char text[8192];          /* SDL reads these until it answers */
    static gd_filter list[32];
    int n = 0;
    snprintf(text, sizeof text, "%s", filters);
    for (char *p = text; *p && n < 32; ) {
        char *tab = strchr(p, '\t'), *end = strchr(p, '\n');
        if (!tab || !end) break;
        *tab = 0; *end = 0;
        /* SDL wants bare extensions, "png;jpg", or a lone star. */
        char *w = tab + 1, *pat = tab + 1; bool all = false;
        for (char *q = strtok(tab + 1, " "); q; q = strtok(NULL, " ")) {
            size_t k;
            if (q[0] == '*' && q[1] == '.') q += 2; else { all = true; break; }
            k = strlen(q);
            for (size_t i = 0; i < k; i++) if (q[i] == '*' || q[i] == '?') all = true;
            if (all) break;
            if (w != pat) *w++ = ';';
            memmove(w, q, k); w += k;
        }
        if (all || w == pat) { pat[0] = '*'; pat[1] = 0; } else *w = 0;   /* "*" and its end fit: a pattern has at least one character */
        list[n].name = p; list[n].pattern = pat; n++;
        p = end + 1;
    }
    gd_sdl_done = 0;
    if (save) SDL_ShowSaveFileDialog(gd_answer, NULL, SDL_GetKeyboardFocus(), NULL, 0, *name ? name : NULL);
    else SDL_ShowOpenFileDialog(gd_answer, NULL, SDL_GetKeyboardFocus(), n ? list : NULL, n, NULL, many);
}

#if !defined(_WIN32) && !defined(__APPLE__)
static int gd_pipe = -1;
static bool gd_start(char **argv) {
    int p[2]; pid_t pid;
    posix_spawn_file_actions_t fa; posix_spawnattr_t at; sigset_t def;
    if (pipe(p) != 0) return false;
    fcntl(p[0], F_SETFD, FD_CLOEXEC); fcntl(p[1], F_SETFD, FD_CLOEXEC);
    fcntl(p[0], F_SETFL, O_NONBLOCK);
    posix_spawn_file_actions_init(&fa);
    posix_spawn_file_actions_adddup2(&fa, p[1], 1);
    posix_spawnattr_init(&at);
    sigemptyset(&def); sigaddset(&def, SIGCHLD); sigaddset(&def, SIGPIPE);
    posix_spawnattr_setsigdefault(&at, &def);
    posix_spawnattr_setflags(&at, POSIX_SPAWN_SETSIGDEF);
    signal(SIGCHLD, SIG_IGN);        /* no one waits for it: the closed pipe says it is over */
    int r = posix_spawnp(&pid, argv[0], &fa, &at, argv, environ);
    posix_spawn_file_actions_destroy(&fa); posix_spawnattr_destroy(&at);
    close(p[1]);
    if (r != 0) { close(p[0]); return false; }
    gd_pipe = p[0];
    return true;
}
static bool gd_zenity(bool save, bool many, const char *name, const char *filters) {
    static char text[16384];
    char *argv[48]; int n = 0; size_t used = 0;
    argv[n++] = "zenity"; argv[n++] = "--file-selection"; argv[n++] = "--separator=\n";
    if (save) { argv[n++] = "--save"; argv[n++] = "--confirm-overwrite"; }
    if (many) argv[n++] = "--multiple";
    if (*name) { int k = snprintf(text, 1024, "--filename=%s", name); argv[n++] = text; used = (size_t)(k < 1023 ? k : 1023) + 1; }
    for (const char *p = filters; *p && n < 40; ) {
        const char *tab = strchr(p, '\t'), *end = strchr(p, '\n');
        if (!tab || !end) break;
        size_t room = sizeof text - used;
        int k = snprintf(text + used, room, "--file-filter=%.*s | %.*s", (int)(tab - p), p, (int)(end - tab - 1), tab + 1);
        if (k < 0 || (size_t)k >= room) break;
        argv[n++] = text + used; used += (size_t)k + 1;
        p = end + 1;
    }
    argv[n] = NULL;
    return gd_start(argv);
}
static bool gd_kdialog(bool save, bool many, const char *name, const char *filters) {
    static char text[16384], start[1200];
    char *argv[12]; int n = 0; size_t used = 0;
    argv[n++] = "kdialog";
    if (many) { argv[n++] = "--multiple"; argv[n++] = "--separate-output"; }
    argv[n++] = save ? "--getsavefilename" : "--getopenfilename";
    snprintf(start, sizeof start, "./%s", save ? name : "");
    argv[n++] = start;
    text[0] = 0;
    for (const char *p = filters; *p; ) {      /* "Name (*.a *.b)", a line each */
        const char *tab = strchr(p, '\t'), *end = strchr(p, '\n');
        if (!tab || !end) break;
        size_t room = sizeof text - used, len = 0;
        while (p + len < tab && p[len] != '(') len++;
        while (len > 0 && p[len - 1] == ' ') len--;
        int k = snprintf(text + used, room, "%s%.*s (%.*s)", used ? "\n" : "", (int)len, p, (int)(end - tab - 1), tab + 1);
        if (k < 0 || (size_t)k >= room) { text[used] = 0; break; }
        used += (size_t)k;
        p = end + 1;
    }
    if (used) argv[n++] = text;
    argv[n] = NULL;
    return gd_start(argv);
}
#endif

static inline void gander_dialog_open(int64_t save, int64_t many, sl_u8 name, sl_u8 filters) {
    static char nm[1024], fl[8192];
    size_t a = name.len < (int64_t)sizeof nm ? (size_t)name.len : 0;
    size_t b = filters.len < (int64_t)sizeof fl ? (size_t)filters.len : 0;
    if (a) memcpy(nm, name.data, a);
    if (b) memcpy(fl, filters.data, b);
    nm[a] = 0; fl[b] = 0;
    gd_len = 0;
#if !defined(_WIN32) && !defined(__APPLE__)
    const char *desk = getenv("XDG_CURRENT_DESKTOP");
    bool kde = desk && strstr(desk, "KDE");
    if (kde && gd_kdialog(save, many, nm, fl)) return;
    if (gd_zenity(save, many, nm, fl)) return;
    if (!kde && gd_kdialog(save, many, nm, fl)) return;
#endif
    gd_sdl(save != 0, many != 0, nm, fl);
}

/* -1 while the dialog is open, then how many bytes of paths were put in out. */
static inline int64_t gander_dialog_poll(sl_u8 out) {
#if !defined(_WIN32) && !defined(__APPLE__)
    if (gd_pipe >= 0) {
        for (;;) {
            char spill[256];
            bool full = gd_len >= GD_MAX;
            ssize_t n = full ? read(gd_pipe, spill, sizeof spill) : read(gd_pipe, gd_out + gd_len, (size_t)(GD_MAX - gd_len));
            if (n > 0) { if (!full) gd_len += (int)n; continue; }
            if (n < 0 && errno == EINTR) continue;
            if (n < 0 && (errno == EAGAIN || errno == EWOULDBLOCK)) return -1;
            break;
        }
        close(gd_pipe);
        gd_pipe = -1;
    } else
#endif
    {
        if (!gd_sdl_done) return -1;
        SDL_MemoryBarrierAcquireFunction();
        gd_sdl_done = 0;
    }
    int64_t n = gd_len < out.len ? gd_len : out.len;
    if (n > 0) memcpy(out.data, gd_out, (size_t)n);
    return n;
}
