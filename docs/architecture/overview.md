# Architecture overview

Where the pieces are and how they connect. The topic files next to this one go deep; this one is the map.


**Entry point:** `lib/main.dart` → `loadAppSettings()` (before the first frame)
→ `SshSessionManager.init()` → `_bindConnectionPrompts()` →
`ForegroundNotificationService.init()` → binds the service to the session count
and registers an `AppLifecycleListener` → `SshClientApp` (`lib/app.dart`) →
`_AppGate` routes to `LockScreen` or `HomeScreen`.

**State:** Riverpod. Providers in `lib/providers/`. `profilesProvider` is CRUD
over `ProfileStorage`; `sshConnectionProvider` (family, keyed by session id +
profile) is the per-session state machine.

**Models** (`lib/models/`): `SshProfile`, `SshKey`, `Snippet`, `KnownHost`,
`ProfileGroup`, `Tunnel`, `PortForwardingRule`, `SessionTab` and `RemoteAgentStatus` carry
`toJson`/`fromJson`. `ActiveSessionView` and `SnippetRun` have no JSON form:
they describe what is happening now.

## Source layout

`lib/` is layered - `models`, `providers`, `services`, `screens`, `widgets`,
`theme`, `utils`, `i18n` - and the three big layers are split by topic, so a
file is found by asking what it is about, not what kind of class it holds.
`test/` mirrors `lib/` folder for folder.

| Folder | Holds |
|---|---|
| `services/ssh/` | `SshService`, `SshSessionManager`, `TunnelManager`, keepalive and quality, network monitor, local network permission, remote agent client, connection prompts |
| `services/terminal/` | What a session does with bytes: OSC markers, predictive echo, reconnect input buffer, remote mux commands, agent probe cache, terminal modes and text |
| `services/completion/` | Command-line reading and completion (`completion.md`) |
| `services/sftp/` | SFTP service, commands run on the server, downloads, uploads, copies between machines, previews, transfer queue, cancel token |
| `services/storage/` | Every store over SharedPreferences, plus the `WriteQueue` they serialise on |
| `services/security/` | `SecretCipher`, the AEAD ciphers, the PIN/biometric lock |
| `services/backup/` | Export and import, the backup envelope's crypto |
| `services/settings/` | `Setting<T>`, `loadAppSettings()` and every concrete settings object, including the toolbar layout |
| `services/platform/` | Foreground service, local notifications, iOS background task, quick actions, the desktop window |
| `services/app/` | Onboarding, what's new, release notes, review prompt, tag migration, URLs, anonymizer, the desktop's commands and shortcuts |
| `services/snippets/` | Running a snippet in a session |
| `services/search/` | The global search's matching: every word against machines, sessions, groups, tunnels, snippets and keys |
| `services/analytics/` | Analytics and crash reports (Firebase), consent, closed enums |
| `services/firebase/` | Firebase config and its lazy start |
| `widgets/terminal/` | The session pane, key toolbar, action dock, tunnels, add-tab sheet |
| `widgets/ssh/` | Connecting view, connection log, quality pill, host key and keyboard-interactive dialogs |
| `widgets/sftp/` | File browser, folder picker, transfer bar and dialogs, editor pieces |
| `widgets/settings/` | One widget per Settings section, each loading its own state, plus the PIN setup dialog |
| `widgets/tunnels/` | The card of one tunnel, shared by the tab and the session's panel |
| `widgets/profiles/`, `widgets/snippets/`, `widgets/backup/`, `widgets/onboarding/`, `widgets/groups/` | Pieces that belong to one feature |
| `widgets/shell/` | The main shell's navigation rail |
| `widgets/ui/` | The shared kit: cards, badges, chips, sheets, notifications, form fields, list and section headers, settings tiles and controls, empty states, bar buttons, confirm and text-input dialogs, clipboard and link helpers, adaptive page/form/window helpers, section navigator, context menus, nav rail. Generic only - nothing that knows about groups, profiles or settings storage |
| `widgets/window/` | The desktop's title bar, window buttons and shortcuts sheet |
| `screens/terminal/state/` | The terminal screen's tab strip state (`TabStripController`), splits, swipe and reconciling, kept free of widgets so they unit-test |
| `screens/` | `main_shell`, `home_screen`, `lock_screen`, `onboarding_screen`, then one folder per area: `terminal`, `settings`, `sftp`, `tunnels`, `snippets`, `keys`, `groups`, `backup`, `search` |

A new file goes in the folder for its topic. If it fits none, that is a
reason to look at the folders, not to add a flat file beside them.


## Where each topic is written down

| File | Covers |
|---|---|
| [`ssh.md`](ssh.md) | `SshService`, host keys, jump hosts, connectivity, reconnecting, connection quality |
| [`predictive-echo.md`](predictive-echo.md) | The local echo engine and its fuzz test |
| [`platform.md`](platform.md) | Foreground service, iOS suspension, local network permission, shortcuts |
| [`data.md`](data.md) | Storage, groups, the `Setting<T>` system, backup and restore |
| [`transfers.md`](transfers.md) | SFTP downloads, uploads, copy and move |
| [`ui.md`](ui.md) | Screens, shared widgets, layout rules, theme and terminal schemes |
| [`desktop.md`](desktop.md) | What changes on a desktop and how to hide things by platform |
| [`analytics.md`](analytics.md) | Firebase Analytics, Crashlytics, consent, what is sent |
| [`onboarding.md`](onboarding.md) | First run, review prompt, changelog versus what's new |
| [`../release.md`](../release.md) | Release builds, what a release ships, signing, export compliance, Android toolchain |
