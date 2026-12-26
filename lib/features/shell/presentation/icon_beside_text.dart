import 'dart:math' as math;

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Words with an icon before them, the icon centred on their first line.
///
/// For a state said in a line of words that colour would otherwise carry
/// alone: a failure, a refusal, a pause, something waiting for the owner.
/// The icon is the state's (`Icons.error_outline` in `BifrostColors.error`
/// for a failure, `Icons.warning_amber` in `BifrostColors.warning` for a
/// warning), so the state is told by its shape as well as its colour. Use it
/// wherever such a line is drawn in a page, a list row or a dialog; a state
/// view of its own (a whole page that failed) is `ShellFailureView`.
///
/// The icon is centred on the words' first line however the text is scaled,
/// and is not read out: the words already say it. [iconSize] is
/// `BifrostSpace.s16` beside the small style and `BifrostSpace.s20` beside
/// the body. A failure's line is [IconBesideText.error], so its look is
/// decided here once.
class IconBesideText extends StatelessWidget {
  /// Creates the line: [text] in [style], after [icon] drawn in [colour] at
  /// [iconSize].
  const IconBesideText({
    required this.text,
    required this.icon,
    required Color this.colour,
    this.style,
    this.iconSize = BifrostSpace.s20,
    super.key,
  });

  /// Creates a failure's line: [text] in [style] coloured as the theme's
  /// `BifrostColors.error`, after `Icons.error_outline` in that colour at
  /// [iconSize].
  const IconBesideText.error(
    this.text, {
    this.style,
    this.iconSize = BifrostSpace.s20,
    super.key,
  }) : icon = Icons.error_outline,
       colour = null;

  /// What it says.
  final String text;

  /// The words' style, merged over the ambient one.
  final TextStyle? style;

  /// The state's icon.
  final IconData icon;

  /// The state's colour: the icon's. `null` for a failure's line, which
  /// takes the theme's error colour for the icon and the words alike.
  final Color? colour;

  /// How large the icon is beside words of [style].
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final error = colour == null ? BifrostColors.of(context).error : null;
    final style = error == null
        ? this.style
        : (this.style ?? const TextStyle()).copyWith(color: error);
    final drawn = DefaultTextStyle.of(context).style.merge(style);
    final line =
        MediaQuery.textScalerOf(context).scale(drawn.fontSize ?? iconSize) *
        (drawn.height ?? 1);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: SizedBox(
            height: math.max(line, iconSize),
            child: Icon(icon, size: iconSize, color: colour ?? error),
          ),
        ),
        const SizedBox(width: BifrostSpace.s8),
        Expanded(child: Text(text, style: style)),
      ],
    );
  }
}
