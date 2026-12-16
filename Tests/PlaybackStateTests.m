#import <Cocoa/Cocoa.h>
#import <math.h>
#import <sys/socket.h>
#import <netinet/in.h>
#import <arpa/inet.h>
#import <unistd.h>
#import "AirPlayReceiverAppDelegate.h"

extern NSData *PowerPlayAudioPayload(NSData *packet, NSRange payloadRange, BOOL encrypted,
                                    NSData *key, NSData *iv);

@interface RAOPReceiver (PlaybackTestPrivate)
- (void)finishDACPPlaybackCommand:(NSDictionary *)request succeeded:(BOOL)succeeded;
- (void)finishUncertainResumeProbeAfterTimeout:(NSNumber *)generation;
- (void)markUncertainResumeProbeRecovered;
@end

@interface NSProgressIndicator (SeekTestMouseEvent)
- (void)mouseDown:(NSEvent *)event;
- (BOOL)isSeekEnabled;
@end

@interface TestPlaybackApplication : NSApplication {
    NSMenu *registeredApplicationMenu;
}
- (void)setAppleMenu:(NSMenu *)menu;
- (NSMenu *)registeredApplicationMenu;
@end

@implementation TestPlaybackApplication
- (void)setAppleMenu:(NSMenu *)menu { registeredApplicationMenu = menu; }
- (NSMenu *)registeredApplicationMenu { return registeredApplicationMenu; }
@end

@interface TestMenuLifecycleDelegate : AirPlayReceiverAppDelegate
@end

@implementation TestMenuLifecycleDelegate
- (void)applicationDidFinishLaunching:(NSNotification *)notification { (void)notification; }
@end

@interface TestPlaybackReceiver : RAOPReceiver {
    NSString *lastCommand;
    NSString *testAdvertisedName;
    NSUInteger commandCount;
}
- (void)setTestPlaying:(BOOL)playing packetTime:(double)packetTime referenceTime:(double)referenceTime elapsed:(double)elapsed;
- (void)setTestConnected:(BOOL)connected;
- (void)setTestVolume:(float)value;
- (void)setTestLastSourceUncertain:(BOOL)uncertain;
- (void)setTestResumeProbePending:(BOOL)pending;
- (NSString *)lastCommand;
- (NSUInteger)commandCount;
- (NSString *)testAdvertisedName;
@end

@implementation TestPlaybackReceiver
- (void)setTestPlaying:(BOOL)playing packetTime:(double)packetTime referenceTime:(double)referenceTime elapsed:(double)elapsed {
    @synchronized(self) {
        incomingSessionActive = YES;
        isPlaying = playing;
        lastAudioPacketTime = packetTime;
        progressReferenceTime = referenceTime;
        elapsedPlaybackTime = elapsed;
    }
}
- (void)setTestConnected:(BOOL)connected { incomingSessionActive = connected; }
- (void)setTestVolume:(float)value {
    @synchronized(self) { volume = value; }
}
- (void)setTestLastSourceUncertain:(BOOL)uncertain {
    @synchronized(self) { lastSourceUncertain = uncertain; }
}
- (void)setTestResumeProbePending:(BOOL)pending {
    @synchronized(self) { resumeProbePending = pending; }
}
- (void)sendDACPCommand:(NSString *)command {
    [lastCommand release];
    lastCommand = [command copy];
    commandCount++;
}
- (NSString *)lastCommand { return lastCommand; }
- (NSUInteger)commandCount { return commandCount; }
- (BOOL)canControlSender { return incomingSessionActive || lastSourceUncertain; }
- (BOOL)isResumeProbePending { return resumeProbePending; }
- (void)setAdvertisedName:(NSString *)name {
    [testAdvertisedName release];
    testAdvertisedName = [name copy];
}
- (NSString *)testAdvertisedName { return testAdvertisedName; }
- (void)dealloc {
    [lastCommand release];
    [testAdvertisedName release];
    [super dealloc];
}
@end

@interface DACPTestReceiver : RAOPReceiver {
    NSConditionLock *completedCommands;
}
- (void)configureAddress:(NSData *)address;
- (void)simulateAudioPacket;
- (void)setTestElapsed:(double)elapsed;
- (void)forceLoginForNextSeek;
- (BOOL)waitForCompletedCommands:(NSInteger)count;
- (BOOL)hasCleanSeekAnchor;
- (void)setTestUncertainSource;
- (void)expireTestResumeProbe;
- (void)recoverTestResumeProbe;
@end

@implementation DACPTestReceiver
- (id)init {
    self = [super init];
    if (self != nil) completedCommands = [[NSConditionLock alloc] initWithCondition:0];
    return self;
}
- (void)configureAddress:(NSData *)address {
    const struct sockaddr_in *socketAddress = (const struct sockaddr_in *)[address bytes];
    @synchronized(self) {
        [dacpAddress release];
        [dacpAddressData release];
        [dacpIdentifier release];
        [dacpActiveRemote release];
        [connectedDeviceName release];
        incomingSessionActive = YES;
        isPlaying = YES;
        lastAudioPacketTime = [[NSDate date] timeIntervalSince1970];
        progressReferenceTime = lastAudioPacketTime - 5.0;
        elapsedPlaybackTime = 10.0;
        trackDuration = 100.0;
        dacpAddress = [@"127.0.0.1" copy];
        dacpAddressData = [address copy];
        dacpIdentifier = [@"38E1313C8B4AD7D3" copy];
        dacpPort = ntohs(socketAddress->sin_port);
        dacpActiveRemote = [@"test-token" copy];
        connectedDeviceName = [@"Test sender" copy];
    }
}
- (void)setTestUncertainSource {
    @synchronized(self) {
        incomingSessionActive = NO;
        lastSourceUncertain = YES;
    }
}
- (void)expireTestResumeProbe {
    NSUInteger generation;
    @synchronized(self) { generation = resumeProbeGeneration; }
    [self finishUncertainResumeProbeAfterTimeout:[NSNumber numberWithUnsignedLong:generation]];
}
- (void)recoverTestResumeProbe {
    @synchronized(self) { incomingSessionActive = YES; }
    [self markUncertainResumeProbeRecovered];
}
- (void)simulateAudioPacket {
    @synchronized(self) {
        lastAudioPacketTime = [[NSDate date] timeIntervalSince1970];
    }
}
- (void)setTestElapsed:(double)elapsed {
    @synchronized(self) {
        elapsedPlaybackTime = elapsed;
        progressReferenceTime = [[NSDate date] timeIntervalSince1970];
        trackDuration = 100.0;
    }
}
- (void)forceLoginForNextSeek {
    @synchronized(self) {
        [dacpSessionID release];
        dacpSessionID = nil;
        dacpSeekUnavailable = NO;
    }
}
- (void)finishDACPPlaybackCommand:(NSDictionary *)request succeeded:(BOOL)succeeded {
    [super finishDACPPlaybackCommand:request succeeded:succeeded];
    [completedCommands lock];
    NSInteger count = [completedCommands condition];
    [completedCommands unlockWithCondition:count + 1];
}
- (BOOL)waitForCompletedCommands:(NSInteger)count {
    BOOL acquired = [completedCommands lockWhenCondition:count beforeDate:[NSDate dateWithTimeIntervalSinceNow:4.0]];
    if (acquired) [completedCommands unlock];
    return acquired;
}
- (BOOL)hasCleanSeekAnchor {
    @synchronized(self) {
        return resumeProgressPending && !progressIsRelative && progressResumeOffset == 0.0;
    }
}
- (void)dealloc {
    [completedCommands release];
    [super dealloc];
}
@end

@interface DACPTestServer : NSObject {
    int listener;
    NSData *address;
    NSConditionLock *responseGate;
    NSString *response;
    NSString *lastRequest;
    NSString *loginRequest;
}
- (NSData *)address;
- (NSString *)lastRequest;
- (NSString *)loginRequest;
- (void)startWithResponse:(NSString *)status;
- (void)startLoginAndSeekSequence:(NSData *)loginBody;
- (void)startLoginFailure:(NSString *)status;
- (void)allowResponse;
@end

@implementation DACPTestServer
- (id)init {
    self = [super init];
    if (self != nil) {
        listener = socket(AF_INET, SOCK_STREAM, 0);
        struct sockaddr_in socketAddress;
        memset(&socketAddress, 0, sizeof(socketAddress));
        socketAddress.sin_len = sizeof(socketAddress);
        socketAddress.sin_family = AF_INET;
        socketAddress.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
        if (listener < 0 || bind(listener, (struct sockaddr *)&socketAddress, sizeof(socketAddress)) != 0 ||
            listen(listener, 4) != 0) {
            if (listener >= 0) close(listener);
            [self release];
            return nil;
        }
        socklen_t addressLength = sizeof(socketAddress);
        getsockname(listener, (struct sockaddr *)&socketAddress, &addressLength);
        address = [[NSData alloc] initWithBytes:&socketAddress length:addressLength];
        responseGate = [[NSConditionLock alloc] initWithCondition:0];
    }
    return self;
}
- (NSData *)address { return address; }
- (NSString *)lastRequest {
    NSString *request;
    @synchronized(self) { request = [lastRequest retain]; }
    return [request autorelease];
}
- (NSString *)loginRequest {
    NSString *request;
    @synchronized(self) { request = [loginRequest retain]; }
    return [request autorelease];
}
- (void)startWithResponse:(NSString *)status {
    [response release];
    response = [status copy];
    [responseGate lock];
    [responseGate unlockWithCondition:0];
    [NSThread detachNewThreadSelector:@selector(serve) toTarget:self withObject:nil];
}
- (void)allowResponse {
    [responseGate lock];
    [responseGate unlockWithCondition:1];
}
- (void)startLoginAndSeekSequence:(NSData *)loginBody {
    [NSThread detachNewThreadSelector:@selector(serveLoginAndSeek:)
                             toTarget:self withObject:loginBody];
}
- (void)startLoginFailure:(NSString *)status {
    [response release];
    response = [status copy];
    [NSThread detachNewThreadSelector:@selector(serveLoginFailure) toTarget:self withObject:nil];
}
- (NSString *)readRequestFromClient:(int)client {
    char buffer[2048];
    size_t length = 0;
    buffer[0] = '\0';
    while (length < sizeof(buffer) - 1 && strstr(buffer, "\r\n\r\n") == NULL) {
        ssize_t received = recv(client, buffer + length, sizeof(buffer) - 1 - length, 0);
        if (received <= 0) break;
        length += (size_t)received;
        buffer[length] = '\0';
    }
    return [[[NSString alloc] initWithBytes:buffer length:length encoding:NSUTF8StringEncoding] autorelease];
}
- (void)sendStatus:(NSString *)status body:(NSData *)body toClient:(int)client {
    NSString *headers = [NSString stringWithFormat:
        @"HTTP/1.1 %@\r\nContent-Length: %lu\r\nConnection: close\r\n\r\n",
        status, (unsigned long)[body length]];
    NSData *headerData = [headers dataUsingEncoding:NSASCIIStringEncoding];
    send(client, [headerData bytes], [headerData length], 0);
    if ([body length] > 0) send(client, [body bytes], [body length], 0);
}
- (void)serveLoginAndSeek:(NSData *)loginBody {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    int loginClient = accept(listener, NULL, NULL);
    if (loginClient >= 0) {
        NSString *request = [self readRequestFromClient:loginClient];
        @synchronized(self) {
            [loginRequest release];
            loginRequest = [request copy];
        }
        [self sendStatus:@"200 OK" body:loginBody toClient:loginClient];
        close(loginClient);
    }
    int seekClient = accept(listener, NULL, NULL);
    if (seekClient >= 0) {
        NSString *request = [self readRequestFromClient:seekClient];
        @synchronized(self) {
            [lastRequest release];
            lastRequest = [request copy];
        }
        [self sendStatus:@"204 No Content" body:nil toClient:seekClient];
        close(seekClient);
    }
    [pool drain];
}
- (void)serveLoginFailure {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    int client = accept(listener, NULL, NULL);
    if (client >= 0) {
        NSString *request = [self readRequestFromClient:client];
        @synchronized(self) {
            [loginRequest release];
            loginRequest = [request copy];
        }
        [self sendStatus:response body:nil toClient:client];
        close(client);
    }
    [pool drain];
}
- (void)serve {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    int client = accept(listener, NULL, NULL);
    if (client >= 0) {
        char buffer[2048];
        size_t length = 0;
        buffer[0] = '\0';
        while (length < sizeof(buffer) - 1 && strstr(buffer, "\r\n\r\n") == NULL) {
            ssize_t received = recv(client, buffer + length, sizeof(buffer) - 1 - length, 0);
            if (received <= 0) break;
            length += (size_t)received;
            buffer[length] = '\0';
        }
        @synchronized(self) {
            [lastRequest release];
            lastRequest = [[NSString alloc] initWithBytes:buffer length:length encoding:NSUTF8StringEncoding];
        }
        [responseGate lockWhenCondition:1];
        [responseGate unlock];
        const char *status = [response UTF8String];
        send(client, "HTTP/1.1 ", 9, 0);
        send(client, status, strlen(status), 0);
        send(client, "\r\nContent-Length: 0\r\n\r\n", 23, 0);
        close(client);
    }
    [pool drain];
}
- (void)dealloc {
    if (listener >= 0) close(listener);
    [address release];
    [responseGate release];
    [response release];
    [lastRequest release];
    [loginRequest release];
    [super dealloc];
}
@end

static BOOL Check(BOOL condition, NSString *message) {
    if (!condition) NSLog(@"FAIL: %@", message);
    return condition;
}

static BOOL WaitForDACPCommand(RAOPReceiver *receiver) {
    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:4.0];
    while ([receiver isDACPPlaybackCommandPending] && [deadline timeIntervalSinceNow] > 0.0) {
        [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
    }
    return ![receiver isDACPPlaybackCommandPending];
}

static BOOL WaitForDACPSeek(RAOPReceiver *receiver) {
    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:4.0];
    while ([receiver isDACPSeekPending] && [deadline timeIntervalSinceNow] > 0.0) {
        [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
    }
    return ![receiver isDACPSeekPending];
}

static BOOL SendTransportKeyWithRepeat(NSWindow *window, unichar character, NSUInteger modifiers,
                                       unsigned short keyCode, BOOL repeated) {
    NSString *characters = [NSString stringWithCharacters:&character length:1];
    NSEvent *event = [NSEvent keyEventWithType:NSKeyDown location:NSZeroPoint modifierFlags:modifiers
                                    timestamp:0 windowNumber:[window windowNumber] context:nil
                                   characters:characters charactersIgnoringModifiers:characters
                                    isARepeat:repeated keyCode:keyCode];
    if (character == NSLeftArrowFunctionKey || character == NSRightArrowFunctionKey) {
        [window sendEvent:event];
        if (!repeated) {
            event = [NSEvent keyEventWithType:NSKeyUp location:NSZeroPoint modifierFlags:modifiers
                                    timestamp:0 windowNumber:[window windowNumber] context:nil
                                   characters:characters charactersIgnoringModifiers:characters
                                    isARepeat:NO keyCode:keyCode];
            [window sendEvent:event];
        }
        return YES;
    }
    return [window performKeyEquivalent:event];
}

static BOOL SendTransportKey(NSWindow *window, unichar character, NSUInteger modifiers, unsigned short keyCode) {
    return SendTransportKeyWithRepeat(window, character, modifiers, keyCode, NO);
}

static void SendWindowTrackPress(NSWindow *window, unichar character, unsigned short keyCode) {
    NSString *characters = [NSString stringWithCharacters:&character length:1];
    NSUInteger modifiers = NSNumericPadKeyMask | NSFunctionKeyMask;
    NSEvent *event = [NSEvent keyEventWithType:NSKeyDown location:NSZeroPoint modifierFlags:modifiers
                                    timestamp:0 windowNumber:[window windowNumber] context:nil
                                   characters:characters charactersIgnoringModifiers:characters
                                    isARepeat:NO keyCode:keyCode];
    [window sendEvent:event];
    [window sendEvent:event];
    event = [NSEvent keyEventWithType:NSKeyDown location:NSZeroPoint modifierFlags:modifiers
                            timestamp:0 windowNumber:[window windowNumber] context:nil
                           characters:characters charactersIgnoringModifiers:characters
                            isARepeat:YES keyCode:keyCode];
    [window sendEvent:event];
    event = [NSEvent keyEventWithType:NSKeyUp location:NSZeroPoint modifierFlags:modifiers
                            timestamp:0 windowNumber:[window windowNumber] context:nil
                           characters:characters charactersIgnoringModifiers:characters
                            isARepeat:NO keyCode:keyCode];
    [window sendEvent:event];
}

static NSBitmapImageRep *RenderButton(NSButton *button) {
    NSBitmapImageRep *bitmap = [button bitmapImageRepForCachingDisplayInRect:[button bounds]];
    [button cacheDisplayInRect:[button bounds] toBitmapImageRep:bitmap];
    return bitmap;
}

static float ButtonPixelBrightness(NSBitmapImageRep *bitmap, NSInteger x, NSInteger y) {
    NSColor *color = [[bitmap colorAtX:x y:y] colorUsingColorSpaceName:NSCalibratedRGBColorSpace];
    return [color redComponent];
}

int main(void) {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
    TestPlaybackApplication *application = [TestPlaybackApplication sharedApplication];
    NSUserDefaults *settingsDefaults = [NSUserDefaults standardUserDefaults];
    id savedAdvertisedName = [[settingsDefaults objectForKey:PowerPlayAdvertisedNamePreferenceKey] retain];
    id savedGrowlSetting = [[settingsDefaults objectForKey:PowerPlayGrowlNotificationsPreferenceKey] retain];
    id savedConsoleSetting = [[settingsDefaults objectForKey:@"PowerPlayConsoleLoggingEnabled"] retain];
    [settingsDefaults registerDefaults:[NSDictionary dictionaryWithObjectsAndKeys:
        @"PowerPlay", PowerPlayAdvertisedNamePreferenceKey,
        [NSNumber numberWithBool:YES], PowerPlayGrowlNotificationsPreferenceKey,
        [NSNumber numberWithBool:NO], @"PowerPlayConsoleLoggingEnabled", nil]];
    TestPlaybackReceiver *receiver = [[TestPlaybackReceiver alloc] init];
    AirPlayReceiverAppDelegate *delegate = [[TestMenuLifecycleDelegate alloc] init];
    [delegate setValue:receiver forKey:@"receiver"];
    [delegate buildUI];
    NSView *progress = [delegate valueForKey:@"playbackProgress"];
    NSTextField *totalTime = [delegate valueForKey:@"playbackTimeText"];
    NSSlider *volumeSlider = [delegate valueForKey:@"volumeSlider"];
    NSView *volume = volumeSlider;
    NSTextField *volumeText = [delegate valueForKey:@"volumeText"];
    NSView *previous = [delegate valueForKey:@"prevButton"];
    NSView *play = [delegate valueForKey:@"playPauseButton"];
    NSView *next = [delegate valueForKey:@"nextButton"];
    BOOL passed = Check([totalTime alignment] == NSLeftTextAlignment &&
                        NSMinX([totalTime frame]) >= NSMaxX([progress frame]) &&
                        NSMinX([totalTime frame]) - NSMaxX([progress frame]) <= 12.0 &&
                        NSWidth([totalTime frame]) >= 60.0,
                        @"total time should be readable immediately beside the progress bar");
    passed &= Check(fabs(NSMidX([play frame]) - NSMidX([volume frame])) <= 10.0 &&
                    NSMidX([previous frame]) < NSMidX([play frame]) &&
                    NSMidX([play frame]) < NSMidX([next frame]) &&
                    NSWidth([play frame]) > 46.0 && NSWidth([play frame]) <= 54.0 &&
                    NSEqualSizes([previous frame].size, [play frame].size) &&
                    NSEqualSizes([next frame].size, [play frame].size),
                    @"transport buttons should be slightly larger and centered below the volume control");
    NSButton *renderedPlay = (NSButton *)play;
    [renderedPlay setEnabled:YES];
    NSBitmapImageRep *normalButton = RenderButton(renderedPlay);
    float topBrightness = ButtonPixelBrightness(normalButton, 24, 9);
    float bottomBrightness = ButtonPixelBrightness(normalButton, 24, 38);
    float glyphBrightness = ButtonPixelBrightness(normalButton, 24, 24);
    [[renderedPlay cell] setHighlighted:YES];
    NSBitmapImageRep *pressedButton = RenderButton(renderedPlay);
    passed &= Check(topBrightness > bottomBrightness &&
                    ButtonPixelBrightness(pressedButton, 24, 9) < topBrightness,
                    @"round transport buttons should be light at the top and darken when pressed");
    [[renderedPlay cell] setHighlighted:NO];
    [renderedPlay setEnabled:NO];
    NSBitmapImageRep *disabledButton = RenderButton(renderedPlay);
    passed &= Check(ButtonPixelBrightness(disabledButton, 24, 24) > glyphBrightness,
                    @"disabled transport buttons should visibly fade their symbols");
    [delegate refreshUI];
    NSView *quietSpeaker = nil;
    NSView *loudSpeaker = nil;
    NSView *content = [[delegate valueForKey:@"window"] contentView];
    for (NSView *view in [content subviews]) {
        if ([NSStringFromClass([view class]) isEqualToString:@"PowerPlaySpeakerIconView"]) {
            if ([[view valueForKey:@"loud"] boolValue]) loudSpeaker = view;
            else quietSpeaker = view;
        }
    }
    passed &= Check(quietSpeaker != nil && loudSpeaker != nil &&
                    NSMaxX([quietSpeaker frame]) <= NSMinX([volume frame]) &&
                    NSMinX([loudSpeaker frame]) >= NSMaxX([volume frame]) &&
                    NSMinX([volumeText frame]) >= NSMaxX([loudSpeaker frame]) &&
                    NSMaxX([volumeText frame]) <= NSWidth([content bounds]),
                    @"quiet and loud speakers and volume percentage should fit around the slider");
    [[NSNotificationCenter defaultCenter] addObserver:delegate
                                             selector:@selector(receiverMetadataDidChange:)
                                                 name:PowerPlayVolumeDidChangeNotification object:receiver];
    [receiver setTestVolume:0.0f];
    [[NSNotificationCenter defaultCenter] postNotificationName:PowerPlayVolumeDidChangeNotification object:receiver];
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
    passed &= Check([[volumeText stringValue] isEqualToString:@"0%"] &&
                    [volumeSlider floatValue] == 0.0f,
                    @"sender volume notifications should update the slider and percentage");
    [receiver setTestVolume:1.0f];
    [[NSNotificationCenter defaultCenter] postNotificationName:PowerPlayVolumeDidChangeNotification object:receiver];
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
    passed &= Check([[volumeText stringValue] isEqualToString:@"100%"] &&
                    [volumeSlider floatValue] == 1.0f,
                    @"sender maximum volume should display 100 percent");
    [volumeSlider setFloatValue:0.376f];
    [delegate changeVolume:volumeSlider];
    passed &= Check([[volumeText stringValue] isEqualToString:@"38%"] &&
                    fabs([receiver volumeValue] - 0.376f) < 0.001f,
                    @"local slider changes should update receiver volume and rounded percentage");
    [[NSNotificationCenter defaultCenter] removeObserver:delegate
                                                    name:PowerPlayVolumeDidChangeNotification object:receiver];
    [application setDelegate:delegate];
    [application finishLaunching];
    [application setDelegate:nil];
    NSMenu *mainMenu = [application mainMenu];
    NSMenuItem *appMenuItem = [mainMenu numberOfItems] > 0 ? [mainMenu itemAtIndex:0] : nil;
    passed &= Check(appMenuItem != nil && [appMenuItem submenu] != nil &&
                    [application registeredApplicationMenu] == [appMenuItem submenu],
                    @"application submenu should be installed and registered during launch");
    NSInteger mainMenuCount = [mainMenu numberOfItems];
    [delegate installApplicationMenu];
    passed &= Check([mainMenu numberOfItems] == mainMenuCount &&
                    [mainMenu itemAtIndex:0] == appMenuItem &&
                    [application registeredApplicationMenu] == [appMenuItem submenu],
                    @"reinstalling the application menu should reuse and register the existing item");
    [delegate showSettings:nil];
    NSTextField *settingsName = [delegate valueForKey:@"advertisedNameField"];
    NSButton *growlSetting = [delegate valueForKey:@"growlNotificationsButton"];
    NSButton *consoleSetting = [delegate valueForKey:@"consoleLoggingButton"];
    passed &= Check([[settingsName stringValue] isEqualToString:@"PowerPlay"] &&
                        [growlSetting state] == NSOnState && [consoleSetting state] == NSOffState,
                        @"settings window should show PowerPlay, Growl enabled, and Console logging disabled by default");
    [settingsName setStringValue:@"Studio Receiver"];
    [growlSetting setState:NSOffState];
    [consoleSetting setState:NSOnState];
    [delegate settingsChanged:nil];
    passed &= Check([[settingsDefaults stringForKey:PowerPlayAdvertisedNamePreferenceKey] isEqualToString:@"Studio Receiver"] &&
                    ![settingsDefaults boolForKey:PowerPlayGrowlNotificationsPreferenceKey] &&
                    [settingsDefaults boolForKey:@"PowerPlayConsoleLoggingEnabled"] &&
                    [[receiver testAdvertisedName] isEqualToString:@"Studio Receiver"],
                    @"settings changes should persist and update the advertised name");
    [delegate resetSettingsToDefaults:nil];
    passed &= Check([[settingsDefaults stringForKey:PowerPlayAdvertisedNamePreferenceKey] isEqualToString:@"PowerPlay"] &&
                    [settingsDefaults boolForKey:PowerPlayGrowlNotificationsPreferenceKey] &&
                    ![settingsDefaults boolForKey:@"PowerPlayConsoleLoggingEnabled"],
                    @"Reset to Defaults should restore all three settings");
    NSMenu *settingsMenu = [[[NSApp mainMenu] itemAtIndex:0] submenu];
    BOOL foundSettingsShortcut = NO;
    NSInteger menuIndex;
    for (menuIndex = 0; menuIndex < (NSInteger)[settingsMenu numberOfItems]; menuIndex++) {
        NSMenuItem *menuItem = [settingsMenu itemAtIndex:menuIndex];
        if ([[menuItem title] isEqualToString:@"Settings..."] &&
            [[menuItem keyEquivalent] isEqualToString:@","] &&
            [menuItem keyEquivalentModifierMask] == NSCommandKeyMask) {
            foundSettingsShortcut = YES;
        }
    }
    passed &= Check(foundSettingsShortcut, @"Settings should be available from Command-comma");
    [delegate closeSettings:nil];
    if (savedAdvertisedName != nil) [settingsDefaults setObject:savedAdvertisedName forKey:PowerPlayAdvertisedNamePreferenceKey];
    else [settingsDefaults removeObjectForKey:PowerPlayAdvertisedNamePreferenceKey];
    if (savedGrowlSetting != nil) [settingsDefaults setObject:savedGrowlSetting forKey:PowerPlayGrowlNotificationsPreferenceKey];
    else [settingsDefaults removeObjectForKey:PowerPlayGrowlNotificationsPreferenceKey];
    if (savedConsoleSetting != nil) [settingsDefaults setObject:savedConsoleSetting forKey:@"PowerPlayConsoleLoggingEnabled"];
    else [settingsDefaults removeObjectForKey:@"PowerPlayConsoleLoggingEnabled"];
    [savedAdvertisedName release];
    [savedGrowlSetting release];
    [savedConsoleSetting release];
    NSButton *button = [delegate valueForKey:@"playPauseButton"];
    NSTextField *status = [delegate valueForKey:@"statusText"];
    double now = [[NSDate date] timeIntervalSince1970];

    unsigned char clearPacketBytes[20];
    memset(clearPacketBytes, 0x5a, sizeof(clearPacketBytes));
    NSData *clearPacket = [NSData dataWithBytes:clearPacketBytes length:sizeof(clearPacketBytes)];
    NSData *clearPayload = PowerPlayAudioPayload(clearPacket, NSMakeRange(12, 8), NO, nil, nil);
    passed &= Check([clearPayload isEqualToData:[clearPacket subdataWithRange:NSMakeRange(12, 8)]],
                    @"RTP audio without SDP encryption keys should pass through as clear payload");
    passed &= Check(PowerPlayAudioPayload(clearPacket, NSMakeRange(12, 8), YES, nil, nil) == nil,
                    @"encrypted RTP without valid keys must not be treated as clear audio");

    [receiver setTestPlaying:YES packetTime:0.0 referenceTime:now - 10.0 elapsed:23.0];
    [delegate refreshPlaybackProgress:nil];
    passed &= Check(![receiver isPlaying] && fabs([receiver elapsedPlaybackTimeValue] - 23.0) < 0.01,
                    @"RECORD without audio must not start playback or advance the clock");
    passed &= Check([[button toolTip] isEqualToString:@"Play"], @"idle button should offer Play");
    passed &= Check([[status stringValue] hasPrefix:@"Connected"], @"idle status should show a connection without playback");

    [receiver setTestPlaying:YES packetTime:now referenceTime:now - 1.0 elapsed:23.0];
    [delegate refreshPlaybackProgress:nil];
    passed &= Check([receiver isPlaying] && [receiver elapsedPlaybackTimeValue] >= 24.0,
                    @"recent audio must indicate playing and advance the clock");
    passed &= Check([[button toolTip] isEqualToString:@"Pause"], @"playing button should offer Pause");
    passed &= Check([[status stringValue] hasPrefix:@"Playing"], @"playing status should reflect playback");
    [delegate togglePlayPause:nil];
    passed &= Check([receiver commandCount] == 1 && [[receiver lastCommand] isEqualToString:@"playpause"],
                    @"pause action should toggle the sender");

    [receiver setTestPlaying:YES packetTime:now - 5.0 referenceTime:now - 10.0 elapsed:23.0];
    [delegate refreshPlaybackProgress:nil];
    double pausedElapsed = [receiver elapsedPlaybackTimeValue];
    passed &= Check(![receiver isPlaying] && fabs(pausedElapsed - 29.5) < 0.01,
                    @"audio inactivity must stop playback and freeze the clock");
    passed &= Check([[button toolTip] isEqualToString:@"Play"], @"paused button should offer Play");
    passed &= Check([[status stringValue] hasPrefix:@"Connected"], @"paused status should not claim playback");
    [delegate togglePlayPause:nil];
    passed &= Check([receiver commandCount] == 2 && [[receiver lastCommand] isEqualToString:@"playpause"],
                    @"play action should toggle the sender again");

    [receiver setTestPlaying:YES packetTime:[[NSDate date] timeIntervalSince1970]
               referenceTime:[[NSDate date] timeIntervalSince1970] elapsed:pausedElapsed];
    [delegate refreshPlaybackProgress:nil];
    passed &= Check([receiver isPlaying] && [[button toolTip] isEqualToString:@"Pause"],
                    @"resumed audio must restore the pause button");

    [receiver setTestPlaying:NO packetTime:0.0 referenceTime:0.0 elapsed:0.0];
    [delegate refreshUI];
    NSWindow *window = [delegate valueForKey:@"window"];
    passed &= Check(SendTransportKey(window, NSLeftArrowFunctionKey, NSNumericPadKeyMask | NSFunctionKeyMask, 123) &&
                    [receiver commandCount] == 3 && [[receiver lastCommand] isEqualToString:@"previtem"],
                    @"left arrow should send previous track");
    passed &= Check(SendTransportKey(window, ' ', 0, 49) &&
                    [receiver commandCount] == 4 && [[receiver lastCommand] isEqualToString:@"playpause"],
                    @"space should toggle playback");
    passed &= Check(SendTransportKey(window, NSRightArrowFunctionKey, NSNumericPadKeyMask | NSFunctionKeyMask, 124) &&
                    [receiver commandCount] == 5 && [[receiver lastCommand] isEqualToString:@"nextitem"],
                    @"right arrow should send next track");
    SendTransportKeyWithRepeat(window, NSLeftArrowFunctionKey, NSNumericPadKeyMask | NSFunctionKeyMask, 123, YES);
    SendTransportKeyWithRepeat(window, NSRightArrowFunctionKey, NSNumericPadKeyMask | NSFunctionKeyMask, 124, YES);
    passed &= Check([receiver commandCount] == 5, @"repeated arrow key events must not skip extra tracks");
    [window resignKeyWindow];
    SendTransportKey(window, NSLeftArrowFunctionKey, NSNumericPadKeyMask | NSFunctionKeyMask, 123);
    SendTransportKey(window, NSRightArrowFunctionKey, NSNumericPadKeyMask | NSFunctionKeyMask, 124);
    passed &= Check([receiver commandCount] == 7, @"separate arrow presses must each skip one track");
    [[delegate valueForKey:@"prevButton"] performClick:nil];
    [[delegate valueForKey:@"nextButton"] performClick:nil];
    passed &= Check([receiver commandCount] == 9, @"track button clicks must each skip one track");
    [window makeFirstResponder:[delegate valueForKey:@"prevButton"]];
    SendWindowTrackPress(window, NSLeftArrowFunctionKey, 123);
    passed &= Check([receiver commandCount] == 10 && [[receiver lastCommand] isEqualToString:@"previtem"],
                    @"left arrow press and release should send one previous command");
    SendWindowTrackPress(window, NSRightArrowFunctionKey, 124);
    passed &= Check([receiver commandCount] == 11 && [[receiver lastCommand] isEqualToString:@"nextitem"],
                    @"right arrow press and release should send one next command");
    [receiver setTestPlaying:NO packetTime:0.0 referenceTime:0.0 elapsed:4.999];
    [[delegate valueForKey:@"prevButton"] performClick:nil];
    passed &= Check([receiver commandCount] == 12 && [[receiver lastCommand] isEqualToString:@"previtem"],
                    @"previous should send previtem early in a track");
    [receiver setTestPlaying:NO packetTime:0.0 referenceTime:0.0 elapsed:15.0];
    SendTransportKey(window, NSLeftArrowFunctionKey, NSNumericPadKeyMask | NSFunctionKeyMask, 123);
    passed &= Check([receiver commandCount] == 13 &&
                    [[receiver lastCommand] isEqualToString:@"previtem"],
                    @"previous should send previtem late in a track and let the sender handle restart");
    SendTransportKey(window, ' ', NSCommandKeyMask, 49);
    passed &= Check([receiver commandCount] == 13, @"modified keys must not trigger transport shortcuts");
    [receiver setTestConnected:NO];
    [delegate refreshUI];
    SendTransportKey(window, NSLeftArrowFunctionKey, NSNumericPadKeyMask | NSFunctionKeyMask, 123);
    SendTransportKey(window, ' ', 0, 49);
    SendTransportKey(window, NSRightArrowFunctionKey, NSNumericPadKeyMask | NSFunctionKeyMask, 124);
    passed &= Check([receiver commandCount] == 13, @"disconnected transport buttons must ignore shortcuts");
    [receiver setTestLastSourceUncertain:YES];
    [delegate refreshUI];
    passed &= Check([[status stringValue] isEqualToString:@"Last source: AirPlay device (paused or disconnected)"] &&
                    [button isEnabled] && ![(id)progress isSeekEnabled],
                    @"an uncertain last source should remain controllable without enabling seeking");
    [receiver setTestResumeProbePending:YES];
    [delegate refreshUI];
    passed &= Check([[status stringValue] isEqualToString:@"Checking AirPlay source..."] &&
                    ![button isEnabled],
                    @"playback probing should show progress and prevent duplicate commands");
    [receiver setTestResumeProbePending:NO];
    [receiver setTestLastSourceUncertain:NO];
    [delegate refreshUI];
    passed &= Check([[status stringValue] isEqualToString:@"Waiting for AirPlay source..."],
                    @"without an active or uncertain source the UI should show waiting");

    [delegate applicationWillTerminate:[NSNotification notificationWithName:@"TestTermination" object:nil]];
    [delegate release];

    DACPTestServer *server = [[DACPTestServer alloc] init];
    DACPTestReceiver *dacpReceiver = [[DACPTestReceiver alloc] init];
    passed &= Check(server != nil, @"local DACP test server must start");
    if (server != nil) {
        [dacpReceiver configureAddress:[server address]];
        AirPlayReceiverAppDelegate *dacpDelegate = [[AirPlayReceiverAppDelegate alloc] init];
        [dacpDelegate setValue:dacpReceiver forKey:@"receiver"];
        [dacpReceiver release];
        [dacpDelegate buildUI];
        NSButton *dacpButton = [dacpDelegate valueForKey:@"playPauseButton"];
        [server startWithResponse:@"204 No Content"];
        [dacpDelegate togglePlayPause:nil];
        passed &= Check([dacpReceiver isDACPPlaybackCommandPending], @"toggle should remain pending until its response");
        passed &= Check(![dacpButton isEnabled], @"button must be disabled while the toggle is pending");
        passed &= Check(!SendTransportKey([dacpDelegate valueForKey:@"window"], ' ', 0, 49),
                @"space must not trigger while the toggle is pending");
        [dacpReceiver togglePlayPause];
        [server allowResponse];
        passed &= Check(WaitForDACPCommand(dacpReceiver), @"pause command should complete");
        double frozenElapsed = [dacpReceiver elapsedPlaybackTimeValue];
        [dacpReceiver simulateAudioPacket];
        [dacpDelegate refreshUI];
        passed &= Check(![dacpReceiver isPlaying] && fabs([dacpReceiver elapsedPlaybackTimeValue] - frozenElapsed) < 0.01,
                        @"acknowledged pause must ignore continuing audio packets");
        passed &= Check([dacpButton isEnabled] && [[dacpButton toolTip] isEqualToString:@"Play"],
                        @"acknowledged pause must restore the play button");

        [server startWithResponse:@"500 Internal Server Error"];
        [dacpDelegate togglePlayPause:nil];
        [server allowResponse];
        passed &= Check(WaitForDACPCommand(dacpReceiver) && ![dacpReceiver isPlaying],
                        @"failed toggle must leave playback paused");
        [dacpDelegate refreshUI];
        passed &= Check([dacpButton isEnabled] && [[dacpButton toolTip] isEqualToString:@"Play"],
                        @"failed toggle must restore the play button");

        [server startWithResponse:@"204 No Content"];
        [dacpDelegate togglePlayPause:nil];
        [server allowResponse];
        passed &= Check(WaitForDACPCommand(dacpReceiver) && [dacpReceiver isPlaying],
                        @"acknowledged second toggle must resume playback");
        [dacpDelegate refreshUI];
        passed &= Check([dacpButton isEnabled] && [[dacpButton toolTip] isEqualToString:@"Pause"],
                        @"acknowledged resume must restore the pause button");
        passed &= Check([dacpReceiver waitForCompletedCommands:3], @"toggle commands must finish");
        passed &= Check([[server lastRequest] hasPrefix:@"GET /ctrl-int/1/playpause HTTP/1.1\r\n"],
                @"transport commands must continue to use GET");

        [server startWithResponse:@"500 Internal Server Error"];
        [dacpDelegate previousTrack:nil];
        [server allowResponse];
        passed &= Check([dacpReceiver waitForCompletedCommands:4] && [dacpReceiver elapsedPlaybackTimeValue] >= 10.0,
            @"failed previous command must leave elapsed time unchanged");
        passed &= Check([[server lastRequest] hasPrefix:@"GET /ctrl-int/1/previtem HTTP/1.1\r\n"] &&
                [[server lastRequest] rangeOfString:@"Active-Remote: test-token\r\n"].location != NSNotFound,
            @"previous must send the sender-supported DACP command and Active-Remote token");

        [server startWithResponse:@"204 No Content"];
        [dacpDelegate previousTrack:nil];
        [server allowResponse];
        passed &= Check([dacpReceiver waitForCompletedCommands:5] && [dacpReceiver elapsedPlaybackTimeValue] >= 10.0,
            @"successful previous must wait for sender progress before changing the clock");

        [dacpReceiver setTestElapsed:14.0];
        [server startWithResponse:@"204 No Content"];
        [dacpDelegate previousTrack:nil];
        [dacpReceiver applyParsedMetadata:[NSDictionary dictionaryWithObject:@"Another Track" forKey:@"title"]];
        [dacpReceiver setTestElapsed:25.0];
        [server allowResponse];
        passed &= Check([dacpReceiver waitForCompletedCommands:6] && [dacpReceiver elapsedPlaybackTimeValue] >= 25.0,
                @"late previous response must not reset a different track");

        unsigned char loginBytes[] = {
            'm', 'l', 'o', 'g', 0, 0, 0, 12,
            'm', 'l', 'i', 'd', 0, 0, 0, 4, 0, 0, 0x12, 0x34
        };
        NSData *loginBody = [NSData dataWithBytes:loginBytes length:sizeof(loginBytes)];
        NSProgressIndicator *seekBar = [dacpDelegate valueForKey:@"playbackProgress"];
        NSRect seekFrame = [seekBar convertRect:[seekBar bounds] toView:nil];
        NSPoint seekPoint = NSMakePoint(NSMinX(seekFrame) + NSWidth(seekFrame) * 0.375,
                                        NSMidY(seekFrame));
        NSEvent *seekClick = [NSEvent mouseEventWithType:NSLeftMouseDown location:seekPoint
            modifierFlags:0 timestamp:0 windowNumber:[[dacpDelegate valueForKey:@"window"] windowNumber]
            context:nil eventNumber:1 clickCount:1 pressure:1.0];
        [dacpDelegate refreshUI];
        passed &= Check([seekBar isSeekEnabled], @"known track duration and active sender should enable seeking");
        [server startLoginAndSeekSequence:loginBody];
        [seekBar mouseDown:seekClick];
        passed &= Check([dacpReceiver isDACPSeekPending] && ![seekBar isSeekEnabled],
                        @"progress seeking should disable while the login and seek are pending");
        passed &= Check(WaitForDACPSeek(dacpReceiver), @"login and seek requests should complete");
        passed &= Check([[server loginRequest] hasPrefix:@"GET /login?pairing-guid=0x38E1313C8B4AD7D3&hasFP=1 HTTP/1.1\r\n"],
                        @"seek should authenticate with the sender DACP ID");
        passed &= Check([[server lastRequest] hasPrefix:@"POST /ctrl-int/1/setproperty?dacp.playingtime=37500&session-id=4660 HTTP/1.1\r\n"],
                        @"clicking 37.5 percent of a 100-second track should seek to 37.5 seconds");
        [dacpDelegate refreshUI];
        passed &= Check(fabs([dacpReceiver elapsedPlaybackTimeValue] - 37.5) < 0.1,
                @"successful seek should update elapsed time to the clicked position");
        passed &= Check([dacpReceiver hasCleanSeekAnchor],
                @"sender progress after seek should use the new position without adding an offset");
        passed &= Check([seekBar isSeekEnabled], @"successful seek should re-enable the progress bar");

        [dacpReceiver forceLoginForNextSeek];
        double displayedPosition = [seekBar doubleValue];
        double elapsedBeforeUnsupportedSeek = [dacpReceiver elapsedPlaybackTimeValue];
        [server startLoginFailure:@"404 Not Found"];
        [seekBar mouseDown:seekClick];
        passed &= Check(WaitForDACPSeek(dacpReceiver), @"unsupported login should finish the pending seek");
        [dacpDelegate refreshUI];
        passed &= Check(![seekBar isSeekEnabled], @"sender without a DAAP login route should disable seeking");
        passed &= Check(fabs([seekBar doubleValue] - displayedPosition) < 0.001 &&
                fabs([dacpReceiver elapsedPlaybackTimeValue] - elapsedBeforeUnsupportedSeek) < 0.1,
                @"failed seek must not optimistically move the bar or elapsed time");
        [seekBar mouseDown:seekClick];
        passed &= Check(fabs([seekBar doubleValue] - displayedPosition) < 0.001,
                @"disabled unsupported seek control must ignore later clicks");

        [dacpReceiver setTestUncertainSource];
        [dacpDelegate refreshUI];
        passed &= Check([[[dacpDelegate valueForKey:@"statusText"] stringValue]
                         isEqualToString:@"Last source: Test sender (paused or disconnected)"] &&
                        [dacpButton isEnabled],
                        @"uncertain paused source should keep the play control enabled");
        [server startWithResponse:@"500 Internal Server Error"];
        [dacpDelegate togglePlayPause:nil];
        [server allowResponse];
        passed &= Check([dacpReceiver waitForCompletedCommands:9] &&
                        ![dacpReceiver hasUncertainLastSource] &&
                        ![dacpReceiver isResumeProbePending],
                        @"an unacknowledged resume command should return to waiting");
        [dacpDelegate refreshUI];
        passed &= Check([[[dacpDelegate valueForKey:@"statusText"] stringValue]
                         isEqualToString:@"Waiting for AirPlay source..."] &&
                        ![dacpButton isEnabled],
                        @"failed resume should leave transport controls disabled");
        [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.1]];

        [dacpReceiver configureAddress:[server address]];
        [dacpReceiver setTestUncertainSource];
        [server startWithResponse:@"204 No Content"];
        [dacpDelegate togglePlayPause:nil];
        passed &= Check([dacpReceiver isDACPPlaybackCommandPending],
                        @"resume probe should wait for the sender acknowledgement");
        [server allowResponse];
        passed &= Check([dacpReceiver waitForCompletedCommands:10],
                        @"explicit play command should receive a DACP response");
        passed &= Check([[server lastRequest] hasPrefix:@"GET /ctrl-int/1/play HTTP/1.1\r\n"] &&
                        [dacpReceiver hasUncertainLastSource] &&
                        [dacpReceiver isResumeProbePending],
                        @"uncertain-state Play should send explicit play and wait for decoded audio");
        [dacpReceiver expireTestResumeProbe];
        [dacpDelegate refreshUI];
        passed &= Check(![dacpReceiver hasUncertainLastSource] &&
                        ![dacpReceiver isResumeProbePending] &&
                        [[[dacpDelegate valueForKey:@"statusText"] stringValue]
                         isEqualToString:@"Waiting for AirPlay source..."] &&
                        ![dacpButton isEnabled],
                        @"resume acknowledgement without decoded audio should return to waiting");
        [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.1]];

        [dacpReceiver configureAddress:[server address]];
        [dacpReceiver setTestUncertainSource];
        [server startWithResponse:@"204 No Content"];
        [dacpDelegate togglePlayPause:nil];
        [server allowResponse];
        passed &= Check([dacpReceiver waitForCompletedCommands:11] &&
                        [dacpReceiver isResumeProbePending],
                        @"a second explicit play should start a fresh audio probe");
        [dacpReceiver recoverTestResumeProbe];
        [dacpDelegate refreshUI];
        passed &= Check(![dacpReceiver hasUncertainLastSource] &&
                        ![dacpReceiver isResumeProbePending] &&
                        [dacpButton isEnabled],
                        @"decoded audio should confirm the sender and restore normal controls");
        [dacpDelegate applicationWillTerminate:[NSNotification notificationWithName:@"TestTermination" object:nil]];
        [dacpDelegate release];
    } else {
        [dacpReceiver release];
    }
    [server release];
    NSLog(@"Playback state tests %@", passed ? @"passed" : @"failed");
    [pool drain];
    return passed ? 0 : 1;
}