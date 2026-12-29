/// Where someone was when Pro was put in front of them: what the paywall
/// reports as [AnalyticsProperty.source], so the funnel shows which moments
/// sell and which only annoy.
enum ProSource {
  account('account'),
  settingsNotifications('settings_notifications'),
  syncCard('sync_card'),
  liveStatus('live_status'),
  settings('settings'),
  whatsNew('whats_new'),

  /// The bell on a machine, shown without Pro.
  machineBell('machine_bell'),

  /// The sync row on the export and import screen.
  backup('backup');

  const ProSource(this.id);

  final String id;
}
