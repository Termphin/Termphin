import 'package:material_ui/material_ui.dart';

import '../../i18n/strings.g.dart';
import '../../services/analytics/analytics_service.dart';
import '../ui/settings_tile.dart';

/// The consent to analytics, as a switch in the privacy settings.
class AnalyticsSettingsTile extends StatefulWidget {
  const AnalyticsSettingsTile({super.key});

  @override
  State<AnalyticsSettingsTile> createState() => _AnalyticsSettingsTileState();
}

class _AnalyticsSettingsTileState extends State<AnalyticsSettingsTile> {
  bool _analyticsEnabled = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final analyticsEnabled = await AnalyticsService.instance.loadConsent();
    if (!mounted) return;
    setState(() {
      _analyticsEnabled = analyticsEnabled ?? false;
    });
  }

  Future<void> _onAnalyticsToggle(bool enabled) async {
    setState(() => _analyticsEnabled = enabled);
    await AnalyticsService.instance.setConsent(enabled);
  }

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    return SettingsSwitchTile(
      title: t.settings.analyticsToggle,
      subtitle: t.settings.analyticsToggleSubtitle,
      value: _analyticsEnabled,
      onChanged: _onAnalyticsToggle,
    );
  }
}
