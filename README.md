<p align="right"><strong>English</strong> · <a href="README.lv.md">Latviski</a></p>

<p align="center">
  <img src="docs/assets/balss-icon.png" width="168" alt="Balss app icon">
</p>

<h1 align="center">Balss</h1>

<p align="center"><strong>Private multilingual dictation for macOS.</strong></p>

<p align="center">
  Hold your dictation key, speak naturally, release, and keep typing.<br>
  Balss chooses from the languages you monitor and learns only the corrections you save.
</p>

<p align="center">
  <img alt="macOS 14+" src="https://img.shields.io/badge/macOS-14%2B-111827?logo=apple">
  <img alt="Apple Silicon" src="https://img.shields.io/badge/Apple%20Silicon-required-2563EB">
  <img alt="On device" src="https://img.shields.io/badge/transcription-on--device-0F766E">
  <a href="LICENSE"><img alt="MIT license" src="https://img.shields.io/badge/license-MIT-F59E0B"></a>
  <a href="https://buymeacoffee.com/aivars_meijers"><img alt="Buy Aivars a coffee" src="https://img.shields.io/badge/Buy%20me%20a%20coffee-support-FFDD00?logo=buymeacoffee&logoColor=000000"></a>
</p>

## The problem Balss solves

macOS Dictation is a good built-in choice for one language and occasional
dictation. It can be configured for multiple languages, but Apple documents
switching between them from the language control beside the cursor or with the
Globe key. That friction becomes noticeable when a conversation, message, or
workday regularly moves between English, Latvian, and other languages.

Balss is built for that multilingual loop. You choose a small set of languages
to monitor; Balss detects each utterance within that set and gives a modest
preference to the language you used last. You can also save an explicit
per-language correction for a name or phrase that is repeatedly misheard.

| | macOS Dictation | Balss |
|---|---|---|
| Multiple languages | Select and switch languages as needed | Automatically chooses within your monitored set |
| Short follow-up sentences | No Balss-style session policy | Uses the last successful language as a gentle tie-breaker |
| Recurring names and terms | Correct the current text or use system text tools | Save a transparent per-language correction |
| Processing | Apple says this can depend on the language and use case | Speech transcription stays on the Mac after model download |
| Configuration | Managed by macOS | Plain local JSON files you can inspect and back up |

Balss is not meant to replace every feature of Apple Dictation. Apple offers
excellent system integration, dictation commands, emoji, and formatting. Balss
is the focused alternative when automatic language choice, explicit local
personalization, and inspectable behavior matter more.

See [Apple's Dictation guide](https://support.apple.com/guide/mac-help/mh40584/mac)
for the current built-in behavior.

## What it does

- Monitors any selection from Whisper's 99 supported language codes
- Detects the spoken language per utterance when more than one is monitored
- Favors the last-used language only when competing results are close
- Learns corrections you explicitly save, scoped by language
- Lets you record the physical key you want to use for dictation
- Keeps the last ten dictations in memory for focus-safe recovery and copying
- Runs WhisperKit and Core ML locally; no account or cloud transcript history
- Stores operational logs without transcript text by default
- Installs as a real `Balss.app`, discoverable from Finder and Spotlight

English is the safe first default. Latvian is supported, but it is not silently
enabled; setup asks which languages Balss should monitor.

## Download a GitHub release

[GitHub Releases](https://github.com/aivars/balss-dictation/releases/latest)
contains a versioned Apple Silicon app zip and its SHA-256 checksum. These
community preview builds are tested by GitHub Actions, but are currently ad-hoc
signed rather than Developer ID-signed and notarized. macOS may require
control-clicking **Balss.app** and choosing **Open** on first launch, and a new
build can require permissions again.

For the most transparent installation—or whenever a release build is blocked
by macOS—build from source below.

## Install from source

Requirements: macOS 14 or newer, Apple Silicon, Xcode/Swift, approximately
627 MB for the recommended multilingual model, and Microphone plus
Accessibility permissions.

```sh
git clone https://github.com/aivars/balss-dictation.git balss
cd balss
scripts/install-app.sh --setup
```

This builds and ad-hoc signs `Balss.app`, installs it in `/Applications` (or
`~/Applications` when needed), registers it with Launch Services and Spotlight,
asks which languages to monitor, and opens the app.

The first launch downloads the model and may take several minutes while macOS
prepares it for the Neural Engine. The menu-bar waveform appears first and
shows that preparation is in progress.

Balss defaults to Argmax's compressed 626 MB Large v3 Turbo model. On the
private English/Latvian benchmark used during development, it matched the
larger model's combined word error rate, improved Latvian, and transcribed the
same audio in about half the time. The 1.62 GB variant remains selectable for
comparison and English-heavy workflows.

> Ad-hoc signatures are suitable for a local source build, but rebuilding can
> make macOS request permissions again. A Developer ID-signed and notarized
> release is future packaging work, not a claim this repository currently
> makes.

## Launch and dictate

1. Press <kbd>Command</kbd>–<kbd>Space</kbd>, type **Balss**, and open the app.
2. Look for the waveform in the menu bar; Balss has no Dock window while it runs.
3. Focus any editable text field.
4. Hold your configured dictation key (<kbd>fn</kbd> by default), speak, and release.
5. Balss inserts the transcript at the cursor.

Balss remembers the focused field from the start of recording. If focus changes
while a long transcription is processing, Balss does not type into the new
location. The menu reports that the dictation is ready to copy instead.

If Balss cannot start after a Finder or Spotlight launch, it now shows a visible
alert and opens the relevant System Settings pane instead of silently exiting.

To start it automatically at login:

```sh
~/.local/bin/balss install --launch-at-login
```

## Recent dictations

The menu keeps **Copy last dictation — ready** visible without exposing the
transcript itself. Up to nine older entries sit behind **Earlier dictations**.
Opening that submenu intentionally reveals a short, single-line text preview,
plus language and time, so you can recognize the result you need without making
the menu excessively wide. Selecting an entry copies its complete text;
**Clear dictation history** removes everything immediately.

The ten-entry recovery buffer exists only in memory and disappears when Balss
quits. Text reaches the shared macOS clipboard only when you explicitly choose
a copy action. Other applications and clipboard managers may read or retain
anything placed there.

## Dictation key

Open the menu-bar waveform and choose **Dictation key**. The short preset list
contains Fn, Right Shift, Right Option, and Right Control. For anything else,
choose **Record another key…** and press the physical key you want to use. The
change applies immediately and is stored in `~/.config/balss/hotkey.json`.

A recorded non-modifier key is reserved globally while Balss runs, so it starts
dictation instead of typing into the focused app. Press Escape to cancel the key
recorder.

For an external keyboard with programmable buttons, mapping a button to F18 and
then recording it in Balss remains a reliable option: F18 has clean press/release
events and rarely conflicts with macOS or applications. Fn remains the default
for built-in Mac keyboards.

## Languages

`balss setup` asks for comma-separated Whisper/ISO language codes such as
`en,lv,de`. Pressing Return keeps the selection shown in brackets. The menu-bar
**Monitored languages** submenu changes the set later; at least one language
must remain selected.

```sh
balss --languages en,lv,de
balss setup --languages en,lv,de
```

With one monitored language, Balss skips language detection and transcribes
directly in that language. With multiple languages, it runs a lightweight
language-token check, ranks only the languages you monitor, and then transcribes
the utterance once in the selected language. The last successfully used
language gets a modest preference when the detection scores are close, while a
clear switch still wins. This keeps repeated English dictation fast without
requiring you to disable Latvian for the occasional Latvian sentence.

Preferences are stored at `~/.config/balss/languages.json`.

## Personal corrections

Balss does not continuously record you or retrain an acoustic model. It learns
only corrections you explicitly save.

For a recurring transcription error:

1. Dictate normally.
2. Open the menu-bar waveform.
3. Choose **Correct last dictation…**
4. Shorten **Misheard** to the recurring wrong word or phrase.
5. Enter the desired spelling and choose **Learn**.

The replacement is applied deterministically after transcription. Corrections
live in `~/.config/balss/corrections.json`; **Open corrections file…** lets you
inspect or back them up.

Decoder vocabulary hints are temporarily disabled. The prompt path in the
currently pinned WhisperKit 0.18 dependency can return an empty transcript when
any hint is present. Existing vocabulary records remain in the JSON file for a
future, benchmarked implementation, but Balss does not send them to the model.

This is intentionally smaller and more private than services that personalize
from cloud history or screen context. It helps with recurring vocabulary; it
does not claim to be personalized voice-model training.

## Privacy

- Audio is processed locally after the initial model download.
- The last ten transcripts are held only in process memory and are never
  written to disk; they disappear when Balss quits or history is cleared.
- Transcript text enters the shared macOS clipboard only through an explicit
  copy action.
- Completion logs contain duration and character count, not dictated text.
- Logs live under `~/Library/Logs/Balss/` with private permissions.
- `--echo-transcripts` explicitly prints sensitive text to stderr.
- `--dump-wav` explicitly keeps only the latest capture at
  `~/Library/Caches/Balss/balss-last.wav`.
- `balss benchmark` is a separate opt-in development workflow; its private
  reports intentionally retain reference and recognized transcript text.

On first Balss launch, existing language and correction JSON files from the old
Parrot paths are copied to Balss paths; the originals remain as a reversible
backup. A previously downloaded large model is reused in place instead of
being copied or downloaded again.

## CLI and development

```sh
balss models list
balss models download whisper-large-v3-626mb
balss models download whisper-large-v3-turbo
balss benchmark .balss-benchmark/manifest.json --model whisper-large-v3-626mb
balss doctor
balss --no-overlay

swift build --product balss
swift test
scripts/build-app.sh                 # dist/Balss.app
scripts/generate-icons.sh            # rebuild packaging/Balss.icns
```

The Swift package now has a deliberate distribution boundary:

- `BalssCore` is the reusable MIT-licensed dictation library: audio capture,
  hotkeys, transcription, language routing, corrections, history, privacy,
  and text insertion.
- `BalssCommunity` is the fully functional MIT-licensed menu-bar and CLI app
  built by this repository as the `balss` executable.

This boundary keeps future UI or distribution experiments separate from the
dictation engine. The current focus remains the complete GitHub community app,
which can be downloaded or compiled and used without a purchase.

See [the architecture notes](docs/architecture.md) for implementation details
and [the benchmark guide](docs/benchmarking.md) for private English/Latvian
model comparisons. Maintainer steps for versioned GitHub builds are in the
[release guide](docs/releasing.md).

## Roadmap

- Benchmark Parakeet TDT v3 through FluidAudio against Whisper for real
  English/Latvian speech before offering it as a faster optional engine
- Improve first-run guidance and permission recovery for GitHub installs
- Keep GitHub Releases repeatable, versioned, checksummed, and tested
- Evaluate Developer ID signing and notarization only when broader distribution
  becomes a current goal

These are investigation targets, not shipped features. Recognition-engine work
will be chosen from measured bilingual accuracy and latency rather than model
marketing alone.

## Support the project

Balss remains free and open source. If it saves you time, you can
[buy Aivars a coffee](https://buymeacoffee.com/aivars_meijers). GitHub also
shows this link through the repository's **Sponsor** button.

## Origins and related work

Balss began as a fork of [digimata/parrot](https://github.com/digimata/parrot).
Its language-refinement safeguards and startup research also exchange ideas
with [Karniej/ara-parrot](https://github.com/Karniej/ara-parrot). Both are
credited because healthy open source work should make the direction of shared
ideas visible.

The warm-cache startup path and disabled duplicate Core ML prewarm pass were
adapted from Ara's measured work. Balss retains its distinct focus on monitored
language switching, last-language context, explicit local corrections, and
bilingual documentation.

The wider review also learned from
[FernandoGomes83/parrot](https://github.com/FernandoGomes83/parrot)'s FluidAudio
experiment and [Wordhand](https://github.com/ValyouHustlin/wordhand)'s notes on
stable local signing and Spotlight registration. They inform the roadmap and
packaging choices; no code was copied from either project.

Balss is Latvian for “voice.” The project is available under the
[MIT License](LICENSE).
