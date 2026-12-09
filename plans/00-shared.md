# RexBar: shared plan

Goal: show Rex sessions, tabs and agent status on the MacBook Touch Bar, over every app, and try three layouts (A, B, C) to pick one.

## How it works

| Step | What | Where |
| --- | --- | --- |
| 1 | Agents and tools report state with OSC 7501 (idle, working, blocked, done, error) | the programs in Rex terminals |
| 2 | Rex stores one record per terminal | rex server |
| 3 | `rex do snapshot.lua --json` reads every session, tab, focused block and status record in one call, once a second | `rexbar/snapshot.lua` |
| 4 | RexBar parses the snapshot, ranks tabs blocked > error > done > working > idle | `rexbar/Sources/Rex.swift` |
| 5 | The chosen layout builds the strip | `rexbar/Sources/Variants.swift` |
| 6 | Private system-modal Touch Bar keeps it on screen over every app | `rexbar/Sources/PrivateTouchBar.swift` |
| 7 | Taps run rex commands: `session.select` on the Mac client, `rex focus`, `rex send-key`, `rex split`, `rex window new` | `rexbar/Sources/App.swift` |

Every layout starts with the Rex app icon in the esc slot (taps bring Rex to the front). No esc key: the Mac has a physical one. The Rex icon is also the Control Strip button that brings the bar back.

## Decisions

- One app, three layouts, switched from the menu bar item (rex icon, A / B / C). Fastest way to compare on real work.
- Polling, not streaming: one process per second. Upgrade path: a long-running `rex do --all` script with `rex.on("terminal.program_status_changed")`.
- "Current session": Rex has no API for the session the app is showing. RexBar treats the session whose focus changed last as current, and the session you jumped to from the bar.
- Private API: `presentSystemModalTouchBar:placement:systemTrayItemIdentifier:`, `addSystemTrayItem:`, `DFRElementSetControlStripPresenceForIdentifier`, `DFRSystemModalShowsCloseBoxWhenFrontMost`. All checked present on macOS 27.2.1. Not App Store safe; any macOS update can break them.

## Requirements

- Touch Bar setting "Touch Bar shows" must be **App Controls** (with or without Control Strip). In Expanded Control Strip mode the system does not show the bar.

## Unresolved questions

- Is a one-second lag on status changes acceptable, or move to streaming events now?
