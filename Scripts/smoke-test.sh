#!/bin/bash
# Proves a built CZ3.artifactbundle.zip on the machine it runs on: makes a small Swift package
# that depends on CZ3 as anyone would, builds it, and checks the Z3 inside is the version in
# Scripts/z3-release.txt and can solve.
#
# Usage: Scripts/smoke-test.sh [zip]
#   zip  the bundle to prove (default build/CZ3.artifactbundle.zip)
set -euo pipefail

repo_root=$(cd "$(dirname "$0")/.." && pwd)
zip=${1:-$repo_root/build/CZ3.artifactbundle.zip}
version=$(awk '$1 == "version" { print $2 }' "$repo_root/Scripts/z3-release.txt")

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/CZ3" "$work/Smoke/Sources/Smoke"
cp "$zip" "$work/CZ3/CZ3.artifactbundle.zip"

# The package itself, with its one target pointed at the zip given instead of at a release.
perl -0pe 's{url: "[^"]*",\s*checksum: "[^"]*"}{path: "CZ3.artifactbundle.zip"}' \
  "$repo_root/Package.swift" > "$work/CZ3/Package.swift"
grep -q 'path: "CZ3.artifactbundle.zip"' "$work/CZ3/Package.swift"

cat > "$work/Smoke/Package.swift" <<'PACKAGE'
// swift-tools-version: 6.2
import PackageDescription

let package = Package(
  name: "Smoke",
  platforms: [
    .macOS("13.3"),
  ],
  dependencies: [
    .package(path: "../CZ3"),
  ],
  targets: [
    .executableTarget(
      name: "Smoke",
      dependencies: [.product(name: "CZ3", package: "CZ3")]
    ),
  ]
)
PACKAGE

cat > "$work/Smoke/Sources/Smoke/main.swift" <<'MAIN'
import CZ3

let configuration = Z3_mk_config()
let context = Z3_mk_context(configuration)
Z3_del_config(configuration)

let solver = Z3_mk_solver(context)
Z3_solver_inc_ref(context, solver)
let raining = Z3_mk_const(context, Z3_mk_string_symbol(context, "raining"), Z3_mk_bool_sort(context))
Z3_solver_assert(context, solver, raining)
let one = Z3_solver_check(context, solver)
Z3_solver_assert(context, solver, Z3_mk_not(context, raining))
let both = Z3_solver_check(context, solver)
Z3_solver_dec_ref(context, solver)
Z3_del_context(context)

print("Z3", String(cString: Z3_get_full_version()))
print(one == Z3_L_TRUE && both == Z3_L_FALSE ? "solves" : "does not solve")
MAIN

for configuration in debug release; do
  swift build --package-path "$work/Smoke" --configuration "$configuration"
  said=$("$(swift build --package-path "$work/Smoke" --configuration "$configuration" --show-bin-path)/Smoke")
  echo "smoke: $configuration: $said"
  [[ $said == "Z3 $version."*solves ]] || { echo "error: not Z3 $version, or it does not solve" >&2; exit 1; }
done
echo "smoke: passed on $(uname -sm)"
