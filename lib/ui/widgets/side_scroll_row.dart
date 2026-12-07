import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../l10n/tr.dart';
import '../../theme/tv_theme.dart';

/// A row that scrolls sideways, with ‹ and › arrows for the pointer
/// (pointer-focus, on-demand-navigation D5). [child] is the horizontal
/// scrollable driven by [controller].
///
/// The arrows show only while a mouse or air mouse is over the row, and only
/// on a side with more to show. A click scrolls about one screenful of the
/// row, without moving focus. They never take focus, so the D-pad never lands
/// on them, and touch (which sends no hover) never shows them. They follow the
/// row's direction: in a right-to-left language the start arrow is on the
/// right.
class SideScrollRow extends StatefulWidget {
  const SideScrollRow({super.key, required this.controller, required this.child, this.fade});

  final ScrollController controller;
  final Widget child;

  /// The colour the arrows fade from, the row's background: the page's
  /// backdrop when not given.
  final Color? fade;

  /// The arrows' width.
  static const arrowWidth = 64.0;

  /// How much of the row's width one click moves.
  static const page = 0.85;

  @override
  State<SideScrollRow> createState() => _SideScrollRowState();
}

class _SideScrollRowState extends State<SideScrollRow> {
  bool _hovering = false;
  bool _before = false, _after = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_update);
  }

  @override
  void didUpdateWidget(SideScrollRow old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_update);
      widget.controller.addListener(_update);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_update);
    super.dispose();
  }

  /// Which sides have more to show, from the scroll position.
  void _update() {
    if (!mounted) return;
    final c = widget.controller;
    final p = c.hasClients && c.positions.length == 1 && c.position.hasContentDimensions ? c.position : null;
    final before = p != null && p.extentBefore > 0.5;
    final after = p != null && p.extentAfter > 0.5;
    if (before == _before && after == _after) return;
    setState(() {
      _before = before;
      _after = after;
    });
  }

  void _pointer(PointerEvent e, bool over) {
    if (e.kind != PointerDeviceKind.mouse) return;
    if (over != _hovering) setState(() => _hovering = over);
    _update();
  }

  void _scroll(int direction) {
    final c = widget.controller;
    if (!c.hasClients) return;
    final p = c.position;
    final to = (p.pixels + direction * p.viewportDimension * SideScrollRow.page).clamp(p.minScrollExtent, p.maxScrollExtent);
    c.animateTo(to, duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);
  }

  /// An arrow key while the focused item has been scrolled out of view (by
  /// an arrow or the wheel): the row scrolls back to it first, and the next
  /// press moves on from there, as the D-pad always does.
  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent || !_isArrow(event.logicalKey)) return KeyEventResult.ignored;
    final focused = FocusManager.instance.primaryFocus?.context;
    final c = widget.controller;
    if (focused == null || !c.hasClients || c.positions.length != 1) return KeyEventResult.ignored;
    final object = focused.findRenderObject();
    if (object == null || !object.attached) return KeyEventResult.ignored;
    final viewport = RenderAbstractViewport.maybeOf(object);
    if (viewport == null) return KeyEventResult.ignored;
    final pixels = c.position.pixels;
    final from = viewport.getOffsetToReveal(object, 1).offset, to = viewport.getOffsetToReveal(object, 0).offset;
    if (pixels >= from - 0.5 && pixels <= to + 0.5) return KeyEventResult.ignored;
    Scrollable.ensureVisible(focused, alignment: 0.5, duration: const Duration(milliseconds: 150));
    return KeyEventResult.handled;
  }

  static bool _isArrow(LogicalKeyboardKey k) =>
      k == LogicalKeyboardKey.arrowLeft || k == LogicalKeyboardKey.arrowRight || k == LogicalKeyboardKey.arrowUp || k == LogicalKeyboardKey.arrowDown;

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _key,
      child: _pointerArea(context),
    );
  }

  Widget _pointerArea(BuildContext context) {
    return MouseRegion(
      onEnter: (e) => _pointer(e, true),
      onHover: (e) => _pointer(e, true),
      onExit: (e) => _pointer(e, false),
      child: NotificationListener<ScrollMetricsNotification>(
        onNotification: (_) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _update());
          return false;
        },
        child: Stack(children: [
          widget.child,
          if (_hovering && _before) _arrow(context, start: true),
          if (_hovering && _after) _arrow(context, start: false),
        ]),
      ),
    );
  }

  Widget _arrow(BuildContext context, {required bool start}) {
    final g = context.guide;
    final fade = widget.fade ?? g.backgroundTop;
    return PositionedDirectional(
      key: ValueKey(start ? 'side-scroll-back' : 'side-scroll-forward'),
      start: start ? 0 : null,
      end: start ? null : 0,
      top: 0,
      bottom: 0,
      width: SideScrollRow.arrowWidth,
      child: ExcludeFocus(
        child: Semantics(
          button: true,
          label: start ? tr.scrollBack : tr.scrollForward,
          onTap: () => _scroll(start ? -1 : 1),
          excludeSemantics: true,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            // Opaque: the tile under an arrow isn't hover-focused.
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _scroll(start ? -1 : 1),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: start ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
                    end: start ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
                    colors: [fade, fade.withValues(alpha: 0.85), fade.withValues(alpha: 0)],
                    stops: const [0, 0.55, 1],
                  ),
                ),
                child: Center(
                  child: Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: g.panel.withValues(alpha: 0.9),
                      shape: BoxShape.circle,
                      border: Border.all(color: g.cellBorder, width: 2),
                    ),
                    // The chevrons follow the text direction.
                    child: Icon(start ? Icons.chevron_left : Icons.chevron_right, size: 40, color: g.text),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
