// swift-tools-version: 5.9

import PackageDescription

let runtimeVersion = "1.24.2"
let archive = "https://github.com/demixr/demixr-app/releases/download/apple-onnxruntime-\(runtimeVersion)/onnxruntime-apple-\(runtimeVersion).zip"

let package = Package(
    name: "onnxruntime",
    platforms: [.iOS(.v15), .macOS(.v14)],
    products: [
        .library(name: "onnxruntime", type: .static, targets: ["OnnxRuntimeBindings"])
    ],
    targets: [
        .target(
            name: "OnnxRuntimeBindings",
            dependencies: ["onnxruntime"],
            path: "objectivec",
            cxxSettings: [.define("SPM_BUILD")]
        ),
        .binaryTarget(
            name: "onnxruntime",
            url: archive,
            checksum: "0783193d30f0505d86b2b241a3882787e004b55d9f2ca29993cd9bda68af93e1"
        )
    ],
    cxxLanguageStandard: .cxx17
)
