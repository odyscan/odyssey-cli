#!/usr/bin/env bash
# Runs install.sh against a made-up release that a fake curl serves.
set -euo pipefail
installer=$(dirname "$(realpath "$0")")/install.sh
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
failed=0
fail() { echo "install.test: $*" >&2; failed=1; }

mkdir "$scratch/bin" "$scratch/release"
printf '#!/bin/sh\necho "9.8.7+fake"\n' > "$scratch/odyssey"
chmod +x "$scratch/odyssey"
for rid in linux-x64 linux-arm64 osx-x64 osx-arm64; do
  tar -czf "$scratch/release/odyssey-$rid.tar.gz" -C "$scratch" odyssey
  sum=$(cd "$scratch/release" && { sha256sum "odyssey-$rid.tar.gz" 2> /dev/null || shasum -a 256 "odyssey-$rid.tar.gz"; })
  echo "$sum" > "$scratch/release/odyssey-$rid.tar.gz.sha256"
done

cat > "$scratch/bin/curl" <<FAKE
#!/usr/bin/env bash
url=\${!#}
if [[ \$url == https://api.github.com/repos/odyscan/odyssey-cli/releases/latest ]]; then
  [[ -z \${NO_LATEST:-} ]] || exit 22
  echo '{"tag_name": "v9.8.7", "name": "odyssey 9.8.7"}'
elif [[ \$url == https://github.com/odyscan/odyssey-cli/releases/download/v9.8.7/* && \$2 == -o ]]; then
  cp "$scratch/release/\${url##*/}" "\$3"
else
  exit 22
fi
FAKE
chmod +x "$scratch/bin/curl"

# install <home> [VARIABLE=value...]: runs install.sh with that home folder; its output goes to $scratch/output
install() {
  local home=$scratch/$1
  shift
  mkdir -p "$home"
  env PATH="$scratch/bin:$PATH" HOME="$home" SHELL=/bin/bash "$@" "$installer" > "$scratch/output" 2>&1
}

install latest || fail "does not install the latest release: $(cat "$scratch/output")"
[[ -x $scratch/latest/.odyssey/bin/odyssey ]] || fail 'does not put odyssey in ~/.odyssey/bin'
install latest || fail 'does not install over an earlier version'
[[ $(grep -c 'added by odyssey installer' "$scratch/latest/.bashrc") == 1 ]] || fail 'does not add the PATH line once'

install pinned NO_LATEST=1 ODYSSEY_VERSION=9.8.7 ODYSSEY_INSTALL_DIR="$scratch/elsewhere" || fail 'does not install a chosen version'
[[ -x $scratch/elsewhere/odyssey ]] || fail 'ignores ODYSSEY_INSTALL_DIR'

install with-v ODYSSEY_VERSION=v9.8.7 || fail 'does not accept a version with a v'

if install none NO_LATEST=1; then fail 'goes on without a release'; fi
grep -q 'set ODYSSEY_VERSION' "$scratch/output" || fail 'does not say what to do without a release'
if install missing ODYSSEY_VERSION=1.0.0; then fail 'goes on without the archive'; fi

for sum in "$scratch"/release/*.sha256; do echo "0000  ${sum##*/}" > "$sum"; done
if install changed; then fail 'installs an archive with another checksum'; fi
grep -q 'checksum mismatch' "$scratch/output" || fail 'does not say the checksum is wrong'
[[ ! -e $scratch/changed/.odyssey/bin/odyssey ]] || fail 'leaves the wrong binary behind'

exit $failed
