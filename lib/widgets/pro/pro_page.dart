import 'package:material_ui/material_ui.dart';

import '../../theme/theme.dart';
import '../ui/large_title_scaffold.dart';

/// The frame the paywall and the Pro screen share: a plain page with its title
/// on the left of the bar, level with the buttons there and always the same
/// size, and what scrolls easing out under it.
class ProPage extends StatelessWidget {
  const ProPage({
    super.key,
    required this.title,
    required this.children,
    required this.inset,
    required this.maxWidth,
    this.badge,
    this.titleKey,
    this.leading = true,
    this.actions,
    this.footer,
  });

  final String title;
  final Key? titleKey;

  /// Beside the title.
  final Widget? badge;

  /// Whether the bar has the way back on its left.
  final bool leading;
  final List<Widget>? actions;
  final List<Widget> Function(BuildContext context) children;

  /// The gap beside [children].
  final double inset;
  final double maxWidth;

  /// Pinned under the scrolling part.
  final WidgetBuilder? footer;

  static const _barHeight = 64.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final bar = MediaQuery.paddingOf(context).top + _barHeight;
    return Scaffold(
      backgroundColor: colors.backgroundPrimary,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        toolbarHeight: _barHeight,
        backgroundColor: colors.backgroundPrimary.invisible,
        shape: const Border(),
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: leading,
        centerTitle: false,
        titleSpacing: leading ? 0 : AppTheme.space24,
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                key: titleKey,
                maxLines: 1,
                style: Theme.of(context).textTheme.displayLarge?.copyWith(
                  fontFamily: AppTheme.displayFamily,
                  fontSize: AppTheme.font26,
                  height: 1.2,
                  letterSpacing: -0.3,
                  color: colors.textPrimary,
                ),
              ),
              if (badge case final badge?) ...[
                const SizedBox(width: AppTheme.space10),
                badge,
              ],
            ],
          ),
        ),
        actions: actions,
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: _BelowBar(
                bar: bar,
                child: ContentGutter(
                  maxWidth: maxWidth,
                  onlyWide: false,
                  builder: (context, gutter) => ListView(
                    padding: EdgeInsets.only(
                      top: bar + AppTheme.space12,
                      bottom: AppTheme.space32,
                    ),
                    children: [
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: inset,
                        ).add(gutter),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: children(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (footer case final footer?) Builder(builder: footer),
          ],
        ),
      ),
    );
  }
}

/// Lets [child] show only under the bar, easing out as it nears it, so
/// nothing scrolls behind the title there.
class _BelowBar extends StatelessWidget {
  const _BelowBar({required this.bar, required this.child});

  final double bar;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mask = context.colors.backgroundPrimary;
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [mask.invisible, mask],
        stops: [
          (bar - AppTheme.space4) / bounds.height,
          (bar + AppTheme.space12) / bounds.height,
        ],
      ).createShader(bounds),
      child: child,
    );
  }
}
