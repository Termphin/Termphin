# SFTP transfers

Downloads, uploads, copy and move, and where a download lands on each platform.

Every SFTP download and upload runs through one path. `CancelToken` stops one:
`isCancelled` for loops, `whenCancelled` so a stalled read aborts mid-chunk, and
`TransferCancelled` whose `toString` is the `sftp.errors.cancelled` key so
`resolveSftpError` needs no special case. `interrupt` stops it the same way
for the system rather than the user: `TransferInterrupted` is a failure and
says so. `SftpService` reports bytes, not
fractions - the bar needs sizes and a rate. `DownloadService` turns that into
`TransferProgress`.

Uploads from the terminal, the browser and the share screen are all one
`uploadBatch` (`upload_batch.dart`): it makes missing folders, sends the files
one by one behind one notification and adds their progress up. The terminal
and the share screen settle names and overwrites with `planUploads` first; the
browser asks once per dropped folder instead of once per file in it.

**Transfers wait in the session's `TransferQueue`** (`transferQueueProvider`,
keyed by session id) and run one at a time: uploads and downloads from the
browser, the image preview and the terminal, copies and moves too. Nothing
blocks the screen. Every question - overwrite, conflicts, the destination - is
asked before a job is queued, so a waiting job never needs the user, and paths
are settled then too, since the browser may have moved on when it runs. A copy
or move lists its destination and plans names only when it starts, so two
queued into one folder do not pick the same name. A running copy or move
cannot be cancelled; a waiting one can. The queue lives as long as the session
view watches it: closing the tab cancels what is left.

`TransferBar` shows it, drawn like the fast upload strip it replaced and
pinned under the tab strip over both the terminal (laid over, so the terminal
is never resized) and the browser (pushed down, so the path bar stays
visible). Tapping it drops the full list over the content; back folds it away
first. A job that ends well or is cancelled leaves the list at once - its
notification already says so - while a failed one stays, the bar red, until
cleared.

**A failed upload offers "Try again"** (`TransferJob.canRetry`,
`TransferQueue.retry`), which sends only the files that did not land. It asks
the session manager for the live session each time, never the one it was queued
on, so it works after a reconnect and after the file browser is closed. What a
lost connection left behind - the temporary file it could no longer remove - is
remembered per session in `SshSessionManager.unfinishedUploads` and removed by
whichever `SftpService` connects next.

A terminal upload that ends while its terminal is out of sight keeps its paths
and offers them at the cursor when the terminal is back. It types them in
unasked (`uploadAutoPasteSetting`) only if it never waited in the queue and
nothing was typed meanwhile - `uploadPasteAction` decides. An image pasted
from the clipboard on a desktop is an upload too, and types its path in
under the same two conditions without the setting: the paste asked for it.
So are files dropped on a desktop terminal (`droppedUploads`, the same
`desktop_drop` target the file browser has): files only - a folder is
left out with a word, the file browser takes folders whole.

**A transfer shares its isolate with the screen and its connection with the
terminal** (`transfer_pipe.dart`). The ciphers are pure Dart on the main
isolate, so bytes go through them in 16 KB packets with a turn of the event
loop after each: `pipeUpload` hands them out that way, and `pacedStream` cuts
up what the socket delivers, which is everything the kernel holds at once. A
megabyte in one go froze the app for hundreds of milliseconds, again and
again. How many packets are on their way follows the link (`TransferWindow`):
a keystroke or its echo waits behind everything already queued, seconds on a
slow link with a fixed window.

Folders are always walked and copied file by file - no server-side `zip`/`tar`
packing.

**Copy and move never pass through the device** (`sftp_remote_ops.dart`).
SFTP v3 has no copy, so a copy is `cp -RPp` (or `Copy-Item` when the SFTP path
is `/C:/...`) over an exec channel; a move is an SFTP rename, falling back to
`mv`/`Move-Item` when the server refuses one across filesystems. The OpenSSH
`copy-data` extension was considered and dropped: dartssh2 keeps extended
requests and file handles private, and 8.x servers lack it. An account locked
to `internal-sftp` has no shell, so the first copy probes for one (stdin
closed at once, or `internal-sftp` waits on it forever) and copy is withdrawn
for that session - never a silent fallback through the phone. Picked with
`showSftpFolderPicker`; clashes are asked once for the whole batch. The walk is a long silence before any byte moves, so it reports a
`scanning` phase with a running count rather than sitting at 0%.

`DownloadLocation`: on Android, unset means the platform Downloads folder
(MediaStore on Q+), otherwise a SAF tree URI with a persisted grant. Only the
URI is stored - on Android 11+ a path outside the sandbox means nothing. The
grant is re-verified once per launch and on every save; a `FOLDER_UNAVAILABLE`
drops the setting and retries into Downloads rather than failing the transfer.
`DownloadChannel.kt` owns the picker, the `DocumentsContract` writes and the
notifications - which track their own ids so the group summary is cancelled with
the last child, and clear leftover progress notifications at startup.

On iOS the folder is not configurable: downloads land in the documents
directory's Downloads folder, and tapping one opens a share sheet via
`SharePlus` (pass `sharePositionOrigin` to anchor iPad popovers). Completion is
announced by `LocalNotificationsService`; a multi-file selection announces once
with a count, because local notifications carry a fixed id and one per entry
would overwrite itself.

## Writing over a file on the server

An upload and a save in the editor both go through `SftpService._replaceFile`:
a temporary file beside the target, renamed over it, so a dropped connection
never leaves half a file. The new file has to pass for the old one:

- **Permissions, owner and group are taken over before the first byte**, so a
  `600` file is never readable by others, not even while it is being written.
- **A symlink stays**; the file it leads to is replaced, beside itself.
- **What cannot be taken over** (somebody else's file, a server without
  `setstat`) or a folder that takes no new files: the editor writes the file
  where it is, since it still holds the text. An upload replaces it anyway,
  and a group it could not keep gets no more than everybody else.
- **Written where it is, a file is cut to length last**, so a full disk can be
  answered by putting back what was there.
- **The editor loads the whole file** before it can be changed, so a save never
  drops a part that was not scrolled to.
- `EditorDocument` keeps a file's line breaks and byte order mark. A file that
  is not UTF-8 opens read-only: saving it would lose what could not be read.

## Drag and drop between file lists (desktop)

On a desktop a row - or the selection, when the row is in it - can be dragged
out of one `SftpBrowserView` and dropped on another (two sessions' files side
by side in a split) or on a folder row in any list. `sftp_drag.dart` holds the
payload and the rule, `sftpDropAction`:

- **Two machines** (the lists' profile ids differ): always a copy, through the
  app. The entries come down into a fresh temp folder (`_pullTree`, folders
  recursively) as a download job, then go up through the target list's own
  upload with its progress; a clash is asked about before anything is fetched.
  The temp folder is deleted however it ends.
- **One machine, another list:** a server-side copy (`cp`), or a move with
  Shift held at the drop. It runs through `_transferInto`, the same code Copy
  to / Move to reach after the folder picker, and a move refreshes the source
  list too.
- **One machine, a folder in the same list:** a move, or a copy with Ctrl
  (Cmd) held - a file manager's default.

A drop into the folder the rows are already in, or of a folder into itself or
its own subtree, is refused (`sftpCanDropOnSameMachine`). Dropping a folder
from the computer's own file manager uploads it with everything inside; it
used to be skipped, since only files were looked for.
