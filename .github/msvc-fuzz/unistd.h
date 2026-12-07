// One-off shim, included after the standard C++ headers.
#include <fcntl.h>
#include <io.h>
#include <string.h>

// Mobical redirects its output to '/dev/null', which is 'NUL' on Windows.
static inline int mobical_open (const char *path, int flags) {
  return _open (strcmp (path, "/dev/null") ? path : "NUL", flags);
}
#define open mobical_open
