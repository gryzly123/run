# Run

*Classic Windows Run prompt. On macOS, on steroids.*

Run is a macOS app that mimics the classic Windows Run dialog. 

## Features

- **Global hotkey** - `Control-R` shows the Run dialog from anywhere, with the text field already focused
- **Smart dispatch:**
  - App names (case-insensitive, no-whitespace matching, no extension needed: e.g. `appstore` → `App Store.app`)
  - Absolute file and directory paths (`/...` or `~...`) → default app for that file type (Finder for directories)
  - Web URLs (`http://`, `https://`, `ftp://` links and or bare hostnames like `github.com`) → default browser
  - Every mode can be independently toggled on or off
- **Aliases** - define custom shorthand commands that map to any target, with exact matching and **regex support**
- **Fully operable by keyboard** - accept or cancel suggestions with Tab and Escape, open them with Enter 
- **Theming** - appearance customization tweaks
- **Command history** - the prompt saves previously used commands (configurable limit, 30 by default)
- **Lives in the menu bar** - accessible from the menu bar tray icon at any time; no Dock icon
- **Browse** button - You never used it on Windows anyway, but it's here and fully working for your amusement 😉

## Appearance settings

- **Color mode** - System default, Light, or Dark
- **Vibrancy** - frosted-glass background effect
- **Window width** - adjustable dialog width
- **Buttons** - show or hide the OK / Cancel / Browse row (keyboard shortcuts `Enter` / `Escape` always work)
- **Cue text and icon** - show or hide the description text and the icon beside it
- **Custom prompt icon** - set your own image as the prompt icon

### Aliases

Exact aliases take priority over regex aliases. In regex aliases, the alias field is treated as a full-match regex pattern, and the target field may reference capture groups as `{1}`, `{2}`, etc.

Some examples:
* `calc` → `Calculator.app`
* `cmd` → `iTerm.app`
* `gh/(.+)` → `https://github.com/{1}` lets you type eg. `gh/torvalds/linux` to open that GitHub URL
* `([A-Z]+)-([0-9]+)` → `jira.your-org.com/issue/{1}-{2}` lets you quickly access Jira tickets

## Building

### Xcode (recommended)

Open `Run.xcodeproj` and build the `Run` scheme.

### Command line

```bash
make          # builds a universal, ad-hoc signed Run.app in the project directory
make install  # additionally copies Run.app to /Applications
make test     # runs the fast tests: RunCore logic and the app's views driven in-process
make uitest   # drives the real app with synthesized keyboard and mouse input
make clean    # removes Run.app and build output
```

Requires Xcode (the app is built with `xcodebuild`).

## Project layout

```
Run.xcodeproj         the app target "Run"; links RunCore as a local package
Sources/              app code only (SwiftUI/AppKit)
Packages/RunCore/     Swift package with the UI-free logic
    Sources/RunCore/      command resolution, aliases, path suggestions
    Tests/RunCoreTests/   unit tests (Swift Testing)
Tests/RunTests/       app tests hosted in Run.app: views driven in-process, nothing is launched for real
Tests/RunUITests/     UI tests (XCUITest) driving the built app with real key and mouse events
```

Open `Run.xcodeproj` to work on the app. In Xcode, the `Run` scheme (⌘U) runs the app tests and the `RunUITests`
scheme runs the UI tests; for the RunCore tests open `Packages/RunCore/Package.swift` and use the `RunCore` scheme.
From the terminal, `make test` runs RunCore and app tests, and `make uitest` runs the UI tests.

During UI tests the app starts with in-memory settings and history, and records what it would open instead of
opening it, so they never touch your real preferences or launch anything.
