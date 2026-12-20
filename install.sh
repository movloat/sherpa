#!/bin/sh
# Install the sherpa CLI on Linux x86_64.
#
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/movloat/sherpa/main/install.sh | sh
#   sh install.sh --version 1.0.0 --dir "$HOME/.local/bin"
#
# Environment:
#   SHERPA_VERSION      Release version without the leading "v" (default: latest)
#   SHERPA_INSTALL_DIR  Installation directory (default: "$HOME/.local/bin")

set -eu

REPO="movloat/sherpa"
ASSET="sherpa-linux-x86_64"
BIN_NAME="sherpa"
RELEASE_BASE="https://github.com/${REPO}/releases"
VERSION="${SHERPA_VERSION:-}"
INSTALL_DIR="${SHERPA_INSTALL_DIR:-$HOME/.local/bin}"

say() {
    printf '%s\n' "$*"
}

warn() {
    printf 'warning: %s\n' "$*" >&2
}

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

usage() {
    cat <<EOF
Install sherpa on Linux x86_64.

Usage:
  sh install.sh [--version <version>] [--dir <directory>]

Options:
  --version <version>  Release version, with or without the leading "v" (default: latest)
  --dir <directory>    Installation directory (default: \$HOME/.local/bin)
  --help               Show this help

Environment:
  SHERPA_VERSION       Same as --version
  SHERPA_INSTALL_DIR   Same as --dir
EOF
}

while [ "$#" -gt 0 ]; do
    case "$1" in
        --version)
            [ "$#" -ge 2 ] || die "--version requires a value"
            VERSION="$2"
            shift 2
            ;;
        --version=*)
            VERSION="${1#--version=}"
            shift
            ;;
        --dir)
            [ "$#" -ge 2 ] || die "--dir requires a value"
            INSTALL_DIR="$2"
            shift 2
            ;;
        --dir=*)
            INSTALL_DIR="${1#--dir=}"
            shift
            ;;
        --help|-h)
            usage
            exit 0
            ;;
        *)
            usage >&2
            die "unknown argument: $1"
            ;;
    esac
done

if [ "$(uname -s)" != "Linux" ]; then
    die "this installer supports Linux only; on Windows use Rokit or the release assets"
fi

case "$(uname -m)" in
    x86_64|amd64)
        ;;
    *)
        die "unsupported architecture: $(uname -m); Linux x86_64 is the only prebuilt target"
        ;;
esac

if [ -z "$INSTALL_DIR" ]; then
    die "the installation directory must not be empty"
fi

if [ -n "$VERSION" ]; then
    VERSION="${VERSION#v}"
    if [ -z "$VERSION" ]; then
        die "the release version must not be empty"
    fi
    case "$VERSION" in
        *[!0-9A-Za-z._-]*)
            die "invalid release version: $VERSION"
            ;;
    esac
    DOWNLOAD_BASE="${RELEASE_BASE}/download/v${VERSION}"
else
    DOWNLOAD_BASE="${RELEASE_BASE}/latest/download"
fi

if command -v curl >/dev/null 2>&1; then
    download() {
        curl -fsSL "$1" -o "$2"
    }
elif command -v wget >/dev/null 2>&1; then
    download() {
        wget -qO "$2" "$1"
    }
else
    die "curl or wget is required"
fi

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/sherpa-install.XXXXXX")"
cleanup() {
    rm -rf "$TMP_DIR"
}
trap cleanup 0

BINARY="$TMP_DIR/$ASSET"
say "Downloading sherpa${VERSION:+ $VERSION}..."
download "${DOWNLOAD_BASE}/${ASSET}" "$BINARY" || die "could not download ${DOWNLOAD_BASE}/${ASSET}"

CHECKSUM_FILE="$TMP_DIR/SHA256SUMS"
if download "${DOWNLOAD_BASE}/SHA256SUMS" "$CHECKSUM_FILE" >/dev/null 2>&1; then
    expected="$(awk -v asset="$ASSET" '$2 == asset { print $1; exit }' "$CHECKSUM_FILE")"
    if [ -n "$expected" ]; then
        if command -v sha256sum >/dev/null 2>&1; then
            actual="$(sha256sum "$BINARY" | awk '{ print $1 }')"
        elif command -v shasum >/dev/null 2>&1; then
            actual="$(shasum -a 256 "$BINARY" | awk '{ print $1 }')"
        else
            actual=""
            warn "neither sha256sum nor shasum is available; skipping checksum verification"
        fi

        if [ -n "$actual" ] && [ "$actual" != "$expected" ]; then
            die "SHA-256 mismatch for ${ASSET}"
        fi
        if [ -n "$actual" ]; then
            say "Verified SHA-256."
        fi
    else
        warn "SHA256SUMS does not list ${ASSET}; skipping checksum verification"
    fi
else
    warn "SHA256SUMS is not available for this release; skipping checksum verification"
fi

mkdir -p "$INSTALL_DIR"
TARGET="$INSTALL_DIR/$BIN_NAME"
if command -v install >/dev/null 2>&1; then
    install -m 0755 "$BINARY" "$TARGET"
else
    cp "$BINARY" "$TARGET"
    chmod 0755 "$TARGET"
fi

if ! "$TARGET" --version; then
    die "installed files are present, but ${TARGET} failed to run"
fi

say "Installed ${TARGET}."
case ":${PATH}:" in
    *":${INSTALL_DIR}:"*)
        ;;
    *)
        say "Add ${INSTALL_DIR} to PATH, for example:"
        say "  export PATH=\"${INSTALL_DIR}:\$PATH\""
        ;;
esac
