#import <Cocoa/Cocoa.h>
#import "RAOPReceiver.h"
#import "GrowlNotifier.h"

@class CoverArtView;
@class PowerPlaySeekProgressIndicator;

#if defined(__OBJC__)
@protocol NSApplicationDelegate;
#endif

@interface AirPlayReceiverAppDelegate : NSObject <NSApplicationDelegate> {
    NSWindow *window;
    NSWindow *settingsWindow;
    NSTextField *advertisedNameField;
    NSButton *growlNotificationsButton;
    NSButton *consoleLoggingButton;
    NSButton *playPauseButton;
    NSButton *nextButton;
    NSButton *prevButton;
    NSSlider *volumeSlider;
    NSTextField *volumeText;
    NSTextField *titleText;
    NSTextField *artistText;
    NSTextField *albumText;
    NSTextField *elapsedTimeText;
    NSTextField *playbackTimeText;
    NSTextField *statusText;
    PowerPlaySeekProgressIndicator *playbackProgress;
    CoverArtView *coverView;
    RAOPReceiver *receiver;
    GrowlNotifier *growlNotifier;
    NSDictionary *lastGrowlTrack;
    NSDictionary *pendingGrowlTrack;
    BOOL showsRemainingTime;
    NSTimer *playbackRefreshTimer;
}

- (void)buildUI;
- (void)installApplicationMenu;
- (void)refreshUI;
- (void)refreshPlaybackProgress:(NSTimer *)timer;
- (void)showSettings:(id)sender;
- (void)resetSettingsToDefaults:(id)sender;
- (void)settingsChanged:(id)sender;
- (void)controlTextDidEndEditing:(NSNotification *)notification;
- (IBAction)closeSettings:(id)sender;

- (IBAction)showMainWindow:(id)sender;
- (IBAction)togglePlayPause:(id)sender;
- (IBAction)nextTrack:(id)sender;
- (IBAction)previousTrack:(id)sender;
- (IBAction)changeVolume:(id)sender;
- (IBAction)togglePlaybackTimeDisplay:(id)sender;
- (IBAction)seekPlayback:(id)sender;

@end
