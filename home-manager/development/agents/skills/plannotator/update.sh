#!/usr/bin/env bash
# Bumps default.nix (version + all three hashes) to the latest GitHub release.
set -euo pipefail

file="$(dirname "$0")/default.nix"
repo=backnotprop/plannotator

version=$(gh release view -R "$repo" --json tagName -q .tagName)
version=${version#v}
current=$(sed -n 's/^ *version = "\(.*\)";/\1/p' "$file")
[ "$version" = "$current" ] && { echo "plannotator already at $version"; exit 0; }

sri() { nix hash convert --hash-algo sha256 --to sri "$1"; }
darwin=$(sri "$(nix-prefetch-url "https://github.com/$repo/releases/download/v$version/plannotator-darwin-arm64")")
linux=$(sri "$(nix-prefetch-url "https://github.com/$repo/releases/download/v$version/plannotator-linux-x64")")
src=$(sri "$(nix-prefetch-url --unpack "https://github.com/$repo/archive/v$version.tar.gz")")

# Hashes appear in file order: darwin binary, linux binary, source.
old_darwin=$(grep -o 'sha256-[^"]*' "$file" | sed -n 1p)
old_linux=$(grep -o 'sha256-[^"]*' "$file" | sed -n 2p)
old_src=$(grep -o 'sha256-[^"]*' "$file" | sed -n 3p)
sed -i.bak \
  -e "s|version = \"$current\";|version = \"$version\";|" \
  -e "s|$old_darwin|$darwin|" \
  -e "s|$old_linux|$linux|" \
  -e "s|$old_src|$src|" \
  "$file"
rm "$file.bak"
echo "plannotator $current -> $version"
