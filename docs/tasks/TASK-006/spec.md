# TASK-006: Faster transcription (audio-only upload), upload progress %, saved lessons with replay from Home, video frame and control-bar tweaks

> Revision 2 (2026-12-05): the user resolved **Q1**, **Q8**, **Q9** and **Q11**:
> - **Q1:** audio extraction uses an FFmpeg package. The chosen package is **`ffmpeg_kit_flutter_new_audio`** (LGPL-3.0, no GPL components). It was verified on pub.dev on 2026-12-05: v3.0.0, published about 2 weeks earlier, verified publisher, not discontinued. The native platform-channel option is dropped. Consequences: app size grows, the app must meet LGPL obligations, and the iOS minimum moves from 14.0 to **15.0**. All three are recorded in ADR-0007.
> - **Q8:** the "border" is the dark letterbox/pillarbox backdrop of `FixedAspectVideoFrame`. It becomes fully transparent.
> - **Q9:** the 12 dp horizontal margin applies to the whole control bar, measured from the screen edges.
> - **Q11:** **no new automated tests**, the same precedent as TASK-002 to TASK-005. The existing suite gets reference-only fixes and must still compile and pass.
>
> The coordinator's message labelled the border answer "Q9" and the margin answer "Q8". This spec keeps its own numbering: Q8 = border, Q9 = margin.
>
> Q2–Q7, Q10 and Q12 keep their recommended defaults.
>
> Revision 1 (2026-12-05). Feedback batch from the product owner. Branch `feature/TASK-006-transcribe-perf-persistence` (from `main` after TASK-005). This task also picks up the persistence scope that TASK-005 deferred (TASK-005 spec Q1, TASK-005 plan "Moved to TASK-006").

## Goal
A ClipLingo learner who picks a clip waits too long on "Transcribing…" with no sense of how long it will take, and loses the lesson as soon as they leave the screen. After this task the app:
- uploads **only the clip's audio**, a small fraction of the file;
- shows a **percentage** while it uploads;
- **saves every finished lesson** (script, pinyin, translations, new words and a copy of the video).

Home then lists past lessons and their words by day. Tapping one reopens the Lesson screen instantly and offline, with no new transcription. Two small UI fixes ship with it: no dark letterbox frame behind the video, and a 12 dp horizontal margin for the media control bar.

### Feedback items (verbatim → interpretation)
| # | Product owner (vi) | Interpretation |
|---|---|---|
| F1 | "Hiện tại khi chọn video, thời gian transcribing quá lâu. Có cách nào để tiến trình này nhanh hơn không." | The `transcribing` phase is too slow. Find the real cause first (see **Analysis**), then fix the cause. |
| F2 | "Việc transcribing này có ảnh hưởng về video không." | Does transcription depend on, or change, the video? Answered in **Analysis → A-2**: today the app reads and uploads the whole video file. It never changes the file. |
| F3 | "Nếu vậy thì có nên sub video dạng stream, chia nhỏ video ra rồi transcribing" | The PO suggests streaming or splitting the video into chunks. Evaluated in **Analysis → A-3**: rejected in favour of client-side audio extraction (FR1–FR5), which removes the real cost. |
| F4 | "khi tiến trình này chạy cần có loading % để user biết khi nào xong" | Show a percentage while transcription runs (FR6–FR9). |
| F5 | "Nếu sau khi transcribing rồi thì cần lưu local lại, lần sau vào thì có thể play video này để tiếp tục học." | Save the finished lesson and the video locally. Reopening it later plays the video and shows the script without transcribing again (FR10–FR19). |
| F6 | "khung media không cần border" | Remove the dark letterbox/pillarbox backdrop around the video on Import and Lesson (FR20, Q8 resolved). |
| F7 | "Media button nên set margin horizontal = 12dp" | The media control bar gets a 12 dp horizontal margin from the screen edges (FR21, Q9 resolved). |

## Analysis (F1–F3)

### A-1. What happens today during "Transcribing…"
The Lesson screen shows `LessonStatus.transcribing` for the whole of `TranscriptionRepository.transcribe` (`lesson_cubit.dart` `_runPipeline`). That call does four things:
1. It runs instant local pre-checks: the file exists, the extension is in `kTranscriptionUploadExtensions`, and the size is ≤ `kMaxTranscriptionFileBytes` (25 MB).
2. `TranscriptionApi.transcribe` builds `FormData` with `MultipartFile.fromFile(clipPath, …)` and POSTs the **entire picked file** to Groq `POST /audio/transcriptions` (`response_format=verbose_json`). The file is streamed from disk, but every byte is sent: the video stream, the audio stream and the container. `sendTimeout` is 120 s.
3. Groq demuxes the container and keeps **only the first audio track**. It downsamples that track to 16 kHz mono (Groq docs, quoted in the TASK-004 spec "API contract") and runs `whisper-large-v3-turbo`, which is very fast on Groq's hardware.
4. The app parses and cleans the JSON response (`transcription_response_dto.dart`) in a few milliseconds.

The next phase, `generating`, is a **separate** phase: an LLM call to `openai/gpt-oss-120b` with `reasoning_effort: low`. During it the app already shows the hanzi lines and a "Preparing translations…" strip, so it is not what the PO calls "transcribing".

**Conclusion (to confirm by measurement in plan item 2):** the `transcribing` wait is mostly time spent **uploading the video stream**, which Groq then throws away.
- In a phone clip the video stream is usually 90–99 % of the bytes. For example, 720p H.264 runs at about 4–8 Mbit/s while AAC audio runs at about 128 kbit/s, so audio is about 2–3 % of the file.
- Illustrative arithmetic: a 2-minute, 20 MB clip on a 5 Mbit/s uplink needs about 32 s to upload. Its audio track is about 1.9 MB at 128 kbit/s and needs about 3 s.
- Server-side transcription takes a few seconds either way.

The app has no timing instrumentation today. Plan item 2 adds debug-only timing logs (bytes uploaded, extraction ms, upload ms, server wait ms, lesson ms) to confirm the cause before and after the change.

**Side effect of the same cause:** the 25 MB client limit (`kMaxTranscriptionFileBytes`, ADR-0003) applies to the **whole video file**, while TASK-001 imports clips up to 200 MB. So every imported clip between 25 MB and 200 MB currently fails with "This clip is too large to transcribe". This has been open since TASK-002 Q12 and TASK-004 Q3. A 3-minute audio track is about 1–6 MB, so audio extraction also removes this failure for every clip within the import limits.

### A-2. Does transcription affect the video? (F2)
- **It never changes the video.** The app only reads the file (`MultipartFile.fromFile`), and playback (`video_player`) uses the same local file independently.
- **It does depend on the video file as a whole.** Today the app uploads the full file (video, audio and container), not just the sound. The speech model only uses the audio, so the video bytes cost upload time and mobile data, and they push clips over the size limit.
- **After this task**, the app makes a temporary **audio-only** copy (for example `.m4a`), uploads that, and deletes it afterwards. The original video is untouched and still plays as before.

### A-3. Options for speed (F3: stream or split the video?)
| Option | Effect on upload size | Complexity / risk | Verdict |
|---|---|---|---|
| **(a) Extract the audio track on the device and upload audio only** | Removes the video stream: about 10–100× fewer bytes for typical clips. A **stream copy** (`-c:a copy`, no re-encode) is fast and lossless | One FFmpeg step, plus a fallback when it fails | **Chosen (FR1–FR5).** It fixes the root cause and also the 25 MB failures |
| (b) Split the video into chunks and transcribe each | **No reduction.** A chunk of a video is still video, so the total bytes stay the same | Several API calls mean more cost, more failure points and partial-failure handling. Chunk timestamps must be shifted, and words at the seams get cut, lost or duplicated, which breaks the synced script (TASK-004 FR4–FR5) | **Rejected.** Groq recommends chunking only for audio longer than its limits. Our clips are ≤ 3 min, so their audio always fits in one request |
| (c) "Stream" the upload | Already done: `MultipartFile.fromFile` streams from disk. The cost is the number of bytes, not buffering | — | Not applicable |
| (d) Upload chunks in parallel | Same bytes. Groq's endpoint takes one multipart file and has no resumable or chunked upload | Not supported by the API | Rejected |
| (e) Start extraction and upload speculatively while the user previews on Import | Hides some latency | Uploads are wasted when the user picks another clip, and state has to cross screens | Out of scope; possible follow-up |

**Audio extraction approach [Q1 resolved: FFmpeg]:**
| Approach | Size impact | Licensing | Platform notes | Status |
|---|---|---|---|---|
| **`ffmpeg_kit_flutter_new_audio`**, a maintained community fork of FFmpegKit. Checked on pub.dev on 2026-12-05: v3.0.0 published about 2 weeks earlier, a v4.0.0 beta in progress, verified publisher `antonkarpenko.com`, source `sk3llo/ffmpeg_kit_flutter`, **not** discontinued. The original `ffmpeg_kit_flutter` is marked **discontinued**, and upstream FFmpegKit is no longer developed | Prebuilt FFmpeg libraries add **tens of MB** to a universal APK and several MB per ABI or IPA slice. pub.dev gives no figures, so the exact delta is measured with `flutter build apk --analyze-size` and recorded in ADR-0007 | **LGPL-3.0**, "contains no GPL components". The `*_gpl` / full variants would make the whole app GPL-3.0 and **must not be used**. Obligations: ship the FFmpeg and third-party license notices; link FFmpeg **dynamically** so users can relink (`.so` on Android; check that the iOS xcframeworks are dynamic frameworks, risk R13); offer the LGPL source or a written offer | Requires **iOS 15.0** (project: 14.0 → bump) and **Android API 24** (check `flutter.minSdkVersion`; set 24 explicitly if lower). Handles every container and codec, including WebM on iOS | **Chosen (user, Q1)** |
| In-app platform channel (Android `MediaExtractor`/`MediaMuxer`, iOS `AVAssetExportSession`) | ~0 | None | No version bump | Rejected by the user in favour of FFmpeg |

## Requirements
### Functional

**Audio-only upload (F1, F2, F3)**
- **FR1 (extract before upload):** Before uploading, the transcription data layer creates a temporary **audio-only** file from the clip, using `ffmpeg_kit_flutter_new_audio`, in `<temporaryDirectory>/transcription_audio/`:
  1. **Probe** with `FFprobeKit.getMediaInformation`. If there is no audio stream, go to FR5.
  2. **Stream copy, no re-encode**, chosen by the first audio stream's codec:
     - AAC → `-vn -map 0:a:0 -c:a copy` → `.m4a`.
     - Opus or Vorbis → `-vn -map 0:a:0 -c:a copy` → `.webm`.
     - MP3 → `-vn -map 0:a:0 -c:a copy` → `.mp3`.
  3. **Any other codec, or a failed copy** (for example PCM or AC-3 in `.mov`): re-encode with FFmpeg's built-in AAC encoder, `-vn -map 0:a:0 -c:a aac -b:a 64k -ac 1 -ar 16000` → `.m4a`. This matches Groq's own downsampling to 16 kHz mono (NFR3).

  The original clip file is never modified.
- **FR2 (upload the audio):** The multipart `file` part is the extracted audio file, and its filename ends in the audio extension (`.m4a`, `.webm` or `.mp3`). Groq accepts all three (TASK-004 API contract list). Nothing else changes:
  - The request still sends `model`, `language=zh`, `response_format=verbose_json` and the auth header.
  - Response handling still applies TASK-004 FR12 cleaning.
  - Segment timestamps stay relative to the clip's start, because extraction keeps the audio timeline (no `-ss`, no trimming). The script stays in sync with video playback.
- **FR3 (size limit):** The 25 MB client check (`kMaxTranscriptionFileBytes`) and the 413 mapping now apply to the **file actually uploaded**. The "too large" message no longer mentions 25 MB, because clips within the import limits can no longer hit it in normal cases (new copy in the ARB files, en + vi).
- **FR4 (fallback):** If FFmpeg fails for any reason other than "no audio track" (a non-zero return code on both the copy and the re-encode, a probe error, or a plugin exception), the app falls back to today's behaviour:
  - If the original file is ≤ 25 MB and its extension is in `kTranscriptionUploadExtensions`, the app uploads it (TASK-004 FR13 naming).
  - Otherwise the app reports `ClipTooLargeFailure` or `UnsupportedTranscriptionFormatFailure`, as today.

  The fallback is logged in debug builds, without paths.
- **FR5 (no audio track):** A clip with **no audio stream** goes straight to `LessonStatus.noSpeech` ("No speech found in this clip.") with no upload.
- **FR5a (cleanup):** The temporary audio file is deleted when the request finishes: on success, on failure and on cancel (leaving the screen).

**Progress percentage (F4)**
- **FR6 (stages):** While transcribing, the Lesson screen shows the current stage:
  1. "Preparing audio…" during extraction (indeterminate).
  2. "Uploading… 45%" (determinate). The value comes from Dio `onSendProgress` as bytes sent / total bytes of the multipart body, shown as an integer from 0 to 100.
  3. "Transcribing…" once the upload has finished and the app is waiting for Groq (indeterminate).
  4. The existing "Preparing translations…" strip (`generating`), unchanged.
- **FR7 (indicator):** The upload stage shows a **determinate** `LinearProgressIndicator` (value 0.0–1.0) and the percentage text. The indeterminate stages show the existing spinner or an indeterminate bar. Within one attempt the percentage never goes backwards, and it resets to 0 on retry.
- **FR8 (honest %):** The app shows no fake or estimated percentages for the stages it cannot measure: extraction, server processing and the LLM call (Q3). After the audio fix, the upload stage may last only a second or two. That is expected, and it is the point of FR1.
- **FR9 (cancel):** Leaving the screen during any stage cancels the FFmpeg session (`FFmpegKit.cancel(sessionId)`) and the upload, as today (`CancellationSignal` → `CancelToken`). It also deletes the temporary audio file.

**Saved lessons and replay (F5; TASK-005 Q1 carry-over)**
- **FR10 (what is saved):** When a lesson reaches `LessonStatus.ready`, the app saves it locally:
  - a **copy of the video file** in the app's private storage, at `<applicationSupportDirectory>/clips/<fingerprint>.<ext>`. The DB stores this as a **relative** path, because the iOS container path changes between installs and updates;
  - the display name (`ImportedClip.name`), the size, and `createdAt` (UTC);
  - every `LessonLine` (index, start and end in ms, hanzi, pinyin, translation);
  - every `VocabEntry`, in order.

  Raw transcription segments are not stored separately, because the lines carry the same text and times.
- **FR11 (clip identity / cache key):** A clip is identified by a **content fingerprint**: SHA-256 over `size ‖ first 1 MiB ‖ last 1 MiB` of the file, computed off the UI isolate. The picker's path cannot be used, because `file_picker` copies the media into a cache path that changes on every pick (ADR-0002). See Q4.
- **FR12 (re-import uses the saved lesson):** When the user confirms a clip on Import whose fingerprint matches a saved lesson, the Lesson screen shows that saved lesson **immediately**, with no extraction, upload or LLM call (Q5). The video plays from the picked file.
- **FR13 (save only complete lessons):** Only `ready` lessons are saved. `noSpeech`, `transcriptionFailure` and `lessonFailure` save nothing (Q6).
- **FR14 (save is non-blocking):** Saving (copying the video and writing the rows) runs after `ready` is shown. If saving fails (disk full, I/O error), the app logs it and the Lesson screen does **not** change. The lesson is simply not available from Home later, and no error is shown (Q7).
- **FR15 (Home lists saved lessons by day):** Home shows day sections, newest day first.
  - Headers follow TASK-005 FR5: "Today", "Yesterday" or a localized date. The day is the **local** calendar day of `createdAt` (TASK-005 A6).
  - Inside each day there is one entry per saved lesson, newest first. Each entry shows the clip's display name and its "New words" as `word (pinyin): meaning` (the existing `HomeWordTile` format).
  - "Learned words" means the vocabulary entries of a saved lesson (TASK-005 Q1a suggestion). See Q2 for the layout.
- **FR16 (open a saved lesson):** Tapping a saved-lesson entry on Home opens the Lesson screen from local data only:
  - The video plays from the stored copy.
  - The script and "New words" show at once (`ready`).
  - No network call is made, so it works in airplane mode.
  - Back returns to Home.
- **FR17 (missing video):** If the stored video copy is missing or unplayable, the saved lesson still opens with its script and new words. The video area shows the existing "Video unavailable" placeholder.
- **FR18 (missing lesson):** If a saved-lesson id no longer exists (for example, a stale route), the Lesson screen shows a localized "This lesson is no longer available" error with no retry. Back returns to Home.
- **FR19 (Home is live):** Home updates by itself when a new lesson is saved, through a DB watch stream. Coming back from a Lesson shows the new entry with no manual refresh. With no saved lessons, Home shows the TASK-005 empty state (FR6 there).

**UI tweaks (F6, F7)**
- **FR20 (no letterbox backdrop) [Q8 resolved]:** `FixedAspectVideoFrame` no longer paints its dark letterbox/pillarbox fill (`GlassTokens.videoBackdrop`: `#1F1715` light, `#000000` dark) on either Import or Lesson.
  - The area around the fitted picture is **fully transparent**, so the screen's own `GlassBackground` gradient shows through. A subtle tint was considered and rejected, because any tint still reads as a box around portrait clips.
  - The rounded clip (`GlassTokens.radius`) moves from the 16:9 box to the **fitted picture itself**, so only the picture has rounded corners.
  - The 16:9 layout box (TASK-005 FR9) still sizes the area, so the layout does not jump between clips.
  - The double-tap layer (`overlay`) still covers the whole 16:9 area.
  - The control bar's 1 dp glass outline is **not** changed.
- **FR21 (control-bar margin) [Q9 resolved]:** The whole media control bar gets a **12 dp horizontal margin** (`Spacing.s12`) from the screen edges, on both Import (`ClipPlaybackControls`) and Lesson (`_LessonPlaybackControls`). The bar is the `GlassSurface` holding back-10 s / play-pause / forward-10 s (and, on Lesson, the scrub bar). Today it touches both edges. Spacing between buttons is unchanged, and tap targets stay ≥ 48 dp.

### Non-functional
- **NFR1 (performance, upload):** When the audio is stream-copied, the uploaded bytes equal the audio track plus container overhead (≈ 1 MB per minute at 128 kbit/s). The re-encode path produces about 0.5 MB per minute. Target: **uploaded bytes ≤ 10 % of the original file** for any clip with a video bitrate ≥ 2 Mbit/s. This is checked with the debug log from plan item 2 on 3 reference clips.
- **NFR2 (performance, latency), targets:**
  - Stream-copy extraction of a 3-minute clip takes ≤ 2 s on a mid-range device.
  - For a 3-minute, 720p clip on Wi-Fi, the whole `transcribing` phase is at least **3× shorter** than the baseline from plan item 2. Confirm the numbers with the PO once the baseline exists (Q10).
  - A saved lesson reaches `ready` in ≤ 1 s with no network.
- **NFR3 (accuracy):** Audio extraction must not make transcription worse.
  - The stream-copy path is lossless: it uploads the same encoded audio.
  - The re-encode path (non-AAC/Opus/Vorbis/MP3 only) produces 16 kHz mono AAC at 64 kbit/s. That is exactly the format Groq converts every upload to.
  - Manual check: on 3 reference clips, the segment count and text before and after the change are the same or differ only trivially, and timestamps stay in sync with playback.
- **NFR4 (UI performance):** Progress updates are throttled. The Cubit emits only when the **integer percent** changes, so at most 101 emits per upload. Only the phase area rebuilds (`buildWhen` / `BlocSelector`), never the video.
- **NFR5 (storage):**
  - The DB is a local SQLite file in the app's support directory.
  - Video copies can be up to 200 MB each (TASK-001 limit) and are never deleted automatically in this task (Q7).
  - Temporary audio files are always deleted (FR5a).
  - On iOS, `clips/` should be excluded from iCloud backup (risk R6; Q7).
- **NFR6 (privacy and logging):**
  - Never log file paths, file names, fingerprints, transcript text or the API key (existing rule, ADR-0003).
  - Timing logs hold only sizes and durations, and only in debug builds.
  - Turn FFmpegKit's own log and statistics callbacks off in release builds. In debug builds, never forward FFmpeg output: it contains the input and output paths.
- **NFR7 (architecture):** Follow `project-conventions`.
  - Feature isolation: `home` does not import `features/lesson` (ADR-0006). Both features read the shared DB in `lib/core/database/` through their own repositories.
  - Cubits only see domain interfaces. They never import `drift`, `dio`, `path_provider` or `ffmpeg_kit_flutter_new_audio`. Only `lib/features/lesson/data/datasources/audio_extractor.dart` imports the FFmpeg package.
  - Repositories return `Result` and never throw.
  - Cubits are registered with `registerFactory`. The DB and the repositories are lazy singletons.
- **NFR8 (offline):** Opening a saved lesson and showing the Home list work with no network.
- **NFR9 (localization and a11y):**
  - New strings exist in `app_en.arb` and `app_vi.arb`: stage labels, the upload percentage, "lesson no longer available", the updated "too large" copy and Home entry semantics.
  - The progress bar exposes its value to TalkBack and VoiceOver (for example "Uploading, 45 percent").
  - Text scale 2.0 causes no overflow in portrait or landscape (TASK-004 NFR7, TASK-005 NFR4).
- **NFR10 (tests) [Q11 resolved]:** **No new automated tests** in this task, by user instruction (same as TASK-002 A13, TASK-003 A12, TASK-004 NFR9 and TASK-005 Q6).
  - The existing `flutter test` suite must still compile and pass.
  - Existing test files that reference changed code (`di_test.dart`, `router_test.dart`, `clip_import_flow_test.dart`, `clip_preview_player_test.dart`) get **reference-only fixes**: no new cases, assertions or test files.
  - Acceptance is checked by code review and the manual verification pass (plan item 17).
- **NFR11 (licensing and app size) [Q1 resolved]:**
  - Only the LGPL `ffmpeg_kit_flutter_new_audio` variant is allowed. No `*_gpl`, full or `ffmpeg_kit_flutter_new` package, because those make the app GPL-3.0.
  - The FFmpeg and bundled-library license texts must appear in the app's licenses page (`showLicensePage` / `LicenseRegistry`), plus an LGPL source offer note.
  - ADR-0007 records the measured APK and IPA size delta.
- **NFR12 (platform minimums) [Q1 resolved]:**
  - The iOS deployment target goes from **14.0 to 15.0** in `ios/Podfile` and in every `IPHONEOS_DEPLOYMENT_TARGET` in `ios/Runner.xcodeproj/project.pbxproj`. Devices on iOS 14 can no longer install updates.
  - Android `minSdk` must be ≥ **24**. Check `flutter.minSdkVersion` for Flutter 3.41.4 and set `minSdk = 24` explicitly in `android/app/build.gradle.kts` if it is lower.

### Out of scope
- **Writing or extending automated tests** (Q11 resolved). There is no new-test work item and no new test file. Existing tests get reference fixes only.
- Splitting or chunking clips, parallel uploads, or speculative upload from Import (A-3 b, d, e).
- Native platform-channel audio extraction (Q1: rejected by the user).
- Changing the transcription or lesson models, the prompt, or the Groq endpoints. A backend proxy (ADR-0003) is still required before release.
- Deleting saved lessons, storage management or quotas, search, renaming, review/flashcards, streaks and statistics (Q7 may pull "delete" in).
- A "Re-transcribe" action for a saved lesson (Q5 may pull it in).
- Editing lesson content (TASK-003 Q3 follow-up).
- Cross-lesson word deduplication or a "known words" model (Q2).
- Raising TASK-001's import limits (200 MB / 3 min) or adding formats.
- Clearing `file_picker`'s temporary copies (ADR-0002 follow-up). It stays as is, because Import still holds the picked clip in its back stack (TASK-004 FR16).
- Cloud sync or backup of lessons.
- Changing the control bar's glass outline (Q8 resolved: not part of F6).

## Acceptance criteria

**Audio-only upload**
- **AC1 (audio only):** Given a 720p `.mp4` clip with an AAC track, when it is confirmed, then the multipart `file` part is an `.m4a` audio-only file, its size is ≤ 10 % of the clip (debug log), the lesson appears, and its lines are in sync with playback.
- **AC2 (big clip now works):** Given a supported clip of 25–200 MB and ≤ 3 min (previously rejected), when it is confirmed, then it is transcribed and the lesson appears with no "too large" error.
- **AC3 (mov / m4v / webm):** Given a `.mov` or `.m4v` clip with AAC audio, when it is confirmed, then an `.m4a` is uploaded and the lesson appears. Given a `.webm` clip on Android, an audio-only `.webm` is uploaded.
- **AC4 (re-encode and fallback, unhappy):**
  - Given a clip whose audio codec cannot be stream-copied into a Groq-accepted container (for example PCM in `.mov`), when it is confirmed, then a 16 kHz mono `.m4a` is uploaded and the lesson appears.
  - Given FFmpeg fails entirely and the original file is ≤ 25 MB, then the original is uploaded as today and the lesson appears.
  - Given FFmpeg fails entirely and the file is > 25 MB, then "This clip is too large to transcribe…" is shown and nothing is uploaded.
- **AC5 (no audio track, unhappy):** Given a clip with no audio stream, when it is confirmed, then "No speech found in this clip." is shown and no network request is made.
- **AC6 (cleanup):** Given transcription succeeds, fails, or the user leaves the screen mid-extraction or mid-upload, then no extracted audio file remains in `transcription_audio/`. This is checked in code review and with a debug directory listing in the manual pass.
- **AC7 (original untouched):** Given any confirmed clip, after transcription the original file's size and modified time are unchanged, and it still plays on Import (after back) and on Lesson.

**Progress**
- **AC8 (stages):** Given a clip being transcribed, when the stages run, then the phase area shows, in order:
  1. "Preparing audio…".
  2. "Uploading… N%" with a determinate bar whose N rises monotonically from 0 to 100.
  3. "Transcribing…".
  4. The hanzi lines with "Preparing translations…".
- **AC9 (throttle):** Given an upload, then `LessonState` changes at most once per whole percent, and the video does not rebuild on progress updates (code review: `buildWhen` / `BlocSelector`).
- **AC10 (upload error, unhappy):** Given the network drops mid-upload, when the request fails, then the existing localized network error with "Try again" is shown. On retry the percentage restarts at 0.
- **AC11 (cancel):** Given extraction is running or the upload is at N %, when the user goes back, then the FFmpeg session or the request is cancelled, no later state is emitted, and the temp audio is deleted.
- **AC12 (a11y):** Given TalkBack or VoiceOver is on, when the upload stage is shown, then the bar announces the stage and the percentage. At text scale 2.0 there is no overflow in portrait or landscape.

**Saved lessons**
- **AC13 (save):** Given a lesson reaches `ready`, then within a few seconds a row exists for it with all its lines and vocabulary, and the video copy exists under `clips/`. The Lesson screen did not change while saving.
- **AC14 (Home lists it):** Given a lesson was just saved, when the user goes back to Home, then a "Today" section shows an entry with the clip's name and its new words, without restarting the app.
- **AC15 (reopen from Home, offline):** Given a saved lesson and airplane mode on, when the user taps its entry on Home, then:
  - The Lesson screen shows the full script and new words immediately, with no "Preparing audio", "Uploading" or "Transcribing" stage.
  - The video plays from the stored copy, and the script follows playback.
  - Back returns to Home.
- **AC16 (re-import same clip):** Given a saved lesson for clip X, when the user picks X again from the gallery and taps "Use this clip", then the saved lesson is shown immediately with no network request.
- **AC17 (different clip):** Given a saved lesson for clip X, when the user picks a different clip Y (even one with the same file name), then Y is transcribed normally.
- **AC18 (persists across restarts):** Given a saved lesson, when the app is killed and relaunched, then Home still lists it and it opens as in AC15.
- **AC19 (failures not saved, unhappy):** Given a lesson that ends in `noSpeech`, `transcriptionFailure` or `lessonFailure`, then nothing is saved and Home is unchanged. If a later "Try again" succeeds and reaches `ready`, the lesson is saved.
- **AC20 (save fails, unhappy):** Given the video copy or the DB write fails, then the Lesson screen stays `ready` with no error shown, and Home is unchanged. Nothing partial is left: no rows without a video file and no orphan video file (the transaction is rolled back and the copied file is deleted).
- **AC21 (video copy missing, unhappy):** Given a saved lesson whose video copy was deleted, when it is opened from Home, then the script and new words show and the video area shows "Video unavailable".
- **AC22 (unknown id, unhappy):** Given the Lesson route for a saved-lesson id that does not exist, then "This lesson is no longer available" is shown with no "Try again", and back returns to Home.
- **AC23 (Home empty):** Given no saved lessons (fresh install), then Home shows the TASK-005 empty state exactly as today.
- **AC24 (DB error on Home, unhappy):** Given the DB cannot be opened or read, then Home shows the existing `ErrorView` with a generic localized message and does not crash, and "Choose a clip" still works.

**UI tweaks**
- **AC25 (no letterbox backdrop):** Given a 9:16 clip on Import and on Lesson, in light and dark mode, then:
  - No dark bars are visible beside the picture, and the screen's background gradient shows there.
  - The picture is centered in the same 16:9 area with rounded corners on the picture itself.
  - Double-tap seek works across the whole 16:9 area.

  The same holds for 16:9 and 2.39:1 clips.
- **AC26 (control-bar margin):** Given Import and Lesson in portrait and landscape, then:
  - The media control bar is inset exactly 12 dp from the left and right screen edges (widget inspector).
  - Every button keeps a ≥ 48 × 48 dp tap target.
  - On a 360 dp-wide screen, the Lesson scrub bar is still usable (≥ ~100 dp).

**Platform, licensing and regression**
- **AC27 (platform):** Given the iOS project, then `ios/Podfile` and every `IPHONEOS_DEPLOYMENT_TARGET` say 15.0, and `pod install` plus an iOS build succeed. Given the Android project, then the effective `minSdk` is ≥ 24 and `flutter build apk --debug` succeeds.
- **AC28 (licenses):** Given the app's licenses page, then the FFmpeg / FFmpegKit LGPL-3.0 notices are listed. Code review confirms `pubspec.yaml` contains no `*_gpl`, full or `ffmpeg_kit_flutter_new` package.
- **AC29 (suite):** `dart format --set-exit-if-changed lib test`, `flutter analyze` and `flutter test` pass. The existing suite compiles with **reference-only fixes**, and no test files or cases are added (Q11).

## Affected code
| Path | Status | Note |
|---|---|---|
| `pubspec.yaml` | changed | Add `ffmpeg_kit_flutter_new_audio` (pin `^3.0.0`; not the 4.x beta), `drift`, `drift_flutter`, `path_provider`, `crypto`; dev `drift_dev` |
| `ios/Podfile` | changed | `platform :ios, '15.0'` (NFR12) |
| `ios/Runner.xcodeproj/project.pbxproj` | changed | `IPHONEOS_DEPLOYMENT_TARGET = 15.0` (all configurations) |
| `android/app/build.gradle.kts` | changed only if `flutter.minSdkVersion` < 24 | `minSdk = 24` |
| `docs/adr/0007-audio-extraction-before-transcription.md` | new | Root cause; FFmpeg choice (Q1) with package verification date and version; stream copy vs re-encode commands; FR4 fallback; chunking and the native channel rejected; **measured APK/IPA size delta**; **LGPL obligations** (dynamic linking, notices, source offer, no GPL variants); **iOS 15.0 / Android 24 minimums**; single-maintainer fork risk and exit plan |
| `docs/adr/0008-local-lesson-persistence.md` | new | drift choice (vs `sqflite` and `hive_ce`; `isar` unmaintained), schema v1, fingerprint key, relative video paths, feature isolation through `core/database` |
| `lib/app/bootstrap.dart` | changed | `LicenseRegistry.addLicense` for the FFmpeg / bundled-library notices, if the package's own LICENSE does not already cover them (verify in plan item 3). The DB opens lazily, so there is no eager init |
| `assets/licenses/ffmpeg_lgpl.txt` (+ `pubspec.yaml` asset entry) | new, only if needed by the row above | LGPL-3.0 text and the FFmpeg attribution |
| `lib/core/database/app_database.dart` (+ `tables.dart`, generated `*.g.dart`) | new | drift DB, schema v1 (see "Local data contract"), lazy open |
| `lib/core/error/failure.dart`, `failure_message.dart` | changed | `SavedLessonNotFoundFailure` (FR18), `LocalStorageFailure` (Home DB error, AC24) |
| `lib/app/di.dart` | changed | Register `AppDatabase`, `AudioExtractor`, `ClipFingerprinter`, `ClipFileStore`, `SavedLessonRepository`, `LessonHistoryRepository`, `HomeCubit`. The `LessonCubit` param becomes `LessonSource` |
| `lib/app/app_routes.dart`, `lib/app/router.dart` | changed | New top-level `savedLesson = '/lesson/:id'` → `LessonPage(source: SavedLessonSource(id))`. `/clip/lesson` maps `extra` `ImportedClip` → `ImportedClipSource(path, name)` |
| `lib/features/lesson/data/datasources/audio_extractor.dart` | new | The only file that imports `ffmpeg_kit_flutter_new_audio`. Probes, then stream-copies or re-encodes, cancels by session id, and turns FFmpeg logs off in release |
| `lib/features/lesson/data/datasources/transcription_api.dart` | changed | Passes the new `onSendProgress` parameter to `_dio.post` |
| `lib/features/lesson/data/repositories/transcription_repository_impl.dart` | changed | Extract → pre-checks on the upload file → upload with progress → cleanup. Adds the fallback (FR4), no-audio (FR5), upload filename for `.m4a` / `.webm` / `.mp3`, and debug timings |
| `lib/features/lesson/domain/repositories/transcription_repository.dart` | changed | `onProgress` callback |
| `lib/features/lesson/domain/entities/transcription_progress.dart` | new | Pure-Dart stage + fraction |
| `lib/features/lesson/domain/entities/lesson_source.dart` | new | Sealed `LessonSource` |
| `lib/features/lesson/domain/entities/saved_lesson.dart` | new | `SavedLesson` entity |
| `lib/features/lesson/domain/repositories/saved_lesson_repository.dart` | new | Interface (see "Local data contract") |
| `lib/features/lesson/data/datasources/clip_fingerprinter.dart`, `clip_file_store.dart` | new | Partial SHA-256 in an isolate; copies into `clips/` and resolves paths there |
| `lib/features/lesson/data/repositories/saved_lesson_repository_impl.dart` (+ `data/models/saved_lesson_mapper.dart`) | new | DB + file store; transactional save with orphan cleanup |
| `lib/features/lesson/presentation/cubit/lesson_cubit.dart`, `lesson_state.dart` | changed | `LessonSource`, cache-first lookup, stage and progress fields, save on `ready`, `videoPath` in state |
| `lib/features/lesson/presentation/pages/lesson_page.dart` | changed | Takes a `LessonSource`. Creates the video controller from `state.videoPath`, which is known at once for imports and after the DB read for saved lessons. The phase area renders the stages |
| `lib/features/lesson/presentation/widgets/lesson_loading_view.dart` | changed | Optional determinate `progress`, percent text and semantics |
| `lib/features/lesson/presentation/widgets/lesson_video_player.dart` | changed | Control bar gets a 12 dp horizontal margin (FR21) |
| `lib/features/lesson/presentation/widgets/lesson_script_view.dart` | reused | No change expected: `ready` from the cache uses the same view |
| `lib/features/lesson/data/models/transcription_response_dto.dart` | reused | Unchanged: same response, same cleaning |
| `lib/core/widgets/video/fixed_aspect_video_frame.dart` | changed | FR20: transparent backdrop; rounding moves onto the fitted picture |
| `lib/core/theme/glass_tokens.dart`, `app_palette.dart`, `docs/adr/0006-design-system-glass-and-palette.md` | changed | `videoBackdrop` loses its only user. Remove the token and the palette constants, and update ADR-0006's mention, or keep them with a doc note. Item 13 decides with the reviewer (default: remove) |
| `lib/features/clip_import/presentation/widgets/clip_playback_controls.dart` | changed | FR21 margin |
| `lib/features/clip_import/presentation/widgets/clip_preview_player.dart` | reused | Gets FR20 through the shared frame |
| `lib/core/widgets/video/seek_buttons.dart` | reused | No change (Q9: no spacing between buttons) |
| `lib/features/home/domain/entities/learned_words_day.dart` | changed | `LearnedWordsDay { day, lessons: List<StudiedLesson> }` and `StudiedLesson { lessonId, title, savedAt, words }`. `LearnedWord` is unchanged |
| `lib/features/home/domain/repositories/lesson_history_repository.dart` | new | `Stream<Result<List<LearnedWordsDay>>> watchByDay()` |
| `lib/features/home/data/repositories/lesson_history_repository_impl.dart` | new | drift join query, grouped by local day |
| `lib/features/home/presentation/cubit/home_cubit.dart`, `home_state.dart` | new | Subscribes to `watchByDay()`; states `loading` / `ready` / `failure` |
| `lib/features/home/presentation/pages/home_page.dart` | changed | Provides `HomeCubit`. Maps its state onto `HomeView` (loading, `ErrorView`, `days`) and adds an `onOpenLesson(id)` callback → `context.push('/lesson/$id')` |
| `lib/features/home/presentation/widgets/home_day_section.dart` | changed | Renders `StudiedLesson` entries (title + words, tappable, ≥ 48 dp) |
| `lib/features/home/presentation/widgets/home_lesson_entry.dart` | new | One saved lesson inside a day card |
| `lib/features/home/presentation/widgets/home_word_tile.dart`, `home_empty.dart`, `home_choose_clip_bar.dart` | reused | |
| `lib/l10n/arb/app_en.arb`, `app_vi.arb` | changed | Stage labels, `lessonUploadingProgress(percent)`, `errorSavedLessonNotFound`, `errorLocalStorage`, updated `errorClipTooLargeToTranscribe`, Home entry semantics |
| `test/app/di_test.dart`, `test/app/router_test.dart` | changed (reference fixes only) | New registrations, params and route. The DB and FFmpeg must not initialise during `configureDependencies` (risk R5). No new cases |
| `test/features/clip_import/presentation/pages/clip_import_flow_test.dart` | changed (reference fixes only) | Lands on `LessonPage` with `ImportedClipSource`; stubs for the new repositories. No new cases |
| `test/features/clip_import/presentation/widgets/clip_preview_player_test.dart` | changed only if finders break | Reference fixes only |
| `test/features/lesson/**`, `test/features/home/**`, `test/core/database/**` | not created | No new tests (Q11) |

Patterns to copy:
- `TranscriptionRepositoryImpl._guard` and its `CancellationSignal` → `CancelToken` bridge.
- `LessonCubit`'s `isClosed` checks and re-entry guard.
- The injectable `fileExists` / `fileSize` seams in `TranscriptionRepositoryImpl`.
- `LessonView.controllerFactory`.
- `HomeView`, which already accepts `days` (TASK-005 FR7).

## API contract
### Groq `POST {GROQ_BASE_URL}/audio/transcriptions` (only the payload changes)
- **Request:** multipart, unchanged except the `file` part:
  - By default it is the extracted audio, with filename `<basename>.m4a`, `.webm` or `.mp3`.
  - In the fallback case (FR4) it is the original clip, named per TASK-004 FR13.
  - The fields `model`, `language=zh` and `response_format=verbose_json` stay. The header `Authorization: Bearer …` is still set on this request only.
- **Client hooks:** `onSendProgress(sent, total)` → `TranscriptionProgress(uploading, fraction: sent / total)` when `total > 0`. Otherwise the upload stage is indeterminate.
- **Response and errors:** unchanged. The TASK-004 "API contract" status mapping applies: 413 → `ClipTooLargeFailure`, 415 or a 400 about the file format → `UnsupportedTranscriptionFormatFailure`, everything else through `mapDioException`.

### FFmpegKit usage (`ffmpeg_kit_flutter_new_audio`, internal to `AudioExtractor`)
1. **Probe:** `FFprobeKit.getMediaInformation(input)`. Take the first stream with `type == 'audio'`. If there is none, return `NoAudioTrack`. Its `codec` (`aac`, `opus`, `vorbis`, `mp3`, …) picks the next step.
2. **Copy:** `FFmpegKit.executeWithArgumentsAsync(['-y', '-i', input, '-vn', '-map', '0:a:0', '-c:a', 'copy', out])`, where `out` is `.m4a` for aac, `.webm` for opus/vorbis and `.mp3` for mp3. `ReturnCode.isSuccess` → `AudioExtracted`.
3. **Re-encode** (other codecs, or a failed copy): `['-y', '-i', input, '-vn', '-map', '0:a:0', '-c:a', 'aac', '-b:a', '64k', '-ac', '1', '-ar', '16000', out.m4a]`.
4. **Errors:** if both commands fail, or the plugin throws, delete any partial output and return `ExtractionFailed`. Cancellation uses `FFmpegKit.cancel(sessionId)`; partial output is deleted and the result is `ExtractionCancelled`.
5. **Arguments and logs:** use the argument-list API, not a command string, so paths with spaces or quotes are safe. In release builds, call `FFmpegKitConfig.enableLogCallback(null)` and `enableStatisticsCallback(null)` and set the log level to quiet (NFR6).

### Local data contract (drift schema v1)
- **`saved_clips`:**
  - `id` INTEGER PK, autoincrement.
  - `fingerprint` TEXT UNIQUE NOT NULL.
  - `display_name` TEXT NOT NULL.
  - `video_file` TEXT NOT NULL: a path relative to `applicationSupportDirectory`, e.g. `clips/<fp>.mp4`.
  - `size_bytes` INTEGER NOT NULL.
  - `created_at` INTEGER NOT NULL: epoch ms, UTC.
- **`lesson_lines`:**
  - `clip_id`: FK → `saved_clips.id`, ON DELETE CASCADE.
  - `line_index` INTEGER, `start_ms` INTEGER, `end_ms` INTEGER.
  - `hanzi` TEXT, `pinyin` TEXT, `translation` TEXT.
  - PK (`clip_id`, `line_index`).
- **`vocab_entries`:**
  - `clip_id`: FK → `saved_clips.id`, ON DELETE CASCADE.
  - `position` INTEGER, `word` TEXT, `pinyin` TEXT, `meaning` TEXT.
  - PK (`clip_id`, `position`).
- **Versioning:** `schemaVersion = 1`. Later changes use drift migrations (`stepByStep`). Export every schema version with `drift_dev schema dump`, even though no migration tests are written in this task.

## Design
- **No Figma, mock-up or screenshot** was provided for any part of this task: the progress stages, the Home saved-lesson entries, the backdrop removal and the control margin (Q12). The layout notes below are the working design. The TASK-005 colour reference `docs/tasks/TASK-005/design/color-reference.jpg` and ADR-0006 (palette, glass, blur budget) still apply.
- **Progress (FR6–FR8):** reuse `LessonLoadingView` (a `GlassCard`). The stage label uses `bodyLarge`. In the upload stage, show a determinate `LinearProgressIndicator` (themed, full card width) with "45%" in `titleMedium` below it. Other stages keep the existing spinner.
- **Home entry (FR15, Q2):** inside each day's `GlassCard`, each saved lesson is a tappable row (`InkWell`, ≥ 48 dp). The row shows `Icons.play_circle_outline`, the display name (`titleSmall`, one line, ellipsized) and a chevron. The lesson's words (`HomeWordTile`) follow below. A `Divider` separates entries. No `BackdropFilter` inside the list (ADR-0006 blur budget).
- **Video frame (FR20, Q8 resolved):** the 16:9 box is fully transparent. Only the fitted picture is drawn, rounded with `GlassTokens.radius`.
- **Control bar (FR21, Q9 resolved):** `Padding(horizontal: Spacing.s12)` around the control `GlassSurface` on both players.

## Assumptions
- **A1 [Q1 resolved]:** Audio extraction uses `ffmpeg_kit_flutter_new_audio` (LGPL), pinned to the stable `^3.0.0` line. If the fork stops being maintained, the exit plan in ADR-0007 is to swap `AudioExtractor` for a native platform channel behind the same interface, with no Cubit or UI change.
- **A2:** "Transcribing" in F1 means the `transcribing` phase: upload plus server time. The `generating` (LLM) phase is not part of the speed work. Plan item 2 still logs its timing, so the PO can decide on a follow-up.
- **A3 [Q3 default]:** A real percentage is shown only for the upload. The other stages are labelled and indeterminate.
- **A4 [Q4 default]:** The cache key is the partial-content SHA-256 fingerprint (size plus the first and last 1 MiB). The theoretical risk is two different clips with the same size, head and tail; it is accepted.
- **A5 [Q5 default]:** Re-importing an identical clip reuses the saved lesson. There is no re-transcription and no "Re-transcribe" action.
- **A6 [Q6 default]:** Only `ready` lessons are saved.
- **A7 [Q7 default]:**
  - Saved video copies are kept indefinitely, and there is no delete UI.
  - A save failure is silent; it is only logged.
  - The video is copied because the `file_picker` cache copy is temporary: the OS can purge iOS `tmp/` and Android `cache/`, and ADR-0002 plans to clear it.
- **A8 [Q2 default]:**
  - Home groups saved lessons by the local day they were saved. Each lesson shows its title and its own words.
  - Words are not deduplicated across lessons. "Learned" means the vocabulary of a saved lesson.
  - Reopening a lesson does not move it to a new day.
- **A9:** The DB is not encrypted. Lesson content is not sensitive, and no secrets are stored.
- **A10:** The saved display name is `ImportedClip.name`. When the route `extra` is a plain `String` (the deep-link fallback), the name is the file's basename.
- **A11 [Q8 resolved]:** "khung media không cần border" means the dark letterbox/pillarbox backdrop of `FixedAspectVideoFrame`. The chosen treatment is fully transparent, not a subtle tint, and the corners are rounded on the picture.
- **A12 [Q9 resolved]:** "Media button … margin horizontal = 12dp" means the whole control bar's outer horizontal margin from the screen edges, on both players.
- **A13:** Lesson routes:
  - Imports stay at `/clip/lesson`, so back goes to Import, then Home (TASK-005 AC12).
  - Saved lessons open at the top-level `/lesson/:id`, so back goes to Home.

## Open questions
- [x] **Q1 (audio extraction approach):** **Resolved (user, 2026-12-05): FFmpeg**, using `ffmpeg_kit_flutter_new_audio`. It is the LGPL variant of the maintained fork; the original `ffmpeg_kit_flutter` is discontinued, and the `*_gpl` variants are forbidden. The package was checked on pub.dev on 2026-12-05 (v3.0.0, recent release, verified publisher, not discontinued). ADR-0007 documents three consequences: the size increase, the LGPL dynamic-linking and notice obligations, and the iOS 14.0 → 15.0 bump (plus Android API 24).
- [ ] **Q2 (Home layout), default A8:** Is "saved lessons grouped by day, each with its new words, tap to reopen" (FR15) what the PO wants? The alternatives are:
  - (b) a separate "Recent clips" row above the words-by-day list;
  - (c) words-by-day as in TASK-005, where tapping a word opens its clip.

  Should words that appear in several lessons be deduplicated? Owner: PO.
- [ ] **Q3 (progress semantics), default A3:** Is a real percentage **only during upload**, with labelled indeterminate stages otherwise, acceptable? Or does the PO want one overall 0–100 % bar? That would need estimated or simulated progress for the server and LLM stages. Owner: PO.
- [ ] **Q4 (cache key), default A4:** Is the partial-content fingerprint acceptable? A full-file SHA-256 would take about 1–3 s for a 200 MB file on a phone. Owner: principal developer.
- [ ] **Q5 (re-import), default A5:** When the same clip is imported again, should the app always reuse the saved lesson, or offer a choice between "Use saved lesson" and "Transcribe again"? Owner: PO.
- [ ] **Q6 (partial results), default A6:** Should a transcript whose lesson call failed (`lessonFailure`) be saved, so a later "Try again" does not upload again? Owner: PO / principal developer.
- [ ] **Q7 (storage), default A7:** Is it OK to keep a private copy of every studied video (up to 200 MB each, kept until uninstall, no delete UI)? Should the copies be excluded from iCloud backup? Is a "delete lesson" action needed now? Owner: PO.
- [x] **Q8 (which "border"):** **Resolved (user, 2026-12-05):** it is the letterbox/pillarbox dark backdrop inside `FixedAspectVideoFrame`, not the control bar's 1 dp outline. Treatment: fully transparent (FR20). (The coordinator's message labelled this answer "Q9".)
- [x] **Q9 (which "media button"):** **Resolved (user, 2026-12-05):** the whole control bar gets a 12 dp horizontal margin from the screen edges; the buttons themselves are not spaced out (FR21). (The coordinator's message labelled this answer "Q8".)
- [ ] **Q10 (performance target):** After the baseline (plan item 2), confirm the NFR2 target (≥ 3× faster `transcribing`) or give a concrete goal, such as "≤ 10 s for a 3-minute clip on Wi-Fi". Owner: PO.
- [x] **Q11 (tests):** **Resolved (user, 2026-12-05): no new automated tests.** The existing suite must compile and pass with reference-only fixes (NFR10). Acceptance is checked by code review and the manual verification pass (plan item 17).
- [ ] **Q12 (design, non-blocking):** There is no mock-up for the progress stages or the Home saved-lesson entries. Implementation follows "Design" above, and screenshots from the manual pass are used for sign-off. Owner: PO.
