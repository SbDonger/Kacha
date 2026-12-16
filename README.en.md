<p align="center"><img src="docs/Icon.png" width="88" alt="Kacha app icon"></p>
<h1 align="center">Kacha · 咔嚓</h1>
<p align="center">Capture, annotate, pin and read text from screenshots on your Mac.</p>
<p align="center"><code>macOS 14+</code> · <code>Apple Silicon</code> · <code>Swift + AppKit</code> · <a href="LICENSE">MIT</a></p>
<p align="center"><a href="README.md">中文</a> · <a href="CHANGELOG.md">Changelog</a> · <a href="#installation">Installation</a> · <a href="#troubleshooting">Troubleshooting</a></p>

Press **⌥A** to start. Select a window or drag a rectangle, then double-click to copy. Press **P** to keep an image above other windows or **O** to extract Chinese and English text locally.

![Annotating a sample calendar with a rectangle, an arrow, text and a numbered marker](docs/Demo.gif)

[Full-size image](docs/Preview.png) · The demo uses synthetic calendar content and the app's actual controls. The current interface is in Chinese.

## Installation

Build from source on an Apple Silicon Mac with Xcode or Apple Command Line Tools and the macOS 15 SDK or later. The deployment target is macOS 14. There are no third-party runtime dependencies.

```sh
git clone https://github.com/SbDonger/Kacha.git
cd Kacha
bash build.sh
open -R build/咔嚓.app
```

Move the selected app to Applications in Finder and open it from there. A viewfinder icon appears in the menu bar. Press **⌥A** and grant screen recording access in System Settings → Privacy & Security. Quit and reopen the app when prompted. Capture a small region and paste it into an app that accepts images to check the result.

Before upgrading, save any pins and OCR results you need. Quit the app and keep a backup. Run `git pull --ff-only` in a clean checkout, rebuild, and replace the old app. A locally signed build may require fresh permission.

## Controls

| Input | Action |
|---|---|
| ⌥A | Start capture. Change the shortcut in preferences (偏好设置). |
| Click a window or drag | Select a window or region on one display. |
| Drag an edge or corner | Resize the selection. |
| ⌘A / Arrow keys | Select the current display / move the selection or selected mark one pixel. |
| Double-click, Return, ⌘C | Copy. If copying fails, the editor stays open so you can retry or save. |
| ⌘S | Save to the configured folder. The default is PNG on the Desktop. JPG is also available. |
| ⌘Z / ⇧⌘Z | Undo / redo. Undo during a drag cancels the gesture. |
| Right-click / Esc | Go back / exit. Esc cancels the current text input while typing. |
| P | Pin above other windows. Drag to move, scroll to zoom, right-click for options and double-click to close. |
| O | Recognize Chinese and English using Apple Vision. Edit the result before copying. |

Draw rectangles, ellipses, arrows, freehand strokes, mosaics and numbered markers. Use the pointer tool to select, move or delete a mark. Undo restores the crop and its annotations together. The current capture keeps up to 100 edits.

Text wraps inside the selection. Press Return to commit. If a paste does not fit, shorten the text, reduce the font size or enlarge the selection. Oversize pastes are rejected as a whole.

## Troubleshooting

### Screen recording is enabled, but Kacha still asks for access

[Ad hoc signatures are tied to a specific build](https://developer.apple.com/documentation/technotes/tn3127-inside-code-signing-requirements). Make sure you opened the updated copy from Applications, then quit and reopen it.

1. Choose 屏幕录制权限 (Screen Recording) from the menu bar or preferences. Check System Settings first.
2. If the old permission is stale, save and close pins and OCR windows. Choose 修复旧授权 (Repair old permission).
3. Review the prompt. 重置并退出 (Reset and quit) [resets only this app's screen recording decision for the current user](https://developer.apple.com/documentation/xcode/resetting-access-to-protected-resources-in-macos).
4. Reopen the app selected in Finder, press the capture shortcut and grant access again.

### Shortcut conflict, hidden icon or login item

Close any conflicting app and click 重新注册 (Register again), or record a different shortcut. Double-click the running app in Applications to reopen preferences if you hid the menu bar icon. Turn off 登录时启动咔嚓 to stop launching at login. 退出咔嚓 quits the process and closes any pins.

## Privacy and resource use

Kacha processes images locally without uploading them or saving a screenshot history. Copied content is managed by the system clipboard. Pins and OCR results remain in their windows until closed. Mosaic is a visual effect. Crop out sensitive material and check the exported image before sharing.

On one Apple Silicon Mac running macOS 26.5.2, two samples about one minute after launch showed 11.3 MiB physical footprint (`vmmap`) and 0.0% CPU (`ps`) for 1.0.3. These were idle samples before any capture. OCR, pins and multiple displays can increase memory usage.

## Building and testing

The version comes from `Info.plist`. Set `KACHA_SIGN_IDENTITY` to the name or fingerprint of a valid code signing identity in your keychain to reuse it across builds. `KACHA_REQUIRE_IDENTITY=1` disables ad hoc signing. A failed signing attempt stops the build. The script compares the new app with the designated requirement of `/Applications/咔嚓.app` or the path specified by `KACHA_PREVIOUS_APP`. Only macOS can grant access.

| Command | Checks |
|---|---|
| `bash test.sh` | Synthetic captures, OCR, exports, interrupted gestures, history, toolbar reuse, a private pasteboard and permission reset parameters. |
| `bash annotation-test.sh` | Four font sizes, wrapped text, overflow and export alignment. |
| `bash overlay-test.sh` | Actual display transitions and resize cursors. Requires screen recording access for the terminal. Records positions without saving display frames. |
| `bash run-tests.sh basic interactions annotations overlay` | Run all of the above in one build on a graphical desktop. |
| `bash Tests/signing-test.sh` | After building, verify failed identity checks preserve the last build. |
| `bash Tests/package-test.sh` | After building, simulate failed DMG creation, verification and damaged app signatures in a temporary folder. |
| `bash package.sh` | Create and verify the DMG, replace the previous archive only on success and print SHA-256. Does not notarize the app. |

[Report a bug](https://github.com/SbDonger/Kacha/issues/new?template=bug_report.md) with steps to reproduce and expected and actual behavior. Remove private content from screenshots and logs before sharing.

[MIT License](LICENSE) © 2026 SbDonger
