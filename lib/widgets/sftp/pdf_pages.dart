import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../i18n/strings.g.dart';
import '../../theme/theme.dart';
import '../terminal/pinch_font_zoom.dart';

const _channel = MethodChannel('dev.termphin.termphin/pdf');

/// A PDF the system has open: how wide each page is to its height.
class PdfFile {
  const PdfFile._(this._id, this.ratios);

  final int _id;
  final List<double> ratios;

  /// Fails with a [PlatformException]: `LOCKED` for one that wants a password,
  /// `DAMAGED` for one that cannot be read.
  static Future<PdfFile> open(String path) async {
    final opened = (await _channel.invokeMapMethod<String, Object?>('open', {
      'path': path,
    }))!;
    return PdfFile._(
      opened['id']! as int,
      (opened['ratios']! as List).cast<double>(),
    );
  }

  Future<Uint8List?> render(int page, int width) => _channel.invokeMethod(
    'render',
    {'id': _id, 'page': page, 'width': width},
  );

  Future<void> close() => _channel.invokeMethod('close', {'id': _id});
}

/// The pages of [file] under each other. Two fingers make them wider than the
/// screen, and then they move sideways too.
class PdfPages extends StatefulWidget {
  const PdfPages({super.key, required this.file});

  final PdfFile file;

  @override
  State<PdfPages> createState() => _PdfPagesState();
}

class _PdfPagesState extends State<PdfPages> {
  static const _gap = AppTheme.space10;

  /// In percent: the pinch reports whole and half numbers.
  double _zoom = 100;
  final _down = ScrollController();
  final _sideways = ScrollController();
  final _page = ValueNotifier(0);
  double _width = 0;

  @override
  void initState() {
    super.initState();
    _down.addListener(_countPage);
  }

  @override
  void dispose() {
    _down.dispose();
    _sideways.dispose();
    _page.dispose();
    super.dispose();
  }

  double _heightOf(int page) => _width / widget.file.ratios[page];

  /// The page in the middle of the screen.
  void _countPage() {
    final middle = _down.offset + _down.position.viewportDimension / 2;
    var bottom = 0.0;
    for (var i = 0; i < widget.file.ratios.length; i++) {
      bottom += _heightOf(i) + _gap;
      if (bottom >= middle) {
        _page.value = i;
        return;
      }
    }
    _page.value = widget.file.ratios.length - 1;
  }

  /// What is in the middle of the screen stays there.
  void _setZoom(double zoom) {
    final by = zoom / _zoom;
    setState(() => _zoom = zoom);
    for (final scroll in [_down, _sideways]) {
      if (!scroll.hasClients) continue;
      final half = scroll.position.viewportDimension / 2;
      final target = (scroll.offset + half) * by - half;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !scroll.hasClients) return;
        scroll.jumpTo(target.clamp(0, scroll.position.maxScrollExtent));
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final colors = context.colors;
    final pages = widget.file.ratios.length;
    return LayoutBuilder(
      builder: (context, constraints) {
        _width = constraints.maxWidth * _zoom / 100;
        return Stack(
          children: [
            PinchFontZoom(
              fontSize: _zoom,
              min: 100,
              max: 400,
              onChanged: _setZoom,
              child: GestureDetector(
                onDoubleTap: () => _setZoom(_zoom > 100 ? 100 : 200),
                child: SingleChildScrollView(
                  controller: _sideways,
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: _width,
                    child: ListView.builder(
                      controller: _down,
                      itemCount: pages,
                      itemBuilder: (context, page) => Padding(
                        padding: const EdgeInsets.only(bottom: _gap),
                        child: SizedBox(
                          height: _heightOf(page),
                          child: _PdfPage(
                            file: widget.file,
                            page: page,
                            width: _width,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (pages > 1)
              Positioned(
                left: 0,
                right: 0,
                bottom: AppTheme.space16,
                child: IgnorePointer(
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTheme.space12,
                        vertical: AppTheme.space6,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surfaceCard,
                        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                        border: Border.all(color: colors.surfaceBorder),
                      ),
                      child: ValueListenableBuilder(
                        valueListenable: _page,
                        builder: (context, page, _) => Text(
                          t.document.page(page: page + 1, pages: pages),
                          style: TextStyle(
                            color: colors.textSecondary,
                            fontSize: AppTheme.font12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// One page, drawn again in more detail a moment after it was made wider. The
/// picture it had stays until then.
class _PdfPage extends StatefulWidget {
  const _PdfPage({required this.file, required this.page, required this.width});

  final PdfFile file;
  final int page;
  final double width;

  @override
  State<_PdfPage> createState() => _PdfPageState();
}

class _PdfPageState extends State<_PdfPage> {
  Uint8List? _picture;
  Timer? _settling;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_picture == null) unawaited(_draw());
  }

  @override
  void didUpdateWidget(_PdfPage old) {
    super.didUpdateWidget(old);
    if (old.width == widget.width) return;
    _settling?.cancel();
    _settling = Timer(
      const Duration(milliseconds: 250),
      () => unawaited(_draw()),
    );
  }

  @override
  void dispose() {
    _settling?.cancel();
    super.dispose();
  }

  Future<void> _draw() async {
    final width = widget.width;
    final pixels = (width * MediaQuery.devicePixelRatioOf(context)).round();
    try {
      final picture = await widget.file.render(widget.page, pixels);
      if (!mounted || picture == null || width != widget.width) return;
      setState(() => _picture = picture);
    } on PlatformException {
      return;
    }
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppTheme.paper,
    child: switch (_picture) {
      final picture? => Image.memory(
        picture,
        fit: BoxFit.fill,
        gaplessPlayback: true,
      ),
      null => const SizedBox.expand(),
    },
  );
}
