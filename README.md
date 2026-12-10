# macos-app-cycle

One command per app for keyboard launchers on macOS: switch to the app, or, if it is
already in front, go to its next window. It only uses windows on the display under the
mouse pointer, so with several monitors you stay on the one you are working on.

```sh
macos-app-cycle "/Applications/Visual Studio Code.app"
```

Built for [Leader Key](https://github.com/mikker/LeaderKey), but any launcher that can
run a shell command works.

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

The app that runs the command (your launcher) needs Accessibility permission:
System Settings → Privacy & Security → Accessibility. Without it, switching still works,
but cycling fails with an error saying so.

## Leader Key

Use a **command** action instead of an **application** action. `iconPath` and `label`
keep the app's icon and name in the cheatsheet:

```json
{
  "key": "c",
  "type": "command",
  "value": "~/.local/bin/macos-app-cycle '/Applications/Visual Studio Code.app'",
  "label": "Visual Studio Code",
  "iconPath": "/Applications/Visual Studio Code.app"
}
```

Leader Key runs commands through `$SHELL -c`, and its panel does not take focus from the
app you are in, so the command sees that app as the frontmost one.

### Hold the leader to keep cycling

In stock Leader Key the panel closes after each action, so cycling means pressing the
leader key again every time. The
[`personal-patches`](https://github.com/7rulnik/LeaderKey/tree/personal-patches) branch
of my Leader Key fork adds:

- **Hold to repeat:** while the leader key is held, actions run immediately and the
  panel stays open: hold the leader and tap `c c c` to walk through the windows, release
  to close.
- **No fade-out delay:** the Mini theme no longer waits for its 50 ms fade-out before
  running an action.

## Debugging

```sh
touch ~/Library/Logs/macos-app-cycle.debug   # each run appends to ~/Library/Logs/macos-app-cycle.log
rm ~/Library/Logs/macos-app-cycle.debug      # turn it off
```

## License

MIT
