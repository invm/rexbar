# RexBar

Your Rex tabs on the MacBook Pro Touch Bar, live, over every app.

![RexBar on the Touch Bar](docs/touchbar.png)

See which agent is working, which one is done and which one is waiting for you, without leaving the app you are in. Tap a tab to jump straight to it.

RexBar is an unofficial companion app. It is not made by or affiliated with Superlogical.

## What you see

| Key | Shows | Tap |
| --- | --- | --- |
| Rex icon | Your Rex app icon, in the esc slot | Bring Rex to the front |
| Session chip | The session you are in | Open Rex's session switcher |
| Tab keys | One per tab in the current session, named by its first 10 characters; the tab you are on is lit | Jump to that tab |

Each tab key carries the state its program reports:

| Icon | State |
| --- | --- |
| Spinning ring | Working |
| Brass key with pause icon | Waiting for you: a permission, a question or a sign-in |
| Green check | Done |
| Red octagon | Failed |
| Dash | Idle |
| Blue dot | Finished while you were on another tab; clears when you open it |

States come from programs that report their status to Rex (OSC 7501), such as coding agents. Tabs without one show as idle.

## Requirements

- A MacBook Pro with a Touch Bar
- macOS 13 or later
- Rex, running
- Xcode Command Line Tools (`xcode-select --install`) to build

## Install

Download `RexBar.zip` from [Releases](https://github.com/invm/rexbar/releases/latest), unzip it and move `RexBar.app` to Applications. RexBar is not notarized, so macOS blocks it the first time. Clear the block once:

```sh
xattr -dr com.apple.quarantine /Applications/RexBar.app
```

Or open it, then click Open Anyway in System Settings, Privacy & Security.

### Build from source

```sh
git clone https://github.com/invm/rexbar.git
cd rexbar
./rexbar/build.sh
open rexbar/build/RexBar.app
```

Then, in System Settings, Keyboard, Touch Bar Settings, set **Touch Bar shows** to **App Controls**. In Expanded Control Strip mode macOS hides every app's bar, RexBar included.

To start RexBar at login, add `RexBar.app` in System Settings, General, Login Items.

## Use

RexBar lives in the menu bar as the Rex icon:

| Menu item | Does |
| --- | --- |
| Hide Control Strip | Gives RexBar the full width of the Touch Bar |
| Show Bar | Brings RexBar back if another app's bar took over |
| Quit RexBar | Quits |

The Rex icon in the Control Strip also brings the bar back.

## How it works

```mermaid
flowchart LR
    A[Programs in Rex tabs] -- OSC 7501 status --> B[Rex server]
    B -- rex events --> C[RexBar]
    C -- rex do snapshot.lua --> B
    C --> D[Touch Bar]
    D -- tap --> C
    C -- session.select / focus --> E[Rex app]
```

- RexBar listens to `rex events` and, on every change, reads all sessions, tabs and status records in one `rex do` call (`rexbar/snapshot.lua`). A one-second poll backs it up.
- Rex does not report which session its window is showing. RexBar treats the session where focus changed last as the current one.
- Showing a bar over every app needs private Touch Bar calls (`rexbar/Sources/PrivateTouchBar.swift`). Any macOS update can remove them, and they keep RexBar out of the App Store.

| File | Role |
| --- | --- |
| `rexbar/Sources/App.swift` | App lifecycle, menu, event stream, taps |
| `rexbar/Sources/Bar.swift` | The keys on the bar |
| `rexbar/Sources/Rex.swift` | Runs the `rex` CLI and parses the snapshot |
| `rexbar/Sources/PrivateTouchBar.swift` | Private Touch Bar calls |
| `rexbar/snapshot.lua` | One-call snapshot of sessions, tabs and statuses |

## Configuration

RexBar finds the `rex` CLI inside Rex, then in `/opt/homebrew/bin` and `/usr/local/bin`. To use another one:

```sh
REXBAR_REX=/path/to/rex open rexbar/build/RexBar.app
```

## Troubleshooting

| Problem | Fix |
| --- | --- |
| The Touch Bar shows only brightness and volume | Set Touch Bar shows to App Controls |
| RexBar disappeared after switching apps | Tap the Rex icon in the Control Strip, or Show Bar in the menu |
| The bar shows the wrong session | Click into a tab of the session you want; RexBar follows the last focus change |
| `open` fails with error -10825 | Rebuild with `./rexbar/build.sh`; it targets macOS 13 |

## Uninstall

Quit RexBar from the menu bar and delete `rexbar/build/RexBar.app`. RexBar stores one setting, which you can remove with `defaults delete dev.touchbar.rexbar`.

## Changelog

See [CHANGELOG.md](CHANGELOG.md).

## License

Public domain, under the [Unlicense](LICENSE). Do anything you want with it.
