# Dial-first navigation map

One rule set everywhere: **the wheel moves through what is on screen; it only
changes sound (volume or position) on player screens.** Lists never change
volume or seek. Every action is also reachable by keyboard, D-pad/TV remote,
touch and screen reader.

## The wheel

| Input | Short press / turn | Long press / hold |
|---|---|---|
| Turn clockwise / anticlockwise | Down / up a list, or louder / softer (player screens), or forward / back (Seek mode) | — |
| Centre | Select. On Now Playing: switch the wheel between **Volume** and **Seek** (video: full screen) | Options for the highlighted item (Play Next, Add to Playlist, Favourite, Lyrics…). On Now Playing: Now Playing options |
| MENU (top) | Back one screen. On Now Playing in Seek mode: back to Volume first | Same as a press |
| ⏯ (bottom) | Play / pause | Same as a press |
| ⏭ / ⏮ | Next / previous track (previous restarts the track after a few seconds) | Fast-forward / rewind 5 s every 0.28 s while held |
| Status-bar indicator (top right) | Opens Now Playing | — |

**Acceleration.** 24 notches per full turn. Notches less than 45 ms apart move
2 items, less than 22 ms apart move 4, so a fast spin flies through long
lists; a slow turn always moves exactly one. Volume moves 2.5 % per notch on
Now Playing (2 % on the Compact and Dim players). Seek moves 1/120 of the
track per notch, at least 2 s and at most 15 s.

**Now Playing focus modes.** A label above the progress bar always says
which mode is active: *Wheel: Volume · Centre: seek* or *Wheel: Seek ·
Centre: volume* (highlighted). Screen readers announce the change.

## Same actions on other inputs

| Action | Keyboard | TV remote / D-pad | Touch | Screen reader |
|---|---|---|---|---|
| Move | ↑ ↓ | ↑ ↓ | Drag around the wheel, or scroll the list | Swipe to item |
| Select | Enter | OK | Tap the row or centre | Double-tap |
| Options | Shift+Enter or Menu key | Hold OK | Long-press row or centre | Actions menu / long double-tap |
| Back | Esc or Backspace | Back | MENU, system back gesture | Back gesture / Escape |
| Play/pause | Space, media key | Play/pause | ⏯ | ⏯ button |
| Next / previous | → ← (hold to seek 5 s) | → ← / media keys | ⏭ ⏮ (hold to seek) | Buttons |

While typing in a text field, only Esc and ↑ ↓ act as wheel keys; all other
keys type.

## Now Playing as home

- Starting something from a list opens Now Playing. MENU returns to the
  exact list and highlighted row.
- *Now Playing* stays in the main menu while something is loaded, and the
  status-bar indicator opens it from anywhere.
- Reopening the app during an active session returns to Now Playing (paused).
- **Return to Now Playing** (Settings › Now Playing & Indicator › Auto Return): Off, 15,
  30 (default) or 60 s without input while playing. Any wheel turn, key,
  tap or scroll restarts the count. It never acts while you type, edit a
  playlist or pick songs, set up a transfer or pairing, answer a question
  (screens ending in "?"), watch full-screen video, use a screen reader or
  switch access, or when the app is in the background; it never brings the
  app forward or wakes the screen, and does nothing once playback has ended.
  If Now Playing is already open underneath (for example you opened its
  options), it leaves you where you are.

## Implementation pointers

`lib/ui/widgets/click_wheel.dart` (gestures, acceleration),
`lib/ui/shell.dart` (keys), `lib/ui/pages/now_playing_page.dart` (modes),
`lib/ui/idle_return.dart` (idle rules, `IdleExempt` in `lib/nav/nav.dart`).
Tests: `test/home_test.dart`, `test/ui_test.dart`, `test/models_test.dart` (wheel geometry), `test/tv_test.dart` (remote keys).
