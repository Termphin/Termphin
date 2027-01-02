# SFTP transfers

Downloads, uploads, copy, move, delete and archives, what the server is asked to
run for them, and where a download lands on each platform.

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
behind one notification and adds their progress up. Names already taken are
settled first and in one question for the lot - skip, replace or keep both
(`settleUploadClashes`, `planUploads`); what is inside a folder merges into the
one there.

**Small files share the connection** (`transfer_pool.dart`). Up to 256 KB a
file costs mostly the round trips to open and close it, so 16 go at a time, in
both directions; a larger one goes by itself. The first failure starts nothing
more, and what is running is waited for.

**Transfers wait in the session's `TransferQueue`** (`transferQueueProvider`,
keyed by session id) and run one at a time: uploads and downloads from the
browser, the image preview and the terminal, copies and moves too. What the
server does by itself - deleting a folder, packing, unpacking - is added with
`beside` and waits for nothing. Nothing blocks the screen. Every question - overwrite, conflicts, the destination - is
asked before a job is queued, so a waiting job never needs the user, and paths
are settled then too, since the browser may have moved on when it runs. A copy
or move lists its destination and plans names only when it starts, so two
queued into one folder do not pick the same name. A running move cannot be
cancelled, since it would leave the files in two places, and neither can a copy
on Windows; anything waiting can. The queue lives as long as the session view
watches it: closing the tab cancels what is left, and asks first
(`close_transfers.dart`).

`TransferBar` shows it, drawn like the fast upload strip it replaced and
pinned under the tab strip over both the terminal (laid over, so the terminal
is never resized) and the browser (pushed down, so the path bar stays
visible). Tapping it drops the full list over the content; back folds it away
first. A job that ends well or is cancelled leaves the list at once - its
notification already says so - while a failed one stays, the bar red, until
cleared.

**A failed job offers "Try again"** (`TransferJob.canRetry`,
`TransferQueue.retry`). An upload sends only the files that did not land, a
delete takes what is left, a download goes on with what `DownloadResume` kept:
the files already saved and the beginnings of the others, each used only while
the file on the server has the size and time of change it had. What was kept
goes when the job leaves the list. A job opens a connection of its own and asks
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

Folders are walked and copied file by file; packing them is something the user
asks for, never a step of a transfer.

**Copy and move never pass through the device** (`sftp_remote_ops.dart`).
SFTP v3 has no copy, so a copy is `cp -RPp` (or `Copy-Item` when the SFTP path
is `/C:/...`) over an exec channel, with its progress read off the size of what
is there so far; a move is an SFTP rename, falling back to
`mv`/`Move-Item` when the server refuses one across filesystems. The OpenSSH
`copy-data` extension was considered and dropped: dartssh2 keeps extended
requests and file handles private, and 8.x servers lack it. An account locked
to `internal-sftp` has no shell, so the first copy probes for one (stdin
closed at once, or `internal-sftp` waits on it forever) and copy is withdrawn
for that session - never a silent fallback through the phone. Picked with
`showSftpDestinationPicker`; clashes are asked once for the whole batch. The
walk is a long silence before any byte moves, so it reports a `scanning` phase
with a running count rather than sitting at 0%.

**What is replaced steps aside first.** A copy is made under a name of its own
and only then takes the place of the old one, which is deleted last. Deleting
it first lost both when the copy then failed.

**Copies between two machines** (`copy_between.dart`) do pass through the
device, but not onto it: what is read from one goes straight on to the other.
The folder picker lists the other connected machines (`SftpPeer`), and a drop
from another machine's list does the same.
Names on the way to a Windows server go through `NamesForServer`: a `\` in one
from Linux would lead into another folder there, and `A.txt` and `a.txt` would
be one file. A folder its owner may not write to is open only while files go in.

`DownloadLocation`: on Android, unset means the platform Downloads folder
(MediaStore on Q+), otherwise a SAF tree URI with a persisted grant. Only the
URI is stored - on Android 11+ a path outside the sandbox means nothing. The
grant is re-verified once per launch and on every save; a `FOLDER_UNAVAILABLE`
drops the setting and retries into Downloads rather than failing the transfer.
Small files are saved side by side, so a name is taken the moment it is found
free; Android saves on a thread of its own, one file at a time.
`DownloadChannel.kt` owns the picker, the `DocumentsContract` writes and the
notifications - which track their own ids so the group summary is cancelled with
the last child, and clear leftover progress notifications at startup.

On iOS the folder is not configurable: downloads land in the documents
directory's Downloads folder, and tapping one opens a share sheet via
`SharePlus` (pass `sharePositionOrigin` to anchor iPad popovers). Completion is
announced by `LocalNotificationsService`; a multi-file selection announces once
with a count, because local notifications carry a fixed id and one per entry
would overwrite itself.

## What the server runs

`remote_file_commands.dart` holds every command as a pure function from paths
to one line, POSIX through `/bin/sh` and PowerShell where the path is a Windows
one. Without a shell each has a slower way over SFTP, or is not offered
(`sftpRowActions`, `canRunCommands`).

- **Delete** is one `rm` for a folder, run on a name the folder was given just
  before: where the shell sees other folders than SFTP does, it finds nothing
  and the entries go one by one.
- **Cancel writes a line to stdin** (`stoppable`). Many servers ignore SSH's
  signal request, and closing the channel leaves the program running.
- **Archives** unpack into a folder of their own, which an archive that holds
  only a folder of the same name fills directly. The server's own `tar`,
  `unzip` or Python does it, whichever is there.
- **Between two servers** the bytes go through the device and never onto it
  (`copy_between.dart`). What is new there gets the permissions it had, what is
  replaced keeps its own.
- **Disk usage** (`sftp_usage_sheet.dart`) asks `df` for the disk of the
  folder on screen and `du` for the folder itself, which at the root of a disk
  is not needed.
- **Saving as root** is offered when a save is refused. The text goes up as a
  file only the account can read, and `sudo` copies it into the old file in
  place, so owner, permissions and links stay. The password travels on stdin,
  never in a command line, and is kept no longer than the editor is open.

`test/live/live_files_test.dart` runs all of it against a real server named in
`TERMPHIN_LIVE_FILES` (`port:user:password[:sudo]` on this computer) and is
skipped without one.

## Folders of the device

`local_folder.dart` lists a folder to upload. A desktop reads it; a phone may
not read a picked folder by its path, so `FolderChannel` on each platform picks
and lists it. Android copies each file into the cache when its turn comes and
drops it once read.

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

- **Two machines** (the lists' profile ids differ): always a copy, with
  `copyBetween`; a clash is asked about before anything is read.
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

## Looking at a file

`previewKindOf` says by name what a file can be shown as. An image has
`SftpImagePreviewScreen`; Markdown is drawn in the editor by `MarkdownView`,
which fetches nothing and opens only addresses of the web; a PDF, a film or a
recording is brought over whole (`fetchPreview`, asked about from 50 MB) into
`SftpDocumentScreen`. Android renders a PDF's pages itself (`PdfChannel`), iOS
shows it in a web view, both play a film in one, and a desktop hands any of
them to the system's own app.

`SftpTailScreen` shows the end of a file of any length through `FileTail`, which
reads only the last part, then what is added every two seconds while it is in
front.
