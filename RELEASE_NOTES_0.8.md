# PowerPlay 0.8

PowerPlay 0.8 updates the Tiger-compatible receiver UI and improves paused AirPlay source handling. This release provides source code for building on Mac OS X 10.4 Tiger; it does not include a prebuilt application.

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

## Notes

- PowerPlay remains experimental. Sender behavior and compatibility need continued testing.
- The retained "paused or disconnected" state cannot identify a pause or disconnect until the Play probe is attempted.
- The release contains source only so the app can be built against the target machine's Tiger SDK and libraries.
