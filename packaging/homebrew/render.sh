#!/bin/sh
# Render the Homebrew formula for a release.
#
# Usage: sh packaging/homebrew/render.sh <version> <linux-zip-sha256>

set -eu

if [ "$#" -ne 2 ]; then
    printf 'usage: %s <version> <linux-zip-sha256>\n' "$0" >&2
    exit 2
fi

VERSION="$1"
SHA256="$2"

case "$VERSION" in
    *[!0-9A-Za-z.+-]*)
        printf 'error: invalid version: %s\n' "$VERSION" >&2
        exit 2
        ;;
esac

case "$SHA256" in
    *[!0-9a-fA-F]*)
        printf 'error: invalid SHA-256: %s\n' "$SHA256" >&2
        exit 2
        ;;
esac

if [ "${#SHA256}" -ne 64 ]; then
    printf 'error: SHA-256 must be 64 hex characters\n' >&2
    exit 2
fi

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
sed \
    -e "s/@VERSION@/${VERSION}/g" \
    -e "s/@SHA256@/${SHA256}/g" \
    "$SCRIPT_DIR/sherpa.rb.in"
