# ADR-0007: Extract the audio track on the device before transcription (FFmpegKit, LGPL audio edition)

- **Date:** 2026-12-06
- **Status:** Accepted
- **Task:** TASK-006 (plan items #1, #3, #5). Spec Q1 was resolved by the user on 2026-12-05.

## Context
The product owner reports that "Transcribing…" takes too long (TASK-006 F1–F3). Spec A-1 traces the wait to the upload. `TranscriptionApi.transcribe` streams the **whole picked file** (video, audio and container) to Groq `POST /audio/transcriptions`. Groq keeps only the first audio track and downsamples it to 16 kHz mono.
- In a phone clip the video stream is typically 90–99 % of the bytes. For example, a 2-minute, 20 MB clip needs about 32 s on a 5 Mbit/s uplink, while its 128 kbit/s audio track (about 1.9 MB) needs about 3 s.
- The same cause makes every imported clip between 25 MB and 200 MB fail with "too large". The 25 MB client limit (`kMaxTranscriptionFileBytes`, ADR-0003) applies to the whole video, but TASK-001 imports clips up to 200 MB (open since TASK-002 Q12 and TASK-004 Q3).

Plan item #2 adds debug-only timing logs to confirm this cause with measurements.

## Decision
1. **Upload the audio only.** Before uploading, the lesson data layer extracts the clip's first audio stream into a temporary file and uploads that file in a single request. One request keeps Groq's segment timebase, so the script stays in sync with the video with no timestamp stitching. The original clip is never modified.
2. **Package: `ffmpeg_kit_flutter_new_audio`, constraint `^3.0.0`, locked at 3.0.0.**
   - Checked on pub.dev on 2026-12-05: v3.0.0 had been published about 2 weeks earlier. The publisher is verified (`antonkarpenko.com`), the source is `github.com/sk3llo/ffmpeg_kit_flutter` (branch `audio`), and the package is not discontinued.
   - The original `ffmpeg_kit_flutter` is marked discontinued, and upstream FFmpegKit is no longer developed.
   - The 4.x beta line is avoided.
   - Native releases behind 3.0.0: FFmpeg n8.1.3. Android pulls `com.antonkarpenko:ffmpeg-kit-audio:2.3.0` (an AAR with `.so` libraries); iOS uses the CocoaPods release `8.1.3` (`audio` subspec).
3. **Isolation (NFR7).** `lib/features/lesson/data/datasources/audio_extractor.dart` is the **only** file that imports the package. Swapping the implementation must not touch the repository interface, the Cubit or the UI.
4. **Commands** (argument lists only, never command strings, so paths with spaces or quotes are safe):
   1. **Probe:** `FFprobeKit.getMediaInformationAsync(input)`. If there is no stream with `type == 'audio'`, the clip has no audio: the app skips the upload and the lesson shows "No speech found" (FR5).
   2. **Stream copy (lossless, fast):** `-y -i <in> -vn -map 0:a:0 -c:a copy <out>`. The output is `.m4a` for `aac`, `.webm` for `opus`/`vorbis` and `.mp3` for `mp3`.
   3. **Re-encode** (any other codec, or a failed copy): `-y -i <in> -vn -map 0:a:0 -c:a aac -b:a 64k -ac 1 -ar 16000 <out>.m4a`. 16 kHz mono matches what Groq converts every upload to (NFR3).
   4. **Fallback (FR4):** if the probe, the copy and the re-encode all fail, or the plugin throws, the app uploads the original file as before, but only if its extension is supported and it is ≤ 25 MB. Otherwise it reports `UnsupportedTranscriptionFormatFailure` or `ClipTooLargeFailure`.
   5. The 25 MB limit and the 413 mapping now apply to the file actually uploaded (FR3).
5. **Temporary files and cancellation.**
   - Each request gets its own directory, `<temporaryDirectory>/transcription_audio/job-*`, which is deleted in a `finally` block: on success, on failure and on cancel (FR5a).
   - The screen's `CancellationSignal` cancels both the FFmpeg session (`FFmpegKit.cancel(sessionId)`) and the Dio request (FR9).
6. **Logging (NFR6).** FFmpeg logs and statistics are disabled with `disableLogs()` and `disableStatistics()`, with `LogRedirectionStrategy.neverPrintLogs` and `-loglevel quiet`. This applies in every build, because FFmpeg output contains input and output paths. The app's own timing logs are debug-only and contain sizes and durations only.
7. **Licensing (LGPL-3.0, NFR11).**
   - **Variant:** only the LGPL audio variant is allowed. `*_gpl`, `full`, `full_gpl` and `ffmpeg_kit_flutter_new` are forbidden, because they would make the whole app GPL-3.0. Reviewers check `pubspec.yaml` for this (AC28).
   - **Dynamic linking**, so users can relink a modified FFmpeg:
     - Android ships FFmpeg as shared `.so` libraries inside the AAR.
     - iOS: all eight vendored device frameworks are dynamic Mach-O libraries (`ffmpegkit`, `libavcodec`, `libavdevice`, `libavfilter`, `libavformat`, `libavutil`, `libswresample`, `libswscale`). This was checked with `file` on the `ios-arm64` slices on 2026-12-06 (risk R13).
     - The pod's `static_framework = true` applies only to the Flutter bridge code, not to the vendored FFmpeg frameworks.
   - **Notices:** `assets/licenses/ffmpeg-audio.txt` holds the `LICENSES/` texts from the Android AAR and the iOS release. It contains:
     - FFmpeg's `COPYING.LGPLv3`, with `COPYING.GPLv3`, which LGPLv3 incorporates by reference;
     - FFmpegKit's LGPL licence and `FFTOOLS-CHANGES.txt`;
     - each bundled library's licence and notice (lame, libogg, libvorbis, opus, opencore-amr, vo-amrwbenc, twolame, shine, soxr, speex, libilbc, libiconv, cpu-features, libc++);
     - both platforms' `NOTICE.txt`, which list the versions and source locations.

     `bootstrap.dart` registers it with `LicenseRegistry.addLicense` under "FFmpeg and bundled audio libraries". Flutter's licence page already shows the plugin's own `LICENSE`, but not these native notices.
   - **Source offer:** the asset's header states where the corresponding source, patches and build scripts are available, free of charge (the URLs in the notices).
   - **Maintenance:** refresh the asset and re-check the linkage whenever the native releases change.
8. **Platform minimums (NFR12).**
   - iOS 14.0 → **15.0**, in `ios/Podfile` and in all three `IPHONEOS_DEPLOYMENT_TARGET` entries in `project.pbxproj`. The 8.1.3 frameworks are built with an Xcode that cannot target older versions.
   - Android `minSdk = maxOf(24, flutter.minSdkVersion)`. Flutter 3.41.4 already defaults to 24, so this only guards against a lower default.

## Consequences
- Uploads shrink by roughly 10–100× for typical clips. Clips of 25–200 MB become transcribable, and the upload-progress stage becomes short (FR8, risk R3).
- **iOS 14 devices can no longer install updates** (risk R15). Add this to the release notes.
- **App size** (risk R14): measured with `flutter build apk --split-per-abi --target-platform=android-arm64 --dart-define-from-file=config/dev.json` (release, this machine, 2026-12-06), before vs. after adding `ffmpeg_kit_flutter_new_audio`:
  - `app-arm64-v8a-release.apk`: 19.8 MB → 42.1 MB (**+22.3 MB, +113 %**).
  - The `armeabi-v7a` slice is 56.8 MB post-change (not re-measured before, but is consistently the largest ABI because of 32-bit FFmpeg libraries).
  - The unsplit universal `app-release.apk` (all ABIs, what `--analyze-size` reports by default) is 108 MB; `lib/arm64-v8a`, `lib/armeabi-v7a` and `lib/x86_64` dominate it. A real install only ships one ABI (Play Store app bundle splits), so the per-ABI number above is the one that matters for users.
  - No IPA size was measured (no iOS device/archive available in this environment); plan item 17 should record it when a release build runs on real hardware.
- **Single-maintainer fork** (risk R16). Upstream FFmpegKit has stopped, and this fork is maintained by one publisher. **Exit plan:** replace `AudioExtractor` with a native platform channel (Android `MediaExtractor`/`MediaMuxer`, iOS `AVAssetExportSession`) behind the same `extract` contract. Nothing outside `audio_extractor.dart` changes.
- Some containers or codecs may fail to probe or copy on some devices (risk R1). The re-encode step and the FR4 fallback limit the impact, and plan item 17 checks a manual matrix.
- `configureDependencies` makes no FFmpegKit call. The extractor is only invoked inside `transcribe`, so `di_test.dart` stays platform-free (risk R5).

## Alternatives considered
- **Split the video into chunks and transcribe each (spec A-3 b, the PO's suggestion):** rejected. Chunks of video are still video, so the total bytes stay the same. It also means more calls, partial failures, shifted timestamps and words cut at the seams, which would break the synced script.
- **Parallel or resumable chunk upload (A-3 d):** Groq's endpoint takes one multipart file, so this is not supported.
- **Speculative upload while previewing on Import (A-3 e):** wastes uploads and needs cross-screen state. It is a possible follow-up.
- **A native platform channel (`MediaExtractor`/`MediaMuxer`, `AVAssetExportSession`):** no size or licence cost and no iOS bump, but rejected by the user (Q1). WebM on iOS would also need extra work. It remains the exit plan.
- **The discontinued `ffmpeg_kit_flutter`, or the `ffmpeg_kit_flutter_new` / `*_gpl` / full variants:** discontinued, or larger and GPL.
