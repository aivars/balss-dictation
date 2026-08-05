#!/usr/bin/env bash

set -euo pipefail

IDENTITY_NAME="Balss Local Development"
KEYCHAIN="$(
    security default-keychain -d user | \
        /usr/bin/sed -E 's/^[[:space:]]*"([^"]+)"[[:space:]]*$/\1/'
)"

if security find-identity -p codesigning -v | \
    /usr/bin/grep -Fq "\"$IDENTITY_NAME\""
then
    printf '✓ %s already exists in %s\n' "$IDENTITY_NAME" "$KEYCHAIN"
    exit 0
fi

TEMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/balss-signing.XXXXXX")"
trap 'rm -rf "$TEMP_DIR"' EXIT
umask 077

PRIVATE_KEY="$TEMP_DIR/balss-local-signing.key"
CERTIFICATE="$TEMP_DIR/balss-local-signing.crt"

/usr/bin/openssl genrsa \
    -out "$PRIVATE_KEY" \
    3072

/usr/bin/openssl req \
    -new \
    -x509 \
    -sha256 \
    -days 3650 \
    -key "$PRIVATE_KEY" \
    -subj "/CN=$IDENTITY_NAME/O=Balss Local Development" \
    -addext "basicConstraints=critical,CA:TRUE" \
    -addext "keyUsage=critical,digitalSignature,keyCertSign" \
    -addext "extendedKeyUsage=codeSigning" \
    -addext "subjectKeyIdentifier=hash" \
    -out "$CERTIFICATE"

security import "$PRIVATE_KEY" \
    -k "$KEYCHAIN" \
    -t priv \
    -f openssl \
    -T /usr/bin/codesign \
    -T /usr/bin/security

security import "$CERTIFICATE" \
    -k "$KEYCHAIN" \
    -t cert \
    -f pemseq

security add-trusted-cert \
    -r trustRoot \
    -p codeSign \
    -k "$KEYCHAIN" \
    "$CERTIFICATE"

if ! security find-identity -p codesigning -v | \
    /usr/bin/grep -Fq "\"$IDENTITY_NAME\""
then
    printf 'The certificate was imported but is not a valid code-signing identity.\n' >&2
    printf 'Open Keychain Access and set %s to Always Trust for Code Signing.\n' "$IDENTITY_NAME" >&2
    exit 1
fi

printf '✓ created persistent code-signing identity: %s\n' "$IDENTITY_NAME"
printf '  keychain: %s\n' "$KEYCHAIN"
printf '  valid for local Balss development for 10 years\n'
