// A second display of the person, for the tests:   display WIDTH HEIGHT SCALE [main]
// It appears at the right of the main display and stays until input closes. It prints one line when it is ready. With scale 2 it
// is a Retina display, which a test machine does not have. With "main" it is the main display, and the old one lies at its right.
#import <AppKit/AppKit.h>

@interface NSObject (VirtualDisplay)
- (void)setMaxPixelsWide:(unsigned)n;
- (void)setMaxPixelsHigh:(unsigned)n;
- (void)setSizeInMillimeters:(CGSize)s;
- (void)setVendorID:(unsigned)n;
- (void)setProductID:(unsigned)n;
- (void)setSerialNum:(unsigned)n;
- (void)setQueue:(dispatch_queue_t)q;
- (void)setHiDPI:(unsigned)n;
- (void)setModes:(NSArray *)m;
- (id)initWithWidth:(unsigned)w height:(unsigned)h refreshRate:(double)r;
- (id)initWithDescriptor:(id)d;
- (BOOL)applySettings:(id)s;
- (unsigned)displayID;
@end

int main(int count, char **words) {
    if (count != 4 && !(count == 5 && !strcmp(words[4], "main"))) return 2;
    unsigned width = atoi(words[1]), height = atoi(words[2]), scale = atoi(words[3]);
    CGDirectDisplayID person = CGMainDisplayID();
    CGDisplayModeRef mode = CGDisplayCopyDisplayMode(person);
    int32_t right = (int32_t)CGRectGetMaxX(CGDisplayBounds(person));

    id plan = [NSClassFromString(@"CGVirtualDisplayDescriptor") new];
    [plan setValue:@"Test display" forKey:@"name"];
    [plan setMaxPixelsWide:width * scale];
    [plan setMaxPixelsHigh:height * scale];
    [plan setSizeInMillimeters:CGSizeMake(width * 0.23, height * 0.23)];
    [plan setVendorID:0x0984];
    [plan setProductID:0xB200 + scale];
    [plan setSerialNum:width << 16 | height];
    [plan setQueue:dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0)];
    id display = [[NSClassFromString(@"CGVirtualDisplay") alloc] initWithDescriptor:plan];
    id settings = [NSClassFromString(@"CGVirtualDisplaySettings") new];
    [settings setHiDPI:scale > 1];
    [settings setModes:@[[[NSClassFromString(@"CGVirtualDisplayMode") alloc] initWithWidth:width height:height refreshRate:60]]];
    if (![display applySettings:settings]) return 1;
    for (int i = 0; i < 200 && !CGDisplayIsOnline([display displayID]); i++) usleep(10000);
    // macOS can choose another mode for the main display when a new one comes. The test needs the old one.
    CGDisplayConfigRef change;
    CGBeginDisplayConfiguration(&change);
    CGConfigureDisplayWithDisplayMode(change, person, mode, NULL);
    CGConfigureDisplayOrigin(change, person, count == 5 ? width : 0, 0);
    CGConfigureDisplayOrigin(change, [display displayID], count == 5 ? 0 : right, 0);
    if (CGCompleteDisplayConfiguration(change, kCGConfigureForSession)) return 1;
    printf("display %u\n", [display displayID]);
    fflush(stdout);
    while (getchar() != EOF) {}
    display = nil;
    return 0;
}
