<p align="center"><img src="readme/app_icon.png" width="128" alt="Run app icon"></p>

# Run

*Classic Windows Run prompt. On macOS, on steroids.*

Run is a macOS app that mimics the classic Windows Run dialog. 

<p align="center"><img src="readme/default_image.png" width="519" alt="The Run dialog with a file path typed in"></p>

## Features

- **Global hotkey** - `Control-R` shows the Run dialog from anywhere (rebindable)
- **Smart dispatch:**
  - App names (case-insensitive, no-whitespace matching, no extension needed: e.g. `appstore` → `App Store.app`)
  - Absolute file and directory paths (`/...` or `~...`) → default app for that file type
  - Web URLs (`http://`, `https://`, `ftp://` links and or bare hostnames like `github.com`) → default browser
  - Files can be opened with non-default app by appending `@appname` at the end
  - New instance of an app can be forced with Shift+Enter
  - Every mode can be independently toggled on or off
- **Aliases** - define custom shorthand commands that map to any target, with exact matching and **regex support**
- **Fully operable by keyboard** - accept or cancel suggestions with Tab and Escape, open them with Enter 
- **Theming** - appearance customization tweaks
- **Command history** - the prompt remembers previously used commands (with configurable limit)
- **Lives in the menu bar** - accessible from the menu bar tray icon at any time; no Dock icon
- **Browse** button - you never used it on Windows either, but it feels wrong to leave it out 😉

<p align="center"><img src="readme/autosuggestion.png" width="568" alt="Path suggestions listed under the command field"></p>

## Appearance settings

- **Color mode** - Light and Dark modes
- **Liquid Glass** support
- Toggleable **buttons, cue text and icon**
- **Custom prompt cue icon** - set your own image and adjust its size
- **Custom cue text and window title**
- **Window position** - various default positions to choose from on window invoke
- Adjustable **window width**

<p align="center"><img src="readme/dark_theme_custom_message_no_buttons.png" width="438" alt="The Run dialog in dark mode with a custom message and icon, and no buttons"></p>

## Aliases

Exact aliases take priority over regex aliases. In regex aliases, the alias field is treated as a full-match regex pattern, and the target field may reference capture groups as `{1}`, `{2}`, etc.

Some examples:
* `calc` → `Calculator.app`
* `cmd` → `iTerm.app`
* `gh/(.+)` → `https://github.com/{1}` lets you type eg. `gh/torvalds/linux` to open that GitHub URL
* `code ([A-Z_]+)` → `~/code/{1}@Visual Studio Code` lets you type eg. `code my_repo` to launch `my_repo` in VS Code
* `([A-Z]+)-([0-9]+)` → `jira.your-org.com/issue/{1}-{2}` lets you quickly access Jira tickets

<p align="center"><img src="readme/aliases_expansion_print.png" width="445" alt="The cmd alias shown expanding to the iTerm app under the command field"></p>

## Building

### Project layout

```
Run.xcodeproj             the app target "Run"; links RunCore as a local package
Sources/                  app code only (SwiftUI/AppKit)
Packages/RunCore/         Swift package with the UI-free logic
    Sources/RunCore/      command resolution, aliases, path suggestions
    Tests/RunCoreTests/   unit tests (Swift Testing)
Tests/RunTests/           unit tests hosted in Run.app: views driven in-process
Tests/RunUITests/         automated tests (XCUITest) driving the built app with real key and mouse events
```

### Using Xcode (recommended)

Open `Run.xcodeproj` and build the `Run` scheme.

### Using Command line

```bash
make          # builds a universal, ad-hoc signed Run.app in the project directory
make install  # additionally copies Run.app to /Applications
make test     # runs the fast tests: RunCore logic and the app's views driven in-process
make uitest   # drives the real app with synthesized keyboard and mouse input
make clean    # removes Run.app and build output
```

Requires Xcode (the app is built with `xcodebuild`).

## Testing

Open `Run.xcodeproj`. In Xcode, the `Run` scheme (⌘U) runs the app tests and the `RunUITests`
scheme runs the UI tests; for the RunCore tests open `Packages/RunCore/Package.swift` and use the `RunCore` scheme.
From the terminal, `make test` runs RunCore and app tests, and `make uitest` runs the UI tests.

During UI tests the app starts with in-memory settings and history, and records what it would open instead of
opening it, so production preferences are not read nor modified and no external application is launched.

## Contributions

Contributions are welcome - both issues and PRs. AI usage in contributions is accepted (most of the app was "vibecoded") with the exception being translations (see below).

### Localization

Translations are very welcome! **For translations specifically, please only introduce PRs for languages you know and can verify string correctness.**

All user-facing strings live in one String Catalog, `Localizable.xcstrings`; RunCore contains no user-facing text.
The English text in the code is the key, and English is the source language.

- **Adding a language:** open `Localizable.xcstrings` in Xcode, press `+` at the bottom of the language list,
  pick the language and fill in the translations. Xcode shows the progress per language and marks what is left.
- **Adding or changing a string:** write it in code as usual and build in Xcode; the catalog is updated on every build.
  New strings appear as "New", strings that are gone from the code as "Stale".
  SwiftUI literals (`Text("…")`, `Toggle("…")`, `Button("…")`) are picked up as they are; anything that ends up
  in a `String` (alerts, AppKit, computed text) must be written as `String(localized: "…")`.
- **Plurals:** the two strings with a count have "one"/"other" variants in the catalog; languages with more
  plural forms get the extra variants offered automatically.
- **Choosing a language:** Settings → General → Language lists every language in the catalog, plus System.
  A new language shows up there by itself. Tests always run in English (set in the schemes).
- **Trying a language:** edit the `Run` scheme → Run → Options → App Language, or launch with `-AppleLanguages "(pl)"`.
