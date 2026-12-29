#import <CoreGraphics/CoreGraphics.h>
#include <stdio.h>
#include <stdlib.h>

int main(int argc, char **argv) {
    if (argc < 2) {
        fprintf(stderr, "usage: warp <display id>\n");
        return 2;
    }
    CGRect bounds = CGDisplayBounds((CGDirectDisplayID)atoi(argv[1]));
    CGPoint point = CGPointMake(CGRectGetMidX(bounds), CGRectGetMidY(bounds));
    CGWarpMouseCursorPosition(point);
    CGEventRef move = CGEventCreateMouseEvent(NULL, kCGEventMouseMoved, point, kCGMouseButtonLeft);
    CGEventPost(kCGHIDEventTap, move);
    CFRelease(move);
    printf("pointer at (%g,%g) on %s\n", point.x, point.y, argv[1]);
    return 0;
}
