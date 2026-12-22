# TopReader

[中文](README.md) | **English**

<img src="TopReader/Resources/AppIcon.png" alt="TopReader app icon" width="96">

**A lightweight, local-only always-on-top file viewer for macOS.**  
Pin a reference image, PDF, note, or plain-text file above your workspace in a minimal floating window so you can read side by side without breaking focus.

[Public preview v0.1.1](https://github.com/TastelessFirework/TopReader/releases/tag/v0.1.1) · `macOS 14+` · `Apple Silicon (arm64)` · `App Sandbox` · `MIT`

> [v0.1.1 release notes (Chinese)](RELEASE_NOTES_v0.1.1.md) · New windows remember your titlebar preference. You can now drag an image to move its window. This release also improves Markdown layout and file error messages.

> The current source includes image-viewer enhancements for Ctrl + wheel zoom, resizing from all four window edges, and hover-visible scrollbars. These features have passed local hands-on testing and are available when building from source.

---

## Features

- **Flexible Entry & Top Drag-and-Drop Pill**: Open files from the Dock, menu bar, or the status bar pin menu. Dragging supported files in Finder or on the Desktop reveals a translucent drop pill right beneath the menu bar for instant single or batch pinned opening (can be toggled off in menus).
- **Independent Multi-Window Reading**: Keep multiple reference documents open at once—each window manages its own zoom level, scroll position, pin-on-top state, Follow Across Spaces, and opacity (`30%–100%`). Re-opening the same file focuses its existing window.
- Toggle **Auto-Hide Titlebar** in the View menu or window options. This changes only the current window. New windows use your last choice, even after a restart. Hover at the top to reveal the hidden titlebar.
- **Open multiple files** even if some are unreadable. A separate panel lists each failed file and the reason. Long names wrap, and longer lists scroll. Click OK or press Return or Esc to dismiss the panel.
- **Manual Reload**: Reads a snapshot on open; reload manually after external edits while preserving reading position whenever possible. Closing all windows keeps TopReader ready in the background.

### Supported Formats

| Format | Extensions | Reading Experience |
| --- | --- | --- |
| **Images** | `.png`, `.jpg`, `.jpeg`, `.heic` | Large images initially fit the window, and small images center at `100%`. Hold Ctrl and roll the wheel up to zoom in or down to zoom out around the pointer. Also supports pinch and menu zoom and a double-click Fit / `100%` toggle. Resizing from any window edge retains the image size and screen position. Enlarging the window scales the image up proportionally once both dimensions exceed the displayed image. Drag the image or surrounding space to move the window, and scroll to explore the image. Available horizontal and vertical scrollbars appear while the pointer is over the reading area and disappear on exit. Supports EXIF orientation and an adaptive transparency checkerboard |
| **PDF** | `.pdf` | Native PDFKit with fit-to-width, continuous scrolling, paging, zoom, text selection & copy, outline/anchor navigation, and default-browser external links; clear notice for encrypted PDFs |
| **Plain Text** | `.txt` | Native read-only view with word wrap, light/dark adaptation, font scaling, and in-page Find; auto-detects UTF-8 (with BOM), UTF-16, GB18030, etc., and rejects binary files |
| **Markdown** | `.md`, `.markdown` | Offline preview with adaptive margins and a centered reading column on wide screens. Supports headings, lists, checkboxes, nested quotes, striped GFM tables, code blocks, basic inline HTML, and in-page links. Preview and source views each retain their own zoom level and reading position |

> On macOS 15.4+, the top drop pill inspects pasteboard metadata before appearing—dragging folders, archives, or unsupported code files won't pop it up. macOS 14.0–15.3 falls back to validating on drop.

## Download & Install

Download the latest pre-release (`DMG`, `ZIP`, and `SHA256SUMS`) from **[GitHub Releases](https://github.com/TastelessFirework/TopReader/releases)**:

- **DMG**: Open the disk image and drag `TopReader.app` into `Applications`.
- **ZIP**: Extract and move the complete `TopReader.app` bundle into `/Applications` or `~/Applications`.

> [!NOTE]
> **Gatekeeper & Permissions**
> - Pre-releases are ad-hoc signed and not notarized by Apple. If macOS blocks the first launch, go to **System Settings → Privacy & Security → Open Anyway** and confirm (see [Apple's guide](https://support.apple.com/en-us/102445)).
> - TopReader requests **no** network, screen recording, accessibility, or persistent folder permissions—just launch and pick the files you want to pin.

## Privacy & Security

TopReader runs completely offline with no accounts, ads, telemetry, or auto-updater.

| Permission / Capability | Status & Details |
| --- | --- |
| App Sandbox | Enabled (`com.apple.security.app-sandbox`) |
| File Access | Read-only access limited strictly to user-selected files (`com.apple.security.files.user-selected.read-only`); released as soon as a window closes |
| Network | No network entitlement; Markdown previews render offline without fetching remote images or scripts |
| Screen Recording / Accessibility / Persistent Bookmarks | None requested |

## Update & Uninstall

- **Update**: Quit TopReader, replace `TopReader.app` with the new version, and reopen.
- **Uninstall**: Quit the app and move `TopReader.app` to Trash. Only lightweight preference toggles are stored in user defaults—no local database or cache files are left behind.

## Build from Source

Requirements: Apple Command Line Tools or Xcode with **Swift 6+** (only external dependency: `swiftlang/swift-markdown` `0.7.3` for offline Markdown parsing).

```bash
make test      # Run all TopReaderCore unit tests
make app       # Release build producing an ad-hoc signed build/TopReader.app
make smoke     # Check document loading, image zoom, native Markdown layout, and error handling
make install   # Build and install to ~/Applications (override with INSTALL_DIR)
make package   # Create arm64 DMG, ZIP, and SHA256SUMS in dist/
```

Launch after installing:

```bash
open ~/Applications/TopReader.app
```

<details>
<summary>Additional build notes & project structure</summary>

- **Xcode**: Open `TopReader.xcodeproj` and run the `TopReader` scheme directly.
- **First build**: SwiftPM fetches the pinned `swift-markdown` package on first build; Markdown rendering at runtime is completely offline.
- **Architecture**: `make app` compiles for the host architecture; `make package` requires `arm64` (no Intel or Universal builds yet).

| Path | Responsibility |
| --- | --- |
| `Packages/TopReaderCore` | Pure-Swift core package (format detection, encoding fallback, offline Markdown HTML renderer, window layout math & unit tests) |
| `TopReader/App` | App entry point, main menu, status bar menu, open coordinator & global file drag monitor |
| `TopReader/Window` | Floating `NSPanel`, minimal titlebar, multi-window manager & top drag-and-drop pill |
| `TopReader/Session` | Sandboxed read-only file handle, async document loader & reload snapshot management |
| `TopReader/Readers` | Native AppKit viewers for Images, PDF, TXT, and Markdown |
| `TopReader/Resources` | App icon, `Info.plist`, and App Sandbox entitlements |
| `Scripts/` | Local build, smoke-test, and release packaging scripts |

</details>

## License

Released under the [MIT License](LICENSE), `Copyright (c) 2026 Eric`. A copy of the license is bundled inside the app.
