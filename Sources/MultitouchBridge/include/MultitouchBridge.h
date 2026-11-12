#ifndef ABSOLUTE_TRACKPAD_MULTITOUCH_H
#define ABSOLUTE_TRACKPAD_MULTITOUCH_H
#include <stdbool.h>
#include <stdint.h>

typedef struct {
    int32_t identifier;
    float x;
    float y;
} ATContact;
typedef void (*ATFrameCallback)(const ATContact *contacts, int32_t count, double timestamp, void *context);
/// One built-in device per process. Call start/stop on the main thread.
bool ATStart(ATFrameCallback callback, void *context);
void ATStop(void);
bool ATIsRunning(void);
bool ATGetSize(double *widthMM, double *heightMM);
const char *ATLastError(void);
#endif
