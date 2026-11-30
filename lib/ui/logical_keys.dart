import 'package:flutter/services.dart';

/// [key] as a left-to-right layout reads it (arabic-language D4): in a
/// right-to-left [direction] Left and Right swap, so a handler that takes
/// Right as "next" or "later" moves toward what is next on screen.
///
/// Arrow handlers fall into three groups, and each says which it is:
/// - spatial (the neighbour on screen): the arrows as they are; focus
///   traversal already goes by position
/// - logical (next, later, deeper): through this
/// - media (the transport bar and seek keys): the arrows as they are, because
///   transport stays left to right (D3)
LogicalKeyboardKey logicalKey(LogicalKeyboardKey key, TextDirection direction) {
  if (direction != TextDirection.rtl) return key;
  if (key == LogicalKeyboardKey.arrowLeft) return LogicalKeyboardKey.arrowRight;
  if (key == LogicalKeyboardKey.arrowRight) return LogicalKeyboardKey.arrowLeft;
  return key;
}
