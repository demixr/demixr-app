# ONNX Runtime for Apple platforms

The iOS and macOS plugin targets share this Swift package. Its Objective-C
inference bindings come from Microsoft's ONNX Runtime Swift package, version
1.24.2, revision `b7fb7f7dea8a2469e6335d95a61b8f36d0dc83b2`. The package
includes the upstream MIT license. Training, extensions, and test files are
outside the plugin's dependencies.

Both plugin manifests reference this package through an in-package symlink.
This keeps the dependency resolvable from Flutter's generated SwiftPM paths.

SwiftPM downloads the upstream XCFramework and headers repacked from the
original SwiftPM cache. Demixr mirrors the archive because the upstream Swift
repository and artifact endpoint are unavailable. SwiftPM validates the
archive using the SHA-256 recorded in `Package.swift`.

Keep the bindings, binary archive, and the plugin's vendored bridge headers
and podspec versions in sync when updating the runtime.
