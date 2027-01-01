<h1 align="center">Termphin</h1>

<p align="center">
  <b>The terminal that never loses your session.</b><br>
  An SSH client for your computer, tablet and phone. The shell runs on the<br>
  server, so a dropped connection or a switch of device interrupts nothing.
</p>

<p align="center">
  Free and open source · Android, iOS, Windows, Linux, macOS
</p>

<p align="center">
  <a href="https://termphin.dev/download">Download</a> ·
  <a href="https://termphin.dev/docs/">Manual</a> ·
  <a href="https://termphin.dev/changelog">Changelog</a> ·
  <a href="../../issues/new?template=bug_report.yml">Report a bug</a> ·
  <a href="../../issues/new?template=idea.yml">Suggest an idea</a>
</p>

<p align="center">
  <img src="docs/images/readme-demo.webp" alt="An install started on a computer carries on when picked up on a phone">
</p>

---

## At a glance

- **Sessions that survive.** A small open-source helper keeps the shell alive
  on the server. Your computer can sleep, the Wi-Fi can drop, and the deploy
  keeps going. Come back from any device and pick up where you left off.
- **A real terminal.** Drawn by Flutter, not a web view. htop, vim and every
  TUI render the way they do on your desktop.
- **Keys stay with you.** Sealed with AES-256-GCM in the system keystore.
- **Nothing in between.** Straight to your server. Your SSH traffic never
  passes through ours.

## Who it's for

- **Homelab.** Raspberry Pi, NAS, Proxmox. Check, restart and update from
  whatever is at hand.
- **On call.** An alert at night or on the road. Logs, a service restart and
  a jump host from any device.
- **AI agents.** Claude Code, Codex and OpenCode keep working on the server
  when you disconnect. You get a notification, with what the agent said, when
  it finishes or asks something.

## Download

<a href="https://play.google.com/store/apps/details?id=dev.termphin.termphin"><img src="docs/images/google-play-badge.png" alt="Get it on Google Play" height="56"></a>
<a href="https://apps.apple.com/app/id6813191168"><img src="docs/images/app-store-badge.svg" alt="Download on the App Store" height="56"></a>

| Platform | Where |
|---|---|
| Android | [Google Play](https://play.google.com/store/apps/details?id=dev.termphin.termphin) |
| iOS, iPadOS | [App Store](https://apps.apple.com/app/id6813191168) |
| macOS, Windows, Linux | [termphin.dev/download](https://termphin.dev/download) or [Releases](../../releases/latest) |

Works with any server you can reach over SSH: Linux, macOS, BSD and Windows,
through jump hosts and with 2FA too.

## Features

- **Split screen** - two sessions side by side in one tab; drag the divider, swap the panes
- **Files beside the shell** - browse, upload, download and rename over the same connection
- **Share from any app** - send a file to a server, pick the machine and the folder
- **Autocomplete** - commands and paths from your own history, suggested as you type
- **Fast upload** - pick a file and it lands on the server, with its path pasted at the prompt
- **A real text editor** - syntax highlighting in your terminal colours, find and replace
- **Host key pinning** - a changed server key is stopped, not waved through
- **SSH tunnels** - local and remote port forwards in a tab of their own, turned on without opening a terminal, with web pages opened inside the app
- **Snippets** - save a command with arguments and run it on several machines at once
- **Jump hosts** - reach machines behind a bastion, the way ProxyJump does
- **Fallback addresses** - one machine, a LAN and a Tailscale address, whichever answers
- **Two-factor sign-in** - one-time codes and PAM prompts asked for in the app
- **Reconnects on its own** - retries until the network is back, keeps what you type meanwhile
- **Predictive echo** - on a slow link, what you type shows before the server answers
- **Notifications** - a long command tells you when it finishes, quoting the last line
- **On a computer** - the session list beside the terminal and shortcuts for everything
- **On a phone** - a key toolbar with Esc, Tab, Ctrl and arrows, and an action dock
- **14 color schemes** - dark and light, with font, size, cursor and padding to match
- **Groups** - one set of coloured groups for machines, keys and snippets
- **Encrypted backups** - export everything to one file, sealed with a passphrase

## Free, and Pro if you want more

Everything between your device and your server is free: sessions that
survive, SFTP, tunnels, snippets, keys, and notifications while the app is
open.

Pro adds what needs servers of our own:

- Notifications from your servers with Termphin closed
- Live status of your machines and sessions, without connecting
- Sync of machines, keys, snippets and settings, end-to-end encrypted with a
  passphrase only you know

Monthly, yearly or lifetime, bought in the app. Pro pays for those servers and
keeps Termphin free and open source.

Ideas for what comes next are in the [issues labeled idea](../../issues?q=is%3Aissue+is%3Aopen+label%3Aidea).

## Issues

Before you open an issue, search the existing ones. If yours is already there,
add a comment instead. Never paste a private key or password. To hide
hostnames and usernames in screenshots, turn on **Anonymize** in Settings.

Found a vulnerability? Do not open an issue. See [SECURITY.md](SECURITY.md).

## Building

```bash
flutter pub get
flutter run
```

| Command | |
|---|---|
| `flutter analyze` | lint |
| `flutter test` | tests |
| `dart run slang` | regenerate i18n after editing `lib/i18n/strings_en.i18n.json` |
| `scripts/build_release.sh [android\|ios]` | release build |

How the app is put together is written down in
[docs/architecture](docs/architecture/overview.md).

The committed `android/app/debug-keystore.jks` is the public AOSP debug key and
is meant to be there. Release signing keys are not in this repository.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).

## Related repositories

- [terminal_view](https://github.com/Termphin/terminal_view) - the terminal widget, a fork of xterm
- [termphin-agent](https://github.com/Termphin/termphin-agent) - the server helper that keeps sessions alive

## License

Termphin is free software: you can redistribute it and/or modify it under the
terms of the [GNU General Public License](LICENSE), version 3 or (at your
option) any later version, with the [additional terms](ADDITIONAL-TERMS.md)
section 7 of that license allows - chiefly a permission to distribute
through app stores.

The name Termphin and its logo are not covered by that license - see the
[trademark policy](TRADEMARKS.md). A fork you distribute needs its own name
and icon.
