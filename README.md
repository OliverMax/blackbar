# BlackBar

A solid black menu bar and rounded black screen corners for macOS, without changing your wallpaper or system appearance.

![BlackBar on macOS](screenshot.png)

macOS has no setting for the menu bar color. "Reduce transparency" comes close, but it affects the whole interface. BlackBar changes only the menu bar and the corners.

## Features

- Black background behind the menu bar, which also hides the notch
- Black corners that fill the gaps around rounded windows
- Multiple displays, updated when you connect or disconnect one
- Starts at login, with no Dock or menu bar icon
- No admin rights, no special permissions, no need to disable SIP
- One readable shell script, compiled on your Mac

## Requirements

- macOS (tested on macOS 27 with Apple silicon; other versions are untested)
- Xcode Command Line Tools: `xcode-select --install`

## Install

Download `blackbar.sh`, then run:

```bash
bash blackbar.sh
```

Before you start, in System Settings:

- turn off **Menu Bar → Show menu bar background**
- turn off **Accessibility → Display → Reduce transparency**

Otherwise the system background can cover the black one.

To update, run the new version of the script. It replaces the old one.

## Uninstall

```bash
bash blackbar.sh uninstall
```

## Configuration

Corner size is set by one line in `blackbar.sh`:

```swift
private let cornerRadius: CGFloat = 24
```

Use a value at least as large as the corner radius of your windows, or `0` to turn the corners off. Run the script again to apply the change.

## How it works

BlackBar is a small Swift/AppKit program that draws borderless, click-through windows:

- a black strip one level below the menu bar
- four corner pieces above the wallpaper and behind all regular windows

The script installs two files and nothing else:

| File | Purpose |
| --- | --- |
| `~/.local/bin/blackbar` | the program |
| `~/Library/LaunchAgents/local.blackbar.plist` | start at login |

## Known limitations

- macOS chooses the menu bar text color. With a light wallpaper the text may turn dark and become hard to read on black.
- The strip is not shown on displays where the menu bar hides automatically.
- If another window sits behind a maximized one, you may see its edge in the corner instead of black.
