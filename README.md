# touchbar

Rex sessions, tabs and agent status on the MacBook Touch Bar.

- `prototype/rex-touchbar.prototype.html`: the browser prototype of the three layouts.
- `plans/`: the shared plan and one plan per layout.
- `rexbar/`: the native app.

## Run

1. System Settings, Keyboard, Touch Bar Settings: set "Touch Bar shows" to **App Controls**.
2. `./rexbar/build.sh && open rexbar/build/RexBar.app`
3. Switch layouts from the rex icon in the menu bar (A, B, C). Hide Control Strip gives the bar the full width.
Quit from the menu bar item.
