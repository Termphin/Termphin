import 'dart:async';

import 'package:dartssh2/dartssh2.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../i18n/strings.g.dart';
import '../../providers/anonymize_provider.dart';
import '../../services/sftp/cancel_token.dart';
import '../../services/sftp/file_permissions.dart';
import '../../services/sftp/sftp_service.dart';
import '../../theme/theme.dart';
import '../../utils/format_size.dart';
import '../../utils/sftp_error_handler.dart';
import '../../utils/sftp_path.dart';
import '../ui/app_card.dart';
import '../ui/app_divider.dart';
import '../ui/app_notifications.dart';
import '../ui/app_sheet.dart';
import '../ui/clipboard_and_links.dart';
import '../ui/outcome_line.dart';
import '../ui/sheet_title.dart';

/// Shows what there is to know about [path], with its permissions to change.
/// True when they were changed.
Future<bool> showSftpDetails(
  BuildContext context, {
  required SftpService sftp,
  required String path,
  required bool isFolder,
}) async {
  final changed = await showAppSheet<bool>(
    context: context,
    builder: (_) =>
        SftpDetailsSheet(sftp: sftp, path: path, isFolder: isFolder),
  );
  return changed ?? false;
}

class SftpDetailsSheet extends ConsumerStatefulWidget {
  const SftpDetailsSheet({
    super.key,
    required this.sftp,
    required this.path,
    required this.isFolder,
  });

  final SftpService sftp;
  final String path;

  /// A folder, or a link that leads to one.
  final bool isFolder;

  @override
  ConsumerState<SftpDetailsSheet> createState() => _SftpDetailsSheetState();
}

class _SftpDetailsSheetState extends ConsumerState<SftpDetailsSheet> {
  SftpFileAttrs? _attrs;
  String? _target;
  (String, String)? _owners;
  String _error = '';

  int? _folderSize;
  bool _sizeFailed = false;
  final _counting = CancelToken();

  int _mode = 0;
  bool _inside = false;
  bool _commands = false;
  bool _saving = false;
  String _saveError = '';

  bool get _windows => isWindowsSftpPath(widget.path);

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _counting.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final sftp = widget.sftp;
    try {
      final own = await sftp.stat(widget.path, followLink: false);
      SftpFileAttrs? followed;
      if (own.isSymbolicLink) {
        try {
          _target = await sftp.sftp.readlink(widget.path);
          followed = await sftp.stat(widget.path);
        } catch (_) {
          followed = null;
        }
      }
      if (!mounted) return;
      setState(() {
        _attrs = followed ?? own;
        _mode = (_attrs!.mode?.value ?? 0) & 0xFFF;
      });
    } catch (error) {
      if (mounted) setState(() => _error = resolveSftpError(error, t));
      return;
    }
    unawaited(_loadOwners());
    if (!widget.isFolder) return;
    final commands = !_windows && await sftp.commandsRun(widget.path);
    if (mounted) setState(() => _commands = commands);
    try {
      final size = await sftp.folderSize(widget.path, cancel: _counting);
      if (mounted) setState(() => _folderSize = size);
    } catch (_) {
      if (mounted) setState(() => _sizeFailed = true);
    }
  }

  /// Names of the owner and group only stand in a listing of the folder this
  /// is in, so until that is read, or without it, the numbers do. They do
  /// too while names are hidden: an owner's is a user name of the server.
  Future<void> _loadOwners() async {
    if (widget.path == '/') return;
    final name = widget.path.split('/').lastWhere((part) => part.isNotEmpty);
    try {
      final siblings = await widget.sftp.listDirectory(
        sftpParentPath(widget.path),
      );
      for (final entry in siblings) {
        if (entry.filename != name) continue;
        final owners = FilePermissions.owners(entry.longname);
        if (mounted) setState(() => _owners = owners);
        return;
      }
    } catch (_) {
      return;
    }
  }

  bool get _changed => _inside || _mode != ((_attrs?.mode?.value ?? 0) & 0xFFF);

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _saveError = '';
    });
    try {
      await widget.sftp.setPermissions(widget.path, _mode, recursive: _inside);
      if (!mounted) return;
      AppNotifications.success(context, t.sftp.properties.saved);
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveError = resolveSftpError(error, Translations.of(context));
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final colors = context.colors;
    final attrs = _attrs;
    final owners = ref.watch(anonymizeProvider) ? null : _owners;
    final p = t.sftp.properties;
    final name = widget.path == '/'
        ? '/'
        : widget.path.split('/').lastWhere((part) => part.isNotEmpty);
    final modified = attrs?.modifyTime;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetTitle(
              name,
              subtitle: _target != null
                  ? p.kindLink
                  : widget.isFolder
                  ? p.kindFolder
                  : p.kindFile,
            ),
            if (_error.isNotEmpty)
              Padding(
                padding: const EdgeInsets.all(AppTheme.space20),
                child: Text(_error, style: TextStyle(color: colors.error)),
              )
            else if (attrs == null)
              const Padding(
                padding: EdgeInsets.all(AppTheme.space32),
                child: Center(child: CircularProgressIndicator()),
              )
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTheme.space16,
                  0,
                  AppTheme.space16,
                  AppTheme.space16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppCard.fields(
                      elevated: true,
                      children: [
                        _Fact(
                          label: p.location,
                          value: sftpPathToDisplay(widget.path),
                          mono: true,
                          onCopy: () => copyToClipboard(
                            context,
                            sftpPathToDisplay(widget.path),
                            message: t.sftp.pathCopied,
                          ),
                        ),
                        if (_target case final target?) ...[
                          const AppDivider(),
                          _Fact(label: p.linksTo, value: target, mono: true),
                        ],
                        const AppDivider(),
                        _Fact(
                          label: p.size,
                          value: !widget.isFolder
                              ? formatFileSize(attrs.size ?? 0)
                              : _sizeFailed
                              ? p.unknownSize
                              : switch (_folderSize) {
                                  final size? => formatFileSize(size),
                                  null => p.measuring,
                                },
                        ),
                        if (modified != null) ...[
                          const AppDivider(),
                          _Fact(
                            label: p.modified,
                            value: DateFormat('d MMM yyyy, HH:mm:ss').format(
                              DateTime.fromMillisecondsSinceEpoch(
                                modified * 1000,
                              ),
                            ),
                          ),
                        ],
                        if (!_windows && attrs.userID != null) ...[
                          const AppDivider(),
                          _Fact(
                            label: p.owner,
                            value: owners?.$1 ?? '${attrs.userID}',
                          ),
                          const AppDivider(),
                          _Fact(
                            label: p.group,
                            value: owners?.$2 ?? '${attrs.groupID}',
                          ),
                        ],
                      ],
                    ),
                    if (!_windows && attrs.mode != null) ..._permissions(t),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _permissions(Translations t) {
    final colors = context.colors;
    final p = t.sftp.properties;
    final rows = [p.ownerCan, p.groupCan, p.everyoneCan];
    final columns = [p.read, p.write, widget.isFolder ? p.enter : p.execute];
    final head = TextStyle(
      color: colors.textTertiary,
      fontSize: AppTheme.font12,
      fontWeight: FontWeight.w600,
    );
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.space4,
          AppTheme.space20,
          AppTheme.space4,
          AppTheme.space8,
        ),
        child: Row(
          children: [
            Expanded(child: Text(p.permissions, style: head)),
            Text(
              '${FilePermissions.symbolic(_mode)}  '
              '${FilePermissions.octal(_mode)}',
              style: colors.monoSmall.copyWith(color: colors.textSecondary),
            ),
          ],
        ),
      ),
      AppCard(
        elevated: true,
        padding: const EdgeInsets.fromLTRB(
          AppTheme.space16,
          AppTheme.space12,
          AppTheme.space8,
          AppTheme.space4,
        ),
        child: Column(
          children: [
            Row(
              children: [
                const Expanded(child: SizedBox.shrink()),
                for (final column in columns)
                  SizedBox(
                    width: _cell,
                    child: Text(
                      column,
                      textAlign: TextAlign.center,
                      style: head,
                    ),
                  ),
              ],
            ),
            for (final (who, row) in rows.indexed)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      row,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: AppTheme.font14,
                      ),
                    ),
                  ),
                  for (final (what, column) in columns.indexed)
                    SizedBox(
                      width: _cell,
                      child: Semantics(
                        label: '$row, $column',
                        child: Checkbox(
                          value: _mode & FilePermissions.bit(who, what) != 0,
                          onChanged: _saving
                              ? null
                              : (_) => setState(
                                  () => _mode ^= FilePermissions.bit(who, what),
                                ),
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
      if (widget.isFolder && _commands) ...[
        const SizedBox(height: AppTheme.space12),
        AppCard(
          elevated: true,
          child: SwitchListTile(
            value: _inside,
            title: Text(p.applyInside),
            subtitle: Text(p.applyInsideHint),
            onChanged: _saving
                ? null
                : (value) => setState(() => _inside = value),
          ),
        ),
      ],
      if (_saveError.isNotEmpty) ...[
        const SizedBox(height: AppTheme.space12),
        OutcomeLine(_saveError, tone: OutcomeTone.error),
      ],
      const SizedBox(height: AppTheme.space16),
      FilledButton(
        onPressed: _changed && !_saving ? _save : null,
        child: _saving
            ? const SizedBox.square(
                dimension: AppTheme.icon18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Text(p.save),
      ),
    ];
  }

  static const double _cell = 60;
}

class _Fact extends StatelessWidget {
  const _Fact({
    required this.label,
    required this.value,
    this.mono = false,
    this.onCopy,
  });

  final String label;
  final String value;
  final bool mono;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return InkWell(
      onTap: onCopy,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTheme.space16,
          vertical: AppTheme.space12,
        ),
        child: Row(
          children: [
            Text(
              label,
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: AppTheme.font14,
              ),
            ),
            const SizedBox(width: AppTheme.space16),
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.end,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: mono
                    ? colors.monoSmall.copyWith(color: colors.textPrimary)
                    : TextStyle(
                        color: colors.textPrimary,
                        fontSize: AppTheme.font14,
                      ),
              ),
            ),
            if (onCopy != null) ...[
              const SizedBox(width: AppTheme.space8),
              Icon(
                PhosphorIconsRegular.copy,
                size: AppTheme.icon16,
                color: colors.textTertiary,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
