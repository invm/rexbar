# B: session rail

Question it answers: "where is everything, and what state is each part in?"

## Layout

| Slot | Content | Tap |
| --- | --- | --- |
| Rex icon | as in shared plan | |
| current session | its name in mono, then one key per tab: state icon and tab label; the active tab is lighter; a blocked tab is brass | jump to that tab |
| other sessions | one key each: name, then one bar per tab colored by state (brass blocked, rose error, green done, white working, grey idle). Lighter key when something in it is blocked | jump to that session's most urgent tab |

## Strengths and risks

- Works as a tab switcher even when nothing is running.
- Tab labels come from Rex window labels. Unnamed tabs ("Window 1a2b") show the app name or "tab N". Name your tabs for this layout to shine.
- Many sessions or tabs will clip on the right.

## Try it

Menu bar rex icon, pick "B: session rail".

## Unresolved questions

- Should tapping another session open its active tab instead of its most urgent tab?
- Is the "current session" guess (last focus change) right often enough?
