#!/usr/bin/env bash
#
# Installs odyssey: downloads the binary for this OS and
# architecture from the latest GitHub release, checks its SHA-256 and puts it on PATH.
#
# Environment overrides:
#   ODYSSEY_VERSION       install this version (default: the latest release, never a prerelease)
#   ODYSSEY_INSTALL_DIR   install directory    (default: ~/.odyssey/bin)
set -euo pipefail

REPO=odyscan/odyssey-cli
VERSION="${ODYSSEY_VERSION:-}"
INSTALL_DIR="${ODYSSEY_INSTALL_DIR:-$HOME/.odyssey/bin}"

err() { printf 'odyssey installer: %s\n' "$1" >&2; exit 1; }

command -v curl > /dev/null || err 'curl is required'
command -v tar > /dev/null || err 'tar is required'

case "$(uname -s)" in
  Linux*)  OS=linux ;;
  Darwin*) OS=osx ;;
  *) err "unsupported OS '$(uname -s)' — on Windows use install.ps1" ;;
esac

case "$(uname -m)" in
  x86_64 | amd64)  ARCH=x64 ;;
  aarch64 | arm64) ARCH=arm64 ;;
  *) err "unsupported architecture '$(uname -m)'" ;;
esac

if [ -z "$VERSION" ]; then
  latest_tag="$(
    curl -fsSL "https://api.github.com/repos/$REPO/releases/latest" |
      grep -oE '"tag_name": *"[^"]*"' | sed 's/.*: *"//;s/"$//' || true
  )"
  [ -n "$latest_tag" ] || err "cannot find the latest release; set ODYSSEY_VERSION to a version from https://github.com/$REPO/releases"
  VERSION="$latest_tag"
fi

VERSION="${VERSION#v}"
ASSET="odyssey-$OS-$ARCH.tar.gz"
BASE="https://github.com/$REPO/releases/download/v$VERSION"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

printf '==> installing odyssey %s (%s-%s)\n' "$VERSION" "$OS" "$ARCH"

curl -fsSL -o "$TMP/$ASSET" "$BASE/$ASSET" ||
  err "download failed: $BASE/$ASSET"
curl -fsSL -o "$TMP/$ASSET.sha256" "$BASE/$ASSET.sha256" ||
  err "download failed: $BASE/$ASSET.sha256"

expected="$(awk '{print $1}' "$TMP/$ASSET.sha256")"
if command -v sha256sum > /dev/null; then
  actual="$(sha256sum "$TMP/$ASSET" | awk '{print $1}')"
elif command -v shasum > /dev/null; then
  actual="$(shasum -a 256 "$TMP/$ASSET" | awk '{print $1}')"
else
  err 'sha256sum or shasum is required'
fi
[ "$actual" = "$expected" ] || err "checksum mismatch: expected $expected, got $actual"

tar -xzf "$TMP/$ASSET" -C "$TMP"
[ -f "$TMP/odyssey" ] || err "archive did not contain an 'odyssey' binary"

mkdir -p "$INSTALL_DIR"
mv -f "$TMP/odyssey" "$INSTALL_DIR/odyssey"
chmod 755 "$INSTALL_DIR/odyssey"

case ":$PATH:" in
  *":$INSTALL_DIR:"*) ;;
  *)
    case "$(basename "${SHELL:-/bin/sh}")" in
      zsh)  RC_FILE="$HOME/.zshrc" ;;
      bash) RC_FILE="$HOME/.bashrc" ;;
      *)    RC_FILE="$HOME/.profile" ;;
    esac
    PATH_LINE="export PATH=\"$INSTALL_DIR:\$PATH\" # added by odyssey installer"
    if ! grep -qsF "$PATH_LINE" "$RC_FILE"; then
      printf '\n%s\n' "$PATH_LINE" >> "$RC_FILE"
    fi
    printf '==> added %s to PATH via %s\n' "$INSTALL_DIR" "$RC_FILE"
    printf '    open a new shell, or run: export PATH="%s:$PATH"\n' "$INSTALL_DIR"
    ;;
esac

"$INSTALL_DIR/odyssey" --version
printf '==> odyssey %s installed to %s/odyssey\n' "$VERSION" "$INSTALL_DIR"
