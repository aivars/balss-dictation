# Bilingual transcription benchmarking

Balss includes a local benchmark command so recognition changes can be judged
against the same English and Latvian recordings. It deliberately measures raw
ASR with the reference language fixed. Automatic language routing is a separate
behavior and will get its own benchmark mode.

## Private dataset

Create `.balss-benchmark/manifest.json` and place recordings anywhere inside
that ignored directory. Audio paths are resolved relative to the manifest.

```json
{
  "version": 1,
  "name": "Aivars bilingual dictation",
  "samples": [
    {
      "id": "en-short-01",
      "audioPath": "audio/en-short-01.wav",
      "reference": "This is the exact text that was spoken.",
      "language": "en",
      "tags": ["short", "quiet-room"],
      "externalTranscripts": {
        "Apple Dictation": "This is the exact text that was spoken.",
        "Wispr Flow": "This is the exact text that was spoken."
      }
    },
    {
      "id": "lv-short-01",
      "audioPath": "audio/lv-short-01.wav",
      "reference": "Šis ir precīzs latviski ierunātais teksts.",
      "language": "lv",
      "tags": ["short", "quiet-room"]
    }
  ]
}
```

Do not commit personal audio, references, or reports. The entire
`.balss-benchmark/` directory is ignored and reports are written there with
private filesystem permissions by default.

## Run

```sh
balss benchmark .balss-benchmark/manifest.json \
  --model whisper-large-v3-turbo

balss benchmark .balss-benchmark/manifest.json \
  --model whisper-large-v3-626mb

# Exercise the same monitored-language routing used by the app.
balss benchmark .balss-benchmark/manifest.json \
  --model whisper-large-v3-626mb \
  --production-routing
```

The terminal shows combined and per-language word error rate (WER) and character
error rate (CER). The JSON report also contains per-sample transcripts, timings,
real-time factor, detected language, errors, and any manually supplied external
transcripts. Reports therefore contain sensitive dictated text.

Normalization is Unicode-aware and case-insensitive. WER ignores punctuation;
CER additionally ignores whitespace so it exposes spelling and inflection
errors without double-counting word-boundary mistakes.

The default reference-language mode measures speech recognition without mixing
in routing mistakes. `--production-routing` configures every language found in
the manifest as monitored, preserves session history between samples, and
measures the path users experience in the menu-bar app.

The 626 MB option is the compressed Large v3 Turbo model Argmax currently
recommends for multilingual accuracy, and it is Balss's default. Keep the
larger Turbo result as a comparison: the development dataset showed equal
combined WER, better Latvian accuracy, and substantially lower latency for the
compressed model, while the larger model retained an advantage on short
English speech. Re-run the comparison as the private dataset grows.
