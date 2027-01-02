# Screens, widgets, layout and theme

What each screen and shared widget is for, and the layout and colour rules every screen follows.

## Screens and widgets

`HomeScreen` (home), `TerminalScreen`, `LockScreen`, `SettingsScreen`,
`KeyManagerScreen`, `KeyFormScreen`, `GroupsScreen`, `GroupFormScreen`,
`SftpEditorScreen`, `SftpImagePreviewScreen`, `ExportScreen`.

`KeyFormScreen` is where a key is made: name, group and type - including
"import an existing key" as a fourth type - on one screen. It replaced a bottom
sheet of four options that each popped a second dialog to ask for the name.

`TerminalAppearanceScreen` owns every terminal setting, which Settings only
links to. It is a screen because of the preview pinned above the controls:
`TerminalPreview` is a real read-only `TerminalView` with a canned session, so
what is previewed is drawn by the renderer that will draw the session. It holds
no copy of the values - preview and controls read `terminalSettings` directly
and every change writes straight through.

`EditorSettingsScreen` is the same arrangement for the SFTP text editor:
the real `re.CodeEditor`, read-only, as the preview, over `EditorSettings`
(font, size, line height, tab width, line numbers, wrap). Tab width is the
spaces Tab and an indent insert - re_editor fixes it when a file opens and
cannot change how wide a literal tab is drawn.

- **Syntax colours are the terminal scheme's own ANSI palette**
  (`schemeHighlightPalette`), not a fixed theme: the editor is opened inside
  `TerminalSchemeTheme`, so its background is the scheme's, and a fixed Atom
  palette left Dracula strings in Atom's green - and light-grey tokens on a
  light scheme. The preview is wrapped the same way, or it shows colours the
  editor never uses.
- **A pinch writes `editorSettings.fontSize`** through `PinchFontZoom`, which
  watches raw pointers: a scale recogniser would win the arena for one-finger
  drags and stop the file scrolling.
- **A phone gets `EditorKeyRow`** over its keyboard: undo, redo, Tab, arrows and
  the characters code needs. A computer has them on the keyboard.
- **Find and replace is re_editor's own `CodeFindController`**, driven by
  `EditorFindBar`. Matches are computed on its isolate, so a widget test has to
  pump with `runAsync` to see them.
- Settings: **Files** holds the download folder and fast upload under
  Transfers, then `sftpShowHiddenSetting` (also in the browser's menu, same key
  it always had), follow-the-terminal and the editor. The dropdown and switch rows both appearance screens use
  are `lib/widgets/ui/settings_controls.dart`.

Settings is made of `SettingsGroup`s: a caption and a card of three to five
rows. A row says what it is in its title; the subtitle is one short line, for
what the title does not say, and a value (`SettingsTile.value`) goes to the end
of the row. Something that needs more words gets a screen or a "How it works".

About has the version from `package_info_plus` and, under Legal, a row into
Flutter's own `showLicensePage`, which assembles the list from every
dependency's LICENSE file.

### Global search

The box at the top of Machines, Snippets and Keys is not a field: a tap flies
it (a `Hero`) to the top of `GlobalSearchScreen`, which searches every
machine, session, group, snippet and key at once. The lists under the box are
narrowed only by their group chips now; there is no in-place filter to keep
in step with the search. The machines' sort is a square box beside the search box, drawn like it (fill,
border, a regular-weight icon of the order in force), so it reads as a tool of
the list rather than one more group to filter by.

- **Matching is `globalSearch()`** (`lib/services/search/global_search.dart`),
  pure and tested on its own. Every word has to appear somewhere in an item.
  Each word scores its best field: how well it fits (the whole field, its
  start, a whole word, a word's start, anywhere) times the field's weight in
  `SearchWeights` - a name counts fully, a group only a third, so "main"
  finds the key named main before the machines filed under a group called
  main. Sections have no fixed order: the one with the best match comes
  first, and Enter takes that match. Machines match on name, host, username,
  `user@host` and group; the default group also by its localized name.
  Nothing typed shows open sessions and recent machines.
- **A tap does what it does on the item's own screen**: a machine goes through
  `TerminalOverlayNotifier.openProfile` (the one place the "first live tab,
  else the resumable one, else new" rule lives), a session opens, a snippet
  runs, a key opens in `KeyFormScreen` and bumps `sshKeysRevisionProvider` so
  the key manager's own list reloads. A group stays on the screen and scopes
  the search to itself, shown as a chip under the field. Enter takes the
  best match.
- **Each screen's box has its own hero tag.** All four main screens stay
  mounted side by side in `MainShell`, and one tag twice in a route is an
  error. The new-session sheet has its own too (`globalSearch-addSession`).
- **The keyboard waits for the landing.** Focus is asked for the frame after
  the route's animation completes: during the flight the hero holds a
  placeholder where the field goes, and before the route is installed its
  animation is a stand-in that already reads as complete.
- **Opening a machine or a session does not fly the box back.** The user is
  looking at the terminal by then, so the search screen switches its hero off
  (`HeroMode`) in the same call as the pop - heroes are paired on the frame
  after, which is in time. Back, and results that stay (a snippet, a key),
  land the box on the list as usual.
- **What flies is the box, not either end's child** (`searchBoxFlight`): a live
  `TextField` squeezed through every width in between reflows each frame. The
  border warms to the accent on the way up.
- Honours `anonymizeProvider` like any list: matching runs on the real values,
  the rows show the placeholders.

### Terminal sub-widgets

- `SessionView` - one tab's terminal, its SFTP browser and everything they open.
  **Was a `part of` `terminal_screen.dart`**, which is not a split but a way
  around one. It is an ordinary import now, and what the screen needs is public
  on `SessionViewState`. **Do not put it back.**
- `SessionSwipeController` (`lib/screens/terminal/state/session_swipe.dart`) -
  the horizontal drag between tabs, formerly eleven fields on
  `TerminalScreenState`. Knows nothing about tabs: the screen supplies count
  and active index and hears back through `onCommit`.
- `TabSplits` (`lib/screens/terminal/state/tab_splits.dart`) - two tabs sharing
  one strip entry. **Partners are adjacent in `_sessions`**, so the flat order
  the manager persists needs no idea splits exist; every mutation goes through
  `join`/`reorder`, which keep that true. Saved by the manager beside the
  tab order (`session_splits`, divider ratio included) and put back by the
  next strip where both tabs made it back; `saveSplits` rewrites only the
  tabs the calling strip holds, since a strip opened for one machine sees
  only some of them. Made and undone from the tab menu only; the
  strip's `ReorderableListView` has one item per entry, so a split is dragged
  and swiped as one tab. Stacked on a phone held upright, side by side in
  landscape and on a wide layout, off the window's size rather than the page's
  shape, which the keyboard changes. Every pane carries a name bar
  lit on focus, held and dragged onto the other pane to swap the two;
  stacked ones also fold - with the keyboard up the unfocused one folds to its
  bar, animated alongside the keyboard, and is clipped **at its last height**
  rather than squeezed, so its pty is never resized for it. The keyboard is read off `View.of`, since the Scaffold
  strips it from the body's `MediaQuery`.
- `TunnelCard` - one tunnel and its switch, drawn the same in the Tunnels tab
  and in `TunnelsPanel`, the sheet of a session, which lists the tunnels of
  that machine only. A tunnel added in the sheet goes on at once; one added in
  the tab waits for its switch. What to do next (open the page, sign in, try
  again) is a second card stitched under the first, there only when there is
  something to do. A tunnel added in the sheet is there for the session only,
  which a card under it says, with "Save"; the tab lists those on top, under
  "Temporary". What a tunnel does is `ssh.md`.
- `TunnelPageScreen` - the web page behind a tunnel, on a phone or tablet. On a
  desktop the browser opens instead: nothing pauses the app behind it there.
  Plain http loads from localhost alone (`network_security_config.xml`,
  `NSAllowsLocalNetworking`); an http link to anywhere else goes to the browser. A certificate the device does not trust is asked about for the
  tunnel's own address and refused anywhere else; the answer lasts until the
  app closes.
- `ConnectingView` - connection progress with auth URL handling. It, the
  failed-connect screen and the detached one share `SessionStatusLayout`, so
  going from one to the next moves nothing.
- `AddSessionSheetContent` - profile picker for new tabs, and the only way in to
  sessions living on a server: each row's overflow lists them (attach, rename,
  kill), asked for only when tapped since listing costs a round trip. Its box
  is the same launcher, opening `GlobalSearchScreen` with `onPick`: machines
  only, all of them, and a pick starts a new session like a tap on the row.

### The keyboard is Flutter's job, not ours

`TerminalScreen`'s `Scaffold` resizes for it (`resizeToAvoidBottomInset` left at
its default) and the body is a `Column` of session and key toolbar. There is no
`KeyboardInsetController`, no measured toolbar height, no `viewInsets`
arithmetic and no keyboard restore path - all of it was deleted and should not
come back:

- **The band of empty screen came from Android, not the layout.** A window's
  saved soft-input state restores the keyboard's *inset* on resume; the input
  connection behind it went with the frozen process. The platform reports the
  same inset either way, so no amount of Dart can tell a real keyboard from a
  leftover reservation. `android:windowSoftInputMode="adjustResize|stateAlwaysHidden"`
  is what closes it - `stateHidden` alone only applies when the activity is
  first entered.
- **The grid waits for the keyboard to stop.** The pane's box follows the
  keyboard frame by frame, but its terminal is resized once, when the height
  has held for `kTerminalResizeSettleDelay` (`TerminalView.resizeSettleDelay`).
  Until then the view is a shorter window on the same rows, resting where the
  resize will leave it (`RenderTerminal.restingScrollOffset`) so nothing jumps
  when it lands - which is also where "scroll to the bottom" and the follow
  mode have to aim, not `maxScrollExtent`. Resizing on every frame cost two
  buffers a frame and, on the alternate screen, rows dropped for good at each
  step. A change of width is never held back.
- **The debounce moved to the packet.** Every intermediate height would
  otherwise be a window-change the
  remote shell acts on. `PtyResizeReporter` holds the last size for 120ms and
  sends once. Throttling the layout to protect the pty was the wrong layer.
  Settling back on the size the server already has (the layout passing
  through another one, as it can on the way back from the background) sends a
  one-row nudge first: the local buffer was resized twice, the pty never, so
  without it no SIGWINCH comes and the program never repaints over what the
  resizes left - until the keyboard changes the size for real.

### A regular keyboard for AI agents

A shell gets a keyboard without suggestions or corrections: no dictionary
knows its commands. An AI agent takes prose, so while one has the terminal the
pane sets `TerminalView.naturalText` and the keyboard works as in any text
field. `terminal_view` keeps the keyboard's text as a mirror of the line and
sends what makes the line read the same: backspaces, then the new text.

- **The agent on the server says what is in front.** Since 0.26.0 it sends
  `OSC 5387;termphin-program;<name>[;agent]` on every attach and change, read
  by `frontProgramFrom` into `ActiveSessionView.frontProgram`.
  `isAgentInFront` takes the names `programName` knows, and any program that
  reports its own status (`;agent`), which is how one behind `ssh` is known.
  Never told from the screen: a guess would switch the keyboard mid-word.
- **What the keyboard holds has to be what stands before the cursor.** Every
  write the keyboard did not make - a toolbar key, a paste, a suggestion, a
  mouse report - and every letter sent as Ctrl or Alt goes through
  `forgetTypedText`, or a correction would erase the wrong characters.
- Plain at a password prompt whatever is in front, on a desktop, and with
  `agentKeyboardSetting` off. Without the agent on the server nothing says
  what is in front, so the keyboard stays plain.

### Notifications from programs

A program asks the terminal for a notification with an OSC sequence that
prints nothing: `OSC 9` (iTerm2's; Claude Code sends it with
`preferredNotifChannel` set to `iterm2`), `OSC 777;notify` (rxvt's, and what
`termphin notify` in the agent writes) or kitty's one-shot `OSC 99`.
`TerminalNotification.fromOsc` reads all three into one line of text each.

- **The session hears it, not the pane.** `SessionTerminal` parses every
  session whether a pane is bound or not, so it hands notifications to
  `ActiveSessionView.notifications` itself and forwards the OSC to the pane
  after. A replay never raises one again.
- **News is what the user is not looking at.** `TerminalAlerts` posts unless
  the app is in front with the terminal shown (`MainShell` keeps
  `SshSessionManager.terminalOnScreen`) on that very session, or on a pane
  beside it in a split (`SshSessionManager.sessionsOnScreen`). On a desktop
  "in front" also needs the window to have the focus: one behind another
  app's, or hidden in the tray, is not being looked at. One per session
  every 3 s, the newest replacing the last (`terminalAlertId`), and a
  notification with only a title takes the machine's name as its title
  (anonymised when `anonymizeSetting` is on).
- Tapping one opens its session through `terminalOverlayProvider`, behind the
  PIN when one is due. `_AppGate` takes every tap, a server's push included.
- **A tap that launched the app opens on the session, never on Home first.**
  `main()` reads it before the first frame (`_readLaunchTap`: the plugin's
  launch details, and `PushService.followTaps` for a push, which asks nothing
  of the network - registering the phone comes after). It waits in the
  service until the gate sets its handler; the gate holds it until the PIN is
  in and the saved machines are read, asks for the session, and only then
  builds the shell, which starts with the terminal on screen. The startup
  dialogs (terms, what's new, the review prompt) wait for the next launch.
- **A tap in a running app shows the session `atOnce`**, without the
  terminal's entrance, and closes the pages lying over the shell - the
  terminal lives in the shell, so it would open out of sight beneath them.
  Dialogs, forms (`fullscreenDialog`) and pages with something unsaved stay.
- `terminalSettings.programNotifications` turns it off; it is in the backup.

### Drawing the terminal

Two switches in `lib/widgets/terminal/terminal_rendering.dart` and
`frame_stats_overlay.dart`, both compile-time:

- `terminal_view`'s glyph atlas is on: printable ASCII is stamped from an
  image of the font, one draw a line, instead of laid out as a paragraph per
  run of one style. `--dart-define=TERMINAL_GLYPH_ATLAS=false` turns it off.
  `test/widgets/terminal/glyph_atlas_real_font_test.dart` holds it to the same
  ink as the laid-out text in the font the app ships.
- `--dart-define=FRAME_STATS=true` puts `FrameStatsOverlay` in the corner of
  every pane: frames drawn in the last second, mean UI and raster time, and
  how many overran the display's frame. A tap flips the atlas, so the two
  ways of drawing can be compared on the same session. A measuring build,
  never a release.

`repos/terminal_view/benchmark/render_benchmark_test.dart` measures the UI
thread's side of a frame on the host, for comparing one build of the view
with another.

### Tab strip position

`tabBarPositionSetting` (Settings → Terminal → On screen, "Tabs at the bottom")
moves the portrait tab strip out of the `AppBar` and into the body `Column`,
between the session and the key toolbar - so in the file browser, which has
no toolbar, it is the bottom row. **Moving it must never resize the pane**:
the strip is the same height in either place and nothing is added around it
(`terminal_tab_bar_position_test.dart` pins the pane's size across a switch).
The toolbar's own top line parts tabs from keys; a gap would cost rows.
Landscape keeps the side rail either way.

A phone on its side with the keyboard open has no height for a two-row key
toolbar: it is then drawn one row to a page, the same keys in the same order.

### Action dock

The floating draggable button on the terminal and the tile panel it opens -
`FloatingActionDock`, `showActionDockMenu`, `DockAction` and its order/hidden state
(`lib/services/settings/action_dock_settings.dart`), edited on
`ActionDockSettingsScreen`. It used to be called the command palette, which it
is not - there is nothing to type into. The SharedPreferences keys still read
`command_palette_*` so the rename does not reset anyone's layout. The name
survives in `snippet_picker_panel.dart`, which really is a search-and-run
palette.

The editor draws the panel tile for tile over a tray of the hidden ones.
Dragging inserts (`placeDockAction`), never swaps, and a tray tile can be
dragged straight to its place; hiding and showing go through the corner badge
only, so a stray tap on the panel changes nothing. Every edit stores the order
visible-first (`hideDockAction`), so no hidden action sits unseen between two
visible ones. A mouse drags at once, a finger long-presses first.

### Special-keys toolbar and its editor

Action table, grid shape and persistence in `lib/services/settings/toolbar_layout.dart`;
the live toolbar is `SpecialKeysToolbar`; the editor is `ToolbarSettingsScreen`.

- **Settings → Terminal → On screen is where both this and the action dock are
  switched on**, one switch each, and the row into each editor is only drawn
  under a switch that is on. Neither editor carries its own switch. Turning the
  toolbar off is a hide, not a reset. `TerminalScreen` watches both settings and
  keeps the two conditions apart (`terminalLive` vs `showToolbar`) - neither may
  take the other down with it.
- **One key widget, `ToolbarKeyButton`, draws keys everywhere** - over a session
  and in the editor's grid. Anything that previews a toolbar key uses this or it
  is not a preview. `toolbarSchemeFromTheme` is the matching palette for use
  outside a session.
- The editor is a **pinned grid over a scrolling pool**, because both ends of a
  placement gesture have to be visible at once. Drag is the accelerator,
  tap-slot-then-key is the one-handed path. A key sits in one slot only: placing
  one already on the toolbar moves it and blanks the old slot.
- **Shrinking the grid asks first.** `ToolbarLayout.resized` silently drops what
  no longer fits, so `keysLostByResize` counts the casualties for the editor to
  put a number in front of the user.
- **A layout is one of several: `ToolbarProfiles`**, on `ToolbarProfilesScreen`.
  A profile carries the whole grid, shape included. `toolbarSettings.layout`
  stays what the live toolbar reads every frame - a copy of the active profile's
  layout, kept in step by `saveToolbarLayout` and `activateToolbarProfile`, the
  only two ways in, so nothing that draws a toolbar knows profiles exist. A
  store that reads back as nothing falls back to the five legacy grid keys.
  Export carries every profile plus the active id, and the single layout
  alongside them for a backup restored onto an older build.
- **Switching mid-session is Quick actions** (`session_quick_sheet.dart`),
  opened by the caret beside the tab strip's plus, whatever the active tab is
  doing. It opens on Sessions (`SessionSwitchList`): every open tab by name,
  since a phone's strip shows two at best. Each row carries the tab's own menu,
  there for a tab that is not open too, and New connection stands above the
  list. Everything runs after the sheet has closed (`LeaveSheet`). Its Toolbar
  tab draws every profile's first page with `ToolbarKeyButton` and a tap goes
  through `activateToolbarProfile`; its Appearance tab writes scheme, font and
  font size straight into `terminalSettings`. No light/dark switch there: the
  session's chrome follows the terminal scheme, so it would change nothing on
  screen. With the toolbar off there is no Toolbar tab. It is built from the
  add-session sheet's parts - title, `surfaceElevated` cards, `TagChip`s - and
  its tabs are `SegmentedSwitch`, the same control as the tab menu's
  terminal/files switch.
- **A layout can arrive as a link: `termphin://toolbar?d=...`**
  (`toolbar_share_link.dart`), base64url JSON of the shape and the app's key
  ids. It goes through the same gate as an `ssh://` link, so it waits behind
  the PIN and the relock, and `ToolbarImportSheet` only asks: every page
  drawn, every text key spelled out with those that press Enter marked, then
  Add or Add and use. Reading one is strict - snippets (they name something
  on the sender's phone) and unknown keys are left out and counted, the
  shape is clamped, and the order is padded with blanks and deduplicated in
  place, because `normalizeToolbarOrder` would otherwise fill gaps from the
  default layout and shift keys after a duplicate.

### Notifications and sheets

`AppNotifications` is the only way to show transient feedback. Toasts drop in
at the top of the screen, just under the status bar, up to three at a time, in
a root `OverlayEntry`; the stack clears as one unit. A short message with
nothing to tap is a pill; a title, an action or a second line make it a card
tinted with its kind. A repeat while it is up counts on the one shown (×2).
How long one stays follows its length (an alert 12 s); errors buzz once, alerts twice,
confirmations not at all. **Do not use `ScaffoldMessenger`/`SnackBar`** - the
bottom of the screen belongs to the nav bar, the session dock and the key
toolbar.

`AppNotifications.alert` is the in-app stand-in for a terminal notification:
while Termphin is in front, `terminalSettings.openAppNotices` is on and
`openAppNoticeStyle` is `app` (both the defaults), `InAppAlerts` hands a
program's alert from another session, or a server's push, to the app shell,
which shows it as a card with "Open" instead of posting a system
notification. With the style set to `system`, behind the PIN screen or in the
background, the system notification is posted; with `openAppNotices` off,
nothing is while the app is in front. Either way the session's tab gets a dot
(`SshSessionManager.noteUnread`) until it is looked at.

**Context bars:** selecting rows (machines, keys, snippets, files) and the
transfer bar all use `ContextBar` - a flat docked strip, never a floating card,
tinted while selecting. Actions that do not fit move into "More" from the end,
so a split pane gets the same bar. The file browser and the transfer bar dock
it at the top; machines, keys and snippets dock it at the bottom, within reach
of the thumb, through `SelectionActionHost`, which pushes the list up.

`showAppSheet` is the only way to open a bottom sheet - and on a desktop it
opens the same content as a dialog instead (`docs/architecture/desktop.md`).
**Do not call `showModalBottomSheet` directly** - every sheet used to pass its own `shape`,
silently dropping the theme's styling, and announced the drag gesture three
different ways. The helper draws the handle and leaves shape and background to
`bottomSheetTheme`. `handle: false` is for a `DraggableScrollableSheet`, which
resizes below a bar that has to live inside that child to move with it; that
child is an `AppDraggableSheet`, which stops being draggable in a dialog.

**Anonymize:** `anonymizeProvider` + `IdentityAnonymizer` swap machine names,
hosts and usernames for deterministic placeholders across every screen. Display
only - the profile on disk and the host connected to are untouched. Anything
rendering a profile's identity is expected to honour it.


## Layout and theme

### Content width and system bars

The app is edge to edge, so nothing below the app bar gets its bottom inset for
free: a `Scaffold` body is padded for a `bottomNavigationBar` and nothing else.
A scaffold body is wrapped in `SafeArea(top: false)`; `showAppSheet` does the
same for sheets it draws a handle on, and leaves the `handle: false` ones alone.

The reading width is `ContentGutter`, **not `DesktopContentWidth`**, for
anything that scrolls. Both centre `kContentMaxWidth` on a wide window, but
`DesktopContentWidth` boxes the child, and a box around a scroll view is a box
around the gesture - a drag started in the margin beside a centred list scrolled
nothing. `ContentGutter` hands the view an `EdgeInsets` to add to its **own**
padding, so the viewport keeps full width. `LargeTitleScaffold` passes it as the
third argument to `bodyBuilder`; a `CustomScrollView` takes it as one
`SliverPadding` + `SliverMainAxisGroup`. `DesktopContentWidth` stays for what
does not scroll.

The large title is for the four main tabs only. A page opened from one of them
is a `LargeTitleScaffold.page`: its title sits small in the bar from the start,
and `LargeTitleHeader` draws just the subtitle there, if the page has one worth
reading. Its "add" is a plus in the bar.

### The wide-layout side rail

Replaces the bottom nav on desktop and in any window at least 600 across
(`isWideLayout`), whichever way up it is: a tablet, an opened foldable, a phone
on its side. All get the same rail, collapsed or not as the user leaves it.
Folding is only a resize - the activity is not restarted and the sessions stay -
so nothing may read the width once and keep it. On a desktop both rails carry the app's destinations at
the top and the open sessions under them - see `desktop.md`. There are two - `_Sidebar` in `main_shell.dart` and
`_buildTabRail` in `terminal_screen.dart` - and they are the same strip down the
same edge, so they share `kNavRailWidth`/`kNavRailCollapsedWidth` and
`NavRailToggleButton` rather than each carrying its own copy of 240.

- **An opened foldable and an upright tablet are a book** (`isBookLayout`): the
  terminal's rail there has its own `bookTerminalRailCollapsedSetting`,
  collapsed at first, since a full rail takes a quarter of the terminal's
  columns. `terminalRailSetting` picks between the two.
- **One setting for both** everywhere else, `sidebarCollapsedSetting`. They are never on screen
  together, so collapsing one while the other stayed wide would read as the app
  having forgotten.
- **Collapsed, the labels go and the icons stay.** Whatever a row said in words
  has to survive as a tooltip, and a session tab keeps the status ring around
  its avatar. The session tab's tooltip is `TooltipTriggerMode.manual`
  deliberately: a tab is reordered by long-press, and a tooltip answering the
  same gesture stopped collapsed tabs from being dragged at all.
- **`_Sidebar`'s width is the rail plus the left safe-area inset**, because the
  rail sits *behind* a landscape cutout rather than beside it and the `SafeArea`
  inside hands the contents the full rail back. Without the sum, a collapsed
  rail is 64pt with a 48pt cutout taken out of it - the bug that made it read as
  a clipped smear. The terminal's rail needs no sum; its landscape branch
  already wraps the row in a `SafeArea`.
- **The width animates; the contents do not reflow with it.** Both rails lay
  children out at the width being animated *to* and clip with
  `ClipRect`/`OverflowBox`. A 240pt label has no legible form at 100pt.

### Theme

Material 3, light and dark, in `lib/theme/theme.dart`. Every interface colour
lives on `AppColors`, a `ThemeExtension`, and is read off the context:
`context.colors.textPrimary`, **never a constant** - that is what makes a widget
a dependent of the theme so it repaints when the palette changes. `AppTheme`
keeps only what does not vary: the token scales, font families, terminal colour
schemes. Reading a colour off the context means the surrounding
expression cannot be `const` - drop the `const`, do not reach for the constant.

`themeModeProvider` over `AppThemeMode`: `system` by default, `light`/`dark` to
pin one. `loadAppSettings()` reads it before `runApp` so a light-theme
user never sees a dark first frame. The terminal keeps its own scheme either
way.

Both palettes are tuned by contrast ratio, and
`test/theme/palette_contrast_test.dart` asserts the ranges **in both
directions** - too much contrast is as much a defect as too little. Separation
comes from the step between `surfaceCard` and `backgroundPrimary`, so
`surfaceBorder` stays a hint (under 1.35 against its own surface);  `AppCard`
drops the stroke entirely in dark. `surfaceBorderStrong` is for edges that carry
themselves - menus, dialogs, popovers over a scrim. Not bottom sheets: the grab
handle already announces the edge. Row separators are `surfaceDivider`
(`AppDivider`), never a `Border.all`. Form controls fill with `fieldFill`.

An implicitly animated fill fades to `someColor.invisible` (the `AppColorFade`
extension), **never `Colors.transparent`** - that constant is transparent
*black*, so the colour tweens through grey on its way out. Same reason
`splashColor`/`highlightColor`/`hoverColor`/`focusColor` are set from the accent
in `themeFor`.

**Tokens, not numbers.** Every padding and spacer is an `AppTheme.spaceN`
(2-48), every font size an `AppTheme.fontN`, every icon size an
`AppTheme.iconN`, every corner a `radius*`, every shadow `floatingShadow`,
`raisedShadow` or `popupShadow`, a barrier `scrim`. The names carry the value so
a call site still reads as a layout. A value missing from a scale is snapped to
the nearest step (ties toward the smaller) or, if it is really needed, added to
the scale - never typed at the call site. Fixed brand colours (avatar swatches,
the notification accent, toolbar key accents) are `AppTheme` constants too.
`test/theme/design_tokens_test.dart` fails on a literal padding, spacer, font
size, icon size, corner or colour anywhere in `lib/` outside `lib/theme/`.

**The kit is the only place a shape is drawn.** Before writing a
`Container(decoration: ...)`, a chip or a pill, use `lib/widgets/ui/`:
`AppCard` (plain, `elevated` on sheets and panels, `selected`, tappable with
`onTap`), `AppBadge`/`AppBadge.count` with a `BadgeTone`, `TagChip` (`solid` for
a toggled mode), `SectionHeader` for a caption, `ListSectionHeader` and its
`action` buttons, `SettingsTile`/`SettingsSwitchTile`/`SettingsCheckboxTile`
(`dense` inside a packed card), `SettingsDropdownField<T>`/`SettingsDropdownRow<T>`,
`AppFieldCard` for the fields of a form (they drop their own box inside it, a
hairline between them), `AppChoiceRow` for one of several choices in a card,
`AppDialog` for every dialog with buttons (rounded on a phone, square on a
desktop) and `showChoiceDialog` for a question with more than two answers,
`SheetTitle` for the heading of a bottom sheet,
`AppSearchField` (`dense` in a bar), `BarIconButton`, `EmptyStatePanel`
(`tone: error`, `compact`) and `EmptyStateHint`, `context.colors.fieldDecoration`
for the box of any form control, `RevealButton` for the eye of a secret field,
`FormSaveAction` for a form's Save, `SelectionCheck` for the mark on a picked
choice, `OutcomeLine` for how something the user started ended. A widget that
knows about the app's data - groups, profiles, the toolbar layout - lives with
its feature, not in the kit.

**One look per kind of thing.** The main button is a `FilledButton`. Icons are
`PhosphorIconsRegular` in menus, buttons, settings tiles and empty states;
`Fill` is for the glyph that leads a form field or a backup option, a status,
and a state that is on. Copy is in sentence case, with
"…" for an ellipsis, a plural for every count, and "machine" for a saved
server; `test/i18n/copy_style_test.dart` holds the strings to it.

**Everything has a name and a state.** A screen reader gets a label for every
icon-only control (`AppActionDropdown` falls back to "More actions", a stepper
names what it changes), hears which segment or card is picked, and is told an
outcome as it appears (`test/widgets/ui/accessibility_test.dart`; an
`IconButton` without a tooltip fails `test/architecture/named_controls_test.dart`). Text keeps
4.5:1 on every surface it is drawn on (`test/theme/palette_contrast_test.dart`).

**No sliders** - numeric settings use the `StepperRow`/`ValueStepperRow` +/-
pair, which hits an exact value on the first try.

### Terminal schemes

In a light scheme every `bright*` colour has to be *lighter* than the colour it
brightens, and only `black` may be heavy (over 7:1 against the background) - the
rest stay under 6.5:1 or the output reads muddy rather than coloured.
`terminal_scheme_theme_test.dart` asserts both. Upstream light palettes often
break this, so shipped values deviate where legibility needs them to.

**Terminal chrome follows the terminal scheme.** `TerminalSchemeTheme` wraps
`TerminalScreen` in `MainShell` and swaps in a `ThemeData` built from
`AppColors.fromTerminalScheme`, so tab strip, key toolbar, action dock,
connecting screen and SFTP browser are painted in the selected scheme. It works
without touching any of them because they already read colours off the context,
and it has to wrap from outside the screen since a `Theme` a widget returns sits
below its own `State.context`. The palette derives from the scheme's background,
foreground and ANSI colours rather than its `ui*` fields, so contrast ratios
hold in every scheme.
