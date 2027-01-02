import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../i18n/strings.g.dart';
import '../../services/sftp/cancel_token.dart';
import '../../services/sftp/disk_usage.dart';
import '../../services/sftp/sftp_remote_ops.dart';
import '../../services/sftp/sftp_service.dart';
import '../../theme/theme.dart';
import '../../utils/format_size.dart';
import '../../utils/sftp_path.dart';
import '../ui/app_card.dart';
import '../ui/app_divider.dart';
import '../ui/app_sheet.dart';
import '../ui/sheet_title.dart';

/// How full a disk is when its bar starts to warn, and when it turns red.
const _kDiskFilling = 0.85;
const _kDiskFull = 0.95;

/// Shows how full the disk under the folder [path] is, and how much of it the
/// folder takes.
Future<void> showSftpUsage(
  BuildContext context, {
  required SftpService sftp,
  required String path,
}) => showAppSheet<void>(
  context: context,
  builder: (_) => SftpUsageSheet(sftp: sftp, path: path),
);

class SftpUsageSheet extends StatefulWidget {
  const SftpUsageSheet({super.key, required this.sftp, required this.path});

  final SftpService sftp;
  final String path;

  @override
  State<SftpUsageSheet> createState() => _SftpUsageSheetState();
}

class _SftpUsageSheetState extends State<SftpUsageSheet> {
  ServerDisk? _disk;
  bool _diskAsked = false;
  int? _folder;
  bool _folderFailed = false;
  final _closed = CancelToken();

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _closed.cancel();
    super.dispose();
  }

  /// The folder a disk is mounted in is the disk itself, which has said
  /// already how much is on it.
  bool get _isWholeDisk => switch (_disk) {
    final disk? => sameSftpPath(disk.mount, widget.path),
    null => false,
  };

  Future<void> _load() async {
    try {
      _disk = await widget.sftp.diskOf(widget.path, cancel: _closed);
    } catch (_) {}
    if (!mounted) return;
    setState(() => _diskAsked = true);
    if (_isWholeDisk) return;
    try {
      final size = await widget.sftp.folderSize(widget.path, cancel: _closed);
      if (mounted) setState(() => _folder = size);
    } catch (_) {
      if (mounted) setState(() => _folderFailed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetTitle(t.usage.title),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTheme.space16,
              0,
              AppTheme.space16,
              AppTheme.space16,
            ),
            child: AppCard(
              elevated: true,
              child: Column(
                children: [
                  _buildDisk(t),
                  if (_diskAsked && !_isWholeDisk) ...[
                    const AppDivider(),
                    Padding(
                      padding: const EdgeInsets.all(AppTheme.space16),
                      child: _UsageLine(
                        icon: PhosphorIconsRegular.folder,
                        path: widget.path,
                        value: _folderFailed
                            ? t.sftp.properties.unknownSize
                            : switch (_folder) {
                                final size? => formatFileSize(size),
                                null => t.sftp.properties.measuring,
                              },
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDisk(Translations t) {
    final colors = context.colors;
    final detail = TextStyle(
      color: colors.textSecondary,
      fontSize: AppTheme.font12,
    );
    final disk = _disk;
    return Padding(
      padding: const EdgeInsets.all(AppTheme.space16),
      child: disk == null
          ? _diskAsked
                ? Text(t.usage.unknownDisk, style: detail)
                : const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                _UsageLine(
                  icon: PhosphorIconsRegular.hardDrives,
                  path: disk.mount,
                  value: t.usage.free(size: formatFileSize(disk.free)),
                ),
                const SizedBox(height: AppTheme.space12),
                LinearProgressIndicator(
                  value: disk.share,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                  backgroundColor: colors.surfaceOffset2,
                  color: switch (disk.share) {
                    >= _kDiskFull => colors.error,
                    >= _kDiskFilling => colors.warning,
                    _ => colors.primary,
                  },
                ),
                const SizedBox(height: AppTheme.space8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        t.usage.used(
                          used: formatFileSize(disk.used),
                          total: formatFileSize(disk.total),
                        ),
                        style: detail,
                      ),
                    ),
                    Text('${(disk.share * 100).round()}%', style: detail),
                  ],
                ),
              ],
            ),
    );
  }
}

/// A place on the server, and how much there is of something in it.
class _UsageLine extends StatelessWidget {
  const _UsageLine({
    required this.icon,
    required this.path,
    required this.value,
  });

  final IconData icon;
  final String path;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Row(
      children: [
        Icon(icon, size: AppTheme.icon20, color: colors.textSecondary),
        const SizedBox(width: AppTheme.space10),
        Expanded(
          child: Text(
            sftpPathToDisplay(path),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: colors.monoStyle.copyWith(
              color: colors.textPrimary,
              fontSize: AppTheme.font13,
            ),
          ),
        ),
        const SizedBox(width: AppTheme.space12),
        Text(
          value,
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: AppTheme.font14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
