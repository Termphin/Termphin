import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../i18n/strings.g.dart';
import '../../providers/account_provider.dart';
import '../../providers/anonymize_provider.dart';
import '../../screens/settings/account_screen.dart';
import '../../services/account/account_service.dart';
import '../../services/pro/pro_service.dart';
import '../../theme/theme.dart';
import '../account/account_avatar.dart';
import '../ui/settings_tile.dart';
import 'settings_group.dart';

/// Account section: who is signed in, with their avatar and plan, or the
/// way in with a plain icon like any other row, and [children] in the same
/// card under it. A build that cannot have accounts leaves the account's own
/// row out, so a fork shows nothing it cannot do.
class AccountSettingsSection extends ConsumerWidget {
  const AccountSettingsSection({super.key, this.children = const []});

  final List<Widget> children;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final available = AccountService.instance.available;
    if (!available && children.isEmpty) return const SizedBox.shrink();
    final t = Translations.of(context);
    final user = ref.watch(accountProvider);
    final anonymize = ref.watch(anonymizeProvider);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.space20),
      child: SettingsGroup(
        title: t.account.section,
        children: [
          if (available)
            ValueListenableBuilder<bool>(
              valueListenable: ProService.instance.active,
              builder: (context, pro, _) => SettingsTile(
                leading: user == null
                    ? SizedBox(
                        width: AppTheme.icon40,
                        child: Icon(
                          PhosphorIconsRegular.user,
                          size: AppTheme.icon22,
                          color: context.colors.textPrimary,
                        ),
                      )
                    : AccountAvatar(
                        user: user,
                        size: AppTheme.icon40,
                        anonymize: anonymize,
                      ),
                title: user == null
                    ? t.account.signIn
                    : anonymize
                    ? '•••'
                    : (user.email ?? user.displayName ?? user.uid),
                subtitle: user == null
                    ? t.account.signInSubtitle
                    : (pro ? t.account.planPro : t.account.planFree),
                destination: () => const AccountScreen(),
              ),
            ),
          ...children,
        ],
      ),
    );
  }
}
