import 'package:flutter/widgets.dart';

import '../../l10n/tr.dart';

/// Text that isn't ours: a title, a description, or a channel, library,
/// server, profile or friend name from a media server, YouTube or a user
/// (arabic-language D6).
///
/// It reads in its own direction, from its first strong character, and sits
/// where the interface puts text: an English title on an Arabic screen reads
/// left to right in a right-aligned slot, and an Arabic title on an English
/// screen right to left in a left-aligned one. Text with no strong character
/// (a number) takes the interface's direction.
class ServerText extends StatelessWidget {
  const ServerText(
    this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.softWrap,
    this.textScaler,
    this.semanticsLabel,
  });

  final String data;
  final TextStyle? style;

  /// As the interface means it: [TextAlign.start] is the interface's start
  /// side, whatever direction the text itself reads in.
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;
  final bool? softWrap;
  final TextScaler? textScaler;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final interface = Directionality.of(context);
    final align = textAlign ?? DefaultTextStyle.of(context).textAlign ?? TextAlign.start;
    return Text(
      data,
      style: style,
      textDirection: textDirectionFor(data, fallback: interface),
      textAlign: interfaceAlign(align, interface),
      maxLines: maxLines,
      overflow: overflow,
      softWrap: softWrap,
      textScaler: textScaler,
      semanticsLabel: semanticsLabel,
    );
  }
}

/// [align] with start and end taken from the [interface] direction, for a
/// paragraph whose own direction may differ from it.
TextAlign interfaceAlign(TextAlign align, TextDirection interface) => switch (align) {
      // physical: the interface's start side, for a paragraph that may read the other way
      TextAlign.start => interface == TextDirection.rtl ? TextAlign.right : TextAlign.left,
      // physical: the interface's end side, for a paragraph that may read the other way
      TextAlign.end => interface == TextDirection.rtl ? TextAlign.left : TextAlign.right,
      _ => align,
    };
