import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../models/ssh_profile.dart';
import 'ssh_session_manager_provider.dart';

/// How many sibling tabs a freshly opened terminal screen pulls in alongside
/// the session that was actually requested.
enum SiblingScope {
  /// Only the requested session - a single session row on the home screen.
  none,

  /// Every live or restorable tab that belongs to the same profile - a
  /// machine card on the home screen.
  sameProfile,

  /// Every live or restorable tab across every profile - the session dock
  /// and cold start resume whatever strip was open before, regardless of
  /// which machine each tab belongs to.
  all,
}

/// A session to put on screen: its id, its machine and which tabs come with
/// it. [atOnce] skips the terminal's entrance, for a tap outside the app that
/// already said where to go: whatever screen was up last is not a place the
/// user is coming from.
typedef TerminalRequest = (String, SshProfile, SiblingScope, {bool atOnce});

class TerminalOverlayNotifier extends Notifier<TerminalRequest?> {
  @override
  TerminalRequest? build() => null;

  /// This provider carries a request, not a value, and the same request can
  /// legitimately be made twice: tapping a session row for the session the
  /// overlay was last asked to show is how anyone re-opens a session they
  /// detached. Records compare structurally, so the default `previous != next`
  /// would drop that second tap on the floor, and since `MainShell` reveals
  /// the terminal only from a listener on this provider, the tap would do
  /// nothing at all.
  @override
  bool updateShouldNotify(TerminalRequest? previous, TerminalRequest? next) =>
      true;

  void show(
    String sessionId,
    SshProfile profile, {
    SiblingScope scope = SiblingScope.all,
    bool atOnce = false,
  }) {
    state = (sessionId, profile, scope, atOnce: atOnce);
  }

  /// What tapping a machine does, wherever it is tapped: its first live tab,
  /// else the tab whose remote session is still running, else a new one.
  /// Exactly one session - the machine's other tabs are rows of their own.
  ///
  /// [withoutAgent] always opens a new tab, a plain shell that ends with its
  /// connection, leaving the machine's agent sessions alone.
  void openProfile(
    SshProfile profile, {
    bool withoutAgent = false,
    bool atOnce = false,
  }) {
    if (withoutAgent) {
      show(
        const Uuid().v4(),
        profile.copyWith(useAgent: false),
        scope: SiblingScope.none,
        atOnce: atOnce,
      );
      return;
    }
    final manager = ref.read(sshSessionManagerProvider);
    final live = manager.getSessionsForProfile(profile.id);
    if (live.isNotEmpty) {
      final first = manager.allTabsForProfile(profile.id).first;
      show(first.id, first.profile, scope: SiblingScope.none, atOnce: atOnce);
      return;
    }
    show(
      manager.resumableTabIdForProfile(profile.id) ?? const Uuid().v4(),
      profile,
      scope: SiblingScope.none,
      atOnce: atOnce,
    );
  }

  void hide() {
    state = null;
  }
}

final terminalOverlayProvider =
    NotifierProvider<TerminalOverlayNotifier, TerminalRequest?>(
      TerminalOverlayNotifier.new,
    );
