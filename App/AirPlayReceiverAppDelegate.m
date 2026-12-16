#import "AirPlayReceiverAppDelegate.h"
#import "CoverArtView.h"
#import "PowerPlayLogger.h"

enum {
    PowerPlayPreviousButton = 0,
    PowerPlayPlayButton = 1,
    PowerPlayPauseButton = 2,
    PowerPlayNextButton = 3
};

static NSImage *PowerPlayTransportButtonImage(int buttonType) {
    static NSImage *images[4] = { nil, nil, nil, nil };
    if (images[buttonType] != nil) {
        return images[buttonType];
    }

    NSImage *image = [[NSImage alloc] initWithSize:NSMakeSize(22, 22)];
    [image lockFocus];
    [[NSColor blackColor] set];

    NSBezierPath *triangle = [NSBezierPath bezierPath];
    if (buttonType == PowerPlayPlayButton) {
        [triangle moveToPoint:NSMakePoint(5, 3)];
        [triangle lineToPoint:NSMakePoint(5, 19)];
        [triangle lineToPoint:NSMakePoint(17, 11)];
        [triangle closePath];
        [triangle fill];
    } else if (buttonType == PowerPlayPreviousButton) {
        [triangle moveToPoint:NSMakePoint(11, 4)];
        [triangle lineToPoint:NSMakePoint(11, 18)];
        [triangle lineToPoint:NSMakePoint(2, 11)];
        [triangle closePath];
        [triangle moveToPoint:NSMakePoint(20, 4)];
        [triangle lineToPoint:NSMakePoint(20, 18)];
        [triangle lineToPoint:NSMakePoint(11, 11)];
        [triangle closePath];
        [triangle fill];
    } else if (buttonType == PowerPlayNextButton) {
        [triangle moveToPoint:NSMakePoint(2, 4)];
        [triangle lineToPoint:NSMakePoint(2, 18)];
        [triangle lineToPoint:NSMakePoint(11, 11)];
        [triangle closePath];
        [triangle moveToPoint:NSMakePoint(11, 4)];
        [triangle lineToPoint:NSMakePoint(11, 18)];
        [triangle lineToPoint:NSMakePoint(20, 11)];
        [triangle closePath];
        [triangle fill];
    } else {
        NSRectFill(NSMakeRect(6, 5, 4, 12));
        NSRectFill(NSMakeRect(12, 5, 4, 12));
    }

    [image unlockFocus];
    images[buttonType] = image;
    return image;
}

@interface PowerPlayTransportButton : NSButton {
    BOOL primary;
}
- (void)setPrimary:(BOOL)isPrimary;
@end

@implementation PowerPlayTransportButton
- (void)setPrimary:(BOOL)isPrimary {
    primary = isPrimary;
    [self setNeedsDisplay:YES];
}

- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;
    NSRect bounds = [self bounds];
    NSRect circle = NSInsetRect(bounds, primary ? 4.0 : 6.0, primary ? 4.0 : 6.0);
    BOOL pressed = [[self cell] isHighlighted];
    BOOL enabled = [self isEnabled];

    [NSGraphicsContext saveGraphicsState];
    [[NSBezierPath bezierPathWithOvalInRect:circle] addClip];
    NSInteger row;
    NSInteger height = (NSInteger)NSHeight(circle);
    for (row = 0; row < height; row++) {
        float position = (float)row / (height - 1);
        if ([self isFlipped]) position = 1.0 - position;
        float shade = 0.73 + 0.25 * position;
        if (pressed) shade -= 0.14;
        if (!enabled) shade = 0.88 + 0.08 * position;
        [[NSColor colorWithCalibratedWhite:shade alpha:1.0] set];
        NSRectFill(NSMakeRect(NSMinX(circle), NSMinY(circle) + row, NSWidth(circle), 1.0));
    }
    [NSGraphicsContext restoreGraphicsState];

    [[NSColor colorWithCalibratedWhite:enabled ? 0.35 : 0.65 alpha:1.0] set];
    NSBezierPath *outline = [NSBezierPath bezierPathWithOvalInRect:NSInsetRect(circle, 0.5, 0.5)];
    [outline setLineWidth:1.0];
    [outline stroke];

    NSImage *image = [self image];
    NSSize imageSize = NSMakeSize(primary ? 30.0 : 28.0, primary ? 30.0 : 28.0);
    NSRect imageRect = NSMakeRect(NSMidX(bounds) - imageSize.width / 2.0,
                                  NSMidY(bounds) - imageSize.height / 2.0,
                                  imageSize.width, imageSize.height);
    [image drawInRect:imageRect fromRect:NSZeroRect operation:NSCompositeSourceOver
             fraction:enabled ? 1.0 : 0.35];
}
@end

@interface PowerPlayTransportWindow : NSWindow {
    NSButton *previousTrackButton;
    NSButton *nextTrackButton;
    BOOL previousKeyDown;
    BOOL nextKeyDown;
}
- (void)setPreviousTrackButton:(NSButton *)previous nextTrackButton:(NSButton *)next;
@end

@implementation PowerPlayTransportWindow
- (void)setPreviousTrackButton:(NSButton *)previous nextTrackButton:(NSButton *)next {
    previousTrackButton = previous;
    nextTrackButton = next;
}
- (void)sendEvent:(NSEvent *)event {
    if ([event type] == NSKeyDown || [event type] == NSKeyUp) {
        NSString *characters = [event charactersIgnoringModifiers];
        unichar character = [characters length] == 1 ? [characters characterAtIndex:0] : 0;
        if (character == NSLeftArrowFunctionKey || character == NSRightArrowFunctionKey) {
            BOOL *keyDown = character == NSLeftArrowFunctionKey ? &previousKeyDown : &nextKeyDown;
            NSButton *button = character == NSLeftArrowFunctionKey ? previousTrackButton : nextTrackButton;
            NSUInteger modifiers = [event modifierFlags] & (NSCommandKeyMask | NSAlternateKeyMask | NSControlKeyMask | NSShiftKeyMask);
            if ([event type] == NSKeyUp && *keyDown) {
                *keyDown = NO;
                return;
            }
            if ([event type] == NSKeyDown && modifiers == 0) {
                if (!*keyDown && ![event isARepeat] && [button isEnabled]) {
                    *keyDown = YES;
                    [button performClick:self];
                } else {
                    *keyDown = YES;
                }
                return;
            }
        }
    }
    [super sendEvent:event];
}
- (void)resignKeyWindow {
    previousKeyDown = NO;
    nextKeyDown = NO;
    [super resignKeyWindow];
}
@end

@interface PowerPlaySeekProgressIndicator : NSProgressIndicator {
    id seekTarget;
    SEL seekAction;
    BOOL seekEnabled;
    double clickedFraction;
}
- (void)setTarget:(id)target;
- (id)target;
- (void)setAction:(SEL)action;
- (SEL)action;
- (void)setSeekEnabled:(BOOL)enabled;
- (BOOL)isSeekEnabled;
- (double)clickedFraction;
@end

@implementation PowerPlaySeekProgressIndicator
- (void)setTarget:(id)target { seekTarget = target; }
- (id)target { return seekTarget; }
- (void)setAction:(SEL)action { seekAction = action; }
- (SEL)action { return seekAction; }
- (void)setSeekEnabled:(BOOL)enabled { seekEnabled = enabled; }
- (BOOL)isSeekEnabled { return seekEnabled; }
- (double)clickedFraction { return clickedFraction; }
- (void)mouseDown:(NSEvent *)event {
    if (!seekEnabled || [self isIndeterminate] || NSWidth([self bounds]) <= 0.0) {
        return;
    }
    NSPoint point = [self convertPoint:[event locationInWindow] fromView:nil];
    double fraction = (point.x - NSMinX([self bounds])) / NSWidth([self bounds]);
    if (fraction < 0.0) fraction = 0.0;
    if (fraction > 1.0) fraction = 1.0;
    clickedFraction = fraction;
    if (seekAction != NULL) {
        [NSApp sendAction:seekAction to:seekTarget from:self];
    }
}
@end

@class PowerPlayScrollingTextField;

@interface PowerPlayScrollTimerTarget : NSObject {
    PowerPlayScrollingTextField *field;
}
- (id)initWithField:(PowerPlayScrollingTextField *)textField;
- (void)setField:(PowerPlayScrollingTextField *)textField;
- (void)scrollTimerFired:(NSTimer *)timer;
@end

@interface PowerPlayScrollingTextField : NSTextField {
    NSTimer *scrollTimer;
    PowerPlayScrollTimerTarget *scrollTimerTarget;
    float scrollTextWidth;
    float scrollOffset;
    NSInteger scrollDirection;
    NSUInteger scrollPauseTicks;
}
- (void)updateScrollTimer;
- (void)advanceScroll:(NSTimer *)timer;
@end

@implementation PowerPlayScrollTimerTarget

- (id)initWithField:(PowerPlayScrollingTextField *)textField {
    self = [super init];
    if (self != nil) {
        field = textField;
    }
    return self;
}

- (void)setField:(PowerPlayScrollingTextField *)textField {
    field = textField;
}

- (void)scrollTimerFired:(NSTimer *)timer {
    [field advanceScroll:timer];
}

@end

@implementation PowerPlayScrollingTextField

- (id)initWithFrame:(NSRect)frameRect {
    self = [super initWithFrame:frameRect];
    if (self != nil) {
        scrollTimer = nil;
        scrollTextWidth = 0.0;
        scrollOffset = 0.0;
        scrollDirection = 1;
        scrollPauseTicks = 20;
        if (scrollTimerTarget == nil) {
            scrollTimerTarget = [[PowerPlayScrollTimerTarget alloc] initWithField:self];
        }
        [self updateScrollTimer];
    }
    return self;
}

- (void)dealloc {
    [scrollTimer invalidate];
    [scrollTimer release];
    [scrollTimerTarget setField:nil];
    [scrollTimerTarget release];
    [super dealloc];
}

- (void)setStringValue:(NSString *)value {
    NSString *oldValue = [self stringValue];
    [super setStringValue:value];
    if (![oldValue isEqualToString:value]) {
        scrollOffset = 0.0;
        scrollDirection = 1;
        scrollPauseTicks = 20;
        [self updateScrollTimer];
        [self setNeedsDisplay:YES];
    }
}

- (void)setFrameSize:(NSSize)newSize {
    [super setFrameSize:newSize];
    [self updateScrollTimer];
}

- (void)setFont:(NSFont *)font {
    [super setFont:font];
    [self updateScrollTimer];
}

- (NSDictionary *)scrollTextAttributes {
    NSMutableDictionary *attributes = [NSMutableDictionary dictionary];
    NSFont *font = [self font];
    NSColor *color = [self textColor];
    [attributes setObject:font == nil ? [NSFont systemFontOfSize:12.0] : font
                   forKey:NSFontAttributeName];
    [attributes setObject:color == nil ? [NSColor blackColor] : color
                   forKey:NSForegroundColorAttributeName];
    return attributes;
}

- (void)updateScrollTimer {
    NSString *value = [self stringValue];
    if (value == nil || [value length] == 0) {
        scrollTextWidth = 0.0;
    } else {
        scrollTextWidth = [value sizeWithAttributes:[self scrollTextAttributes]].width;
    }

    float maximumOffset = scrollTextWidth - NSWidth([self bounds]);
    if (maximumOffset <= 0.0) {
        scrollOffset = 0.0;
        [scrollTimer invalidate];
        [scrollTimer release];
        scrollTimer = nil;
        return;
    }

    if (scrollTimer == nil) {
        if (scrollTimerTarget == nil) {
            scrollTimerTarget = [[PowerPlayScrollTimerTarget alloc] initWithField:self];
        }
        scrollTimer = [[NSTimer scheduledTimerWithTimeInterval:0.04
                                                        target:scrollTimerTarget
                                                      selector:@selector(scrollTimerFired:)
                                                      userInfo:nil
                                                       repeats:YES] retain];
    }
}

- (void)advanceScroll:(NSTimer *)timer {
    (void)timer;
    if (scrollPauseTicks > 0) {
        scrollPauseTicks--;
        return;
    }

    float maximumOffset = scrollTextWidth - NSWidth([self bounds]);
    scrollOffset += (float)scrollDirection;
    if (scrollOffset >= maximumOffset) {
        scrollOffset = maximumOffset;
        scrollDirection = -1;
        scrollPauseTicks = 20;
    } else if (scrollOffset <= 0.0) {
        scrollOffset = 0.0;
        scrollDirection = 1;
        scrollPauseTicks = 20;
    }
    [self setNeedsDisplay:YES];
}

- (void)drawRect:(NSRect)dirtyRect {
    NSString *value = [self stringValue];
    if (value == nil || scrollTextWidth <= NSWidth([self bounds])) {
        [super drawRect:dirtyRect];
        return;
    }

    NSDictionary *attributes = [self scrollTextAttributes];
    NSSize textSize = [value sizeWithAttributes:attributes];
    NSRect bounds = [self bounds];
    NSPoint textPoint = NSMakePoint(NSMinX(bounds) - scrollOffset,
        NSMinY(bounds) + (NSHeight(bounds) - textSize.height) / 2.0);

    [NSGraphicsContext saveGraphicsState];
    NSRectClip(bounds);
    [value drawAtPoint:textPoint withAttributes:attributes];
    [NSGraphicsContext restoreGraphicsState];
}

@end

@interface PowerPlaySpeakerIconView : NSView {
    BOOL loud;
}
- (id)initWithFrame:(NSRect)frame loud:(BOOL)isLoud;
@end

@implementation PowerPlaySpeakerIconView

- (id)initWithFrame:(NSRect)frame loud:(BOOL)isLoud {
    self = [super initWithFrame:frame];
    if (self != nil) {
        loud = isLoud;
    }
    return self;
}

- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;
    NSColor *iconColor = [NSColor darkGrayColor];
    [iconColor set];

    NSBezierPath *speaker = [NSBezierPath bezierPath];
    [speaker moveToPoint:NSMakePoint(1, 5)];
    [speaker lineToPoint:NSMakePoint(4, 5)];
    [speaker lineToPoint:NSMakePoint(9, 1)];
    [speaker lineToPoint:NSMakePoint(9, 15)];
    [speaker lineToPoint:NSMakePoint(4, 11)];
    [speaker lineToPoint:NSMakePoint(1, 11)];
    [speaker closePath];
    [speaker fill];

    NSBezierPath *soundWaves = [NSBezierPath bezierPath];
    [soundWaves setLineWidth:1.4];
    [soundWaves moveToPoint:NSMakePoint(11, 5)];
    [soundWaves curveToPoint:NSMakePoint(11, 11)
               controlPoint1:NSMakePoint(14, 6)
               controlPoint2:NSMakePoint(14, 10)];
    [soundWaves stroke];
    if (loud) {
        [soundWaves removeAllPoints];
        [soundWaves moveToPoint:NSMakePoint(13, 2)];
        [soundWaves curveToPoint:NSMakePoint(13, 14)
                   controlPoint1:NSMakePoint(17, 5)
                   controlPoint2:NSMakePoint(17, 11)];
        [soundWaves stroke];
    }
}

@end

@interface PowerPlayStatusBarView : NSView
@end

@implementation PowerPlayStatusBarView

- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;
    [[NSColor colorWithCalibratedRed:0.92 green:0.92 blue:0.92 alpha:1.0] set];
    NSRectFill([self bounds]);
    [[NSColor colorWithCalibratedRed:0.78 green:0.78 blue:0.78 alpha:1.0] set];
    NSRectFill(NSMakeRect(0, NSHeight([self bounds]) - 1, NSWidth([self bounds]), 1));
}

@end

@interface PowerPlayClickableTextField : NSTextField
@end

@implementation PowerPlayClickableTextField

- (void)mouseDown:(NSEvent *)event {
    (void)event;
    if ([self target] != nil && [self action] != NULL) {
        [NSApp sendAction:[self action] to:[self target] from:self];
    }
}

@end

@implementation AirPlayReceiverAppDelegate

- (void)installApplicationMenu {
    NSMenu *mainMenu = [NSApp mainMenu];
    NSMenuItem *applicationMenuItem = nil;

    if (mainMenu == nil) {
        mainMenu = [[NSMenu alloc] initWithTitle:@"MainMenu"];
        [NSApp setMainMenu:mainMenu];
        [mainMenu release];
    }

    if ([mainMenu numberOfItems] > 0) {
        applicationMenuItem = [mainMenu itemAtIndex:0];
    }

    if (applicationMenuItem == nil) {
        applicationMenuItem = [[[NSMenuItem alloc] initWithTitle:@"PowerPlay"
                                                           action:NULL
                                                    keyEquivalent:@""] autorelease];
        [mainMenu insertItem:applicationMenuItem atIndex:0];
    } else {
        [applicationMenuItem setTitle:@"PowerPlay"];
    }

    NSMenu *applicationMenu = [[[NSMenu alloc] initWithTitle:@"PowerPlay"] autorelease];
    [applicationMenu setAutoenablesItems:NO];

    NSMenuItem *item = [[[NSMenuItem alloc] initWithTitle:@"About PowerPlay"
                                                    action:@selector(orderFrontStandardAboutPanel:)
                                             keyEquivalent:@""] autorelease];
    [item setTarget:NSApp];
    [applicationMenu addItem:item];

    [applicationMenu addItem:[NSMenuItem separatorItem]];

    item = [[[NSMenuItem alloc] initWithTitle:@"Settings..."
                                       action:@selector(showSettings:)
                                keyEquivalent:@","] autorelease];
    [item setKeyEquivalentModifierMask:NSCommandKeyMask];
    [item setTarget:self];
    [applicationMenu addItem:item];

    [applicationMenu addItem:[NSMenuItem separatorItem]];

    item = [[[NSMenuItem alloc] initWithTitle:@"Show PowerPlay Window"
                                       action:@selector(showMainWindow:)
                                keyEquivalent:@""] autorelease];
    [item setTarget:self];
    [applicationMenu addItem:item];

    [applicationMenu addItem:[NSMenuItem separatorItem]];

    item = [[[NSMenuItem alloc] initWithTitle:@"Hide PowerPlay"
                                       action:@selector(hide:)
                                keyEquivalent:@"h"] autorelease];
    [item setKeyEquivalentModifierMask:NSCommandKeyMask];
    [item setTarget:NSApp];
    [applicationMenu addItem:item];

    item = [[[NSMenuItem alloc] initWithTitle:@"Hide Others"
                                       action:@selector(hideOtherApplications:)
                                keyEquivalent:@"h"] autorelease];
    [item setKeyEquivalentModifierMask:(NSCommandKeyMask | NSAlternateKeyMask)];
    [item setTarget:NSApp];
    [applicationMenu addItem:item];

    item = [[[NSMenuItem alloc] initWithTitle:@"Show All"
                                       action:@selector(unhideAllApplications:)
                                keyEquivalent:@""] autorelease];
    [item setTarget:NSApp];
    [applicationMenu addItem:item];

    [applicationMenu addItem:[NSMenuItem separatorItem]];

    item = [[[NSMenuItem alloc] initWithTitle:@"Quit PowerPlay"
                                       action:@selector(terminate:)
                                keyEquivalent:@"q"] autorelease];
    [item setKeyEquivalentModifierMask:NSCommandKeyMask];
    [item setTarget:NSApp];
    [applicationMenu addItem:item];

    [applicationMenuItem setSubmenu:applicationMenu];
    // Tiger requires explicit registration of the application menu.
    SEL registerMenu = NSSelectorFromString(@"setAppleMenu:");
    if ([NSApp respondsToSelector:registerMenu]) {
        [NSApp performSelector:registerMenu withObject:applicationMenu];
    } else {
        NSLog(@"PowerPlay: legacy application-menu registration is unavailable");
    }
    NSLog(@"PowerPlay: installed application menu on first main-menu item");
}

- (void)applicationWillFinishLaunching:(NSNotification *)notification {
    (void)notification;
    [self installApplicationMenu];
}

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    NSDictionary *defaultSettings = [NSDictionary dictionaryWithObjectsAndKeys:
        @"PowerPlay", PowerPlayAdvertisedNamePreferenceKey,
        [NSNumber numberWithBool:YES], PowerPlayGrowlNotificationsPreferenceKey,
        [NSNumber numberWithBool:NO], @"PowerPlayConsoleLoggingEnabled", nil];
    [[NSUserDefaults standardUserDefaults] registerDefaults:defaultSettings];
    NSLog(@"PowerPlay: applicationDidFinishLaunching");
    receiver = [[RAOPReceiver alloc] init];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                               selector:@selector(receiverMetadataDidChange:)
                                                   name:PowerPlayMetadataDidChangeNotification
                                                 object:receiver];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                                                                             selector:@selector(receiverMetadataDidChange:)
                                                                                                     name:PowerPlayVolumeDidChangeNotification
                                                                                                 object:receiver];
        [[NSNotificationCenter defaultCenter] addObserver:self
                                                                                             selector:@selector(receiverMetadataDidChange:)
                                                                                                     name:PowerPlayPlaybackProgressDidChangeNotification
                                                                                                 object:receiver];
    growlNotifier = [[GrowlNotifier alloc] init];
    lastGrowlTrack = nil;
    pendingGrowlTrack = nil;
    [self buildUI];
    [receiver startReceiver];
}


- (void)showSettings:(id)sender {
    (void)sender;
    if (settingsWindow == nil) {
        NSRect frame = NSMakeRect(0, 0, 430, 225);
        settingsWindow = [[NSWindow alloc] initWithContentRect:frame
            styleMask:(NSTitledWindowMask | NSClosableWindowMask)
              backing:NSBackingStoreBuffered defer:NO];
        [settingsWindow setReleasedWhenClosed:NO];
        [settingsWindow setTitle:@"PowerPlay Settings"];
        [settingsWindow center];

        NSView *content = [settingsWindow contentView];
        NSTextField *nameLabel = [[NSTextField alloc] initWithFrame:NSMakeRect(24, 173, 125, 22)];
        [nameLabel setEditable:NO];
        [nameLabel setBordered:NO];
        [nameLabel setDrawsBackground:NO];
        [nameLabel setStringValue:@"AirPlay name:"];
        [content addSubview:nameLabel];
        [nameLabel release];

        advertisedNameField = [[NSTextField alloc] initWithFrame:NSMakeRect(150, 171, 254, 24)];
        [advertisedNameField setTarget:self];
        [advertisedNameField setAction:@selector(settingsChanged:)];
        [advertisedNameField setDelegate:(id)self];
        [content addSubview:advertisedNameField];

        growlNotificationsButton = [[NSButton alloc] initWithFrame:NSMakeRect(24, 130, 380, 24)];
        [growlNotificationsButton setButtonType:NSSwitchButton];
        [growlNotificationsButton setTitle:@"Enable Growl track notifications"];
        [growlNotificationsButton setTarget:self];
        [growlNotificationsButton setAction:@selector(settingsChanged:)];
        [content addSubview:growlNotificationsButton];

        consoleLoggingButton = [[NSButton alloc] initWithFrame:NSMakeRect(24, 94, 380, 24)];
        [consoleLoggingButton setButtonType:NSSwitchButton];
        [consoleLoggingButton setTitle:@"Output diagnostic messages to Console"];
        [consoleLoggingButton setTarget:self];
        [consoleLoggingButton setAction:@selector(settingsChanged:)];
        [content addSubview:consoleLoggingButton];

        NSButton *resetButton = [[NSButton alloc] initWithFrame:NSMakeRect(24, 22, 155, 32)];
        [resetButton setBezelStyle:NSRoundedBezelStyle];
        [resetButton setTitle:@"Reset to Defaults"];
        [resetButton setTarget:self];
        [resetButton setAction:@selector(resetSettingsToDefaults:)];
        [content addSubview:resetButton];
        [resetButton release];

        NSButton *doneButton = [[NSButton alloc] initWithFrame:NSMakeRect(324, 22, 80, 32)];
        [doneButton setBezelStyle:NSRoundedBezelStyle];
        [doneButton setTitle:@"Done"];
        [doneButton setTarget:self];
        [doneButton setAction:@selector(closeSettings:)];
        [content addSubview:doneButton];
        [doneButton release];
    }

    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [advertisedNameField setStringValue:[defaults stringForKey:PowerPlayAdvertisedNamePreferenceKey]];
    [growlNotificationsButton setState:[defaults boolForKey:PowerPlayGrowlNotificationsPreferenceKey] ? NSOnState : NSOffState];
    [consoleLoggingButton setState:[defaults boolForKey:@"PowerPlayConsoleLoggingEnabled"] ? NSOnState : NSOffState];
    [NSApp activateIgnoringOtherApps:YES];
    [settingsWindow makeKeyAndOrderFront:nil];
}

- (void)settingsChanged:(id)sender {
    (void)sender;
    NSString *name = [[advertisedNameField stringValue]
        stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if ([name length] == 0) name = @"PowerPlay";
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults setObject:name forKey:PowerPlayAdvertisedNamePreferenceKey];
    [defaults setBool:[growlNotificationsButton state] == NSOnState
               forKey:PowerPlayGrowlNotificationsPreferenceKey];
    [defaults setBool:[consoleLoggingButton state] == NSOnState
               forKey:@"PowerPlayConsoleLoggingEnabled"];
    [defaults synchronize];
    [receiver setAdvertisedName:name];
    if (![defaults boolForKey:PowerPlayGrowlNotificationsPreferenceKey]) {
        [NSObject cancelPreviousPerformRequestsWithTarget:self
                                                 selector:@selector(sendPendingGrowlNotification)
                                                   object:nil];
        [pendingGrowlTrack release];
        pendingGrowlTrack = nil;
    }
    [self refreshUI];
}

- (void)controlTextDidEndEditing:(NSNotification *)notification {
    if ([notification object] == advertisedNameField) {
        [self settingsChanged:advertisedNameField];
    }
}

- (IBAction)resetSettingsToDefaults:(id)sender {
    (void)sender;
    [advertisedNameField setStringValue:@"PowerPlay"];
    [growlNotificationsButton setState:NSOnState];
    [consoleLoggingButton setState:NSOffState];
    [self settingsChanged:nil];
}

- (IBAction)closeSettings:(id)sender {
    (void)sender;
    [self settingsChanged:nil];
    [settingsWindow orderOut:nil];
}

- (void)buildUI {
    NSRect frame = NSMakeRect(0, 0, 540, 300);
    window = [[PowerPlayTransportWindow alloc] initWithContentRect:frame
                                         styleMask:(NSTitledWindowMask | NSClosableWindowMask | NSMiniaturizableWindowMask)
                                           backing:NSBackingStoreBuffered
                                             defer:NO];
        [window setReleasedWhenClosed:NO];
    [window setTitle:@"PowerPlay"];
    [window center];

    NSView *content = [window contentView];

    coverView = [[CoverArtView alloc] initWithFrame:NSMakeRect(20, 70, 180, 180)];
    [content addSubview:coverView];

    titleText = [[PowerPlayScrollingTextField alloc] initWithFrame:NSMakeRect(220, 220, 300, 28)];
    [titleText setEditable:NO];
    [titleText setBordered:NO];
    [titleText setDrawsBackground:NO];
    [titleText setFont:[NSFont boldSystemFontOfSize:18]];
    [titleText setTextColor:[NSColor blackColor]];
    [titleText setStringValue:@"No source connected"];
    [content addSubview:titleText];

    artistText = [[PowerPlayScrollingTextField alloc] initWithFrame:NSMakeRect(220, 190, 300, 24)];
    [artistText setEditable:NO];
    [artistText setBordered:NO];
    [artistText setDrawsBackground:NO];
    [artistText setFont:[NSFont systemFontOfSize:14]];
    [artistText setTextColor:[NSColor darkGrayColor]];
    [artistText setStringValue:@"AirPlay Source"];
    [content addSubview:artistText];

    albumText = [[PowerPlayScrollingTextField alloc] initWithFrame:NSMakeRect(220, 165, 300, 22)];
    [albumText setEditable:NO];
    [albumText setBordered:NO];
    [albumText setDrawsBackground:NO];
    [albumText setFont:[NSFont systemFontOfSize:12]];
    [albumText setTextColor:[NSColor grayColor]];
    [albumText setStringValue:@"Current Track"];
    [content addSubview:albumText];

    elapsedTimeText = [[NSTextField alloc] initWithFrame:NSMakeRect(220, 129, 42, 18)];
    [elapsedTimeText setEditable:NO];
    [elapsedTimeText setBordered:NO];
    [elapsedTimeText setDrawsBackground:NO];
    [elapsedTimeText setFont:[NSFont systemFontOfSize:10]];
    [elapsedTimeText setTextColor:[NSColor blackColor]];
    [elapsedTimeText setStringValue:@"0:00"];
    [content addSubview:elapsedTimeText];

    playbackProgress = [[PowerPlaySeekProgressIndicator alloc] initWithFrame:NSMakeRect(270, 131, 190, 14)];
    [playbackProgress setStyle:NSProgressIndicatorBarStyle];
    [playbackProgress setIndeterminate:NO];
    [playbackProgress setMinValue:0.0];
    [playbackProgress setMaxValue:1.0];
    [playbackProgress setDoubleValue:0.0];
    [playbackProgress setToolTip:@"Click to seek"];
    [playbackProgress setTarget:self];
    [playbackProgress setAction:@selector(seekPlayback:)];
    [playbackProgress setSeekEnabled:NO];
    [content addSubview:playbackProgress];

    playbackTimeText = [[PowerPlayClickableTextField alloc] initWithFrame:NSMakeRect(470, 129, 70, 18)];
    [playbackTimeText setEditable:NO];
    [playbackTimeText setBordered:NO];
    [playbackTimeText setDrawsBackground:NO];
    [playbackTimeText setFont:[NSFont systemFontOfSize:10]];
    [playbackTimeText setTextColor:[NSColor blackColor]];
    [playbackTimeText setAlignment:NSLeftTextAlignment];
    [[playbackTimeText cell] setWraps:NO];
    [[playbackTimeText cell] setScrollable:YES];
    [playbackTimeText setTarget:self];
    [playbackTimeText setAction:@selector(togglePlaybackTimeDisplay:)];
    [playbackTimeText setStringValue:@"0:00"];
    [content addSubview:playbackTimeText];

    PowerPlayStatusBarView *statusBar = [[PowerPlayStatusBarView alloc]
        initWithFrame:NSMakeRect(0, 0, 540, 28)];
    [content addSubview:statusBar];

    statusText = [[NSTextField alloc] initWithFrame:NSMakeRect(20, 3, 500, 22)];
    [statusText setEditable:NO];
    [statusText setBordered:NO];
    [statusText setDrawsBackground:NO];
    [statusText setFont:[NSFont systemFontOfSize:11]];
    [statusText setTextColor:[NSColor darkGrayColor]];
    [statusText setStringValue:@"Waiting for AirPlay source..."];
    [content addSubview:statusText];

    PowerPlaySpeakerIconView *quietSpeaker = [[PowerPlaySpeakerIconView alloc]
        initWithFrame:NSMakeRect(220, 102, 18, 16) loud:NO];
    [content addSubview:quietSpeaker];
    [quietSpeaker release];

    volumeSlider = [[NSSlider alloc] initWithFrame:NSMakeRect(242, 98, 180, 24)];
    [volumeSlider setMinValue:0.0];
    [volumeSlider setMaxValue:1.0];
    [volumeSlider setFloatValue:0.5];
    [volumeSlider setTarget:self];
    [volumeSlider setAction:@selector(changeVolume:)];
    [content addSubview:volumeSlider];

    PowerPlaySpeakerIconView *loudSpeaker = [[PowerPlaySpeakerIconView alloc]
        initWithFrame:NSMakeRect(430, 102, 18, 16) loud:YES];
    [content addSubview:loudSpeaker];
    [loudSpeaker release];

    volumeText = [[NSTextField alloc] initWithFrame:NSMakeRect(454, 101, 60, 18)];
    [volumeText setEditable:NO];
    [volumeText setSelectable:NO];
    [volumeText setBordered:NO];
    [volumeText setDrawsBackground:NO];
    [volumeText setFont:[NSFont systemFontOfSize:11]];
    [volumeText setTextColor:[NSColor darkGrayColor]];
    [content addSubview:volumeText];

    prevButton = [[PowerPlayTransportButton alloc] initWithFrame:NSMakeRect(251, 48, 48, 48)];
    [prevButton setBezelStyle:NSCircularBezelStyle];
    [prevButton setImage:PowerPlayTransportButtonImage(PowerPlayPreviousButton)];
    [prevButton setImagePosition:NSImageOnly];
    [prevButton setToolTip:@"Previous Track"];
    [prevButton setTarget:self];
    [prevButton setAction:@selector(previousTrack:)];
    [content addSubview:prevButton];

    playPauseButton = [[PowerPlayTransportButton alloc] initWithFrame:NSMakeRect(311, 48, 48, 48)];
    [(PowerPlayTransportButton *)playPauseButton setPrimary:YES];
    [playPauseButton setBezelStyle:NSCircularBezelStyle];
    [playPauseButton setImage:PowerPlayTransportButtonImage(PowerPlayPlayButton)];
    [playPauseButton setImagePosition:NSImageOnly];
    [playPauseButton setToolTip:@"Play"];
    [playPauseButton setTarget:self];
    [playPauseButton setAction:@selector(togglePlayPause:)];
    [playPauseButton setKeyEquivalent:@" "];
    [playPauseButton setKeyEquivalentModifierMask:0];
    [content addSubview:playPauseButton];

    nextButton = [[PowerPlayTransportButton alloc] initWithFrame:NSMakeRect(371, 48, 48, 48)];
    [nextButton setBezelStyle:NSCircularBezelStyle];
    [nextButton setImage:PowerPlayTransportButtonImage(PowerPlayNextButton)];
    [nextButton setImagePosition:NSImageOnly];
    [nextButton setToolTip:@"Next Track"];
    [nextButton setTarget:self];
    [nextButton setAction:@selector(nextTrack:)];
    [content addSubview:nextButton];
    [(PowerPlayTransportWindow *)window setPreviousTrackButton:prevButton nextTrackButton:nextButton];

    [window makeKeyAndOrderFront:nil];
    [self refreshUI];
        playbackRefreshTimer = [[NSTimer scheduledTimerWithTimeInterval:1.0
                                                                                                                             target:self
                                                                                                                         selector:@selector(refreshPlaybackProgress:)
                                                                                                                         userInfo:nil
                                                                                                                            repeats:YES] retain];
}

- (void)refreshUI {
    NSString *title = [receiver currentTitle];
    if (title == nil || [title length] == 0) {
        title = @"No source connected";
    }

    NSString *artist = [receiver artistName];
    if (artist == nil || [artist length] == 0) {
        artist = @"AirPlay Source";
    }

    NSString *album = [receiver albumName];
    if (album == nil || [album length] == 0) {
        album = @"";
    }

    NSImage *notificationImage = nil;
    NSData *art = [receiver coverArtData];
    if (art != nil && [art length] > 0) {
        notificationImage = [[NSImage alloc] initWithData:art];
        [coverView setImage:notificationImage];
    } else {
        NSImage *placeholder = [[NSImage alloc] initWithSize:NSMakeSize(180, 180)];
        [placeholder lockFocus];
        NSColor *light = [NSColor colorWithCalibratedRed:0.88 green:0.88 blue:0.90 alpha:1.0];
        NSColor *dark = [NSColor colorWithCalibratedRed:0.74 green:0.76 blue:0.80 alpha:1.0];
        [light set];
        NSRectFill(NSMakeRect(0, 0, 180, 180));
        [dark set];
        NSRectFill(NSMakeRect(0, 0, 180, 10));
        [[NSColor darkGrayColor] set];
        NSFrameRect(NSMakeRect(0, 0, 180, 180));
        [placeholder unlockFocus];
        [coverView setImage:placeholder];
        [placeholder release];
    }

    [notificationImage release];

    NSString *trackTitle = [receiver trackName];
    BOOL growlEnabled = [[NSUserDefaults standardUserDefaults]
        boolForKey:PowerPlayGrowlNotificationsPreferenceKey];
    if (!growlEnabled) {
        [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(sendPendingGrowlNotification) object:nil];
        [pendingGrowlTrack release];
        pendingGrowlTrack = nil;
    } else if ([trackTitle length] == 0 || [receiver hasUncertainLastSource]) {
        [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(sendPendingGrowlNotification) object:nil];
        [pendingGrowlTrack release];
        pendingGrowlTrack = nil;
        [lastGrowlTrack release];
        lastGrowlTrack = nil;
    } else {
        NSDictionary *track = [NSDictionary dictionaryWithObjectsAndKeys:
            trackTitle, @"title", artist, @"artist", album, @"album", nil];
        if (![track isEqualToDictionary:pendingGrowlTrack]) {
            [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(sendPendingGrowlNotification) object:nil];
            [pendingGrowlTrack release];
            pendingGrowlTrack = nil;
            if (![track isEqualToDictionary:lastGrowlTrack]) {
                pendingGrowlTrack = [track copy];
                [self performSelector:@selector(sendPendingGrowlNotification) withObject:nil afterDelay:1.5];
            }
        }
    }

    [volumeSlider setFloatValue:[receiver volumeValue]];
    [volumeText setStringValue:[NSString stringWithFormat:@"%.0f%%", [volumeSlider doubleValue] * 100.0]];
    [titleText setStringValue:title];
    [artistText setStringValue:artist];
    [albumText setStringValue:album];

    [self refreshPlaybackProgress:nil];

    BOOL controlsEnabled = ([receiver isConnected] || [receiver hasUncertainLastSource]) &&
        [receiver canControlSender] && ![receiver isResumeProbePending];
    [prevButton setEnabled:controlsEnabled];
    [playPauseButton setEnabled:controlsEnabled && ![receiver isDACPPlaybackCommandPending]];
    [nextButton setEnabled:controlsEnabled];
    [playbackProgress setSeekEnabled:[receiver canSeekSender] && [receiver trackDurationValue] > 0.0 &&
        ![receiver isDACPSeekPending]];
    [playbackProgress setToolTip:[receiver canSeekSender] ? @"Click to seek" : @"Seeking is not supported by this sender"];
}

- (IBAction)seekPlayback:(id)sender {
    double duration = [receiver trackDurationValue];
    if (duration <= 0.0) return;
    double fraction = [(PowerPlaySeekProgressIndicator *)sender clickedFraction];
    if (fraction < 0.0) fraction = 0.0;
    if (fraction > 1.0) fraction = 1.0;
    [receiver seekToPlaybackTime:fraction * duration];
    [self refreshUI];
}

- (void)refreshPlaybackProgress:(NSTimer *)timer {
    (void)timer;
    double elapsed = [receiver elapsedPlaybackTimeValue];
    double duration = [receiver trackDurationValue];
    unsigned long elapsedSeconds = elapsed > 0.0 ? (unsigned long)elapsed : 0;
    unsigned long durationSeconds = duration > 0.0 ? (unsigned long)duration : 0;
    unsigned long displayedDuration = durationSeconds;
    NSString *durationPrefix = @"";
    if (showsRemainingTime && durationSeconds > 0) {
        displayedDuration = elapsedSeconds < durationSeconds ? durationSeconds - elapsedSeconds : 0;
        durationPrefix = @"-";
    }
    NSString *durationText = [NSString stringWithFormat:@"%@%lu:%02lu", durationPrefix,
        displayedDuration / 60, displayedDuration % 60];
    [elapsedTimeText setStringValue:[NSString stringWithFormat:@"%lu:%02lu",
        elapsedSeconds / 60, elapsedSeconds % 60]];
    [playbackTimeText setStringValue:durationText];
    BOOL playing = [receiver isPlaying];
    [playbackProgress setSeekEnabled:[receiver canSeekSender] &&
        duration > 0.0 && ![receiver isDACPSeekPending]];
    [playPauseButton setImage:PowerPlayTransportButtonImage(playing ? PowerPlayPauseButton : PowerPlayPlayButton)];
    [playPauseButton setToolTip:playing ? @"Pause" : @"Play"];
    if ([receiver isConnected]) {
        NSString *connectedName = [receiver connectedDeviceName];
        if (connectedName == nil || [connectedName length] == 0) {
            connectedName = @"AirPlay device";
        }
        [statusText setStringValue:[NSString stringWithFormat:playing ? @"Playing via AirPlay from %@" : @"Connected to %@", connectedName]];
    } else if ([receiver hasUncertainLastSource] && [receiver isResumeProbePending]) {
        [statusText setStringValue:@"Checking AirPlay source..."];
    } else if ([receiver hasUncertainLastSource]) {
        NSString *lastName = [receiver connectedDeviceName];
        if (lastName == nil || [lastName length] == 0) {
            lastName = @"AirPlay device";
        }
        [statusText setStringValue:[NSString stringWithFormat:@"Last source: %@ (paused or disconnected)", lastName]];
    } else {
        [statusText setStringValue:playing ? @"Playing via AirPlay" : @"Waiting for AirPlay source..."];
    }
    if (duration > 0.0) {
        if ([playbackProgress isIndeterminate]) {
            [playbackProgress stopAnimation:nil];
            [playbackProgress setIndeterminate:NO];
        }
        double progress = elapsed / duration;
        if (progress < 0.0) progress = 0.0;
        if (progress > 1.0) progress = 1.0;
        [playbackProgress setDoubleValue:progress];
    } else if (playing) {
        if (![playbackProgress isIndeterminate]) {
            [playbackProgress setIndeterminate:YES];
            [playbackProgress startAnimation:nil];
        }
    } else {
        if ([playbackProgress isIndeterminate]) {
            [playbackProgress stopAnimation:nil];
            [playbackProgress setIndeterminate:NO];
        }
        [playbackProgress setDoubleValue:0.0];
    }
}

- (void)receiverMetadataDidChange:(NSNotification *)notification {
    (void)notification;
    [self performSelectorOnMainThread:@selector(refreshUI)
                           withObject:nil
                        waitUntilDone:NO];
}

- (void)sendPendingGrowlNotification {
    if (pendingGrowlTrack == nil || ![[NSUserDefaults standardUserDefaults]
        boolForKey:PowerPlayGrowlNotificationsPreferenceKey]) {
        return;
    }
    NSData *artwork = [receiver coverArtData];
    NSImage *image = artwork == nil ? nil : [[NSImage alloc] initWithData:artwork];
    [growlNotifier notifyTrackTitle:[pendingGrowlTrack objectForKey:@"title"]
                            artist:[pendingGrowlTrack objectForKey:@"artist"]
                             album:[pendingGrowlTrack objectForKey:@"album"]
                             image:image];
    [image release];
    [lastGrowlTrack release];
    lastGrowlTrack = pendingGrowlTrack;
    pendingGrowlTrack = nil;
}

- (IBAction)showMainWindow:(id)sender {
    (void)sender;
    [NSApp activateIgnoringOtherApps:YES];
    if ([window isMiniaturized]) {
        [window deminiaturize:nil];
    }
    [window makeKeyAndOrderFront:nil];
}

- (BOOL)applicationShouldHandleReopen:(NSApplication *)application hasVisibleWindows:(BOOL)hasVisibleWindows {
    (void)application;
    (void)hasVisibleWindows;
    [self showMainWindow:nil];
    return YES;
}

- (IBAction)togglePlayPause:(id)sender {
    [receiver togglePlayPause];
    [self refreshUI];
}

- (IBAction)nextTrack:(id)sender {
    [receiver nextTrack];
}

- (IBAction)previousTrack:(id)sender {
    [receiver previousTrack];
}

- (IBAction)changeVolume:(id)sender {
    [receiver setVolume:[volumeSlider floatValue]];
    [self refreshUI];
}

- (IBAction)togglePlaybackTimeDisplay:(id)sender {
    (void)sender;
    showsRemainingTime = !showsRemainingTime;
    [self refreshUI];
}

- (void)applicationWillTerminate:(NSNotification *)notification {
    NSLog(@"PowerPlay: applicationWillTerminate");
    [playbackRefreshTimer invalidate];
    [playbackRefreshTimer release];
    playbackRefreshTimer = nil;
    [[NSNotificationCenter defaultCenter] removeObserver:self
                                                                                                        name:PowerPlayMetadataDidChangeNotification
                                                                                                    object:receiver];
        [[NSNotificationCenter defaultCenter] removeObserver:self
                                                                                                        name:PowerPlayVolumeDidChangeNotification
                                                                                                    object:receiver];
        [[NSNotificationCenter defaultCenter] removeObserver:self
                                                                                                        name:PowerPlayPlaybackProgressDidChangeNotification
                                                                                                    object:receiver];
    [receiver stopReceiver];
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(sendPendingGrowlNotification) object:nil];
    [growlNotifier release];
    [lastGrowlTrack release];
    [pendingGrowlTrack release];
    [receiver release];
    [advertisedNameField release];
    [growlNotificationsButton release];
    [consoleLoggingButton release];
    [settingsWindow release];
}

@end
