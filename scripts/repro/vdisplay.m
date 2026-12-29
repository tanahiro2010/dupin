#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#include <signal.h>

@interface CGVirtualDisplayMode : NSObject
- (instancetype)initWithWidth:(unsigned int)width height:(unsigned int)height refreshRate:(double)refreshRate;
@end

@interface CGVirtualDisplaySettings : NSObject
@property(nonatomic) unsigned int hiDPI;
@property(retain, nonatomic) NSArray *modes;
@end

@interface CGVirtualDisplayDescriptor : NSObject
@property(retain, nonatomic) dispatch_queue_t queue;
@property(retain, nonatomic) NSString *name;
@property(nonatomic) unsigned int maxPixelsWide;
@property(nonatomic) unsigned int maxPixelsHigh;
@property(nonatomic) CGSize sizeInMillimeters;
@property(nonatomic) unsigned int vendorID;
@property(nonatomic) unsigned int productID;
@property(nonatomic) unsigned int serialNum;
@end

@interface CGVirtualDisplay : NSObject
@property(readonly, nonatomic) unsigned int displayID;
- (instancetype)initWithDescriptor:(CGVirtualDisplayDescriptor *)descriptor;
- (BOOL)applySettings:(CGVirtualDisplaySettings *)settings;
@end

static void stop(int signal) { _exit(0); }

static BOOL make_main(CGDirectDisplayID display) {
    CGDirectDisplayID previous = CGMainDisplayID();
    if (previous == display) return YES;
    CGDisplayConfigRef config;
    if (CGBeginDisplayConfiguration(&config) != kCGErrorSuccess) return NO;
    CGRect bounds = CGDisplayBounds(display);
    CGConfigureDisplayOrigin(config, display, 0, 0);
    if (getenv("VD_MIRROR")) {
        CGConfigureDisplayMirrorOfDisplay(config, previous, display);
    } else {
        CGConfigureDisplayOrigin(config, previous, (int32_t)bounds.size.width, 0);
    }
    return CGCompleteDisplayConfiguration(config, kCGConfigureForSession) == kCGErrorSuccess;
}

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc < 4) {
            fprintf(stderr, "usage: vdisplay <width> <height> <hidpi 0|1> [main]\n");
            return 2;
        }
        unsigned int width = (unsigned int)atoi(argv[1]);
        unsigned int height = (unsigned int)atoi(argv[2]);
        unsigned int hidpi = (unsigned int)atoi(argv[3]);

        CGVirtualDisplayDescriptor *descriptor = [[CGVirtualDisplayDescriptor alloc] init];
        descriptor.queue = dispatch_get_main_queue();
        descriptor.name = @"Repro External";
        descriptor.maxPixelsWide = width * (hidpi ? 2 : 1);
        descriptor.maxPixelsHigh = height * (hidpi ? 2 : 1);
        descriptor.sizeInMillimeters = CGSizeMake(width * 0.25, height * 0.25);
        descriptor.vendorID = 0x1234;
        descriptor.productID = 0x5678;
        descriptor.serialNum = getenv("VD_SERIAL") ? (unsigned int)atoi(getenv("VD_SERIAL")) : 1;

        CGVirtualDisplay *display = [[CGVirtualDisplay alloc] initWithDescriptor:descriptor];
        if (!display) {
            fprintf(stderr, "could not create the virtual display\n");
            return 1;
        }
        CGVirtualDisplaySettings *settings = [[CGVirtualDisplaySettings alloc] init];
        settings.hiDPI = hidpi;
        settings.modes = @[[[CGVirtualDisplayMode alloc] initWithWidth:width height:height refreshRate:60.0]];
        if (![display applySettings:settings]) {
            fprintf(stderr, "could not apply settings\n");
            return 1;
        }
        if (argc > 4 && strcmp(argv[4], "main") == 0) {
            BOOL promoted = NO;
            for (int attempt = 0; attempt < 50 && !promoted; attempt++) {
                [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.1]];
                promoted = make_main(display.displayID) && CGMainDisplayID() == display.displayID;
            }
            printf("main %u (wanted %u)\n", CGMainDisplayID(), display.displayID);
        }
        printf("display %u\n", display.displayID);
        fflush(stdout);
        signal(SIGTERM, stop);
        signal(SIGINT, stop);
        [[NSRunLoop mainRunLoop] run];
    }
    return 0;
}
