# CZ3

The [Z3 theorem prover](https://github.com/Z3Prover/z3)'s official release, repackaged so a
Swift package can depend on it.

- macOS arm64 (macOS 13.3 or later), Linux arm64 and Linux x64.
- Z3's C API, imported into Swift as the module `CZ3`.
- Statically linked: no Homebrew, no system Z3, no dylib or shared library to ship.
- Swift 6.2 or later. Tag `5.3.3` is macOS only and takes Swift 5.9 or later.

Each release holds `CZ3.artifactbundle.zip`, built by `Scripts/build.sh` from Z3's own release
zips: for each platform its `libz3.a`, its C headers (without `z3++.h`) and a module map, and
Z3's licence. Nothing in Z3 is changed.

## Linux

Z3's Linux builds need glibc 2.38 and the libstdc++ of GCC 13.2, or later: Ubuntu 24.04 and
Debian 13 have them, Ubuntu 22.04 and Debian 12 do not. They do not link with Swift's static
Linux SDK, which has no glibc. A program built with this package needs libstdc++ where it runs
(`libstdc++6` on Ubuntu and Debian).

## Use

```swift
dependencies: [
  .package(url: "https://github.com/adammcarter/CZ3.git", exact: "5.3.3-linux.1"),
],
targets: [
  .target(name: "MyTarget", dependencies: [.product(name: "CZ3", package: "CZ3")]),
]
```

```swift
import CZ3

let config = Z3_mk_config()
let context = Z3_mk_context(config)
```

Ask for a tag with `exact:`. A tag with a suffix sorts before the plain version, so
`from: "5.3.3-linux.1"` gives `5.3.3`, which is macOS only.

## Versions

Each tag starts with the Z3 version it carries. A suffix is the same Z3, packaged again.

| Tag | Z3 | Platforms |
|---|---|---|
| `5.3.3` | 5.3.3 | macOS arm64 |
| `5.3.3-linux.1` | 5.3.3 | macOS arm64, Linux arm64, Linux x64 |

Built from these files of `https://github.com/Z3Prover/z3/releases/tag/z3-5.3.3`:

| Platform | File | SHA-256 |
|---|---|---|
| macOS arm64 | `z3-5.3.3-arm64-osx-13.3.zip` | `6957e6c75266d7ca8fa77030e86e83d78624567dcdf34cc11f4192fdc6f93c6b` |
| Linux arm64 | `z3-5.3.3-arm64-glibc-2.38.zip` | `d4586e12af2609499e07d615ac578256125b19f396f0d6ca358fe7b22988bcec` |
| Linux x64 | `z3-5.3.3-x64-glibc-2.39.zip` | `d56f60b06f432f33de5810f7f1a384a339131f361e2d54d08ea83eea14326880` |

Z3 publishes no checksums for these files; each SHA-256 above is from the packager's own
download, and is kept in `Scripts/z3-release.txt`. The build refuses any download that doesn't
match it.

## Release a new version

1. In `Scripts/z3-release.txt`, write the Z3 version, the name of each platform's zip and its
   SHA-256, and add the tag to the tables above. Push that to `main`.
2. Run the **Release** workflow (Actions tab, or `gh workflow run release.yml -f tag=<tag>`).

The workflow builds the bundle, then builds and runs a small package with it on macOS arm64,
Linux arm64 and Linux x64. Only when all three pass does it write the new url and checksum into
`Package.swift`, commit that, tag it and create the release with the zip attached.

Never use a tag with a `+`, such as `5.3.3+linux.1`. Swift's package manager takes it for the
same version as `5.3.3`, and gives its files to everyone who asks for `5.3.3`.

To build by hand: `Scripts/build.sh [zip-folder]` writes `build/CZ3.artifactbundle.zip` and
prints its SwiftPM checksum; the same zips always give the same checksum.
`Scripts/smoke-test.sh` then proves that bundle on the machine it runs on.

## Licence

The wrapper files are MIT (see `LICENSE`). Z3 itself is MIT, copyright Microsoft Corporation;
its licence ships inside the bundle as `LICENSE.txt`. A program built with this package has Z3
inside it, so ship that licence with the program.
