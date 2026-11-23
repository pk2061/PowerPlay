#import <Foundation/Foundation.h>
#include <stdarg.h>

static void PowerPlayLog(NSString *format, ...) {
    if (![[NSUserDefaults standardUserDefaults] boolForKey:@"PowerPlayConsoleLoggingEnabled"]) {
        return;
    }
    va_list arguments;
    va_start(arguments, format);
    NSLogv(format, arguments);
    va_end(arguments);
}

#define NSLog PowerPlayLog
