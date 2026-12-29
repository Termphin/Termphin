# CLAUDE.md

Termphin is an SSH client in Flutter for phones and desktops (package
`termphin`). `lib/` is split by topic and `test/` mirrors it.

Before changing a subsystem, read its file in `docs/architecture/`
(`overview.md` is the map). Building and releasing: `docs/release.md`.

## Commands

```bash
flutter analyze
flutter test                 # or one file: flutter test test/foo_test.dart
dart run slang               # after editing lib/i18n/strings_en.i18n.json
```

## Rules

- English everywhere. No `//` comments, only docstrings (`///`).
- Commits and PR titles: one Conventional Commits line, no body. Everything
  lands on `main` through a pull request. A `v*` tag starts a release and
  cannot be taken back.
- A bug fix comes with a test that fails without it.
- Every string a user sees goes into `lib/i18n/strings_en.i18n.json`.
- State lives in Riverpod providers. The session manager is reached through
  `sshSessionManagerProvider`.
- A new setting is a `Setting<T>`, added to `kStoredSettings`, which is also
  where it gets its backup name and sync group. A new field on a record goes
  into the backup too.
- Use the shared kit in `lib/widgets/ui/`. Colours come from `context.colors`,
  sizes from `AppTheme`, Material from `package:material_ui`.
- Open things with `showAppSheet`, `pushAppPage`, `pushAppForm` and
  `pushAppWindow`, and show messages with `AppNotifications`.
- Ask `platformHas(PlatformFeature.x)` or `isDesktopPlatform`, never the
  platform's name.
- Names, hosts and usernames on screen honour `anonymizeProvider`.
- Never commit a Firebase config file or `pubspec_overrides.yaml`.
- `ITSAppUsesNonExemptEncryption` stays out of `Info.plist`.

## Sibling repositories

`terminal_view`, `tray_kit` and `termphin-agent` are submodules in `repos/`.
The first two are used from pub. After an agent release run
`scripts/update_agent_from_github.sh`.
