import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:material_ui/material_ui.dart';

/// The padding at the end of a page's scrolling list.
///
/// The shell insets its pages on the left, the right and the top, and lets
/// them run to the bottom edge of the panel (or of the window above the
/// footer, on a phone), so a long list scrolls under that edge rather than
/// stopping short of it. Its last row then clears the edge by the page's
/// inset, the room the page keeps on its other sides.
EdgeInsets pageEndPadding(BuildContext context) =>
    EdgeInsets.only(bottom: context.bifrostPageInset);
