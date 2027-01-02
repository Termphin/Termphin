import 'package:material_ui/material_ui.dart';

import '../../i18n/strings.g.dart';
import '../../services/sftp/remote_file_commands.dart';
import '../../theme/theme.dart';
import '../ui/app_dialog.dart';
import '../ui/segmented_switch.dart';

/// Asks what to call an archive and which kind it should be. The name comes
/// back with its extension; null when dismissed.
Future<({String name, ArchiveFormat format})?> showSftpCompressDialog(
  BuildContext context, {
  required String suggestedName,
  required ArchiveFormat initialFormat,
}) => showDialog<({String name, ArchiveFormat format})>(
  context: context,
  animationStyle: AppTheme.popUpAnimation,
  builder: (_) => _CompressDialog(
    suggestedName: suggestedName,
    initialFormat: initialFormat,
  ),
);

class _CompressDialog extends StatefulWidget {
  const _CompressDialog({
    required this.suggestedName,
    required this.initialFormat,
  });

  final String suggestedName;
  final ArchiveFormat initialFormat;

  @override
  State<_CompressDialog> createState() => _CompressDialogState();
}

class _CompressDialogState extends State<_CompressDialog> {
  late final _name = TextEditingController(text: widget.suggestedName);
  late ArchiveFormat _format = widget.initialFormat;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  /// A name typed with the extension is not given a second one.
  void _submit() {
    var name = _name.text.trim();
    if (name.isEmpty || name.contains('/')) return;
    if (!name.toLowerCase().endsWith(_format.extension)) {
      name = '$name${_format.extension}';
    }
    Navigator.of(context).pop((name: name, format: _format));
  }

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final colors = context.colors;
    return AppDialog(
      title: t.sftp.compressTitle,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: AppTheme.space8),
          TextField(
            controller: _name,
            autofocus: true,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: t.sftp.compressName,
              suffixText: _format.extension,
            ),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: AppTheme.space16),
          SegmentedSwitch<ArchiveFormat>(
            selected: _format,
            onChanged: (format) => setState(() => _format = format),
            segments: [
              for (final format in ArchiveFormat.values)
                SwitchSegment(value: format, label: format.extension),
            ],
          ),
          const SizedBox(height: AppTheme.space10),
          Text(
            switch (_format) {
              ArchiveFormat.tarGz => t.sftp.compressHintTar,
              ArchiveFormat.zip => t.sftp.compressHintZip,
            },
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: AppTheme.font13,
            ),
          ),
        ],
      ),
      confirm: AppDialogButton(label: t.sftp.compressTitle, onPressed: _submit),
      cancel: AppDialogButton(
        label: t.common.cancel,
        onPressed: () => Navigator.of(context).pop(),
      ),
    );
  }
}
