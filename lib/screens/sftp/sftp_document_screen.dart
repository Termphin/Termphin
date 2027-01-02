import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

import '../../i18n/strings.g.dart';
import '../../services/analytics/analytics_service.dart';
import '../../services/sftp/cancel_token.dart';
import '../../services/sftp/preview_file.dart';
import '../../services/sftp/sftp_service.dart';
import '../../theme/theme.dart';
import '../../utils/file_type.dart';
import '../../utils/format_size.dart';
import '../../utils/platform_info.dart';
import '../../utils/sftp_error_handler.dart';
import '../../utils/sftp_path.dart';
import '../../widgets/sftp/pdf_pages.dart';
import '../../widgets/ui/app_sheet.dart';
import '../../widgets/ui/empty_state.dart';

/// From here on it is asked before a file is brought over just to be looked
/// at: on a phone it may be paid for by the megabyte.
const kPreviewAskFrom = 50 * 1024 * 1024;

enum _Step { asking, loading, shown, openedOutside, failed }

/// A PDF, a film or a recording from the server.
///
/// A phone shows it here. On a desktop it opens in the app the system keeps
/// for it, which does that better than a web view could.
class SftpDocumentScreen extends StatefulWidget {
  const SftpDocumentScreen({
    super.key,
    required this.sftp,
    required this.path,
    required this.name,
    required this.kind,
    this.size,
    this.onDownload,
  });

  final SftpService sftp;
  final String path;
  final String name;
  final PreviewKind kind;
  final int? size;

  /// Saves the file instead, for when it cannot be shown.
  final VoidCallback? onDownload;

  @override
  State<SftpDocumentScreen> createState() => _SftpDocumentScreenState();
}

class _SftpDocumentScreenState extends State<SftpDocumentScreen> {
  final _cancel = CancelToken();
  late _Step _step = (widget.size ?? 0) >= kPreviewAskFrom
      ? _Step.asking
      : _Step.loading;
  int _received = 0;
  String _error = '';
  File? _file;
  PdfFile? _pdf;
  WebViewController? _web;

  @override
  void initState() {
    super.initState();
    unawaited(AnalyticsService.instance.screen(AnalyticsScreen.sftpDocument));
    if (_step == _Step.loading) unawaited(_load());
  }

  @override
  void dispose() {
    _cancel.cancel();
    unawaited(_pdf?.close());
    final file = _file;
    if (file != null && !isDesktopPlatform) unawaited(dropPreview(file));
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _step = _Step.loading;
      _received = 0;
    });
    try {
      final file =
          _file ??
          await fetchPreview(
            widget.sftp,
            widget.path,
            name: widget.name,
            cancel: _cancel,
            onProgress: (received, _) {
              if (mounted) setState(() => _received = received);
            },
          );
      _file = file;
      if (!mounted) return unawaited(dropPreview(file));
      await _show(file);
    } on TransferCancelled {
      return;
    } catch (error) {
      if (!mounted) return;
      final t = Translations.of(context);
      _fail(switch (error) {
        PlatformException(code: 'LOCKED') => t.document.locked,
        PlatformException(code: 'DAMAGED') => t.document.damaged,
        _ => resolveSftpError(error, t),
      });
    }
  }

  void _fail(String message) => setState(() {
    _step = _Step.failed;
    _error = message;
  });

  Future<void> _show(File file) async {
    if (isDesktopPlatform) {
      final opened = await launchUrl(Uri.file(file.path));
      if (!mounted) return;
      opened
          ? setState(() => _step = _Step.openedOutside)
          : _fail(Translations.of(context).document.noApp);
      return;
    }
    if (widget.kind == PreviewKind.pdf) {
      if (platformHas(PlatformFeature.nativePdfPages)) {
        final pdf = await PdfFile.open(file.path);
        if (!mounted) return pdf.close();
        _pdf = pdf;
      } else {
        final web = WebViewController();
        await web.loadFile(file.path);
        _web = web;
      }
    } else {
      _web = await _player(file);
    }
    if (mounted) setState(() => _step = _Step.shown);
  }

  /// The system's own player, in a page of one element.
  Future<WebViewController> _player(File file) async {
    final tag = widget.kind == PreviewKind.video ? 'video' : 'audio';
    final page = File('${file.parent.path}${Platform.pathSeparator}play.html');
    await page.writeAsString('''
<!doctype html>
<meta name="viewport" content="width=device-width, initial-scale=1">
<style>
html, body { height: 100%; margin: 0; background: #000; }
body { display: flex; align-items: center; justify-content: center; }
video { width: 100%; height: 100%; }
audio { width: 90%; }
</style>
<$tag src="${Uri.encodeComponent(file.uri.pathSegments.last)}" controls autoplay playsinline
  controlslist="nofullscreen nodownload"></$tag>
<script>
document.querySelector('$tag').addEventListener('error', function () {
  Player.postMessage('failed');
});
</script>
''');
    final web = WebViewController.fromPlatformCreationParams(
      isIOSPlatform
          ? WebKitWebViewControllerCreationParams(
              allowsInlineMediaPlayback: true,
              mediaTypesRequiringUserAction: const {},
            )
          : const PlatformWebViewControllerCreationParams(),
    );
    await web.setJavaScriptMode(JavaScriptMode.unrestricted);
    await web.addJavaScriptChannel(
      'Player',
      onMessageReceived: (_) {
        if (mounted) _fail(Translations.of(context).document.cannotPlay);
      },
    );
    if (web.platform case final AndroidWebViewController android) {
      await android.setMediaPlaybackRequiresUserGesture(false);
    }
    await web.loadFile(page.path);
    return web;
  }

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final colors = context.colors;
    return Scaffold(
      backgroundColor: colors.backgroundPrimary,
      appBar: AppBar(
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(AppTheme.hairline),
          child: Container(
            height: AppTheme.hairline,
            color: colors.surfaceBorder,
          ),
        ),
        title: AppWindowTitle(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.name,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: AppTheme.font16),
              ),
              Text(
                sftpPathToDisplay(widget.path),
                overflow: TextOverflow.ellipsis,
                style: colors.monoSmall.copyWith(color: colors.textTertiary),
              ),
            ],
          ),
        ),
        actions: [
          if (widget.onDownload case final download?)
            IconButton(
              tooltip: t.sftp.download,
              icon: const Icon(PhosphorIconsRegular.downloadSimple),
              onPressed: () {
                Navigator.of(context).pop();
                download();
              },
            ),
        ],
      ),
      body: SafeArea(top: false, child: _buildBody(t)),
    );
  }

  IconData get _icon => switch (widget.kind) {
    PreviewKind.video => PhosphorIconsRegular.filmStrip,
    PreviewKind.audio => PhosphorIconsRegular.musicNote,
    _ => PhosphorIconsRegular.filePdf,
  };

  Widget _buildBody(Translations t) => switch (_step) {
    _Step.asking => Center(
      child: EmptyStatePanel(
        icon: _icon,
        title: t.document.large(size: formatFileSize(widget.size)),
        subtitle: t.document.largeHint,
        action: FilledButton(
          onPressed: () => unawaited(_load()),
          child: Text(t.document.load),
        ),
      ),
    ),
    _Step.loading => _buildLoading(t),
    _Step.openedOutside => Center(
      child: EmptyStatePanel(
        icon: PhosphorIconsRegular.arrowSquareOut,
        title: t.document.openedOutside,
        action: OutlinedButton(
          onPressed: () => unawaited(_load()),
          child: Text(t.document.openAgain),
        ),
      ),
    ),
    _Step.failed => Center(
      child: EmptyStatePanel(
        icon: PhosphorIconsRegular.warningCircle,
        title: _error,
        tone: EmptyStateTone.error,
        action: _file == null
            ? OutlinedButton(
                onPressed: () => unawaited(_load()),
                child: Text(t.common.retry),
              )
            : null,
      ),
    ),
    _Step.shown => switch ((_pdf, _web)) {
      (final PdfFile pdf, _) => PdfPages(file: pdf),
      (_, final WebViewController web) => WebViewWidget(controller: web),
      _ => const SizedBox.shrink(),
    },
  };

  Widget _buildLoading(Translations t) {
    final total = widget.size ?? 0;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.space32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LinearProgressIndicator(
                value: total == 0 ? null : (_received / total).clamp(0.0, 1.0),
              ),
              const SizedBox(height: AppTheme.space12),
              Text(
                total == 0
                    ? t.document.loading
                    : '${formatFileSize(_received)} / ${formatFileSize(total)}',
                style: TextStyle(
                  color: context.colors.textSecondary,
                  fontSize: AppTheme.font13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
