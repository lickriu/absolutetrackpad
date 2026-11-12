#include "MultitouchBridge.h"
#include <dlfcn.h>
#include <math.h>
#include <pthread.h>
#include <stddef.h>

// Private ABI based on OpenMultitouchSupport's OpenMTInternal.h.
// Copyright (c) 2019 TakutoNakamura, MIT. See THIRD_PARTY_NOTICES.md.
typedef struct { float x, y; } MTPoint;
typedef struct { MTPoint position, velocity; } MTVector;
typedef struct {
    int32_t frame;
    double timestamp;
    int32_t identifier, state, fingerID, handID;
    MTVector normalized;
    float total, pressure, angle, majorAxis, minorAxis;
    MTVector absolute;
    int32_t field14, field15;
    float density;
} MTTouch;
_Static_assert(sizeof(MTTouch) == 96, "Unsupported multitouch ABI");
_Static_assert(offsetof(MTTouch, normalized) == 32, "Unsupported multitouch ABI");

typedef void *MTDevice;
typedef void (*MTCallback)(MTDevice, MTTouch *, int32_t, double, int32_t);
static void *framework;
static MTDevice device;
static void (*unregisterFrame)(MTDevice, MTCallback);
static void (*stopDevice)(MTDevice);
static void (*releaseDevice)(MTDevice);
static bool (*isRunning)(MTDevice);
static int32_t (*getSize)(MTDevice, int32_t *, int32_t *);
static pthread_mutex_t callbackLock = PTHREAD_MUTEX_INITIALIZER;
static ATFrameCallback client;
static void *clientContext;
static const char *lastError = "Trackpad input has not started.";

static void receiveFrame(MTDevice source, MTTouch *touches, int32_t count, double timestamp, int32_t frame) {
    (void)source; (void)frame;
    ATContact contacts[32];
    int32_t active = 0;
    bool invalid = count < 0 || count > 32 || (count > 0 && !touches) || !isfinite(timestamp);
    if (!invalid) {
        for (int32_t i = 0; i < count; i++) {
            if (touches[i].state < 0 || touches[i].state > 7) { invalid = true; break; }
            if (touches[i].state != 3 && touches[i].state != 4) continue;
            float x = touches[i].normalized.position.x, y = touches[i].normalized.position.y;
            if (!isfinite(x) || !isfinite(y) || x < -0.1 || x > 1.1 || y < -0.1 || y > 1.1) {
                invalid = true; break;
            }
            contacts[active++] = (ATContact){ touches[i].identifier, x, y };
        }
    }
    // Serialize with stop: no context can be used after ATStop returns.
    pthread_mutex_lock(&callbackLock);
    if (client) client(contacts, invalid ? -1 : active, timestamp, clientContext);
    pthread_mutex_unlock(&callbackLock);
}

bool ATStart(ATFrameCallback callback, void *context) {
    if (device) return true;
    if (!framework) framework = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_LAZY | RTLD_LOCAL);
    if (!framework) { lastError = "MultitouchSupport is unavailable on this Mac."; return false; }
    MTDevice (*createDevice)(void) = dlsym(framework, "MTDeviceCreateDefault");
    void (*registerFrame)(MTDevice, MTCallback) = dlsym(framework, "MTRegisterContactFrameCallback");
    void (*startDevice)(MTDevice, int32_t) = dlsym(framework, "MTDeviceStart");
    bool (*isBuiltIn)(MTDevice) = dlsym(framework, "MTDeviceIsBuiltIn");
    unregisterFrame = dlsym(framework, "MTUnregisterContactFrameCallback");
    stopDevice = dlsym(framework, "MTDeviceStop");
    releaseDevice = dlsym(framework, "MTDeviceRelease");
    isRunning = dlsym(framework, "MTDeviceIsRunning");
    getSize = dlsym(framework, "MTDeviceGetSensorSurfaceDimensions");
    if (!callback || !createDevice || !registerFrame || !startDevice || !unregisterFrame || !stopDevice || !releaseDevice || !isBuiltIn) {
        lastError = "This macOS version is missing a required trackpad API."; return false;
    }
    device = createDevice();
    if (!device) { lastError = "No built-in trackpad was found."; return false; }
    if (!isBuiltIn(device)) {
        releaseDevice(device); device = NULL;
        lastError = "The default device is not a built-in trackpad. External devices are not supported in v1.";
        return false;
    }
    pthread_mutex_lock(&callbackLock);
    client = callback; clientContext = context;
    pthread_mutex_unlock(&callbackLock);
    registerFrame(device, receiveFrame);
    startDevice(device, 0);
    if (isRunning && !isRunning(device)) {
        ATStop(); lastError = "The built-in trackpad could not start."; return false;
    }
    lastError = "";
    return true;
}

void ATStop(void) {
    pthread_mutex_lock(&callbackLock);
    client = NULL; clientContext = NULL;
    pthread_mutex_unlock(&callbackLock);
    if (device) {
        unregisterFrame(device, receiveFrame);
        stopDevice(device);
        releaseDevice(device);
        device = NULL;
    }
    // Keep the framework mapped: its own worker threads may still be unwinding.
}

bool ATIsRunning(void) { return device && (!isRunning || isRunning(device)); }
bool ATGetSize(double *widthMM, double *heightMM) {
    int32_t w = 0, h = 0;
    if (!device || !getSize || getSize(device, &w, &h) != 0 || w <= 0 || h <= 0) return false;
    *widthMM = (double)w / 100.0; *heightMM = (double)h / 100.0;
    return true;
}
const char *ATLastError(void) { return lastError; }
