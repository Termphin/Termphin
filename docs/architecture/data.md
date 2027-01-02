# Data: storage, groups, settings, backup

How profiles, keys, snippets and groups are persisted, how a setting works, and how a backup is built and restored.

## Persistence

`ProfileStorage` / `SshKeyStorage` / `SnippetStorage` / `TunnelStorage` /
`GroupStorage`. Every
mutation is a load-modify-save, so each runs through a shared `WriteQueue` - two
overlapping cycles would otherwise have the second read pre-write state and
erase the first.
The queue is `static` per storage class, because what is serialised is the
SharedPreferences key, not the object holding it.

Saved passwords (`PasswordStorage`, `saved_passwords_v1`) are a name and a
secret, the secret sealed like a private key with `SecretCipher`. They travel in
a backup only with "include passwords", and sync as `password` records. A
record of a kind outside `kSyncKindsEveryAppKnows` is sealed under another AAD
(`SyncKey.seal`'s `hidden`), which an app from before it cannot open: it counts
the record unreadable and leaves it alone, where one it could open but not
store would look deleted on its next sync and be deleted from the account. A
new kind of record goes the same way. Each password lists the
machines it is the default for in `profileIds`; deleting a machine drops it
from them. While `passwordConfirmSetting` is on (the default), typing or
opening one asks for Termphin's own lock (`confirmSavedPasswordUse`): the
fingerprint when its biometric unlock is on, else its PIN; one confirmation
covers the next five minutes. The device's own lock is never asked, so a
phone's fingerprint does not appear for a lock never set in Termphin. With no
Termphin PIN there is nothing to ask, and `SavedPasswordsLockBanner` says so
where passwords are listed and saved, offering to set one. Changing or removing
the PIN, and turning this setting off, ask for the lock first: otherwise an
unlocked device in somebody's hands could take the lock away. Neither the PIN nor
the setting syncs: each device keeps its own lock.

A key's certificates (`CertificateStorage`, `ssh_certificates_v1`) are records
of their own, not a field of the key: an app from before them would save the
key without the field, and sync would take that loss to every device. They sync
as hidden `certificate` records and travel in a backup with the SSH keys. The
id is the key's plus the authority's fingerprint, so a renewed certificate
replaces the old one on every device. They are public, so not sealed, and go
when their key is deleted.

Tunnels (`TunnelStorage`, `tunnels_v1`) used to be a list inside each machine,
`SshProfile.portForwardings`, and an app from then reads and edits only that.
They are records of their own now, synced as hidden `tunnel` records, and the
ones that start with their machine are written into the machine's list as well.
`TunnelStorage.reconcile` keeps the two in line on every load:

- It remembers what each machine's list looked like last time
  (`tunnel_rules_seen_v1`, on the device only). A list that differs was edited
  by an older app, so what changed in it is taken over: a new rule becomes a
  tunnel in the machine's group, an edited one edits its tunnel.
- A list the tunnels have replaced since is not an edit but an old copy: a
  device that had not heard of the change yet saved the machine for another
  reason. The last few such lists are remembered and passed over.
- A rule that disappeared only stops its tunnel from starting with the machine.
  The change may be another device's, arriving in two halves.
- Then the tunnels decide what the list says, in the same order everywhere.
  Everything is derived from what every device has, ids and times included, so
  two devices migrating the same machine write the same record.

A tunnel made in a session is kept in memory only (`sessionTunnelsProvider`)
until the user saves it.

A machine can sign in with a saved password: `SshProfile.savedPasswordId`
names it and `withLinkedPassword` reads it at each connection, so changing it
once changes the login everywhere. The profile's own `password` holds a copy,
used once the saved one is deleted and by apps from before the link. Picking
one asks for Termphin's lock like typing it does, since a machine is a place
to send it to; connecting with it does not ask again. The dialog a server's
password question opens offers the same list.

A new choice in a synced setting (a `DockAction`) needs nothing of the kind:
an older app drops the name it does not know when it stores the setting, and
this one appends it. `SyncEngine` remembers a pulled record under both its
hash as pulled and as stored (the second under `~` and the document id in
`SyncBaseStore`), so the stored form never counts as a change made here;
without that, two versions send the setting back and forth on every sync. The
second hash has a key of its own so an older app put back on the device reads
exactly the state it kept itself.


## Groups

**Groups replaced tags, and a group spans everything**: a profile, an SSH key,
a tunnel and a snippet all carry one `group` name, so `tags` is gone from every model.
`ProfileGroup` is a name plus an optional `colorHex` out of
`ProfileAvatarColor.colors` - the avatar palette, not a second one. Records
reference a group **by name**, which is why `GroupStorage.updateGroup` rewrites
that string on every store when a group is renamed, and `deleteGroup`
moves them to `General`.

- **`General` is the floor.** It always exists, cannot be renamed or deleted,
  and is where every delete reassigns to. It is not pinned first: it reorders
  like any other group, and its colour is editable.
- **The group list is seeded once, never merged.** `loadGroups` is a plain read;
  a one-shot migration behind `app_groups_migrated_v1` adopts the legacy
  `profile_groups` key plus whatever groups already stand on records, and that is
  the only time records are consulted. Re-merging on every read is what made a
  deleted group come back, and `group_storage_test.dart` pins it.
- **`addGroup` is a no-op on a blank or duplicate name, not a throw.** The forms
  check first and say `groups.alreadyExists`; a throw from the store would reach
  the UI unhandled the moment two callers raced.
- `GroupPickerField` sits at the top of every create/edit form and is the only
  picker; `GroupFormScreen` is the only way to create or edit one. A list screen
  draws a `ListSectionHeader` per group with a `GroupDot`, and a record naming a
  group that is not on the list is shown under `General` rather than inventing a
  section.

**`TagMigrationService`/`TagMigrationModal` run once, after the lock screen and
before the home screen**, and only when raw storage still holds a `tags` entry.
The user picks which tags become groups rather than having the first one chosen
for them - a tag is multi-valued and a group is not, so the mapping is lossy and
the choice is theirs. It reads the **raw stored JSON**, because by the time a
record is a model its tags have already collapsed through the `fromJson`
fallback. Both paths also set `app_groups_migrated_v1`, or the seed above would
re-create groups the user just declined.



## Settings

**Settings are `Setting<T>`** (`lib/services/settings/setting.dart`), not a
hand-written `loadX()`/`saveX()` pair. One object carries the key, the default,
how a stored value is read back, and the current value - and it *is* a
`ValueNotifier`, so a write cannot happen without being broadcast and a read
cannot come back out of range. `Setting.boolean/number/integer/text/option`
cover the ordinary cases; the general constructor covers the ones with real
rules - `ToolbarSettings.layout` is one setting over five stored keys because
`order` has to be normalised against `columns * rows * pages`, and
`ActionDockSettings.hidden` has to tell "never saved" from a deliberate empty
list.

- `loadAppSettings()` reads every one before the first frame, from `main.dart`.
  That is what lets the rest of the app read `.value` instead of awaiting a
  load. It walks `kStoredSettings` (`app_settings.dart`), **the only list of
  what the app persists**: each entry names the setting in the backup and gives
  its sync group, or says it stays on the device, and the backup, the restore
  and `SettingsSync` are all derived from it. A setting left out reads as its
  default forever. The names and groups are what other devices know a setting
  by, so they never change (`settings_sync_test.dart` holds them).
- Ranges are clamped and unknown values rejected **on read**, not on write: a
  stored value can predate a range that has since narrowed.
- A list of texts (`Setting.texts`) is kept flat, since a setting is compared
  entry by entry: the file browser's starred folders are `<machine id><path>`.
  Those sync; the recent ones stay on the device.
- `terminalSettings.changes` is a `Listenable.merge` of the eight terminal
  settings, so nothing has to remember to announce a write.
- Riverpod providers that front a setting only republish it; the value lives in
  the `Setting`.
- **In tests the settings are process-wide.** `SharedPreferences.setMockInitialValues({})`
  is not enough - the in-memory values have to be put back through the readers
  with `await terminalSettings.load()` in `setUp`, and again after seeding
  preferences inside a test.


## Backup and restore

`ExportService` behind three screens: `ExportScreen` is only the fork,
`BackupExportScreen` and `BackupImportScreen` are the halves. Both are a scroll
plus a pinned `BackupActionBar`, so the one commit each screen has does not
scroll away. The import screen previews the file in place through
`ImportOptionsPanel`, which owns the selection and reports it up so the pinned
button can be dead until there is something to import. Both halves draw sections
with `BackupOptionTile`, so a section reads the same going out as coming in.

- **A file has to say it is ours.** `format: termphin-backup` and a `version`
  inside `kMinBackupVersion..kBackupVersion`; `inspect()` throws
  `BackupFormatException` rather than returning a hollow preview, which is what
  used to let any JSON object import "successfully" and change nothing. A
  version above ours is refused outright. Files predating the marker still load:
  a version plus one known section is enough.
- **`inspect()` reads the device too.** Every record comes back as a
  `BackupItem` with a label and `exists`, so the sheet can list what is in the
  file, tick entries individually and say what would clash. `ImportConflicts.skip`
  is the default; `replace` is a deliberate pick. The result is an
  `ImportResult` of added/replaced/skipped per section - a silent "Import
  successful" over a no-op is the thing that replaces. A profile landing without
  its key is named by `profilesMissingKey`/`profilesMissingJumpHost`, since a
  dangling `sshKeyId` is a profile that cannot connect.
- **The passphrase option is real encryption**, not a flag: `backup_crypto.dart`
  derives a key with PBKDF2-HMAC-SHA256 (210k iterations, off the UI isolate)
  and seals with the same AES-256-GCM `sealBytes` the on-device stores use. The
  envelope header stays readable so a file can be recognised without the
  passphrase. Exporting secrets *without* one asks first - the file leaves the
  sandbox and `SecretCipher` protects nothing outside it.
- Tunnels travel with the profiles section, under `tunnels`, and only for the
  machines that are taken. `kBackupVersion` did not move for them: an older app
  still finds the ones that start with their machine inside it.
- Sections: profiles (passwords, inline keys, and a key passphrase only when
  asked for - it travels with the secrets, never on its own), SSH keys,
  snippets, groups, known-host pins, terminal settings, app preferences. **A
  section added here has to be added to `_knownSections` and to
  `kBackupVersion`.**
- **Text is set per form factor** (`form_factor_settings.dart`). A phone and
  a desktop each keep their own font, size, line height and side padding in
  the terminal, and font, size and line height in the editor; scheme, cursor
  and the rest are shared. The flat fields carry a phone's - all a build from
  before the split ever wrote or reads - and a desktop's sit nested under
  `terminalSettings.desktop` and `appPreferences.desktopEditor`. Restoring
  applies this device's own and keeps the other's in
  `backup_other_form_factor` (device state), which the next export hands back,
  so a backup taken anywhere carries both. A desktop with nothing of a phone's
  writes no flat text fields at all, rather than its own sizes where an old
  phone build would apply them. A tablet counts as a phone.
- **Groups are not a toggle in the import UI.** They are structure the records
  point at, so they ride along with whatever is exported. Import adds a group
  the device lacks but never repaints one it already has, takes the file's
  order (groups only the device has go after it), and creates any group
  an imported record names - a record landing on a group that is not on the list
  is what produced phantom sections.
