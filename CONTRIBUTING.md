# Contributing to Balss

Balss welcomes focused bug reports, benchmark evidence, documentation fixes,
and pull requests that improve the public dictation core or community app.

## Before opening a pull request

1. Keep speech processing local by default.
2. Do not add transcript, audio, credential, or personal benchmark data to the
   repository.
3. Add or update tests for behavior that can be verified without microphone or
   Accessibility access.
4. Run `swift test` and describe any manual macOS verification you performed.
5. Keep unrelated changes out of the pull request.

## Licensing

Unless explicitly stated otherwise, any contribution intentionally submitted
for inclusion in this repository is provided under the repository's
[MIT License](LICENSE), without additional terms or conditions. Contributors
retain copyright in their contributions.

The public `BalssCore` library and `BalssCommunity` application do not contain
App Store paywalls or purchase enforcement. Store-specific onboarding,
payments, and support surfaces belong to a separate distribution layer.

## Architecture

Read [docs/architecture.md](docs/architecture.md) before changing package
boundaries, persistence, privacy behavior, language routing, or the dictation
lifecycle. Recognition changes should include measured evidence using
[docs/benchmarking.md](docs/benchmarking.md).
