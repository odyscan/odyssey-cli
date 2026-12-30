#!/usr/bin/env bash
# Renders the formula from made-up checksums. Needs ruby for the syntax check.
set -euo pipefail
render=$(dirname "$(realpath "$0")")/homebrew-formula.sh
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
failed=0
fail() { echo "homebrew-formula.test: $*" >&2; failed=1; }

digit=1
for rid in osx-arm64 osx-x64 linux-arm64 linux-x64; do
  printf "%064d  odyssey-$rid.tar.gz\n" "$digit" > "$scratch/odyssey-$rid.tar.gz.sha256"
  digit=$((digit + 1))
done

"$render" v1.2.3 "$scratch" > "$scratch/odyssey.rb"
ruby -c "$scratch/odyssey.rb" > /dev/null || fail 'is not valid Ruby'
grep -qF 'version "1.2.3"' "$scratch/odyssey.rb" || fail 'has another version'
digit=1
for rid in osx-arm64 osx-x64 linux-arm64 linux-x64; do
  grep -A 1 -F "/download/v1.2.3/odyssey-$rid.tar.gz\"" "$scratch/odyssey.rb" | grep -qF "sha256 \"$(printf '%064d' "$digit")\"" ||
    fail "$rid does not have its own checksum"
  digit=$((digit + 1))
done

: > "$scratch/odyssey-linux-x64.tar.gz.sha256"
if "$render" v1.2.3 "$scratch" > /dev/null 2>&1; then fail 'goes on with an empty checksum'; fi
rm "$scratch/odyssey-linux-x64.tar.gz.sha256"
if "$render" v1.2.3 "$scratch" > /dev/null 2>&1; then fail 'goes on without a checksum file'; fi
exit $failed
