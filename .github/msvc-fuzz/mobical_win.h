// One-off shim so that 'mobical' compiles with MSVC.
// Only '--do-not-fork' works: every POSIX process call aborts.
#ifndef MOBICAL_WIN_H
#define MOBICAL_WIN_H

#include <fcntl.h>
#include <io.h>
#include <process.h>
#include <signal.h>
#include <stdlib.h>
#include <string.h>

typedef int pid_t;

// Windows only accepts these signal numbers, and the CRT aborts on others.
#define SIGBUS SIGILL
#define SIGUSR1 SIGFPE
#define SIGUSR2 SIGBREAK
#define SIGTSTP SIGABRT_COMPAT
#define SIGXCPU SIGTERM
#define SIGKILL SIGTERM

static inline pid_t fork (void) {
  abort ();
  return -1;
}
static inline pid_t wait (int *) {
  abort ();
  return -1;
}
static inline pid_t waitpid (pid_t, int *, int) {
  abort ();
  return -1;
}
static inline int kill (pid_t, int) {
  abort ();
  return -1;
}

#define WIFEXITED(S) 0
#define WEXITSTATUS(S) 0
#define WIFSTOPPED(S) 0
#define WSTOPSIG(S) 0
#define WIFSIGNALED(S) 0
#define WTERMSIG(S) 0

struct rlimit {
  unsigned long long rlim_cur, rlim_max;
};
#define RLIMIT_CPU 0
#define RLIMIT_AS 1
#define RLIMIT_CORE 2
static inline int getrlimit (int, struct rlimit *) { return -1; }
static inline int setrlimit (int, const struct rlimit *) { return -1; }

struct mobical_timeval {
  long long tv_sec, tv_usec;
};
struct rusage {
  struct mobical_timeval ru_utime, ru_stime;
  long long ru_maxrss;
};
#define RUSAGE_SELF 0
static inline int getrusage (int, struct rusage *) { return -1; }

#endif
