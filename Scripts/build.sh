#!/bin/bash
# Builds CZ3.artifactbundle.zip from Z3's official release zips: one bundle that holds Z3's
# static library for macOS arm64, Linux arm64 and Linux x64.
#
# Reads the Z3 version, the three zips and their SHA-256 from Scripts/z3-release.txt. Gets each
# zip, refuses it unless its SHA-256 is the one listed, and puts its static library and C
# headers (without z3++.h, which Swift can't import) in the bundle with a module map. Copies
# Z3's licence in, zips the bundle and prints the checksum Swift's package manager needs.
# Nothing in Z3 is changed. The same zips always give the same bytes, so the same checksum.
#
# Usage: Scripts/build.sh [zip-folder]
#   zip-folder  a folder that already holds the official zips; one that isn't there is downloaded
#
# Output: build/CZ3.artifactbundle.zip and build/checksum.txt
set -euo pipefail

repo_root=$(cd "$(dirname "$0")/.." && pwd)
sources="$repo_root/Scripts/z3-release.txt"
zip_folder=${1:-}
[[ -z $zip_folder ]] || zip_folder=$(cd "$zip_folder" && pwd)

version=$(awk '$1 == "version" { print $2 }' "$sources")
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "error: no version in $sources" >&2; exit 1; }

out="$repo_root/build"
zip="$out/CZ3.artifactbundle.zip"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
bundle="$work/CZ3.artifactbundle"
mkdir "$bundle"

# The Swift triple of a platform, as the bundle names it.
triple_of() {
  case $1 in
    macos-arm64) echo "arm64-apple-macosx" ;;
    linux-arm64) echo "aarch64-unknown-linux-gnu" ;;
    linux-x64) echo "x86_64-unknown-linux-gnu" ;;
    *) echo "error: unknown platform $1" >&2; return 1 ;;
  esac
}

# The libraries Z3 needs on a platform: its C++ standard library, and on Linux the maths library.
links_of() {
  case $1 in
    macos-*) echo "c++" ;;
    linux-*) echo "stdc++ m" ;;
  esac
}

# Puts one platform's library, headers and module map in the bundle.
add_platform() {
  local platform=$1 asset=$2 expected=$3
  local url="https://github.com/Z3Prover/z3/releases/download/z3-${version}/${asset}"
  local archive="$work/$platform.zip"

  if [[ -n $zip_folder && -f $zip_folder/$asset ]]; then
    echo "build: using $zip_folder/$asset"
    cp "$zip_folder/$asset" "$archive"
  else
    echo "build: downloading $url"
    curl --fail --location --silent --show-error --output "$archive" "$url"
  fi

  local actual
  actual=$(shasum -a 256 "$archive" | awk '{ print $1 }')
  if [[ $actual != "$expected" ]]; then
    echo "error: SHA-256 mismatch for $asset" >&2
    echo "  expected $expected" >&2
    echo "  got      $actual" >&2
    return 1
  fi
  echo "build: SHA-256 matches ($actual)"

  mkdir "$work/$platform"
  unzip -q "$archive" -d "$work/$platform"
  local release="$work/$platform/${asset%.zip}"
  local file
  for file in bin/libz3.a include/z3.h LICENSE.txt; do
    [[ -f $release/$file ]] || { echo "error: no $file in $asset" >&2; return 1; }
  done

  local include="$bundle/$platform/include"
  mkdir -p "$include"
  cp "$release/bin/libz3.a" "$bundle/$platform/libz3.a"
  cp "$release"/include/*.h "$include/"
  rm -f "$include/z3++.h"
  {
    echo 'module CZ3 [system] {'
    echo '  header "z3.h"'
    local library
    for library in $(links_of "$platform"); do
      echo "  link \"$library\""
    done
    echo '  export *'
    echo '}'
  } > "$include/module.modulemap"

  if [[ -f $bundle/LICENSE.txt ]]; then
    cmp -s "$release/LICENSE.txt" "$bundle/LICENSE.txt" \
      || { echo "error: $asset has another LICENSE.txt" >&2; return 1; }
  else
    cp "$release/LICENSE.txt" "$bundle/LICENSE.txt"
  fi
}

# One platform's entry in the bundle's info.json.
variant() {
  local platform=$1
  local triple
  triple=$(triple_of "$platform")
  cat <<VARIANT
        {
          "path": "$platform/libz3.a",
          "supportedTriples": ["$triple"],
          "staticLibraryMetadata": {
            "headerPaths": ["$platform/include"],
            "moduleMapPath": "$platform/include/module.modulemap"
          }
        }
VARIANT
}

variants=""
while read -r platform asset sha256; do
  add_platform "$platform" "$asset" "$sha256"
  variants+="${variants:+,$'\n'}$(variant "$platform")"
done < <(awk 'NF == 3 && $1 !~ /^#/' "$sources")
[[ -n $variants ]] || { echo "error: no platforms in $sources" >&2; exit 1; }

cat > "$bundle/info.json" <<INFO
{
  "schemaVersion": "1.0",
  "artifacts": {
    "CZ3": {
      "type": "staticLibrary",
      "version": "$version",
      "variants": [
$variants
      ]
    }
  }
}
INFO

# The same files give the same zip: fixed modes and times, in a fixed order, and nothing of the
# machine it was made on.
mkdir -p "$out"
rm -rf "$out/CZ3.xcframework" "$out/CZ3.xcframework.zip" "$zip" "$out/checksum.txt"
export TZ=UTC LC_ALL=C
find "$bundle" -type d -exec chmod 755 {} +
find "$bundle" -type f -exec chmod 644 {} +
find "$bundle" -exec touch -t 202001010000 {} +
(cd "$work" && find CZ3.artifactbundle -type f | sort | zip -q -X "$zip" -@)

checksum=$(cd "$work" && swift package compute-checksum "$zip")
echo "$checksum" > "$out/checksum.txt"
echo "build: built $zip from Z3 $version"
echo "checksum: $checksum"
