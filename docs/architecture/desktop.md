# Desktop: what changes off a phone, and how to hide things by platform

Termphin runs on Linux, macOS and Windows from the same widgets as on a phone.
A desktop is not a big phone - it has a window, a mouse and a keyboard, and no
thumb - so a handful of primitives decide the presentation, and screens ask
those rather than which platform they are on. Tablets are deliberately left as
they are: they get the phone's presentation, with the wide-layout rail
from 600 across.

## Asking about the platform

`lib/utils/platform_info.dart` is the only place that reads
`defaultTargetPlatform`. Screens and widgets ask one of three things:

| Question | Ask | Example |
|---|---|---|
| Can the system do this? | `platformHas(PlatformFeature.x)` | battery restriction, biometrics, web view, the share sheet |
| Is this a mouse-and-keyboard desktop? | `isDesktopPlatform` | dialogs over sheets, right-click menus, shortcuts |
| How much room is there? | `isWideLayout` | sidebar vs bottom nav |

`PlatformFeature` is one exhaustive `switch`: a new platform is one pass down
the list, a new feature is a compile error until every platform answers it.
`PlatformFeature.touchControls` covers everything that stands in for a keyboard
or a pointer - the key toolbar, the floating action dock, "tabs at the bottom",
the selection bubble and its handles - and is off on a desktop. Their settings
stay as they are, so a backup restored onto a phone brings them back.

`test/architecture/platform_branching_test.dart` keeps `lib/screens` and
`lib/widgets` free of `defaultTargetPlatform`, `Platform.isX`,
`showModalBottomSheet`, `fullscreenDialog: true` and `MaterialPageRoute`
outside the helpers below. A new exception goes into its allow-list with the
reason next to it.

To hide something on a desktop: `if (platformHas(PlatformFeature.x)) ...[...]`
in the list it sits in, divider included, so a hidden row leaves no orphaned
separator. If no feature fits, add one to the enum rather than branching on
the platform at the call site.

## Presentation

Four helpers pick the desktop's presentation; screens call them and do not
know which they got.

| Helper | Phone | Desktop |
|---|---|---|
| `showAppSheet` | bottom sheet with a grab handle | dialog in the middle of the window, max 560 wide, closed by Esc or a click outside |
| `pushAppForm` | full-screen page with an X | dialog, max 680 wide; a click outside does nothing, Esc goes through `maybePop` so unsaved edits can ask |
| `pushAppWindow` | ordinary page | large dialog (1280 wide, 90% of the height) for somewhere to work: the SFTP editor, the image preview, the manual |
| `pushAppPage` | page over the app with a back arrow | page inside the current sidebar section, no back arrow, path in the title bar |
| `pushAppPage(window: true)` | the same page | a window over the screen it came from, 820 wide - every Settings page, so the list stays in view behind it |

- **`AppModalScope.isDialog(context)`** tells sheet content it is in a dialog.
  `SheetHandle` hides itself there; `AppDraggableSheet` (the only way to get a
  `DraggableScrollableSheet`) becomes a fixed-height box. A screen that draws
  its own back arrow swaps it for an X when it is in a dialog.
- **`AppDialogRoute`** is barrier-dismissible as far as the route goes, because
  that is what Flutter ties Esc to, and catches a click beside the dialog
  before the barrier sees it. Its `ActionIconTheme` draws the app bar's implied
  back button as an X: there is no page behind a window.
- **`pushAppPage` opened from outside a section** (a form's dialog, a session)
  has no sidebar to open beside, so it falls back to `pushAppWindow`.

## Density

`AppTheme.themeFor` builds a denser theme on a desktop (`isDesktopPlatform`,
not `isWideLayout` - a tablet on its side is wide and still a touch screen):

- **Controls**: compact `VisualDensity`, shrink-wrapped tap targets, buttons
  `AppTheme.desktopControlHeight` (36) tall instead of 48, dense fields, a 44 px
  app bar.
- **A modal's buttons** go through `ModalActions`
  (`lib/widgets/ui/modal_actions.dart`): full width on a phone, their own
  width at the right on a desktop, the secondary before the primary.
- **Corners**: `AppTheme.radiusXs…radiusXxl` are getters, 4-14 on a desktop and
  10-40 on a phone, so an expression that uses one is never `const`. Dialogs
  are square on both.
- **Text**: `_ScaledMediaQuery` multiplies the text scale by
  `AppTheme.desktopTextScale` (13/14), which reaches every hardcoded
  `fontSize` at once. The terminal takes it back out with
  `AppTheme.terminalTextScaler` - its size is the user's own setting - so a
  new `TerminalView` must pass that as its `textScaler`.
- **Ink**: no splash anywhere (`NoSplash`); a press is the highlight alone.
- **Scrollbars** are thin and thicken under the pointer; **tooltips** open
  after 350 ms. A button with a shortcut names it in its tooltip:
  `AppCommands.tooltip(label, command)`, or `tooltipFor(label, activator)` for
  a key a screen answers itself. A menu row prints it with `ShortcutHint`.
- **Motion**: sections switch at once, pages and dialogs fade in 90 ms.

`test/theme/desktop_theme_test.dart` pins the above.

## Shell and navigation

- **One sidebar.** On a desktop `MainShell` keeps a `SectionNavigator` per
  destination, so a page opened from Settings or a list stays beside the
  sidebar. A click on the section already selected goes back to its root.
- **The sidebar's edge drags.** `SidebarBuilder` (`nav_rail.dart`) builds both
  rails and puts a resize edge down the right of an expanded one; a double
  click restores the default. The width is `sidebarWidthSetting` (180-420),
  device state like the window's bounds and so left out of the backup.
- **No back arrows.** `DesktopPageRoute` implies none. The path to the page is
  published on `desktopBreadcrumb` and drawn in the title bar, every step but
  the last a link back. Esc and the mouse's back button go up one page;
  at a section's root Esc passes on.
- **The terminal is a place in the sidebar, not a screen over it.** The
  terminal's rail on a desktop shows the app's destinations at the top in place
  of the back button, then the sessions, laid out like `MainShell`'s own and
  drawn in the app's theme (`chromeTheme`) so the strip does not move or change
  colour when a session comes and goes. With no session on screen `MainShell`'s
  sidebar lists the open sessions under its destinations instead of the phone's
  single dock row. The Tunnels item counts the tunnels that are on; a phone and
  a tablet show them as a row over the session's (`_TunnelDock` in
  `main_shell.dart`), which opens the tab.
- **A phone on its side gets the tablet's rails**, labels and toggle
  included - not a forced icons-only strip. The one collapsed state
  (`sidebarCollapsedSetting`) is the user's to choose on either.

## Window and title bar

`DesktopWindow` (`lib/services/platform/desktop_window.dart`, over
`window_manager`'s native `Window`) hides the system's title bar, sets a
minimum size and puts the window back where it was (`desktop_window_bounds`,
`desktop_window_maximized` - device state, outside every backed-up `Setting`),
checked against the displays `nativeapi`'s `DisplayManager` reports. It looks
the window up once, at start, and the title bar's drag and resize areas are
handed that window rather than whichever one the platform calls current. The
Linux runner also starts undecorated so the system bar never flashes.

`window_manager` 0.7 is built on `nativeapi`, whose C++ core is compiled by a
build hook: for a desktop build, and for `flutter test` on Linux, which needs
GTK, X11 and Xi headers (the CI job installs them). `pubspec.yaml` skips it on
Android and iOS (`hooks.user_defines.cnativeapi.skip_platforms`), so nothing
of it ships in the phone apps.

`DesktopTitleBar` (`lib/widgets/window/title_bar.dart`) sits above the
navigator in `MaterialApp.builder`, with an `Overlay` of its own for its menus.
Left to right: the logo and the Termphin / View / Help menus (on a Mac, room
for the traffic lights instead, and the same menus as the system menu bar via
`AppMenuBar`), the breadcrumb over the drag area (double click maximizes), the
search pill with its shortcut, and minimize / maximize / close painted by
`WindowButtons`.

**The menus follow the screen.** Between Termphin and View stand the menus of
whatever is in front, published through a `ContextMenuScope`
(`lib/widgets/window/app_menu.dart`) and read from `ContextMenus`: Machines on
the machines list, Session while a terminal is on screen
(`TerminalScreenState.menus` - new session, terminal or files, find, tabs,
text size, detach or close, end session), and Files after it while that
session shows its files (`SftpBrowserViewState.menus`). View keeps only what
is true everywhere. An entry with nothing to act on is disabled, not removed;
a menu is read again as it opens. A new screen with actions of its own
publishes a menu the same way rather than adding to a fixed list. Linux gets resize edges (`DragToResizeArea`) since an
undecorated GTK window has none. The window's own title follows the session on
screen.

## Tray, closing and quitting

Closing the window is the app's decision: `DesktopWindow` cancels the
window's close request and hands the close to `onCloseRequested`,
which `DesktopTrayHost` (`lib/widgets/window/desktop_tray_host.dart`, around
the chrome in `app.dart`) owns.

- **Close** hides the window into the tray when `closeToTraySetting` is on
  (the default; Settings → Controls, "Keep running in the tray", backed up).
  The first close asks once (`desktop_close_asked`, device state) and the
  answer becomes the setting; "Quit" there quits without a second question.
- **No tray, no hiding.** `DesktopTray.available` asks D-Bus on Linux whether
  a `StatusNotifierWatcher` exists - GNOME without the AppIndicator extension
  has none. Without one, close quits and the setting is greyed out with the
  reason, so the window can never vanish with no way back.
- **Quit** (`AppCommand.quit`, the Termphin menu, the tray) asks first when
  sessions are connected, showing the window if it was hidden.
- **The tray's menu** (`buildTrayMenu`, `tray_menu.dart`): show the window,
  the connected sessions - never the detached ones, which are parked on their
  server on purpose - "New session" on the five machines used last, Quit.
  Names honour `anonymizeProvider`. It follows the manager, the profiles and
  the anonymize switch.
- **Per system** it is `tray_kit` (`repos/tray_kit`, our plugin):
  Linux speaks StatusNotifierItem and dbusmenu over D-Bus from Dart, so
  neither building nor running Termphin needs libappindicator; Windows uses
  `Shell_NotifyIcon`, macOS an `NSStatusItem`. The icon is
  `assets/icons/tray.png`, and `assets/icons/tray_template.png` on a Mac. A
  click on the icon shows the window; on a Mac a click opens the menu, and
  the Dock icon brings a hidden window back.
- **One instance.** A second launch hands over to the first and exits: the
  Linux runner is a unique `GtkApplication` whose `activate` presents the
  existing window; the Windows runner holds a named mutex and broadcasts
  `dev.termphin.termphin.show`; a Mac is single-instance by itself.

The tray icons are written by `scripts/generate_icons.py` with the rest.

## Keyboard

`AppCommands` (`lib/services/app/app_commands.dart`) is the one list of what
the shortcuts and menus run. Shortcuts are read off `HardwareKeyboard` before
focus sees the key, because the terminal takes every key it is given; that is
also why, off a Mac, they all use Ctrl+Shift - plain Ctrl belongs to the
shell. Nothing runs while a dialog or sheet is open (`modalObserver` on the
root navigator).

| Command | Linux / Windows | Mac |
|---|---|---|
| Search everything | Ctrl+Shift+K | ⌘K |
| Copy the selection / paste | Ctrl+C (only with a selection; else the shell's interrupt) / Ctrl+V, also Ctrl+Shift+C/V | ⌘C / ⌘V |
| New machine / new session / close tab | Ctrl+Shift+N / T / W | ⌘N / T / W |
| Next / previous tab | Ctrl+Tab, Ctrl+PgDn / Ctrl+Shift+Tab, Ctrl+PgUp | ⌃Tab, ⇧⌘] / ⌃⇧Tab, ⇧⌘[ |
| Tab 1-9 | Alt+1…9 | ⌘1…9 |
| Find in terminal | Ctrl+Shift+F | ⌘F |
| Terminal or files | Ctrl+Shift+E | ⌘E |
| End the persistent session (asks first) | Ctrl+Alt+Shift+W | ⇧⌘W |
| Fast upload (pick a file, upload it into the session) | Ctrl+Shift+O (Ctrl+Shift+U is IBus's) | ⌘O |
| Type a saved password (with Enter after it at a password prompt) | Ctrl+Shift+P | ⌘P |
| Text size | Ctrl+= / Ctrl+− / Ctrl+0, Ctrl+wheel | ⌘= / ⌘− / ⌘0 |
| Settings, sidebar, shortcuts, manual | Ctrl+Shift+, / B / / , F1 | ⌘, / ⌘B / ⌘/ , F1 |
| Quit | Ctrl+Shift+Q (plain Ctrl+Q is the shell's XON) | ⌘Q |

The terminal's clipboard keys are terminal_view's, overridden on a desktop by
`desktopTerminalShortcuts()`. Off a Mac, Ctrl+C is `CopyIfSelectedIntent`,
whose action is enabled only with a selection - disabled, the key falls
through to the shell as the interrupt - and Ctrl+V pastes; Ctrl+Shift+C/V,
Shift+Insert and Ctrl+Shift+A are there too. On a Mac it is ⌘C/V/A and Ctrl
is the shell's. Plain Ctrl+A is never bound: it is the line start and tmux's
prefix.

Every paste - the keys (`TerminalPasteIntent`), the right-click menu and the
middle button - goes through `pasteFromClipboard`: the clipboard's text as
before, or, with no text there, its image (`readClipboardImage`, the
`pasteboard` plugin), which goes up through fast upload under a timestamped
`clipboard-*.png` name and comes back as its path at the cursor. A screenshot
pasted into a remote Claude Code session arrives as a file it can open.

The password prompt's chip prints that key in a keycap, and the picker it
opens focuses its first password, so Enter types it and the arrows move to
another.

Command suggestions are worked from the keyboard there: while the popup is
up and the session's terminal has focus, Ctrl+Up/Down move through it and
Ctrl+Right takes the one picked (Cmd on a Mac, whose Ctrl+arrows are Mission
Control's) and Esc closes it. `SuggestionKeys` draws those keys as keycaps,
under the popup's rows and beside the Autocomplete switch in Settings. They are taken in
`SessionViewState._onTerminalKey`, which `TerminalPane` hands to
`TerminalView.onKeyEvent`; with the popup gone they are the shell's again.

**A `HardwareKeyboard` handler cannot keep a key from the terminal.** Flutter
hands the focused widget every key whatever the handlers return, so
`AppCommands` running Ctrl+Shift+T does not stop the terminal sending ^T.
`TerminalPane._onKeyEvent` is where a key is kept from the shell: it drops
every key `AppCommands.claims`, and asks its `onKeyEvent` first.

The action dock is a **toolbar over the terminal** on a desktop - the
terminal's width, not the tab rail's, its actions from the left, each
labelled with its shortcut where it has one - on the dock's
own switch (Settings → Controls → Action bar) and with its order and hidden
set. There is no palette of them on a desktop: the bar is that, and the
actions with a shortcut carry it on their button. Settings also has a
Keyboard shortcuts row. The Mac's menu bar shows each command's key
equivalent; `AppCommands.runFromMenu` runs a keystroke once should both the
menu and the keyboard handler hear it.

A handler registers with `AppCommands.instance.register(command, handler)` and
keeps the returned callback to unregister; the last one registered is asked
first, and one that returns false passes the command on.

Closing a tab (Ctrl+Shift+W) is what detaches a persistent session; the tab
menu shows the key in a tooltip on Detach and End session, not in the label,
which has to fit a narrow menu.

A failed connection puts the keyboard on Try again, so Enter retries it.

**The lock on a desktop** follows the lock timeout for a hidden window, like a
phone, and also asks after five minutes in other windows with this one still in
sight, or the timeout when that is longer (`RelockGuard.visibleGrace`).

**Lists take the arrow keys.** `ListKeyNavigation`
(`lib/widgets/ui/list_key_navigation.dart`) wraps a screen's body -
`LargeTitleScaffold` does it for every screen built on it - and moves the
focus highlight from row to row with Up, Down, Home and End; Enter opens the
focused row. `startsAt` names the row to begin on, as the add-session picker
does with its first machine. It picks the next row by geometry, so a row's own `⋮` button is
never a stop. `MainShell` excludes the sections off screen from focus and
turns their `TickerMode` off, which is how a list knows to take the keyboard
when its section comes back.

**A confirm dialog answers to the keyboard**: `showConfirmDialog` focuses its
confirm button, so Enter confirms and Esc cancels.

**Esc** closes whatever is on top: dialogs, sheets, forms and windows (through
the route), menus (Flutter's own), the terminal's
and the editor's find bars, a section's page. A screen with something of its
own to drop - a selection - registers with `AppCommands.registerEscape`;
those are never asked while a `TerminalView` has focus, where Esc is vim's.

## Pointer

- **Right click** is `ContextMenuRegion` / `showAppContextMenu`
  (`lib/widgets/ui/context_menu.dart`): machines, snippets and keys get what
  their tap, long press and `⋮` menu do; the terminal gets copy, paste, select
  all, find; an SFTP row opens its own `⋮` menu, a selection gets download and
  delete.
- **Ctrl (Cmd) click** picks a row, as a long press does on a phone; Shift
  click extends an SFTP selection.
- **A drag moves things without a hold first** - tabs, groups, a split's
  panes - where a phone waits for a long press, a plain drag there being a
  scroll. `ReorderDragListener` and `platformDraggable`
  (`lib/widgets/ui/reorder_drag.dart`) make that choice; use them rather than
  picking a listener at the call site.
- **The terminal has the keyboard without a click.** The session on screen
  takes focus when it is ready and when its tab is switched to
  (`SessionView._focusOnDesktop`), unless a dialog is over it; a press in the
  terminal focuses it too, since terminal_view only focuses on a plain click
  and a drag that selects would otherwise leave Ctrl+C with nowhere to go.
- **The tab swipe is a finger's only.** `SessionSwipeController` ignores mouse
  pointers: a sideways mouse drag over the terminal is a text selection.
- **SFTP is a file manager.** The listing is a table (`SftpFileRow` with
  `SftpColumns`, rows `kSftpRowHeight` tall) under `SftpColumnHeader`, whose
  columns sort on a click - so there is no sort button, and no pull to
  refresh. A click selects, a second opens; Ctrl (Cmd) click adds, Shift
  click takes the range. The arrows, Page Up/Down, Home and End move a
  cursor and the selection with it, Shift extends, Ctrl moves without
  selecting, Space toggles, Enter opens. One selected row keeps the path
  bar; the selection bar comes with the second. The rest of its keys are
  `SftpShortcuts` (`lib/widgets/sftp/sftp_shortcuts.dart`), the one list the
  handler, the Files menu, the tooltips and the shortcuts sheet read:

  | Key | Does |
  |---|---|
  | Backspace / Alt+← | Parent folder / back |
  | F5 | Refresh |
  | F7 / Shift+F7 | New folder / new file |
  | F2 / Delete | Rename / delete |
  | F6 / Shift+F6 | Move to / copy to |
  | Ctrl+D (⌘D) | Download |
  | Ctrl+H (⇧⌘.) | Show hidden files |
  | Ctrl+A (⌘A), Esc | Select all, clear |

  It also takes files dropped from the file manager (`desktop_drop`).
- **Copy to and Move to open a file dialog.** `SftpFolderPicker` on a desktop
  has tight rows, a click that puts the cursor on a folder and a second that
  opens it, the arrows, Enter (open the folder under the cursor, or take the
  one shown when the cursor is on none), Ctrl (Cmd) + Enter to take the one
  shown from anywhere, Backspace up, F7 for a new folder, and Cancel beside
  the action; Esc closes it.

## Smaller things

- The keys screen lists the private keys in the user's `~/.ssh` that the app
  does not have yet (`LocalSshKeys`, `lib/services/platform/local_ssh_keys.dart`,
  behind `PlatformFeature.localSshFolder`), each with an Import button and
  Import all over them; one with a passphrase asks for it. The folder is
  `HOME/.ssh`, `USERPROFILE\.ssh` on Windows. The Mac build ships as a
  signed DMG outside the Mac App Store and is not sandboxed: "This computer"
  runs the local agent as a child process, which under the App Sandbox would
  inherit the sandbox and a container for `HOME`. A sandboxed build would
  only see the folder if the sandbox allowed it - otherwise the section is
  absent.

- On Linux without a keyring the master key falls back to a private file, with
  a warning in Settings → Security (`docs/secrets-architecture.md`, D1).
- On Linux without a keyring the master key falls back to a private file, with
  a warning in Settings → Security (`docs/secrets-architecture.md`, D1).
- Downloads go to the user's Downloads folder or the one picked in Settings
  (`DownloadLocation.desktopTarget`), and the notification offers "Show in
  folder" rather than a share sheet.
- The manual opens in the browser where there is no web view (Linux,
  Windows), and as a window on a Mac.
- The terminal bell blinks the screen once instead of vibrating.
- Toasts stack in the top-right corner at a card's width.
- Global search is a palette over the window rather than a box flying up a
  phone's screen.
