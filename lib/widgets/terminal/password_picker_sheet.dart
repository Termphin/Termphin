import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../i18n/strings.g.dart';
import '../../models/saved_password.dart';
import '../../models/ssh_profile.dart';
import '../../screens/keys/key_form_screen.dart';
import '../../services/app/identity_anonymizer.dart';
import '../../theme/theme.dart';
import '../settings/pin_check_dialog.dart';
import '../ui/add_row_card.dart';
import '../ui/app_badge.dart';
import '../ui/app_card.dart';
import '../ui/app_sheet.dart';

/// One password the prompt could be answered with.
/// [saved] is null for a machine's own login password.
typedef PasswordChoice = ({
  String label,
  String secret,
  bool linked,
  SavedPassword? saved,
});

PasswordChoice _choiceOf(SavedPassword password, {required bool linked}) => (
  label: password.name,
  secret: password.secret,
  linked: linked,
  saved: password,
);

/// What a password prompt on [profile] could be answered with: the saved
/// passwords set for this machine first, the one it signs in with among them,
/// then a login password of its own, then every other saved one.
List<PasswordChoice> passwordChoices(
  SshProfile? profile,
  List<SavedPassword> saved, {
  required String Function(String name) loginLabel,
  bool anonymize = false,
}) {
  final id = profile?.id;
  final linked = [
    for (final password in saved)
      if (id != null &&
          (password.profileIds.contains(id) ||
              password.id == profile?.savedPasswordId))
        password,
  ];
  final login =
      profile?.authMethod == AuthMethod.password &&
          !linked.any((password) => password.id == profile?.savedPasswordId)
      ? profile?.password
      : null;
  return [
    for (final password in linked) _choiceOf(password, linked: true),
    if (login != null && login.isNotEmpty)
      (
        label: loginLabel(
          anonymize ? IdentityAnonymizer.name(profile!.id) : profile!.name,
        ),
        secret: login,
        linked: false,
        saved: null,
      ),
    for (final password in saved)
      if (!linked.contains(password)) _choiceOf(password, linked: false),
  ];
}

/// The password to type on [profile], or null when the user backed out.
///
/// Always asked, even with one password to offer: which secret goes to the
/// server is the user's call every time, not a guess. The ones set for this
/// machine come first. With nothing to offer the form for a new one opens,
/// already set for this machine.
Future<String?> pickPasswordToType(
  BuildContext context, {
  required SshProfile? profile,
  required List<SavedPassword> saved,
  bool anonymize = false,
}) async {
  final t = Translations.of(context);
  final choices = passwordChoices(
    profile,
    saved,
    loginLabel: (name) => t.terminal.passwordLogin(name: name),
    anonymize: anonymize,
  );
  if (choices.isEmpty) return _addAndType(context, profile);

  final picked = await showAppSheet<Object>(
    context: context,
    builder: (sheetContext) => _PasswordPickerSheet(
      title: t.terminal.passwordPickTitle,
      choices: choices,
    ),
  );
  if (picked is PasswordChoice) return picked.secret;
  if (picked == _addNew && context.mounted) {
    return _addAndType(context, profile);
  }
  return null;
}

/// The saved password to sign in with, or null when the user backed out or
/// did not confirm it is them. The ones set for [profileId] come first.
Future<SavedPassword?> pickSavedPassword(
  BuildContext context, {
  required List<SavedPassword> saved,
  String? profileId,
}) async {
  final t = Translations.of(context);
  bool linked(SavedPassword password) =>
      profileId != null && password.profileIds.contains(profileId);
  final picked = await showAppSheet<Object>(
    context: context,
    builder: (sheetContext) => _PasswordPickerSheet(
      title: t.passwords.pickTitle,
      choices: [
        for (final password in saved)
          if (linked(password)) _choiceOf(password, linked: true),
        for (final password in saved)
          if (!linked(password)) _choiceOf(password, linked: false),
      ],
    ),
  );
  if (!context.mounted) return null;
  if (picked == _addNew) return showPasswordFormScreen(context);
  if (picked is! PasswordChoice) return null;
  return await confirmSavedPasswordUse(context) ? picked.saved : null;
}

const _addNew = #addNew;

Future<String?> _addAndType(BuildContext context, SshProfile? profile) async {
  final created = await showPasswordFormScreen(
    context,
    presetProfileId: profile?.isLocal == true ? null : profile?.id,
  );
  return created?.secret;
}

class _PasswordPickerSheet extends StatelessWidget {
  const _PasswordPickerSheet({required this.title, required this.choices});

  final String title;

  final List<PasswordChoice> choices;

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final navigator = Navigator.of(context);
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppTheme.space20,
              vertical: AppTheme.space14,
            ),
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(
                AppTheme.space16,
                0,
                AppTheme.space16,
                AppTheme.space16,
              ),
              children: [
                for (final (i, choice) in choices.indexed) ...[
                  _ChoiceCard(
                    choice: choice,
                    autofocus: i == 0,
                    onTap: () => navigator.pop(choice),
                  ),
                  const SizedBox(height: AppTheme.space10),
                ],
                AddRowCard(
                  label: t.terminal.passwordAdd,
                  onTap: () => navigator.pop(_addNew),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One password to pick: its name, and a badge on the ones set for the
/// machine the prompt is on. The first one listed holds the focus, so on a
/// desktop Enter types it and the arrows move to another.
class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    required this.choice,
    required this.onTap,
    this.autofocus = false,
  });

  final PasswordChoice choice;
  final VoidCallback onTap;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final colors = context.colors;
    return AppCard(
      elevated: true,
      onTap: onTap,
      autofocus: autofocus,
      padding: const EdgeInsets.all(AppTheme.space14),
      child: Row(
        children: [
          Icon(
            PhosphorIconsRegular.password,
            size: AppTheme.icon20,
            color: choice.linked ? colors.primary : colors.textSecondary,
          ),
          const SizedBox(width: AppTheme.space14),
          Expanded(
            child: Text(
              choice.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: colors.itemTitle,
            ),
          ),
          if (choice.linked) ...[
            const SizedBox(width: AppTheme.space8),
            AppBadge(t.terminal.passwordLinked, tone: BadgeTone.highlight),
          ],
        ],
      ),
    );
  }
}
