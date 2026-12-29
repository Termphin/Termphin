import 'package:flutter/services.dart';
import 'package:yaml/yaml.dart';

import 'version_compare.dart';

const _releaseNotesAssetPath = 'assets/release_notes.yaml';

/// Keep a Changelog (https://keepachangelog.com) category order.
const _releaseNoteCategoryKeys = [
  'added',
  'changed',
  'deprecated',
  'removed',
  'fixed',
  'security',
];

class ReleaseNoteCategory {
  const ReleaseNoteCategory({required this.label, required this.items});

  final String label;
  final List<String> items;
}

class ReleaseNoteEntry {
  const ReleaseNoteEntry({
    required this.version,
    required this.date,
    required this.categories,
  });

  final String version;
  final String date;
  final List<ReleaseNoteCategory> categories;
}

/// The changelog, for the release notes screen.
///
/// `assets/release_notes.yaml` is the single source of truth: this service
/// reads it in-app, and the website's build pulls the same file in to
/// render its changelog page.
class ReleaseNotesService {
  ReleaseNotesService._();
  static final ReleaseNotesService instance = ReleaseNotesService._();

  List<ReleaseNoteEntry>? _cache;

  /// Parses and caches `assets/release_notes.yaml`.
  ///
  /// An `Unreleased` entry is work that has landed with no version decided
  /// for it yet. Dropping it here keeps it out of the changelog screen, and
  /// keeps a version string [compareVersions] cannot parse away from
  /// [allEntries].
  Future<List<ReleaseNoteEntry>> _loadEntries() async {
    final cached = _cache;
    if (cached != null) return cached;
    final raw = await rootBundle.loadString(_releaseNotesAssetPath);
    final doc = loadYaml(raw) as YamlList;
    final entries = doc
        .where((e) => isReleasedVersion(e['version'] as String))
        .map((e) {
          final categories = <ReleaseNoteCategory>[
            for (final key in _releaseNoteCategoryKeys)
              if (e[key] != null && (e[key] as YamlList).isNotEmpty)
                ReleaseNoteCategory(
                  label: '${key[0].toUpperCase()}${key.substring(1)}',
                  items: (e[key] as YamlList).cast<String>(),
                ),
          ];
          return ReleaseNoteEntry(
            version: e['version'] as String,
            date: e['date'] as String,
            categories: categories,
          );
        })
        .toList();
    _cache = entries;
    return entries;
  }

  /// Full history, newest first - for the Settings screen's review link.
  Future<List<ReleaseNoteEntry>> allEntries() async {
    final entries = await _loadEntries();
    final sorted = [...entries];
    sorted.sort((a, b) => compareVersions(b.version, a.version));
    return sorted;
  }
}
