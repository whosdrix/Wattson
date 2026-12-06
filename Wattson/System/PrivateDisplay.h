// Thin wrappers around private macOS frameworks (CoreBrightness, login, libquarantine).
// Every call is resolved at runtime, so a missing symbol degrades to "unavailable"
// instead of crashing or failing to link.

#import <Foundation/Foundation.h>
#include <sys/types.h>

NS_ASSUME_NONNULL_BEGIN

/// Night Shift is supported on this Mac.
BOOL WSNightShiftAvailable(void);
/// Night Shift is currently on (manually or by schedule).
BOOL WSNightShiftEnabled(void);
BOOL WSNightShiftSetEnabled(BOOL enabled);

BOOL WSTrueToneAvailable(void);
BOOL WSTrueToneEnabled(void);
BOOL WSTrueToneSetEnabled(BOOL enabled);

/// Returns 1 when automatic brightness is on, 0 when off, -1 when unknown.
int WSAutoBrightnessState(void);

/// Locks the screen immediately. Returns NO if the private symbol is missing.
BOOL WSLockScreen(void);

/// The process macOS charges energy to (e.g. the browser for its helpers). Falls back to pid.
pid_t WSResponsiblePid(pid_t pid);

NS_ASSUME_NONNULL_END
