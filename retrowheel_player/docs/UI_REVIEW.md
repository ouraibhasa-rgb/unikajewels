# UI review: dial-first update (29 Nov 2026)

Targeted changes only; the Classic look, menus and wheel are unchanged.
Screens were captured from the Linux release build (412×860 window, demo
music, a generated test audiobook). Each image shows the screen before the
change on the left and after it on the right, with numbered notes.

| | Change | Why |
|---|---|---|
| ![](screenshots/ui-review/01-main-menu.png) | Personal header; playback indicator with optional artwork at the top right | Personal touch without touching metadata; one tap or wheel route back to Now Playing from anywhere |
| ![](screenshots/ui-review/02-now-playing.png) | Book line, destination, full indicator, permanent wheel-mode label; **progress track fix** | The wheel mode was invisible until you turned it; the track was drawn only up to the play position, so at the start of a book it looked like a dot |
| ![](screenshots/ui-review/03-settings-labels.png) | Short setting names; page titled "Now Playing & Indicator" | Values cut the names off ("Playback Indic…"); the title read "Now Playing", like the player itself |
| ![](screenshots/ui-review/04-row-labels.png) | Row names get two-thirds of the width, values one-third | Names were cut at half width even when the value was short |
| ![](screenshots/ui-review/05-info-lines.png) | Explanatory lines (nothing to select, no value) may use two lines | Help sentences ended in "…" |
| ![](screenshots/ui-review/06-welcome.png) | Same rule on the welcome screen | "Your music stays on your device" was cut off |

## Checked and left alone

- Menu row height, fonts and the wheel: unchanged so muscle memory holds.
- Selectable rows stay one line (two-line rows would change how far one
  wheel notch scrolls).
- Status bar: play/pause on the left (shuffle icon moved next to it), title
  centred, indicator right; nothing else added.

## Still to check on real devices

TalkBack/VoiceOver reading of the indicator and mode label, the idle timer
with switch access, phone-size legibility at 200 % text with the full
indicator, and battery use of the indicator over an hour of playback.
