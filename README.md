# Run

A macOS app that mimics the Windows Run dialog.

## Features

- **History** — up to 30 recent commands (configurable via `maxEntries` in `HistoryStore.swift`), persisted across launches
- **Global hotkey** — `Control-R` shows the window from anywhere, with the text field already focused
- **Stays in Dock** — keeps running in the background when the window is closed
- **Smart dispatch:**
  - Web URLs (`https://...` or bare hostnames like `github.com`) → default browser
  - Directory paths → Finder
  - File paths → default app for that file type
  - App names (case-insensitive, e.g. `appstore` → `App Store.app`) → launched from `/Applications`, `/System/Applications`, and `~/Applications`
  - Anything else → passed to `/bin/zsh -c`
- **Browse...** button — opens an `NSOpenPanel` to pick a file or folder

## Building

```bash
make          # builds Run.app in the project directory
make install  # additionally copies Run.app to /Applications
make clean    # removes Run.app and .build
```

Requires Xcode command-line tools (`xcode-select --install`).
