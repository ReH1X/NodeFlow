# NodeFlow

NodeFlow is a lightweight visual node editor for explaining tasks, ideas, requirements, and workflows through connected blocks.

The goal is simple: a person creates a graph, saves it as a portable `.nodeflow` file, and another person can open and continue editing it on Android or Windows. The file is UTF-8 JSON, so AI assistants and other tools can read it too.

## Project status

Early Flutter prototype. The repository contains the application source and project configuration. Local drafts are autosaved on the device; `.nodeflow` is the portable project format for opening, editing, and sharing. Legacy `.json` exports remain supported. It is not yet a verified release build; APK and Windows packaging still need to be built and tested on target platforms.

## Planned platforms
- Android: installable APK
- Windows: desktop application
- Shared JSON project format across platforms

## Current prototype features
- Dark canvas with dotted background
- Add, move, resize, and edit nodes
- Node title, description, colors, and semantic roles (note, task, question, condition, result, error)
- Local autosave and automatic draft restoration
- Undo and redo for graph edits
- Directed connections with visible arrowheads
- Optional, problem, and bidirectional connection styles
- Connection labels
- Open `.nodeflow` project files and legacy `.json` files
- Share portable `.nodeflow` project files between devices
- Touch and mouse canvas interaction

Some controls and gestures remain under active development. Please report issues with a screenshot, device/OS, and exact reproduction steps.

## Getting started
Install the Flutter SDK and platform build tools. This repository starts from a source scaffold; generate the native platform folders once, then fetch dependencies:

```bash
flutter doctor
flutter create --platforms=android,windows .
flutter pub get
flutter run -d <device-id>
```

### Android
Enable Developer options and USB debugging, connect the device, then:

```bash
flutter devices
flutter run -d <android-device-id>
flutter build apk --release
```

APK output is normally under build/app/outputs/flutter-apk/.

### Windows
Install Visual Studio with the Desktop development with C++ workload, then:

```bash
flutter config --enable-windows-desktop
flutter run -d windows
flutter build windows --release
```

Windows output is normally under build/windows/x64/runner/Release/.

## Project structure

```text
lib/main.dart             Flutter UI, graph model, gestures, painter, JSON IO
docs/AI_READING_RULES.md  Practical rules for AI readers
docs/PROTOCOL.md          Draft interoperability protocol
format/nodeflow.schema.json JSON Schema for exported projects
.github/workflows/ci.yml  Android and Windows build pipeline
README.md                 Project overview and build instructions
pubspec.yaml              Flutter dependencies and app metadata
```

## Interoperable project files
A `.nodeflow` project is UTF-8 JSON. Top-level fields: format, schema_version, project, nodes, and connections. Open it on Android or Windows to continue editing; use the app's file menu to share it with another person.
See [docs/AI_READING_RULES.md](docs/AI_READING_RULES.md) for practical AI reading rules, [docs/AI_PROMPT_TEMPLATE.md](docs/AI_PROMPT_TEMPLATE.md) for a reusable prompt, [docs/PROTOCOL.md](docs/PROTOCOL.md) for the interoperability protocol, and [format/nodeflow.schema.json](format/nodeflow.schema.json) for the machine-readable schema. A branching example is available in [examples/branching-workflow.json](examples/branching-workflow.json).

## Continuous integration
GitHub Actions runs Dart analysis and release builds for Android and Windows on pushes and pull requests. Build outputs are published as workflow artifacts when the jobs succeed. Open the repository's Actions tab to inspect results and download artifacts.

## Contributing
1. Create a branch for a focused change.
2. Keep the JSON schema backwards-compatible where possible.
3. Run dart format . and flutter analyze.
4. Test touch and mouse interactions when changing canvas behavior.
5. Update README and AI reading rules when changing the interchange format.

## License
The application source has no selected license yet; normal copyright applies. The public AI reading rules in docs/AI_READING_RULES.md are dedicated to the public domain under CC0 1.0, so anyone can copy, adapt, and implement them.