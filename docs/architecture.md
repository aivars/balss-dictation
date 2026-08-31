# Architecture

## Product boundary

Balss is a macOS menu-bar app backed by a reusable SwiftPM library and a
community executable. Hold the configured dictation key, speak, and release;
the result is inserted at the focused cursor.

The fork keeps transcription on-device and adds two bounded forms of
personalization:

1. Language continuity: the last successful language receives a modest prior
   on the next dictation.
2. Explicit corrections: user-approved phrase replacements are persisted and
   applied deterministically after transcription.

Balss does not observe subsequent keyboard edits, retain audio, persist
transcript history, or train a personalized acoustic model by default. It keeps
only the ten newest transcripts in process memory for recovery. The explicit
`--echo-transcripts`, `--dump-wav`, and separate `balss benchmark` workflow are
the only disk/log retention paths.

## Package shape

`Package.swift` defines:

- `BalssCore`: the public MIT library containing the reusable dictation engine
  and macOS integration
- `balss`: the executable product built from the `BalssCommunity` target
- `BalssCoreTests`: focused coverage of the reusable library boundary
- `BalssCommunityTests`: executable, migration, benchmark, and integration coverage

The source boundary is explicit:

```text
Sources/BalssCore/
  Audio/              microphone capture and WAV debugging
  Input/              configurable global hotkey and text injection
  Languages/          catalog, preferences, and selection policy
  Models/             transcription model registry
  Personalization/    explicit correction persistence and application
  Privacy/            redacted logging and restricted user file storage
  Transcription/      protocol and WhisperKit implementation

Sources/BalssCommunity/
  Benchmark/          private manifests, WER/CER scoring, and model reports
  UI/                 menu bar and recording overlay
  Balss.swift         CLI parsing and lifecycle wiring
  Doctor.swift        permission and environment diagnostics
  Setup.swift         community first-run setup
  Install.swift       local app and launch-at-login integration

Tests/BalssCoreTests/
Tests/BalssCommunityTests/
```

`BalssCore` deliberately contains no paywall, trial counter, receipt handling,
store analytics, or App Store onboarding. The community executable remains a
complete, unrestricted application. A separately distributed App Store shell
can import the library and add those commercial surfaces without forking the
transcription engine.

Both targets in this repository are MIT licensed. A future proprietary shell
must preserve the notices for BalssCore and its dependencies, while the public
core and community application continue independently.

## Runtime flow

1. `Run` checks permissions and loads language and hotkey preferences.
2. `CorrectionStore` loads local correction pairs.
3. `WhisperKitTranscriber` warms the selected model. The default is Argmax's
   compressed 626 MB Large v3 Turbo variant; the larger Turbo model remains an
   explicit option for benchmark comparison and English-heavy use.
4. `HotkeyMonitor` emits press and release edges for the configured physical
   dictation key and reserves recorded non-modifier keys from other apps. A
   `FocusedTextTarget` snapshots the frontmost application and focused
   accessibility element on the press edge.
5. `AudioCapture` records 16 kHz mono floating-point samples while held.
6. On release, the transcriber chooses a language and returns a `Transcript`
   containing text plus its language code.
7. `CorrectionStore` applies corrections for that language.
8. `DictationHistory` records the result in its ten-entry in-memory buffer.
9. If the original text target still owns focus, `TextInjector` inserts the
   result. Otherwise Balss leaves the new focus untouched and exposes copy
   actions in the menu.
10. The language and correction state are persisted for future dictations;
   completion logs retain timing and character count, not transcript text.

## Language selection

The multilingual model can represent all 99 Whisper language tokens. `balss
setup` asks the user to choose a monitored subset. A fresh non-interactive
configuration falls back to English only.

- One monitored language: force that language and skip detection.
- Multiple languages: run Whisper's lightweight language-token detector, rank
  its log probabilities only across the monitored set, and perform one full
  transcription pass in the selected language.
- A language outside the monitored set cannot win. Balss instead selects the
  strongest monitored language from the detector's complete probability map.
- The previously used language receives a small score bias. This favors the
  common case of many consecutive sentences in one language without blocking a
  clear switch.
- If the fast detector or its forced transcription fails, Balss falls back to
  the older automatic decoder plus conservative refinement path. A failed or
  empty refinement never replaces a usable automatic transcript.

`LanguagePolicy.lastLanguageBias` is intentionally modest. It resolves close
cases without preventing an obvious language switch.

## Explicit correction learning

The menu's **Correct last dictation…** action records:

```text
language + misheard phrase -> desired phrase
```

`CorrectionStore` persists these entries atomically in
`~/.config/balss/corrections.json`.

At inference time:

- Saved replacements are applied case-insensitively at phrase boundaries after
  transcription.
- Longer matches win, and placeholders prevent one replacement from cascading
  into another.
- Saving the same language and misheard phrase updates the existing correction.

Vocabulary records from earlier versions remain readable and are preserved on
write, but are not currently sent to the decoder. A real-model regression test
showed that non-empty `promptTokens` can make the pinned WhisperKit 0.18 decoder
return an empty transcript. Retesting Argmax OSS 1.0 with prompt encoding copied
from its official CLI produced the same empty result. The menu therefore
exposes only deterministic corrections until a replacement dependency path
passes the same benchmark.

## Persistence

```text
~/.config/balss/languages.json    monitored and last-used languages
~/.config/balss/hotkey.json       selected or recorded physical dictation key
~/.config/balss/corrections.json explicit personal corrections
~/Library/Logs/Balss/             transcript-free operational logs
~/Library/Caches/Balss/           opt-in latest debug recording
```

WhisperKit model downloads use:

```text
~/Library/Application Support/Balss
```

Application Support is outside the `~/Documents` privacy boundary that prevents
a LaunchAgent from reading WhisperKit's default cache location.

The opt-in benchmark command reads a user-created manifest and audio dataset.
Its default output lives in the git-ignored `.balss-benchmark/` directory with
private permissions. Reports contain reference and recognized transcript text.

## UI and process model

`scripts/build-app.sh` wraps the executable in an `LSUIElement` app bundle with
the stable bundle identifier `com.aivars.balss`. The process uses
`NSApplication` activation policy `.accessory`, so there is no Dock icon or
main settings window after startup. Finder/Spotlight launch failures use a
temporary regular activation policy to make their remediation alert visible.

`MenuBarController` owns:

- daemon state
- selected model
- last language
- monitored-language checkboxes
- preset selection and native physical-key recording
- correction capture and correction-file access
- a content-free **Copy last dictation** action and an explicitly opened submenu
  with bounded text previews for up to nine earlier in-memory dictations
- quit

`RecordingOverlay` is a borderless, click-through panel used for recording and
transcribing feedback.

## Permissions

- Microphone: audio capture
- Accessibility: global hotkey observation and cursor text injection

`balss setup` requests them, while `balss doctor` reports their current state.
The installed app receives its own macOS privacy grants; CLI development runs
may instead use the terminal's grant. Launch-at-login points to the executable
inside the installed app bundle.

## Privacy boundary

Normal dictation, benchmarking, and correction application are local.
Corrections contain only
the phrases the user explicitly submits. The newest ten transcripts live only
in process memory. The top-level menu does not expose transcript text; opening
the history submenu reveals bounded, single-line previews so entries can be
recognized. Explicit copy actions place text on the shared system clipboard,
where other applications or clipboard managers may retain it. Completion logs
contain duration and character count, live inside a `0700` user directory, and
are `0600` files.
Balss does not, by default:

- upload audio or corrections
- inspect nearby screen text
- monitor how inserted text is edited
- persist a transcript history or retain a transcript log
- retain recorded audio
- automatically contribute training data

Those exclusions keep learning understandable and reversible, at the cost of
less adaptation than a cloud dictation service. `--echo-transcripts` and
`--dump-wav` opt into daemon retention paths explicitly; the LaunchAgent uses
neither. `balss benchmark` is a separate explicit workflow whose reports retain
reference and recognized text for comparison. `balss doctor` reports legacy
`/tmp` artifacts without deleting them.

## Verification

The automated tests cover:

- all supported language codes and language-list parsing
- last-language selection and monitored fallbacks
- correction validation, persistence, language scoping, boundaries, and update
  behavior
- compatibility with correction files that contain preserved vocabulary records
- transcript redaction plus private log and debug-audio permissions
- transcript sanitization
- hotkey migration, physical-key persistence, modifier edges, and key reservation
- bounded newest-first dictation history, metadata, clearing, and empty-result handling
- Unicode-aware benchmark WER/CER, manifest validation, aggregate weighting,
  report permissions, and optional model registration

Microphone routing, macOS permissions, model download, real speech quality, and
text injection require manual validation on Apple Silicon hardware.
