#import <AppKit/AppKit.h>
#import <CoreGraphics/CoreGraphics.h>

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        for (NSScreen *screen in NSScreen.screens) {
            NSRect f = screen.frame, v = screen.visibleFrame;
            printf("screen frame=(%g,%g %gx%g) visible=(%g,%g %gx%g) scale=%g id=%u\n",
                   f.origin.x, f.origin.y, f.size.width, f.size.height,
                   v.origin.x, v.origin.y, v.size.width, v.size.height,
                   screen.backingScaleFactor,
                   [screen.deviceDescription[@"NSScreenNumber"] unsignedIntValue]);
        }
        NSArray *list = CFBridgingRelease(CGWindowListCopyWindowInfo(kCGWindowListOptionAll, kCGNullWindowID));
        for (NSDictionary *w in list) {
            NSString *owner = w[(id)kCGWindowOwnerName];
            if (![owner.lowercaseString isEqualToString:@"dupin"]) continue;
            CGRect b;
            CGRectMakeWithDictionaryRepresentation((CFDictionaryRef)w[(id)kCGWindowBounds], &b);
            if (b.size.width < 100) continue;
            printf("window bounds=(%g,%g %gx%g) onscreen=%d layer=%d alpha=%g\n",
                   b.origin.x, b.origin.y, b.size.width, b.size.height,
                   [w[(id)kCGWindowIsOnscreen] intValue], [w[(id)kCGWindowLayer] intValue],
                   [w[(id)kCGWindowAlpha] doubleValue]);
        }
    }
    return 0;
}
