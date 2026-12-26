import 'dart:async';
import 'dart:math';

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/di/providers.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/breakpoints.dart';
import '../application/batch_autofill_controller.dart';
import 'batch_autofill_screen.dart';

/// The shell's way back to a batch autofill: its progress while it runs, and
/// once it is done how many records still need the owner.
///
/// Nothing at all unless [BatchAutofillState.showsIndicator]. The bar of a
/// phone or a compact window has no room for a sentence beside the search
/// field, so there it is the autofill icon with the figure on a badge and the
/// sentence as its tooltip. A tap opens the batch screen.
class BatchAutofillIndicator extends ConsumerWidget {
  /// Creates the indicator.
  const BatchAutofillIndicator({this.showsSentence, this.badgeRoom, super.key});

  /// Whether it is the sentence rather than the badge, or null to choose by
  /// the window's tier: the sentence from the medium tier up.
  ///
  /// The shell passes it where the bar has less room than the window's width
  /// says, measured with [sentenceWidth].
  final bool? showsSentence;

  /// How much room the bar gives after the button for what the badge's
  /// label reaches past it ([badgeOverhang]), or null for all of it.
  ///
  /// Where it gives less, the label is moved back over the icon by the
  /// rest: it is never drawn over the next action, and the bar never takes
  /// the room from its title or below the search field's floor for it.
  final double? badgeRoom;

  /// The width the sentence form of the indicator takes for [state] at its
  /// widest, as the button draws it under [context]: its label in the
  /// button's text style at the ambient text size, the icon, the gap between
  /// them and the button's padding. Read before anything is drawn, to choose
  /// the form that fits.
  ///
  /// At its widest: a running batch is measured with its total in the done
  /// count's place ("40/40" for every count of a batch of 40), so the form
  /// chosen holds for the whole batch rather than switching at a boundary
  /// width as the count gains a digit.
  static double sentenceWidth(BuildContext context, BatchAutofillState state) {
    final style = TextButtonTheme.of(context).style;
    final scaler = MediaQuery.textScalerOf(context);
    final label = TextPainter(
      text: TextSpan(
        text: _sentence(AppLocalizations.of(context), _widest(state)),
        style:
            style?.textStyle?.resolve(const {}) ??
            Theme.of(context).textTheme.labelLarge,
      ),
      textDirection: Directionality.of(context),
      textScaler: scaler,
      locale: Localizations.maybeLocaleOf(context),
      maxLines: 1,
    )..layout();
    final width = label.width;
    label.dispose();
    final padding =
        style?.padding?.resolve(const {}) ??
        const EdgeInsetsDirectional.only(
          start: _materialPaddingStart,
          end: _materialPaddingEnd,
        );
    // TextButton.icon's own gap, closing as the text grows to twice its size.
    final growth =
        ((scaler.scale(_gapFontSize) / _gapFontSize).clamp(1.0, 2.0)) - 1;
    final gap = _materialGap - (_materialGap - _materialNarrowGap) * growth;

    return padding.horizontal +
        (style?.iconSize?.resolve(const {}) ?? _iconSize) +
        gap +
        width;
  }

  /// How far the badge's label reaches past the end of the button's box for
  /// [state], as Material's [Badge] places it: the room the badge form of
  /// the indicator wants after its whole target.
  ///
  /// The label hangs off the icon's top end corner and, for a figure of a
  /// few digits, past the end of the button, where it was drawn over the
  /// next action. Measured, as [sentenceWidth] is, at the label's widest for
  /// the batch, so the indicator's width holds as the count grows.
  static double badgeOverhang(BuildContext context, BatchAutofillState state) {
    final figure = _figure(_widest(state));
    if (figure == null) return 0;

    final badge = BadgeTheme.of(context);
    final painter = TextPainter(
      text: TextSpan(
        text: figure,
        style: badge.textStyle ?? Theme.of(context).textTheme.labelSmall,
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
      maxLines: 1,
    )..layout();
    final text = painter.width;
    final textHeight = painter.height;
    painter.dispose();

    final large = badge.largeSize ?? _materialBadgeSize;
    final padding =
        badge.padding ??
        const EdgeInsets.symmetric(horizontal: _materialBadgePadding);
    // A stadium: at least its own height wide.
    final label = max(max(large, textHeight), text + padding.horizontal);
    final offset = (badge.offset?.dx ?? _materialBadgeOffset).abs();
    final icon = IconTheme.of(context).size ?? _materialIconButtonIcon;
    // The icon is centred in the target; the label starts `large` before
    // the icon's end, moved on by the offset.
    final end =
        (BifrostSizes.minTarget - icon) / 2 + icon - large + offset + label;

    return max(0, end - BifrostSizes.minTarget).ceilToDouble();
  }

  /// [state] at its widest: a running batch with its total in the done
  /// count's place.
  static BatchAutofillState _widest(BatchAutofillState state) =>
      state.stage == BatchStage.running
      ? state.copyWith(done: state.plan?.units.length ?? state.done)
      : state;

  /// What the badge says for [state]: the progress, or who is waiting.
  /// Paused and done say it in the sentence alone.
  static String? _figure(BatchAutofillState state) => switch (state.stage) {
    BatchStage.running => '${state.done}/${state.plan?.units.length ?? 0}',
    BatchStage.finished when state.needYou > 0 => '${state.needYou}',
    _ => null,
  };

  // Material's own values for a badge, for a badge theme that sets none.

  /// The height of a badge with a label, and how far its label starts
  /// before the end of what it is on (Material's).
  static const double _materialBadgeSize = 16;

  /// The padding either side of a badge's label (Material's).
  static const double _materialBadgePadding = 4;

  /// How far a badge's label is moved past the end of what it is on
  /// (Material's).
  static const double _materialBadgeOffset = 4;

  /// The size of an icon button's icon (Material's).
  static const double _materialIconButtonIcon = 24;

  // Material's own values for a text button with an icon, for a theme that
  // sets none: these are Material's defaults, not Bifrost's spacing.

  /// The padding before the icon of a text button with an icon (Material's).
  static const double _materialPaddingStart = 12;

  /// The padding after the label of a text button with an icon (Material's).
  static const double _materialPaddingEnd = 16;

  /// The gap between the icon and the label at the normal text size
  /// (Material's).
  static const double _materialGap = 8;

  /// The gap between the icon and the label once the text is twice its size
  /// (Material's).
  static const double _materialNarrowGap = 4;

  /// The font size TextButton.icon scales its gap by, when the button sets
  /// no text style of its own (Material's).
  static const double _gapFontSize = 14;

  /// The icon size of a text button whose theme sets none (Material's).
  static const double _iconSize = 18;

  /// What the indicator says for [state].
  static String _sentence(AppLocalizations l10n, BatchAutofillState state) =>
      switch (state.stage) {
        BatchStage.running => l10n.autofillBatchIndicatorRunning(
          state.done,
          state.plan?.units.length ?? 0,
        ),
        BatchStage.paused => l10n.autofillBatchIndicatorPaused,
        BatchStage.finished when state.needYou > 0 =>
          l10n.autofillBatchIndicatorNeedYou(state.needYou),
        BatchStage.finished => l10n.autofillBatchIndicatorDone,
        // Never shown: there is no batch to follow.
        BatchStage.idle => '',
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(batchAutofillControllerProvider);
    if (!state.showsIndicator) return const SizedBox.shrink();

    final text = _sentence(AppLocalizations.of(context), state);
    final figure = _figure(state);
    void open() => unawaited(BatchAutofillScreen.show(context));

    // The sentence needs the width the search field and the buttons leave:
    // below the medium tier it overflows the bar, so the icon speaks for it.
    final sentence =
        showsSentence ??
        switch (Breakpoint.from(context)) {
          Breakpoint.phone || Breakpoint.compact => false,
          Breakpoint.medium || Breakpoint.expanded => true,
        };
    if (!sentence) {
      // Room after the button for what its badge's label reaches past it,
      // as much as the bar gives, and the label moved back over the icon by
      // the rest: it is not drawn over the next action.
      final overhang = badgeOverhang(context, state);
      final room = min(overhang, badgeRoom ?? overhang);
      final back = overhang - room;
      final rtl = Directionality.of(context) == TextDirection.rtl;
      final offset = BadgeTheme.of(context).offset?.dx ?? _materialBadgeOffset;

      return Padding(
        padding: EdgeInsetsDirectional.only(end: room),
        child: IconButton(
          tooltip: text,
          icon: Badge(
            label: figure == null ? null : Text(figure),
            isLabelVisible: figure != null,
            // Material's own offset where nothing is moved back.
            offset: back == 0
                ? null
                : Offset(
                    rtl ? -offset.abs() + back : offset.abs() - back,
                    -_materialBadgeOffset,
                  ),
            child: const Icon(Icons.auto_fix_high_outlined),
          ),
          onPressed: open,
        ),
      );
    }

    return TextButton.icon(
      icon: const Icon(Icons.auto_fix_high_outlined),
      label: Text(text),
      onPressed: open,
    );
  }
}
