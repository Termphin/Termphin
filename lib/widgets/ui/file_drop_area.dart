import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/theme.dart';

/// Takes files dragged in from the computer's file manager, and marks itself
/// with [label] while they are over it.
///
/// The plugin tells every mounted target about every drop and each only
/// compares the position with its own bounds, so a session kept offstage, or
/// one under a dialog or the lock screen, would take files meant for what the
/// user sees. This asks Flutter what is under the pointer instead: only the
/// area actually on top there answers.
class FileDropArea extends StatefulWidget {
  const FileDropArea({
    super.key,
    required this.label,
    required this.onDrop,
    required this.child,
    this.enabled = true,
    this.accent,
    this.highlightKey,
  });

  final String label;
  final ValueChanged<List<DropItem>> onDrop;
  final Widget child;
  final bool enabled;
  final Color? accent;

  /// Put on the mark shown while files hover.
  final Key? highlightKey;

  @override
  State<FileDropArea> createState() => _FileDropAreaState();
}

class _FileDropAreaState extends State<FileDropArea> {
  final _area = GlobalKey();
  bool _hovering = false;

  bool _isOnTopAt(Offset position) {
    final box = _area.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached) return false;
    final result = HitTestResult();
    RendererBinding.instance.hitTestInView(
      result,
      position,
      View.of(context).viewId,
    );
    return result.path.any((entry) => identical(entry.target, box));
  }

  void _hoverAt(Offset position) => _setHovering(_isOnTopAt(position));

  void _setHovering(bool hovering) {
    if (hovering == _hovering || !mounted) return;
    setState(() => _hovering = hovering);
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.accent ?? context.colors.primary;
    return DropTarget(
      enable: widget.enabled,
      onDragEntered: (details) => _hoverAt(details.globalPosition),
      onDragUpdated: (details) => _hoverAt(details.globalPosition),
      onDragExited: (_) => _setHovering(false),
      onDragDone: (details) {
        _setHovering(false);
        if (_isOnTopAt(details.globalPosition)) widget.onDrop(details.files);
      },
      child: MetaData(
        key: _area,
        behavior: HitTestBehavior.translucent,
        child: Stack(
          children: [
            widget.child,
            if (_hovering)
              Positioned.fill(
                child: IgnorePointer(
                  child: Container(
                    key: widget.highlightKey,
                    margin: const EdgeInsets.all(AppTheme.space8),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.08),
                      border: Border.all(color: accent, width: 1.5),
                      borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      widget.label,
                      style: TextStyle(
                        color: accent,
                        fontSize: AppTheme.font14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
