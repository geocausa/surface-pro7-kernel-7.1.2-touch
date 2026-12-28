#!/usr/bin/env bash
# Read repository files as data. Never source or execute the installer.
set -euo pipefail
cd "$(dirname "$0")/.."
metadata=$1
installer=scripts/install.sh
test -s apt/no-linux-surface-kernel-or-libwacom

tag=$(jq -er '.tag_name' "$metadata")
grep -Fxq "RELEASE_URL=\"https://github.com/geocausa/surface-pro7-kernel-7.1.2-touch/releases/download/$tag\"" "$installer"
test "$(wc -l < SHA256SUMS)" -eq 3
declare -A seen=()

for kind in IMAGE_DEB HEADERS_DEB LIBC_DEB; do
  package=$(sed -n "s/^$kind=\"\\([^/]*\\.deb\\)\"$/\\1/p" "$installer")
  [[ $package =~ ^linux-[A-Za-z0-9.+_-]+\.deb$ ]]
  if [[ -n ${seen[$package]:-} ]]; then
    echo "Duplicate installer package $package" >&2
    exit 1
  fi
  seen[$package]=1
  digest=$(jq -er --arg name "$package" '.assets[] | select(.name == $name) | .digest' "$metadata")
  [[ $digest =~ ^sha256:[a-f0-9]{64}$ ]]
  grep -Fxq -- "${digest#sha256:}  $package" SHA256SUMS || {
    echo "Missing or inconsistent checksum for $package" >&2
    exit 1
  }
  echo "Verified $package"
done

manifest=$(jq -er '.assets[] | select(.name == "SHA256SUMS") | .digest' "$metadata")
test "sha256:$(sha256sum SHA256SUMS | cut -d' ' -f1)" = "$manifest"
echo "Verified the published SHA256SUMS digest"
