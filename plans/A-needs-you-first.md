# A: needs you first

Question it answers: "which agent needs me right now?"

## Layout

| Slot | Content | Tap |
| --- | --- | --- |
| Rex icon | as in shared plan | |
| Rex icon | Rex app icon | bring Rex to front |
| chips | every tab that is not idle, across all sessions, most urgent first: icon, `session/tab` in mono, the program's msg or the state | jump to that tab (select session, focus the record's block, activate Rex) |
| empty | "nothing needs you" and the idle tab count | none |

Blocked chips are solid brass with dark text. Errors are rose. Done has a green check. Working has a dotted circle.

## Strengths and risks

- Best when several agents run in parallel: the waiting one is always leftmost.
- Overflow: past about 3 chips the rest are clipped, least urgent first.
- No sense of "where am I": the current tab is not shown unless it is busy.

## Try it

Menu bar rex icon, pick "A: needs you first". Start two Claude Code sessions in different Rex tabs and let one ask for permission.

## Unresolved questions

- Should done chips disappear after you jump to them, or stay until the program clears them?
- Show working chips at all, or only blocked, error and done?
