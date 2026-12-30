/* Opens a web address in the system's browser. The address goes to the
   opener as one argument, never through a shell. */
#include <stdint.h>
#include <string.h>
#ifdef _WIN32
#include <windows.h>
#include <shellapi.h>
#pragma comment(lib, "shell32")
#else
#include <spawn.h>
#include <sys/wait.h>
#include <signal.h>
extern char **environ;
#endif
static inline void gander_open_link(sl_u8 s) {
    char url[2048];
    int64_t n = s.len;
    if (n <= 0 || n >= (int64_t)sizeof url) return;
    memcpy(url, s.data, (size_t)n);
    url[n] = 0;
#ifdef _WIN32
    ShellExecuteA(NULL, "open", url, NULL, NULL, SW_SHOWNORMAL);
#else
#ifdef __APPLE__
    char *argv[] = { "open", url, NULL };
#else
    char *argv[] = { "xdg-open", url, NULL };
#endif
    pid_t pid;
    signal(SIGCHLD, SIG_IGN);   /* no one waits for the browser */
    posix_spawnp(&pid, argv[0], NULL, NULL, argv, environ);
#endif
}
