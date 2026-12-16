# PowerPlay Release Checklist

Use this checklist before publishing a PowerPlay release. Build and verify the exact revision that will be tagged; previous Tiger tests do not replace testing the final build.

## Core project health

- [ ] Confirm the repository is clean and the current branch is ready for release.
- [ ] Review the current README and project overview for the latest PowerPlay branding.
- [ ] Confirm the project builds with the expected legacy syntax-check or Xcode workflow.
- [ ] Verify all project files are organized under the intended Tiger-era layout.

## App functionality

- [ ] Confirm the app launches without runtime crashes in the expected target environment.
- [ ] Check the application menu, updated icon, time label, and transport-button layout on Tiger.
- [ ] Verify Bonjour discovery logic is still in place and usable for AirPlay sources.
- [ ] Verify RTSP negotiation and session setup remain coherent.
- [ ] Verify RTP packet handling and ALAC decode boundaries are still aligned with the sender model.
- [ ] Verify CoreAudio playback still receives PCM output in a stable path.
- [ ] Verify cover-art and metadata parsing are still extracted correctly from packets.
- [ ] Verify long track, artist, and album labels scroll without wrapping on Tiger.
- [ ] Test pause, resume, track changes, and duration/progress display with a real sender; check behavior when duration is unavailable.
- [ ] Test playback controls, sender volume changes, and disconnect/reconnect behavior with a real sender.
- [ ] Verify the Growl notifier shows track metadata and cover art when available.

## Legacy compatibility

- [ ] Confirm target OS compatibility matches the intended Tiger-era constraints.
- [ ] Build the Release configuration using `PowerPlayApp.xcodeproj` and Xcode 2.5 on Tiger.
- [ ] Check the built executable's architectures with `lipo -info PowerPlay.app/Contents/MacOS/PowerPlay`; verify both PowerPC and Intel if advertising a universal build.
- [ ] Inspect linked libraries with `otool -L PowerPlay.app/Contents/MacOS/PowerPlay` and confirm they are available on the target system.
- [ ] Confirm Objective-C code remains compatible with the selected toolchain.
- [ ] Check for deprecated APIs or build warnings that block compatibility.
- [ ] Confirm non-ARC usage remains consistent with the legacy target if required.

## Packaging

- [ ] Confirm the app name is PowerPlay across the main window, plist metadata, and docs.
- [ ] Verify the built `Info.plist` reports the release version, and the About panel displays the expected version.
- [ ] Verify `PowerPlay.icns` and `RAOPPrivateKey.pem` are present in the built app's `Contents/Resources`; the app creates its menu programmatically and does not require a main nib.
- [ ] Include `LICENSE` and `Project/THIRD_PARTY_NOTICES.md` in the downloadable package alongside `PowerPlay.app`.
- [ ] Confirm any generated or local artifacts are excluded from the release bundle if appropriate.
- [ ] Create a ZIP or disk image, extract or mount it on Tiger, and launch the packaged app to confirm the package works.
- [ ] Prepare release notes describing the tested system and senders, installation, and known limitations from the README.

## Final release steps

- [ ] Run the final validation command(s).
- [ ] Review the git diff before tagging.
- [ ] Create a version tag at the verified revision and push the code and tag.
- [ ] Create a GitHub release for the tag, attach the tested package when available, and publish the release notes.
- [ ] Archive screenshots or short demo notes if needed for visibility.

## Suggested next release criteria

A release is ready when the high-risk checks above pass on Tiger and a real sender can connect, play audio, pause, resume, and disconnect without regressions.
