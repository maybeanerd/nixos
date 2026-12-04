#!/usr/bin/env bash
# Bumps plannotator.nix (version + both hashes) to the latest GitHub release.
set -euo pipefail

file="$(dirname "$0")/plannotator.nix"
repo=backnotprop/plannotator

version=$(gh release view -R "$repo" --json tagName -q .tagName)
version=${version#v}
current=$(sed -n 's/^ *version = "\(.*\)";/\1/p' "$file")
[ "$version" = "$current" ] && { echo "plannotator already at $version"; exit 0; }

sri() { nix hash convert --hash-algo sha256 --to sri "$1"; }
bin=$(sri "$(nix-prefetch-url "https://github.com/$repo/releases/download/v$version/plannotator-darwin-arm64")")
src=$(sri "$(nix-prefetch-url --unpack "https://github.com/$repo/archive/v$version.tar.gz")")

# First hash in the file is the binary, second the source.
old_bin=$(grep -o 'sha256-[^"]*' "$file" | sed -n 1p)
old_src=$(grep -o 'sha256-[^"]*' "$file" | sed -n 2p)
sed -i.bak \
  -e "s|version = \"$current\";|version = \"$version\";|" \
  -e "s|$old_bin|$bin|" \
  -e "s|$old_src|$src|" \
  "$file"
rm "$file.bak"
echo "plannotator $current -> $version"
