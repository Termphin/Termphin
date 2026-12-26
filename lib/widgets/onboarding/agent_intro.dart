import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../i18n/strings.g.dart';
import '../../services/ssh/ssh_session_manager.dart';
import '../../theme/theme.dart';
import '../ssh/remote_agent_info_sheet.dart';
import '../ui/app_badge.dart';
import '../ui/app_card.dart';
import '../ui/app_divider.dart';
import '../ui/settings_tile.dart';

/// What onboarding says about the Termphin agent before anything is put on a
/// server: the switch for it, what works only with it, and what it is.
///
/// The switch is [remoteAgentSetting], the one in Settings, so a choice made
/// here is the choice there. Turned off, the list stays and is crossed out:
/// what is given up is on screen at the moment of giving it up.
class AgentIntro extends StatelessWidget {
  const AgentIntro({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final colors = context.colors;
    return ValueListenableBuilder<bool>(
      valueListenable: remoteAgentSetting,
      builder: (context, enabled, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard.fields(
            elevated: true,
            children: [
              SettingsSwitchTile(
                key: const ValueKey('onboardingAgentSwitch'),
                dense: true,
                title: t.onboarding.agentSwitch,
                subtitle: enabled
                    ? t.onboarding.agentSwitchOn
                    : t.onboarding.agentSwitchOff,
                value: enabled,
                onChanged: remoteAgentSetting.set,
              ),
              const AppDivider(),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTheme.space14,
                  AppTheme.space12,
                  AppTheme.space14,
                  AppTheme.space6,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.onboarding.agentOnly,
                      style: colors.uiSmall.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: AppTheme.space8),
                    for (final (feature, pro) in [
                      (t.onboarding.agentOnlySurvive, false),
                      (t.onboarding.agentOnlyDevices, false),
                      (t.onboarding.agentOnlyAlerts, false),
                      (t.onboarding.agentOnlyFolder, false),
                      (t.onboarding.agentOnlyLive, true),
                    ])
                      _Feature(label: feature, pro: pro, available: enabled),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTheme.space12),
          Text(
            enabled ? t.onboarding.agentFacts : t.onboarding.agentWithout,
            style: colors.uiSmall.copyWith(height: 1.4),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () => showRemoteAgentInfoSheet(context),
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              child: Text(t.settings.remoteAgentHowItWorks),
            ),
          ),
        ],
      ),
    );
  }
}

/// One thing that needs the agent, ticked while it is on and crossed out
/// while it is off. [pro] marks one that needs Pro as well.
class _Feature extends StatelessWidget {
  const _Feature({
    required this.label,
    required this.pro,
    required this.available,
  });

  final String label;
  final bool pro;
  final bool available;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      enabled: available,
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppTheme.space10),
        child: Row(
          children: [
            Icon(
              available ? PhosphorIconsRegular.check : PhosphorIconsRegular.x,
              size: AppTheme.icon18,
              color: available ? colors.primary : colors.textTertiary,
            ),
            const SizedBox(width: AppTheme.space10),
            Flexible(
              child: Text(
                label,
                style: colors.settingLabel.copyWith(
                  color: available ? null : colors.textTertiary,
                ),
              ),
            ),
            if (pro) ...[
              const SizedBox(width: AppTheme.space8),
              AppBadge(
                Translations.of(context).onboarding.pro,
                tone: BadgeTone.pro,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
