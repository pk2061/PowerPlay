# PowerPlay

> This project was vibecoded with the help of Copilot.

[![Platform](https://img.shields.io/badge/platform-macOS%2010.4%20Tiger-8a8a8a?logo=apple)](https://github.com/pk2061/PowerPlay)
[![Language](https://img.shields.io/badge/language-Objective%E2%80%93C-6E4C13)](https://github.com/pk2061/PowerPlay)
[![Status](https://img.shields.io/badge/status-Experimental-orange)](https://github.com/pk2061/PowerPlay)

PowerPlay is an experimental classic RAOP/AirPlay audio receiver for Mac OS X 10.4 Tiger, written in non-ARC Objective-C. It advertises via Bonjour, receives audio from an AirPlay sender, and plays it through CoreAudio. Audible playback from an iPhone has been tested on a Tiger iMac.

![PowerPlay playing audio on Mac OS X Tiger](Resources/Images/PowerPlay-screenshot.jpg)

The project remains a prototype rather than a turnkey streaming product. It aims to stay compatible with Tiger-era runtimes and toolchains while implementing the classic RAOP protocol.

## Why this project exists

- Mac OS X Tiger does not ship with a public AirPlay receiver API.
- A real implementation needs the RAOP/AirTunes protocol stack: Bonjour discovery, RTSP negotiation, RTP audio, session setup, metadata parsing, and audio playback.
- This repository documents and implements the architecture in a way that is easier to reason about, extend, and validate on legacy systems.

## Current status

PowerPlay is experimental. [Version 0.8](https://github.com/pk2061/PowerPlay/releases/tag/v0.8) includes the source and a prebuilt universal app for PowerPC and Intel Macs running Mac OS X 10.4 Tiger. The attached app reports version 0.8 and a 10.4 minimum system version. Other system configurations, senders, and long-running use need further testing.

### Verified
- The 0.75 app builds and displays its version on a Tiger iMac. Its layout and the release disk image's Finder artwork have been checked on Tiger.
- The updated volume and transport controls have been checked on Tiger. The user reports that the 0.8 paused-source resume behavior works as expected.
- The app launches on the target iMac and publishes a Bonjour `_raop._tcp` service.
- Earlier Tiger tests confirmed audible playback from an iPhone and Synology Audio Station 5.2. Synology playback continued beyond the former 30-second RTSP timeout.
- The audio path has exercised Apple-Challenge, AES key negotiation, RTP reception and decryption, NTP timing exchange, Apple Lossless decoding, and CoreAudio output.
- Disconnecting the iPhone returns the app to its waiting state.
- The iPhone's sender name is displayed using the SDP session-information field when no client-name header is sent.
- Tiger testing confirms the progress bar stays synchronized with playback. Seeking is sender-dependent; this iPhone returns HTTP 404 to the DAAP login needed for seeking, so PowerPlay disables click-to-seek for it.
- Cover art now appears on the first track; this was verified on the Tiger iMac after fixing artwork that arrived before the track title.
- Playback timing recovered after rebooting the iPhone. Pause/resume timing should still be exercised during longer sessions.
- Long track, artist, and album labels scroll successfully on Tiger.

### Verified Systems
PowerPlay has been successfully run on the following systems:

| System | Processor | OS | Notes |
| --- | --- | --- | --- |
| iMac | G3 | Mac OS X 10.4.11 Tiger | PowerPC / 500 MHz |
| iMac | G4 | Mac OS X 10.5.8 Leopard | PowerPC |
| iMac | G5 | Mac OS X 10.4.11 Tiger | PowerPC |
| Mac mini | Core 2 Duo (C2D) | Mac OS X 10.5.8 | Intel / 2 GHz |
| PowerBook | G3 | Mac OS X 10.4.12 | PowerPC / 333 MHz |

### Implemented
- Classic RAOP RTSP session handling and UDP audio, control, and timing sockets, including unencrypted audio streams.
- Track title, artist, album, and cover-art display; optional Growl notifications; and sender volume mapping.
- Volume control with quiet and loud speaker indicators and a percentage readout of the receiver's linear volume.
- Playback progress with elapsed, total, and remaining time; click the progress bar to seek when the sender supports authenticated DACP seeking. Unsupported senders disable seeking without moving the displayed position. RTP silence is used as a pause fallback when the sender does not send `PAUSE`.
- Horizontally scrolling track, artist, and album labels when text overflows.
- Settings for the advertised receiver name, Growl notifications, and console logging.
- When a sender ends its RTSP session while paused, the Play control stays available. Play sends an explicit DACP resume command; PowerPlay waits for decoded audio before treating the sender as connected again.

### Limitations
- Playback timing is an estimate based on sender progress and audio activity. Duration may be unavailable, and a prolonged network interruption can be mistaken for a pause.
- Sender names use an advertised client-name header or the SDP session-information field, then fall back to a resolvable hostname or a generic label.
- Playback controls and protocol edge cases, synchronization, and compatibility across senders require further testing. AirPlay 2 support is not claimed.
- Some senders end the audio session while paused. After an established session sends TEARDOWN, PowerPlay keeps the last track visible as "paused or disconnected" because it cannot distinguish the two. Play tests whether the sender can resume; if the command fails or decoded audio does not return within 10 seconds, PowerPlay returns to its waiting state. Sender-specific behavior still needs testing.
- An established RTSP session can remain open without audio during a pause. An ungraceful network loss may take time to detect via TCP keepalive.
- Changes should be built and tested on Tiger; modern host syntax checks cannot establish Tiger compatibility.

## Installation

To install the prebuilt app, download `PowerPlay-0.8.zip` from the [GitHub release](https://github.com/pk2061/PowerPlay/releases/tag/v0.8), extract it, open `PowerPlay-0.8.dmg`, and drag `PowerPlay.app` to Applications. The ZIP also contains the license and third-party notices. The release includes a source archive for building with Xcode 2.5 on a Tiger iMac.

See [RELEASE_NOTES_0.8.md](RELEASE_NOTES_0.8.md) for the changes since 0.75.

## Project layout

- App/ — app lifecycle, UI wiring, and Growl integration
- Audio/ — ALAC decoder and CoreAudio output path
- Network/ — RAOP/RTSP/RTP receiver logic
- Metadata/ — track and cover-art metadata parsing
- UI/ — Cocoa UI and cover-art view
- Resources/ — app resources and localization
- Project/ — Tiger-era Xcode metadata, the bundled `RAOPPrivateKey.pem`, third-party notices, and project setup notes

## Architectural flow

The diagram below shows the receiver's audio and metadata paths.

```mermaid
flowchart TD
    A[AirPlay source] --> B[Bonjour discovery]
    B --> C[RTSP control]
    C --> D[RTP audio stream]
    D --> E[ALAC decode]
    E --> F[CoreAudio playback]
    C --> G[Metadata parser]
    G --> H[Track + artwork metadata]
    H --> I[Growl notification]
    H --> J[Main Cocoa UI]
```

## Features

- Cocoa app targeting Tiger
- Bonjour `_raop._tcp` service publication
- Incoming RTSP connection handling, including Apple-Challenge responses
- RTSP session handling, RTP audio reception, AES decryption, Apple Lossless decoding through AudioConverter, and CoreAudio output
- Track metadata, artwork, sender volume, and experimental progress display
- Growl notifications on track changes, with artwork when available and the application icon as a fallback
- Project structure aligned with a classic Xcode Tiger workflow

## Build and validation

For a target build, extract the 0.8 source archive (or check out tag `v0.8`) on the Tiger machine. Open [PowerPlayApp.xcodeproj](PowerPlayApp.xcodeproj) in Xcode 2.5, select the `PowerPlay` target and `Release` configuration, then build. The project is configured for Mac OS X 10.4, PowerPC and i386, non-ARC Objective-C, GCC 4.0, and the Tiger system crypto library. The app's bundle version is set to 0.8. Test the resulting app with an AirPlay sender on the same network.

A lightweight host syntax check is available at [Project/build.sh](Project/build.sh):

```bash
./Project/build.sh
```

Run the command from the repository root on a Mac with the required development tools and frameworks. It checks Objective-C syntax with the host SDK; it does not produce an app or verify Tiger SDK, linking, or runtime compatibility.

The project-wide host syntax check has passed with modern SDK deprecation warnings. Both Xcode project files have previously passed `plutil -lint`. Retest changes on Tiger with a sender, particularly for timing edge cases.

Growl notifications use the legacy distributed notification protocol and do not require linking Growl.framework. Install and run a Tiger-compatible version of Growl to display them. The host-side notification payload test can be run with:

```bash
clang -fno-objc-arc -IApp -framework Cocoa Tests/GrowlNotifierTests.m App/GrowlNotifier.m -o /tmp/powerplay-growl-notifier-tests
/tmp/powerplay-growl-notifier-tests
clang -fno-objc-arc -Wno-incomplete-implementation -IApp -IAudio -INetwork -IMetadata -IUI -framework Cocoa Tests/GrowlTrackFlowTests.m App/AirPlayReceiverAppDelegate.m UI/CoverArtView.m -o /tmp/powerplay-growl-track-flow-tests
/tmp/powerplay-growl-track-flow-tests
```

Actual notification delivery, artwork, and Growl preferences still require validation on Tiger with Growl running.

## Shairport Sync Reference

[Shairport Sync](https://github.com/mikebrady/shairport-sync) is a reference for classic RAOP protocol behavior. Its [rtsp.c](https://github.com/mikebrady/shairport-sync/blob/master/rtsp.c) informed PowerPlay's Apple-Challenge response, `X-Apple-Client-Name` handling, and interpretation of `progress` RTP timestamps. PowerPlay's RTSP handler was written for this project; no Shairport Sync RTSP source function was copied verbatim.

PowerPlay's Apple-Challenge response signs the challenge together with the local address and six-byte device identifier using RSA PKCS#1 v1.5, then returns the unpadded Base64 signature. The bundled classic RAOP private key in [Project/RAOPPrivateKey.pem](Project/RAOPPrivateKey.pem) comes from Shairport Sync's [common.c](https://github.com/mikebrady/shairport-sync/blob/master/common.c). Attribution and the MIT license are recorded in [Project/THIRD_PARTY_NOTICES.md](Project/THIRD_PARTY_NOTICES.md).

## GitHub release checklist

See [RELEASE_CHECKLIST.md](RELEASE_CHECKLIST.md) for the release checklist used to validate the app before shipping prototypes or tagged builds.

## Notes

PowerPlay is a working prototype, not a complete drop-in AirPlay implementation. See [RELEASE_CHECKLIST.md](RELEASE_CHECKLIST.md) for outstanding release validation.
