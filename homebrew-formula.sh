#!/usr/bin/env bash
# Prints the Homebrew formula of a release.
# Usage: ./homebrew-formula.sh <tag> <folder with the .sha256 files of the release>
set -euo pipefail
(($# == 2)) || { echo "usage: ./homebrew-formula.sh <tag> <folder with the .sha256 files>" >&2; exit 1; }
tag=$1
url=https://github.com/odyscan/odyssey-cli/releases/download/$tag

sha() {
  local sum
  read -r sum _ < "$2/odyssey-$1.tar.gz.sha256"
  [[ $sum =~ ^[0-9a-f]{64}$ ]] || { echo "homebrew-formula: $1 has no valid checksum" >&2; exit 1; }
  echo "$sum"
}
# Not inside the text below: a failure there would leave an empty checksum and go on.
osx_arm64=$(sha osx-arm64 "$2")
osx_x64=$(sha osx-x64 "$2")
linux_arm64=$(sha linux-arm64 "$2")
linux_x64=$(sha linux-x64 "$2")

cat <<FORMULA
# Rendered by the publish workflow of odyscan/odyssey-cli for $tag.
class Odyssey < Formula
  desc "Command-line tool for the Odyssey platform"
  homepage "https://docs.odyscan.com/platform/odyssey-cli/"
  version "${tag#v}"
  license :cannot_represent
  on_macos do
    if Hardware::CPU.arm?
      url "$url/odyssey-osx-arm64.tar.gz"
      sha256 "$osx_arm64"
    end
    if Hardware::CPU.intel?
      url "$url/odyssey-osx-x64.tar.gz"
      sha256 "$osx_x64"
    end
  end
  on_linux do
    if Hardware::CPU.arm? && Hardware::CPU.is_64_bit?
      url "$url/odyssey-linux-arm64.tar.gz"
      sha256 "$linux_arm64"
    end
    if Hardware::CPU.intel? && Hardware::CPU.is_64_bit?
      url "$url/odyssey-linux-x64.tar.gz"
      sha256 "$linux_x64"
    end
  end
  def install
    bin.install "odyssey"
  end
  test do
    assert_match version.to_s, shell_output("#{bin}/odyssey --version")
  end
end
FORMULA
