import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

import '../../i18n/strings.g.dart';
import '../../models/ssh_profile.dart';
import '../../models/tunnel.dart';
import '../../providers/anonymize_provider.dart';
import '../../providers/tunnels_provider.dart';
import '../../services/analytics/analytics_service.dart';
import '../../services/app/identity_anonymizer.dart';
import '../../services/ssh/ssh_prompts.dart';
import '../../services/ssh/tunnel_manager.dart';
import '../../theme/theme.dart';
import '../../utils/platform_info.dart';
import '../../widgets/ssh/keyboard_interactive_dialog.dart';
import '../../widgets/tunnels/tunnel_card.dart';
import '../../widgets/ui/app_dialog.dart';
import '../../widgets/ui/clipboard_and_links.dart';
import '../../widgets/ui/confirm_dialog.dart';
import '../../widgets/ui/empty_state.dart';
import '../../widgets/ui/section_navigator.dart';

/// Whether the page of a tunnel is shown inside the app. On a desktop the
/// browser is one click away and nothing freezes the tunnel behind it.
bool get tunnelPagesOpenInApp =>
    !isDesktopPlatform && platformHas(PlatformFeature.embeddedWebView);

/// Opens the web page that comes out of [tunnel].
Future<void> openTunnelPage(
  BuildContext context,
  Tunnel tunnel,
  SshProfile machine,
) async {
  final url = tunnel.pageUrl;
  if (url == null) return;
  if (!tunnelPagesOpenInApp) return openExternalUrl(context, url);
  await pushAppPage<void>(
    context,
    title: Translations.of(context).tunnels.title,
    builder: (_) => TunnelPageScreen(tunnel: tunnel, machine: machine),
  );
}

/// What to do with an address the page wants to go to.
enum PageLink {
  /// Load it in the app.
  here,

  /// Hand it to the browser, or to the app it belongs to.
  outside,
}

/// Where a link to [url] on the page of a tunnel goes.
///
/// Anything encrypted stays, since a sign-in over another site has to come
/// back to this page. In the clear only what is on this device may load: the
/// tunnel is what encrypts it.
PageLink pageLinkFor(Uri url) => switch (url.scheme) {
  'https' || 'about' || 'blob' || 'data' => PageLink.here,
  'http' when _isLocalHost(url.host) => PageLink.here,
  _ => PageLink.outside,
};

bool _isLocalHost(String host) =>
    const {'localhost', '127.0.0.1'}.contains(host);

/// The web page behind a tunnel, inside the app.
///
/// A phone's browser would do as well if the system let the app run beside
/// it. iOS does not: it freezes Termphin a moment after another app is in
/// front, and the page loses the tunnel it loads through.
class TunnelPageScreen extends ConsumerStatefulWidget {
  const TunnelPageScreen({
    super.key,
    required this.tunnel,
    required this.machine,
  });

  final Tunnel tunnel;
  final SshProfile machine;

  @override
  ConsumerState<TunnelPageScreen> createState() => _TunnelPageScreenState();
}

class _TunnelPageScreenState extends ConsumerState<TunnelPageScreen> {
  /// The certificates accepted since the app started, each for the tunnel it
  /// was shown on. Nothing is stored: a service that changes its certificate
  /// is asked about again.
  static final _accepted = <(String, String)>{};

  late final WebViewController _controller;
  bool _loading = true;
  bool _failed = false;

  Uri get _url => widget.tunnel.pageUrl!;

  String get _address => 'localhost:${widget.tunnel.localPort}';

  @override
  void initState() {
    super.initState();
    unawaited(AnalyticsService.instance.screen(AnalyticsScreen.tunnelPage));
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setOnJavaScriptAlertDialog((request) => _alert(request.message))
      ..setOnJavaScriptConfirmDialog((request) => _confirm(request.message))
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) setState(() => _loading = true);
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _loading = false);
          },
          onWebResourceError: (error) {
            if (!mounted || error.isForMainFrame != true) return;
            if (_gaveWay(error)) return;
            setState(() {
              _loading = false;
              _failed = true;
            });
          },
          onNavigationRequest: (request) {
            final url = Uri.tryParse(request.url);
            if (url == null) return NavigationDecision.prevent;
            if (!request.isMainFrame || pageLinkFor(url) == PageLink.here) {
              return NavigationDecision.navigate;
            }
            unawaited(openExternalUrl(context, url));
            return NavigationDecision.prevent;
          },
          onSslAuthError: (error) => unawaited(_judgeCertificate(error)),
          onHttpAuthRequest: (request) => unawaited(_signIn(request)),
        ),
      )
      ..loadRequest(_url);
  }

  /// Whether a page only gave way to another, or to a download. WebKit calls
  /// that a failure too: a cancelled request, or a load cut short.
  static bool _gaveWay(WebResourceError error) =>
      const {-999, 102}.contains(error.errorCode);

  /// Asks about a certificate this device does not trust, but only for the
  /// tunnel itself. Any other site is expected to have a real one.
  Future<void> _judgeCertificate(SslAuthError error) async {
    final (host, port) = switch (error.platform) {
      AndroidSslAuthError(:final url) => switch (Uri.tryParse(url)) {
        final url? => (url.host, url.port),
        null => (null, null),
      },
      WebKitSslAuthError(:final host, :final port) => (host, port),
      _ => (null, null),
    };
    if (host == null || !_isLocalHost(host) || port != _url.port) {
      return error.cancel();
    }
    final data = error.certificate?.data;
    final known = data == null ? null : (widget.tunnel.id, base64Encode(data));
    if (_accepted.contains(known)) return error.proceed();
    if (!mounted) return error.cancel();
    final t = Translations.of(context);
    final open = await showConfirmDialog(
      context,
      title: t.tunnels.certificateTitle,
      message: t.tunnels.certificateBody(address: _address),
      confirmLabel: t.tunnels.certificateOpen,
    );
    if (open) {
      if (known != null) _accepted.add(known);
      return error.proceed();
    }
    await error.cancel();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _signIn(HttpAuthRequest request) async {
    if (!mounted) return request.onCancel();
    final t = Translations.of(context);
    final answers = await showKeyboardInteractivePrompt(
      KeyboardInteractiveRequest(
        name: t.tunnels.pageSignIn(address: request.host),
        instruction: '',
        questions: [
          KeyboardInteractiveQuestion(prompt: t.tunnels.pageUser, echo: true),
          KeyboardInteractiveQuestion(
            prompt: t.tunnels.pagePassword,
            echo: false,
          ),
        ],
      ),
    );
    if (answers == null) return request.onCancel();
    request.onProceed(
      WebViewCredential(user: answers.first, password: answers.last),
    );
  }

  Future<void> _alert(String message) async {
    if (!mounted) return;
    final t = Translations.of(context);
    await showDialog<void>(
      context: context,
      animationStyle: AppTheme.popUpAnimation,
      builder: (ctx) => AppDialog(
        title: _address,
        content: Text(message),
        cancel: AppDialogButton(
          label: t.common.close,
          onPressed: () => Navigator.pop(ctx),
        ),
      ),
    );
  }

  Future<bool> _confirm(String message) async {
    if (!mounted) return false;
    return showConfirmDialog(
      context,
      title: _address,
      message: message,
      confirmLabel: MaterialLocalizations.of(context).okButtonLabel,
    );
  }

  /// Loads again what is on screen, or the page's own address when nothing
  /// came of it.
  Future<void> _reload() async {
    final failed = _failed;
    setState(() {
      _failed = false;
      _loading = true;
    });
    if (failed) {
      await _controller.loadRequest(_url);
    } else {
      await _controller.reload();
    }
  }

  Future<void> _openInBrowser() async {
    final current = Uri.tryParse(await _controller.currentUrl() ?? '');
    if (!mounted) return;
    await openExternalUrl(
      context,
      current != null && current.hasAuthority ? current : _url,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final colors = context.colors;
    final anonymize = ref.watch(anonymizeProvider);
    final provider = tunnelReportProvider(widget.tunnel.id);
    final report = ref.watch(provider);
    ref.listen(provider, (previous, next) {
      final back =
          next.status == TunnelStatus.active &&
          previous?.status != TunnelStatus.active;
      if (back && _failed) unawaited(_reload());
    });
    final machine = anonymize
        ? IdentityAnonymizer.name(widget.machine.id)
        : widget.machine.name;
    final reconnecting =
        report.status == TunnelStatus.waiting ||
        report.status == TunnelStatus.starting;
    return Scaffold(
      backgroundColor: colors.backgroundPrimary,
      appBar: AppBar(
        leading: IconButton(
          tooltip: t.common.close,
          icon: const Icon(PhosphorIconsRegular.x),
          onPressed: () => Navigator.of(context).pop(),
        ),
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tunnelTitle(t, widget.tunnel, anonymize: anonymize),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(
              reconnecting
                  ? t.tunnels.reconnecting
                  : t.tunnels.pageAddress(address: _address, machine: machine),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: colors.uiSmall.copyWith(
                color: reconnecting ? colors.warning : colors.textTertiary,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: t.tunnels.reload,
            icon: const Icon(PhosphorIconsRegular.arrowClockwise),
            onPressed: () => unawaited(_reload()),
          ),
          if (!platformHas(PlatformFeature.backgroundSuspension))
            IconButton(
              tooltip: t.tunnels.openInBrowser,
              icon: const Icon(PhosphorIconsRegular.arrowSquareOut),
              onPressed: () => unawaited(_openInBrowser()),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: _failed
            ? _failure(t, report)
            : Stack(
                children: [
                  WebViewWidget(controller: _controller),
                  if (_loading) const LinearProgressIndicator(minHeight: 2),
                ],
              ),
      ),
    );
  }

  /// What stands in for a page that did not load: the tunnel's own reason
  /// where it has one, with the way to turn it back on.
  Widget _failure(Translations t, TunnelReport report) {
    final anonymize = ref.watch(anonymizeProvider);
    final problem = report.problem;
    return EmptyStatePanel(
      icon: PhosphorIconsRegular.cloudSlash,
      title: t.tunnels.pageFailed,
      subtitle: problem != null
          ? hideTunnelHost(problem, widget.tunnel, anonymize: anonymize)
          : report.isOn
          ? t.tunnels.pageFailedBody(address: _address)
          : t.tunnels.pageOffBody,
      tone: EmptyStateTone.error,
      action: FilledButton(
        onPressed: () {
          if (report.isOn) {
            unawaited(_reload());
          } else {
            unawaited(
              ref
                  .read(tunnelsProvider.notifier)
                  .turnOn(widget.tunnel, widget.machine),
            );
          }
        },
        child: Text(report.needsSignIn ? t.tunnels.signIn : t.tunnels.tryAgain),
      ),
    );
  }
}
