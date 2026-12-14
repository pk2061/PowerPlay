# AirPlay Tiger Receiver Resume

## Project
- Name: AirPlay Tiger Receiver
- Target platform: macOS 10.4 Tiger, PowerPC + Intel
- Goal: receive audio from an AirPlay source and play it locally with metadata, cover art, playback controls, and optional Growl notifications

## Current status
PowerPlay now advertises as a classic RAOP receiver, accepts RTSP connections, and answers Apple-Challenge OPTIONS requests. Full real-sender streaming is not yet verified; sustained RTP reception and sender-compatible ALAC decoding remain incomplete.

### Completed
- App skeleton and Cocoa UI
- playback controls: play/pause, previous, next, volume
- metadata display for title, artist, and album
- cover art display and placeholder artwork rendering
- optional Growl notification integration
- Bonjour / discovery-related receiver skeleton
- RTSP session and transport handling skeleton
- RTP packet validation and flow logic
- metadata plist parsing and artwork extraction
- ALAC frame parsing and reassembly logic
- sender-like validation for transport, metadata, and ALAC payloads
- CoreAudio queue setup and output buffer flow
- compile validation in a legacy Objective-C configuration
- Tiger-era ICNS app icon generated from `Resources/Images/PowerPlay_icon.png`

### Known caveat
The implementation is not yet proven against a live AirPlay sender stream. The validation so far is synthetic and sender-model based rather than packet capture based.

## Important files
- App/AirPlayReceiverAppDelegate.h
- App/AirPlayReceiverAppDelegate.m
- Network/RAOPReceiver.h
- Network/RAOPReceiver.m
- Audio/ALACDecoder.h
- Audio/ALACDecoder.m
- Audio/CoreAudioPlayer.h
- Audio/CoreAudioPlayer.m
- Metadata/AirPlayMetadataParser.h
- Metadata/AirPlayMetadataParser.m
- UI/CoverArtView.m
- App/GrowlNotifier.m

## Remaining high-priority work
1. Rebuild on the target machine and verify there is only one bold `PowerPlay` menu entry next to the Apple logo, with the submenu on the correct item
2. Verify app icon appearance on Tiger or a Tiger-compatible system
3. Validate with a real AirPlay sender trace
4. Confirm RTSP/RTP negotiation matches actual sender behavior
5. Verify ALAC decoding and audio timing against genuine sender payloads
6. Check remaining PowerPC / Tiger compatibility specifics on legacy hardware

## Build verification
Last successful syntax-only compile command:

clang -fno-objc-arc -fsyntax-only -I. -IApp -IAudio -INetwork -IMetadata -IUI -framework Cocoa -framework CoreAudio -framework AudioToolbox -DAIRPLAY_GROWL_AVAILABLE=0 App/AirPlayReceiverAppDelegate.m App/GrowlNotifier.m App/main.m Audio/ALACDecoder.m Audio/CoreAudioPlayer.m Metadata/AirPlayMetadataParser.m Network/RAOPReceiver.m UI/CoverArtView.m

Result: exit code 0; no syntax or parser errors. Only deprecation warnings from the modern SDK appeared.

Limitation: Xcode 2.5 and the Tiger SDK are not available in this environment. Xcode 27 is installed, but it cannot open this Xcode 2.5 project. The syntax-only compile succeeds with legacy deprecation warnings; a full target build and runtime verification must happen on the Tiger machine.

## Runtime packaging status
`Project/MainMenu.xib` is the project-referenced source; a separate `Interface/MainMenu.xib` also exists and remains unchanged. Both `PowerPlay.xcodeproj` and the Xcode 2.5-compatible `PowerPlayApp.xcodeproj` now include `Project/MainMenu.nib` in the target Resources phase instead of copying the raw XIB. The user reports that the app now launches on the target machine.

The main menu source contains About, Hide, Hide Others, Show All, and Quit actions. The app's first target-side report showed only the `PowerPlay` menu title and no dropdown. The executable on the iMac was at `9069eaf` and contained the menu labels, but that did not prove the launch callback ran. Inspection found that `AirPlayReceiverAppDelegate` was declared in `Project/MainMenu.xib` but was not connected to `NSApplication`; therefore `applicationDidFinishLaunching` could not install the programmatic menu. The delegate outlet is now connected, and both nib files (`keyedobjects.nib` and `keyedobjects-101300.nib`) were regenerated with Xcode 27's `ibtool`; the compiled archive contains the delegate connection and menu labels.

A later Tiger-side symptom showed two `PowerPlay` entries in the menu bar: one bold item adjacent to the Apple logo and a second normal-weight item with the submenu. The root cause was a second runtime-created menu in `AirPlayReceiverAppDelegate` alongside the XIB menu. That extra menu creation was removed in commit `77618ad` (`Remove duplicate PowerPlay app menu`). The app should now leave the single bold `PowerPlay` application menu in place, with the submenu appearing on that same item.

Commit `77618ad` (`Remove duplicate PowerPlay app menu`) is pushed to `origin/main`. The Tiger machine still needs to rebuild from this commit and confirm that the main menu shows only one `PowerPlay` item with the submenu on the correct entry. The modern-compiled nib's Tiger runtime compatibility remains unverified. The project files pass `plutil -lint`. Xcode 27's `xcodebuild` rejects the Xcode 2.5 project format, so this environment cannot perform a full target build.

## App icon status
`Resources/Images/PowerPlay.icns` was replaced with a classic RGB/mask ICNS containing 16, 32, 48, and 128 pixel variants and no embedded PNG chunks. The container and decoding were validated with `iconutil`, but actual display on Tiger remains unverified. The source image is `Resources/Images/PowerPlay_icon.png`.

The icon and its source were committed and pushed to `origin/main` as `f864dcc` (`Add Tiger-compatible PowerPlay app icon`).

## Resume summary
Latest pushed commit: `9551ee7` (`Answer RAOP Apple-Challenge requests`). Earlier menu and nib fixes are recorded in the history below. The next task is to pull this commit onto the Tiger iMac, build with Xcode 2.5, and try the iPhone again. Confirm the iPhone receives an `Apple-Response` and proceeds beyond `OPTIONS` to `ANNOUNCE`, `SETUP`, and `RECORD`. Full audio playback remains a later milestone.

## Previous menu/nib checkpoint
- The Tiger-side startup error was `Unable to load nib file: MainMenu, exiting`.
- Root cause: the bundle still had a `MainMenu` nib requested via `NSMainNibFile` in [Project/Info.plist](Project/Info.plist), even though the nib had been removed and the app is intended to create the menu programmatically in [App/AirPlayReceiverAppDelegate.m](App/AirPlayReceiverAppDelegate.m).
- Fix: removed the `NSMainNibFile` entry from [Project/Info.plist](Project/Info.plist) and removed the stale compiled nib resource from the Xcode project files so the app no longer loads an old menu definition.
- Current state: the app should boot without trying to load `MainMenu`, and only the runtime-created app menu should remain.
- Remaining verification: rebuild on the target Tiger iMac and confirm there is exactly one `PowerPlay` menu item next to the Apple logo, with the submenu attached to that same item.
- Verification on this host: the XIB XML parses cleanly and the Objective-C code compiles with exit code 0, with only legacy deprecation warnings.
- New runtime symptom: the Tiger app still logs `Could not connect the action buttonPressed: to target of class NSApplication` even though the repo source no longer contains `buttonPressed:` or a nib resource.
- Working hypothesis: this comes from a stale built app bundle or an older build still being launched on the target machine, not the current source tree.
- Immediate next action: on the Tiger machine, delete the old `.app` bundle and build directory, rebuild from scratch, and search the fresh app bundle for `*.nib` and `buttonPressed` before launching.

## Latest receiver checkpoint
- The target iMac confirmed Bonjour publication of `000393656C4E@PowerPlay` and accepted an iPhone RTSP TCP connection. Before the challenge fix, the iPhone sent repeated `OPTIONS` requests containing `apple-challenge` and never advanced.
- The handler now signs the decoded challenge plus the accepted socket's local IPv4 address and six-byte advertised device ID using raw RSA PKCS#1 v1.5, then returns an unpadded Base64 `Apple-Response`.
- The shared RAOP key is bundled as `Project/RAOPPrivateKey.pem`; attribution and the MIT license are in `Project/THIRD_PARTY_NOTICES.md`. The signing flow was implemented for PowerPlay using Shairport Sync's reference; no RTSP handler code was copied verbatim.
- Crypto uses direct calls to the Tiger system `/usr/lib/libcrypto.dylib`, linked in both Xcode projects. Runtime `dlopen` of Homebrew OpenSSL aborted inside the Cocoa test app and was removed.
- Local verification: project-wide Objective-C syntax check passed with only legacy deprecation warnings; both Xcode project files passed `plutil -lint`; a local OPTIONS challenge returned a 256-byte signature that OpenSSL independently verified against the expected payload.
- Environment limitation: the Tiger/Xcode 2.5 SDK and system `libcrypto` are not available here, so target linking has not been verified.
- Next action: build commit `9551ee7` on the Tiger iMac, retry from the iPhone, and confirm the iPhone gets past `OPTIONS` and reaches `ANNOUNCE`, `SETUP`, and `RECORD`. If it does, capture the next log; audio transport/decoding still needs separate work.

## Latest build-error checkpoint
- Latest pushed commit is `3f48322` (`Fix AirPlay RTSP parameter response handling`), pushed to `origin/main`.
- The Tiger Release build reported undefined OpenSSL symbols from `RAOPReceiver.o`: `_BIO_free`, `_BIO_new_file`, `_PEM_read_bio_RSAPrivateKey`, `_RSA_free`, `_RSA_private_encrypt`, and `_RSA_size`.
- The logged `gcc-4.0` link command includes Cocoa, CoreAudio, AudioToolbox, CoreServices, and AudioUnit, but no `libcrypto`/`-lcrypto`. The `-prebind` warning is unrelated.
- In this workspace, `PowerPlayApp.xcodeproj/project.pbxproj` has an absolute `/usr/lib/libcrypto.dylib` reference in the target's Frameworks phase, but neither target Debug nor Release settings currently defines `OTHER_LDFLAGS`.
- The reported build path is `/Users/jan/Documents/Programieren/powerplay/PowerPlay`, which may be a separate checkout from this workspace (`/Users/jan/airplay_tiger_receiver`). Current workspace was clean before this checkpoint was added.
- Proposed pending fix: add `OTHER_LDFLAGS = "-lcrypto";` to both Debug and Release build settings in `PowerPlayApp.xcodeproj/project.pbxproj`, then validate project syntax and rebuild on Tiger to confirm the final link command contains crypto. This fix has not yet been applied or tested.
- The previous host syntax-only Objective-C compile passed; it does not verify Tiger linking.

## Current Handoff - 2026-11-08
- Latest pushed commit: `9bcc824` (`Fix GCC synchronized accessor warnings`). The worktree has an existing, uncommitted `RESUME.md` edit; no application source changes are pending.
- The classic RAOP path has been exercised on Tiger through Bonjour discovery, Apple-Challenge, ANNOUNCE key decryption, SETUP, RECORD, NTP timing exchange, RTP AES decryption, ALAC-to-PCM conversion, and audible playback. A long run decoded more than 8,000 packets and ended normally after the user sent TEARDOWN.
- Metadata support, dB-to-linear volume mapping, and the elapsed-track progress bar are implemented. Their recent syntax checks pass on the development Mac, but the latest progress UI has not yet been confirmed on Tiger.
- After the progress UI update, one Tiger run showed app launch and Bonjour publication but no accepted RTSP connection. A later Tiger build reported `-fobjc-exceptions` warnings and non-void accessor fallthrough warnings for synchronized getters. Commit `9bcc824` moves getter returns outside synchronized blocks and enables Objective-C exceptions in Debug/Release for both projects.
- Next: update the exact Tiger checkout at `/Users/jan/Documents/Programieren/powerplay/powerplay` to `9bcc824` or later, rebuild with Xcode 2.5, and confirm the synchronized-getter warnings are gone. Then launch the rebuilt app and test an iPhone connection; if it still does not connect, capture the complete log from `applicationDidFinishLaunching` through Bonjour publication and the attempted selection, especially any `accepted RTSP connection`, RTSP parser rejection, or socket error lines.
- Host validation: `./Project/build.sh` passes with unrelated legacy API deprecation warnings. Both Xcode project files previously passed `plutil -lint`; a full Tiger build remains the authoritative compiler/runtime check.

## Current Handoff - 2026-11-08 (latest)
- Latest pushed commit: `f58bc46` (`Fix RAOP pause and track timing`), on `main` and matching `origin/main`.
- The user confirmed that iPhone connection and playback work again. Recent fixes also clear the UI on disconnect, show AirPlay sender status, widen the time label, and refresh progress once per second.
- This checkpoint adds DMAP `astm` duration parsing (milliseconds to seconds), carries elapsed time across RTP timestamp resets after resume, and freezes the elapsed clock after 1.5 seconds without audio RTP even if the sender omits RTSP `PAUSE`. RTP resumption re-anchors the clock. Progress messages during RTP silence may update duration but do not advance elapsed time.
- Added diagnostics for sender `PAUSE`/`RECORD`, valid progress, malformed or invalid progress tuples, DMAP duration, and RTP resumption after silence.
- Host validation: `./Project/build.sh`, workspace diagnostics, and `git diff --check` pass. The build reports only existing legacy API deprecation warnings. Xcode 2.5/Tiger runtime validation is not available on this development Mac.
- Next: update the Tiger iMac checkout to `f58bc46`, rebuild, and test a track through pause and resume. Confirm elapsed time freezes during pause and resumes at the prior position, the total duration is nonzero, and the progress bar advances.
- If total duration remains `0:00`, capture the log lines for `track duration from metadata`, `progress`, and any `ignored ... progress` messages. If pause timing is still wrong, include `sender paused playback`, `sender resumed playback`, and `audio RTP resumed after silence`; the 1.5-second inactivity cutoff can also freeze the display during a prolonged network stall.
- Worktree status at handoff: only `RESUME.md` is modified locally; application changes are committed and pushed.

## Current Handoff - 2026-11-09 (latest)
- Latest pushed commit: `d42f2e1` (`Implement Growl track notifications`), on `main` and matching `origin/main`. Earlier handoffs above are historical and may contain outdated status claims.
- The user reports that iPhone playback works and that pause/resume timing is much better. The elapsed time and duration logic remains experimental, particularly around missing sender timing data or prolonged RTP silence.
- Long track, artist, and album labels scroll successfully on Tiger, as confirmed by the user. Commit `f7e356d` fixed the scrolling labels' Tiger build by replacing `CGFloat` with `float`.
- Commit `645ee36` keeps the main window available after it is closed and adds restoration through the Dock icon and the `Show PowerPlay Window` application menu item. Playback should continue while the window is closed; target-side verification of both reopen paths has not been reported.
- Commit `d42f2e1` adds Growl track notifications containing title, artist, and album. Artwork is scaled to 64 by 64 pixels when available; invalid or missing artwork falls back to the app icon. The user reports that Growl notifications work as expected.
- Growl integration uses the legacy distributed notification protocol; Growl must be running, but no Growl framework or build flag is required. Track metadata is briefly coalesced before notification because artwork may arrive separately. Old artwork and missing-artist metadata are cleared on track changes.
- Host validation for Growl: the notifier payload test and app-level track-flow test both passed. Their commands are documented in `README.md`. The project syntax check and `git diff --check` also passed; modern SDK deprecation warnings are expected.
- The README and release checklist were updated in commit `452a0ff` to reflect real iPhone playback and current limitations. The latest confirmation that Growl works has not yet been added to the README.
- No further task is currently assigned. When resuming, ask what the user wants to work on next; if relevant, confirm the window reopen behavior and investigate any remaining timing edge cases on Tiger.
- Worktree status at handoff: only `RESUME.md` is modified locally; application, test, and documentation changes are committed and pushed.

## Current Handoff - 2026-11-12 (latest)
- Latest pushed commit: `8d45d7e` (`Read device name from RAOP SDP`), on `main` and matching `origin/main`.
- The user confirmed the connected AirPlay device name is now displayed correctly. The iPhone's SDP `i=` session-information field supplies its name when `X-Apple-Client-Name` is absent; the explicit RTSP header remains preferred.
- The user reports playback recovered after rebooting the iPhone. Treat the playback stoppage as unresolved/root cause unknown; the reboot restored playback, but no code-level fix was verified. If it recurs, capture logs spanning `SETUP`, `RECORD`, RTP receive/decode counters, silence notices, and any RTSP disconnect/TEARDOWN.
- README now records that the SDP name fallback was tested and that playback recovered after a phone reboot, while retaining the timing caveat.
- Current source verification for the name change: `./Project/build.sh`, diagnostics, and `git diff --check` passed. Tiger runtime behavior was confirmed for the name display by the user.
- No new implementation task is pending. Worktree at handoff: only `RESUME.md` is locally modified; source changes are committed and pushed.

## Current Handoff - 2026-11-12 (latest)
- Latest pushed commit: `9d6982f` (`Preserve artwork received before track metadata`), on `main` and matching `origin/main`.
- The user confirmed cover art is now displayed on the first track. The cause was that artwork can arrive before title metadata; title initialization previously cleared the already-received image. The receiver now preserves pre-title artwork for the first track and still clears stale artwork when changing from an existing track.
- The user also confirmed the SDP device-name fix works. Playback recovered after rebooting the iPhone, but its underlying stoppage was not diagnosed; see the preceding checkpoint for logs to capture if it recurs.
- Host validation for the artwork fix: `./Project/build.sh`, diagnostics, and `git diff --check` passed. Tiger runtime behavior was confirmed by the user.
- Worktree at handoff: `README.md` and `RESUME.md` have local documentation edits; the artwork fix is committed and pushed.

## Current Handoff - 2026-11-12 (keyboard shortcuts)
- Latest pushed commit: `b9c182a` (`Add transport keyboard shortcuts`), on `main` and matching `origin/main`. Earlier handoffs are historical and may describe outdated work or status.
- The iPhone's DACP service is discovered using `DACP-ID` and `Active-Remote`. Commit `679617e` connects using the resolved socket address, preserving IPv6 link-local scope, and prefers IPv4 when available. The user confirmed that previous and next track controls work on Tiger.
- Playback display uses RTSP state and recently decoded audio packets. Commit `dcde68e` prevents the clock from starting before audio, refreshes the button periodically, and sends DACP `playpause`. The user then reported that local pause stopped audio but the elapsed clock and pause icon did not change.
- Commit `ec5f73c` handles successful DACP toggle responses explicitly: it freezes the elapsed clock and shows Play after an acknowledged local pause even if audio packets continue. It leaves state unchanged on a failed response, disables the play/pause button while a toggle is pending, and handles fragmented HTTP status lines. Tiger/iPhone testing of this fix has not yet been reported. Sender-side playback changes still depend on RTSP and audio activity, and a locally paused state may not follow an iPhone-side resume if the sender emits no distinguishable resume signal.
- Commit `b9c182a` assigns unmodified Left Arrow, Space, and Right Arrow to previous, play/pause, and next via the transport buttons. The shortcuts honor disabled controls. Tiger runtime confirmation has not yet been reported.
- Host verification: `Tests/PlaybackStateTests.m` passed, including a local fake DACP server, success and failure responses, continued packets during local pause, resume, real window key-equivalent dispatch, disconnected controls, and pending-button behavior. Compile/link on this Mac used Homebrew OpenSSL at `/opt/homebrew/opt/openssl@3/lib`; the test's CoreAudio output initialization failed in the host environment, so actual playback was not tested there. The project-wide host syntax check passed with the existing modern-SDK Bonjour delegate warning and legacy API deprecation warnings. The pre-existing `Tests/GrowlTrackFlowTests.m` mock lacks `canControlSender` and its test fails with an unrecognized selector; it was not changed.
- Next: update the Tiger checkout to `b9c182a`, rebuild with Xcode 2.5, and test the three shortcuts, pause/resume from PowerPlay, the button icon and elapsed clock, and pause/resume from the iPhone. If state is wrong, capture DACP command response logs along with `RECORD`, `PAUSE`, `FLUSH`, and audio RTP activity; do not assume ongoing RTP means music is playing.
- Worktree at handoff: `README.md` and `RESUME.md` contain pre-existing uncommitted documentation edits; source and test changes are committed and pushed. This handoff is an additional uncommitted edit to `RESUME.md`.

## Current Handoff - 2026-11-15 (latest)
- Latest pushed commit: `adf79e3` (`Restart current track when pressing previous`), on `main` and matching `origin/main`. Earlier handoffs are historical.
- The user reported that Left/Right Arrow sometimes skipped two tracks while mouse clicks skipped one. Commit `b628ab3` suppresses autorepeated arrow-key events for the previous/next buttons while preserving separate presses and mouse clicks. Host tests reproduce duplicate commands with repeat events and pass after the change; the user's actual Tiger symptom has not yet been confirmed fixed, and auto-repeat remains a hypothesis.
- The user reported memory growing from roughly 50 MB to 500 MB over several tracks. Commit `b628ab3` drains autorelease pools per audio/control/timing iteration and per RTSP request, instead of retaining temporary packet, PCM, metadata, and artwork objects for an entire thread or connection. The last RTSP request diagnostic remains retained across requests. `Tests/ReceiverMemoryTests.m` passed on the host using live UDP and RTSP sockets, including artwork retention after cleanup. Long-running Tiger playback and memory usage have not yet been verified. The CoreAudio output queue is still unbounded if input outpaces output or output stops; investigate it if memory continues to grow.
- Commit `adf79e3` makes previous select the previous item at an elapsed position of five seconds or less and request a restart above five seconds, for both mouse and keyboard. Restart sends `GET /ctrl-int/1/setproperty?dacp.playingtime=0` with `Active-Remote`; the clock resets only after a successful response for the same track and session. A track generation prevents a delayed seek response from resetting a newer track. Real iPhone support for this seek request remains unverified.
- Host verification: `Tests/PlaybackStateTests.m` passed threshold, shortcut, fake-DACP request, successful/failed response, and stale-response cases. `Tests/ReceiverMemoryTests.m`, project-wide host syntax check, editor diagnostics, and `git diff --check` passed. The host SDK reports the existing Bonjour delegate warning; CoreAudio output initialization failed in the host test environment, so actual playback was not exercised. Xcode 2.5/Tiger is unavailable here.
- Next: update the Tiger checkout to `adf79e3`, rebuild with Xcode 2.5, and test previous before/at/after five seconds using mouse and keyboard, including elapsed-time reset. Inspect the DACP `setproperty?dacp.playingtime=0` response if restart fails. Also test whether a single arrow press skips exactly once and monitor memory during extended playback across tracks.
- Worktree at handoff: `README.md` and `RESUME.md` contain existing uncommitted documentation edits; source and tests are committed and pushed. This checkpoint is an additional uncommitted edit to `RESUME.md`.

## Current Handoff - 2026-11-16 (latest)
- Latest pushed commit: `d953a72` (`Use sender previous command for track restart`), on `main` and matching `origin/main`. Earlier handoffs are historical and may describe superseded implementations.
- After rebuilding on Tiger with `2e0d752`, the user reports that startup audio stutter appears resolved and the Next keyboard shortcut skips exactly one track. The Previous keyboard shortcut also skips one track back when elapsed time is under five seconds.
- Commit `de85ea6` handles Left/Right Arrow at the window level, allowing one action per key-down/key-up cycle even for duplicate non-repeat key-down events. It also adds a 250 ms PCM startup/underrun prebuffer. Commit `2e0d752` replaces an unsupported `NSUInteger` in the audio player with `UInt32`, fixing the reported Tiger GCC 4.0 build error.
- The previous restart implementation tried `setproperty?dacp.playingtime=0`; both GET and POST variants failed to restart the user's iPhone. The Tiger log for POST shows `HTTP/1.1 400 Bad Request`. Do not assume a 2xx response alone means the sender actually sought, or that the Apple TV DACP implementation applies to the iPhone's Active-Remote interface.
- The user manually sent `GET /ctrl-int/1/previtem` to the current iPhone DACP service with its `Active-Remote` token after the track had played for more than five seconds. The iPhone returned `HTTP/1.1 200 OK` and the user reported that the track seemed to restart. Do not retain or publish the token; the IP, port, and token can change per connection.
- Commit `d953a72` now sends `previtem` for every Previous action, removes the unsupported seek implementation, and waits for sender progress rather than resetting the elapsed clock based on an HTTP acknowledgement. The iPhone controls the restart/previous cutoff, so PowerPlay no longer guarantees exactly five seconds. The latest commit has not yet been tested on Tiger; confirm the actual cutoff, mouse and keyboard behavior, and whether elapsed time resets correctly on restart.
- Host verification: `Tests/PlaybackStateTests.m` passed previous-command dispatch, keyboard behavior, and fake-DACP success/failure tests. The host SDK still reports the existing Bonjour delegate warning, and CoreAudio output initialization fails in the host test environment, so actual playback was not exercised there. `Tests/CoreAudioPlayerTests.m` previously passed deterministic prebuffer/underrun tests. Xcode 2.5/Tiger is unavailable here.
- Memory growth reported earlier was addressed by per-iteration autorelease pools in `b628ab3`, but no extended Tiger memory test has been reported. The CoreAudio output queue remains unbounded if input outpaces output or output stops.
- Next: update the Tiger checkout to `d953a72`, rebuild, and test Previous early and late in a track, especially the elapsed display and near-five-second behavior. If anything fails, capture the DACP `previtem` response and subsequent RTSP `progress`, metadata, and `FLUSH` lines without sharing the `Active-Remote` token. Monitor memory over extended playback when practical.
- Worktree at handoff: `README.md` and `RESUME.md` have existing uncommitted documentation edits; source and tests are committed and pushed. This checkpoint is an additional uncommitted edit to `RESUME.md`.

## Current Handoff - 2026-11-19 (latest)
- Latest pushed commit remains `d953a72` (`Use sender previous command for track restart`), on `main` and matching `origin/main`.
- The user confirms Previous now works as expected on Tiger. Drop the app-side five-second decision: PowerPlay always sends DACP `previtem`, and the iPhone's own behavior restarts the current item when appropriate or selects the preceding item. The unsupported `dacp.playingtime` setproperty path has been removed. Keep sender progress authoritative for the elapsed display.
- The audio startup stutter appears resolved and Next keyboard skips one item. Arrow handling and 250 ms PCM prebuffer are in `de85ea6`; Tiger build compatibility type fix is in `2e0d752`.
- Updated `Tests/PlaybackStateTests.m` to check the same `previtem` command both early and late in a track, without encoding an app-side five-second threshold. Host tests and Tiger playback were confirmed previously; rerun the focused test after this test-only update.
- Current local changes: `README.md` and `RESUME.md` have pre-existing documentation edits; the test clarification is also uncommitted. Source implementation remains committed and pushed.

## Current Handoff - 2026-11-19 (track seeking)
- Latest pushed source remains `d953a72`; this progress-bar seek feature is local and uncommitted.
- The progress bar is now a clickable seek target when the sender is connected, track duration is known, and no seek is pending. A click maps the bar fraction to an exact millisecond target; the control disables while the operation runs.
- The previous unauthenticated `setproperty` request got HTTP 400 on the iPhone. The new seek path follows DAAP client behavior: GET `/login?pairing-guid=0x<DACP-ID>&hasFP=1`, parse nested DMAP `mlog/mlid` to obtain a session ID, then POST `setproperty?dacp.playingtime=<milliseconds>&session-id=<id>` with DAAP headers and `Active-Remote`.
- Session IDs are cached only for the current sender identity and cleared when it changes/disconnects. Seek requests are generation-tracked so stale completions do not overwrite a newer track or seek. Successful seek updates elapsed time and reanchors progress with no stale offset; failed login/seek leaves position unchanged. Remove gzip negotiation so the compact DMAP session parser receives an uncompressed body.
- Host regression in `Tests/PlaybackStateTests.m` passed: clicking 37.5% of a 100-second track logs in, sends 37,500 ms with session ID 4660, updates elapsed time, and disables/re-enables the bar while pending/completed. Existing playback and fake-DACP tests passed. `Tests/CoreAudioPlayerTests.m` and `Tests/ReceiverMemoryTests.m` passed; project-wide syntax check passed with the existing Bonjour delegate warning. The editor's header diagnostics are a known Objective-C language-service false positive.
- Tiger/Xcode 2.5 and iPhone runtime validation remain outstanding; the fake server confirms the request, not that the iPhone accepts seek. Rebuild on Tiger, click a few positions while playing and paused, and inspect Console for `DACP login failed or returned no session ID` or `DACP seek response: HTTP ...`. Never share `Active-Remote` or session tokens. Also verify the displayed position tracks the next sender progress update.
- Worktree includes the feature changes and pre-existing README/RESUME edits; nothing from this feature has been committed or pushed yet.

## Current Handoff - 2026-11-19 (seek capability finding)
- The iPhone's attached Tiger log confirms `GET /login?pairing-guid=0x<DACP-ID>&hasFP=1` returns HTTP 404. The seek endpoint is therefore unavailable on that sender, even though its `previtem` route works. The previous optimistic bar update was the source of the visible jump-and-reset.
- Current local changes mark seeking unsupported after login 404 or seek-method errors, disable the progress bar for that sender, and do not move the bar before a successful response. Other senders that provide a DAAP session still use the authenticated `setproperty` flow.
- `Tests/PlaybackStateTests.m` passed with a fake sender covering login/session parsing, an exact 37,500 ms seek, pending UI state, and login-404 disablement. The iPhone's login 404 path is confirmed by user log; successful seeking on a real sender still requires a DACP endpoint that supports the login/session and property setter.

## Current Handoff - 2026-11-19 (unencrypted RAOP sender)
- The user tested Synology Audio Station 5.2. It establishes RTSP, sends ALAC SDP with `fmtp` but no `rsaaeskey` or `aesiv`, then streams audio. The old receiver incorrectly attempted AES decryption without a key/IV and rejected every RTP payload. The sender log reported `ANNOUNCE Base64 fields invalid`, followed by `could not decrypt first RTP payload`.
- Current local change distinguishes no SDP encryption attributes (valid clear RTP payload) from malformed/incomplete encryption attributes (fail closed), and passes clear payload bytes to the ALAC decoder without AES. It logs `ANNOUNCE audio payload is unencrypted` and uses a generic `processed` packet diagnostic. `Tests/PlaybackStateTests.m` verifies plaintext pass-through and rejects encrypted mode without keys.
- Validation on the development Mac: focused playback/seek test, receiver-memory test, and project-wide syntax check pass; only the existing modern-SDK Bonjour delegate warning remains. Tiger runtime validation with Synology has not yet been reported.
- Next: rebuild on Tiger and retry Synology. Confirm the log says `ANNOUNCE audio payload is unencrypted`, ALAC packets decode, and audio is audible. If it still fails, capture the first processed/decoded packet diagnostics and any ALAC conversion errors. Do not share any `Active-Remote` tokens.
- The latest source implementation remains local/uncommitted; README and RESUME contain accumulated local documentation changes. The current branch was `main` at `53c008c` before these Synology changes.

## Current Handoff - 2026-11-19 (Tiger seek result)
- Latest pushed commit: `53c008c` (`Disable seeking for unsupported DACP senders`), on `main` and matching `origin/main`.
- The user reports the latest Tiger build works and its progress bar appears to stay synchronized. The attached log confirms this iPhone returns HTTP 404 to the DAAP login used for authenticated seeking. PowerPlay now leaves the displayed position unchanged on click and disables seeking for senders that reject login/seek, avoiding the earlier optimistic jump and reset. Actual seek remains unavailable on this iPhone unless it exposes a supported DACP seek endpoint.
- Host validation: playback/seek fake-server tests, audio prebuffer tests, receiver memory tests, and project-wide syntax checking pass. The syntax check retains the known Bonjour delegate warning; Xcode 2.5/Tiger is unavailable in this development environment.
- Next: keep click-to-seek disabled for this iPhone. If testing another sender, verify its DAAP login and `setproperty` response, then confirm subsequent RTSP progress agrees with the requested position. Do not share `Active-Remote` or session IDs.
- Worktree includes the local README and RESUME edits; source/test changes through `53c008c` are pushed.

## Current Handoff - 2026-11-23 (latest)
- Latest pushed commit: `bd402d7` (`Modify Credits`), on `main` and matching `origin/main`.
- Since the previous checkpoint, `f9ef637` was pushed to keep active RTP sessions open after the 30-second RTSP receive timeout; the user confirmed iPhone and Synology playback both work after that change.
- `3226bce` adds `OTHER_LDFLAGS = "-lcrypto"` to both Debug and Release settings in the Tiger `PowerPlayApp.xcodeproj`, addressing the prior Release link errors. The modern `PowerPlay.xcodeproj` has its existing `/usr/lib/libcrypto.dylib` Frameworks-phase reference.
- `Credits.rtf` is at `Resources/Credits.rtf` and is included in the `PowerPlayApp` Resources build phase. The About item calls AppKit's standard About panel; its name, version and copyright come from `Project/Info.plist`, while the longer credits are read from the bundled RTF. Note: current RTF copy contains spelling errors (“reciever”, “PoerPC”, “Licencse”) if the user wants it polished later.
- Both Xcode project files and `Project/Info.plist` passed `plutil -lint` in the previous session. No target-side Xcode 2.5 build result after adding Credits/libcrypto has been reported yet; next verify the PowerPlayApp Release build on Tiger and confirm About credits render in the built app.
- Worktree at handoff: `README.md` and `RESUME.md` remain locally modified documentation files. Source/project commits are pushed; branch is `main` and synchronized with `origin/main` at `bd402d7`.

## Current Handoff - 2026-11-19 (Synology RTSP timeout)
- The user reports Synology Audio Station playback now decodes correctly after `0e074e0` added clear RTP payload support, but playback disconnects after about 28 seconds.
- The supplied log shows the final Synology RTSP request at CSeq 8, followed 30 seconds later by `RTSP request read timed out (35)` and teardown, despite active RTP audio packets and increasing decode counters. Root cause: accepted RTSP sockets had a 30-second receive timeout and every timeout ended the session.
- Current local fix returns a distinct read-timeout result. The RTSP loop continues waiting when setup/playback is active and decoded audio arrived within the last 1.5 seconds; an idle timed-out session still closes, and a peer close still tears down normally.
- `Tests/ReceiverMemoryTests.m` now uses a short socket timeout to verify an active RTP session survives multiple RTSP read timeouts and answers a subsequent request. Receiver-memory tests, playback/seek tests, full host syntax check, diagnostics, and `git diff --check` pass. The host compiler still emits the known Bonjour delegate warning.
- Next: rebuild the current local source on Tiger and retry a Synology track for longer than 30 seconds. Confirm RTP continues and the RTSP connection no longer times out during active playback. Also check that an idle/disconnected sender eventually releases the session. No Tiger runtime verification has been reported for this fix yet.
- Worktree now has local edits to `Network/RAOPReceiver.m`, `Tests/ReceiverMemoryTests.m`, `README.md`, and `RESUME.md`; none of the timeout fix is committed yet.

## Current Handoff - 2026-11-19 (latest)
- Latest pushed commit: `f9ef637` (`Keep active RTP sessions through RTSP timeouts`), on `main` and matching `origin/main`.
- The user confirms the timeout patch works and playback from both Synology Audio Station and iPhone works as expected on Tiger. This verifies the active-RTP RTSP timeout handling and unencrypted RAOP payload path together on the target machine.
- Earlier in the session, Synology's SDP was confirmed to omit `rsaaeskey` and `aesiv`; the receiver now passes those RTP payloads to ALAC without AES. Synology previously stopped after the receiver's 30-second RTSP read timeout; active decoded RTP now keeps the session open. A genuinely idle timed-out session still closes.
- Host tests: playback/seek regressions, unencrypted payload checks, audio prebuffer tests, and receiver memory/timeout socket tests passed. Project-wide syntax check passes with the existing modern-SDK Bonjour delegate warning. Tiger build/runtime is confirmed by the user for both senders.
- Seeking remains unavailable on this iPhone: its DACP login route returned HTTP 404, so the progress bar stays synchronized and disables clicking rather than optimistically jumping. Other senders may seek if they support authenticated DAAP `setproperty`.
- Current pushed source is clean; only the accumulated local `README.md` and `RESUME.md` edits remain uncommitted.

## Current Handoff - 2026-11-23 (Settings verified)
- Latest pushed commit: `ea9d70e` (`Fix Tiger settings delegate compatibility`), on `main` and matching `origin/main`.
- The Settings window provides a persistent Bonjour advertised name, Growl notifications toggle, console logging toggle, and Reset to Defaults. The Settings menu item uses Command-comma. The receiver republishes its Bonjour service when the advertised name changes.
- The initial Tiger build failed because that SDK does not declare `NSTextFieldDelegate`. The app delegate no longer formally conforms to that protocol; the text-field callback remains assigned using the legacy id-based delegate API. The fix is pushed in `ea9d70e`.
- Host playback/settings regression tests pass, including defaults, persistence, reset, advertised-name update, and the menu shortcut. Project files and `Project/Info.plist` passed `plutil -lint`. The host compiler still reports the existing `NSNetServiceBrowser` delegate warning.
- The user confirms the app builds on Tiger and the Settings window and options work as intended. No follow-up work is pending.
- Worktree was clean after the latest push. Ask what the user wants to tackle next when resuming.

## Current Handoff - 2026-12-03 (application menu fix)
- Latest pushed commit: `49fcdd5` (`Fix PowerPlay application menu visibility`), on `main` and matching `origin/main`.
- The rebuilt Tiger app had a menu problem: the system application-menu item was empty while a second normal-weight `PowerPlay` item contained the submenu. The active `PowerPlayApp.xcodeproj` was using the source XIB, `NSMainNibFile`, and project resource references inconsistently with the programmatic menu approach.
- The menu is now programmatic on launch. It attaches the complete submenu to the existing first/main application-menu item, or creates that item if no nib supplied a main menu. The user later confirmed this alone did not prevent the duplicate menu on Tiger.
- `Project/Info.plist` no longer names `MainMenu` as `NSMainNibFile`, and the obsolete `Project/MainMenu.xib` resource was removed from `PowerPlayApp.xcodeproj`. The separate `Project/MainMenu.xib` source file remains in the repository but is no longer an active target resource.
- Host validation passed: `./Project/build.sh`, `plutil -lint` for both Xcode projects and `Project/Info.plist`, and `git diff --check`.
- Tiger/Xcode 2.5 runtime verification is still pending. Rebuild `PowerPlayApp.xcodeproj` after a clean checkout, then confirm there is exactly one bold `PowerPlay` item next to the Apple menu and that About, Settings, Show Window, Hide, Hide Others, Show All, and Quit appear in its submenu.
- Follow-up: `PowerPlayApp.xcodeproj/project.pbxproj` declared `objectVersion = 42` despite its Xcode 2.5 compatibility setting. It now uses `objectVersion = 39`, matching the other Xcode 2.5 project in the repository. `plutil -lint` passes; this host has no active full Xcode installation, so opening the project with Xcode 2.5 remains to be confirmed on the Tiger machine.

## Current Handoff - 2026-12-03 (Tiger menu registration)
- The user rebuilt on Tiger and reported that the bold application menu is still empty and a second normal-weight `PowerPlay` menu holds the items.
- The menu installer now registers its submenu with AppKit using the guarded, undocumented `setAppleMenu:` selector needed on older macOS releases. This registration is separate from attaching the submenu to the first main-menu item. It logs if the selector is unavailable.
- Host syntax validation and playback/menu regression tests passed. The test verifies registration and reuse of the first menu item; it does not simulate Tiger's native menu bar.
- Tiger runtime verification remains necessary: rebuild the updated source and verify the single bold menu, all actions and shortcuts.

## Current Handoff - 2026-12-03 (menu launch timing)
- After rebuilding `5c4bd4c`, the user reported an empty, unlabeled menu next to the Apple icon, followed by the `PowerPlay` menu.
- Menu installation now runs in `applicationWillFinishLaunching:` instead of `applicationDidFinishLaunching:`, before AppKit completes launch. The guarded Tiger application-menu registration remains in place.
- The host syntax check and playback/menu tests pass. The launch lifecycle regression fails against the old installer and passes with the change, but does not reproduce Tiger's native menu bar.
- After updating and rebuilding the Tiger checkout, verify that the empty item is gone and the `PowerPlay` menu and its actions still work.

## Current Handoff - 2026-12-03 (GUI layout)
- The user confirmed that the application menu now displays correctly on Tiger after `550c128`. Individual menu actions were not separately reported as tested.
- GUI changes were pushed in `6bb046e` (`Improve playback control layout`). The total/remaining time text is left-aligned beside the progress bar, the transport buttons are shifted left and slightly enlarged, and their glyphs are centered.
- The circular button drawing is scaled by 8% to enlarge the native bezel on Tiger; the original button actions, keyboard shortcuts, and time-display toggle remain in place.
- Host syntax and playback/layout regression tests passed, and the updated layout was visually inspected on the development Mac. Tiger appearance and behavior after `6bb046e` are not yet verified.
- Next: update and rebuild `PowerPlayApp.xcodeproj` on Tiger, then check time-label spacing, button size and glyph alignment, and the transport controls. Earlier handoffs are historical and may contain outdated status.

## Current Handoff - 2026-12-03 (PowerPlay 0.75 DMG)
- Latest pushed commit is `92d4498` (`Prepare PowerPlay 0.75 release`), on `main`, synchronized with `origin/main`. The user confirmed the app builds and displays version 0.75 on Tiger.
- The new app icon is included in the release build. The supplied `PowerPlay.app` contains both i386 and PowerPC executables and declares Mac OS X 10.4 as its minimum.
- The updated DMG is at `/Volumes/home/tmp/PowerPlay-0.75.dmg`. It contains the supplied app, an `/Applications` symlink, and a Finder background with an installation arrow. The user requested removing the Licenses folder; the updated DMG does not contain it. The older Desktop copy was not changed.
- The image uses HFS+, an Apple partition map and UDZO compression. Its checksum, contents, app copy, shortcut, and retained Finder layout metadata were verified on the host. The Finder background could not be visually verified there; the final DMG and its layout still need testing on Tiger.
- `RELEASE_CHECKLIST.md` calls for distributing `LICENSE` and `Project/THIRD_PARTY_NOTICES.md` alongside the app. Before publishing, determine how to provide the required notices outside the DMG and verify the applicable license requirements.
- No GitHub release or tag has been created. The worktree was clean before this handoff; this `RESUME.md` update is uncommitted.

- Decision: license notices (`LICENSE`, `Project/THIRD_PARTY_NOTICES.md`) will be attached as separate files on the GitHub release rather than inside the DMG. Still pending: Tiger test of the final DMG/layout, tag `v0.75`, and creating the pre-release.

## Current Handoff - 2026-12-10 (0.75 released)
- PowerPlay 0.75 is published as an experimental pre-release at https://github.com/pk2061/PowerPlay/releases/tag/v0.75. Annotated tag `v0.75` points to the app revision `92d4498`.
- The user confirmed the app layout and the revised DMG background artwork work on the Tiger iMac. The revised image uses legacy Finder background records; the original DMG was left unchanged.
- The release ZIP contains the exact Tiger-tested DMG plus `LICENSE` and `THIRD_PARTY_NOTICES.md`. Both notices are also separate release assets. All uploaded asset SHA-256 digests were verified.
- Earlier Tiger tests confirmed playback from an iPhone and Synology Audio Station; extended playback, sender compatibility, controls, and Growl delivery still need further testing.
- The README was updated for the release and installation, and the user's screenshot was added. Both were pushed in `a5b9f7d` (`Update README and add screenshot`).
- No follow-up work was requested. The worktree was clean before this handoff; this `RESUME.md` update is uncommitted. Earlier handoffs are historical and may contain outdated status.
