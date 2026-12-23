#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-only
#
# BlackBar: a black menu bar background and black screen corners for macOS.
#   bash blackbar.sh            build, start and launch at login
#   bash blackbar.sh uninstall  stop and remove
set -euo pipefail

LABEL="local.blackbar"
BIN="$HOME/.local/bin/blackbar"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
DOMAIN="gui/$(id -u)"

stop_agent() {
  launchctl bootout "$DOMAIN/$LABEL" 2>/dev/null || true
  # bootout is asynchronous: wait until the agent is really unloaded
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    launchctl print "$DOMAIN/$LABEL" >/dev/null 2>&1 || return 0
    sleep 0.3
  done
}

if [[ "${1:-}" == "uninstall" ]]; then
  stop_agent
  rm -f "$BIN" "$PLIST"
  echo "BlackBar removed."
  exit 0
fi

if ! xcode-select -p >/dev/null 2>&1; then
  echo "Command Line Tools are required. Install them with: xcode-select --install"
  exit 1
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

cat > "$TMP/main.swift" <<'SWIFT'
import AppKit

// By default macOS moves windows down so they don't overlap the menu bar.
// We want exactly that overlap, so return the frame unchanged.
final class BarWindow: NSWindow {
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }
}

// A black corner: a square with a quarter circle cut out of it.
final class CornerView: NSView {
    // Circle center: the corner of the square that faces the middle of the screen
    var center = NSPoint.zero

    override func draw(_ dirtyRect: NSRect) {
        let radius = bounds.width
        let path = NSBezierPath(rect: bounds)
        path.appendOval(in: NSRect(
            x: center.x - radius,
            y: center.y - radius,
            width: radius * 2,
            height: radius * 2
        ))
        path.windingRule = .evenOdd
        NSColor.black.setFill()
        path.fill()
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    // Corner radius in points. Should be at least the corner radius of your windows;
    // 0 turns the corners off.
    private let cornerRadius: CGFloat = 24

    private var windows: [NSWindow] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Display connected, resolution changed, etc.
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(rebuild),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
        rebuild()
    }

    @objc private func rebuild() {
        windows.forEach { $0.orderOut(nil) }
        windows = NSScreen.screens.flatMap { screen in
            [makeBar(for: screen)].compactMap { $0 } + makeCorners(for: screen)
        }
    }

    private func makeBar(for screen: NSScreen) -> NSWindow? {
        // Menu bar height; 0 if this screen has no menu bar or it hides automatically
        let height = screen.frame.maxY - screen.visibleFrame.maxY
        guard height > 0 else { return nil }

        let frame = NSRect(
            x: screen.frame.minX,
            y: screen.frame.maxY - height,
            width: screen.frame.width,
            height: height
        )
        // Right below the menu bar level, but above regular windows
        let window = makeWindow(frame: frame, level: NSWindow.Level.mainMenu.rawValue - 1)
        window.backgroundColor = .black
        window.isOpaque = true
        window.orderFrontRegardless()
        return window
    }

    private func makeCorners(for screen: NSScreen) -> [NSWindow] {
        let r = cornerRadius
        guard r > 0 else { return [] }

        let left = screen.frame.minX
        let right = screen.frame.maxX - r
        let bottom = screen.frame.minY
        let top = screen.visibleFrame.maxY - r // right under the menu bar

        let corners: [(origin: NSPoint, center: NSPoint)] = [
            (NSPoint(x: left, y: bottom), NSPoint(x: r, y: r)),
            (NSPoint(x: right, y: bottom), NSPoint(x: 0, y: r)),
            (NSPoint(x: left, y: top), NSPoint(x: r, y: 0)),
            (NSPoint(x: right, y: top), NSPoint(x: 0, y: 0)),
        ]
        return corners.map { corner in
            let size = NSSize(width: r, height: r)
            // Above the wallpaper, but behind all regular windows
            let window = makeWindow(
                frame: NSRect(origin: corner.origin, size: size),
                level: NSWindow.Level.normal.rawValue - 1
            )
            window.backgroundColor = .clear
            window.isOpaque = false
            let view = CornerView(frame: NSRect(origin: .zero, size: size))
            view.center = corner.center
            window.contentView = view
            window.orderFrontRegardless()
            return window
        }
    }

    private func makeWindow(frame: NSRect, level: Int) -> NSWindow {
        let window = BarWindow(
            contentRect: frame,
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.level = NSWindow.Level(rawValue: level)
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        window.setFrame(frame, display: true)
        return window
    }
}

@main
@MainActor
enum BlackBar {
    // NSApplication holds its delegate weakly, so keep a strong reference here
    static let delegate = AppDelegate()

    static func main() {
        let app = NSApplication.shared
        app.delegate = delegate
        app.setActivationPolicy(.accessory) // no Dock icon
        app.run()
    }
}
SWIFT

echo "Building..."
xcrun swiftc -O -parse-as-library "$TMP/main.swift" -o "$TMP/blackbar"

stop_agent
mkdir -p "$(dirname "$BIN")" "$(dirname "$PLIST")"
mv -f "$TMP/blackbar" "$BIN"

cat > "$PLIST" <<PLIST_EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key><array><string>$BIN</string></array>
  <key>RunAtLoad</key><true/>
  <key>LimitLoadToSessionType</key><string>Aqua</string>
</dict>
</plist>
PLIST_EOF

launchctl bootstrap "$DOMAIN" "$PLIST"
echo "Done: BlackBar is running and will start at login."
