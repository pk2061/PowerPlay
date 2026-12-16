# Tiger Xcode Setup Checklist

## Architecture diagram

```mermaid
flowchart TD
    A[App target: PowerPlay] --> B[App/AirPlayReceiverAppDelegate]
    A --> C[App/main.m]
    A --> D[App/GrowlNotifier]

    B --> E[Network/RAOPReceiver]
    E --> F[Bonjour discovery]
    E --> G[RTSP control]
    E --> H[RTP stream]

    H --> I[Audio/ALACDecoder]
    I --> J[Audio/CoreAudioPlayer]

    H --> K[Metadata/AirPlayMetadataParser]
    K --> L[Cover art + title metadata]
    L --> B

    B --> M[UI/CoverArtView]
    B --> N[NSWindow / UI controls]

    D --> O[Growl notification]
```

## Build PowerPlay on Tiger

Do not create a new Cocoa project. The repository already contains the Xcode 2.5-compatible project and its Tiger build settings.

1. Extract the release source archive or check out the release tag on the Tiger iMac.
2. Open `PowerPlayApp.xcodeproj` from the repository root in Xcode 2.5.
3. Select the `PowerPlay` target and the `Release` configuration, then build.
4. The project targets Mac OS X 10.4, `ppc` and `i386`, GCC 4.0, and non-ARC Objective-C. It links Cocoa, CoreAudio, AudioToolbox, AudioUnit, CoreServices, and the system `libcrypto`.
5. Confirm the built app's About panel reports the release version, launch it, and test with an AirPlay sender.

`PowerPlay.xcodeproj` is an additional project file; use `PowerPlayApp.xcodeproj` for the documented Xcode 2.5 build.

### Optional Growl configuration
- Install and run a Tiger-compatible Growl version to display notifications.
- PowerPlay registers through distributed notifications; no Growl framework or build flag is required.
- Test track changes with and without artwork and check Growl's notification preferences.

### Host syntax check

Run `./Project/build.sh` from the repository root on a modern Mac to check Objective-C syntax. It does not create an app and does not replace a Tiger SDK build.

## Notes

This project preserves Tiger-era build settings for a classic RAOP/AirPlay receiver. Runtime compatibility still needs validation on the target Mac.
