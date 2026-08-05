# Architecture

## Product boundary

Balss is a macOS menu-bar app backed by one SwiftPM executable. Hold the
configured dictation key, speak, and release; the result is inserted at the
focused cursor.

The fork keeps transcription on-device and adds two bounded forms of
personalization:

1. Language continuity: the last successful language receives a modest prior
   on the next dictation.
2. Explicit corrections: user-approved phrase replacements are persisted and
   their desired spellings are supplied to Whisper as decoding hints.

Balss does not observe subsequent keyboard edits, retain audio, keep transcript
history, or train a personalized acoustic model by default. The explicit
`--echo-transcripts` and `--dump-wav` diagnostics are the only retention paths.

## Package shape

`Package.swift` defines:

- `balss`: the executable product containing the daemon and AppKit UI
- `parrot`: the retained internal Swift target/module name for upstream comparison
- `parrotTests`: Swift Testing coverage for language and correction policy

Feature folders remain inside one executable target:

```text
Sources/parrot/
  Audio/              microphone capture and WAV debugging
  Input/              configurable global hotkey and text injection
  Languages/          catalog, preferences, and selection policy
  Models/             transcription model registry
  Personalization/    explicit correction persistence and application
  Privacy/            redacted logging and restricted user file storage
  Transcription/      protocol and WhisperKit implementation
  UI/                 menu bar and recording overlay
  Parrot.swift        CLI parsing and lifecycle wiring
```

## Runtime flow

1. `Run` checks permissions and loads language and hotkey preferences.
2. `CorrectionStore` loads local correction pairs.
3. `WhisperKitTranscriber` receives the correction vocabulary as prompt hints
   and warms the selected model.
4. `HotkeyMonitor` emits press and release edges for the configured physical
   dictation key and reserves recorded non-modifier keys from other apps.
5. `AudioCapture` records 16 kHz mono floating-point samples while held.
6. On release, the transcriber chooses a language and returns a `Transcript`
   containing text plus its language code.
7. `CorrectionStore` applies corrections for that language.
8. `TextInjector` inserts the resulting text at the current cursor.
9. The language and correction state are persisted for future dictations;
   completion logs retain timing and character count, not transcript text.

## Language selection

The multilingual model can represent all 99 Whisper language tokens. `balss
setup` asks the user to choose a monitored subset. A fresh non-interactive
configuration falls back to English only.

- One monitored language: force that language and skip detection.
- Multiple languages: run Whisper language detection.
- Same result as the previous dictation: accept the automatic pass.
- Different monitored result: compare it with a forced pass in the previous
  language using duration-weighted segment log probabilities.
- Result outside the monitored set: transcribe again in the previous language,
  or the first monitored language when there is no session history. WhisperKit's
  standalone detector currently exposes only its top result, not a distribution
  that can rank the monitored set, so Balss avoids that redundant encoder pass.
- A failed or empty refinement never replaces the automatic transcript, and
  tied multi-window language results resolve to the earliest window.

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

- An automatic pass receives global hints plus desired phrases for every
  monitored language. A pinned pass receives global hints plus only that
  language's phrases.
- Global hints come first and corrections within each language are newest
  first. The combined list is capped at 64 entries and trimmed from the
  lowest-priority end to WhisperKit's 111-token decoder-prompt limit before it
  is passed through `DecodingOptions.promptTokens`.
- Saved replacements are applied case-insensitively at phrase boundaries after
  transcription.
- Longer matches win, and placeholders prevent one replacement from cascading
  into another.
- Saving the same language and misheard phrase updates the existing correction.

The prompt-hint layer can improve Whisper's choice of uncommon names. The
post-transcription replacement supplies deterministic behavior when recognition
still returns the known wrong phrase. A non-empty prompt disables WhisperKit's
prefill cache and can therefore add transcription latency; an empty correction
store passes `nil` and keeps baseline decoding.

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

Transcription and correction application are local. Corrections contain only
the phrases the user explicitly submits. Completion logs contain duration and
character count, live inside a `0700` user directory, and are `0600` files.
Balss does not, by default:

- upload audio or corrections
- inspect nearby screen text
- monitor how inserted text is edited
- retain a transcript log
- retain recorded audio
- automatically contribute training data

Those exclusions keep learning understandable and reversible, at the cost of
less adaptation than a cloud dictation service. `--echo-transcripts` and
`--dump-wav` opt into the two retention paths explicitly; the LaunchAgent uses
neither. `balss doctor` reports legacy `/tmp` artifacts without deleting them.

## Verification

The automated tests cover:

- all supported language codes and language-list parsing
- last-language selection and monitored fallbacks
- correction validation, persistence, language scoping, boundaries, and update
  behavior
- decoder-hint language scoping, priority preservation, and token bounds
- transcript redaction plus private log and debug-audio permissions
- transcript sanitization
- hotkey migration, physical-key persistence, modifier edges, and key reservation

Microphone routing, macOS permissions, model download, real speech quality, and
text injection require manual validation on Apple Silicon hardware.
