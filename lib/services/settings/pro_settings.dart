import 'setting.dart';

/// Whether someone without Pro sees the bell on their machines, which shows
/// what Pro does for one. Hidden from its own menu; with Pro the bell is
/// always there.
final Setting<bool> showProBellSetting = Setting.boolean(
  'show_pro_bell',
  fallback: true,
);
