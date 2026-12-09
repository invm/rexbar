# C: focus and act

Question it answers: "what do I do next, without leaving what I'm in?"

## Layout

| Slot | Content | Tap |
| --- | --- | --- |
| Rex icon | as in shared plan | |
| here | current `session/tab` in mono | jump back to it |
| ticker | most urgent record anywhere: icon, `session/tab`, msg. Falls back to the current tab | none |
| N waiting | shown when more than one record needs attention | cycle the ticker to the next one |
| actions | blocked permission: **allow** (sends Enter), **deny** (sends Escape), **open**. Other blocked: **answer** (jump). Done or error: **open**. Nothing pending: **split**, **new tab** in the current tab | as named |

## Strengths and risks

- Approve an agent's permission prompt without switching windows.
- allow sends Enter to the block that owns the record. Claude Code's permission prompt has "Yes" selected by default, so Enter approves. Unverified for other tools: check before relying on it.
- Danger: if the prompt changed between the snapshot and the tap (up to 1 s), Enter lands on whatever is there now.

## Try it

Menu bar rex icon, pick "C: focus and act". Ask a Claude Code session to run a command it needs permission for.

## Unresolved questions

- Should allow re-read the record right before sending Enter, to close the 1 s race?
- Which tools besides Claude Code should get allow and deny?
