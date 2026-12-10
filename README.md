# macos-app-cycle

One command per app for macOS hotkeys: switch to the app, or, if it is already in front,
go to its next window. It only uses windows on the display under the mouse pointer, so
with several monitors you stay on the one you are working on.

```sh
macos-app-cycle "/Applications/Visual Studio Code.app"
```

## What it does

The **active display** is the one under the mouse pointer.

| Situation | Result |
|---|---|
| App not in front | Switches to it, bringing forward its front-most window on the active display. If it has no window there, the app opens as usual. Not running: it is launched. |
| App in front, its current window on the active display | Raises its back-most window there, so repeated presses visit every window on that display. |
| App in front, its current window on another display | Brings forward its front-most window on the active display. |
| App in front, no window on the active display | Cycles on the display of its current window. |
| App in front with no windows | Reopens it (most apps create a new window). |

Minimized windows and windows on other Spaces are skipped.

A run takes about 10 ms. Most of that is the first Accessibility request to the app,
which costs the same in any language.

## Install

Needs the Swift compiler from Xcode or the Command Line Tools.

```sh
git clone https://github.com/7rulnik/macos-app-cycle.git
cd macos-app-cycle
make install            # → ~/.local/bin/macos-app-cycle (PREFIX=/usr/local to change)
```

## Usage

Bind a hotkey per app to the command, using any tool that can run a shell command on a
hotkey, and pass the path of the app's bundle.

The tool decides what to do from the app that is in front when it runs, so whatever runs
it must not take focus itself. A hotkey daemon, or a launcher whose window does not
activate it, works. A launcher that brings its own window into focus becomes the front
app, and the target app is then never seen as already in front.

The app that runs the command needs Accessibility permission: System Settings → Privacy &
Security → Accessibility, called **Device Control and Data Access** on macOS 27. Without
it, switching still works, but cycling fails: the command exits with an error and opens
that settings page. Add the app with **+** and switch it on.

If the app is already listed and switched on but cycling still fails, remove it with **−**
and add it again. macOS ties the permission to the app's code signature, so an app that
was rebuilt or re-signed keeps a stale entry.

## Debugging

```sh
touch ~/Library/Logs/macos-app-cycle.debug   # each run appends to ~/Library/Logs/macos-app-cycle.log
rm ~/Library/Logs/macos-app-cycle.debug      # turn it off
```

## License

MIT
