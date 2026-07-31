# Architecture

## Product boundary

Parrot is a macOS menu-bar daemon packaged as one SwiftPM executable. Hold
`fn`, speak, and release; the result is inserted at the focused cursor.

The fork keeps transcription on-device and adds two bounded forms of
personalization:

1. Language continuity: the last successful language receives a modest prior
   on the next dictation.
2. Explicit corrections: user-approved phrase replacements are persisted and
   their desired spellings are supplied to Whisper as decoding hints.

Parrot does not observe subsequent keyboard edits, retain audio, keep transcript
history, or train a personalized acoustic model.

## Package shape

`Package.swift` defines:

- `parrot`: the executable containing the daemon and AppKit UI
- `parrotTests`: Swift Testing coverage for language and correction policy

Feature folders remain inside one executable target:

```text
Sources/parrot/
  Audio/              microphone capture and WAV debugging
  Input/              global fn monitor and text injection
  Languages/          catalog, preferences, and selection policy
  Models/             transcription model registry
  Personalization/    explicit correction persistence and application
  Transcription/      protocol and WhisperKit implementation
  UI/                 menu bar and recording overlay
  Parrot.swift        CLI parsing and lifecycle wiring
```

## Runtime flow

1. `Run` checks permissions and loads language preferences.
2. `CorrectionStore` loads local correction pairs.
3. `WhisperKitTranscriber` receives the correction vocabulary as prompt hints
   and warms the selected model.
4. `HotkeyMonitor` emits press and release edges for `fn`.
5. `AudioCapture` records 16 kHz mono floating-point samples while held.
6. On release, the transcriber chooses a language and returns a `Transcript`
   containing text plus its language code.
7. `CorrectionStore` applies corrections for that language.
8. `TextInjector` inserts the resulting text at the current cursor.
9. The language and correction state are persisted for future dictations.

## Language selection

The multilingual model can represent all 99 Whisper language tokens. `parrot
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
  that can rank the monitored set, so Parrot avoids that redundant encoder pass.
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
`~/.config/parrot/corrections.json`.

At inference time:

- Desired phrases for currently monitored languages are tokenized and passed
  through `DecodingOptions.promptTokens`.
- Saved replacements are applied case-insensitively at phrase boundaries after
  transcription.
- Longer matches win, and placeholders prevent one replacement from cascading
  into another.
- Saving the same language and misheard phrase updates the existing correction.

The prompt-hint layer can improve Whisper's choice of uncommon names. The
post-transcription replacement supplies deterministic behavior when recognition
still returns the known wrong phrase.

## Persistence

```text
~/.config/parrot/languages.json    monitored and last-used languages
~/.config/parrot/corrections.json explicit personal corrections
```

WhisperKit model downloads use:

```text
~/Library/Application Support/parrot
```

Application Support is outside the `~/Documents` privacy boundary that prevents
a LaunchAgent from reading WhisperKit's default cache location.

## UI and process model

The executable creates `NSApplication` with activation policy `.accessory`.
There is no dock icon or main settings window.

`MenuBarController` owns:

- daemon state
- selected model
- last language
- monitored-language checkboxes
- correction capture and correction-file access
- quit

`RecordingOverlay` is a borderless, click-through panel used for recording and
transcribing feedback.

## Permissions

- Microphone: audio capture
- Accessibility: global hotkey observation and cursor text injection

`parrot setup` requests them, while `parrot doctor` reports their current state.
When launched from a terminal, macOS associates permissions with that terminal.
Launch-at-login uses the installed executable through a LaunchAgent.

## Privacy boundary

Transcription and correction application are local. Corrections contain only
the phrases the user explicitly submits. Parrot does not:

- upload audio or corrections
- inspect nearby screen text
- monitor how inserted text is edited
- retain a transcript log
- automatically contribute training data

Those exclusions keep learning understandable and reversible, at the cost of
less adaptation than a cloud dictation service.

## Verification

The automated tests cover:

- all supported language codes and language-list parsing
- last-language selection and monitored fallbacks
- correction validation, persistence, language scoping, boundaries, and update
  behavior
- transcript sanitization

Microphone routing, macOS permissions, model download, real speech quality, and
text injection require manual validation on Apple Silicon hardware.
