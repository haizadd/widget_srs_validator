# 🧩 widget_srs_validator

A lightweight, powerful **Static QA Compliance Engine** for Flutter applications. This command-line interface (CLI) plugin analyzes your Flutter codebases entirely via Abstract Syntax Tree (AST) scanning—extracting visual elements, styling profiles, and navigation flows **without compiling or executing a single line of runtime code**.

Built explicitly for QA engineers, automation pipelines, and compliance auditing to validate "As-Built" UI architectures against Software Requirement Specifications (SRS).

---

## 🚀 Features

* **Zero-Runtime Routing Extraction:** Maps out `go_router` declarations directly from your entry point.
* **Workspace Auto-Indexing:** Dynamically hunts down custom screen widget file definitions across your entire `lib/` directory.
* **Deep Widget Tree Scan:** Extracts targeted atomic UI components (`ElevatedButton`, `TextField`, `Text`, etc.).
* **Property & Test Key Harvester:** Captures critical testing hooks like programmatic `Key` labels and input decoration values (`labelText`, `hintText`).
* **Theme & Style Profiling:** Parses visual attributes including `fontSize`, `fontWeight`, and `color` palettes.
* **Navigation Flow Interception:** Traverses executable method calls to detect runtime user redirections (`context.push`, `context.go`, and `context.pop`).

---

## 🛠️ How It Works

Rather than running integration tests or instantiating a web flutter driver, `widget_srs_validator` utilizes the official `analyzer` package to resolve the project's static codebase environment.

1. **Trigger:** Reads `lib/main.dart` to discover configured `GoRoute` schemes.
2. **Indexing:** Indexes the workspace hierarchy to track where screen classes live.
3. **Deep Scan:** Fires a `RecursiveAstVisitor` inside found widgets to scrap UI layouts and export them as structured JSON snapshots.

---

## 💻 Installation

To run this tool from anywhere on your machine, activate it globally through your terminal using the local path source:

```bash
# Run this inside the widget_srs_validator root directory
dart pub global activate --source path .
```

Note: Ensure your Dart SDK pub cache path is correctly added to your system's environment variables (PATH) so your OS recognizes global command links.

---

## 🎯 Usage
Open a terminal inside the root directory of any external Flutter project and run:

```bash
dart pub global run widget_srs_validator

---

### Mock Architecture Example

Given an asynchronous execution against a standard decoupled lib/main.dart login block like this:

```dart
GoRoute(
  path: '/login',
  name: 'login_route',
  builder: (context, state) => const LoginScreen(),
)

// ... downstream widget class
class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ElevatedButton(
        key: const Key('submit_button'),
        onPressed: () => context.push('/home'),
        child: const Text('Sign In'),
      ),
    );
  }
}
```

The tool will immediately output a fully auditable As-Built Specification Report (JSON):

```JSON
[
  {
    "path": "/login",
    "route_name": "login_route",
    "screen_widget": "LoginScreen",
    "file_location": "lib/main.dart",
    "navigation_triggers": [
      {
        "nav_type": "context.push",
        "target_param": "/home"
      }
    ],
    "widget_tree": [
      {
        "widget_type": "ElevatedButton",
        "key": "submit_button",
        "properties": {
          "button_text": "Sign In"
        },
        "styles": {}
      }
    ]
  }
]
```

---

## 🗺️ Roadmap & Next Steps
- [ ] srs_matcher.dart Engine: Introduce an automated assertion module to natively diff the extracted JSON output against a static .srs.json configuration blueprint file.

- [ ] UI Component Extension: Add support for complex layout blocks such as ListView, Form, and third-party UI design packages.

- [ ] CI/CD Integration Pipeline: Support custom fail-exit states (exit(1)) to automatically break GitHub Actions or GitLab CI builds if an unmapped layout or key mismatch breaks compliance thresholds.

## 📄 License
This project is open-source software licensed under the MIT License.