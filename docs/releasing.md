# Releasing Balss on GitHub

Balss uses semantic versions and publishes Apple Silicon builds through
`.github/workflows/release.yml`.

## Prepare a release

1. Update `VERSION` to the intended `MAJOR.MINOR.PATCH` value.
2. Confirm `master` is clean and up to date.
3. Run `swift test` and `scripts/build-app.sh`.
4. Commit and push the release-ready changes.
5. Create and push an annotated tag matching `v$(cat VERSION)`.

The workflow rejects a tag that does not match `VERSION`. It runs the tests,
builds `Balss.app`, packages a versioned zip, generates a SHA-256 checksum, and
creates the GitHub Release with generated notes. A manually dispatched workflow
builds and retains the same artifacts without publishing a Release.

## Current signing status

GitHub builds are ad-hoc signed with the hardened runtime. They are useful for
testing, but they are not Developer ID-signed or notarized. macOS may require a
control-click → **Open** on first launch and can treat a rebuilt app as a new
privacy identity.

Do not describe a release as notarized until the downloaded zip has been
checked with all of the following:

```sh
codesign --verify --deep --strict Balss.app
spctl --assess --type execute --verbose Balss.app
xcrun stapler validate Balss.app
```
