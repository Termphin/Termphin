# SSH, connectivity and reconnecting

Transport, host keys, jump hosts, the network monitor, reconnect behaviour and connection quality.

## SSH

`SshSessionManager` (singleton) holds the map of active sessions. What is
deliberately *not* in it lives under `lib/services/terminal/`:
`OscMarkerTracker`/`ReplayWaiter` (`osc_markers.dart` - the in-band channel for
cwd, snippet exit codes and end-of-replay), `AgentProbeCache` (in-memory only, a
probe outliving the process could outlive the binary it was compared against),
and `RemoteMuxCommands` (every agent command plus both shells' quoting rules).
None touches a tab or a session, which is what makes the Windows quoting - the
part that actually goes wrong - testable alone.

Protocol via `dartssh2`; rendering is native Flutter via the `terminal_view`
package, wrapped by the `TerminalPane` widget.

**The terminal belongs to the session, not to the pane.**
`ActiveSessionView.terminal` is a `SessionTerminal`: the `Terminal`, its
10 000 lines of scrollback and the queue that feeds its parser, parsing every
byte as it arrives whether or not a pane is mounted. `TerminalPane` binds to it
on the way in and releases it on the way out. The pane used to own the
terminal and was rebuilt on every return to the session from the last 512 KiB
of raw output; a program that redraws constantly (a spinner) filled that with
redraws, and everything said before it was gone. Three things follow:

- **No replay on mount, so nothing happens twice.** A query the program sent
  is answered once, when it arrives - by the pane if one is bound, otherwise
  through `SessionTerminal.onReply` straight to the transport, not noted as
  input. Only an agent replay is still parsed as a replay
  (`SessionTerminal.replaying`), which is what keeps an OSC 52 copy or a query
  inside it from firing again.
- **A replay starts a new terminal** (`ActiveSessionView.restartTerminal`)
  rather than clearing the old one, because the held pane is still drawing the
  old one while the next gets ready. `bind` is last-wins and `release` only
  lets go for the current owner, for the same overlap.
- **A resize to the size it already has is not a resize.** `Terminal.resize`
  resets the scroll margins whatever the size; a pane mounting on a terminal
  some program is drawing would take its scroll region away with no
  window-change to make it set one again. `SessionTerminal`'s terminal only
  reports such a call.
- **One budget for parsing, shared.** `TerminalParseScheduler` gives every
  turn of the event loop one slice - a third of a frame at the display's
  refresh rate, so 2.5 ms at 120 Hz - to the terminals a pane is bound to
  first, the rest in what is left; when nothing on screen is waiting, the
  others get half a slice once a frame. Each terminal pacing itself was right
  while only the one on screen parsed; with every session parsing, three
  busy ones in the background each took their own slice between two frames.
  A terminal a megabyte behind is treated as on screen.

`SftpService` is the SFTP file
operations, `LockService` the PIN/biometric lock over `local_auth`. The PIN hash is
PBKDF2 at 20k rounds, chosen for how long an unlock takes rather than against
an attacker - a 4-digit keyspace is not protected by rounds, and 100k held a
correct PIN on screen for seconds on a budget phone; an older record is
rewritten after the unlock, not before it. What slows guessing is
`attemptPin`'s lockout: three free tries, then 30 s doubling to 15 min, kept
in preferences so closing the app does not reset it. A PIN is 4 to 6
digits; its length is stored beside the hash (`pinLength`, 4 when absent,
since every earlier PIN had 4), so the lock screen draws that many dots and
checks on the last digit instead of asking for a confirm tap.

`SshService` is the low-level SSH/SFTP layer. **The cipher proposal is ours, not
dartssh2's default** (`kSshCipherPreference`): the library leads with AES-GCM,
which pointycastle does at ~1.2 MB/s against ~59 for AES-CTR and ~84 for
ChaCha20 - measured, and exactly the ceiling every SFTP transfer used to sit at.
ChaCha20-Poly1305 first, then CTR, GCM last for a server that offers nothing
else. Nothing weaker: CTR is paired with encrypt-then-MAC and CBC stays off the
list.

`disconnect()` never awaits `Socket.close()` directly - it half-closes and
completes when the peer closes back, which a vanished peer never does. The
reconnect path awaits that teardown, so an unbounded wait is a reconnect that
never starts: `_closeSocket()` caps the graceful close at two seconds and then
calls `destroy()`.


## Host key verification

`SshService` passes `onVerifyHostKey`; without it dartssh2 accepts every key it
is handed. Pins live in `KnownHostsStore`, keyed the way OpenSSH keys
`known_hosts` - by address, port **and** key type, since a server legitimately
offers several keys. The record set is sealed with `SecretCipher`: the
fingerprint is public, but a writable plaintext file would let an attacker
replace the pin and turn the check into a rubber stamp.

- **Fails closed.** No prompt to raise means no way to establish trust, so the
  connection does not happen. Short-lived connections (`_withTemporaryClient`,
  for a session list or a rename) carry the same prompts as a tab, since the
  first contact with a host can just as easily happen there.
- **Connect once** (`HostKeyAnswer.once`) pins nothing and leaves an old pin as
  it was. `TrustedOnce` keeps that exact key in memory for as long as the tab is
  open, so its reconnects and the short connections beside it do not ask again;
  closing or detaching the tab forgets it, and so does leaving the app.
- `showHostKeyPrompt` (`host_key_dialog.dart`) reaches the root `navigatorKey`
  and is installed onto `SshSessionManager` from `main.dart`, not imported by it
  - the manager stays platform-neutral.
- The pin is keyed against the address actually **reached**, not the profile's
  nominal host; `fallbackHosts` reaches several machines, each with its own key.
- A legitimately rotated key is un-pinned from Settings → Known hosts. The
  mid-connect scare dialog is not where "read the fine print" belongs.
- Time spent in a prompt is handed back to the auth timeout (`_promptedFor` /
  `_awaitAuthenticated`) - that timeout is about an unresponsive server, not
  about a question we asked.

**Keyboard-interactive** (`answerUserInfoRequest`) puts the server's prompts on
screen via `showKeyboardInteractivePrompt`. It used to return blanks, which
locked out every host configured for 2FA/TOTP or PAM passwords. A round with
**no** prompts is still answered silently - Tailscale sends one as an
informational step.

**A password typed for a tab is kept in memory while the tab is open**
(`typed_passwords.dart`), so a reconnect does not ask again. It is never
written anywhere, goes with the tab, and is forgotten when the server refuses
it.

**An RSA key and an old server** (OpenSSH before 7.2) agree on no signature the
app will make. `SshFailureReason.rsaKeyOldServer` says so instead of a refused
sign-in, when RSA is all there was to offer.

**Jump hosts** (`SshProfile.jumpHostProfileId`) are OpenSSH's `ProxyJump` - a
profile rather than a bare address, because a bastion has its own credentials,
key and host key. `SshService._transportOpener` returns either the plain socket
connector or a `forwardLocal` channel over a bastion session, built **once**
outside the candidate retry loop, so every fallback address is a channel on that
one session. Chains recurse and are cut off at `_maxJumpDepth`. The session with
the target is still end-to-end encrypted and its host key still checked. The
profile form excludes any candidate whose chain comes back to the profile being
edited.


## Tunnels

`TunnelManager` (singleton) keeps every tunnel that is on, whether or not the
machine has a terminal open. It holds one link per machine: the connection of
an open session where there is one, else a connection of its own, closed with
the last tunnel. Closing that session hands its tunnels to a new link.

- **The port here is ours.** `TunnelManager` binds the local port itself and
  opens a channel per connection through `SshService.openForwardChannel`, so
  the port stays open while the connection behind it is being replaced. A port
  on the server comes from `SshService.listenOnServer` and is asked for again
  on each new connection.
- **Only a tunnel the user turned on may ask.** Passwords, codes and host keys
  are prompted for on that attempt alone. A reconnect that would have to ask
  ends in `needsSignIn` and waits for a tap, instead of raising a dialog over
  whatever is on screen. A password typed for the session they shared is taken
  over (`TypedPasswords.learnFrom`), so they go on after it closes.
- **A session reconnects first.** A machine with an open session gets
  `sessionHeadStart` to come back before its tunnels dial for themselves, or
  one drop would sign in twice.
- **Tunnels that start with the machine** go on when its first session
  connects and off with its last. One the user turned off stays off when the
  session reconnects, and one they turned on by hand outlives the session.
- What is on is not remembered across a restart of the app. iOS suspends the
  app and its ports soon after it leaves the screen; `setForeground` and
  `comeBack` open them again on the way back.
- A port on the server that was open once and is refused after a reconnect is
  asked for again with growing pauses: the server may not have noticed yet
  that the old connection is gone.
- **A tunnel made in a session is there for the session**
  (`sessionTunnelsProvider`, memory only): it is turned off and gone when the
  last tab of its machine closes. "Save" on its card, or "Keep after the session" in
  the form, makes it a saved one without turning it off. A quick connection
  has no saved machine, so its tunnels cannot be kept.
- An error names what to change: the port and whichever tunnel holds it, a
  port the system keeps to itself, a server that refuses, nobody answering at
  the far end.

## Certificates

A key can have certificates (`SshCertificate`): its public half signed by an
authority the servers trust (`TrustedUserCAKeys`).

- **They belong to the key, not to the machine**, and which key is read from the
  certificate itself, so nobody picks one. A new one from the same authority
  replaces the old; another authority's stands beside it. The machine form only
  shows where the certificate stands.
- **`orderedIdentities` sets the order**, since a server allows a handful of
  attempts: certificates in date that name the username, the others in date,
  the plain key, and last those out of date by this device's clock, which may
  be the one that is wrong.
- **An expired one is said so** (`SshFailureReason.certificateExpired`) only
  after the server refused the key: the server itself just says no, and the
  plain key may still be let in.
- A key pasted into a machine has none, and "Copy key to server" checks the
  key without them, or a certificate would pass for the copied key.

## Copying a key to a server

"Copy key to server" is `ssh-copy-id`: `showCopyKeySheet`, from a key's menu,
the machine form's key section and the dialog a new key ends in, over `SshSessionManager.copyKeyToServer`.

- **The login is for this copy alone.** The machine's own, a password or
  another key goes into a copy of the profile, and nothing is written back.
  It always connects anew: a tab's connection signed in some other way, and
  would hide a wrong password. The machine's own login is not offered where it
  is the very key being copied.
- **It only adds** (`addAuthorizedKeyCommand`). A key already listed stays as
  it is, options included; password sign-in is never switched off.
- **Then it signs in with the key alone**, asking nothing: were the server's
  own prompt let through, a password typed there would pass for the key
  working. A key locked with a passphrase nobody gave is left unchecked.
- **Not on Windows**, which keeps administrators' keys in another file with
  permissions of its own; the sheet says so.
- The command is a single line without backslashes of the user's, so it reads
  the same through sh, fish and csh. `test/live/live_copy_key_test.dart` runs
  it against a real server.

## Connectivity

`NetworkMonitor` reports interface state, not reachability, plus an `onRegained`
signal a parked reconnect waits on. Its cached reading cannot be trusted after a
background stint: a frozen process misses `connectivity_plus` broadcasts, which
are dropped rather than queued, so a device that went offline and came back
reads as permanently offline and parks every reconnect against a comeback that
already happened. `refresh()` re-probes and fires `onRegained` if the reading
flipped; `main.dart`'s resume hook calls it next to `dropDeadSessions()`, and
`SshConnectionNotifier` polls every 20s while a retry is parked. **A park with
no timer and no pending event is the bug to watch for.**

`onHandover` fires when the set of live interfaces changes while online (WiFi
to mobile, one of two dropping out). A socket bound to the address that left
goes silent instead of erroring, so `main.dart` answers it - and every resume -
with `SshSessionManager.probeSessions()`: a ping now, and the link given up
unless something arrives within 10 round trips, clamped to 1.5-5s. A resume
used to wait the full 5s in case the radio was still waking, but on iOS the
link has usually died while the app was frozen, and that wait made reopening
a tab slower than quitting and relaunching the app; a wrong call costs only a
resume, which waits on the same radio. Only agent-backed sessions are probed;
on a plain one a wrong call kills the shell.


## Reconnecting

- **Retries never run out while the failure can pass.**
  `SshConnectionNotifier.reconnectDelay` is 0, 1, 2, 4, 8, 16, then 30s. A
  failure no retry can fix (`SshFailureReason.isPermanent`: auth, host key,
  key, a jump host's config, the local-network permission) ends on the error
  card at once instead. A jump host's failure counts as whatever the bastion's
  own reason was (`SshConnectException.hopReason`).
- **A connection closed before sign-in is over is not a refused login.**
  dartssh2 reports every such close as the same `SSHAuthAbortError` - a phone
  losing its network as much as a host key the user turned down - and keeps the
  cause in its `reason`. `SshService.abortedSignIn` retries only a close with no
  cause or a socket error (`handshakeDropped`); anything wider would ask about
  a refused key again and again. Nor is one retried once the user has been
  asked for a password or a code, which the next attempt would only ask for
  again. Eight early closes in a row are taken for the server's answer.
- **A first connect starts over on an event, never on a timer.** Its error card
  keeps `SshConnectionState.canRetry`, and it connects again when the network
  comes back or changes (a VPN turned on), or the app does. With no network
  the card says so and `waitingForNetwork` runs the same 20s recheck.
- **A restored tab outlives a failure that can pass.** `TerminalScreen` forgets
  a tab it pulled in by itself only when `canRetry` is false, and
  `startSession` leaves a failed tab that has a record as an offline row.
- **Coming back on screen restarts the backoff.** A countdown is frozen with
  the process and would otherwise carry on after the resume;
  `SshSessionManager.onReturned` makes it retry at once from attempt 1, the way
  `NetworkMonitor.onRegained` does. A retry parked on the network is the
  monitor's to wake.
- **An attempt in flight is made again, not waited out.** On a new network, and
  on a return for an attempt older than the last time the app went away
  (`SshSessionManager.timesLeft`), `abandonConnect` ends it at once instead of
  after its 30s. Only while `SshService.isReaching`: once the server let us in,
  or the user has been asked something, it is left to finish. A connect that
  finds one in flight joins it - attaching to its unfinished session is how a
  tab once said "connected" with nothing behind it.
- **The terminal stays on screen, and nothing else moves.** While
  reconnecting, `SessionView` keeps the last live pane (`_heldFrame`) as it was,
  with `ReconnectingIndicator` in place of the quality pill as the only sign, and
  after a replay attach keeps it over the new pane until that one is ready. No
  dimming, and `TerminalScreen` counts reconnecting as live so the key toolbar
  and dock stay - taking the toolbar away resizes the pane, which the shell
  would redraw for. The pane lives under a `ValueKey(attachId)` in one `Stack`,
  which is what lets both be there at once without losing state.
- **Typing is held, not lost.** `ReconnectInputBuffer` keeps printable text
  only - no Enter, no control key, no escape sequence, a chunk carrying any of
  them dropped whole - and backspace edits what is held. Never while a
  full-screen program has the alt buffer, where plain keys are commands. A
  dropped key ends what can be held, since what follows an Enter belongs to the
  next line; Ctrl+C and Ctrl+U start it over. Sent
  once the terminal is back to show the echo; dropped if the session is not.
- **Resume instead of replay.** The agent (0.12.0+) numbers its raw output and
  ends every replay with `OSC 5383;termphin-offset;<epoch>:<n>`;
  `OutputOffsetCounter` counts on from there into
  `ActiveSessionView.outputPosition`. The epoch is per master, so a position
  kept from a master that crashed or was restored is never read against the
  new one's numbering. A reconnect then attaches with
  `--replay --resume <epoch>:<n>` on the **same** `ActiveSessionView`, so
  the pane keeps listening and gets only what it missed, and `attachId` is not
  bumped. Output is staged until the end marker says which happened: a
  `resume-end` is delivered, a `replay-end` (offset gone, or a master older than
  the flag) restarts the session's terminal from the replay and remounts as
  before. Unix only -
  `SshSessionManager.canResume` refuses PowerShell, whose ConPTY re-renders
  output so the counts cannot match. A failed resume leaves the session dropped
  but resumable from the same position, since the position only moves once
  output is delivered.
- **Another device's changes arrive too.** An attached session renamed
  elsewhere is announced as `OSC 5388;termphin-name;<name>`; the marker is only
  a hint, since anything on the server can print one, so the new name is taken
  after the server's own session list confirms it. When a session ends on the
  server its tab goes, with a word on what is shown instead. The attach
  client's exit code tells that from a failure; Windows' SSH server reports 0
  for every command with a terminal, so there the code follows as
  `OSC 5389;termphin-attach;<code>`, and after a failure the session list
  decides between a reconnect and closing the tab. A session on this computer
  is told apart the same way, by its attach process's exit code.

## Connection quality

`KeepalivePinger` is the keepalive loop and times every round trip into
`SshService.quality` (`ConnectionQuality`); output from the server counts as
hearing from it too. Every 5s while the app is on screen, 15s in the background
(`SshSessionManager.setForeground`, from `main.dart`'s lifecycle hooks). It
never has two of its own pings out, so each round trip is timed from its own
send; the receipts predictive echo asks for share the same in-order reply
queue and do not disturb that. The silence limit depends on what giving up
costs: 45s for a plain session, whose shell dies with the transport; for one
the agent keeps, 30 median round trips clamped to 15-30s, since a wrong call
there only costs a replay. A fresh transport pings once its replay is in
(`measureLatency`), so there is a round trip to scale by from the start.

- **Shown only when bad.** `ConnectionQualityPill` sits over the top-right of
  the terminal - over it, not beside it, since taking room from the pane resizes
  the remote pty. Red "No reply for Ns" once a ping is 5s out with nothing
  heard; amber "Slow connection" when the median of the last five round trips
  is over 300ms (clears at 200). A median, and stall-length replies left out,
  so one hiccup neither raises it nor keeps it up after recovery.
- A tap on the pill opens the connection log (`showConnectionLogSheet`), the
  same sheet the tab's three-dot menu and the dock's `viewLog` action open.
  Just the log: a details sheet with latency numbers and a chart was tried and
  dropped as more than anyone needed.
