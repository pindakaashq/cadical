// One-off shim: without 'fork', mobical's shared memory is ordinary memory.
#include <stddef.h>
#include <stdlib.h>

#define PROT_READ 1
#define PROT_WRITE 2
#define MAP_SHARED 1
#define MAP_ANONYMOUS 2

static inline void *mmap (void *, size_t size, int, int, int, long long) {
  return calloc (1, size);
}
static inline int munmap (void *address, size_t) {
  free (address);
  return 0;
}
