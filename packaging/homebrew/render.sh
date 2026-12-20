#!/bin/sh
# Render the Homebrew formula for a release.
#
# Usage: sh packaging/homebrew/render.sh <version> <linux-zip-sha256> <macos-zip-sha256>

set -eu

if [ "$#" -ne 3 ]; then
    printf 'usage: %s <version> <linux-zip-sha256> <macos-zip-sha256>\n' "$0" >&2
    exit 2
fi

VERSION="$1"
LINUX_SHA256="$2"
MACOS_SHA256="$3"

case "$VERSION" in
    *[!0-9A-Za-z.+-]*)
        printf 'error: invalid version: %s\n' "$VERSION" >&2
        exit 2
        ;;
esac

for name_and_sha in "linux:${LINUX_SHA256}" "macos:${MACOS_SHA256}"; do
    name="${name_and_sha%%:*}"
    sha="${name_and_sha#*:}"
    case "$sha" in
        *[!0-9a-fA-F]*)
            printf 'error: invalid %s SHA-256: %s\n' "$name" "$sha" >&2
            exit 2
            ;;
    esac
    if [ "${#sha}" -ne 64 ]; then
        printf 'error: %s SHA-256 must be 64 hex characters\n' "$name" >&2
        exit 2
    fi
done

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
sed \
    -e "s/@VERSION@/${VERSION}/g" \
    -e "s/@LINUX_SHA256@/${LINUX_SHA256}/g" \
    -e "s/@MACOS_SHA256@/${MACOS_SHA256}/g" \
    "$SCRIPT_DIR/sherpa.rb.in"
