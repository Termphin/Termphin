import 'package:flutter/gestures.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:material_ui/material_ui.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../services/settings/editor_settings.dart';
import '../../theme/theme.dart';
import '../ui/clipboard_and_links.dart';

/// A Markdown file as it is meant to be read.
///
/// Nothing in it is fetched: an image stands as its description, since the
/// address of one in somebody else's file is a way to learn who reads it.
class MarkdownView extends StatefulWidget {
  const MarkdownView({super.key, required this.text, this.controller});

  final String text;
  final ScrollController? controller;

  @override
  State<MarkdownView> createState() => _MarkdownViewState();
}

class _MarkdownViewState extends State<MarkdownView> {
  List<md.Node> _nodes = const [];
  final _taps = <TapGestureRecognizer>[];

  @override
  void initState() {
    super.initState();
    _parse();
  }

  @override
  void didUpdateWidget(MarkdownView old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) _parse();
  }

  @override
  void dispose() {
    _dropTaps();
    super.dispose();
  }

  void _dropTaps() {
    for (final tap in _taps) {
      tap.dispose();
    }
    _taps.clear();
  }

  void _parse() {
    _nodes = md.Document(
      extensionSet: md.ExtensionSet.gitHubFlavored,
      encodeHtml: false,
    ).parse(_body(widget.text));
  }

  /// The text without the block of settings some tools keep at the top, which
  /// would read as a heading.
  static String _body(String text) {
    final front = RegExp(r'^---\r?\n[\s\S]*?\r?\n---\r?\n').firstMatch(text);
    return front == null ? text : text.substring(front.end);
  }

  @override
  Widget build(BuildContext context) {
    _dropTaps();
    return SelectionArea(
      child: ListView(
        controller: widget.controller,
        padding: const EdgeInsets.fromLTRB(
          AppTheme.space16,
          AppTheme.space16,
          AppTheme.space16,
          AppTheme.space32,
        ),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: _blocks(_nodes),
            ),
          ),
        ],
      ),
    );
  }

  TextStyle get _plain => TextStyle(
    color: context.colors.textPrimary,
    fontSize: AppTheme.font15,
    height: 1.55,
  );

  TextStyle get _mono => TextStyle(
    fontFamily: editorSettings.fontFamily.value,
    fontFamilyFallback: const ['monospace'],
    fontSize: AppTheme.font13,
    height: 1.5,
  );

  static const _blockTags = {
    'h1',
    'h2',
    'h3',
    'h4',
    'h5',
    'h6',
    'p',
    'ul',
    'ol',
    'li',
    'pre',
    'blockquote',
    'table',
    'hr',
    'section',
    'div',
  };

  static bool _isBlock(md.Node node) =>
      node is md.Element && _blockTags.contains(node.tag);

  /// [nodes] under each other. Words standing loose between blocks, as in a
  /// tight list, are gathered into a paragraph.
  Widget _blocks(List<md.Node> nodes, {double gap = AppTheme.space12}) {
    final children = <Widget>[];
    var loose = <md.Node>[];
    void endLoose() {
      if (loose.any((node) => node.textContent.trim().isNotEmpty)) {
        children.add(_words(loose, _plain));
      }
      loose = [];
    }

    for (final node in nodes) {
      if (_isBlock(node)) {
        endLoose();
        children.add(_block(node as md.Element));
      } else {
        loose.add(node);
      }
    }
    endLoose();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, child) in children.indexed) ...[
          if (i > 0) SizedBox(height: gap),
          child,
        ],
      ],
    );
  }

  Widget _block(md.Element element) {
    final children = element.children ?? const <md.Node>[];
    return switch (element.tag) {
      'h1' => _heading(children, AppTheme.font26, ruled: true),
      'h2' => _heading(children, AppTheme.font20, ruled: true),
      'h3' => _heading(children, AppTheme.font16),
      'h4' || 'h5' || 'h6' => _heading(children, AppTheme.font15),
      'ul' => _list(children, null),
      'ol' => _list(children, int.tryParse(element.attributes['start'] ?? '1')),
      'pre' => _code(element.textContent),
      'blockquote' => _quote(children),
      'table' => _table(element),
      'hr' => Container(
        height: AppTheme.hairline,
        color: context.colors.surfaceBorder,
      ),
      'p' => _words(children, _plain),
      _ => _blocks(children),
    };
  }

  Widget _heading(List<md.Node> children, double size, {bool ruled = false}) {
    final words = _words(
      children,
      _plain.copyWith(fontSize: size, height: 1.3, fontWeight: FontWeight.w700),
    );
    return Semantics(
      header: true,
      child: Container(
        margin: const EdgeInsets.only(top: AppTheme.space8),
        padding: ruled ? const EdgeInsets.only(bottom: AppTheme.space6) : null,
        decoration: ruled
            ? BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: context.colors.surfaceBorder),
                ),
              )
            : null,
        child: words,
      ),
    );
  }

  Widget _list(List<md.Node> items, int? start) {
    final colors = context.colors;
    final rows = <Widget>[];
    var number = start;
    for (final item in items.whereType<md.Element>()) {
      final children = [...?item.children];
      final box = _takeCheckbox(children);
      final Widget mark;
      if (box != null) {
        mark = Padding(
          padding: const EdgeInsets.only(top: AppTheme.space4),
          child: Icon(
            box
                ? PhosphorIconsRegular.checkSquare
                : PhosphorIconsRegular.square,
            size: AppTheme.icon16,
            color: box ? colors.primary : colors.textTertiary,
          ),
        );
      } else {
        mark = Text(
          number == null ? '•' : '$number.',
          style: _plain.copyWith(color: colors.textTertiary),
        );
      }
      if (number != null) number++;
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              constraints: const BoxConstraints(minWidth: AppTheme.space24),
              padding: const EdgeInsets.only(right: AppTheme.space8),
              child: mark,
            ),
            Expanded(child: _blocks(children, gap: AppTheme.space6)),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, row) in rows.indexed) ...[
          if (i > 0) const SizedBox(height: AppTheme.space4),
          row,
        ],
      ],
    );
  }

  /// Takes a task's box out of a list item: whether it is ticked, or null
  /// when there is none. It may sit inside the item's first paragraph.
  static bool? _takeCheckbox(List<md.Node> children) {
    if (children.firstOrNull case final md.Element first) {
      if (first.tag == 'input') {
        children.removeAt(0);
        return first.attributes['checked'] == 'true';
      }
      if (first.tag == 'p' && first.children != null) {
        final inside = [...first.children!];
        final ticked = _takeCheckbox(inside);
        if (ticked != null) children[0] = md.Element('p', inside);
        return ticked;
      }
    }
    return null;
  }

  Widget _code(String code) => Container(
    decoration: BoxDecoration(
      color: context.colors.surfaceCard,
      borderRadius: BorderRadius.circular(AppTheme.radiusSm),
      border: Border.all(color: context.colors.surfaceBorder),
    ),
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.all(AppTheme.space12),
      child: Text(
        code.trimRight(),
        style: _mono.copyWith(color: context.colors.textPrimary),
      ),
    ),
  );

  Widget _quote(List<md.Node> children) => Container(
    padding: const EdgeInsets.only(left: AppTheme.space12),
    decoration: BoxDecoration(
      border: Border(
        left: BorderSide(color: context.colors.surfaceBorder, width: 3),
      ),
    ),
    child: _blocks(children),
  );

  Widget _table(md.Element table) {
    final colors = context.colors;
    final rows = <({bool head, List<md.Element> cells})>[
      for (final part in table.children!.whereType<md.Element>())
        for (final row in part.children!.whereType<md.Element>())
          (
            head: part.tag == 'thead',
            cells: [...row.children!.whereType<md.Element>()],
          ),
    ];
    final width = rows.fold(
      0,
      (most, row) => row.cells.length > most ? row.cells.length : most,
    );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Table(
        defaultColumnWidth: const _CellWidth(),
        border: TableBorder.all(color: colors.surfaceBorder),
        children: [
          for (final row in rows)
            TableRow(
              decoration: row.head
                  ? BoxDecoration(color: colors.surfaceCard)
                  : null,
              children: [
                for (var i = 0; i < width; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppTheme.space10,
                      vertical: AppTheme.space6,
                    ),
                    child: i < row.cells.length
                        ? _words(
                            row.cells[i].children ?? const [],
                            row.head
                                ? _plain.copyWith(fontWeight: FontWeight.w600)
                                : _plain,
                            align: switch (row.cells[i].attributes['align']) {
                              'right' => TextAlign.right,
                              'center' => TextAlign.center,
                              _ => TextAlign.left,
                            },
                          )
                        : const SizedBox.shrink(),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _words(
    List<md.Node> nodes,
    TextStyle style, {
    TextAlign align = TextAlign.start,
  }) => Text.rich(
    TextSpan(style: style, children: _spans(nodes, null)),
    textAlign: align,
  );

  List<InlineSpan> _spans(List<md.Node> nodes, TapGestureRecognizer? tap) => [
    for (final node in nodes) ?_span(node, tap),
  ];

  InlineSpan? _span(md.Node node, TapGestureRecognizer? tap) {
    if (node is! md.Element) {
      final text = node.textContent.replaceAll(RegExp(r'\s*\n'), ' ');
      return TextSpan(text: text, recognizer: tap);
    }
    final colors = context.colors;
    final children = node.children ?? const <md.Node>[];
    TextSpan styled(TextStyle? style) =>
        TextSpan(style: style, children: _spans(children, tap));
    return switch (node.tag) {
      'strong' => styled(const TextStyle(fontWeight: FontWeight.w700)),
      'em' => styled(const TextStyle(fontStyle: FontStyle.italic)),
      'del' => styled(const TextStyle(decoration: TextDecoration.lineThrough)),
      'code' => TextSpan(
        text: node.textContent,
        recognizer: tap,
        style: _mono.copyWith(backgroundColor: colors.surfaceCard),
      ),
      'br' => const TextSpan(text: '\n'),
      'a' => _link(node, children),
      'img' => TextSpan(
        text: '[${_imageName(node)}]',
        recognizer: tap,
        style: TextStyle(color: colors.textTertiary),
      ),
      _ => styled(null),
    };
  }

  static String _imageName(md.Element image) {
    final alt = image.attributes['alt'] ?? '';
    return alt.isNotEmpty
        ? alt
        : (image.attributes['src'] ?? '').split('/').last;
  }

  /// Only an address of the web opens; one to another file of the server, or
  /// to a heading, is drawn as the words it is.
  InlineSpan _link(md.Element node, List<md.Node> children) {
    final url = Uri.tryParse(node.attributes['href'] ?? '');
    if (url == null ||
        !const {'http', 'https', 'mailto'}.contains(url.scheme)) {
      return TextSpan(children: _spans(children, null));
    }
    final tap = TapGestureRecognizer()
      ..onTap = () => openExternalUrl(context, url);
    _taps.add(tap);
    return TextSpan(
      style: TextStyle(color: context.colors.primary),
      children: _spans(children, tap),
    );
  }
}

/// As wide as the words in a cell, up to where they start to wrap.
class _CellWidth extends IntrinsicColumnWidth {
  const _CellWidth();

  @override
  double maxIntrinsicWidth(Iterable<RenderBox> cells, double containerWidth) =>
      super.maxIntrinsicWidth(cells, containerWidth).clamp(0, 320);

  @override
  double minIntrinsicWidth(Iterable<RenderBox> cells, double containerWidth) =>
      super.minIntrinsicWidth(cells, containerWidth).clamp(0, 320);
}
