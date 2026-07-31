# Parrot — multilingual personalization fork

An experimental fork of [digimata/parrot](https://github.com/digimata/parrot):
minimal push-to-talk dictation for macOS, with automatic language selection and
local correction learning.

Hold `fn`, speak, and release. Parrot transcribes on-device and inserts the text
at the cursor.

## What this fork adds

- Monitored-language selection during first-run setup
- Selection from all 99 languages supported by multilingual Whisper
- A small preference for the language used by the previous dictation
- Per-language personal corrections
- Corrected vocabulary fed back into Whisper as decoding hints
- Model storage under Application Support so launch-at-login does not require
  access to `~/Documents`
- Transcript-free operational logs and private debug-audio storage by default

This is a development fork, not an official Parrot release. The upstream
installer installs upstream Parrot and does **not** contain these features.

## Requirements

- macOS 14 or newer
- Apple Silicon
- Swift toolchain/Xcode capable of building the package
- Approximately 1.62 GB for Whisper Large v3 Turbo
- Microphone and Accessibility permissions

Transcription uses WhisperKit and Core ML. Audio does not leave the Mac.

## Install this fork

```sh
git clone https://github.com/aivars/parrot.git
cd parrot
swift build -c release
sudo install -m 755 .build/release/parrot /usr/local/bin/parrot

parrot setup
parrot
```

The first run downloads and prepares the multilingual model. Model files are
stored below `~/Library/Application Support/parrot`.

To start Parrot automatically:

```sh
parrot install --launch-at-login
```

Existing launch-at-login users should run that command again after updating.
It moves future logs out of `/tmp` and into Parrot's private user log directory.
`parrot doctor` reports any old transcript or audio files that remain in
`/tmp`; it never deletes them automatically.

## Dictation

1. Start `parrot`.
2. Focus any editable text field.
3. Hold `fn`, speak, and release.
4. Parrot inserts the transcript at the cursor.

The menu-bar bird shows the current state, last detected language, monitored
languages, and personalization actions.

## Languages

`parrot setup` asks which languages to monitor. Enter comma-separated language
codes such as `en,lv,de`; pressing Return keeps the selection shown in brackets.
English is the fallback for a fresh non-interactive setup.

Use **Monitored languages** in the menu bar to change the selection later. At
least one language must remain selected.

You can also set the list from the command line:

```sh
parrot --languages en,lv,de
parrot setup --languages en,lv,de
```

With one monitored language, Parrot skips language detection and transcribes
directly in that language. With multiple languages, it detects each dictation.
If two candidates are close, the last successfully used language gets a modest
preference; a clearly stronger candidate still wins.

Language preferences are stored at:

```text
~/.config/parrot/languages.json
```

## Personal corrections

Parrot does not retrain Whisper or continuously record your voice. It learns
only corrections you explicitly save:

1. Dictate normally.
2. Open the menu-bar bird.
3. Choose **Correct last dictation…**
4. Shorten **Misheard** to the recurring wrong word or phrase.
5. Enter the desired spelling and choose **Learn**.

Future transcripts in that language receive two improvements:

- The saved wrong phrase is replaced reliably after transcription.
- The desired vocabulary is supplied to Whisper as a recognition hint.

Pinned-language passes receive only global hints plus hints for that language.
Automatic detection receives hints for every monitored language. Global hints
and newer corrections within each language are kept first when the decoder
prompt reaches WhisperKit's 111-token limit. A non-empty recognition prompt
disables WhisperKit's prefill cache, so saved vocabulary can add some
transcription latency; deterministic replacement remains the fallback.

Saving the same misheard phrase again updates its correction. Corrections are
kept locally at:

```text
~/.config/parrot/corrections.json
```

Use **Open corrections file…** to inspect or back it up. Manual edits are read
the next time Parrot starts. No audio or transcript history is stored by
default.

This is deliberately smaller and more private than services that learn from
cloud history, screen context, or shared model training. It improves recurring
names and phrases, but it is not personalized acoustic-model training.

## Privacy and diagnostics

Normal completion logs contain elapsed time and character count, never the
dictated text. LaunchAgent logs live in `~/Library/Logs/parrot/` inside a
`0700` directory; the files are `0600`.

Two explicit debugging flags can retain sensitive content:

- `--echo-transcripts` prints full corrected transcripts to stderr.
- `--dump-wav` keeps only the latest recording at
  `~/Library/Caches/parrot/parrot-last.wav` with private permissions.

Neither flag is added to the LaunchAgent. `parrot doctor` warns if logs or a
debug recording from older versions still exist under `/tmp`, and leaves the
decision to inspect or remove them to you.

## Models

```sh
parrot models list
parrot models download whisper-large-v3-turbo
parrot --model whisper-large-v3-turbo
```

The multilingual model is the default in this fork. English-only models remain
available, but they cannot monitor non-English languages.

## Other commands

```sh
parrot                                 # run in the foreground
parrot setup                           # choose languages and request permissions
parrot doctor                          # check permissions and fn configuration
parrot install --launch-at-login       # install the LaunchAgent
parrot install --uninstall             # remove the LaunchAgent
parrot --no-overlay                    # hide the recording overlay
parrot --echo-transcripts              # print full dictation text (sensitive)
parrot --dump-wav                      # retain latest audio in private cache
```

## Development

```sh
swift build
swift test
.build/debug/parrot run --help
```

The package contains one macOS executable target and a Swift Testing target.
See [docs/architecture.md](docs/architecture.md) for implementation notes.

## Relationship to upstream

This fork keeps `digimata/parrot` configured as the `upstream` Git remote. The
multilingual implementation is being kept separable so an upstream-friendly
version can preserve Parrot's smaller English model as its default.

Language-refinement safeguards incorporate findings from
[Karniej/ara-parrot](https://github.com/Karniej/ara-parrot), which adapted the
original monitored-language policy from this fork and published its validation
notes under the same MIT license.

Parrot is licensed under the MIT License.
