#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/IOKitLib.h>
#include <IOKit/hidsystem/IOHIDLib.h>
#include <IOKit/hidsystem/IOHIDShared.h>
#include <sys/file.h>
#include <sys/stat.h>
#include <fcntl.h>
#include <poll.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

// This helper owns live overrides, never CFPreferences. Parent pipe EOF, a
// missing heartbeat, or normal shutdown restores the snapshot. A journal also
// permits recovery on the next launch if the helper itself is forcibly killed.
static volatile sig_atomic_t stopping = 0;
static void stopSignal(int signalNumber) { (void)signalNumber; stopping = 1; }
static double monotonicTime(void) {
    struct timespec time;
    clock_gettime(CLOCK_MONOTONIC, &time);
    return (double)time.tv_sec + (double)time.tv_nsec/1e9;
}
static const char *keys[] = {
    "Clicking", "Dragging", "DragLock", "TrackpadThreeFingerDrag",
    "TrackpadScroll", "TrackpadHorizScroll", "TrackpadMomentumScroll",
    "TrackpadPinch", "TrackpadRotate", "TrackpadThreeFingerHorizSwipeGesture",
    "TrackpadThreeFingerVertSwipeGesture", "TrackpadFourFingerHorizSwipeGesture",
    "TrackpadFourFingerVertSwipeGesture", "TrackpadFourFingerPinchGesture",
    "TrackpadFiveFingerPinchGesture", "TrackpadThreeFingerTapGesture",
    "TrackpadTwoFingerDoubleTapGesture", "TrackpadTwoFingerFromRightEdgeSwipeGesture"
};

static bool disabled(CFTypeRef value) {
    if (!value) return false;
    if (CFGetTypeID(value) == CFBooleanGetTypeID()) return !CFBooleanGetValue(value);
    if (CFGetTypeID(value) == CFNumberGetTypeID()) {
        double number = 1; CFNumberGetValue(value, kCFNumberDoubleType, &number); return number == 0;
    }
    return false;
}

static CFDictionaryRef loadJournal(const char *path) {
    FILE *file = fopen(path, "rb");
    if (!file) return NULL;
    fseek(file, 0, SEEK_END); long length = ftell(file); rewind(file);
    if (length <= 0 || length > 65536) { fclose(file); return NULL; }
    UInt8 *bytes = malloc((size_t)length);
    if (!bytes) { fclose(file); return NULL; }
    size_t count = fread(bytes, 1, (size_t)length, file); fclose(file);
    CFDataRef data = CFDataCreate(NULL, bytes, (CFIndex)count); free(bytes);
    CFPropertyListRef list = CFPropertyListCreateWithData(NULL, data, kCFPropertyListImmutable, NULL, NULL); CFRelease(data);
    if (!list || CFGetTypeID(list) != CFDictionaryGetTypeID()) { if(list) CFRelease(list); return NULL; }
    return list;
}

static bool saveJournal(CFDictionaryRef values, const char *path) {
    CFDataRef data = CFPropertyListCreateData(NULL, values, kCFPropertyListBinaryFormat_v1_0, 0, NULL);
    if (!data) return false;
    char temporary[4096];
    if (snprintf(temporary, sizeof temporary, "%s.tmp", path) >= (int)sizeof temporary) { CFRelease(data); return false; }
    int fd = open(temporary, O_CREAT | O_TRUNC | O_WRONLY | O_NOFOLLOW, 0600);
    bool ok = fd >= 0;
    if (ok) {
        ssize_t length = CFDataGetLength(data);
        ok = write(fd, CFDataGetBytePtr(data), (size_t)length) == length && fsync(fd) == 0;
        close(fd);
        if (ok) ok = rename(temporary, path) == 0;
    }
    if (!ok) unlink(temporary);
    CFRelease(data); return ok;
}

static bool restore(io_connect_t connection, CFDictionaryRef originals) {
    bool ok = true;
    for (size_t i = 0; i < sizeof(keys)/sizeof(keys[0]); i++) {
        CFStringRef key = CFStringCreateWithCString(NULL, keys[i], kCFStringEncodingUTF8);
        CFTypeRef value = CFDictionaryGetValue(originals, key);
        if (value) {
            if (IOHIDSetCFTypeParameter(connection, key, value) != KERN_SUCCESS) ok = false;
            CFTypeRef readback = NULL;
            if (IOHIDCopyCFTypeParameter(connection, key, &readback) != KERN_SUCCESS || !readback || !CFEqual(value, readback)) ok = false;
            if (readback) CFRelease(readback);
        }
        CFRelease(key);
    }
    return ok;
}

int main(int argc, char **argv) {
    if (argc != 4 || (strcmp(argv[1], "--watch") && strcmp(argv[1], "--restore"))) return 64;
    bool watch = !strcmp(argv[1], "--watch");
    pid_t parent = (pid_t)strtol(argv[2], NULL, 10);
    if (watch && (parent <= 1 || parent != getppid())) return 64;
    const char *journal = argv[3];
    signal(SIGPIPE, SIG_IGN); signal(SIGTERM, stopSignal); signal(SIGINT, stopSignal); signal(SIGHUP, stopSignal);
    setvbuf(stdout, NULL, _IONBF, 0);
    char lockPath[4096];
    if (snprintf(lockPath, sizeof lockPath, "%s.lock", journal) >= (int)sizeof lockPath) return 64;
    int lockFD = open(lockPath, O_CREAT | O_RDWR | O_NOFOLLOW, 0600);
    if (lockFD < 0 || flock(lockFD, LOCK_EX | LOCK_NB) != 0) { puts("ERROR Another trackpad session is already active."); return 1; }
    io_service_t service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOHIDSystem"));
    io_connect_t connection = 0;
    kern_return_t status = service ? IOServiceOpen(service, mach_task_self(), kIOHIDParamConnectType, &connection) : KERN_FAILURE;
    if (service) IOObjectRelease(service);
    if (status != KERN_SUCCESS) { puts("ERROR macOS denied access to live trackpad settings."); close(lockFD); return 1; }
    CFDictionaryRef stale = loadJournal(journal);
    if (access(journal, F_OK) == 0 && !stale) {
        puts("ERROR The recovery journal is unreadable. Settings were not changed."); IOServiceClose(connection); close(lockFD); return 1;
    }
    if (stale) {
        bool restored = restore(connection, stale); CFRelease(stale);
        if (!restored) { puts("ERROR Previous gesture settings could not be restored. Recovery journal retained."); IOServiceClose(connection); close(lockFD); return 1; }
        unlink(journal);
    }
    if (!watch) { puts("RESTORED"); IOServiceClose(connection); close(lockFD); return 0; }

    CFMutableDictionaryRef originals = CFDictionaryCreateMutable(NULL, 0, &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
    bool ok = true;
    for (size_t i = 0; i < sizeof(keys)/sizeof(keys[0]); i++) {
        CFStringRef key = CFStringCreateWithCString(NULL, keys[i], kCFStringEncodingUTF8);
        CFTypeRef value = NULL;
        if (IOHIDCopyCFTypeParameter(connection, key, &value) == KERN_SUCCESS && value &&
            (CFGetTypeID(value) == CFBooleanGetTypeID() || CFGetTypeID(value) == CFNumberGetTypeID())) {
            CFDictionarySetValue(originals, key, value);
        } else if (i == 0 || i == 3) ok = false; // Must support tapping and three-finger drag.
        if (value) CFRelease(value);
        CFRelease(key);
    }
    if (!ok || !saveJournal(originals, journal)) {
        puts("ERROR Could not safely snapshot live gesture settings. Settings were not changed.");
        CFRelease(originals); IOServiceClose(connection); close(lockFD); return 1;
    }
    for (size_t i = 0; i < sizeof(keys)/sizeof(keys[0]); i++) {
        CFStringRef key = CFStringCreateWithCString(NULL, keys[i], kCFStringEncodingUTF8);
        CFTypeRef original = CFDictionaryGetValue(originals, key);
        if (original) {
            int zero = 0;
            CFTypeRef value = CFGetTypeID(original) == CFBooleanGetTypeID() ? CFRetain(kCFBooleanFalse) : CFNumberCreate(NULL, kCFNumberIntType, &zero);
            if (IOHIDSetCFTypeParameter(connection, key, value) != KERN_SUCCESS) ok = false;
            CFTypeRef readback = NULL;
            if (IOHIDCopyCFTypeParameter(connection, key, &readback) != KERN_SUCCESS || !disabled(readback)) ok = false;
            if (readback) CFRelease(readback);
            CFRelease(value);
        }
        CFRelease(key);
    }
    if (ok) {
        puts("READY");
        double heartbeat = monotonicTime();
        while (!stopping && getppid() == parent && monotonicTime()-heartbeat < 3.0) {
            struct pollfd fd = {STDIN_FILENO, POLLIN | POLLHUP, 0};
            int result = poll(&fd, 1, 200);
            if (result > 0) {
                char bytes[64]; ssize_t count = read(STDIN_FILENO, bytes, sizeof bytes);
                if (count <= 0) break;
                heartbeat = monotonicTime();
            } else if (result < 0 && !stopping) break;
        }
    } else puts("ERROR Live gesture settings could not be verified. Restoring original settings.");
    bool restored = restore(connection, originals);
    if (restored) { unlink(journal); puts("RESTORED"); }
    else puts("ERROR Gesture restoration failed. Recovery journal retained for the next launch.");
    CFRelease(originals); IOServiceClose(connection); close(lockFD);
    return ok && restored ? 0 : 1;
}
