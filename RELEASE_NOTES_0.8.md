# PowerPlay 0.8

PowerPlay 0.8 updates the Tiger-compatible receiver UI and improves paused AirPlay source handling. The release includes the source and a prebuilt universal application for Mac OS X 10.4 Tiger.

## Changes since 0.75

- Added quiet/loud speaker indicators and a percentage readout beside the volume slider.
- Restyled the Play, Pause, Previous, and Next controls while retaining compatibility with the Tiger compiler.
- When a sender ends its RTSP session while paused, PowerPlay keeps the last track and sender information visible instead of immediately clearing the UI.
- Kept transport controls available for an uncertain paused source. Pressing Play sends an explicit DACP resume command and waits for decoded audio before confirming reconnection.
- Returns to the waiting state if the resume command fails or no decoded audio arrives within 10 seconds.
- Added playback-state and receiver-session regression tests for the changed behavior.

## Build on the Tiger iMac

1. Extract the 0.8 source archive or check out tag `v0.8`.
2. Open `PowerPlayApp.xcodeproj` with Xcode 2.5.
3. Select the `PowerPlay` target and `Release` configuration, then build.
4. Confirm the About panel reports version 0.8 and test playback with an AirPlay sender.

The project targets Mac OS X 10.4, `ppc` and `i386`, and the non-ARC GCC 4.0 toolchain. `./Project/build.sh` is a host syntax check only; it does not replace the target build.

## Prebuilt application

`PowerPlay-0.8.zip` contains the installation disk image, the license, and third-party notices. Open `PowerPlay-0.8.dmg` and drag `PowerPlay.app` to Applications. The HFS+ image uses an Apple Partition Map, mounts as `PowerPlay 0.8`, and has a Tiger-tested Finder layout with updated 0.8 artwork. The app's bundle metadata reports version 0.8 and a 10.4 minimum system version; its executable contains both `ppc` and `i386` architectures.

## Notes

- PowerPlay remains experimental. Sender behavior and compatibility need continued testing.
- The retained "paused or disconnected" state cannot identify a pause or disconnect until the Play probe is attempted.
- The prebuilt application was checked for version, minimum system version, and architectures. Test it on the target Mac before relying on it for regular use.
