# IPA-forge

A local iPhone workspace for managing Swift project files and packaging precompiled iOS app bundles into IPA archives.

## Local workspace
- Projects and source files are stored in the app's Documents directory under `IPA-forge/Projects`.
- Create projects, source files and nested folders.
- Import files from the iOS Files app.
- Edit UTF-8 text files in the built-in editor; changes are written to disk.
- Rename and delete project items.

## Local IPA builder
- Import an already compiled `.app` bundle from Files.
- Validate `Info.plist` and the declared executable.
- Package the app into the required `Payload/<App>.app` structure.
- Create an IPA archive locally using ZIPFoundation.
- Export the resulting IPA with the iOS share sheet.

**Important:** this builder packages an existing compiled app bundle. It does not compile Swift/Objective-C source code and does not sign the resulting IPA. A standard iPhone app does not have the Xcode iOS SDK/toolchain needed to compile arbitrary iOS apps locally.

## Existing IPA analyzer
The original Forge IPA analyzer remains in the project:
- Import and inspect IPA archives.
- Detect common Unity markers and `global-metadata.dat`.
- Validate IL2CPP metadata headers and export a JSON report.

## Build the IPA-forge app
GitHub Actions uses Xcode 16 on `macos-15`, XcodeGen and ZIPFoundation to build an unsigned app and publish an unsigned IPA artifact. The app itself uses iOS 16 or later.
