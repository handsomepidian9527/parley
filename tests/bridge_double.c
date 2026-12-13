#include "parley_ffi.h"
#include <stdlib.h>
#include <string.h>

// Test double for the Swift wrapper. Never packaged or linked into the app.
char *parley_invoke(const char *input) {
  if (strcmp(input, "{\"op\":\"ping\"}") == 0)
    return strdup("{\"ok\":\"pong\"}");
  if (strcmp(input, "{\"op\":\"version\"}") == 0)
    return strdup("{\"version\":\"0.1.0\"}");
  return strdup("{\"error\":\"invalid_input\"}");
}
void parley_free_string(char *result) { free(result); }
