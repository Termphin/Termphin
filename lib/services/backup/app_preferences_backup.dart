import '../settings/app_settings.dart';
import '../settings/toolbar_layout.dart';
import 'form_factor_settings.dart';

/// The `terminalSettings` section of a backup.
Future<Map<String, dynamic>> exportTerminalSettings({FormFactor? formFactor}) =>
    _exportSection(BackupSection.terminal, formFactor);

/// The `appPreferences` section of a backup.
///
/// The active toolbar layout is written out alongside the full profile list,
/// so a backup taken here still restores onto a build that predates
/// profiles.
Future<Map<String, dynamic>> exportAppPreferences({
  FormFactor? formFactor,
}) async {
  final toolbar = await toolbarSettings.layout.load();
  final profiles = await toolbarSettings.profiles.load();
  return {
    'toolbarOrder': toolbar.order,
    'toolbarColumns': toolbar.columns,
    'toolbarRows': toolbar.rows,
    'toolbarPages': toolbar.pages,
    'toolbarButtonHeight': toolbar.buttonHeight,
    'toolbarProfiles': [
      for (final profile in profiles.profiles) profile.toJson(),
    ],
    'toolbarActiveProfile': profiles.activeId,
    ...await _exportSection(BackupSection.app, formFactor),
  };
}

/// Restores terminal settings from [values].
Future<void> importTerminalSettings(
  Map<String, dynamic> values, {
  FormFactor? formFactor,
}) => _importSection(BackupSection.terminal, values, formFactor);

/// Restores app preferences from [values], the toolbar's layouts first.
Future<void> importAppPreferences(
  Map<String, dynamic> values, {
  FormFactor? formFactor,
}) async {
  await _importToolbar(values);
  await _importSection(BackupSection.app, values, formFactor);
}

/// The settings [section] keeps under one name each, the toolbar's layouts
/// aside.
Iterable<StoredSetting> _plainSettings(BackupSection section) => kStoredSettings
    .where((stored) => stored.section == section && stored.names.length == 1);

/// Re-read rather than trusting whatever is in memory, since an export can be
/// taken in a process that never loaded them. How text is set belongs to one
/// [FormFactor]: the flat fields carry the phone's, [BackupSection.desktopKey]
/// the desktop's, and the side this device is not comes from the last backup
/// restored here ([OtherFormFactorStore]).
Future<Map<String, dynamic>> _exportSection(
  BackupSection section,
  FormFactor? formFactor,
) async {
  final shared = <String, dynamic>{};
  final own = <String, dynamic>{};
  for (final stored in _plainSettings(section)) {
    await stored.setting.load();
    (stored.byFormFactor ? own : shared)[stored.names.single] = stored.setting
        .toBackup();
  }
  if (formFactor == null) return {...shared, ...own};
  final other = await const OtherFormFactorStore().read(
    section.otherFormFactor,
  );
  final isDesktop = formFactor == FormFactor.desktop;
  return {
    ...shared,
    ...?(isDesktop ? other : own),
    section.desktopKey: ?(isDesktop ? own : other),
  };
}

/// A field the export did not carry keeps whatever this device has, rather
/// than being reset to the default by its absence.
Future<void> _importSection(
  BackupSection section,
  Map<String, dynamic> values,
  FormFactor? formFactor,
) async {
  final text = formFactor == null
      ? values
      : await _ownText(section, values, formFactor);
  for (final stored in _plainSettings(section)) {
    final raw = (stored.byFormFactor ? text : values)[stored.names.single];
    if (stored.accept?.call(raw) ?? true) await stored.setting.restore(raw);
  }
}

/// This [formFactor]'s text settings out of [values]. The other side's are
/// kept in [OtherFormFactorStore], so the next backup taken here carries them
/// on.
Future<Map<String, dynamic>> _ownText(
  BackupSection section,
  Map<String, dynamic> values,
  FormFactor formFactor,
) async {
  final mobile = pickFields(values, [
    for (final stored in _plainSettings(section))
      if (stored.byFormFactor) stored.names.single,
  ]);
  final nested = values[section.desktopKey];
  final desktop = nested is Map ? Map<String, dynamic>.from(nested) : null;
  final isDesktop = formFactor == FormFactor.desktop;
  final other = isDesktop ? mobile : desktop;
  if (other != null && other.isNotEmpty) {
    await const OtherFormFactorStore().write(section.otherFormFactor, other);
  }
  return (isDesktop ? desktop : mobile) ?? const {};
}

/// The single-layout `toolbarOrder` is applied first, and then, when
/// present, the full `toolbarProfiles` list - a file holding both is one
/// written by a build that has profiles, and its active profile is the
/// layout to end on; a shared id there is the same layout under two names,
/// so the incoming one replaces it rather than landing beside it.
Future<void> _importToolbar(Map<String, dynamic> appPrefs) async {
  final toolbarOrderRaw = appPrefs['toolbarOrder'] as List?;
  if (toolbarOrderRaw != null) {
    final current = await toolbarSettings.layout.load();
    final imported = current.copyWith(
      order: toolbarOrderRaw.map((e) => e?.toString() ?? '').toList(),
      columns: (appPrefs['toolbarColumns'] as num?)?.toInt(),
      rows: (appPrefs['toolbarRows'] as num?)?.toInt(),
      pages: (appPrefs['toolbarPages'] as num?)?.toInt(),
      buttonHeight: (appPrefs['toolbarButtonHeight'] as num?)?.toDouble(),
    );
    await saveToolbarLayout(imported);
  }

  final profilesRaw = appPrefs['toolbarProfiles'] as List?;
  if (profilesRaw != null) {
    final imported = [
      for (final entry in profilesRaw)
        if (entry is Map<String, dynamic>) ToolbarProfile.fromJson(entry),
    ].nonNulls.toList();
    if (imported.isNotEmpty) {
      final importedIds = imported.map((p) => p.id).toSet();
      final current = await toolbarSettings.profiles.load();
      final merged = ToolbarProfiles(
        profiles: [
          for (final profile in current.profiles)
            if (!importedIds.contains(profile.id)) profile,
          ...imported,
        ],
        activeId: appPrefs['toolbarActiveProfile'] as String?,
      );
      await saveToolbarProfiles(merged);
      await activateToolbarProfile(merged.activeId);
    }
  }
}
