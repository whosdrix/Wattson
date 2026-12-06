#import "PrivateDisplay.h"
#import <objc/runtime.h>
#import <objc/message.h>
#include <dlfcn.h>

// Layout of the status struct CBBlueLightClient fills in.
typedef struct { int hour; int minute; } WSTime;
typedef struct { WSTime from; WSTime to; } WSSchedule;
typedef struct {
    BOOL active;
    BOOL enabled;
    BOOL sunSchedulePermitted;
    int mode;
    WSSchedule schedule;
    unsigned long long disableFlags;
    BOOL available;
} WSBlueLightStatus;

static void WSLoadCoreBrightness(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        dlopen("/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness", RTLD_LAZY);
    });
}

static id WSInstance(const char *className) {
    WSLoadCoreBrightness();
    Class cls = objc_getClass(className);
    if (!cls) return nil;
    return ((id (*)(id, SEL))objc_msgSend)(((id (*)(id, SEL))objc_msgSend)((id)cls, sel_registerName("alloc")), sel_registerName("init"));
}

static id WSBlueLight(void) {
    static id client;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ client = WSInstance("CBBlueLightClient"); });
    return client;
}

static id WSTrueTone(void) {
    static id client;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ client = WSInstance("CBTrueToneClient"); });
    return client;
}

static BOOL WSBlueLightStatusRead(WSBlueLightStatus *status) {
    id client = WSBlueLight();
    SEL sel = sel_registerName("getBlueLightStatus:");
    if (!client || ![client respondsToSelector:sel]) return NO;
    memset(status, 0, sizeof(*status));
    return ((BOOL (*)(id, SEL, WSBlueLightStatus *))objc_msgSend)(client, sel, status);
}

BOOL WSNightShiftAvailable(void) {
    WSBlueLightStatus s;
    return WSBlueLightStatusRead(&s) && s.available;
}

BOOL WSNightShiftEnabled(void) {
    WSBlueLightStatus s;
    return WSBlueLightStatusRead(&s) && s.enabled;
}

BOOL WSNightShiftSetEnabled(BOOL enabled) {
    id client = WSBlueLight();
    SEL sel = sel_registerName("setEnabled:");
    if (!client || ![client respondsToSelector:sel]) return NO;
    return ((BOOL (*)(id, SEL, BOOL))objc_msgSend)(client, sel, enabled);
}

static BOOL WSTrueToneBool(const char *selName) {
    id client = WSTrueTone();
    SEL sel = sel_registerName(selName);
    if (!client || ![client respondsToSelector:sel]) return NO;
    return ((BOOL (*)(id, SEL))objc_msgSend)(client, sel);
}

BOOL WSTrueToneAvailable(void) {
    return WSTrueToneBool("supported") && WSTrueToneBool("available");
}

BOOL WSTrueToneEnabled(void) {
    return WSTrueToneBool("enabled");
}

BOOL WSTrueToneSetEnabled(BOOL enabled) {
    id client = WSTrueTone();
    SEL sel = sel_registerName("setEnabled:");
    if (!client || ![client respondsToSelector:sel]) return NO;
    return ((BOOL (*)(id, SEL, BOOL))objc_msgSend)(client, sel, enabled);
}

int WSAutoBrightnessState(void) {
    id client = WSInstance("BrightnessSystemClient");
    SEL sel = sel_registerName("copyPropertyForKey:");
    if (!client || ![client respondsToSelector:sel]) return -1;
    id value = ((id (*)(id, SEL, id))objc_msgSend)(client, sel, @"DisplayBrightnessAuto");
    if (![value isKindOfClass:[NSNumber class]]) return -1;
    return [(NSNumber *)value boolValue] ? 1 : 0;
}

BOOL WSLockScreen(void) {
    static void (*lock)(void);
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        void *handle = dlopen("/System/Library/PrivateFrameworks/login.framework/Versions/Current/login", RTLD_LAZY);
        if (handle) lock = (void (*)(void))dlsym(handle, "SACLockScreenImmediate");
    });
    if (!lock) return NO;
    lock();
    return YES;
}

pid_t WSResponsiblePid(pid_t pid) {
    static pid_t (*responsible)(pid_t);
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        responsible = (pid_t (*)(pid_t))dlsym(RTLD_DEFAULT, "responsibility_get_pid_responsible_for_pid");
    });
    if (!responsible) return pid;
    pid_t result = responsible(pid);
    return result > 0 ? result : pid;
}
