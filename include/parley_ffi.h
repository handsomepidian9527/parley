#ifndef PARLEY_FFI_H
#define PARLEY_FFI_H
#ifdef __cplusplus
extern "C" {
#endif
// UTF-8 NUL-terminated JSON input. Free every non-null result exactly once.
char *parley_invoke(const char *input);
void parley_free_string(char *result);
#ifdef __cplusplus
}
#endif
#endif
