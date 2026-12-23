// swift-tools-version: 6.2
import PackageDescription

let package = Package(
  name: "CZ3",
  platforms: [
    .macOS("13.3"),
  ],
  products: [
    .library(name: "CZ3", targets: ["CZ3"]),
  ],
  targets: [
    // One bundle that holds Z3's static library for macOS arm64, Linux arm64 and Linux x64.
    .binaryTarget(
      name: "CZ3",
      url: "https://github.com/adammcarter/CZ3/releases/download/5.3.3-linux.1/CZ3.artifactbundle.zip",
      checksum: "d5ad3c82b3da925a309fc1aa33e2f136445469ea3086006558956beb4f154513"
    ),
  ]
)
